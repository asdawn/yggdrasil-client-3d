@echo off
setlocal
set "engine=%GODOT_BIN%"
if not defined engine set "engine=%~dp0..\..\..\builds\toolchain\godot\Godot_v4.4.1-stable_win64.exe"
if not exist "%engine%" set "engine=godot"
"%engine%" --path "%~dp0." --script ../../tools/careers/studio.gd
exit /b %errorlevel%
