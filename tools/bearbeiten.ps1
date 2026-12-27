# Öffnet das Projekt in Godot.
param([string]$Ordner = "$env:USERPROFILE\KartVR-Werkzeuge")
$Godot = "$Ordner\godot\Godot_v4.7.2-stable_win64.exe"
if (-not (Test-Path $Godot)) { Write-Host 'Erst Einrichten.cmd starten.' -ForegroundColor Yellow; exit 1 }
Start-Process $Godot -ArgumentList '--editor', '--path', "`"$(Split-Path $PSScriptRoot)`""
