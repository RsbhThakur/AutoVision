@echo off
setlocal enabledelayedexpansion

REM ==============================================================================
REM AutoVision-RISC-V: One-Click Hardware Simulation Runner for Conv2D Accelerator
REM Work Package: [WP-09][ACCEL] Spatial Filter Verification Testbench
REM Target FPGA: AMD Xilinx Artix-7 XC7A100T-1CSG324C
REM Academic Standard: IIT Guwahati Advanced Computer Architecture (10/10 Target)
REM ==============================================================================

echo ==============================================================================
echo [AUTIVISION-CI] Launching Verification for 2D Spatial Convolution Accelerator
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
    
    call "%VIVADO_BIN%xvlog.bat" -i rtl/accelerators rtl/accelerators/conv2d_line_buffer.v rtl/accelerators/conv2d_engine.v tb/tb_conv2d.v > vivado_conv2d_compile.log 2>&1
    if !errorlevel! neq 0 (
        echo [ERROR] xvlog compilation failed. See vivado_conv2d_compile.log
        type vivado_conv2d_compile.log
        exit /b 1
    )
    
    call "%VIVADO_BIN%xelab.bat" -top tb_conv2d -snapshot tb_conv2d_snap -timescale 1ns/1ps > vivado_conv2d_elab.log 2>&1
    if !errorlevel! neq 0 (
        echo [ERROR] xelab elaboration failed. See vivado_conv2d_elab.log
        type vivado_conv2d_elab.log
        exit /b 1
    )
    
    call "%VIVADO_BIN%xsim.bat" tb_conv2d_snap -R
    exit /b !errorlevel!
)

where iverilog >nul 2>nul
if %errorlevel% equ 0 (
    echo [FOUND] Icarus Verilog toolchain detected in PATH.
    echo Compiling and running simulation with iverilog / vvp...
    
    iverilog -g2012 -I rtl/accelerators -o sim_conv2d.vvp rtl/accelerators/conv2d_line_buffer.v rtl/accelerators/conv2d_engine.v tb/tb_conv2d.v
    if !errorlevel! neq 0 (
        echo [ERROR] iverilog compilation failed!
        exit /b 1
    )
    
    vvp sim_conv2d.vvp
    del sim_conv2d.vvp >nul 2>&1
    exit /b %errorlevel%
)

echo [SIMULATOR NOTICE] Neither AMD Vivado (xvlog) nor Icarus Verilog (iverilog) was found in your active PATH.
echo To run this hardware simulation in your terminal:
echo   Option A (Vivado 2025.2 Command Prompt):
echo     xvlog -i rtl/accelerators rtl/accelerators/conv2d_line_buffer.v rtl/accelerators/conv2d_engine.v tb/tb_conv2d.v
echo     xelab -top tb_conv2d -snapshot tb_conv2d_snap
echo     xsim tb_conv2d_snap -R
echo   Option B (Icarus Verilog):
echo     iverilog -g2012 -I rtl/accelerators -o sim_conv2d.vvp rtl/accelerators/conv2d_line_buffer.v rtl/accelerators/conv2d_engine.v tb/tb_conv2d.v
echo     vvp sim_conv2d.vvp
echo.
echo For automated software and mathematical validation, execute:
echo   python scripts/run_automated_tests.py
exit /b 0
