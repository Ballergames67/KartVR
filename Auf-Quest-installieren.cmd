@echo off
rem Installiert KartVR auf den per USB angeschlossenen Brillen und startet das Spiel.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\installieren.ps1" %*
if errorlevel 1 echo Es gab ein Problem, siehe oben.
pause
