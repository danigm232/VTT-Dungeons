@echo off
setlocal
cd /d "%~dp0"
set "DUNGEONS_COMBAT_LAB=1"
set "DUNGEONS_TABLE_PORT=48967"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\start-godot-table.ps1"
if errorlevel 1 pause
