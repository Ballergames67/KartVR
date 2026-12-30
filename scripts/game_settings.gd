class_name GameSettings
## Einstellungen, gespeichert in user://settings.cfg.

const PATH := "user://settings.cfg"

## Die starke Hand wirft Items und bedient das Menü, die andere lenkt.
static var strong_hand_right := true
## Gegen Übelkeit: 0 aus, 1 normal, 2 stark. Ab 1 bleibt der Horizont waagerecht, der Rand des Blickfelds
## wird bei viel Bewegung dunkler und die Straße am Kart ruhiger. Siehe ComfortView und Kart.
static var comfort := 1
## 0 = ruhig, 1 = normal, 2 = direkt
static var steering := 1
## true = Wurfbewegung zählt, bei ruhiger Hand gilt der Zielbogen. false = immer der Zielbogen.
static var swing_throw := true
## Lenkt geworfene Items leicht zum Gegner in Wurfrichtung.
static var aim_help := true
static var sound := true
## Lautstärke der Musik: 0 aus, 1 leise, 2 normal, 3 laut
static var music := 2
## 0 = Kart, 1 = Motorrad
static var vehicle := 0
## Aussehen: Fahrzeug 0 bis 8 (KartModel.body_name) und Figur (Characters.ALL)
static var body := 0
static var character := 0
## Rückspiegel in der Mitte (Außenspiegel bleiben immer)
static var mirror := true
## Alle Klassen ohne Goldpokale freigeben, siehe SpeedClass
static var all_classes := false
static var last_address := ""
## Sprachchat im Browser: 0 aus, 1 immer an, 2 nur mit gedrückter Taste, und wie laut die anderen sind (0 bis 3). Siehe Voice
static var voice := 1
static var voice_volume := 2
## Bildrate der Brille. Für 90 reicht der Grafikchip der Quest 3 nicht.
static var refresh_rate := 72.0


static func load_file() -> void:
	var file := ConfigFile.new()
	if file.load(PATH) != OK:
		return
	strong_hand_right = file.get_value("vr", "strong_hand_right", true)
	comfort = clampi(file.get_value("vr", "comfort", 1), 0, 2)
	steering = clampi(file.get_value("vr", "steering", 1), 0, 2)
	swing_throw = file.get_value("vr", "swing", true)
	aim_help = file.get_value("vr", "aim_help", true)
	sound = file.get_value("vr", "sound", true)
	mirror = file.get_value("vr", "mirror", true)
	all_classes = file.get_value("race", "all_classes", false)
	music = clampi(file.get_value("vr", "music", 2), 0, 3)
	body = clampi(file.get_value("look", "body", 0), 0, KartModel.body_count() - 1)
	character = clampi(file.get_value("look", "character", 0), 0, Characters.ALL.size() - 1)
	vehicle = int(KartModel.is_bike(body))
	last_address = file.get_value("net", "last_address", "")
	voice = clampi(file.get_value("net", "voice", 1), 0, 2)
	voice_volume = clampi(file.get_value("net", "voice_volume", 2), 0, 3)
	Net.choice = clampi(file.get_value("race", "track", 0), -1, TrackList.ALL.size() - 1)
	Net.bots = clampi(file.get_value("race", "bots", 7), 0, Net.MAX_PLAYERS - 1)
	Net.level = clampi(file.get_value("race", "level", 1), 0, 2)
	Net.laps = clampi(file.get_value("race", "laps", 3), 1, 5)
	Net.engine = SpeedClass.allowed(file.get_value("race", "engine", SpeedClass.STANDARD))


static func save_file() -> void:
	var file := ConfigFile.new()
	file.set_value("vr", "strong_hand_right", strong_hand_right)
	file.set_value("vr", "comfort", comfort)
	file.set_value("vr", "steering", steering)
	file.set_value("vr", "swing", swing_throw)
	file.set_value("vr", "aim_help", aim_help)
	file.set_value("vr", "sound", sound)
	file.set_value("vr", "mirror", mirror)
	file.set_value("vr", "music", music)
	file.set_value("vr", "vehicle", vehicle)
	file.set_value("look", "body", body)
	file.set_value("look", "character", character)
	file.set_value("net", "last_address", last_address)
	file.set_value("net", "voice", voice)
	file.set_value("net", "voice_volume", voice_volume)
	file.set_value("race", "track", Net.choice)
	file.set_value("race", "bots", Net.bots)
	file.set_value("race", "level", Net.level)
	file.set_value("race", "laps", Net.laps)
	file.set_value("race", "engine", Net.engine)
	file.set_value("race", "all_classes", all_classes)
	file.save(PATH)
