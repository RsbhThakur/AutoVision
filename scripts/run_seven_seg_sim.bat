@echo off
setlocal enabledelayedexpansion

REM ==============================================================================
REM AutoVision-RISC-V: One-Click Hardware Simulation Runner for SoC Peripherals
REM Work Package: [WP-13][SOC] 7-Segment Telemetry and Actuator Controllers
REM Assignee: Sarthak Khot (s.khot@iitg.ac.in)
REM Target FPGA: AMD Xilinx Artix-7 XC7A100T-1CSG324C
REM Academic Standard: IIT Guwahati Advanced Computer Architecture (10/10 Target)
REM ==============================================================================

echo ==============================================================================
echo [AUTIVISION-CI] Launching Verification for 7-Segment and Actuator Controllers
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
    echo Running xvlog / xelab / xsim pipeline for 7-Segment Driver...

    call xvlog -i rtl/soc rtl/soc/seven_seg_driver.v tb/tb_seven_seg_driver.v > vivado_7seg_compile.log 2>&1
    if !errorlevel! neq 0 (
        echo [ERROR] xvlog 7-Segment compilation failed.
        type vivado_7seg_compile.log
        exit /b 1
    )

    call xelab -top tb_seven_seg_driver -snapshot tb_7seg_snap -timescale 1ns/1ps > vivado_7seg_elab.log 2>&1
    if !errorlevel! neq 0 (
        echo [ERROR] xelab 7-Segment elaboration failed.
        type vivado_7seg_elab.log
        exit /b 1
    )

    call xsim tb_7seg_snap -R
    if !errorlevel! neq 0 exit /b !errorlevel!

    echo.
    echo Running xvlog / xelab / xsim pipeline for Actuator Controller...
    call xvlog -i rtl/soc rtl/soc/actuator_controller.v tb/tb_actuator_controller.v > vivado_act_compile.log 2>&1
    if !errorlevel! neq 0 (
        echo [ERROR] xvlog Actuator compilation failed.
        type vivado_act_compile.log
        exit /b 1
    )

    call xelab -top tb_actuator_controller -snapshot tb_act_snap -timescale 1ns/1ps > vivado_act_elab.log 2>&1
    if !errorlevel! neq 0 (
        echo [ERROR] xelab Actuator elaboration failed.
        type vivado_act_elab.log
        exit /b 1
    )

    call xsim tb_act_snap -R
    exit /b %errorlevel%
)

where iverilog >nul 2>nul
if %errorlevel% equ 0 (
    echo [FOUND] Icarus Verilog toolchain detected in PATH.
    echo Compiling and running simulations with iverilog / vvp...

    iverilog -g2012 -I rtl/soc -o sim_7seg.vvp rtl/soc/seven_seg_driver.v tb/tb_seven_seg_driver.v
    vvp sim_7seg.vvp
    del sim_7seg.vvp >nul 2>&1

    iverilog -g2012 -I rtl/soc -o sim_act.vvp rtl/soc/actuator_controller.v tb/tb_actuator_controller.v
    vvp sim_act.vvp
    del sim_act.vvp >nul 2>&1
    exit /b 0
)

echo [SIMULATOR NOTICE] Neither AMD Vivado (xvlog) nor Icarus Verilog (iverilog) was found in active PATH.
exit /b 1
