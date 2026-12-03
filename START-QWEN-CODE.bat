@echo off
setlocal
where.exe pwsh.exe >nul 2>&1 || (
  echo PowerShell 7 is required.
  pause
  exit /b 1
)
if not exist "%~dp0Start-QwenCode.ps1" (
  echo Start-QwenCode.ps1 must be next to this BAT.
  pause
  exit /b 1
)
if /i "%~1"=="--resume" goto resume
pushd "%~dp0" || exit /b 1
if not "%~1"=="" (
  cd /d "%~1" || (
    echo Project folder not found.
    pause
    exit /b 1
  )
)
pwsh.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0Start-QwenCode.ps1"
set "result=%errorlevel%"
popd
if not "%result%"=="0" pause
exit /b %result%
:resume
pwsh.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0Start-QwenCode.ps1" --chat-recording --resume %2
exit /b %errorlevel%
