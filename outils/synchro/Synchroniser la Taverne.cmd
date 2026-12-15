@echo off
rem Synchroniser la Taverne : double-clic, jeu ferme, avant et apres chaque partie.
rem Pour un essai sans rien copier : ajouter -Essai a la fin de la ligne ci-dessous.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Synchroniser-Taverne.ps1" %*
echo.
pause
