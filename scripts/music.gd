extends Node
## Spielt die Musik über Szenenwechsel hinweg. Die Stücke entstehen mit tools/noten.gd aus den Dateien in music/.

const VOLUMES: Array[float] = [-80.0, -22.0, -15.0, -8.0]
## In der letzten Runde läuft alles so viel schneller (und dadurch etwas höher).
const HURRY := 1.16
## Lied je Pokal, dazu eigene Lieder für einzelne Strecken.
const CUP_SONGS: Array[String] = ["sonnenwiese", "palmenbucht", "wueste", "frostgipfel", "vulkanschlund", "gipfel", "neonstadt", "dschungeltempel", "bonbontal", "sternenbahn"]
const SONGS: Dictionary[String, String] = {kirschhain = "blueten", herbstwald = "gipfel", tulpenmuehlen = "rummel", piratenbucht = "seemann", klippen = "seemann",
	kaktuscanyon = "western", goldmine = "western", polarlicht = "sternenbahn", winterdorf = "schlitten", drachenhort = "geister", schmiede = "neonstadt",
	wolkenkloster = "blueten", kristallhoehle = "sternenbahn", containerhafen = "vulkanschlund", rummelplatz = "rummel",
	pilzwald = "bonbontal", geisterschloss = "geister", spielzeugkiste = "rummel", fruehstueck = "sonnenwiese", bibliothek = "geister", mondbasis = "neonstadt"}

var _player: AudioStreamPlayer
var _song := ""
var _goal_pitch := 1.0


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	_player = AudioStreamPlayer.new()
	_player.volume_db = -80.0
	add_child(_player)


func play(song: String) -> void:
	_goal_pitch = 1.0
	if song == _song:
		return
	_song = song
	_player.pitch_scale = 1.0
	_player.stop()
	var path := Web.file("music/%s.res" % song)
	if ResourceLoader.exists(path):
		_player.stream = load(path)


func song_of(track_id: String) -> String:
	return SONGS.get(track_id, CUP_SONGS[clampi(TrackList.cup_of(TrackList.find(track_id)), 0, CUP_SONGS.size() - 1)])


func hurry(on: bool) -> void:
	_goal_pitch = HURRY if on else 1.0


func _process(delta: float) -> void:
	# In der Pause leiser, im Hauptmenü nicht.
	var duck := 7.0 if get_tree().paused and _song != "menue" else 0.0
	if Voice.heard:
		duck += 6.0
	_player.volume_db = move_toward(_player.volume_db, VOLUMES[GameSettings.music] - duck, 60.0 * delta)
	_player.pitch_scale = move_toward(_player.pitch_scale, _goal_pitch, 0.12 * delta)
	var wanted := GameSettings.music > 0 and _player.stream != null
	if wanted and not _player.playing:
		_player.play()
	elif not wanted and _player.playing:
		_player.stop()
