@echo off
setlocal DisableDelayedExpansion
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -ExecutionPolicy RemoteSigned -File "%~dp0Health-Launcher.ps1" -Mode Analyze
set "RC=%ERRORLEVEL%"
if not "%RC%"=="0" echo Failed. If PowerShell blocked the script, see monitor.md; do not disable protection.
pause
exit /b %RC%
