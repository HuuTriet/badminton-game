@echo off
setlocal
set "GODOT_EXE="
if defined GODOT_BIN if exist "%GODOT_BIN%" set "GODOT_EXE=%GODOT_BIN%"
if not defined GODOT_EXE if exist "%LOCALAPPDATA%\Microsoft\WinGet\Links\godot.exe" set "GODOT_EXE=%LOCALAPPDATA%\Microsoft\WinGet\Links\godot.exe"
if not defined GODOT_EXE (
    for /f "delims=" %%I in ('where godot 2^>nul') do if not defined GODOT_EXE set "GODOT_EXE=%%I"
)
if not defined GODOT_EXE (
    echo [ERROR] Khong tim thay Godot 4.8. Cai bang: winget install GodotEngine.GodotEngine
    echo         Hoac dat bien moi truong GODOT_BIN tro toi file godot.exe.
    pause
    exit /b 1
)
"%GODOT_EXE%" --path "%~dp0." --resolution 1180x540 -- --platform=mobile
