extends RefCounted
## Rechnet eine Partitur in Klang um. Alle Instrumente sind berechnet, es gibt keine Aufnahmen.

const RATE := 32000
const TABLE := 2048
## obertoene: Stärke der Teiltöne, dumpf: wie schnell sie im Ausklang verschwinden (Sekunden, 0 = nie).
## an/aus: Ein- und Ausschwingen, klingt: Ausklingzeit (0 = Ton bleibt stehen), schweb: Verstimmung, vib: Vibrato.
const SOUNDS := {
	"floete": {obertoene = [1, 0.28, 0.12, 0.04], an = 0.045, aus = 0.1, klingt = 0.0, schweb = 0.0, vib = 0.006, dumpf = 0.0},
	"pfeife": {obertoene = [1, 0.1, 0.05], an = 0.025, aus = 0.08, klingt = 0.0, schweb = 0.0, vib = 0.008, dumpf = 0.0},
	"marimba": {obertoene = [1, 0.05, 0.02, 0.35, 0, 0, 0, 0, 0.0, 0.12], an = 0.002, aus = 0.12, klingt = 0.3, schweb = 0.0, vib = 0.0, dumpf = 0.05},
	"steel": {obertoene = [1, 0.7, 0.22, 0.16, 0.08, 0.05], an = 0.004, aus = 0.15, klingt = 0.42, schweb = 0.003, vib = 0.004, dumpf = 0.14},
	"glocke": {obertoene = [1, 0, 0.32, 0, 0, 0.16, 0, 0, 0, 0, 0.07], an = 0.002, aus = 0.5, klingt = 0.75, schweb = 0.0015, vib = 0.0, dumpf = 0.18},
	"spieluhr": {obertoene = [1, 0.12, 0, 0, 0.2, 0, 0, 0.1], an = 0.001, aus = 0.4, klingt = 0.5, schweb = 0.0, vib = 0.0, dumpf = 0.12},
	"zupf": {obertoene = [1, 0.8, 0.6, 0.5, 0.36, 0.28, 0.2, 0.16, 0.1, 0.08], an = 0.002, aus = 0.08, klingt = 0.32, schweb = 0.0, vib = 0.0, dumpf = 0.07},
	"blech": {obertoene = [1, 0.95, 0.85, 0.66, 0.5, 0.38, 0.28, 0.2, 0.14, 0.1, 0.07], an = 0.022, aus = 0.07, klingt = 0.0, schweb = 0.002, vib = 0.004, dumpf = 0.5},
	"saege": {obertoene = [1, 0.5, 0.33, 0.25, 0.2, 0.16, 0.14, 0.12, 0.11, 0.1, 0.08, 0.07, 0.06], an = 0.008, aus = 0.14, klingt = 0.0, schweb = 0.006, vib = 0.004, dumpf = 0.45},
	"rechteck": {obertoene = [0.7, 0.5, 0.23, 0, 0.14, 0.17, 0.1, 0, 0.08, 0.1], an = 0.003, aus = 0.05, klingt = 0.9, schweb = 0.0, vib = 0.003, dumpf = 0.0},
	"flaeche": {obertoene = [1, 0.42, 0.24, 0.13, 0.08, 0.05], an = 0.22, aus = 0.45, klingt = 0.0, schweb = 0.005, vib = 0.0, dumpf = 0.0},
	"chor": {obertoene = [1, 0.55, 0.4, 0.12, 0.05, 0.08], an = 0.11, aus = 0.3, klingt = 0.0, schweb = 0.004, vib = 0.006, dumpf = 0.0},
	"bass": {obertoene = [1, 0.55, 0.28, 0.14, 0.07], an = 0.005, aus = 0.06, klingt = 0.7, schweb = 0.0, vib = 0.0, dumpf = 0.16},
	"synthbass": {obertoene = [1, 0.7, 0.5, 0.4, 0.32, 0.26, 0.2, 0.16, 0.12, 0.1], an = 0.003, aus = 0.05, klingt = 1.2, schweb = 0.003, vib = 0.0, dumpf = 0.09},
}

var _tables := {}
var _cache := {}
var _random := RandomNumberGenerator.new()


## Liefert [links, rechts] als nahtlose Schleife.
func render(score: RefCounted) -> Array[PackedFloat32Array]:
	_random.seed = 7
	var per_beat := 60.0 / float(score.tempo)
	var count := int(score.length * per_beat * RATE)
	var tail := RATE * 2
	var left := PackedFloat32Array()
	var right := PackedFloat32Array()
	left.resize(count + tail)
	right.resize(count + tail)
	for note: Array in score.notes:
		var voice: Dictionary = score.voices[note[0]]
		var drums: bool = note[3] is String
		var wave := _drum(note[3]) if drums else _tone(voice.instrument, note[3], note[2] * per_beat * 0.94)
		var at := int(_swung(note[1], score.swing) * per_beat * RATE)
		var gain: float = voice.laut * note[4] * 0.3
		var side: float = voice.seite
		if drums:
			side += {"h": 0.25, "o": 0.25, "w": -0.3, "i": 0.2, "u": -0.15, "t": 0.3, "f": -0.3, "j": -0.2}.get(note[3], 0.0)
		_mix(left, right, wave, at, gain, side)
		if voice.echo > 0.0:
			_mix(left, right, wave, at + int(0.75 * per_beat * RATE), gain * voice.echo, -side + 0.3)
			_mix(left, right, wave, at + int(1.5 * per_beat * RATE), gain * voice.echo * voice.echo, side - 0.3)
	# Was über das Ende hinaus klingt, gehört an den Anfang der Schleife.
	for i in tail:
		left[i] += left[count + i]
		right[i] += right[count + i]
	left.resize(count)
	right.resize(count)
	if score.reverb > 0.0:
		_add_reverb(left, right, score.reverb)
	_level(left, right)
	return [left, right]


static func _swung(beat: float, swing: float) -> float:
	var whole := floorf(beat + 0.0001)
	var part := maxf(0.0, beat - whole)
	return whole + (part * 2.0 * swing if part < 0.5 else swing + (part - 0.5) * 2.0 * (1.0 - swing))


static func _mix(left: PackedFloat32Array, right: PackedFloat32Array, wave: PackedFloat32Array, at: int, gain: float, side: float) -> void:
	var a := gain * sqrt(clampf(0.5 - side * 0.5, 0.0, 1.0)) * 1.4
	var b := gain * sqrt(clampf(0.5 + side * 0.5, 0.0, 1.0)) * 1.4
	for i in mini(wave.size(), left.size() - at):
		var value := wave[i]
		left[at + i] += value * a
		right[at + i] += value * b


## Eine Schwingung als Tabelle, ohne Teiltöne oberhalb der Hörgrenze.
func _table(name: String, pitch: int, dull: bool) -> PackedFloat32Array:
	var key := "%s %d %s" % [name, pitch, dull]
	if _tables.has(key):
		return _tables[key]
	var table := PackedFloat32Array()
	table.resize(TABLE)
	var strengths: Array = SOUNDS[name].obertoene
	var hertz := 440.0 * pow(2.0, (pitch - 69) / 12.0)
	for n in strengths.size():
		if strengths[n] == 0 or hertz * (n + 1) > RATE * 0.42:
			continue
		var strength := float(strengths[n]) * (pow(0.45, n) if dull else 1.0)
		for i in TABLE:
			table[i] += strength * sin(TAU * i * (n + 1) / TABLE)
	var peak := 0.0
	for value in table:
		peak = maxf(peak, absf(value))
	for i in TABLE:
		table[i] /= maxf(peak, 0.001)
	_tables[key] = table
	return table


func _tone(name: String, pitch: int, seconds: float) -> PackedFloat32Array:
	var key := "%s %d %d" % [name, pitch, roundi(seconds * 1000)]
	if _cache.has(key):
		return _cache[key]
	var sound: Dictionary = SOUNDS[name]
	var bright := _table(name, pitch, false)
	var dull := _table(name, pitch, true)
	var hertz := 440.0 * pow(2.0, (pitch - 69) / 12.0)
	var step := hertz * TABLE / RATE
	var gate := int(seconds * RATE)
	# Angeschlagenes klingt über das Notenende hinaus aus.
	var release: float = sound.aus
	var count := gate + int(release * RATE)
	var wave := PackedFloat32Array()
	wave.resize(count)
	var phase := 0.0
	var phase2 := 700.0
	var fade: float = exp(-1.0 / (sound.klingt * RATE)) if sound.klingt > 0.0 else 1.0
	var darken: float = exp(-1.0 / (sound.dumpf * RATE)) if sound.dumpf > 0.0 else 1.0
	var level := 1.0
	var shine := 1.0
	var attack := maxi(1, int(sound.an * RATE))
	var detune: float = 1.0 + sound.schweb
	var second := 0.45 if sound.schweb > 0.0 else 0.0
	var wobble := 1.0
	for i in count:
		if sound.vib > 0.0 and i % 64 == 0:
			var t := float(i) / RATE
			wobble = 1.0 + sound.vib * sin(TAU * 5.4 * t) * clampf((t - 0.15) * 4.0, 0.0, 1.0)
		phase += step * wobble
		var k := int(phase) & (TABLE - 1)
		var value := dull[k] + (bright[k] - dull[k]) * shine
		if second > 0.0:
			phase2 += step * detune * wobble
			k = int(phase2) & (TABLE - 1)
			value += second * (dull[k] + (bright[k] - dull[k]) * shine)
		var gain := level
		if i < attack:
			gain *= float(i) / attack
		if i > gate:
			gain *= 1.0 - float(i - gate) / (count - gate)
		wave[i] = value * gain
		level *= fade
		shine *= darken
	_cache[key] = wave
	return wave


func _drum(kind: String) -> PackedFloat32Array:
	if _cache.has(kind):
		return _cache[kind]
	# [Sekunden, Ton von, Ton bis, Tempo des Abfalls, Rauschanteil, Rauschen hell (0 bis 1), Ausklang, Lautstärke]
	var info: Array = {
		"k": [0.32, 150, 46, 28.0, 0.03, 0.2, 0.1, 1.25], "s": [0.24, 230, 170, 20.0, 0.72, 0.55, 0.065, 0.85], "c": [0.22, 0, 0, 1.0, 1.0, 0.7, 0.055, 0.8],
		"h": [0.07, 0, 0, 1.0, 1.0, 0.97, 0.016, 0.38], "o": [0.32, 0, 0, 1.0, 1.0, 0.95, 0.09, 0.34], "w": [0.1, 0, 0, 1.0, 1.0, 0.9, 0.028, 0.3],
		"t": [0.35, 260, 170, 12.0, 0.06, 0.3, 0.11, 0.9], "m": [0.4, 190, 120, 12.0, 0.06, 0.3, 0.13, 0.95], "f": [0.5, 130, 78, 12.0, 0.06, 0.3, 0.16, 1.05],
		"u": [0.3, 215, 190, 25.0, 0.05, 0.4, 0.09, 0.8], "i": [0.22, 340, 310, 25.0, 0.07, 0.5, 0.06, 0.7], "r": [0.08, 1700, 1500, 30.0, 0.25, 0.7, 0.014, 0.6],
		"b": [0.25, 835, 835, 1.0, 0.0, 0.5, 0.07, 0.35], "j": [0.16, 5200, 5200, 1.0, 0.75, 0.98, 0.045, 0.3], "z": [1.5, 0, 0, 1.0, 1.0, 0.9, 0.42, 0.4]}[kind]
	var count := int(info[0] * RATE)
	var wave := PackedFloat32Array()
	wave.resize(count)
	var phase := 0.0
	var low := 0.0
	for i in count:
		var t := float(i) / RATE
		var hertz: float = lerpf(info[2], info[1], exp(-t * info[3]))
		phase += TAU * hertz / RATE
		var noise := _random.randf_range(-1.0, 1.0)
		# Dunkles Rauschen ist geglättet, helles ist der Rest davon.
		low += (noise - low) * 0.35
		var hiss: float = lerpf(low * 1.6, noise - low, info[5])
		var value: float = (sin(phase) + (0.6 * sin(phase * 1.48) if kind == "b" else 0.0)) * (1.0 - info[4]) if info[1] > 0 else 0.0
		var gain: float = exp(-t / info[6]) * minf(1.0, i / 24.0) * minf(1.0, (count - i) / 200.0)
		if kind == "c": # Mehrere Hände klatschen nie ganz gleichzeitig.
			gain *= 1.0 if t > 0.024 else 0.35 + 0.65 * float(fmod(t, 0.009) < 0.004)
		wave[i] = (value + hiss * info[4]) * gain * info[7]
	_cache[kind] = wave
	return wave


## Kleiner Raum aus vier Echos. Läuft mit Vorlauf, damit die Schleife nahtlos bleibt.
func _add_reverb(left: PackedFloat32Array, right: PackedFloat32Array, amount: float) -> void:
	var sizes := [1187, 1361, 1523, 1733]
	var a := PackedFloat32Array()
	var b := PackedFloat32Array()
	var c := PackedFloat32Array()
	var d := PackedFloat32Array()
	a.resize(sizes[0])
	b.resize(sizes[1])
	c.resize(sizes[2])
	d.resize(sizes[3])
	var count := left.size()
	var lead := mini(RATE * 2, count)
	var soft := 0.0
	var dry := PackedFloat32Array()
	dry.resize(count)
	for i in count:
		dry[i] = (left[i] + right[i]) * 0.5
	for i in range(-lead, count):
		var ia := posmod(i, sizes[0])
		var ib := posmod(i, sizes[1])
		var ic := posmod(i, sizes[2])
		var id := posmod(i, sizes[3])
		var input := dry[i if i >= 0 else count + i]
		soft += (input - soft) * 0.4
		var va := a[ia]
		var vb := b[ib]
		var vc := c[ic]
		var vd := d[id]
		a[ia] = soft + va * 0.79
		b[ib] = soft + vb * 0.77
		c[ic] = soft + vc * 0.75
		d[id] = soft + vd * 0.73
		if i >= 0:
			left[i] += (va + vc - vb * 0.5) * amount * 0.35
			right[i] += (vb + vd - vc * 0.5) * amount * 0.35


## Alle Stücke gleich laut, Spitzen weich begrenzt.
func _level(left: PackedFloat32Array, right: PackedFloat32Array) -> void:
	var sum := 0.0
	for i in range(0, left.size(), 7):
		sum += left[i] * left[i] + right[i] * right[i]
	var gain := 0.17 / maxf(sqrt(sum / (left.size() / 7.0 * 2.0)), 0.0001)
	for i in left.size():
		left[i] = tanh(left[i] * gain * 1.1) * 0.92
		right[i] = tanh(right[i] * gain * 1.1) * 0.92
