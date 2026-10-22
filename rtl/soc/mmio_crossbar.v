// ==============================================================================
// AutoVision-RISC-V: 32-Bit Memory-Mapped Crossbar Interconnect & Peripheral Bridge
// Module: mmio_crossbar.v
// Work Package: [WP-15][SOC] (Issue #15)
// Assignee: AutoVision Engineering Team (Rohit Yadav)
// Target FPGA: AMD Xilinx Artix-7 XC7A100T-1CSG324C
// Toolchain: AMD Vivado 2025.2 / Icarus Verilog 12+
// Academic Standard: IIT Guwahati Advanced Computer Architecture (10/10 Target)
//
// Description:
// High-performance single-cycle 32-bit Memory-Mapped I/O (MMIO) crossbar interconnect.
// Decodes byte addresses from the RV32IM processor core datapath and arbitrates
// read/write transactions to on-chip memories and peripheral coprocessors.
//
// SoC Memory Map:
//   - 0x0000_0000 - 0x0000_3FFF : Instruction BRAM (16 KB) [Dedicated Core IF]
//   - 0x0001_0000 - 0x0001_3FFF : Data BRAM (16 KB) [cs_dmem]
//   - 0x8000_0010 - 0x8000_001F : Conv2D Accelerator Regs [cs_conv2d]
//   - 0x8000_0020 - 0x8000_002F : Classifier Telemetry Regs [cs_classifier]
//   - 0x8000_0030 - 0x8000_003F : Actuator & RGB LED Regs [cs_actuator]
//   - 0x8000_0040 - 0x8000_004F : 7-Segment Display Regs [cs_seven_seg]
//   - 0x8000_0050 - 0x8000_005F : UART Transceiver Regs [cs_uart]
//   - 0x8000_0060 - 0x8000_006F : V2X Cipher Seed Regs [cs_cipher]
//   - 0x8000_0100 - 0x8000_4BFF : Video Frame Buffer (19.2 KB) [cs_vram]
//   - 0x8001_0000 - 0x8001_4BFF : Video Frame Buffer Alias [cs_vram]
// ==============================================================================

`timescale 1ns / 1ps

module mmio_crossbar (
    input  wire        clk,
    input  wire        reset_n,

    // Processor Core Master Interface
    input  wire [31:0] cpu_addr,
    input  wire [31:0] cpu_wdata,
    input  wire        cpu_write_req,
    input  wire        cpu_read_req,
    input  wire [3:0]  cpu_byte_enable,
    output reg  [31:0] cpu_rdata,

    // Slave Selects (Active-High)
    output reg         cs_dmem,
    output reg         cs_vram,
    output reg         cs_conv2d,
    output reg         cs_classifier,
    output reg         cs_actuator,
    output reg         cs_seven_seg,
    output reg         cs_uart,
    output reg         cs_cipher,

    // Slave Write Strobes
    output wire        slave_we,
    output wire [3:0]  slave_be,
    output wire [31:0] slave_wdata,
    output wire [31:0] slave_addr,

    // Slave Read Data Multiplexing Inputs
    input  wire [31:0] rdata_dmem,
    input  wire [31:0] rdata_vram,
    input  wire [31:0] rdata_conv2d,
    input  wire [31:0] rdata_classifier,
    input  wire [31:0] rdata_actuator,
    input  wire [31:0] rdata_seven_seg,
    input  wire [31:0] rdata_uart,
    input  wire [31:0] rdata_cipher
);

    assign slave_we    = cpu_write_req;
    assign slave_be    = cpu_byte_enable;
    assign slave_wdata = cpu_wdata;
    assign slave_addr  = cpu_addr;

    // -------------------------------------------------------------------------
    // Combinational Address Decoding & Chip Select Demultiplexing
    // -------------------------------------------------------------------------
    always @(*) begin
        // Default de-assert all chip selects to prevent spurious writes
        cs_dmem       = 1'b0;
        cs_vram       = 1'b0;
        cs_conv2d     = 1'b0;
        cs_classifier = 1'b0;
        cs_actuator   = 1'b0;
        cs_seven_seg  = 1'b0;
        cs_uart       = 1'b0;
        cs_cipher     = 1'b0;

        // 1. Data Memory: 0x0001_0000 - 0x0001_3FFF (16 KB)
        if (cpu_addr >= 32'h0001_0000 && cpu_addr <= 32'h0001_3FFF) begin
            cs_dmem = 1'b1;
        end
        // 2. Peripheral Register Space: 0x8000_0010 - 0x8000_006F
        else if (cpu_addr[31:16] == 16'h8000 && cpu_addr[15:8] == 8'h00) begin
            case (cpu_addr[7:4])
                4'h1: cs_conv2d     = 1'b1; // 0x8000_0010 - 0x8000_001F
                4'h2: cs_classifier = 1'b1; // 0x8000_0020 - 0x8000_002F
                4'h3: cs_actuator   = 1'b1; // 0x8000_0030 - 0x8000_003F
                4'h4: cs_seven_seg  = 1'b1; // 0x8000_0040 - 0x8000_004F
                4'h5: cs_uart       = 1'b1; // 0x8000_0050 - 0x8000_005F
                4'h6: cs_cipher     = 1'b1; // 0x8000_0060 - 0x8000_006F
                default: begin
                    // Base of frame buffer at 0x8000_0000
                    if (cpu_addr[7:0] < 8'h10) cs_vram = 1'b1;
                end
            endcase
        end
        // 3. Video Frame Buffer: 0x8000_0100 - 0x8000_4BFF (19.2 KB)
        else if (cpu_addr >= 32'h8000_0100 && cpu_addr <= 32'h8000_4BFF) begin
            cs_vram = 1'b1;
        end
        // 4. Video Frame Buffer Clean Alias: 0x8001_0000 - 0x8001_4BFF
        else if (cpu_addr >= 32'h8001_0000 && cpu_addr <= 32'h8001_4BFF) begin
            cs_vram = 1'b1;
        end
    end

    // -------------------------------------------------------------------------
    // Registered / Single-Cycle Multiplexed Read Data Bus
    // -------------------------------------------------------------------------
    always @(*) begin
        if (cs_dmem) begin
            cpu_rdata = rdata_dmem;
        end else if (cs_vram) begin
            cpu_rdata = rdata_vram;
        end else if (cs_conv2d) begin
            cpu_rdata = rdata_conv2d;
        end else if (cs_classifier) begin
            cpu_rdata = rdata_classifier;
        end else if (cs_actuator) begin
            cpu_rdata = rdata_actuator;
        end else if (cs_seven_seg) begin
            cpu_rdata = rdata_seven_seg;
        end else if (cs_uart) begin
            cpu_rdata = rdata_uart;
        end else if (cs_cipher) begin
            cpu_rdata = rdata_cipher;
        end else begin
            cpu_rdata = 32'h0000_0000;
        end
    end

endmodule
