@echo off
if exist "%~dp0dist\NightOwl\NightOwl.exe" (
    start "" /D "%~dp0dist\NightOwl" "%~dp0dist\NightOwl\NightOwl.exe" %*
    exit /b 0
)
set "GODOT=C:\Tools\Godot\Godot_v4.7.2-stable_win64.exe"
if not exist "%GODOT%" (
    echo The exported game and Godot 4.7.2 are both missing.
    pause
    exit /b 1
)
start "" "%GODOT%" --path "%~dp0." %*
