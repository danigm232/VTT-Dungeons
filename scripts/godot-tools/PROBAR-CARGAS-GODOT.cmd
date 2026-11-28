@echo off
setlocal
cd /d "%~dp0..\.."
call "%~dp0ABRIR-PECIO-GODOT.cmd" --headless --editor --import --quit
call "%~dp0ABRIR-PECIO-GODOT.cmd" -- --loading-review
