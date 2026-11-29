@echo off
REM Double-click to install the Ukraine mod.
REM Runs Install-UkraineMod.ps1 next to it with ExecutionPolicy Bypass, so you do not have to
REM change any Windows security settings. CRLF line endings are deliberate: cmd.exe can misparse
REM batch files that use bare LF, especially where GOTO/labels are involved.
setlocal
cd /d "%~dp0"

REM Prefer the Windows PowerShell path. Fall back to whatever "powershell" resolves to.
set "PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if not exist "%PS%" set "PS=powershell"

"%PS%" -NoProfile -ExecutionPolicy Bypass -File "%~dp0Install-UkraineMod.ps1" %*
set "RC=%ERRORLEVEL%"

echo.
if not "%RC%"=="0" echo Installation did NOT complete. Read the messages above.
pause
exit /b %RC%
