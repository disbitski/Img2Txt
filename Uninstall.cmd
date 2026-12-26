@echo off
rem Double-click to run.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0install.ps1" -Uninstall
if errorlevel 1 (pause & exit /b 1)

echo.
choice /M "Restart File Explorer now to see the change (closes open Explorer windows)"
if errorlevel 2 goto :eof
taskkill /f /im explorer.exe >nul
start "" explorer.exe
