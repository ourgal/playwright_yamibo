@echo off
rem Daily sign-in launcher for Windows Task Scheduler. Log kept next to this file.
cd /d "%~dp0"
echo ==== %DATE% %TIME% ==== >> signin.log
call make signin-all >> signin.log 2>&1
echo ==== exit %ERRORLEVEL% ==== >> signin.log
