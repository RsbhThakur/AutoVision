@echo off
setlocal enabledelayedexpansion

REM ==============================================================================
REM AutoVision-RISC-V: One-Click 25-Cycle Hazard Waveform Simulation Runner
REM Work Package: [WP-16][VERIF]
REM Target FPGA: AMD Xilinx Artix-7 XC7A100T-1CSG324C
REM Academic Standard: IIT Guwahati Advanced Computer Architecture (10/10 Target)
REM ==============================================================================

echo ==============================================================================
echo [AUTIVISION-CI] Launching 25-Cycle Hazard Waveform Verification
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
    
    call "%VIVADO_BIN%xvlog.bat" -sv -i rtl/core rtl/core/alu.v rtl/core/divider.v rtl/core/hazard_unit.v rtl/core/id_ex_stage.v rtl/core/if_stage.v rtl/core/multiplier.v rtl/core/riscv_core.v rtl/core/wb_stage.v tb/tb_pipeline_25cycles.v > vivado_25c_compile.log 2>&1
    if !errorlevel! neq 0 (
        echo [ERROR] xvlog compilation failed.
        type vivado_25c_compile.log
        exit /b 1
    )
    
    call "%VIVADO_BIN%xelab.bat" -top tb_pipeline_25cycles -snapshot tb_25c_snap -timescale 1ns/1ps > vivado_25c_elab.log 2>&1
    if !errorlevel! neq 0 (
        echo [ERROR] xelab elaboration failed.
        type vivado_25c_elab.log
        exit /b 1
    )
    
    call "%VIVADO_BIN%xsim.bat" tb_25c_snap -R
    exit /b !errorlevel!
)

where iverilog >nul 2>nul
if %errorlevel% equ 0 (
    echo [FOUND] Icarus Verilog toolchain detected.
    iverilog -g2012 -I rtl/core -o sim_25c.vvp rtl/core/alu.v rtl/core/divider.v rtl/core/hazard_unit.v rtl/core/id_ex_stage.v rtl/core/if_stage.v rtl/core/multiplier.v rtl/core/riscv_core.v rtl/core/wb_stage.v tb/tb_pipeline_25cycles.v
    if !errorlevel! neq 0 exit /b 1
    vvp sim_25c.vvp
    exit /b %errorlevel%
)

echo [FALLBACK] Direct hardware simulation runner:
python scripts/cycle_sim_hardware.py
exit /b %errorlevel%
