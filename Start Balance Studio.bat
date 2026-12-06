@echo off
setlocal
title Super Cute Pet - Balance Studio
cd /d "%~dp0"

python -c "import sys; sys.exit(0 if sys.version_info >= (3, 10) else 1)" >nul 2>&1
if not errorlevel 1 goto python
py -3 -c "import sys; sys.exit(0 if sys.version_info >= (3, 10) else 1)" >nul 2>&1
if not errorlevel 1 goto py
echo Python 3.10 or newer is required. Install Python and enable Add Python to PATH.
pause
exit /b 1

:python
echo Open http://127.0.0.1:8765 in your browser after the server starts.
echo Keep this window open. Press Ctrl+C to stop Balance Studio.
python tools\balance-editor\server.py %*
goto finished

:py
echo Open http://127.0.0.1:8765 in your browser after the server starts.
echo Keep this window open. Press Ctrl+C to stop Balance Studio.
py -3 tools\balance-editor\server.py %*

:finished
if not errorlevel 1 exit /b 0
echo.
echo Balance Studio could not start. Check the error above.
echo If the port is busy, close the previous Studio window or use --port 8766.
pause
exit /b 1
