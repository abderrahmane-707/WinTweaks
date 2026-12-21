@echo off
cd /d "%~dp0"

:: Check script path
set "PS1_FILE=Tweak.ps1"
if not exist "%PS1_FILE%" (
    echo %PS1_FILE%: NOT FOUND
    pause & exit /b 1
)

:: Check for administrator privileges
fltmc >nul 2>&1
if errorlevel 1 (
    echo %PS1_FILE% must be run with Administrator privileges
    echo Attempting to run it as an administrator...
    powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
    if errorlevel 1 (
        echo Failed to run as administrator
        pause
        exit /b 1
    )
)

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%PS1_FILE%"
exit /b
