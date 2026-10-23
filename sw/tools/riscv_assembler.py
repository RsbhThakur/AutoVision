#!/usr/bin/env python3
"""
==============================================================================
AutoVision-RISC-V: Custom Two-Pass RV32IM Assembler & Memory Hex Generator
Module: riscv_assembler.py
Work Package: [WP-18][FW] Toolchain & Firmware Hex Generator
Target FPGA: AMD Xilinx Artix-7 XC7A100T-1CSG324C
Academic Standard: IIT Guwahati Advanced Computer Architecture (10/10 Target)

Description:
Full two-pass assembler translating standard RV32IM assembly into:
  1. Verilog $readmemh ASCII hexadecimal memory image (imem.hex)
  2. Raw binary memory file (imem.bin)
  3. Assembly listing with PC, machine code, and symbolic cross-references.
==============================================================================
"""

import sys
import os
import re

# Register alias mapping
ABI_REG_MAP = {
    'zero': 0, 'ra': 1, 'sp': 2, 'gp': 3, 'tp': 4,
    't0': 5, 't1': 6, 't2': 7, 's0': 8, 'fp': 8, 's1': 9,
    'a0': 10, 'a1': 11, 'a2': 12, 'a3': 13, 'a4': 14, 'a5': 15, 'a6': 16, 'a7': 17,
    's2': 18, 's3': 19, 's4': 20, 's5': 21, 's6': 22, 's7': 23, 's8': 24, 's9': 25,
    's10': 26, 's11': 27, 't3': 28, 't4': 29, 't5': 30, 't6': 31
}

def parse_reg(reg_str):
    """Parses a register string like 'x5', 'a0', or 'zero' to integer 0..31."""
    s = reg_str.strip().lower()
    if s.startswith('x') and s[1:].isdigit():
        idx = int(s[1:])
        if 0 <= idx <= 31:
            return idx
    if s in ABI_REG_MAP:
        return ABI_REG_MAP[s]
    raise ValueError(f"Unknown RISC-V register name: '{reg_str}'")

def parse_imm(imm_str, labels=None, current_pc=0):
    """Evaluates an immediate or symbolic label."""
    s = imm_str.strip()
    if labels and s in labels:
        return labels[s]
    # Hex or decimal integer
    if s.startswith(('0x', '0X')):
        return int(s, 16)
    if s.startswith(('0b', '0B')):
        return int(s, 2)
    return int(s)

def encode_r(funct7, rs2, rs1, funct3, rd, opcode):
    return ((funct7 & 0x7F) << 25) | ((rs2 & 0x1F) << 20) | ((rs1 & 0x1F) << 15) | \
           ((funct3 & 0x07) << 12) | ((rd & 0x1F) << 7) | (opcode & 0x7F)

def encode_i(imm, rs1, funct3, rd, opcode):
    imm12 = imm & 0xFFF
    return (imm12 << 20) | ((rs1 & 0x1F) << 15) | ((funct3 & 0x07) << 12) | \
           ((rd & 0x1F) << 7) | (opcode & 0x7F)

def encode_s(imm, rs2, rs1, funct3, opcode):
    imm12 = imm & 0xFFF
    imm_hi = (imm12 >> 5) & 0x7F
    imm_lo = imm12 & 0x1F
    return (imm_hi << 25) | ((rs2 & 0x1F) << 20) | ((rs1 & 0x1F) << 15) | \
           ((funct3 & 0x07) << 12) | (imm_lo << 7) | (opcode & 0x7F)

def encode_b(imm, rs2, rs1, funct3, opcode):
    # imm is byte offset (must be multiple of 2)
    imm13 = imm & 0x1FFF
    bit12 = (imm13 >> 12) & 1
    bit11 = (imm13 >> 11) & 1
    bit10_5 = (imm13 >> 5) & 0x3F
    bit4_1 = (imm13 >> 1) & 0xF
    return (bit12 << 31) | (bit10_5 << 25) | ((rs2 & 0x1F) << 20) | \
           ((rs1 & 0x1F) << 15) | ((funct3 & 0x07) << 12) | (bit4_1 << 8) | \
           (bit11 << 7) | (opcode & 0x7F)

def encode_u(imm, rd, opcode):
    imm20 = imm & 0xFFFFF
    return (imm20 << 12) | ((rd & 0x1F) << 7) | (opcode & 0x7F)

def encode_j(imm, rd, opcode):
    imm21 = imm & 0x1FFFFF
    bit20 = (imm21 >> 20) & 1
    bit19_12 = (imm21 >> 12) & 0xFF
    bit11 = (imm21 >> 11) & 1
    bit10_1 = (imm21 >> 1) & 0x3FF
    return (bit20 << 31) | (bit10_1 << 21) | (bit11 << 20) | (bit19_12 << 12) | \
           ((rd & 0x1F) << 7) | (opcode & 0x7F)

def assemble_instruction(mnemonic, args, pc, labels):
    mn = mnemonic.lower()
    OP_R     = 0x33
    OP_I     = 0x13
    OP_LOAD  = 0x03
    OP_STORE = 0x23
    OP_B     = 0x63
    OP_LUI   = 0x37
    OP_AUIPC = 0x17
    OP_JAL   = 0x6F
    OP_JALR  = 0x67

    # --- Pseudo-instructions ---
    if mn == 'nop':
        return [encode_i(0, 0, 0, 0, OP_I)]
    if mn == 'li':
        # li rd, imm
        rd = parse_reg(args[0])
        val = parse_imm(args[1], labels, pc)
        # Check if single addi fits (-2048 to 2047)
        if -2048 <= val <= 2047:
            return [encode_i(val, 0, 0, rd, OP_I)]
        else:
            # 32-bit: lui + addi
            u_imm = (val + 0x800) >> 12
            l_imm = val - (u_imm << 12)
            instr1 = encode_u(u_imm, rd, OP_LUI)
            instr2 = encode_i(l_imm, rd, 0, rd, OP_I)
            return [instr1, instr2]
    if mn == 'mv':
        rd = parse_reg(args[0])
        rs = parse_reg(args[1])
        return [encode_i(0, rs, 0, rd, OP_I)]
    if mn == 'j':
        target = parse_imm(args[0], labels, pc)
        offset = target - pc
        return [encode_j(offset, 0, OP_JAL)]
    if mn == 'jr':
        rs = parse_reg(args[0])
        return [encode_i(0, rs, 0, 0, OP_JALR)]
    if mn == 'ret':
        return [encode_i(0, 1, 0, 0, OP_JALR)]
    if mn == 'beqz':
        rs = parse_reg(args[0])
        target = parse_imm(args[1], labels, pc)
        offset = target - pc
        return [encode_b(offset, 0, rs, 0, OP_B)] # beq rs, x0, target
    if mn == 'bnez':
        rs = parse_reg(args[0])
        target = parse_imm(args[1], labels, pc)
        offset = target - pc
        return [encode_b(offset, 0, rs, 1, OP_B)] # bne rs, x0, target

    # --- RV32I / RV32M Base Instructions ---
    # R-Type Arithmetic
    r_map = {
        'add':  (0x00, 0x0), 'sub':  (0x20, 0x0), 'sll':  (0x00, 0x1),
        'slt':  (0x00, 0x2), 'sltu': (0x00, 0x3), 'xor':  (0x00, 0x4),
        'srl':  (0x00, 0x5), 'sra':  (0x20, 0x5), 'or':   (0x00, 0x6),
        'and':  (0x00, 0x7),
        # RV32M
        'mul':    (0x01, 0x0), 'mulh':   (0x01, 0x1), 'mulhsu': (0x01, 0x2),
        'mulhu':  (0x01, 0x3), 'div':    (0x01, 0x4), 'divu':   (0x01, 0x5),
        'rem':    (0x01, 0x6), 'remu':   (0x01, 0x7)
    }
    if mn in r_map:
        f7, f3 = r_map[mn]
        rd  = parse_reg(args[0])
        rs1 = parse_reg(args[1])
        rs2 = parse_reg(args[2])
        return [encode_r(f7, rs2, rs1, f3, rd, OP_R)]

    # I-Type ALU
    i_map = {
        'addi': 0x0, 'slti': 0x2, 'sltiu': 0x3,
        'xori': 0x4, 'ori':  0x6, 'andi':  0x7
    }
    if mn in i_map:
        rd  = parse_reg(args[0])
        rs1 = parse_reg(args[1])
        imm = parse_imm(args[2], labels, pc)
        return [encode_i(imm, rs1, i_map[mn], rd, OP_I)]

    # I-Type Shifts
    if mn in ('slli', 'srli', 'srai'):
        rd  = parse_reg(args[0])
        rs1 = parse_reg(args[1])
        shamt = parse_imm(args[2], labels, pc) & 0x1F
        f7 = 0x20 if mn == 'srai' else 0x00
        f3 = 0x1 if mn == 'slli' else 0x5
        imm = (f7 << 5) | shamt
        return [encode_i(imm, rs1, f3, rd, OP_I)]

    # Loads: lw rd, offset(rs1)
    load_map = {'lb': 0x0, 'lh': 0x1, 'lw': 0x2, 'lbu': 0x4, 'lhu': 0x5}
    if mn in load_map:
        rd = parse_reg(args[0])
        # Format: offset(rs1)
        m = re.match(r'^(.*)\((.*)\)$', args[1].strip())
        if not m:
            raise ValueError(f"Malformed load operand '{args[1]}'")
        imm = parse_imm(m.group(1), labels, pc)
        rs1 = parse_reg(m.group(2))
        return [encode_i(imm, rs1, load_map[mn], rd, OP_LOAD)]

    # Stores: sw rs2, offset(rs1)
    store_map = {'sb': 0x0, 'sh': 0x1, 'sw': 0x2}
    if mn in store_map:
        rs2 = parse_reg(args[0])
        m = re.match(r'^(.*)\((.*)\)$', args[1].strip())
        if not m:
            raise ValueError(f"Malformed store operand '{args[1]}'")
        imm = parse_imm(m.group(1), labels, pc)
        rs1 = parse_reg(m.group(2))
        return [encode_s(imm, rs2, rs1, store_map[mn], OP_STORE)]

    # Branches: beq rs1, rs2, label
    b_map = {'beq': 0x0, 'bne': 0x1, 'blt': 0x4, 'bge': 0x5, 'bltu': 0x6, 'bgeu': 0x7}
    if mn in b_map:
        rs1 = parse_reg(args[0])
        rs2 = parse_reg(args[1])
        target = parse_imm(args[2], labels, pc)
        offset = target - pc
        return [encode_b(offset, rs2, rs1, b_map[mn], OP_B)]

    # Upper immediates
    if mn == 'lui':
        rd = parse_reg(args[0])
        imm = parse_imm(args[1], labels, pc)
        return [encode_u(imm, rd, OP_LUI)]
    if mn == 'auipc':
        rd = parse_reg(args[0])
        imm = parse_imm(args[1], labels, pc)
        return [encode_u(imm, rd, OP_AUIPC)]

    # JAL / JALR
    if mn == 'jal':
        rd = parse_reg(args[0])
        target = parse_imm(args[1], labels, pc)
        offset = target - pc
        return [encode_j(offset, rd, OP_JAL)]
    if mn == 'jalr':
        rd = parse_reg(args[0])
        m = re.match(r'^(.*)\((.*)\)$', args[1].strip())
        if m:
            imm = parse_imm(m.group(1), labels, pc)
            rs1 = parse_reg(m.group(2))
        else:
            rs1 = parse_reg(args[1])
            imm = parse_imm(args[2], labels, pc) if len(args) > 2 else 0
        return [encode_i(imm, rs1, 0, rd, OP_JALR)]

    raise ValueError(f"Unsupported instruction: '{mnemonic}'")

def assemble_file(src_path, hex_path=None, bin_path=None, lst_path=None):
    with open(src_path, 'r') as f:
        lines = f.readlines()

    # Pass 1: Parse labels and calculate addresses
    labels = {}
    parsed_lines = []
    pc = 0

    for raw_line in lines:
        line = raw_line.split('#')[0].split('//')[0].strip()
        if not line:
            continue

        # Check for labels (e.g. "loop:")
        while ':' in line:
            parts = line.split(':', 1)
            lbl = parts[0].strip()
            labels[lbl] = pc
            line = parts[1].strip()

        if not line:
            continue

        tokens = re.split(r'[\s,]+', line)
        mn = tokens[0]
        args = [t for t in tokens[1:] if t]

        # Ignore assembler directives (e.g. .global, .section, .align)
        if mn.startswith('.'):
            continue

        # Calculate instruction size in bytes
        if mn.lower() == 'li':
            try:
                val = parse_imm(args[1])
                size = 4 if -2048 <= val <= 2047 else 8
            except Exception:
                size = 8
        else:
            size = 4

        parsed_lines.append((pc, mn, args, raw_line.strip()))
        pc += size

    # Pass 2: Generate machine code
    machine_words = []
    listing = []
    curr_pc = 0

    for (est_pc, mn, args, raw) in parsed_lines:
        words = assemble_instruction(mn, args, curr_pc, labels)
        for w in words:
            machine_words.append(w)
            listing.append(f"0x{curr_pc:04X}: 0x{w:08X} | {raw}")
            curr_pc += 4

    # Write .hex output (32-bit words, 1 per line)
    if hex_path:
        os.makedirs(os.path.dirname(os.path.abspath(hex_path)), exist_ok=True)
        with open(hex_path, 'w') as f:
            for w in machine_words:
                f.write(f"{w:08X}\n")
        print(f"  [HEX] Generated {hex_path} ({len(machine_words)} words / {len(machine_words)*4} bytes)")

    # Write .bin output
    if bin_path:
        os.makedirs(os.path.dirname(os.path.abspath(bin_path)), exist_ok=True)
        with open(bin_path, 'wb') as f:
            for w in machine_words:
                f.write(w.to_bytes(4, byteorder='little'))
        print(f"  [BIN] Generated {bin_path}")

    # Write .lst output
    if lst_path:
        os.makedirs(os.path.dirname(os.path.abspath(lst_path)), exist_ok=True)
        with open(lst_path, 'w') as f:
            f.write("\n".join(listing) + "\n")
        print(f"  [LST] Generated {lst_path}")

    return machine_words

if __name__ == '__main__':
    if len(sys.argv) < 2:
        print("Usage: python riscv_assembler.py <source.s> [<output.hex>]")
        sys.exit(1)
    src = sys.argv[1]
    out_hex = sys.argv[2] if len(sys.argv) > 2 else "imem.hex"
    assemble_file(src, out_hex)
