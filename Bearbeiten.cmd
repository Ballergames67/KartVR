@echo off
rem Oeffnet das Projekt in Godot.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\bearbeiten.ps1" %*
if errorlevel 1 pause
