@echo off
setlocal
set "P1_PROJECT=%~dp0..\..\prototypes\godot-travel"
set "P1_GODOT="
for /d %%D in ("%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_*") do if exist "%%~fD\Godot_v4.7.2-stable_win64.exe" set "P1_GODOT=%%~fD\Godot_v4.7.2-stable_win64.exe"
if not defined P1_GODOT for %%G in (godot.exe) do set "P1_GODOT=%%~$PATH:G"
if not defined P1_GODOT (
  echo No se ha encontrado Godot 4.7.2. Abre prototypes\godot-travel con Godot y ejecuta scenes\p1_diorama.tscn.
  pause
  exit /b 1
)
if not exist "%P1_PROJECT%\.godot\global_script_class_cache.cfg" (
  "%P1_GODOT%" --headless --path "%P1_PROJECT%" --import
  if errorlevel 1 exit /b 1
)
"%P1_GODOT%" --path "%P1_PROJECT%" --rendering-driver d3d12 --windowed --resolution 1600x900 res://scenes/p1_diorama.tscn %*
exit /b %ERRORLEVEL%
