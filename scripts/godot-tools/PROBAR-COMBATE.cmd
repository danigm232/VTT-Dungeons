@echo off
setlocal
cd /d "%~dp0..\..\" || exit /b 1
node scripts\start-combat.mjs %1
if errorlevel 1 pause
