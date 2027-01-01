@echo off
setlocal DisableDelayedExpansion
cd /d "%~dp0"
title CyberSand Web - Renaissance III
echo.
echo    CYBERSAND WEB    /    LOCAL PREVIEW
echo.
echo    1   Threaded        Native worker pool
echo    2   Compatibility   One simulation worker
echo    Q   Quit
echo.
choice /C 12Q /N /M "Choose 1, 2 or Q  "
if errorlevel 3 exit /b 0
if errorlevel 2 goto compatibility
if not errorlevel 1 exit /b 1
call "%~dp0CyberSand-Web-threaded\Open CyberSand.cmd" %*
exit /b %errorlevel%
:compatibility
call "%~dp0CyberSand-Web-compat\Open CyberSand.cmd" %*
exit /b %errorlevel%
