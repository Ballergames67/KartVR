# Installiert KartVR auf allen per USB angeschlossenen Brillen und startet das Spiel.
# Genommen wird die neuere App: die selbst gebaute aus build\ oder die mitgelieferte aus fertig\.
param([string]$Ordner = "$env:USERPROFILE\KartVR-Werkzeuge")
$Projekt = Split-Path $PSScriptRoot
$App = Get-Item "$Projekt\build\KartVR.apk", "$Projekt\fertig\KartVR.apk" -ErrorAction SilentlyContinue | Sort-Object LastWriteTime | Select-Object -Last 1
if (-not $App) { Write-Host 'Keine App gefunden. Erst Bauen.cmd starten.' -ForegroundColor Yellow; exit 1 }
if ($App.Length -lt 1MB) {
	Write-Host "$($App.FullName) ist nur ein Platzhalter. Das passiert, wenn man das Projekt als ZIP lädt." -ForegroundColor Yellow
	Write-Host 'Entweder mit "git clone" holen, die Datei auf GitHub einzeln herunterladen oder Bauen.cmd starten.'
	exit 1
}
$Adb = "$Ordner\sdk\platform-tools\adb.exe"
# Wer Android Studio hat, braucht nichts zusätzlich zu laden.
$Vorhanden = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"
if (-not (Test-Path $Adb) -and (Test-Path $Vorhanden)) { $Adb = $Vorhanden }
if (-not (Test-Path $Adb)) { & "$PSScriptRoot\einrichten.ps1" -Ordner $Ordner -NurAdb }

Write-Host "App: $($App.FullName)"
Write-Host 'Warte auf die Quest. Kabel anschließen und in der Brille "USB-Debugging zulassen" bestätigen ...'
& $Adb start-server 2>$null
do {
	Start-Sleep 1
	$Brillen = @(& $Adb devices | Select-String '^(\S+)\s+device\s*$' | ForEach-Object { $_.Matches[0].Groups[1].Value })
} until ($Brillen.Count)
$Fehler = 0
foreach ($b in $Brillen) {
	Write-Host "Installiere auf $b ..."
	$antwort = (& $Adb -s $b install -r $App.FullName 2>&1 | Out-String)
	if ($antwort -match 'UPDATE_INCOMPATIBLE') {
		Write-Host 'Auf der Brille liegt ein KartVR, das auf einem anderen PC gebaut wurde. Es muss vorher weg.' -ForegroundColor Yellow
		if ((Read-Host 'Altes KartVR entfernen? Die Spieleinstellungen auf der Brille gehen dabei verloren (j/n)') -ne 'j') { $Fehler++; continue }
		& $Adb -s $b uninstall com.kartvr.game | Out-Null
		$antwort = (& $Adb -s $b install $App.FullName 2>&1 | Out-String)
	}
	if ($antwort -notmatch 'Success') { Write-Host "Installation fehlgeschlagen:`n$antwort" -ForegroundColor Red; $Fehler++; continue }
	& $Adb -s $b shell am start -n com.kartvr.game/com.godot.game.GodotAppLauncher | Out-Null
	Write-Host 'Fertig. KartVR liegt in der App-Übersicht unter Unbekannte Quellen.' -ForegroundColor Green
}
exit $Fehler
