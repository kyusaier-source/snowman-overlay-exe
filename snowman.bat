@echo off
title Snowman LIVE Overlay Local Server
cd /d "%~dp0"

echo Starting local server for Snowman LIVE Overlay...
echo Keep this window open while you stream. Press Ctrl+C to stop.
echo.
echo Control Panel URL (open in browser to control the overlay):
echo   Controls:    http://localhost:8000/index.html
echo.
echo TikTok LIVE Studio URLs:
echo   All-in-One:  http://localhost:8000/index.html?live=1
echo   Snowman:     http://localhost:8000/index.html?live=1^&view=snowman
echo   Alerts:      http://localhost:8000/index.html?live=1^&view=alerts
echo   Leaderboard: http://localhost:8000/index.html?live=1^&view=leaderboard
echo   Winner:      http://localhost:8000/index.html?live=1^&view=winner
echo.

if not exist "%~dp0snowman_server.ps1" (
    echo [ERROR] snowman_server.ps1 was not found in:
    echo   %~dp0
    echo Please place snowman_server.ps1 in the same folder as snowman.bat.
    echo.
    pause
    exit /b 1
)

powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0snowman_server.ps1"

echo.
echo Server stopped.
pause