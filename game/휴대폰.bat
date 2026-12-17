@echo off
chcp 65001 >nul
set "GODOT=C:\Program Files (x86)\Steam\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe"
if exist "%GODOT%" (
  echo Building...
  if not exist "%~dp0export\web" mkdir "%~dp0export\web"
  "%GODOT%" --headless --path "%~dp0." --export-release Web export/web/index.html >nul 2>&1
)
node "%~dp0..\tools\phone.cjs" %*
pause
