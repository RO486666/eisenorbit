@echo off
setlocal
cd /d "%~dp0"
set "GODOT=%~dp0build\Godot_v4.7.2-stable_win64.exe"
if not exist "%GODOT%" (
 echo Bitte Godot_v4.7.2-stable_win64.exe in den Unterordner build legen.
 pause
 exit /b 1
)
rem Neue Bilder und Skripte einlesen, dauert nur beim ersten Mal laenger.
if not exist ".godot\imported" start "" /wait "%GODOT%" --headless --path "%~dp0." --import
start "" "%GODOT%" --path "%~dp0."
