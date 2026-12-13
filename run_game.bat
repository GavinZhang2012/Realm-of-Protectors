@echo off
rem Starts Realm of Protectors with the Godot 4.8 installed by winget.
set GODOT=%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.8-stable_win64.exe
if not exist "%GODOT%" (
  echo Godot 4.8 was not found. Install it with:  winget install GodotEngine.GodotEngine
  pause
  exit /b 1
)
start "" "%GODOT%" --path "%~dp0."
