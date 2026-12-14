@echo off
setlocal
if defined GODOT_EXE goto run
for %%E in (godot.exe Godot_v4.7.2-stable_win64.exe Godot_v4.7.2-stable_win64_console.exe) do (
  for /f "delims=" %%G in ('where %%E 2^>nul') do if not defined GODOT_EXE set "GODOT_EXE=%%G"
)
if not defined GODOT_EXE (
  echo Abre project.godot con Godot 4.7.2 o define GODOT_EXE con la ruta del ejecutable.
  pause
  exit /b 1
)
:run
"%GODOT_EXE%" --path "%~dp0." %*
