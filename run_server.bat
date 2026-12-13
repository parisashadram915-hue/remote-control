@echo off
REM Remote Control Server - Windows Launcher
REM Run this on your Windows computer to start the server

echo ╔══════════════════════════════════════════════════════════╗
echo ║           Remote Control Server v1.0.0                   ║
echo ║         Windows Keyboard/Mouse Simulator                 ║
echo ╚══════════════════════════════════════════════════════════╝
echo.

REM Check if Dart is available
where dart >nul 2>nul
if %errorlevel% neq 0 (
    echo ERROR: Dart SDK not found in PATH
    echo Please install Flutter/Dart SDK and add to PATH
    echo Download from: https://flutter.dev/docs/get-started/install/windows
    pause
    exit /b 1
)

REM Get local IP address
for /f "tokens=2 delims=[]" %%a in ('ping -n 1 -4 "%computername%" ^| find "["') do set LOCAL_IP=%%a

echo Starting server...
echo.
echo Your computer's IP address: %LOCAL_IP%
echo Server will be available at: http://%LOCAL_IP%:8080
echo WebSocket endpoint: ws://%LOCAL_IP%:8080/ws
echo.
echo Share this IP with your phone app to connect.
echo.
echo Press Ctrl+C to stop the server.
echo.

REM Run the server
dart run bin/server.dart --host 0.0.0.0 --port 8080 --no-auth

echo.
echo Server stopped.
pause