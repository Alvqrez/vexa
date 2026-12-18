@echo off
chcp 65001 >nul
title Vexa Intelligence
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\vexa_intelligence.ps1" %*
set "codigo=%errorlevel%"
echo.
pause
exit /b %codigo%
