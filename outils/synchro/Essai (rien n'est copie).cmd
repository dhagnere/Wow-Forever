@echo off
rem Montre ce que ferait la synchronisation, sans rien copier.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Synchroniser-Taverne.ps1" -Essai
echo.
pause
