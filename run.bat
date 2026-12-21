@echo off
setlocal
cd /d "%~dp0"
if "%GODOT%"=="" set "GODOT=%USERPROFILE%\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe"
if not exist "%GODOT%" (
  echo Godot 4.7 not found: "%GODOT%"
  echo Set the GODOT environment variable to your Godot exe, then run this file again.
  pause
  exit /b 1
)
start "" "%GODOT%" --path . --resolution 1280x720
