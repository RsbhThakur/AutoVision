@echo off
setlocal enabledelayedexpansion

REM ==============================================================================
REM AutoVision-RISC-V: One-Click Full-System Integrated SoC Simulation Runner
REM Work Package: [WP-16][VERIF] Integrated SoC Testbench
REM Target FPGA: AMD Xilinx Artix-7 XC7A100T-1CSG324C
REM Academic Standard: IIT Guwahati Advanced Computer Architecture (10/10 Target)
REM ==============================================================================

echo ==============================================================================
echo [AUTIVISION-CI] Launching Full-System Integrated AutoVision SoC Verification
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
    
    call "%VIVADO_BIN%xvlog.bat" -sv -i rtl/core -i rtl/accelerators -i rtl/soc -i rtl/video rtl/core/alu.v rtl/core/divider.v rtl/core/hazard_unit.v rtl/core/id_ex_stage.v rtl/core/if_stage.v rtl/core/multiplier.v rtl/core/riscv_core.v rtl/core/wb_stage.v rtl/accelerators/conv2d_engine.v rtl/accelerators/conv2d_line_buffer.v rtl/accelerators/edge_classifier.v rtl/accelerators/v2x_cipher.v rtl/video/frame_buffer.v rtl/video/split_screen_mux.v rtl/video/vga_controller.v rtl/soc/actuator_controller.v rtl/soc/seven_seg_driver.v rtl/soc/uart_transceiver.v rtl/soc/mmio_crossbar.v rtl/soc/autovision_soc.v tb/tb_autovision_soc.v > vivado_soc_compile.log 2>&1
    if !errorlevel! neq 0 (
        echo [ERROR] xvlog compilation failed. See vivado_soc_compile.log
        type vivado_soc_compile.log
        exit /b 1
    )
    
    call "%VIVADO_BIN%xelab.bat" -top tb_autovision_soc -snapshot tb_soc_snap -timescale 1ns/1ps > vivado_soc_elab.log 2>&1
    if !errorlevel! neq 0 (
        echo [ERROR] xelab elaboration failed. See vivado_soc_elab.log
        type vivado_soc_elab.log
        exit /b 1
    )
    
    call "%VIVADO_BIN%xsim.bat" tb_soc_snap -R
    exit /b !errorlevel!
)

where iverilog >nul 2>nul
if %errorlevel% equ 0 (
    echo [FOUND] Icarus Verilog toolchain detected.
    iverilog -g2012 -I rtl/core -I rtl/accelerators -I rtl/soc -I rtl/video -o sim_soc.vvp rtl/core/alu.v rtl/core/divider.v rtl/core/hazard_unit.v rtl/core/id_ex_stage.v rtl/core/if_stage.v rtl/core/multiplier.v rtl/core/riscv_core.v rtl/core/wb_stage.v rtl/accelerators/conv2d_engine.v rtl/accelerators/conv2d_line_buffer.v rtl/accelerators/edge_classifier.v rtl/accelerators/v2x_cipher.v rtl/video/frame_buffer.v rtl/video/split_screen_mux.v rtl/video/vga_controller.v rtl/soc/actuator_controller.v rtl/soc/seven_seg_driver.v rtl/soc/uart_transceiver.v rtl/soc/mmio_crossbar.v rtl/soc/autovision_soc.v tb/tb_autovision_soc.v
    if !errorlevel! neq 0 exit /b 1
    vvp sim_soc.vvp
    exit /b %errorlevel%
)

echo [FALLBACK] Direct hardware simulation runner:
python scripts/cycle_sim_hardware.py
exit /b %errorlevel%
