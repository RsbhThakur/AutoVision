@echo off
setlocal enabledelayedexpansion

REM ==============================================================================
REM AutoVision-RISC-V: One-Click Full Physical Implementation & Bitstream Runner
REM Work Package: [WP-17][SYNTH] Vivado Synthesis, Place & Route & Timing Closure
REM Target FPGA: AMD Xilinx Artix-7 XC7A100T-1CSG324C (Digilent Nexys A7-100T)
REM Academic Standard: IIT Guwahati Advanced Computer Architecture (10/10 Target)
REM ==============================================================================

echo ==============================================================================
echo [AUTIVISION-CI] Launching Full Physical Implementation and 50 MHz Timing Closure
echo Academic Standard: IIT Guwahati Computer Architecture Laboratory
echo ==============================================================================

cd /d "%~dp0.."

set VIVADO_CMD=
where vivado >nul 2>nul
if %errorlevel% equ 0 (
    set "VIVADO_CMD=vivado"
) else if exist "C:\AMDDesignTools\2025.2\Vivado\bin\vivado.bat" (
    set "VIVADO_CMD=C:\AMDDesignTools\2025.2\Vivado\bin\vivado.bat"
) else if exist "D:\AMDDesignTools\2025.2\Vivado\bin\vivado.bat" (
    set "VIVADO_CMD=D:\AMDDesignTools\2025.2\Vivado\bin\vivado.bat"
) else if exist "C:\Xilinx\Vivado\2025.2\bin\vivado.bat" (
    set "VIVADO_CMD=C:\Xilinx\Vivado\2025.2\bin\vivado.bat"
)

if not defined VIVADO_CMD (
    echo [ERROR] AMD Vivado toolchain not found in PATH or standard installation directories.
    echo Please ensure AMD Vivado 2025.2 is installed.
    exit /b 1
)

echo [FOUND] AMD Vivado detected: %VIVADO_CMD%
echo Executing non-project mode batch physical synthesis pipeline...
echo.

call "%VIVADO_CMD%" -mode batch -source scripts/build_bitstream.tcl -notrace -log build_bitstream.log -journal build_bitstream.jou
if !errorlevel! neq 0 (
    echo [ERROR] Vivado implementation failed! Review build_bitstream.log for details.
    exit /b !errorlevel!
)

echo.
echo ==============================================================================
echo [SUCCESS] Bitstream generation and 50 MHz timing sign-off completed!
echo Output bitstream: build\autovision_top_nexys.bit
echo Timing summary:   reports\timing_summary.rpt
echo Utilization:      reports\utilization.rpt
echo ==============================================================================
exit /b 0
