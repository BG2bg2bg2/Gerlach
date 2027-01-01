@echo off
setlocal
cd /d "%~dp0"
set "ENGINE=Godot-4.7.2-voxel\godot.windows.editor.x86_64.exe"
set "GODOT="
if exist "%~d0\Programming\Tools\%ENGINE%" set "GODOT=%~d0\Programming\Tools\%ENGINE%"
if exist "%~dp0..\..\Tools\%ENGINE%" set "GODOT=%~dp0..\..\Tools\%ENGINE%"
if exist "%~dp0tools\%ENGINE%" set "GODOT=%~dp0tools\%ENGINE%"
if defined DINO_GODOT if exist "%DINO_GODOT%" set "GODOT=%DINO_GODOT%"
if not defined GODOT goto missing
if not exist "%~dp0.godot\global_script_class_cache.cfg" (
  echo Getting the game ready. This happens once and takes a few seconds...
  "%GODOT%" --headless --path "%CD%" --import >nul 2>&1
)
if /i "%~1"=="test" goto test
start "Dino Space Game" "%GODOT%" --path "%CD%"
exit /b 0

:test
"%GODOT%" --headless --path "%CD%" --script res://tests/rules_test.gd
if errorlevel 1 exit /b 1
"%GODOT%" --headless --path "%CD%" -- --playtest
exit /b %errorlevel%

:missing
echo.
echo   Dino Space Game cannot start: the game engine is missing.
echo.
echo   It needs Godot 4.7.2 with Voxel Tools 1.7 built in.
echo   1. Get it from https://github.com/Zylann/godot_voxel/releases
echo      (the Windows editor for Godot 4.7.2)
echo   2. Unzip it into this folder:
echo      %~dp0tools\Godot-4.7.2-voxel
echo   3. Start this file again.
echo.
pause
exit /b 1
