@echo off
rem Einmalig auf einem neuen PC: laedt Godot, Java und das Android-SDK nach KartVR-Werkzeuge im Benutzerordner.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\einrichten.ps1" %*
if errorlevel 1 echo Es gab ein Problem, siehe oben.
pause
