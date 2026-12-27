# Lädt alles, was man zum Bearbeiten und Bauen von KartVR braucht, in einen eigenen Ordner.
# Nichts davon braucht Adminrechte. Löschen des Ordners entfernt alles wieder.
param([string]$Ordner = "$env:USERPROFILE\KartVR-Werkzeuge", [switch]$NurAdb)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = 'Tls12'

$Laden = "$Ordner\laden"
New-Item -ItemType Directory -Force $Ordner, $Laden, "$Ordner\sdk" | Out-Null

function Get-Datei($Url, $Name, $Art, $Summe) {
	$ziel = "$Laden\$Name"
	if ((Test-Path $ziel) -and $Summe -and (Get-FileHash $ziel -Algorithm $Art).Hash -eq $Summe) { return $ziel }
	Write-Host "  lade $Name ..."
	& curl.exe -L --fail --retry 3 --progress-bar -o "$ziel.teil" $Url
	if ($LASTEXITCODE -ne 0) { throw "Herunterladen fehlgeschlagen: $Url" }
	if ($Summe -and (Get-FileHash "$ziel.teil" -Algorithm $Art).Hash -ne $Summe) { throw "Die Datei $Name ist beschädigt oder verändert. Bitte noch einmal starten." }
	Move-Item -Force "$ziel.teil" $ziel
	return $ziel
}

# tar.exe gehört zu Windows 10 und 11 und ist viel schneller als Expand-Archive
function Expand-Datei($Archiv, $Ziel, $Teile) {
	New-Item -ItemType Directory -Force $Ziel | Out-Null
	& "$env:SystemRoot\System32\tar.exe" -xf $Archiv -C $Ziel @Teile
	if ($LASTEXITCODE -ne 0) { throw "Entpacken fehlgeschlagen: $Archiv" }
}

if (-not (Test-Path "$Ordner\sdk\platform-tools\adb.exe")) {
	Write-Host 'Verbindung zur Brille (adb)'
	Expand-Datei (Get-Datei 'https://dl.google.com/android/repository/platform-tools-latest-windows.zip' 'platform-tools.zip') "$Ordner\sdk"
}
if ($NurAdb) { return }

if (-not (Test-Path "$Ordner\sdk\licenses\android-sdk-license")) {
	Write-Host 'Für das Android-SDK verlangt Google die Zustimmung zu seinen Bedingungen:'
	Write-Host 'https://developer.android.com/studio/terms'
	if ((Read-Host 'Einverstanden? (j/n)') -ne 'j') { Write-Host 'Ohne Zustimmung lässt sich die App hier nicht bauen.' -ForegroundColor Yellow; exit 1 }
}

$frei = [math]::Round((Get-Item $Ordner).PSDrive.Free / 1GB)
if ($frei -lt 10) { Write-Host "Achtung: nur noch $frei GB frei, nötig sind rund 10 GB." -ForegroundColor Yellow }

$Godot = "$Ordner\godot"
if (-not (Test-Path "$Godot\Godot_v4.7.2-stable_win64.exe")) {
	Write-Host 'Godot 4.7.2 (82 MB)'
	Expand-Datei (Get-Datei 'https://github.com/godotengine/godot-builds/releases/download/4.7.2-stable/Godot_v4.7.2-stable_win64.exe.zip' 'godot.zip' SHA512 '83decd58fdf67b9d657958a1ae6bf1929c20785315a81effe245874cdc57acb709bf868e00778a96984338c1b29dafdb453c6847747694621c6ecf5da2259993') $Godot
}
# Mit dieser Datei behält dieses Godot seine Einstellungen im eigenen Ordner und lässt ein anderes Godot auf dem PC in Ruhe
if (-not (Test-Path "$Godot\_sc_")) { New-Item -ItemType File "$Godot\_sc_" | Out-Null }

$Vorlagen = "$Godot\editor_data\export_templates\4.7.2.stable"
if (-not (Test-Path "$Vorlagen\android_source.zip")) {
	Write-Host 'Godot-Exportvorlagen (1,3 GB, dauert am längsten)'
	$paket = Get-Datei 'https://github.com/godotengine/godot-builds/releases/download/4.7.2-stable/Godot_v4.7.2-stable_export_templates.tpz' 'templates.tpz' SHA512 'ca4d71c4d7b81dfc15d1a98baa07534aa95b03fdda78a0075b06672e1648d2e5f40980c9adc28d23e1b92e732ee7bf3461997aa804af74ec2fcd7a93ccb84079'
	Expand-Datei $paket "$Laden\vorlagen" @('templates/version.txt', 'templates/android_source.zip', 'templates/android_debug.apk', 'templates/android_release.apk')
	New-Item -ItemType Directory -Force $Vorlagen | Out-Null
	Move-Item -Force "$Laden\vorlagen\templates\*" $Vorlagen
}

if (-not (Test-Path "$Ordner\jdk\17\bin\java.exe")) {
	Write-Host 'Java 17 (182 MB)'
	Expand-Datei (Get-Datei 'https://github.com/adoptium/temurin17-binaries/releases/download/jdk-17.0.21.1%2B2/OpenJDK17U-jdk_x64_windows_hotspot_17.0.21.1_2.zip' 'jdk.zip' SHA256 'eafba0944f777abdc74d5aad16049c9b5a1275b6ce99e2939ba9f7f3e6f08c87') "$Ordner\jdk"
	Rename-Item (Get-ChildItem "$Ordner\jdk" -Directory -Filter 'jdk-17*' | Select-Object -First 1).FullName '17'
}
$env:JAVA_HOME = "$Ordner\jdk\17"

$Sdk = "$Ordner\sdk"
if (-not (Test-Path "$Sdk\cmdline-tools\latest\bin\sdkmanager.bat")) {
	Write-Host 'Android-Werkzeuge (142 MB)'
	Expand-Datei (Get-Datei 'https://dl.google.com/android/repository/commandlinetools-win-17093898_latest.zip' 'cmdline-tools.zip' SHA1 '967ec3b35648fec8bb5720e2745b04073767a1ce') "$Laden\cmd"
	New-Item -ItemType Directory -Force "$Sdk\cmdline-tools" | Out-Null
	Move-Item "$Laden\cmd\cmdline-tools" "$Sdk\cmdline-tools\latest"
}
if (-not ((Test-Path "$Sdk\platforms\android-36\android.jar") -and (Test-Path "$Sdk\build-tools\36.1.0\aapt2.exe") -and (Test-Path "$Sdk\ndk\29.0.14206865\source.properties"))) {
	Write-Host 'Android-SDK und NDK (rund 1 GB)'
	# Die Anführungszeichen müssen mit, sonst trennt Windows die Namen am Semikolon
	& "$Sdk\cmdline-tools\latest\bin\sdkmanager.bat" "--sdk_root=$Sdk" '"platforms;android-36"' '"build-tools;36.1.0"' '"ndk;29.0.14206865"'
	if (-not (Test-Path "$Sdk\platforms\android-36\android.jar")) { throw 'Das Android-SDK ist nicht vollständig. Bitte noch einmal starten.' }
}

# Eigener Testschlüssel zum Signieren. Wer den Schlüssel vom ersten PC hierher kopiert, kann dessen App auf der Brille aktualisieren.
$Schluessel = "$Ordner\debug.keystore"
$Vorhanden = "$env:APPDATA\Godot\keystores\debug.keystore"
if (-not (Test-Path $Schluessel)) {
	if (Test-Path $Vorhanden) { Copy-Item $Vorhanden $Schluessel }
	else { & "$env:JAVA_HOME\bin\keytool.exe" -genkeypair -keystore $Schluessel -storepass android -keypass android -alias androiddebugkey -dname 'CN=Android Debug,O=Android,C=US' -keyalg RSA -keysize 2048 -validity 10000 }
}

$Einstellungen = "$Godot\editor_data\editor_settings-4.7.tres"
if (-not (Test-Path $Einstellungen)) {
	$p = $Ordner.Replace('\', '/')
	$text = "[gd_resource type=`"EditorSettings`" format=3]`n`n[resource]`nexport/android/java_sdk_path = `"$p/jdk/17`"`nexport/android/android_sdk_path = `"$p/sdk`"`nexport/android/debug_keystore = `"$p/debug.keystore`"`nexport/android/debug_keystore_user = `"androiddebugkey`"`nexport/android/debug_keystore_pass = `"android`"`n"
	[IO.File]::WriteAllText($Einstellungen, $text)
}
Write-Host ''
Write-Host 'Fertig eingerichtet. Weiter mit Bearbeiten.cmd oder Bauen.cmd.' -ForegroundColor Green
