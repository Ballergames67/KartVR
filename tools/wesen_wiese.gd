extends "res://tools/wesen_modelle.gd"
## Kuh, Schaf, Eisbär, Kamel, Triceratops (auch laufend, _lauf: das Beintempo passt zum Tempo in scripts/hazards.gd), Murmeltier, Steinbock, Lichthirsch, Schlittenhunde


## Bein durch die Punkte, das beim Laufen um den ersten schwingt. foot baut Huf oder Krallen. Gegenüberliegende Beine gehen zusammen.
func _bein(k: Koerper, b: M, runs: bool, way: Array, thick: Array, c: Variant, foot: Callable, amount := 0.45, speed := 8.6, soft := 0.07) -> void:
	k.limb(way, thick, c, soft)
	var hip: Vector3 = way[0]
	var beat := 0.0 if (hip.x > 0.0) == (hip.z > 0.0) else PI
	if runs:
		var knee: Vector3 = way[way.size() / 2]
		k.swing(4, hip, speed, amount, beat, hip, Vector3(hip.x, knee.y, hip.z), absf(hip.x) * 1.9)
		b.move(4, hip, speed, amount, beat)
	foot.call()
	b.move(0)


func m_kuh(b: M) -> void:
	_kuh(b, false)


func _kuh(b: M, runs: bool) -> void:
	var white := Color("#f1ece2")
	var black := Color("#26211f")
	var pink := Color("#d99a8c")
	var spots := FastNoiseLite.new()
	spots.seed = 11
	spots.frequency = 1.15
	var k := Koerper.new(FELL)
	# Rumpf: Schulter, Bauch, Becken mit Hüftknochen
	k.ball(Vector3(0, 1.08, -0.42), Vector3(0.33, 0.37, 0.42), white, 0.1)
	k.ball(Vector3(0, 1.0, 0.1), Vector3(0.4, 0.39, 0.62), white, 0.16)
	k.ball(Vector3(0, 1.1, 0.62), Vector3(0.33, 0.34, 0.38), white, 0.14)
	k.limb([Vector3(0, 1.4, -0.5), Vector3(0, 1.36, 0.05), Vector3(0, 1.4, 0.72)], [0.09, 0.07, 0.1], white, 0.14)
	_paar(func(s: float) -> void:
		k.ball(Vector3(s * 0.22, 1.33, 0.6), Vector3(0.09, 0.08, 0.13), white, 0.1)
		k.ball(Vector3(s * 0.25, 1.05, -0.42), Vector3(0.12, 0.26, 0.2), white, 0.12)
		k.ball(Vector3(s * 0.23, 0.98, 0.66), Vector3(0.14, 0.28, 0.24), white, 0.12))
	# Hals, Wamme, Kopf
	k.limb([Vector3(0, 1.2, -0.6), Vector3(0, 1.3, -0.9), Vector3(0, 1.36, -1.08)], [0.25, 0.18, 0.16], white, 0.12)
	k.ball(Vector3(0, 1.0, -0.82), Vector3(0.05, 0.2, 0.18), white, 0.12, Vector3(0.5, 0, 0))
	k.ball(Vector3(0, 1.41, -1.14), Vector3(0.165, 0.17, 0.2), white, 0.06)
	k.ball(Vector3(0, 1.29, -1.34), Vector3(0.115, 0.115, 0.2), white, 0.08, Vector3(0.35, 0, 0))
	k.ball(Vector3(0, 1.2, -1.5), Vector3(0.13, 0.1, 0.1), pink, 0.05)
	k.ball(Vector3(0, 1.13, -1.42), Vector3(0.09, 0.05, 0.12), pink.lightened(0.1), 0.03)
	_paar(func(s: float) -> void:
		k.ball(Vector3(s * 0.12, 1.45, -1.21), Vector3(0.05, 0.035, 0.07), white, 0.05)
		k.cut(Vector3(s * 0.06, 1.22, -1.595), Vector3(0.024, 0.018, 0.035), Color("#6b332e"), 0.015)
		k.limb([Vector3(s * 0.13, 1.47, -1.05), Vector3(s * 0.25, 1.47, -1.02), Vector3(s * 0.36, 1.42, -1.03)], [0.035, 0.06, 0.02], black, 0.03)
		k.cut(Vector3(s * 0.27, 1.47, -1.075), Vector3(0.09, 0.035, 0.035), pink, 0.02))
	k.cut(Vector3(0, 1.155, -1.52), Vector3(0.09, 0.008, 0.06), Color("#7a3d38"), 0.012)
	# Euter
	k.ball(Vector3(0, 0.68, 0.45), Vector3(0.17, 0.13, 0.2), pink, 0.06)
	for x: float in [-0.08, 0.08]:
		for z: float in [0.37, 0.53]:
			k.limb([Vector3(x, 0.6, z), Vector3(x * 1.1, 0.5, z)], [0.03, 0.018], pink.lightened(0.08), 0.02)
	# Beine
	for z: float in [-0.45, 0.68]:
		_paar(func(s: float) -> void:
			var back := z > 0.0
			_bein(k, b, runs, [Vector3(s * 0.2, 0.92, z), Vector3(s * 0.21, 0.7, z - (0.05 if back else 0.0)), Vector3(s * 0.2, 0.46, z + (0.07 if back else -0.02)), Vector3(s * 0.2, 0.22, z + (0.02 if back else 0.0)), Vector3(s * 0.2, 0.09, z - 0.02)],
				[0.15, 0.11, 0.068, 0.05, 0.062], white, func() -> void:
					b.box(Vector3(s * 0.2, 0.05, z - 0.045), Vector3(0.13, 0.1, 0.16), Color("#33291f"), 6, 0.3, Vector3.ZERO, 0.4)))
	k.upright = 0.8
	k.tint = func(p: Vector3, n: Vector3, c: Color) -> Color:
		if c.r - c.b > 0.12 or p.y < 0.5:
			return c
		var v := spots.get_noise_3d(p.x * 1.3 + 4.0, p.y, p.z)
		# Kopf: schwarz mit weißer Blesse
		if p.z < -0.95:
			v = smoothstep(0.03, 0.06, absf(p.x) - 0.02 * sin(p.z * 9.0)) * 0.3 - 0.1 if p.z > -1.42 else -0.2
		return c.lerp(black, smoothstep(0.08, 0.1, v)).darkened(0.12 * clampf(-n.y, 0.0, 1.0))
	if not runs:   # Kopf nickt beim Kauen
		k.swing(4, Vector3(0, 1.25, -0.7), 0.9, 0.1, 0.0, Vector3(0, 1.25, -0.72), Vector3(0, 1.38, -1.05), 0.6)
	k.into(b, 0.021, 6500)
	if not runs:
		b.move(4, Vector3(0, 1.25, -0.7), 0.9, 0.1)
	_paar(func(s: float) -> void:
		_auge(b, Vector3(s * 0.13, 1.42, -1.215), 0.05, Vector3(s * 0.9, 0.05, -0.55), Color("#3a2312"), black)
		b.rod(Vector3(s * 0.1, 1.55, -1.1), Vector3(s * 0.2, 1.63, -1.12), 0.032, 0.022, Color("#d9cbb0"), 6, 0.4, 12)
		b.rod(Vector3(s * 0.195, 1.625, -1.12), Vector3(s * 0.21, 1.72, -1.15), 0.023, 0.006, Color("#6e5a44"), 6, 0.4, 12))
	_bueschel(b, Vector3(0, 1.56, -1.12), Vector3(0, 0.5, -1), 9, 0.13, 0.018, 0.1, black, 3)
	# Glocke am Halsband
	b.ring(Vector3(0, 1.24, -0.86), 0.215, 0.022, Vector3(0, 0.45, -1), Color("#8a2b22"), 6, 0.2, 26, Vector3(0.95, 1, 1.2))
	b.lathe_at(Vector3(0, 0.88, -0.98), [Vector2(0.075, 0), Vector2(0.066, 0.03), Vector2(0.05, 0.1), Vector2(0.02, 0.13), Vector2(0, 0.13)], 18, Color("#c9962e"), 0, 0.8)
	b.move(0)
	# Schwanz mit Quaste
	b.move(6, Vector3(0, 1.36, 0.95), 2.2, 0.28)
	b.rod(Vector3(0, 1.36, 0.94), Vector3(0, 1.1, 1.06), 0.035, 0.024, white, 6, 0.0, 10)
	b.rod(Vector3(0, 1.1, 1.06), Vector3(0, 0.72, 1.07), 0.024, 0.018, white, 6, 0.0, 10)
	_bueschel(b, Vector3(0, 0.75, 1.07), Vector3.DOWN, 12, 0.24, 0.02, 0.06, black, 5)
	b.move(0)


func m_kuh_lauf(b: M) -> void:
	_kuh(b, true)


func m_schaf(b: M) -> void:
	_schaf(b, false)


func m_schaf_lauf(b: M) -> void:
	_schaf(b, true)


func _schaf(b: M, runs: bool) -> void:
	var wool := Color("#efe9da")
	var face := Color("#3a3230")
	var curls := FastNoiseLite.new()
	curls.noise_type = FastNoiseLite.TYPE_CELLULAR
	curls.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	curls.frequency = 7.5
	var k := Koerper.new(FELL)
	k.ball(Vector3(0, 0.76, 0.12), Vector3(0.37, 0.35, 0.55), wool, 0.1)
	k.ball(Vector3(0, 0.82, -0.28), Vector3(0.31, 0.32, 0.33), wool, 0.12)
	k.ball(Vector3(0, 0.8, 0.45), Vector3(0.32, 0.31, 0.3), wool, 0.12)
	k.limb([Vector3(0, 0.86, -0.4), Vector3(0, 0.97, -0.6)], [0.25, 0.19], wool, 0.1)
	k.ball(Vector3(0, 1.11, -0.66), Vector3(0.18, 0.12, 0.17), wool, 0.05)
	k.ball(Vector3(0, 0.78, 0.7), Vector3(0.09, 0.14, 0.08), wool, 0.05)
	for z: float in [-0.3, 0.42]:
		_paar(func(s: float) -> void: k.ball(Vector3(s * 0.19, 0.55, z), Vector3(0.12, 0.14, 0.14), wool, 0.07))
	k.relief = func(p: Vector3, _n: Vector3) -> float: return 0.045 * (0.55 - clampf(curls.get_noise_3dv(p) + 1.0, 0.0, 1.0)) + 0.01
	k.tint = func(p: Vector3, _n: Vector3, c: Color) -> Color:
		return c.darkened(0.34 * smoothstep(0.35, 0.9, curls.get_noise_3dv(p) + 1.0)).lerp(Color("#cdbd9d"), 0.35 * smoothstep(0.62, 0.42, p.y))
	k.into(b, 0.019, 5200)
	# Kopf, Ohren und Beine sind glatt und dunkel
	var h := Koerper.new(FELL)
	h.upright = 0.6
	h.ball(Vector3(0, 0.99, -0.78), Vector3(0.125, 0.135, 0.15), face, 0.05)
	h.ball(Vector3(0, 0.9, -0.93), Vector3(0.085, 0.085, 0.14), face, 0.07, Vector3(0.5, 0, 0))
	h.cut(Vector3(0, 0.845, -1.03), Vector3(0.06, 0.005, 0.05), Color("#1d1716"), 0.01)
	_paar(func(s: float) -> void:
		h.limb([Vector3(s * 0.1, 1.02, -0.74), Vector3(s * 0.21, 1.0, -0.73), Vector3(s * 0.3, 0.93, -0.75)], [0.028, 0.045, 0.016], face, 0.03)
		h.cut(Vector3(s * 0.22, 0.99, -0.775), Vector3(0.075, 0.026, 0.026), Color("#a06a60"), 0.015)
		h.cut(Vector3(s * 0.032, 0.9, -1.065), Vector3(0.012, 0.01, 0.02), Color("#181212"), 0.008))
	h.into(b, 0.013, 1300)
	_paar(func(s: float) -> void: _auge(b, Vector3(s * 0.1, 1.02, -0.86), 0.036, Vector3(s * 0.8, 0.05, -0.6), Color("#c08a2a"), face))
	var l := Koerper.new(FELL)
	l.grain = 0.0
	for z: float in [-0.3, 0.42]:
		_paar(func(s: float) -> void:
			var back := z > 0.0
			_bein(l, b, runs, [Vector3(s * 0.18, 0.58, z), Vector3(s * 0.18, 0.32, z + (0.05 if back else -0.01)), Vector3(s * 0.18, 0.1, z), Vector3(s * 0.18, 0.05, z - 0.015)],
				[0.06, 0.038, 0.03, 0.04], face, func() -> void:
					b.box(Vector3(s * 0.18, 0.02, z - 0.03), Vector3(0.075, 0.065, 0.1), Color("#181412"), 6, 0.3, Vector3.ZERO, 0.4), 0.45, 11.0, 0.02))
	l.into(b, 0.014, 900)


func m_eisbaer(b: M) -> void:
	_eisbaer(b, false)


func m_eisbaer_lauf(b: M) -> void:
	_eisbaer(b, true)


func _eisbaer(b: M, runs: bool) -> void:
	var fur := Color("#efeadd")
	var hair := FastNoiseLite.new()
	hair.frequency = 6.0
	var k := Koerper.new(FELL)
	k.ball(Vector3(0, 0.98, 0.0), Vector3(0.43, 0.42, 0.65), fur, 0.15)
	k.ball(Vector3(0, 1.05, 0.55), Vector3(0.42, 0.45, 0.45), fur, 0.18)
	k.ball(Vector3(0, 1.08, -0.5), Vector3(0.36, 0.38, 0.36), fur, 0.18)
	k.limb([Vector3(0, 1.18, -0.6), Vector3(0, 1.33, -0.88), Vector3(0, 1.44, -1.05)], [0.31, 0.24, 0.2], fur, 0.14)
	k.ball(Vector3(0, 1.5, -1.1), Vector3(0.22, 0.2, 0.22), fur, 0.08)
	k.ball(Vector3(0, 1.42, -1.33), Vector3(0.115, 0.1, 0.19), fur, 0.09, Vector3(0.12, 0, 0))
	k.cut(Vector3(0, 1.365, -1.42), Vector3(0.09, 0.008, 0.1), Color("#5a3d38"), 0.014)
	_paar(func(s: float) -> void:
		k.ball(Vector3(s * 0.17, 1.68, -1.03), Vector3(0.075, 0.085, 0.045), fur, 0.04)
		k.cut(Vector3(s * 0.17, 1.685, -1.075), Vector3(0.045, 0.055, 0.03), Color("#b9a08e"), 0.02))
	k.ball(Vector3(0, 1.12, 1.02), Vector3(0.09, 0.1, 0.08), fur, 0.05)
	for z: float in [-0.5, 0.6]:
		_paar(func(s: float) -> void:
			var back := z > 0.0
			_bein(k, b, runs, [Vector3(s * 0.26, 0.92, z), Vector3(s * 0.29, 0.56, z + (-0.05 if back else 0.03)), Vector3(s * 0.29, 0.26, z + (0.05 if back else 0.0)), Vector3(s * 0.29, 0.13, z - 0.03), Vector3(s * 0.29, 0.1, z - 0.15)],
				[0.24, 0.185, 0.14, 0.135, 0.11], fur, func() -> void:
					for i in 4:
						var x := s * 0.29 + (i - 1.5) * 0.062
						b.rod(Vector3(x, 0.1, z - 0.235), Vector3(x, 0.03, z - 0.315), 0.018, 0.005, Color("#2b2624"), 0, 0.5, 7), 0.38, 10.0, 0.1))
	k.upright = 0.62
	# Strähniges Fell, unten länger
	k.relief = func(p: Vector3, _n: Vector3) -> float: return 0.02 * hair.get_noise_3d(p.x * 2.2, p.y * 0.8, p.z * 0.9) * (1.0 + 0.8 * smoothstep(1.0, 0.5, p.y))
	k.tint = func(p: Vector3, n: Vector3, c: Color) -> Color:
		return c.lerp(Color("#d8c79f"), clampf(0.3 - n.y * 0.4, 0.0, 0.5)).darkened(clampf(-hair.get_noise_3d(p.x * 2.2, p.y * 0.8, p.z * 0.9) * 0.4, 0.0, 0.2)) if c.r > 0.85 else c
	if not runs:   # schnuppert
		k.swing(5, Vector3(0, 1.2, -0.65), 0.8, 0.22, 0.0, Vector3(0, 1.25, -0.7), Vector3(0, 1.45, -1.05), 0.7)
	k.into(b, 0.021, 6000)
	if not runs:
		b.move(5, Vector3(0, 1.2, -0.65), 0.8, 0.22)
	b.blob(Vector3(0, 1.455, -1.51), Vector3(0.055, 0.042, 0.04), Color("#1c1718"), 6, 0.7, 0.0, 0, 0.6)
	_paar(func(s: float) -> void: _auge(b, Vector3(s * 0.1, 1.55, -1.275), 0.036, Vector3(s * 0.45, 0.05, -0.9), Color("#20140e"), Color("#3a302c")))
	b.move(0)


func m_kamel(b: M) -> void:
	_kamel(b, false)


func m_kamel_lauf(b: M) -> void:
	_kamel(b, true)


func _kamel(b: M, runs: bool) -> void:
	var fur := Color("#c39a62")
	var dark := Color("#8a6238")
	var k := Koerper.new(FELL)
	k.ball(Vector3(0, 1.45, -0.05), Vector3(0.36, 0.36, 0.62), fur, 0.14)
	k.ball(Vector3(0, 1.5, 0.5), Vector3(0.31, 0.32, 0.34), fur, 0.14)
	k.ball(Vector3(0, 1.44, -0.52), Vector3(0.29, 0.37, 0.3), fur, 0.14)
	k.ball(Vector3(0, 1.9, -0.24), Vector3(0.17, 0.27, 0.2), fur, 0.13)
	k.ball(Vector3(0, 1.88, 0.42), Vector3(0.17, 0.27, 0.2), fur, 0.13, Vector3(0.12, 0, 0))
	# Geschwungener Hals und Kopf mit hängender Lippe
	k.limb([Vector3(0, 1.42, -0.68), Vector3(0, 1.36, -1.0), Vector3(0, 1.68, -1.22), Vector3(0, 2.16, -1.2), Vector3(0, 2.38, -1.25)], [0.23, 0.18, 0.135, 0.115, 0.12], fur, 0.1)
	k.ball(Vector3(0, 2.42, -1.33), Vector3(0.125, 0.125, 0.17), fur, 0.06)
	k.ball(Vector3(0, 2.35, -1.55), Vector3(0.09, 0.085, 0.17), fur, 0.07, Vector3(0.3, 0, 0))
	k.ball(Vector3(0, 2.28, -1.68), Vector3(0.085, 0.07, 0.07), fur.lightened(0.15), 0.04)
	k.ball(Vector3(0, 2.21, -1.62), Vector3(0.06, 0.04, 0.09), fur.lightened(0.1), 0.02)
	k.cut(Vector3(0, 2.245, -1.7), Vector3(0.07, 0.006, 0.08), Color("#5c3527"), 0.01)
	_paar(func(s: float) -> void:
		k.cut(Vector3(s * 0.04, 2.345, -1.725), Vector3(0.018, 0.008, 0.03), Color("#4a2c1e"), 0.01)
		k.ball(Vector3(s * 0.12, 2.56, -1.24), Vector3(0.035, 0.075, 0.025), fur, 0.03, Vector3(0, 0, -s * 0.5))
		k.cut(Vector3(s * 0.123, 2.565, -1.263), Vector3(0.018, 0.05, 0.015), dark, 0.01))
	for z: float in [-0.52, 0.55]:
		_paar(func(s: float) -> void:
			var back := z > 0.0
			_bein(k, b, runs, [Vector3(s * 0.19, 1.32, z), Vector3(s * 0.2, 1.02, z - (0.05 if back else 0.0)), Vector3(s * 0.19, 0.68, z + (0.08 if back else -0.03)), Vector3(s * 0.19, 0.3, z + (0.03 if back else 0.0)), Vector3(s * 0.19, 0.09, z - 0.02), Vector3(s * 0.19, 0.055, z - 0.08)],
				[0.17, 0.115, 0.078, 0.05, 0.06, 0.055], fur, func() -> void:
					for t: float in [-1.0, 1.0]:
						b.blob(Vector3(s * 0.19 + t * 0.038, 0.045, z - 0.1), Vector3(0.045, 0.045, 0.09), dark.darkened(0.2), 6, 0.1, 0.0, 0, 0.5), 0.42, 6.9))
	k.upright = 1.15
	k.tint = func(p: Vector3, n: Vector3, c: Color) -> Color:
		if c.r < 0.6:
			return c
		var shag := smoothstep(1.72, 2.1, p.y) * smoothstep(-0.9, -0.6, p.z) + 0.8 * smoothstep(0.04, 0.0, absf(p.x)) * smoothstep(-1.0, -1.3, p.z) * smoothstep(2.3, 2.0, p.y) * (1.0 if p.z < -1.2 else 0.3)
		return c.lerp(dark, clampf(shag, 0.0, 0.8)).lerp(Color("#e2c794"), 0.45 * clampf(-n.y, 0.0, 1.0)).lerp(dark, 0.35 * smoothstep(0.8, 0.62, p.y) * smoothstep(0.5, 0.62, p.y))
	k.into(b, 0.022, 5200)
	_paar(func(s: float) -> void: _auge(b, Vector3(s * 0.098, 2.455, -1.42), 0.04, Vector3(s * 0.85, 0.0, -0.5), Color("#3b2110"), fur.darkened(0.25), Color("#f4efe6"), 0.42))
	_bueschel(b, Vector3(0, 2.13, -0.24), Vector3.UP, 16, 0.1, 0.034, 0.16, dark, 3)
	_bueschel(b, Vector3(0, 2.11, 0.42), Vector3.UP, 16, 0.1, 0.034, 0.16, dark, 4)
	_bueschel(b, Vector3(0, 2.55, -1.28), Vector3(0, 0.6, -1), 8, 0.11, 0.018, 0.09, dark, 5)
	_bueschel(b, Vector3(0, 1.32, -1.04), Vector3(0, -1, -0.3), 16, 0.2, 0.034, 0.12, dark, 6)
	# Satteldecke mit Borte und Quasten, liegt zwischen den Höckern auf
	var red := Color("#a8242e")
	var gold := Color("#d9a441")
	b.grid(8, 28, func(u: float, v: float) -> Vector3:
		var a := lerpf(-1.62, 1.62, u)
		var r := 0.43 + 0.012 * sin(u * 40.0 + v * 3.0) * absf(sin(a))
		return Vector3(sin(a) * r * 0.94, 1.45 + cos(a) * r, lerpf(-0.12, 0.34, v)) if absf(a) < 1.35 else Vector3(signf(a) * 0.42, 1.45 + cos(1.35) * 0.43 - (absf(a) - 1.35) * 0.9, lerpf(-0.12, 0.34, v)),
		red, 13, 0.0, func(u: float, v: float) -> Color:
			var edge := minf(minf(u, 1.0 - u) * 5.0, minf(v, 1.0 - v) * 2.4)
			return gold if edge < 0.22 else (Color("#1f4a78") if edge < 0.42 else (gold if absf(fmod(u * 12.0, 1.0) - 0.5) + absf(fmod(v * 2.0, 1.0) - 0.5) < 0.22 else red)))
	_paar(func(s: float) -> void:
		for i in 5:
			var at := Vector3(s * 0.425, 1.3, -0.08 + i * 0.095)
			b.blob(at, Vector3(0.022, 0.022, 0.022), gold, 13, 0.0, 0.0, 0, 0.4)
			b.rod(at, at + Vector3(s * 0.01, -0.1, 0), 0.012, 0.024, gold.darkened(0.15), 13, 0.0, 7))
	b.blob(Vector3(0, 1.93, 0.1), Vector3(0.16, 0.07, 0.14), red.lightened(0.1), 13, 0.0, 0.05, 2, 0.8)
	# Zaumzeug
	b.ring(Vector3(0, 2.36, -1.53), 0.097, 0.012, Vector3(0, 0.3, -1), red, 13, 0.0, 18)
	b.ring(Vector3(0, 2.4, -1.36), 0.135, 0.012, Vector3(0, -0.5, -1), red, 13, 0.0, 18)
	b.move(6, Vector3(0, 1.62, 0.8), 1.7, 0.3)
	b.rod(Vector3(0, 1.62, 0.78), Vector3(0, 1.18, 0.9), 0.035, 0.018, fur, 6, 0.0, 9)
	_bueschel(b, Vector3(0, 1.2, 0.9), Vector3.DOWN, 9, 0.17, 0.02, 0.05, dark, 7)
	b.move(0)


func m_triceratops(b: M) -> void:
	_triceratops(b, false)


func m_triceratops_lauf(b: M) -> void:
	_triceratops(b, true)


func _triceratops(b: M, runs: bool) -> void:
	var hide := Color("#4f8d9c")
	var dark := Color("#245062")
	var belly := Color("#d9cda8")
	var horn := Color("#d8c9a6")
	var scales := FastNoiseLite.new()
	scales.noise_type = FastNoiseLite.TYPE_CELLULAR
	scales.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_DIV
	scales.frequency = 5.5
	var folds := FastNoiseLite.new()
	folds.frequency = 1.6
	var k := Koerper.new(FELL, 0.12)
	k.ball(Vector3(0, 1.12, 0.25), Vector3(0.6, 0.55, 0.8), hide, 0.2)
	k.ball(Vector3(0, 1.1, -0.35), Vector3(0.5, 0.48, 0.5), hide, 0.2)
	k.limb([Vector3(0, 1.15, 0.8), Vector3(0, 1.0, 1.35), Vector3(0, 0.78, 1.85), Vector3(0, 0.62, 2.35)], [0.42, 0.27, 0.13, 0.03], hide, 0.16)
	k.limb([Vector3(0, 1.15, -0.5), Vector3(0, 1.2, -0.85)], [0.4, 0.33], hide, 0.14)
	# Kopf mit Hakenschnabel und Nackenschild
	k.ball(Vector3(0, 1.2, -1.02), Vector3(0.29, 0.28, 0.36), hide, 0.1)
	k.limb([Vector3(0, 1.17, -1.15), Vector3(0, 1.05, -1.45), Vector3(0, 0.92, -1.62)], [0.23, 0.15, 0.05], [hide, hide, horn.darkened(0.25)], 0.1)
	k.cut(Vector3(0, 0.96, -1.42), Vector3(0.2, 0.012, 0.2), Color("#6e3a34"), 0.02, Vector3(-0.35, 0, 0))
	k.ball(Vector3(0, 1.62, -0.72), Vector3(0.72, 0.62, 0.075), hide, 0.07, Vector3(-0.42, 0, 0))
	_paar(func(s: float) -> void:
		k.ball(Vector3(s * 0.2, 1.36, -1.13), Vector3(0.09, 0.08, 0.13), hide, 0.07)
		k.ball(Vector3(s * 0.25, 1.05, -1.0), Vector3(0.09, 0.1, 0.12), hide, 0.08))
	for z: float in [-0.42, 0.62]:
		_paar(func(s: float) -> void:
			var back := z > 0.0
			_bein(k, b, runs, [Vector3(s * 0.36, 1.0, z), Vector3(s * 0.42, 0.62, z + (-0.06 if back else 0.06)), Vector3(s * 0.4, 0.3, z + (0.05 if back else 0.0)), Vector3(s * 0.4, 0.1, z)],
				[0.3 if back else 0.25, 0.2, 0.145, 0.165], hide, func() -> void:
					for i in 4:
						var a := (i - 1.5) * 0.5
						b.blob(Vector3(s * 0.4 + sin(a) * 0.155, 0.05, z - cos(a) * 0.155), Vector3(0.05, 0.05, 0.06), horn.darkened(0.2), 6, 0.35, 0.0, 0, 0.42), 0.55, 14.0, 0.12))
	k.relief = func(p: Vector3, n: Vector3) -> float:
		return 0.014 * (scales.get_noise_3dv(p) + 0.4) + 0.02 * absf(folds.get_noise_3d(p.x, p.y * 2.0, p.z)) * smoothstep(0.7, 0.0, n.y)
	k.tint = func(p: Vector3, n: Vector3, c: Color) -> Color:
		if c.r > 0.6:
			return c
		var out := c.darkened(0.3 * smoothstep(0.0, -0.75, scales.get_noise_3dv(p)))
		# Streifen quer über den Rücken, heller Bauch, Zeichnung auf dem Schild
		var band := smoothstep(0.15, 0.5, sin(p.z * 6.5 + folds.get_noise_3dv(p) * 3.0)) * smoothstep(0.9, 1.35, p.y)
		if p.y > 1.42 and p.z < -0.35 and p.z > -1.0:
			var q := Vector2(p.x, p.y - 1.42)
			out = out.lerp(Color("#d2763a"), smoothstep(0.32, 0.4, q.length()) * smoothstep(0.75, 0.62, q.length())).lerp(Color("#e8c65a"), smoothstep(0.6, 0.64, q.length()))
		else:
			out = out.lerp(dark, 0.85 * band)
		return out.lerp(belly, smoothstep(0.1, 0.75, -n.y) * smoothstep(1.2, 0.8, p.y) * smoothstep(0.35, 0.6, p.y))
	if not runs:
		k.swing(4, Vector3(0, 1.15, -0.55), 0.7, 0.1, 0.0, Vector3(0, 1.15, -0.55), Vector3(0, 1.2, -0.95), 1.4)
	k.into(b, 0.032, 7200)
	if not runs:
		b.move(4, Vector3(0, 1.15, -0.55), 0.7, 0.1)
	_paar(func(s: float) -> void:
		_auge(b, Vector3(s * 0.235, 1.29, -1.2), 0.055, Vector3(s * 0.85, 0.05, -0.55), Color("#c9811f"), dark)
		var way := [Vector3(s * 0.2, 1.42, -1.14), Vector3(s * 0.26, 1.58, -1.38), Vector3(s * 0.28, 1.68, -1.6), Vector3(s * 0.27, 1.8, -1.8)]
		for i in 3:
			b.rod(way[i], way[i + 1], [0.085, 0.062, 0.038][i], [0.063, 0.039, 0.006][i], horn if i else horn.darkened(0.25), 6, 0.45, 14)
		for i in 4:
			var a := s * (0.25 + i * 0.42)
			var out := Vector3(sin(a), cos(a), 0)
			var root := Vector3(0, 1.62, -0.72) + Basis.from_euler(Vector3(-0.42, 0, 0)) * (out * Vector3(0.7, 0.6, 0))
			b.spike(root - out * 0.03, root + Basis.from_euler(Vector3(-0.42, 0, 0)) * out * 0.13, 0.055, horn, 6, 0.3, 7))
	b.rod(Vector3(0, 1.22, -1.4), Vector3(0, 1.4, -1.52), 0.075, 0.01, horn, 6, 0.45, 14)
	b.move(0)
	for i in 8:
		b.spike(Vector3(0, 1.62 - 0.05 * maxf(0.0, i - 3.0) * maxf(0.0, i - 3.0) * 0.5, 0.0 + i * 0.2), Vector3(0, 1.74 - 0.05 * maxf(0.0, i - 3.0) * maxf(0.0, i - 3.0) * 0.55, 0.06 + i * 0.2), 0.04, dark.lightened(0.1), 6, 0.2, 5)


## Felsplatte als Sockel: top färbt die Oberseite (Gras oder Schnee).
func _platte(b: M, at: Vector3, size: Vector3, stone: Color, top: Color, top_skin: int, seed_: int) -> void:
	var rough := FastNoiseLite.new()
	rough.seed = seed_
	rough.frequency = 1.3
	rough.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	rough.fractal_octaves = 3
	var k := Koerper.new(1)
	k.grain = 0.0
	k.ball(at, size, stone, 0.1)
	k.ball(at + size * Vector3(0.3, -0.25, 0.2), size * Vector3(0.75, 0.8, 0.85), stone, 0.1)
	k.ball(at + size * Vector3(-0.35, -0.3, -0.15), size * Vector3(0.7, 0.75, 0.8), stone, 0.1)
	k.cut(at + Vector3(0, size.y * 1.62, 0), Vector3(size.x * 1.6, size.y, size.z * 1.6), stone, 0.05)
	k.relief = func(p: Vector3, n: Vector3) -> float: return 0.13 * rough.get_noise_3d(p.x, p.y * 2.6, p.z) * (1.0 - 0.8 * smoothstep(0.5, 0.9, n.y))
	k.tint = func(p: Vector3, n: Vector3, c: Color) -> Color: return c.darkened(0.3 * clampf(-rough.get_noise_3d(p.x, p.y * 2.6, p.z), 0.0, 1.0)).lightened(0.1 * n.y)
	k.into(b, 0.05, 1100)
	var g := Koerper.new(top_skin)
	g.grain = 0.0
	g.ball(at + Vector3(0, size.y * 0.52, 0), size * Vector3(0.94, 0.17, 0.94), top, 0.05)
	g.ball(at + size * Vector3(0.4, 0.46, 0.25), size * Vector3(0.55, 0.16, 0.6), top, 0.08)
	g.ball(at + size * Vector3(-0.4, 0.44, -0.2), size * Vector3(0.55, 0.16, 0.6), top, 0.08)
	g.relief = func(p: Vector3, _n: Vector3) -> float: return 0.05 * rough.get_noise_3d(p.x * 1.7, 0.0, p.z * 1.7)
	g.tint = func(p: Vector3, _n: Vector3, c: Color) -> Color: return c.lightened(0.14 * rough.get_noise_3d(p.z, 3.0, p.x))
	g.into(b, 0.045, 700)


func m_murmeltier(b: M) -> void:
	var fur := Color("#94683c")
	var pale := Color("#d8b888")
	_platte(b, Vector3(-0.1, -0.08, 0), Vector3(0.92, 0.3, 0.7), Color("#7d7a78"), Color("#6f9a3e"), 8, 5)
	var hair := FastNoiseLite.new()
	hair.frequency = 9.0
	var k := Koerper.new(FELL)
	k.grain = 0.0
	k.ball(Vector3(0, 0.42, 0.06), Vector3(0.24, 0.33, 0.23), fur, 0.08)
	k.ball(Vector3(0, 0.72, 0.0), Vector3(0.19, 0.24, 0.18), fur, 0.1)
	k.ball(Vector3(0, 1.05, -0.04), Vector3(0.165, 0.155, 0.17), fur, 0.07)
	k.ball(Vector3(0, 1.0, -0.19), Vector3(0.095, 0.08, 0.09), pale, 0.05)
	k.limb([Vector3(0, 0.24, 0.24), Vector3(0, 0.2, 0.42), Vector3(0.05, 0.27, 0.58)], [0.08, 0.08, 0.05], fur.darkened(0.3), 0.06)
	_paar(func(s: float) -> void:
		k.ball(Vector3(s * 0.075, 0.99, -0.19), Vector3(0.065, 0.055, 0.06), pale, 0.03)
		k.ball(Vector3(s * 0.13, 1.17, 0.0), Vector3(0.045, 0.05, 0.028), fur.darkened(0.15), 0.03)
		k.cut(Vector3(s * 0.135, 1.172, -0.028), Vector3(0.026, 0.03, 0.018), Color("#6b4430"), 0.012)
		k.ball(Vector3(s * 0.17, 0.3, -0.03), Vector3(0.115, 0.17, 0.17), fur, 0.06)
		k.limb([Vector3(s * 0.15, 0.17, -0.06), Vector3(s * 0.16, 0.14, -0.26)], [0.055, 0.042], fur.darkened(0.35), 0.04)
		# Arme halten eine Blume vor der Brust
		k.limb([Vector3(s * 0.17, 0.8, -0.05), Vector3(s * 0.2, 0.64, -0.16), Vector3(s * 0.07, 0.66, -0.26)], [0.07, 0.055, 0.04], [fur, fur, fur.darkened(0.35)], 0.05))
	k.relief = func(p: Vector3, _n: Vector3) -> float: return 0.012 * hair.get_noise_3d(p.x * 2.0, p.y * 0.8, p.z * 2.0)
	k.tint = func(p: Vector3, n: Vector3, c: Color) -> Color:
		var out := c.darkened(0.22 * clampf(-hair.get_noise_3d(p.x * 2.0, p.y * 0.8, p.z * 2.0) * 1.6, 0.0, 1.0))
		return out.lerp(pale, 0.85 * smoothstep(-0.45, -0.8, n.z) * smoothstep(0.17, 0.07, absf(p.x)) * smoothstep(0.92, 0.8, p.y) * smoothstep(0.2, 0.35, p.y))
	k.swing(5, Vector3(0, 0.9, 0), 1.3, 0.4, 0.0, Vector3(0, 0.86, 0), Vector3(0, 0.98, 0))
	k.into(b, 0.0165, 4200)
	b.move(5, Vector3(0, 0.9, 0), 1.3, 0.4)
	_paar(func(s: float) -> void:
		_auge(b, Vector3(s * 0.098, 1.095, -0.155), 0.034, Vector3(s * 0.5, 0.1, -0.85), Color("#2a180d"), fur.darkened(0.3))
		b.box(Vector3(s * 0.018, 0.925, -0.262), Vector3(0.03, 0.055, 0.014), Color("#f3ead2"), 6, 0.6, Vector3.ZERO, 0.25))
	b.blob(Vector3(0, 1.035, -0.278), Vector3(0.036, 0.028, 0.024), Color("#2a1c1a"), 6, 0.7, 0.0, 0, 0.5)
	b.move(0)
	b.rod(Vector3(0, 0.6, -0.29), Vector3(0.03, 0.86, -0.36), 0.01, 0.008, Color("#5c8a34"), 3, 0.0, 6)
	for i in 6:
		var a := TAU * i / 6.0
		b.blob(Vector3(0.03 + cos(a) * 0.045, 0.88 + sin(a) * 0.045, -0.37), Vector3(0.028, 0.028, 0.01), Color("#f2f2f7"), 3, 0.0, 0.0, 0, 0.35)
	b.blob(Vector3(0.03, 0.88, -0.38), Vector3(0.022, 0.022, 0.014), Color("#f0b429"), 3, 0.0, 0.0, 0, 0.35)


func m_steinbock(b: M) -> void:
	var fur := Color("#8a6d52")
	var dark := Color("#4a382b")
	var pale := Color("#dccbb0")
	var horn := Color("#5b4a3c")
	_platte(b, Vector3(0.1, -0.35, -0.02), Vector3(0.95, 0.44, 0.93), Color("#66707e"), Color("#eef3fa"), 5, 9)
	var k := Koerper.new(FELL)
	k.ball(Vector3(0, 0.93, 0.1), Vector3(0.22, 0.235, 0.45), fur, 0.1)
	k.ball(Vector3(0, 0.98, -0.22), Vector3(0.2, 0.26, 0.24), fur, 0.12)
	k.ball(Vector3(0, 0.98, 0.42), Vector3(0.195, 0.22, 0.2), fur, 0.1)
	k.limb([Vector3(0, 1.08, -0.3), Vector3(0, 1.34, -0.48), Vector3(0, 1.52, -0.56)], [0.18, 0.13, 0.105], fur, 0.09)
	k.ball(Vector3(0, 1.56, -0.61), Vector3(0.1, 0.105, 0.13), fur, 0.05)
	k.ball(Vector3(0, 1.49, -0.77), Vector3(0.062, 0.065, 0.13), fur, 0.06, Vector3(0.45, 0, 0))
	k.cut(Vector3(0, 1.415, -0.85), Vector3(0.05, 0.005, 0.05), Color("#2d201a"), 0.008)
	k.limb([Vector3(0, 1.03, 0.6), Vector3(0, 1.08, 0.7)], [0.05, 0.03], dark, 0.04)
	_paar(func(s: float) -> void:
		k.limb([Vector3(s * 0.08, 1.6, -0.54), Vector3(s * 0.17, 1.6, -0.52), Vector3(s * 0.24, 1.57, -0.54)], [0.022, 0.035, 0.01], fur, 0.025)
		k.cut(Vector3(s * 0.18, 1.6, -0.552), Vector3(0.055, 0.02, 0.02), pale, 0.01))
	for z: float in [-0.27, 0.42]:
		_paar(func(s: float) -> void:
			var back := z > 0.0
			_bein(k, b, false, [Vector3(s * 0.13, 0.88, z), Vector3(s * 0.145, 0.62, z - (0.04 if back else 0.0)), Vector3(s * 0.14, 0.38, z + (0.08 if back else -0.02)), Vector3(s * 0.14, 0.15, z + 0.02), Vector3(s * 0.14, 0.07, z - 0.01)],
				[0.115, 0.075, 0.045, 0.032, 0.038], [fur, fur, dark, dark, dark], func() -> void:
					for t: float in [-1.0, 1.0]:
						b.box(Vector3(s * 0.14 + t * 0.021, 0.035, z - 0.03), Vector3(0.036, 0.07, 0.085), Color("#231b16"), 6, 0.35, Vector3(0.12, 0, 0), 0.4), 0.0, 0.0, 0.05))
	k.upright = 0.72
	k.tint = func(p: Vector3, n: Vector3, c: Color) -> Color:
		var out := c.lerp(dark, 0.7 * smoothstep(0.045, 0.0, absf(p.x)) * smoothstep(0.3, 0.8, n.y) * smoothstep(-0.45, -0.3, p.z))
		out = out.lerp(pale, 0.9 * smoothstep(0.35, 0.8, -n.y) * smoothstep(0.95, 0.75, p.y) * smoothstep(0.5, 0.62, p.y))
		return out.lerp(pale, 0.5 * smoothstep(-0.72, -0.85, p.z))
	k.swing(5, Vector3(0, 1.15, -0.35), 0.6, 0.35, 0.0, Vector3(0, 1.15, -0.35), Vector3(0, 1.5, -0.55), 0.6)
	k.into(b, 0.016, 5000)
	b.move(5, Vector3(0, 1.15, -0.35), 0.6, 0.35)
	_paar(func(s: float) -> void:
		_auge(b, Vector3(s * 0.082, 1.585, -0.675), 0.028, Vector3(s * 0.88, 0.05, -0.45), Color("#c9973a"), dark)
		# Große gebogene Hörner mit Wülsten
		var last := Vector3(s * 0.045, 1.62, -0.6)
		for i in 11:
			var a := 0.24 + i * 0.245
			var next := Vector3(s * (0.055 + i * 0.022), 1.5 + sin(a) * 0.62 + 0.0, -0.02 - cos(a) * 0.62)
			var wide := lerpf(0.052, 0.012, i / 10.0)
			if i > 0:
				b.rod(last, next, wide + 0.004, wide, horn.lightened(0.06 * (i % 2)), 6, 0.3, 9)
				if i < 9:
					b.rod(next - (next - last).normalized() * 0.014, next + (next - last).normalized() * 0.014, wide + 0.012, wide + 0.012, horn.lightened(0.14), 6, 0.2, 8)
			last = next)
	_bueschel(b, Vector3(0, 1.4, -0.76), Vector3(0, -1, 0.05), 12, 0.2, 0.02, 0.05, dark, 5)
	b.blob(Vector3(0, 1.47, -0.885), Vector3(0.036, 0.026, 0.02), Color("#2a1f1c"), 6, 0.6, 0.0, 0, 0.45)
	b.move(0)


func m_hirsch_licht(b: M) -> void:
	var fur := Color("#a9b6d6")
	var dark := Color("#6673a8")
	var pale := Color("#f2f6ff")
	var glow := Color("#8ff5dc")
	var stars := FastNoiseLite.new()
	stars.noise_type = FastNoiseLite.TYPE_CELLULAR
	stars.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	stars.frequency = 6.0
	var k := Koerper.new(FELL)
	k.ball(Vector3(0, 1.42, 0.12), Vector3(0.24, 0.26, 0.5), fur, 0.12)
	k.ball(Vector3(0, 1.48, -0.3), Vector3(0.22, 0.29, 0.27), fur, 0.12)
	k.ball(Vector3(0, 1.48, 0.48), Vector3(0.21, 0.24, 0.22), fur, 0.1)
	k.limb([Vector3(0, 1.56, -0.4), Vector3(0, 1.86, -0.62), Vector3(0, 2.13, -0.7)], [0.2, 0.135, 0.1], fur, 0.1)
	k.ball(Vector3(0, 2.2, -0.76), Vector3(0.105, 0.11, 0.14), fur, 0.05)
	k.ball(Vector3(0, 2.13, -0.95), Vector3(0.062, 0.062, 0.15), fur, 0.07, Vector3(0.35, 0, 0))
	k.cut(Vector3(0, 2.055, -1.05), Vector3(0.05, 0.005, 0.06), Color("#251c30"), 0.008)
	k.ball(Vector3(0, 1.56, 0.71), Vector3(0.07, 0.11, 0.06), pale, 0.04)
	_paar(func(s: float) -> void:
		k.limb([Vector3(s * 0.08, 2.25, -0.68), Vector3(s * 0.2, 2.28, -0.65), Vector3(s * 0.31, 2.24, -0.66)], [0.026, 0.048, 0.012], fur, 0.03)
		k.cut(Vector3(s * 0.21, 2.28, -0.69), Vector3(0.075, 0.028, 0.025), pale, 0.012))
	for z: float in [-0.36, 0.5]:
		_paar(func(s: float) -> void:
			var back := z > 0.0
			_bein(k, b, false, [Vector3(s * 0.15, 1.36, z), Vector3(s * 0.16, 1.02, z - (0.05 if back else 0.0)), Vector3(s * 0.15, 0.64, z + (0.11 if back else -0.02)), Vector3(s * 0.15, 0.28, z + 0.03), Vector3(s * 0.15, 0.08, z)],
				[0.13, 0.085, 0.046, 0.034, 0.04], [fur, fur, dark, dark, dark], func() -> void:
					b.box(Vector3(s * 0.15, 0.045, z - 0.025), Vector3(0.08, 0.09, 0.105), Color("#1f1a2c"), 6, 0.4, Vector3(0.1, 0, 0), 0.4), 0.0, 0.0, 0.05))
	k.upright = 1.15
	k.tint = func(p: Vector3, n: Vector3, c: Color) -> Color:
		var out := c.lerp(dark, 0.6 * smoothstep(0.2, 0.9, n.y))
		out = out.lerp(pale, 0.8 * smoothstep(0.4, 0.85, -n.y) * smoothstep(1.4, 1.2, p.y) * smoothstep(0.95, 1.1, p.y))
		# Leuchtende Tupfen auf dem Rücken wie Sterne
		if p.y > 1.38 and p.y < 1.85 and p.z > -0.35 and stars.get_noise_3dv(p) + 1.0 < 0.2:
			return Color(glow, 0.0)
		return out
	k.swing(5, Vector3(0, 1.65, -0.45), 0.5, 0.3, 0.0, Vector3(0, 1.62, -0.45), Vector3(0, 2.1, -0.68), 0.8)
	k.into(b, 0.018, 5200)
	b.move(5, Vector3(0, 1.65, -0.45), 0.5, 0.3)
	_paar(func(s: float) -> void:
		_auge(b, Vector3(s * 0.085, 2.225, -0.84), 0.032, Vector3(s * 0.85, 0.05, -0.5), Color("#2b1c3c"), dark)
		# Geweih: Stange mit sechs Enden, leuchtet
		var stem := [Vector3(s * 0.05, 2.3, -0.72), Vector3(s * 0.2, 2.55, -0.64), Vector3(s * 0.44, 2.78, -0.6), Vector3(s * 0.58, 3.06, -0.66), Vector3(s * 0.56, 3.36, -0.76)]
		for i in 4:
			b.rod(stem[i], stem[i + 1], 0.036 - i * 0.007, 0.03 - i * 0.007, glow.lightened(0.1 * i), 15, -1.0, 9)
		for t: Array in [[0.28, Vector3(0.02, 0.2, -0.26), 0.02], [1.1, Vector3(-0.06, 0.32, -0.14), 0.019], [1.75, Vector3(0.24, 0.16, -0.06), 0.017], [2.3, Vector3(-0.14, 0.3, -0.05), 0.016], [2.85, Vector3(0.18, 0.22, 0.02), 0.014], [3.3, Vector3(-0.1, 0.2, 0.05), 0.012]]:
			var at: Vector3 = stem[int(t[0])].lerp(stem[int(t[0]) + 1], fmod(t[0], 1.0))
			b.rod(at, at + t[1] * Vector3(s, 1, 1), t[2], 0.004, glow.lightened(0.25), 15, -1.0, 8))
	b.blob(Vector3(0, 2.1, -1.09), Vector3(0.036, 0.028, 0.022), Color("#1b1524"), 6, 0.7, 0.0, 0, 0.5)
	b.move(0)
	_bueschel(b, Vector3(0, 1.56, -0.56), Vector3(0, -1, -0.35), 16, 0.22, 0.035, 0.16, pale.darkened(0.1), 8)


func _hund(b: M, at: Vector3, seed_: int, shift: float) -> void:
	var before := b.place
	b.place = before * Transform3D(Basis.IDENTITY, at)
	var grey := Color("#59606e")
	var white := Color("#f0eee8")
	var k := Koerper.new(FELL)
	k.ball(Vector3(0, 0.5, 0.02), Vector3(0.14, 0.15, 0.3), grey, 0.07)
	k.ball(Vector3(0, 0.51, -0.2), Vector3(0.14, 0.17, 0.16), grey, 0.08)
	k.limb([Vector3(0, 0.58, -0.28), Vector3(0, 0.72, -0.42)], [0.125, 0.1], grey, 0.07)
	k.ball(Vector3(0, 0.79, -0.46), Vector3(0.105, 0.1, 0.11), grey, 0.05)
	k.ball(Vector3(0, 0.75, -0.6), Vector3(0.048, 0.045, 0.09), white, 0.05, Vector3(0.15, 0, 0))
	k.cut(Vector3(0, 0.725, -0.64), Vector3(0.04, 0.005, 0.05), Color("#3a2320"), 0.008)
	k.limb([Vector3(0, 0.58, 0.28), Vector3(0, 0.74, 0.4), Vector3(0, 0.88, 0.3), Vector3(0, 0.86, 0.17)], [0.05, 0.075, 0.07, 0.03], [grey, grey, white, white], 0.04)
	_paar(func(s: float) -> void:
		k.limb([Vector3(s * 0.06, 0.85, -0.44), Vector3(s * 0.075, 0.95, -0.44)], [0.038, 0.01], grey, 0.02)
		k.cut(Vector3(s * 0.068, 0.895, -0.468), Vector3(0.018, 0.035, 0.016), Color("#c99a90"), 0.008))
	for z: float in [-0.2, 0.22]:
		_paar(func(s: float) -> void:
			var back := z > 0.0
			var hip := Vector3(s * 0.085, 0.46, z)
			k.limb([hip, Vector3(s * 0.09, 0.27, z + (0.05 if back else 0.0)), Vector3(s * 0.085, 0.05, z - 0.01), Vector3(s * 0.085, 0.035, z - 0.05)], [0.075, 0.045, 0.032, 0.034], [grey, white, white, white], 0.04)
			k.swing(4, hip, 9.0, 0.5, shift + (0.0 if (s > 0.0) == back else PI), hip, Vector3(s * 0.09, 0.27, z), 0.16))
	k.upright = 0.34
	k.tint = func(p: Vector3, n: Vector3, c: Color) -> Color:
		var mask := smoothstep(-0.5, -0.56, p.z) * smoothstep(0.02, 0.05, absf(p.x)) * smoothstep(0.86, 0.8, p.y)
		return c.lerp(white, clampf(maxf(mask, smoothstep(0.2, 0.7, -n.y) + smoothstep(0.42, 0.34, p.y)), 0.0, 1.0)) if p.y < 0.86 else c
	k.into(b, 0.0145, 1900)
	_paar(func(s: float) -> void: _auge(b, Vector3(s * 0.052, 0.81, -0.548), 0.021, Vector3(s * 0.45, 0.05, -0.9), Color("#5fb4e6"), Color("#2c3038")))
	b.blob(Vector3(0, 0.768, -0.688), Vector3(0.022, 0.018, 0.016), Color("#17141a"), 6, 0.7, 0.0, 0, 0.4)
	b.ring(Vector3(0, 0.55, -0.26), 0.155, 0.014, Vector3(0, 0.5, -1), Color("#b8242e"), 13, 0.0, 12, Vector3(0.92, 1, 1.1))
	b.rod(Vector3(0, 0.5, -0.05), Vector3(0, 0.5, 0.01), 0.163, 0.163, Color("#b8242e"), 13, 0.0, 14)
	# Zugleine zum Schlitten
	b.rod(Vector3(0, 0.62, 0.0), Vector3(-at.x * 0.8, 0.42, 1.25), 0.011, 0.011, Color("#8a2028"), 13, 0.0, 5)
	b.place = before


func m_husky(b: M) -> void:
	_hund(b, Vector3(-0.3, 0, -1.55), 1, 0.0)
	_hund(b, Vector3(0.3, 0, -1.35), 2, 1.3)
	var wood := Color("#8a5a32")
	# Schlitten: gebogene Kufen, Streben, Latten
	_paar(func(s: float) -> void:
		var way := [Vector3(s * 0.32, 0.5, -0.4), Vector3(s * 0.32, 0.26, -0.28), Vector3(s * 0.32, 0.07, 0.0), Vector3(s * 0.32, 0.035, 0.5), Vector3(s * 0.32, 0.035, 2.2)]
		for i in 4:
			b.rod(way[i], way[i + 1], 0.03, 0.03, wood.darkened(0.15), 2, 0.1, 9)
		for z: float in [0.25, 0.95, 1.6]:
			b.rod(Vector3(s * 0.32, 0.05, z), Vector3(s * 0.27, 0.36, z), 0.024, 0.02, wood, 2, 0.0, 8)
		b.rod(Vector3(s * 0.3, 0.37, -0.32), Vector3(s * 0.3, 0.37, 1.75), 0.026, 0.026, wood, 2, 0.0, 8)
		b.rod(Vector3(s * 0.28, 0.36, 1.68), Vector3(s * 0.24, 1.08, 1.86), 0.024, 0.022, wood, 2, 0.0, 8))
	b.rod(Vector3(-0.26, 1.08, 1.86), Vector3(0.26, 1.08, 1.86), 0.025, 0.025, wood.darkened(0.2), 6, 0.1, 9)
	for i in 6:
		b.box(Vector3(0, 0.4, 0.0 + i * 0.3), Vector3(0.62, 0.03, 0.13), wood.lightened(0.08 * (i % 2)), 2, 0.05, Vector3.ZERO, 0.3)
	# Ladung unter der Plane, festgezurrt
	var load_ := Koerper.new(13)
	load_.grain = 0.25
	load_.ball(Vector3(0, 0.56, 0.35), Vector3(0.27, 0.19, 0.36), Color("#b8642c"), 0.08)
	load_.ball(Vector3(0.03, 0.6, 0.85), Vector3(0.26, 0.22, 0.36), Color("#b8642c"), 0.08)
	load_.relief = func(p: Vector3, _n: Vector3) -> float: return 0.012 * sin(p.z * 26.0 + sin(p.x * 14.0) * 1.5) - 0.02 * exp(-pow(fposmod(p.z, 0.32) - 0.16, 2.0) * 1500.0)
	load_.into(b, 0.025, 1100)
	for z: float in [0.16, 0.48, 0.8, 1.12]:
		b.ring(Vector3(0, 0.55, z), 0.245, 0.012, Vector3(0, 0, 1), Color("#d9c9a0"), 13, 0.0, 16)
	# Fahrer im Parka mit Fellkapuze, eine Hand am Griff, eine winkt
	var coat := Color("#2456a8")
	var skin := Color("#e2ab85")
	var m := Koerper.new(13)
	m.grain = 0.0
	m.limb([Vector3(0, 0.86, 2.1), Vector3(0, 1.12, 2.08), Vector3(0, 1.38, 2.06)], [0.2, 0.18, 0.16], coat, 0.08)
	_paar(func(s: float) -> void:
		m.limb([Vector3(s * 0.09, 0.82, 2.1), Vector3(s * 0.1, 0.5, 2.06), Vector3(s * 0.1, 0.2, 2.12)], [0.105, 0.08, 0.075], Color("#3a322e"), 0.04))
	m.limb([Vector3(-0.17, 1.36, 2.06), Vector3(-0.27, 1.16, 1.98), Vector3(-0.2, 1.1, 1.88)], [0.075, 0.062, 0.05], coat, 0.05)
	m.ball(Vector3(0, 1.6, 2.09), Vector3(0.19, 0.2, 0.18), coat, 0.07)
	m.relief = func(p: Vector3, _n: Vector3) -> float: return 0.008 * sin(p.y * 42.0 + sin(p.x * 11.0) * 2.0)
	m.into(b, 0.018, 1900)
	b.rod(Vector3(0, 0.93, 2.095), Vector3(0, 0.99, 2.09), 0.203, 0.2, Color("#5a3a22"), 6, 0.2, 18)
	_paar(func(s: float) -> void: b.blob(Vector3(s * 0.1, 0.12, 2.07), Vector3(0.085, 0.09, 0.15), Color("#4a2f1f"), 6, 0.2, 0.05, 1, 0.6))
	b.blob(Vector3(-0.2, 1.09, 1.86), Vector3(0.06, 0.055, 0.07), Color("#c23a30"), 13, 0.0, 0.0, 0, 0.55)
	var h := Koerper.new(5, 0.1)
	h.ball(Vector3(0, 1.6, 2.0), Vector3(0.135, 0.15, 0.13), skin, 0.03)
	h.ball(Vector3(0, 1.58, 1.87), Vector3(0.026, 0.024, 0.03), skin.darkened(0.06), 0.02)
	h.cut(Vector3(0, 1.525, 1.885), Vector3(0.05, 0.013, 0.02), Color("#7a2f2a"), 0.012)
	h.into(b, 0.014, 800)
	_paar(func(s: float) -> void: _auge(b, Vector3(s * 0.05, 1.62, 1.895), 0.024, Vector3(s * 0.12, 0, -1), Color("#3a6a9a"), skin))
	b.ring(Vector3(0, 1.6, 1.95), 0.165, 0.045, Vector3(0, 0, 1), Color("#e8dfce"), 6, 0.0, 24, Vector3(1, 1, 1.05))
	_bueschel(b, Vector3(0, 1.49, 1.87), Vector3(0, -1, -0.2), 12, 0.13, 0.02, 0.1, Color("#8a4a22"), 9)
	b.move(6, Vector3(0.17, 1.38, 2.06), 4.0, 0.3)
	b.rod(Vector3(0.16, 1.37, 2.06), Vector3(0.32, 1.58, 2.04), 0.072, 0.06, coat, 13, 0.0, 12)
	b.rod(Vector3(0.32, 1.57, 2.04), Vector3(0.36, 1.82, 2.0), 0.06, 0.05, coat, 13, 0.0, 12)
	b.blob(Vector3(0.365, 1.9, 1.99), Vector3(0.06, 0.08, 0.05), Color("#c23a30"), 13, 0.0, 0.0, 0, 0.6)
	b.move(0)


func _rentier(b: M, at: Vector3, shift: float, red_nose: bool) -> void:
	var before := b.place
	b.place = before * Transform3D(Basis.IDENTITY, at)
	var fur := Color("#7a5436")
	var pale := Color("#e6d6bd")
	var dark := Color("#3f2a1c")
	var k := Koerper.new(FELL)
	k.ball(Vector3(0, 0.98, 0.05), Vector3(0.17, 0.19, 0.38), fur, 0.08)
	k.ball(Vector3(0, 1.02, -0.24), Vector3(0.165, 0.22, 0.2), fur, 0.09)
	k.limb([Vector3(0, 1.08, -0.3), Vector3(0, 1.3, -0.5), Vector3(0, 1.44, -0.56)], [0.15, 0.115, 0.09], [fur, pale, fur], 0.08)
	k.ball(Vector3(0, 1.48, -0.62), Vector3(0.085, 0.09, 0.115), fur, 0.04)
	k.ball(Vector3(0, 1.43, -0.77), Vector3(0.058, 0.055, 0.11), pale, 0.05, Vector3(0.3, 0, 0))
	k.ball(Vector3(0, 1.1, 0.44), Vector3(0.05, 0.08, 0.05), pale, 0.03)
	_paar(func(s: float) -> void: k.limb([Vector3(s * 0.07, 1.53, -0.57), Vector3(s * 0.22, 1.53, -0.55)], [0.032, 0.012], fur, 0.025))
	for z: float in [-0.25, 0.32]:
		_paar(func(s: float) -> void:
			var back := z > 0.0
			var hip := Vector3(s * 0.1, 0.92, z)
			# Galopp: vorn und hinten im Wechsel, links und rechts leicht versetzt
			var beat := shift + (PI if back else 0.0) + s * 0.35
			k.limb([hip, Vector3(s * 0.105, 0.66, z - (0.03 if back else 0.0)), Vector3(s * 0.1, 0.42, z + (0.07 if back else -0.01)), Vector3(s * 0.1, 0.1, z)], [0.09, 0.058, 0.033, 0.03], [fur, fur, dark, dark], 0.04)
			k.swing(4, hip, 13.0, 0.62, beat, hip, Vector3(s * 0.1, 0.42, z), 0.19)
			b.move(4, b.place * hip, 13.0, 0.62, beat)
			b.rod(Vector3(s * 0.1, 0.12, z), Vector3(s * 0.1, 0.0, z - 0.02), 0.033, 0.043, Color("#1d1410"), 6, 0.3, 7)
			b.move(0))
	k.upright = 0.8
	k.tint = func(p: Vector3, n: Vector3, c: Color) -> Color: return c.lerp(pale, 0.8 * smoothstep(0.4, 0.85, -n.y) * smoothstep(0.75, 0.85, p.y)).lerp(dark, 0.4 * smoothstep(0.6, 0.95, n.y) * smoothstep(-0.4, -0.2, p.z))
	k.into(b, 0.017, 1400)
	_paar(func(s: float) -> void:
		_auge(b, Vector3(s * 0.07, 1.505, -0.685), 0.024, Vector3(s * 0.85, 0.05, -0.5), Color("#2a170c"), dark)
		var stem := [Vector3(s * 0.04, 1.56, -0.57), Vector3(s * 0.15, 1.75, -0.48), Vector3(s * 0.3, 1.98, -0.46), Vector3(s * 0.27, 2.24, -0.56)]
		for i in 3:
			b.rod(stem[i], stem[i + 1], 0.026 - i * 0.006, 0.02 - i * 0.006, pale.darkened(0.28), 2, 0.1, 6)
		for t: Array in [[0.4, Vector3(0.0, 0.1, -0.2)], [1.3, Vector3(0.14, 0.14, 0.02)], [2.1, Vector3(0.14, 0.14, 0.04)]]:
			var root: Vector3 = stem[int(t[0])].lerp(stem[int(t[0]) + 1], fmod(t[0], 1.0))
			b.rod(root, root + t[1] * Vector3(s, 1, 1), 0.015, 0.004, pale.darkened(0.2), 2, 0.1, 6))
	b.blob(Vector3(0, 1.415, -0.885), Vector3.ONE * (0.042 if red_nose else 0.027), Color("#ff3b2a") if red_nose else Color("#1c1311"), 0, -1.0 if red_nose else 0.6, 0.0, 0, 0.5)
	# Geschirr mit Schellen
	b.ring(Vector3(0, 1.1, -0.33), 0.2, 0.017, Vector3(0, 0.6, -1), Color("#b3202a"), 6, 0.3, 14, Vector3(0.85, 1, 1.15))
	b.rod(Vector3(0, 0.98, 0.0), Vector3(0, 0.98, 0.06), 0.197, 0.197, Color("#b3202a"), 6, 0.3, 16)
	for i in 5:
		var a := (i - 2) * 0.5
		b.blob(Vector3(sin(a) * 0.17, 1.02 - cos(a) * 0.14, -0.43 + cos(a) * 0.02), Vector3.ONE * 0.026, Color("#e0a92e"), 0, 0.85, 0.0, 0, 0.35)
	b.place = before


func m_schlitten(b: M) -> void:
	for row in 2:
		_paar(func(s: float) -> void: _rentier(b, Vector3(s * 0.42, 0, -4.85 + row * 1.55), row * 1.9 + s * 0.8, row == 0 and s < 0.0))
	var red := Color("#a81c26")
	var gold := Color("#d9a032")
	var wood := Color("#6e4224")
	# Leinen
	_paar(func(s: float) -> void:
		b.rod(Vector3(s * 0.42, 1.0, -4.6), Vector3(s * 0.42, 1.0, -3.3), 0.014, 0.014, Color("#5a1a1c"), 6, 0.2, 5)
		b.rod(Vector3(s * 0.42, 1.0, -3.3), Vector3(s * 0.25, 0.72, -1.55), 0.014, 0.014, Color("#5a1a1c"), 6, 0.2, 5))
	# Wanne: geschwungene Schale mit goldenem Rand
	var side := func(z: float) -> Vector2:   # Unterkante, Oberkante
		var t := inverse_lerp(-1.6, 1.25, z)
		return Vector2(0.42 + 0.5 * pow(maxf(0.0, 0.3 - t) / 0.3, 2.0), 0.86 + 0.42 * pow(maxf(0.0, 0.32 - t) / 0.32, 1.6) + 0.75 * smoothstep(0.62, 1.0, t))
	_paar(func(s: float) -> void:
		for skin_: float in [0.0, 0.05]:
			b.inside = (s < 0.0) == (skin_ == 0.0)
			b.grid(8, 26, func(u: float, v: float) -> Vector3:
				var z := lerpf(-1.6, 1.25, u)
				var e: Vector2 = side.call(z)
				var bulge := 0.52 + 0.13 * sin(PI * v * 0.8) * sin(PI * clampf(u * 1.1, 0.0, 1.0)) - 0.32 * pow(maxf(0.0, 0.25 - u) / 0.25, 2.0) - skin_
				return Vector3(s * bulge, lerpf(e.x, e.y, v), z), red.darkened(0.35) if skin_ > 0.0 else red, 0, 0.75, func(u: float, v: float) -> Color:
					if skin_ > 0.0: return red.darkened(0.4)
					return gold if absf(v - 0.125) < 0.02 else (red.darkened(0.25) if v < 0.1 else red))
			if skin_ == 0.0:   # goldene Sterne entlang der Wand
				for i in 5:
					var u := 0.3 + i * 0.15
					var e: Vector2 = side.call(lerpf(-1.6, 1.25, u))
					var at := Vector3(s * (0.53 + 0.13 * sin(PI * 0.44) * sin(PI * clampf(u * 1.1, 0.0, 1.0))), lerpf(e.x, e.y, 0.55), lerpf(-1.6, 1.25, u))
					for r in 3:
						var way_ := Vector3(0, sin(r * PI / 3.0), cos(r * PI / 3.0)) * 0.085
						b.rod(at - way_, at + way_, 0.012, 0.012, gold, 0, 0.8, 5)
		b.inside = false
		var last := Vector3.ZERO
		for i in 21:
			var z := lerpf(-1.6, 1.25, i / 20.0)
			var u := i / 20.0
			var e: Vector2 = side.call(z)
			var p := Vector3(s * (0.52 + 0.13 * sin(PI * 0.8) * sin(PI * clampf(u * 1.1, 0.0, 1.0)) - 0.32 * pow(maxf(0.0, 0.25 - u) / 0.25, 2.0) - 0.02), e.y, z)
			if i > 0:
				b.rod(last, p, 0.034, 0.034, gold, 0, 0.8, 7)
			last = p
		# Kufen, vorn eingerollt
		var way: Array[Vector3] = []
		for i in 9:
			var a := -0.6 + i * 0.52
			way.append(Vector3(s * 0.5, 0.36 - cos(a) * 0.3 * (1.0 - i * 0.055), -1.55 - sin(a) * 0.3 * (1.0 - i * 0.055)))
		way.push_front(Vector3(s * 0.5, 0.045, 1.45))
		for i in way.size() - 1:
			b.rod(way[i], way[i + 1], 0.036, 0.036, gold.darkened(0.1), 0, 0.7, 8)
		for z: float in [-0.95, 0.0, 0.95]:
			b.rod(Vector3(s * 0.5, 0.06, z), Vector3(s * 0.46, 0.48, z), 0.03, 0.026, wood, 2, 0.1, 8))
	b.box(Vector3(0, 0.45, -0.1), Vector3(0.98, 0.07, 2.35), wood, 2, 0.1, Vector3.ZERO, 0.3)
	b.inside = true
	b.grid(6, 12, func(u: float, v: float) -> Vector3: return Vector3(lerpf(-0.54, 0.54, u), lerpf(0.45, 1.58, v), 1.22 + 0.1 * sin(PI * v) - 0.08 * cos((u - 0.5) * PI)), red, 0, 0.7)
	b.inside = false
	b.grid(6, 12, func(u: float, v: float) -> Vector3: return Vector3(lerpf(-0.54, 0.54, u), lerpf(0.45, 1.58, v), 1.17 + 0.1 * sin(PI * v) - 0.08 * cos((u - 0.5) * PI)), red.darkened(0.35), 0, 0.4)
	for back in 2:
		b.inside = back == 1
		b.grid(6, 10, func(u: float, v: float) -> Vector3: return Vector3(lerpf(-0.24, 0.24, u), lerpf(0.88, 1.27, v), -1.58 - 0.07 * cos((u - 0.5) * PI) + 0.03 * back), red.darkened(0.35 * back), 0, 0.7)
	b.inside = false
	b.box(Vector3(0, 0.72, -0.25), Vector3(0.96, 0.12, 0.4), Color("#4a1a20"), 6, 0.2, Vector3.ZERO, 0.45)
	# Geschenkesack
	var sack := Koerper.new(13)
	sack.grain = 0.0
	sack.ball(Vector3(0, 1.0, 0.68), Vector3(0.46, 0.5, 0.44), Color("#8a6238"), 0.1)
	sack.ball(Vector3(0.05, 1.4, 0.64), Vector3(0.36, 0.34, 0.34), Color("#8a6238"), 0.12)
	sack.limb([Vector3(0.05, 1.6, 0.62), Vector3(0.06, 1.8, 0.6), Vector3(0.05, 1.95, 0.6)], [0.22, 0.13, 0.22], Color("#8a6238"), 0.07)
	sack.cut(Vector3(0.05, 2.0, 0.6), Vector3(0.17, 0.12, 0.17), Color("#4a3018"), 0.03)
	sack.relief = func(p: Vector3, _n: Vector3) -> float: return 0.012 * sin(atan2(p.x, p.z - 0.62) * 13.0 + p.y * 3.0) * smoothstep(0.9, 1.7, p.y) + 0.012 * sin(p.y * 17.0 + p.x * 9.0)
	sack.into(b, 0.03, 1600)
	b.ring(Vector3(0.06, 1.79, 0.6), 0.145, 0.025, Vector3.UP, gold, 13, 0.1, 16)
	for g: Array in [[Vector3(-0.3, 1.0, 0.22), 0.27, Color("#2f7a3c"), gold, 0.3], [Vector3(0.26, 0.98, 0.18), 0.23, Color("#2456a8"), Color("#f0ece2"), -0.4], [Vector3(0.05, 2.02, 0.58), 0.2, Color("#c8342e"), Color("#f0ece2"), 0.7], [Vector3(-0.28, 1.62, 0.95), 0.2, Color("#7a3a94"), gold, -0.2]]:
		var turn := Vector3(0.12, g[4], 0.08)
		b.box(g[0], Vector3.ONE * g[1], g[2], 0, 0.45, turn, 0.08)
		b.box(g[0], Vector3(g[1] * 0.2, g[1] * 1.03, g[1] * 1.03), g[3], 13, 0.3, turn, 0.04)
		b.box(g[0], Vector3(g[1] * 1.03, g[1] * 1.03, g[1] * 0.2), g[3], 13, 0.3, turn, 0.04)
		for t: float in [-1.0, 1.0]:
			b.ring(g[0] + Vector3(t * g[1] * 0.2, g[1] * 0.6, 0), g[1] * 0.17, g[1] * 0.05, Vector3(0, 0.2, 1), g[3], 13, 0.3, 8)
	# Kutscher: ein Lebkuchenmann mit Mütze, hält die Leinen
	var cookie := Color("#a8662e")
	var icing := Color("#f6f0e6")
	b.move(6, Vector3(0, 0.75, -0.25), 6.5, 0.05)
	var m := Koerper.new(4)
	m.grain = 0.0
	m.ball(Vector3(0, 1.1, -0.27), Vector3(0.22, 0.31, 0.12), cookie, 0.05)
	m.ball(Vector3(0, 1.56, -0.3), Vector3(0.24, 0.23, 0.12), cookie, 0.06)
	_paar(func(s: float) -> void:
		m.limb([Vector3(s * 0.16, 1.28, -0.28), Vector3(s * 0.34, 1.16, -0.36), Vector3(s * 0.27, 1.08, -0.6)], [0.095, 0.085, 0.09], cookie, 0.05)
		m.limb([Vector3(s * 0.1, 0.86, -0.28), Vector3(s * 0.15, 0.83, -0.55), Vector3(s * 0.16, 0.62, -0.72)], [0.11, 0.1, 0.1], cookie, 0.05))
	m.swing(6, Vector3(0, 0.75, -0.25), 6.5, 0.05, 0.0, Vector3(0, 0.7, -0.3), Vector3(0, 0.95, -0.3))
	m.into(b, 0.02, 1700)
	b.move(6, Vector3(0, 0.75, -0.25), 6.5, 0.05)
	_paar(func(s: float) -> void:
		_auge(b, Vector3(s * 0.085, 1.61, -0.405), 0.035, Vector3(s * 0.1, 0, -1), Color("#3a2010"), cookie.darkened(0.2))
		b.ring(Vector3(s * 0.285, 1.09, -0.52), 0.095, 0.014, Vector3(s * -0.3, -0.3, -1), icing, 5, 0.2, 14)
		b.rod(Vector3(s * 0.26, 1.08, -0.68), Vector3(s * 0.3, 0.98, -1.65), 0.012, 0.012, Color("#5a1a1c"), 6, 0.2, 5))
	for i in 7:
		var a := (i - 3) * 0.3
		b.blob(Vector3(sin(a) * 0.11, 1.555 - cos(a) * 0.075, -0.415), Vector3(0.018, 0.016, 0.012), icing, 5, 0.2, 0.0, 0, 0.35)
	for y: float in [1.0, 1.12, 1.24]:
		b.blob(Vector3(0, y, -0.392), Vector3(0.028, 0.028, 0.018), Color("#d6342c"), 0, 0.8, 0.0, 0, 0.4)
	b.ring(Vector3(0, 1.73, -0.29), 0.185, 0.042, Vector3(0, 1, 0.1), icing, 13, 0.0, 18, Vector3(1, 1, 0.8))
	b.rod(Vector3(0, 1.74, -0.29), Vector3(0.04, 1.96, -0.22), 0.175, 0.09, red, 13, 0.0, 14)
	b.rod(Vector3(0.04, 1.95, -0.22), Vector3(0.18, 2.02, -0.1), 0.09, 0.03, red, 13, 0.0, 12)
	b.blob(Vector3(0.21, 1.99, -0.07), Vector3.ONE * 0.06, icing, 13, 0.0, 0.1, 1, 0.6)
	b.move(0)
	for i in 3:
		b.rod(Vector3(-0.23 + i * 0.05, 1.37, -0.34), Vector3(-0.18 + i * 0.05, 1.37, -0.42), 0.02, 0.02, Color("#2f7a3c"), 13, 0.0, 6)


func _init() -> void:
	fern = {husky = 1200, schlitten = 1700, triceratops = 550, triceratops_lauf = 550, steinbock = 800, hirsch_licht = 600, murmeltier = 350}
