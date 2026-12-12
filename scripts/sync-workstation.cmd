@echo off
setlocal
powershell.exe -NoProfile -NonInteractive -File "%~dp0sync-workstation.ps1"
exit /b %errorlevel%
