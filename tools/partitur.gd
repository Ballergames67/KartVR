extends RefCounted
## Liest .noten-Dateien, prüft sie und rechnet sie in Töne um.
##
## Aufbau einer Datei:
##   titel: Name          tempo: Schläge pro Minute     schlaege: Schläge pro Takt
##   swing: 0.5 gerade bis 0.67 Triole                  hall: 0 bis 1
##   stimme melodie: floete laut=0.8 seite=-0.2 oktave=5 echo=0.2
##   ablauf: A A B A
##   [A]
##   akkorde | C | Am7 | F G | C |      ein oder mehrere gleich lange Akkorde pro Takt
##   melodie | c5 e5 g5 - | ... |       die Zeichen eines Takts teilen ihn gleichmäßig auf
##
## Zeichen: c4 fis5 bb4 = Note mit Oktave (is/# hoch, b tief), + verbindet gleichzeitige Noten,
##   - hält den letzten Ton, . ist Pause, [a b] teilt einen Platz weiter auf, a*4 wiederholt im Platz,
##   ! betont, 1 3 5 7 8 10 12 = Akkordstufen, x = ganzer Akkord. Hat eine Zeile weniger Takte, wiederholt sie sich.
## Schlagzeug: k Bass, s Snare, h Hi-Hat, o offen, c Klatschen, t m f Toms, u Konga tief, i Konga hoch,
##   w Shaker, j Schellen, r Rim, b Kuhglocke, z Becken.

const STEPS := {"c": 0, "d": 2, "e": 4, "f": 5, "g": 7, "a": 9, "h": 11, "b": 11}
const CHORDS := {"": [0, 4, 7], "m": [0, 3, 7], "7": [0, 4, 7, 10], "m7": [0, 3, 7, 10], "maj7": [0, 4, 7, 11], "sus4": [0, 5, 7], "sus2": [0, 2, 7],
	"dim": [0, 3, 6], "6": [0, 4, 7, 9], "m6": [0, 3, 7, 9], "add9": [0, 4, 7, 14], "5": [0, 7, 12], "aug": [0, 4, 8]}
const NAMES: Array[String] = ["c", "cis", "d", "dis", "e", "f", "fis", "g", "gis", "a", "ais", "h"]

var title := ""
var tempo := 120.0
var beats := 4
var swing := 0.5
var reverb := 0.2
var voices := {}      ## Name -> {instrument, laut, seite, oktave, echo}
var order: Array[String] = []
var sections := {}    ## Name -> {Stimme -> Array[String] Takte}
var problems: Array[String] = []
## Fertige Töne: [Stimme, Start in Schlägen, Länge, Ton (MIDI) oder Schlagzeugzeichen, Stärke]
var notes: Array[Array] = []
## Akkorde: [Start, Länge, Töne]
var chords: Array[Array] = []
var length := 0.0


func read(path: String) -> void:
	var section := ""
	var line_number := 0
	for raw in FileAccess.get_file_as_string(path).split("\n"):
		line_number += 1
		var line := raw.get_slice("//", 0).strip_edges()
		if line == "":
			continue
		if line.begins_with("[") and line.ends_with("]") and "|" not in line:
			section = line.trim_prefix("[").trim_suffix("]")
			sections[section] = {}
		elif "|" in line:
			var name := line.get_slice("|", 0).strip_edges()
			var bars: Array[String] = []
			for bar in line.substr(line.find("|") + 1).trim_suffix("|").split("|"):
				bars.append(bar.strip_edges())
			if name != "akkorde" and not voices.has(name):
				problems.append("Zeile %d: unbekannte Stimme %s" % [line_number, name])
			if sections[section].has(name):
				sections[section][name].append_array(bars)
			else:
				sections[section][name] = bars
		else:
			_read_head(line, line_number)
	_unfold()


func _read_head(line: String, line_number: int) -> void:
	var key := line.get_slice(":", 0).strip_edges()
	var value := line.substr(line.find(":") + 1).strip_edges()
	match key:
		"titel": title = value
		"tempo": tempo = value.to_float()
		"schlaege": beats = value.to_int()
		"swing": swing = value.to_float()
		"hall": reverb = value.to_float()
		"ablauf": order.assign(value.split(" ", false))
		_:
			if not key.begins_with("stimme "):
				problems.append("Zeile %d: unverständlich" % line_number)
				return
			var voice := {instrument = value.get_slice(" ", 0), laut = 0.7, seite = 0.0, oktave = 4, echo = 0.0}
			for option in value.split(" ", false).slice(1):
				voice[option.get_slice("=", 0)] = option.get_slice("=", 1).to_float()
			voices[key.trim_prefix("stimme ")] = voice


func _unfold() -> void:
	var start := 0.0
	for name in order:
		if not sections.has(name):
			problems.append("Teil %s fehlt" % name)
			continue
		var section: Dictionary = sections[name]
		var bars: int = section.akkorde.size()
		var bar_chords: Array = []
		for bar in bars:
			var list := []
			var words: PackedStringArray = section.akkorde[bar].split(" ", false)
			for i in words.size():
				var chord := _chord(words[i])
				var at := start + bar * beats + float(i) * beats / words.size()
				list.append([at, float(beats) / words.size(), chord])
				chords.append(list[-1])
			bar_chords.append(list)
		for voice: String in section:
			if voice == "akkorde":
				continue
			var lines: Array = section[voice]
			if bars % lines.size() != 0:
				problems.append("Teil %s: %s hat %d Takte, die Akkorde %d" % [name, voice, lines.size(), bars])
			for bar in bars:
				_fill(voice, _split(lines[bar % lines.size()]), start + bar * beats, beats, bar_chords[bar])
		start += bars * beats
	length = start


## Zerlegt einen Takt in Zeichen, Gruppen in Klammern bleiben zusammen.
func _split(text: String) -> PackedStringArray:
	var out := PackedStringArray()
	var depth := 0
	var word := ""
	for letter in text:
		if letter == "[":
			depth += 1
		elif letter == "]":
			depth -= 1
		if letter == " " and depth == 0:
			if word != "":
				out.append(word)
			word = ""
		else:
			word += letter
	if word != "":
		out.append(word)
	if depth != 0:
		problems.append("Klammer nicht geschlossen: " + text)
	return out


func _fill(voice: String, words: PackedStringArray, start: float, span: float, bar_chords: Array) -> void:
	var step := span / words.size()
	for i in words.size():
		var at := start + i * step
		var word := words[i]
		if word.begins_with("[") and word.ends_with("]"):
			_fill(voice, _split(word.substr(1, word.length() - 2)), at, step, bar_chords)
		elif "*" in word:
			var times := word.substr(word.rfind("*") + 1).to_int()
			var inner := PackedStringArray()
			for k in times:
				inner.append(word.substr(0, word.rfind("*")))
			_fill(voice, inner, at, step, bar_chords)
		elif word == "-":
			for k in range(notes.size() - 1, maxi(-1, notes.size() - 8), -1):
				if notes[k][0] != voice:
					break
				if is_equal_approx(notes[k][1] + notes[k][2], at):
					notes[k][2] += step
		elif word != ".":
			var strong := word.ends_with("!")
			_add(voice, word.trim_suffix("!"), at, step, 1.0 if strong else 0.78, bar_chords)


func _add(voice: String, word: String, at: float, step: float, force: float, bar_chords: Array) -> void:
	var info: Dictionary = voices.get(voice, {})
	if info.is_empty():
		return
	if info.instrument == "schlagzeug":
		for letter in word:
			if letter not in "kshoctmfuiwjrbz":
				problems.append("Unbekanntes Schlagzeug: " + word)
			notes.append([voice, at, step, letter, force])
		return
	var chord: Array = [0, 4, 7]
	for entry: Array in bar_chords:
		if at >= entry[0] - 0.001:
			chord = entry[2]
	var base := 12 * (int(info.oktave) + 1)
	if word == "x":
		for tone: int in chord.slice(1) if chord.size() > 4 else chord:
			notes.append([voice, at, step, base + tone, force])
	elif word.is_valid_int():
		var degree := word.to_int()
		var index: int = {1: 0, 3: 1, 5: 2, 7: 3}.get((degree - 1) % 7 + 1, -1)
		if index < 0:
			problems.append("Unbekannte Stufe: " + word)
			return
		# Ohne Septime im Akkord ist die 7 die Oktave.
		var root: int = chord[0]
		var tone: int = chord[index] if index < chord.size() else root + 12
		notes.append([voice, at, step, base + tone + 12 * ((degree - 1) / 7), force])
	else:
		for name in word.split("+"):
			var pitch := pitch_of(name)
			if pitch < 0:
				problems.append("Unbekannte Note: " + name)
			else:
				notes.append([voice, at, step, pitch, force])


static func pitch_of(name: String) -> int:
	if name.length() < 2 or not STEPS.has(name[0]) or not name[-1].is_valid_int():
		return -1
	var pitch: int = STEPS[name[0]] + 12 * (name[-1].to_int() + 1)
	match name.substr(1, name.length() - 2):
		"": return pitch
		"is", "#": return pitch + 1
		"b", "es", "s": return pitch - 1
	return -1


func _chord(word: String) -> Array:
	var root: int = STEPS.get(word[0].to_lower(), -1)
	var rest := word.substr(1)
	if rest.begins_with("#"):
		root += 1
		rest = rest.substr(1)
	elif rest.begins_with("b"):
		root -= 1
		rest = rest.substr(1)
	if root < 0 or not CHORDS.has(rest):
		problems.append("Unbekannter Akkord: " + word)
		return [0, 4, 7]
	# Grundtöne ab G aufwärts eine Oktave tiefer, so bleiben die Lagen beisammen.
	if root >= 7:
		root -= 12
	return CHORDS[rest].map(func(tone: int) -> int: return root + tone)


static func note_name(pitch: int) -> String:
	return NAMES[pitch % 12] + str(pitch / 12 - 1)


func chord_at(beat: float) -> Array:
	for entry in chords:
		if beat >= entry[0] - 0.001 and beat < entry[0] + entry[1] - 0.001:
			return entry[2]
	return []


## Sucht betonte oder lange Melodietöne, die sich mit dem Akkord reiben.
func check(voice: String) -> Array[String]:
	var found: Array[String] = []
	for note in notes:
		if note[0] != voice or note[3] is String:
			continue
		var on_beat: bool = is_zero_approx(fmod(note[1], 1.0))
		if note[2] < 1.0 and not (on_beat and note[2] >= 0.75):
			continue
		var tones := chord_at(note[1]).map(func(t: int) -> int: return posmod(t, 12))
		var pitch: int = note[3] % 12
		if pitch in tones:
			continue
		for tone: int in tones:
			if posmod(pitch - tone, 12) in [1, 6]:
				found.append("Takt %d, Schlag %.2f: %s (%.2f Schläge) reibt sich mit %s" % [int(note[1]) / beats + 1, fmod(note[1], beats) + 1, note_name(note[3]), note[2], NAMES[tone]])
	return found
