extends SceneTree
## Notenwerkzeug für die Musik in music/*.noten (Schreibweise: siehe partitur.gd).
## Aufruf: godot --headless --path . --xr-mode off -s tools/noten.gd -- BEFEHL [Name ...]
##   pruefen   findet Schreibfehler und schräge Melodietöne
##   zeigen    malt die Noten als Bild nach music/bilder/NAME.png
##   bauen     rechnet die Musik und speichert music/NAME.res (für das Spiel)
##   anhoeren  wie bauen, legt zusätzlich music/bilder/NAME.wav zum Anhören ab

const Score := preload("res://tools/partitur.gd")
const Synth := preload("res://tools/klang.gd")
const TINTS: Array[Color] = [Color(1, 0.55, 0.15), Color(0.3, 0.7, 1), Color(0.4, 0.9, 0.45), Color(0.85, 0.45, 1), Color(1, 0.85, 0.3), Color(1, 0.4, 0.55), Color(0.5, 0.95, 0.9)]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var command := args[0] if not args.is_empty() else "pruefen"
	var names := Array(args.slice(1))
	if names.is_empty():
		for file in DirAccess.get_files_at("res://music"):
			if file.ends_with(".noten"):
				names.append(file.get_basename())
	for name: String in names:
		var score := Score.new()
		score.read("res://music/%s.noten" % name)
		_report(name, score)
		if command == "zeigen":
			_draw(name, score)
		elif command in ["bauen", "anhoeren"] and score.problems.is_empty():
			_build(name, score, command == "anhoeren")
	quit()


func _report(name: String, score: Score) -> void:
	print("%s: \"%s\", %d Takte, %.0f Sekunden, %d Töne" % [name, score.title, score.length / score.beats, score.length * 60.0 / score.tempo, score.notes.size()])
	for problem in score.problems:
		print("  FEHLER ", problem)
	for voice: String in score.voices:
		if voice.begins_with("melodie"):
			for clash in score.check(voice):
				print("  REIBUNG ", voice, " ", clash)


## Notenrolle: Zeit nach rechts, Tonhöhe nach oben, eine Farbe je Stimme, 16 Takte je Zeile.
func _draw(name: String, score: Score) -> void:
	var beat := 24
	var tone := 5
	var low := 28
	var high := 100
	var wide := score.beats * 16
	var rows := ceili(score.length / wide)
	var tall := (high - low) * tone + 24
	var image := Image.create(wide * beat, rows * tall, false, Image.FORMAT_RGB8)
	image.fill(Color(0.08, 0.09, 0.16))
	for row in rows:
		for b in wide:
			image.fill_rect(Rect2i(b * beat, row * tall, 2 if b % score.beats == 0 else 1, tall - 6), Color(0.3, 0.33, 0.5) if b % score.beats == 0 else Color(0.15, 0.17, 0.27))
	var order := score.voices.keys()
	for note: Array in score.notes:
		if note[3] is String:
			continue
		var x := int(fmod(note[1], wide) * beat)
		var y := int(note[1] / wide) * tall + (high - int(note[3])) * tone
		image.fill_rect(Rect2i(x + 1, y, maxi(3, int(note[2] * beat) - 2), tone), TINTS[order.find(note[0]) % TINTS.size()])
	DirAccess.make_dir_recursive_absolute("res://music/bilder")
	image.save_png("res://music/bilder/%s.png" % name)


func _build(name: String, score: Score, keep_wav: bool) -> void:
	var start := Time.get_ticks_msec()
	var sides := Synth.new().render(score)
	var count := sides[0].size()
	var peak := 0.0
	var data := PackedByteArray()
	data.resize(44 + count * 4)
	data.encode_u32(0, 0x46464952) # RIFF
	data.encode_u32(4, 36 + count * 4)
	data.encode_u32(8, 0x45564157) # WAVE
	data.encode_u32(12, 0x20746D66) # fmt
	data.encode_u32(16, 16)
	data.encode_u16(20, 1)
	data.encode_u16(22, 2)
	data.encode_u32(24, Synth.RATE)
	data.encode_u32(28, Synth.RATE * 4)
	data.encode_u16(32, 4)
	data.encode_u16(34, 16)
	data.encode_u32(36, 0x61746164) # data
	data.encode_u32(40, count * 4)
	for i in count:
		peak = maxf(peak, maxf(absf(sides[0][i]), absf(sides[1][i])))
		data.encode_s16(44 + i * 4, int(sides[0][i] * 32000.0))
		data.encode_s16(46 + i * 4, int(sides[1][i] * 32000.0))
	var song := AudioStreamWAV.load_from_buffer(data, {"compress/mode": 2})
	song.loop_mode = AudioStreamWAV.LOOP_FORWARD
	song.loop_begin = 0
	song.loop_end = count
	var error := ResourceSaver.save(song, "res://music/%s.res" % name, ResourceSaver.FLAG_COMPRESS)
	if keep_wav:
		DirAccess.make_dir_recursive_absolute("res://music/bilder")
		song = AudioStreamWAV.load_from_buffer(data, {})
		song.save_to_wav("res://music/bilder/%s.wav" % name)
	print("  gebaut in %.0f s, Spitze %.2f, Fehler %d" % [(Time.get_ticks_msec() - start) / 1000.0, peak, error])
