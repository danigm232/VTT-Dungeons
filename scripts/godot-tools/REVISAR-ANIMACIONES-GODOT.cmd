@echo off
setlocal
for %%I in ("%~dp0..\..") do set "REPO_ROOT=%%~fI"
cd /d "%REPO_ROOT%"
set "GODOT_REVIEW_EXE="
set "GODOT_REVIEW_OPTIONS="
set "GODOT_REVIEW_TARGET=godot-pecio"

:parse_args
if "%~1"=="" goto find_godot
if /i "%~1"=="--check-only" set "GODOT_REVIEW_OPTIONS=--headless --check-only"
if /i "%~1"=="--retiro" set "GODOT_REVIEW_TARGET=godot-retiro"
if /i "%~1"=="--campamentos" set "GODOT_REVIEW_TARGET=godot-campamentos"
if /i "%~1"=="--pecio" set "GODOT_REVIEW_TARGET=godot-pecio"
shift /1
goto parse_args

:find_godot
for /d %%D in ("%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_*" "%USERPROFILE%\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_*") do (
    for %%F in ("%%~fD\Godot_v*_win64_console.exe") do (
        if not defined GODOT_REVIEW_EXE if exist "%%~fF" set "GODOT_REVIEW_EXE=%%~fF"
    )
)
if not defined GODOT_REVIEW_EXE for %%F in (godot.exe) do set "GODOT_REVIEW_EXE=%%~$PATH:F"
if not defined GODOT_REVIEW_EXE (
    echo No se encontro Godot 4. Abre el proyecto %GODOT_REVIEW_TARGET% y ejecuta loading/review_loading_frames.gd.
    pause
    exit /b 1
)

set "GODOT_REVIEW_PROJECT=%REPO_ROOT%\prototypes\%GODOT_REVIEW_TARGET%"
"%GODOT_REVIEW_EXE%" %GODOT_REVIEW_OPTIONS% --log-file "%GODOT_REVIEW_PROJECT%\.godot\review-animations.log" --disable-vsync --path "%GODOT_REVIEW_PROJECT%" --script res://loading/review_loading_frames.gd -- --loading-review
set "GODOT_REVIEW_EXIT=%errorlevel%"
if not "%GODOT_REVIEW_EXIT%"=="0" pause
exit /b %GODOT_REVIEW_EXIT%
