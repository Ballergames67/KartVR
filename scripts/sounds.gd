class_name Sounds
## Alle Geräusche werden beim Start berechnet, es gibt keine Tondateien.

const RATE := 22050
static var _cache: Dictionary[String, AudioStreamWAV] = {}


static func play(parent: Node, kind: String, volume := -8.0, pitch := 1.0) -> void:
	if not GameSettings.sound:
		return
	var player := AudioStreamPlayer.new()
	player.stream = stream(kind)
	player.volume_db = volume
	player.pitch_scale = pitch
	player.finished.connect(player.queue_free)
	parent.add_child(player)
	player.play()


static func stream(kind: String) -> AudioStreamWAV:
	if not _cache.has(kind):
		match kind:
			"click": _cache[kind] = _make(0.07, 900, 700, 0.1)
			"beep": _cache[kind] = _make(0.18, 520, 520, 0.0)
			"go": _cache[kind] = _make(0.45, 1040, 1040, 0.0)
			"item": _cache[kind] = _make(0.3, 500, 1500, 0.0)
			"ready": _cache[kind] = _make(0.16, 900, 1350, 0.0)
			"throw": _cache[kind] = _make(0.25, 700, 250, 0.35)
			"hit": _cache[kind] = _make(0.5, 420, 90, 0.3)
			"boost": _cache[kind] = _make(0.7, 160, 700, 0.55)
			"boom": _cache[kind] = _make(0.7, 140, 35, 0.75)
			"finish": _cache[kind] = _make(0.9, 660, 1320, 0.0)
			"fall": _cache[kind] = _make(0.95, 950, 170, 0.05)
			"ice": _cache[kind] = _make(0.45, 2300, 1500, 0.2)
			"whirl": _cache[kind] = _make(1.1, 240, 620, 0.75)
			"punch": _cache[kind] = _make(0.3, 260, 55, 0.4)
			"pull": _cache[kind] = _make(0.9, 180, 480, 0.08)
			"morph": _cache[kind] = _make(0.55, 320, 1500, 0.08)
			"morph_back": _cache[kind] = _make(0.45, 1200, 380, 0.08)
			"ring": _cache[kind] = _make(0.28, 1250, 1900, 0.0)
			"splash": _cache[kind] = _make(0.5, 700, 160, 0.85)
			"stampf": _cache[kind] = _make(0.55, 95, 30, 0.45)
			"zisch": _cache[kind] = _make(1.2, 420, 160, 0.9)
			"kling": _cache[kind] = _make(0.35, 1700, 2300, 0.15)
			"laser": _cache[kind] = _make(0.4, 1900, 320, 0.05)
			"wind": _cache[kind] = _make(2.4, 300, 200, 0.93)
			"clack": _cache[kind] = _make(0.12, 1500, 500, 0.25)
			"storm": _cache[kind] = _make(1.6, 70, 45, 0.7)
			"thunder": _cache[kind] = _make(1.0, 190, 30, 0.85)
			"rocket": _cache[kind] = _make(1.3, 110, 900, 0.6)
			"rainbow": _cache[kind] = _make(0.8, 700, 2100, 0.0)
			"warn": _cache[kind] = _make(0.11, 1180, 1180, 0.0)
			"skid": _cache[kind] = _skid()
			"engine": _cache[kind] = _engine()
			"horn": _cache[kind] = _horn()
			"air": _cache[kind] = _air()
	return _cache[kind]


## Ton, der von einer Höhe zur anderen gleitet, mit Rauschanteil und Ausklang.
static func _make(seconds: float, from: float, to: float, noise: float) -> AudioStreamWAV:
	var count := int(seconds * RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase := 0.0
	for i in count:
		var t := float(i) / count
		phase += TAU * lerpf(from, to, t) / RATE
		var tone := (sin(phase) + 0.35 * sin(phase * 2.0)) * 0.7
		var value := lerpf(tone, randf_range(-1.0, 1.0), noise) * pow(1.0 - t, 1.6) * minf(1.0, i / 90.0)
		data.encode_s16(i * 2, int(clampf(value, -1.0, 1.0) * 26000.0))
	return _wav(data)


static func _engine() -> AudioStreamWAV:
	# 10 volle Schwingungen, damit die Schleife nahtlos ist.
	var count := 2450
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var phase := TAU * 10.0 * i / count
		var value := sin(phase) * 0.6 + sin(phase * 2.0) * 0.3 + sin(phase * 3.0) * 0.15 + sin(phase * 0.5) * 0.25
		data.encode_s16(i * 2, int(value * 20000.0))
	var wav := _wav(data)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = count
	return wav


## Quietschende Reifen: zwei nahe beieinander liegende Töne mit Rauschen, nahtlos als Schleife.
static func _skid() -> AudioStreamWAV:
	var count := RATE / 2
	var data := PackedByteArray()
	data.resize(count * 2)
	var rough := 0.0
	for i in count:
		var t := float(i) / count
		rough = lerpf(rough, randf_range(-1.0, 1.0), 0.35)
		var shake := sin(TAU * 9.0 * t) * 0.6
		var value := sin(TAU * 420.0 * t + shake) * 0.4 + sin(TAU * 632.0 * t + shake * 1.5) * 0.25 + rough * 0.45
		data.encode_s16(i * 2, int(clampf(value, -1.0, 1.0) * 20000.0))
	var wav := _wav(data)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = count
	return wav


## Hupe: zwei Töne eine Terz auseinander, nasal wie eine Balgtröte, kurz abgesetzt „Möp-möp“.
static func _horn() -> AudioStreamWAV:
	var count := int(0.42 * RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var t := float(i) / RATE
		var local := fmod(t, 0.2) if t < 0.2 else t - 0.2
		var long := 0.14 if t < 0.2 else 0.22
		var loud := clampf(local / 0.012, 0.0, 1.0) * clampf((long - local) / 0.03, 0.0, 1.0)
		var bend := 1.0 - 0.06 * exp(-local * 40.0)
		var value := 0.0
		for tone: float in [349.0, 440.0]:
			for k in 6: # ungerade Obertöne klingen blechern
				value += sin(TAU * tone * bend * (2 * k + 1) * t) / (2 * k + 1) * (0.9 if k < 3 else 0.5)
		data.encode_s16(i * 2, int(clampf(value * 0.42 * loud, -1.0, 1.0) * 22000.0))
	return _wav(data)


## Fahrtwind: tiefes Rauschen, das leise an- und abschwillt, nahtlos als Schleife.
static func _air() -> AudioStreamWAV:
	var count := RATE * 2
	var soft := PackedFloat32Array()
	soft.resize(count)
	var low := 0.0
	var mid := 0.0
	for i in count:
		var raw := randf_range(-1.0, 1.0)
		low = lerpf(low, raw, 0.03)
		mid = lerpf(mid, raw, 0.16)
		var t := float(i) / count
		soft[i] = low * 2.6 * (0.8 + 0.2 * sin(TAU * 2.0 * t)) + mid * 0.5 * (0.7 + 0.3 * sin(TAU * 3.0 * t + 1.0))
	var data := PackedByteArray()
	var blend := RATE / 5
	data.resize((count - blend) * 2)
	for i in count - blend:
		var value := soft[i]
		if i < blend: # das Ende in den Anfang blenden, damit die Schleife nicht knackt
			value = lerpf(soft[count - blend + i], soft[i], float(i) / blend)
		data.encode_s16(i * 2, int(clampf(value, -1.0, 1.0) * 22000.0))
	var wav := _wav(data)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = count - blend
	return wav


static func _wav(data: PackedByteArray) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	return wav
