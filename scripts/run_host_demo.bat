@echo off
setlocal enabledelayedexpansion

REM ==============================================================================
REM AutoVision-RISC-V: One-Click Host PC Live ADAS Perception Dashboard Launcher
REM Script: run_host_demo.bat
REM Work Package: [WP-18][FW] Live Demonstration Suite
REM Target FPGA: AMD Xilinx Artix-7 XC7A100T-1CSG324C (Nexys A7-100T)
REM Academic Standard: IIT Guwahati Advanced Computer Architecture (10/10 Target)
REM ==============================================================================

echo ==============================================================================
echo [AUTOVISION-DEMO] Launching Live ADAS Perception Dashboard and Streaming Bridge
echo Academic Standard: IIT Guwahati Computer Architecture Laboratory
echo ==============================================================================

cd /d "%~dp0.."

where python >nul 2>nul
if %errorlevel% neq 0 (
    echo [ERROR] Python 3 not detected in PATH!
    exit /b 1
)

set PORT_ARG=
if not "%1"=="" (
    REM Check if %1 starts with COM or /dev
    echo %1 | findstr /i "COM /dev" >nul
    if !errorlevel! equ 0 (
        echo [HARDWARE MODE] Connecting to physical FPGA board on port %1...
        set PORT_ARG=--port %1
    )
)

if "%PORT_ARG%"=="" (
    echo [HARDWARE / AUTO-DETECT] Searching for Nexys A7 FPGA hardware on serial ports...
)

if exist assets\traffic_demo_drive.avi (
    set VIDEO_ARG=--video assets\traffic_demo_drive.avi
) else (
    set VIDEO_ARG=
)

python scripts\host_pc_demo.py %PORT_ARG% %VIDEO_ARG% %*
if %errorlevel% neq 0 (
    echo.
    echo [NOTE] Live GUI window closed or exited with code %errorlevel%.
)

exit /b 0
