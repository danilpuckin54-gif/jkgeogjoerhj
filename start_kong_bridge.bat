@echo off
cd /d "%~dp0"
py -3 kong_bridge.py
if errorlevel 1 (
  echo.
  echo Не удалось запустить Python. Установи Python 3 и попробуй снова.
  pause
)
