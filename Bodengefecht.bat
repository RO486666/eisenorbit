@echo off
setlocal
cd /d "%~dp0"
set "GODOT=%~dp0build\Godot_v4.7.2-stable_win64.exe"
if not exist "%GODOT%" (
 echo Bitte Godot_v4.7.2-stable_win64.exe in den Unterordner build legen.
 pause
 exit /b 1
)
if /i "%~1"=="test" goto test
start "" "%GODOT%" --path "%~dp0tools\boden" res://gefecht.tscn
exit /b
:test
start "" /wait "%GODOT%" --headless --path "%~dp0tools\boden" res://gefecht.tscn --quit-after 6
exit /b %errorlevel%
