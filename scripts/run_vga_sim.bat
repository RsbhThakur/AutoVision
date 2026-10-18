@echo off
setlocal enabledelayedexpansion

REM ==============================================================================
REM AutoVision-RISC-V: One-Click Hardware Simulation Runner for VGA Subsystem
REM Work Package: [WP-11][VIDEO] VGA 640x480 @ 60Hz Timing & Split-Screen Compositor
REM Assignee: Sarthak Khot (s.khot@iitg.ac.in)
REM Target FPGA: AMD Xilinx Artix-7 XC7A100T-1CSG324C
REM Academic Standard: IIT Guwahati Advanced Computer Architecture (10/10 Target)
REM ==============================================================================

echo ==============================================================================
echo [AUTIVISION-CI] Launching Verification for VGA Controller and HUD Compositor
echo Academic Standard: IIT Guwahati Computer Architecture Laboratory
echo Assignee: Sarthak Khot (s.khot@iitg.ac.in)
echo ==============================================================================

cd /d "%~dp0.."

if exist "C:\AMDDesignTools\2025.2\Vivado\bin\xvlog.bat" (
    set "PATH=C:\AMDDesignTools\2025.2\Vivado\bin;!PATH!"
)

where xvlog >nul 2>nul
if %errorlevel% equ 0 (
    echo [FOUND] AMD Vivado Simulator toolchain detected.
    echo Running xvlog / xelab / xsim pipeline...

    call xvlog -i rtl/video rtl/video/split_screen_mux.v rtl/video/vga_controller.v tb/tb_vga_controller.v > vivado_vga_compile.log 2>&1
    if !errorlevel! neq 0 (
        echo [ERROR] xvlog compilation failed. See vivado_vga_compile.log
        type vivado_vga_compile.log
        exit /b 1
    )

    call xelab -top tb_vga_controller -snapshot tb_vga_snap -timescale 1ns/1ps > vivado_vga_elab.log 2>&1
    if !errorlevel! neq 0 (
        echo [ERROR] xelab elaboration failed. See vivado_vga_elab.log
        type vivado_vga_elab.log
        exit /b 1
    )

    call xsim tb_vga_snap -R
    exit /b %errorlevel%
)

where iverilog >nul 2>nul
if %errorlevel% equ 0 (
    echo [FOUND] Icarus Verilog toolchain detected in PATH.
    echo Compiling and running simulation with iverilog / vvp...

    iverilog -g2012 -I rtl/video -o sim_vga.vvp rtl/video/split_screen_mux.v rtl/video/vga_controller.v tb/tb_vga_controller.v
    if !errorlevel! neq 0 (
        echo [ERROR] iverilog compilation failed!
        exit /b 1
    )

    vvp sim_vga.vvp
    del sim_vga.vvp >nul 2>&1
    exit /b %errorlevel%
)

echo [SIMULATOR NOTICE] Neither AMD Vivado (xvlog) nor Icarus Verilog (iverilog) was found in active PATH.
exit /b 1
