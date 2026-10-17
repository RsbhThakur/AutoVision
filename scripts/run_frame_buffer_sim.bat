@echo off
setlocal enabledelayedexpansion

REM ==============================================================================
REM AutoVision-RISC-V: One-Click Hardware Simulation Runner for Frame Buffer
REM Work Package: [WP-10][VIDEO] Dual-Port Asynchronous Video Frame Store
REM Assignee: Sarthak Khot (s.khot@iitg.ac.in)
REM Target FPGA: AMD Xilinx Artix-7 XC7A100T-1CSG324C
REM Academic Standard: IIT Guwahati Advanced Computer Architecture (10/10 Target)
REM ==============================================================================

echo ==============================================================================
echo [AUTIVISION-CI] Launching Verification for Dual-Port Video Frame Buffer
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

    call xvlog -i rtl/video rtl/video/frame_buffer.v tb/tb_frame_buffer.v > vivado_fb_compile.log 2>&1
    if !errorlevel! neq 0 (
        echo [ERROR] xvlog compilation failed. See vivado_fb_compile.log
        type vivado_fb_compile.log
        exit /b 1
    )

    call xelab -top tb_frame_buffer -snapshot tb_fb_snap -timescale 1ns/1ps > vivado_fb_elab.log 2>&1
    if !errorlevel! neq 0 (
        echo [ERROR] xelab elaboration failed. See vivado_fb_elab.log
        type vivado_fb_elab.log
        exit /b 1
    )

    call xsim tb_fb_snap -R
    exit /b %errorlevel%
)

where iverilog >nul 2>nul
if %errorlevel% equ 0 (
    echo [FOUND] Icarus Verilog toolchain detected in PATH.
    echo Compiling and running simulation with iverilog / vvp...

    iverilog -g2012 -I rtl/video -o sim_fb.vvp rtl/video/frame_buffer.v tb/tb_frame_buffer.v
    if !errorlevel! neq 0 (
        echo [ERROR] iverilog compilation failed!
        exit /b 1
    )

    vvp sim_fb.vvp
    del sim_fb.vvp >nul 2>&1
    exit /b %errorlevel%
)

echo [SIMULATOR NOTICE] Neither AMD Vivado (xvlog) nor Icarus Verilog (iverilog) was found in active PATH.
exit /b 1
