@echo off
set "GODOT=C:\Program Files (x86)\Steam\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe"
if not exist "%GODOT%" (echo Godot 4.8 was not found. Edit the path in this file. & pause & exit /b 1)
if not exist "%~dp0.godot" "%GODOT%" --headless --path "%~dp0." --import
start "" "%GODOT%" --path "%~dp0." -- toon
