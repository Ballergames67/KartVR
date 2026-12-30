class_name Voice
extends Node
## Sprachchat im Browser. Diese Seite sagt nur, wo die Mitspieler sitzen, Mikrofon und Ton macht web/kartstimme.js.
## Im Rennen wird leiser, wer weiter weg ist, und die Stimme kommt aus seiner Richtung. In Lobby und Ergebnis hört jeder jeden.
## Die Stimmen laufen über dieselbe direkte Leitung wie das Spiel, aber eigenständig: Ruckelt das Bild, stockt der Ton nicht.

const MODES: Array[String] = ["Aus", "Immer an", "Taste V halten"]
const VOLUMES: Array[String] = ["Aus", "Leise", "Normal", "Laut"]
const RATE := 30.0

## Wer gerade spricht, auch man selbst
static var talking: Array[int] = []
## Spricht jemand hörbar? Dann spielt die Musik leiser.
static var heard := false
## Mitspieler, die man selbst stummgeschaltet hat
static var muted: Dictionary[int, bool] = {}

signal talk_changed

var _wait := 0.0


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	# Erst nach dem Bild, dann stehen alle Fahrzeuge schon an ihrer neuen Stelle.
	process_priority = 100
	apply()


## Einstellungen weitergeben
static func apply() -> void:
	if Web.active():
		Web.js("KartStimme").setup(GameSettings.voice, GameSettings.voice_volume)


static func toggle_mute(id: int) -> void:
	if muted.has(id):
		muted.erase(id)
	else:
		muted[id] = true
	Web.js("KartStimme").mute(id, muted.has(id))


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 1.0 / RATE
	var now: Array[int] = []
	if Net.active:
		var voice := Web.js("KartStimme")
		voice.place(_places(), Web.in_vr())
		for word in (voice.talking() as String).split(" ", false):
			now.append(int(word) if word != "0" else Net.my_id())
		heard = voice.heard()
	else:
		heard = false
		muted.clear()
	if now != talking:
		talking = now
		talk_changed.emit()


## „ID:x,y,z“ je Mitspieler, von den eigenen Ohren aus gesehen. Ohne Ort hört man ihn überall.
func _places() -> String:
	var ears := get_viewport().get_camera_3d()
	var race := Net.race
	if not Net.in_race or not is_instance_valid(race) or not race.started or race.over or ears == null:
		return ""
	var to_ears := ears.global_transform.orthonormalized().affine_inverse()
	var words := PackedStringArray()
	for racer in race.racers:
		if racer.id > 0 and racer != race.kart:
			var at := to_ears * (racer.global_transform * Vector3(0, 1.2, 0))
			words.append("%d:%.2f,%.2f,%.2f" % [racer.id, at.x, at.y, at.z])
	return " ".join(words)
