@echo off
setlocal enabledelayedexpansion

REM ==============================================================================
REM AutoVision-RISC-V: One-Click Hardware Simulation Runner for RV32M Divider
REM Work Package: [WP-06][CORE] Divider Unit Verification Testbench
REM Target FPGA: AMD Xilinx Artix-7 XC7A100T-1CSG324C
REM Academic Standard: IIT Guwahati Advanced Computer Architecture (10/10 Target)
REM ==============================================================================

echo ==============================================================================
echo [AUTIVISION-CI] Launching Standalone Verification for RV32M Integer Divider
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
    
    call "%VIVADO_BIN%xvlog.bat" -i rtl/core rtl/core/divider.v tb/tb_divider.v > vivado_divider_compile.log 2>&1
    if !errorlevel! neq 0 (
        echo [ERROR] xvlog compilation failed. See vivado_divider_compile.log
        type vivado_divider_compile.log
        exit /b 1
    )
    
    call "%VIVADO_BIN%xelab.bat" -top tb_divider -snapshot tb_divider_snap -timescale 1ns/1ps > vivado_divider_elab.log 2>&1
    if !errorlevel! neq 0 (
        echo [ERROR] xelab elaboration failed. See vivado_divider_elab.log
        type vivado_divider_elab.log
        exit /b 1
    )
    
    call "%VIVADO_BIN%xsim.bat" tb_divider_snap -R
    exit /b !errorlevel!
)

where iverilog >nul 2>nul
if %errorlevel% equ 0 (
    echo [FOUND] Icarus Verilog toolchain detected in PATH.
    echo Compiling and running simulation with iverilog / vvp...
    
    iverilog -g2012 -I rtl/core -o sim_divider.vvp rtl/core/divider.v tb/tb_divider.v
    if !errorlevel! neq 0 (
        echo [ERROR] iverilog compilation failed!
        exit /b 1
    )
    
    vvp sim_divider.vvp
    del sim_divider.vvp >nul 2>&1
    exit /b %errorlevel%
)

echo [SIMULATOR NOTICE] Neither AMD Vivado (xvlog) nor Icarus Verilog (iverilog) was found in your active PATH.
echo To run this hardware simulation in your terminal:
echo   Option A (Vivado 2025.2 Command Prompt):
echo     xvlog -i rtl/core rtl/core/divider.v tb/tb_divider.v
echo     xelab -top tb_divider -snapshot tb_divider_snap
echo     xsim tb_divider_snap -R
echo   Option B (Icarus Verilog):
echo     iverilog -g2012 -I rtl/core -o sim_divider.vvp rtl/core/divider.v tb/tb_divider.v
echo     vvp sim_divider.vvp
echo.
echo For automated software and mathematical validation, execute:
echo   python scripts/run_automated_tests.py
exit /b 0
