@echo off
setlocal
set "PSModulePath="
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0WaterLab-Compare.ps1" -VerifyOnly %*
set "cybersand_waterlab_exit=%errorlevel%"
if not "%cybersand_waterlab_exit%"=="0" pause
exit /b %cybersand_waterlab_exit%
