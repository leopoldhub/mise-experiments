@echo off
setlocal
rem This script belongs to the adopted checkout, even for an isolated enrollment.
for %%I in ("%~dp0..") do set "MISE_CONFIG_DIR=%%~fI"
cd /d "%USERPROFILE%" || exit /b 1
mise bootstrap --update --yes
exit /b %errorlevel%
