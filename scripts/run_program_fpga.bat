@echo off
setlocal enabledelayedexpansion

REM ==============================================================================
REM AutoVision-RISC-V: One-Click Nexys A7-100T FPGA JTAG Programming Script
REM Target FPGA: AMD Xilinx Artix-7 XC7A100T-1CSG324C
REM Academic Standard: IIT Guwahati Advanced Computer Architecture (10/10 Target)
REM ==============================================================================

echo ==============================================================================
echo [AUTIVISION-HW] Programming Nexys A7-100T FPGA Board via Vivado JTAG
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
    exit /b 1
)

echo [FOUND] AMD Vivado detected: %VIVADO_CMD%
echo Programming FPGA bitstream via JTAG...
echo.

call "%VIVADO_CMD%" -mode batch -source scripts/program_fpga.tcl -notrace -log program_fpga.log -journal program_fpga.jou
if !errorlevel! neq 0 (
    echo.
    echo [ERROR] FPGA programming failed! Please check cable connection and power switch.
    exit /b !errorlevel!
)

echo.
echo ==============================================================================
echo [SUCCESS] Nexys A7-100T FPGA programmed and verified successfully!
echo ==============================================================================
exit /b 0
