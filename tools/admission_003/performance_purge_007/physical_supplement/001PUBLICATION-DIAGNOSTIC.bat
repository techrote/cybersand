@echo off
setlocal
set "PSModulePath="
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0Compare-Extras.ps1" -Choice publication-pair %*
set "cybersand_extra_exit=%errorlevel%"
if not "%cybersand_extra_exit%"=="0" pause
exit /b %cybersand_extra_exit%
