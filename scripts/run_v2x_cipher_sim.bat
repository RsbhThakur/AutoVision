@echo off
setlocal enabledelayedexpansion

REM ==============================================================================
REM AutoVision-RISC-V: One-Click V2X Cipher Simulation Runner
REM Work Package: [WP-14][ACCEL][STRETCH]
REM Target FPGA: AMD Xilinx Artix-7 XC7A100T-1CSG324C
REM Academic Standard: IIT Guwahati Advanced Computer Architecture (10/10 Target)
REM ==============================================================================

echo ==============================================================================
echo [AUTIVISION-CI] Launching Standalone Verification for V2X Stream Cipher
echo Academic Standard: IIT Guwahati Computer Architecture Laboratory
echo ==============================================================================

cd /d "%~dp0.."

set VIVADO_BIN=
where xvlog >nul 2>nul
if %errorlevel% equ 0 (
    set VIVADO_BIN=
) else if exist "D:\AMDDesignTools\2025.2\Vivado\bin\xvlog.bat" (
    set "VIVADO_BIN=D:\AMDDesignTools\2025.2\Vivado\bin\"
) else if exist "C:\Xilinx\Vivado\2025.2\bin\xvlog.bat" (
    set "VIVADO_BIN=C:\Xilinx\Vivado\2025.2\bin\"
)

if defined VIVADO_BIN (
    echo [FOUND] AMD Vivado Simulator toolchain detected.
    echo Running xvlog / xelab / xsim pipeline...
    
    call "%VIVADO_BIN%xvlog.bat" -sv -i rtl/accelerators rtl/accelerators/v2x_cipher.v tb/tb_v2x_cipher.v > vivado_cipher_compile.log 2>&1
    if !errorlevel! neq 0 (
        echo [ERROR] xvlog compilation failed.
        type vivado_cipher_compile.log
        exit /b 1
    )
    
    call "%VIVADO_BIN%xelab.bat" -top tb_v2x_cipher -snapshot tb_cipher_snap -timescale 1ns/1ps > vivado_cipher_elab.log 2>&1
    if !errorlevel! neq 0 (
        echo [ERROR] xelab elaboration failed.
        type vivado_cipher_elab.log
        exit /b 1
    )
    
    call "%VIVADO_BIN%xsim.bat" tb_cipher_snap -R
    exit /b !errorlevel!
)

where iverilog >nul 2>nul
if %errorlevel% equ 0 (
    echo [FOUND] Icarus Verilog toolchain detected.
    iverilog -g2012 -I rtl/accelerators -o sim_cipher.vvp rtl/accelerators/v2x_cipher.v tb/tb_v2x_cipher.v
    if !errorlevel! neq 0 exit /b 1
    vvp sim_cipher.vvp
    exit /b %errorlevel%
)

echo [FALLBACK] Python golden model runner:
python scripts/verify_v2x_cipher.py
exit /b %errorlevel%
