@echo off
rem Double-click to install or update Capybaras' Almanac in WoW: Forever.
if not exist "%~dp0Update-CapybarasAlmanac.ps1" (
    echo Please right-click the zip you downloaded, choose Extract All, then run this file from the extracted folder.
    echo.
    pause
    exit /b 1
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Update-CapybarasAlmanac.ps1" %*
echo.
pause
