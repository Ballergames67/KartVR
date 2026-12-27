# Baut build\KartVR.apk aus dem aktuellen Stand.
param([string]$Ordner = "$env:USERPROFILE\KartVR-Werkzeuge")
$ErrorActionPreference = 'Stop'
$Projekt = Split-Path $PSScriptRoot
$Godot = "$Ordner\godot\Godot_v4.7.2-stable_win64.exe"
if (-not (Test-Path $Godot)) { Write-Host 'Erst Einrichten.cmd starten.' -ForegroundColor Yellow; exit 1 }
$env:JAVA_HOME = "$Ordner\jdk\17"
$env:ANDROID_HOME = "$Ordner\sdk"
$env:GODOT_ANDROID_KEYSTORE_RELEASE_PATH = "$Ordner\debug.keystore"
$env:GODOT_ANDROID_KEYSTORE_RELEASE_USER = 'androiddebugkey'
$env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD = 'android'
New-Item -ItemType Directory -Force "$Projekt\build" | Out-Null
$App = "$Projekt\build\KartVR.apk"

function Start-Godot($Protokoll, $Teile) {
	$p = Start-Process $Godot -ArgumentList (@('--headless', '--path', "`"$Projekt`"", '--xr-mode', 'off') + $Teile) -NoNewWindow -PassThru -RedirectStandardOutput "$Projekt\build\$Protokoll.log" -RedirectStandardError "$Projekt\build\$Protokoll-fehler.log"
	# Nicht -Wait: das würde auch auf den Gradle-Dienst warten, der noch Stunden im Hintergrund bleibt
	[void]$p.Handle
	$p.WaitForExit()
	return $p.ExitCode
}

Write-Host 'Lese das Projekt ein ...'
[void](Start-Godot 'import' @('--import'))
Write-Host 'Baue die App. Beim ersten Mal dauert das einige Minuten ...'
$start = Get-Date
$teile = @('--export-release', '"Quest 3"', 'build/KartVR.apk')
if (-not (Test-Path "$Projekt\android\build\build.gradle")) { $teile = @('--install-android-build-template') + $teile }
$code = Start-Godot 'bau' $teile
if ($code -ne 0 -or -not (Test-Path $App) -or (Get-Item $App).LastWriteTime -lt $start) {
	Write-Host "Der Bau ist fehlgeschlagen (Code $code). Die letzten Meldungen:" -ForegroundColor Red
	Get-Content "$Projekt\build\bau.log", "$Projekt\build\bau-fehler.log" | Where-Object { $_ -match 'error|failed|wrong|fehl' } | Select-Object -Last 15
	exit 1
}
Write-Host ("Fertig: build\KartVR.apk ({0:N0} MB). Weiter mit Auf-Quest-installieren.cmd." -f ((Get-Item $App).Length / 1MB)) -ForegroundColor Green
