@echo off
rem Baut build\KartVR.apk aus dem aktuellen Stand.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\bauen.ps1" %*
if errorlevel 1 echo Es gab ein Problem, siehe oben.
pause
