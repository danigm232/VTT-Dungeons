@echo off
setlocal
title Dungeons VTT - Las Cuevas de Pleamar (Godot 4.7.2 Forward+)
set "PLEAMAR_PROJECT=%~dp0..\..\prototypes\godot-retiro"
set "GODOT_EXE="
for /d %%D in ("%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_*") do (
  if exist "%%~fD\Godot_v4.7.2-stable_win64.exe" set "GODOT_EXE=%%~fD\Godot_v4.7.2-stable_win64.exe"
)
if not defined GODOT_EXE for %%G in (godot.exe) do set "GODOT_EXE=%%~$PATH:G"
if not defined GODOT_EXE (
  echo [ERROR] No se ha encontrado Godot 4.7.2 en el equipo.
  pause
  exit /b 1
)
echo Iniciando Las Cuevas de Pleamar (F1: Jugador ^| F2: DM ^| F3: Proyector ^| M en DM: Alternar Pleamar/Bajamar)...
"%GODOT_EXE%" --path "%PLEAMAR_PROJECT%" --windowed --resolution 1600x900 res://scenes/pleamar_coves.tscn -- --role=dm %*
exit /b %ERRORLEVEL%
