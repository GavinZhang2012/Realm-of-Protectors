@echo off
rem ADMIN copy of Realm of Protectors (for testing).
rem Same game, but: infinite coins, every skin unlocked, an "Effects Lab" button on the menu
rem (Test Mode at level 15 with no cooldowns), and its own save file (user://profile_admin.cfg),
rem so your normal coins and skins are never touched.
set GODOT=%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.8-stable_win64.exe
if not exist "%GODOT%" (
  echo Godot 4.8 was not found. Install it with:  winget install GodotEngine.GodotEngine
  pause
  exit /b 1
)
start "" "%GODOT%" --path "%~dp0." -- --admin
