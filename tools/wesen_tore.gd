extends "res://tools/wesen_zaeune.gd"
## Neun Pfosten am Startbogen, vor dem man beim Countdown steht. Aufruf mit
##   nur=post_eis,post_kristall,post_ski,post_laterne_eis,post_neon,post_saturn,post_galaxie,post_pharao,post_basalt   (sonst baut es auch die Banden)
## Boden bei y = 0.4, die Fahrbahn liegt je nach Seite links oder rechts.


func _init() -> void:
	fern = {post_eis = 420, post_kristall = 520, post_ski = 600, post_laterne_eis = 700, post_neon = 800, post_saturn = 800, post_galaxie = 700, post_pharao = 700, post_basalt = 600}


## Großer Kristall: sechs Flächen mit gebrochenen Kanten, die Spitze in zwei Stufen, Risse im Inneren.
func _riese(b: M, foot: Vector3, top: Vector3, r: float, c: Color, gloss: float, seed_: int) -> void:
	var up := (top - foot).normalized()
	var s := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD).normalized()
	var t := s.cross(up)
	var long := foot.distance_to(top)
	var tip := top + (s * sin(seed_ * 2.3) + t * cos(seed_ * 1.7)) * r * 0.25
	var ring_ := func(i: int, high: float, wide: float) -> Vector3:   # Ecke i von 12, je zwei bilden eine gebrochene Kante
		var a := TAU * (i / 2) / 6.0 + (0.11 if i % 2 else -0.11) + seed_
		var h := high + (0.05 * sin((i / 2) * 2.1 + seed_) if high > 0.1 else 0.0)
		return foot + up * long * h + (s * cos(a) + t * sin(a)) * r * wide * (1.0 + 0.09 * sin((i / 2) * 1.7 + seed_))
	var steps := [[0.0, 0.8], [0.34, 1.0], [0.7, 0.93], [0.87, 0.5]]
	for i in 12:
		var k := (i + 1) % 12
		var edge := i % 2 == 0
		for row in steps.size() - 1:
			var p: Vector3 = ring_.call(i, steps[row][0], steps[row][1])
			var q: Vector3 = ring_.call(k, steps[row][0], steps[row][1])
			var u: Vector3 = ring_.call(k, steps[row + 1][0], steps[row + 1][1])
			var w: Vector3 = ring_.call(i, steps[row + 1][0], steps[row + 1][1])
			var n := (q - p).cross(w - p).normalized()
			if n.dot((p + q) * 0.5 - foot - up * long * steps[row][0]) < 0.0:
				n = -n
			var tone := c.lightened(0.4) if edge else c.darkened(0.22 * (0.5 + 0.5 * sin(i * 1.3 + seed_))).lightened(0.09 * row)
			_flaeche(b, [p, q, u, w], n, tone, 15, gloss)
		var p: Vector3 = ring_.call(i, 0.87, 0.5)
		var q: Vector3 = ring_.call(k, 0.87, 0.5)
		_flaeche(b, [p, q, tip], ((p + q) * 0.5 - foot - up * long * 0.85).normalized(), c.lightened(0.45 if edge else 0.25), 15, gloss)


## Kristallgruppe um einen großen in der Mitte, kleine wachsen aus den Seiten.
func _gruppe(b: M, tones: Array, gloss: float, seed_: int) -> void:
	_riese(b, Vector3(0, -0.1, 0), Vector3(0.0, 9.7, -0.35), 0.78, tones[0], gloss, seed_)
	for i in 6:
		var a := TAU * i / 6.0 + 0.4 + seed_
		var out := Vector3(cos(a), 0, sin(a))
		var tall: float = [4.7, 2.6, 5.9, 3.2, 4.1, 2.2][i]
		_riese(b, out * 0.6 + Vector3.UP * 0.0, out * (0.75 + tall * 0.13) + Vector3.UP * tall, 0.24 + tall * 0.05, tones[(i + 1) % tones.size()], gloss, seed_ + i + 1)
	for i in 16:
		var a := i * 2.4 + seed_
		var out := Vector3(cos(a), 0, sin(a))
		var foot := out * (0.95 + 0.25 * (i % 3)) + Vector3.UP * 0.25
		_kristall(b, foot, foot + out * 0.35 + Vector3.UP * (0.5 + 0.35 * (i % 4)), 0.1 + 0.02 * (i % 3), tones[i % tones.size()], gloss, i + seed_)
	for i in 7:   # Ableger an der großen Säule
		var a := i * 1.9 + seed_
		var out := Vector3(cos(a), 0, sin(a))
		var foot := out * 0.6 + Vector3(0, 2.2 + i * 0.6, -0.08 - i * 0.022)
		_kristall(b, foot, foot + out * (0.36 + 0.1 * (i % 3)) + Vector3.UP * 0.42, 0.085, tones[(i + 2) % tones.size()], gloss, i + seed_ + 40)


func _fuss(b: M, c: Color, skin: int, gloss: float, seed_: int) -> void:
	for i in 7:
		var a := TAU * i / 7.0 + seed_
		b.blob(Vector3(cos(a) * 0.85, 0.12, sin(a) * 0.82), Vector3(0.62, 0.5 + 0.18 * sin(i * 2.7), 0.6), c.darkened(0.12 * (i % 3)), skin, gloss, 0.36, seed_ + i, 0.6)
	b.blob(Vector3(0, 0.1, 0), Vector3(0.95, 0.75, 0.95), c, skin, gloss, 0.3, seed_ + 9, 0.7)


func m_post_eis(b: M) -> void:
	_fuss(b, Color("#7fc0ea"), 15, 0.55, 3)
	_gruppe(b, [Color("#bfe4f8"), Color("#9ad2f4"), Color("#dbf3ff"), Color("#8cc6ee")], 0.85, 2)
	for i in 8:   # Schneekissen
		var a := i * 2.4
		b.blob(Vector3(cos(a) * (0.9 + 0.1 * (i % 3)), 0.46 + 0.08 * (i % 2), sin(a) * (0.9 + 0.1 * (i % 3))), Vector3(0.42, 0.14, 0.38), Color("#f6fbff"), 5, 0.0, 0.3, i, 0.5)
	b.blob(Vector3(0, -0.05, 0), Vector3(1.6, 0.42, 1.45), Color("#f1f7fd"), 5, 0.0, 0.22, 20, 0.9)


func m_post_kristall(b: M) -> void:
	_fuss(b, Color("#51418a"), 1, 0.15, 5)
	_gruppe(b, [Color("#b07af4"), Color("#ff8ad6"), Color("#7adcff"), Color("#d8a8ff"), Color("#8af0d0")], -1.0, 4)
	for i in 5:   # Leuchtpilze am Fuß
		var a := i * 1.3 + 0.5
		var foot := Vector3(cos(a) * 1.3, 0.42 - 0.06 * (i % 2), sin(a) * 1.2)
		var tall := 0.28 + 0.1 * (i % 3)
		_rohr(b, [foot, foot + Vector3(0.02, tall * 0.5, 0), foot + Vector3(0, tall, 0.02)], 0.035, Color("#e6ddff"), 5, 0.2, 7)
		b.blob(foot + Vector3.UP * tall, Vector3(0.15, 0.09, 0.15), [Color("#7af0ff"), Color("#ff9ae0")][i % 2], 0, -1.0, 0.05, i, 0.5)


func _ski(b: M, foot: Vector3, lean: float, turn: float, long: float, c: Color, stripe: Color) -> void:
	var before := b.place
	b.place = before * Transform3D(Basis.from_euler(Vector3(0, turn, lean)), foot)
	# Umriss: hinten gerundet, in der Mitte schmaler, vorn aufgebogene Schaufel. Querschnitt mit Stahlkanten
	b.grid(30, 8, func(u: float, v: float) -> Vector3:
		var wide := 0.2 * (0.86 + 0.5 * pow(absf(v - 0.45), 2.0) * 2.0) * minf(1.0, sqrt(maxf(v, 0.0) * 26.0)) * sqrt(clampf((1.0 - v) * 13.0, 0.0, 1.0))
		var flat: float = [1, 1, 0, -1, -1, -1, 0, 1, 1][roundi(u * 8)]
		var side: float = [0, -1, -1.06, -1, 0, 1, 1.06, 1, 0][roundi(u * 8)]
		var bend := -0.42 * pow(maxf(v - 0.86, 0.0) / 0.14, 2.0) + 0.06 * sin(PI * v)
		return Vector3(side * wide, v * long, bend + flat * 0.035), c, 0, 0.65, func(u: float, v: float) -> Color:
			var col := roundi(u * 8)
			if col == 2 or col == 6:
				return Color("#c9ced8")
			if col >= 3 and col <= 5:
				return Color("#22242e")
			var band := fposmod(v * 6.0 + (0.0 if col == 0 or col == 8 else 0.35), 2.0)
			return Color("#f6f4ee") if v > 0.9 or (v > 0.55 and v < 0.6) else (stripe if band < 0.45 and v > 0.2 else c))
	# Bindung
	_kasten(b, Vector3(0, long * 0.4, 0.09), Vector3(0.22, 0.95, 0.05), Color("#30333f"), 0, 0.4, Vector3.ZERO, 0.012)
	_kasten(b, Vector3(0, long * 0.4 + 0.4, 0.15), Vector3(0.24, 0.2, 0.13), Color("#e9ebf0"), 0, 0.5, Vector3(0.2, 0, 0), 0.03)
	_kasten(b, Vector3(0, long * 0.4 - 0.36, 0.17), Vector3(0.22, 0.28, 0.17), Color("#e9ebf0"), 0, 0.5, Vector3(-0.15, 0, 0), 0.03)
	_kasten(b, Vector3(0, long * 0.4 - 0.46, 0.28), Vector3(0.1, 0.3, 0.05), Color("#ff9a2a"), 0, 0.4, Vector3(-0.35, 0, 0), 0.015)
	b.place = before


func m_post_ski(b: M) -> void:
	_ski(b, Vector3(-0.42, 0.0, 0.0), -0.035, 0.12, 9.6, Color("#e23a40"), Color("#ffd24a"))
	_ski(b, Vector3(0.42, 0.0, 0.02), 0.035, -0.12, 9.6, Color("#2f7fe8"), Color("#f6f4ee"))
	_ski(b, Vector3(-0.1, 0.0, -0.4), 0.05, 2.9, 8.4, Color("#2fae6a"), Color("#f6f4ee"))
	_ski(b, Vector3(0.12, 0.0, -0.42), -0.05, 3.35, 8.2, Color("#f0a02a"), Color("#8a2f8c"))
	# Stöcke mit Teller, Griff und Schlaufe
	for s: float in [-1.0, 1.0]:
		var foot := Vector3(s * 0.95, 0.1, 0.25)
		var top := Vector3(s * 0.1, 7.6, 0.2)
		_rohr(b, [foot, top], 0.045, Color("#c4cad6"), 0, 0.8, 8)
		var up := (top - foot).normalized()
		_rohr(b, [top - up * 0.75, top - up * 0.5, top - up * 0.25, top], 0.085, Color("#26272f"), 6, 0.2, 9, func(_u: float, v: float) -> float: return 0.85 + 0.18 * absf(sin(v * 9.0)))
		b.blob(top, Vector3.ONE * 0.12, Color("#e23a40"), 0, 0.5, 0.0, 0, 0.5)
		b.ring(foot + up * 0.75, 0.24, 0.03, up, Color("#26272f"), 0, 0.3, 16)
		for k in 4:
			var a := TAU * k / 4.0
			_rohr(b, [foot + up * 0.75, foot + up * 0.75 + Vector3(cos(a), 0, sin(a)) * 0.24], 0.02, Color("#26272f"), 0, 0.3, 5)
		_rohr(b, range(9).map(func(k: int) -> Vector3: return top + Vector3(s * (0.1 + 0.16 * sin(PI * k / 8.0)), -0.05 - 0.55 * sin(PI * k / 16.0) * (1.0 if k < 5 else 1.0) + (0.0 if k < 5 else 0.12 * (k - 4)), 0.06)), 0.022, Color("#e23a40"), 13, 0.0, 5)
	# Gurte, Wimpel und eine Laterne
	for y: float in [2.3, 6.1]:
		for k in 2:
			var way := range(25).map(func(i: int) -> Vector3: return Vector3(cos(TAU * i / 24.0) * (0.78 - 0.012 * y), y + k * 0.16, -0.17 + sin(TAU * i / 24.0) * 0.52))
			_rohr(b, way, 0.055, Color("#7a4a2a") if k == 0 else Color("#8c5833"), 6, 0.2, 6)
	_kasten(b, Vector3(0, 6.18, 0.37), Vector3(0.3, 0.3, 0.07), Color("#d9b04a"), 0, 0.8, Vector3.ZERO, 0.02)
	_kasten(b, Vector3(0, 2.38, 0.37), Vector3(0.3, 0.3, 0.07), Color("#d9b04a"), 0, 0.8, Vector3.ZERO, 0.02)
	for i in 9:
		var a := i * 2.4
		b.blob(Vector3(cos(a) * 0.85, 0.02, sin(a) * 0.62 - 0.1), Vector3(0.7, 0.36 + 0.08 * (i % 3), 0.6), Color("#f3f8fd"), 5, 0.0, 0.24, i, 0.6)
	b.blob(Vector3(0, 0.1, -0.1), Vector3(1.1, 0.5, 0.85), Color("#f6fafe"), 5, 0.0, 0.2, 12, 0.8)


func m_post_laterne_eis(b: M) -> void:
	var ice := Color("#a8d6f4")
	var frame := Color("#3b5aa8")
	_fuss(b, Color("#56679f"), 15, 0.3, 7)
	b.blob(Vector3(0, 0.0, 0), Vector3(1.35, 0.42, 1.2), Color("#eaf3fb"), 5, 0.0, 0.2, 21, 0.8)
	# Verdrehte Eissäule mit acht Graten
	b.grid(26, 32, func(u: float, v: float) -> Vector3:
		var a := TAU * u
		var r := (0.44 + 0.2 * pow(1.0 - v, 3.0) + 0.14 * pow(v, 8.0)) * (1.0 + 0.1 * absf(sin(a * 4.0 + v * 3.6)) + 0.03 * sin(v * 26.0))
		return Vector3(cos(a) * r, 0.3 + v * 6.1, sin(a) * r), ice, 15, 0.8, func(u: float, v: float) -> Color:
			return ice.lerp(Color("#5f9fe0"), 0.7 * (1.0 - absf(sin(TAU * u * 4.0 + v * 3.6)))).lightened(0.12 * v))
	for y: float in [1.7, 4.0]:
		b.ring(Vector3(0, y, 0), 0.52, 0.09, Vector3.UP, frame, 0, 0.7, 24)
		for i in 8:
			var a := TAU * i / 8.0
			b.blob(Vector3(cos(a) * 0.62, y, sin(a) * 0.62), Vector3.ONE * 0.05, Color("#8affe0"), 0, -1.0, 0.0, 0, 0.35)
	# Laterne: Boden, sechs Leuchtscheiben mit Sprossen, Dach mit Schnee und Eiszapfen
	b.lathe_at(Vector3(0, 6.35, 0), [Vector2(0.4, 0), Vector2(0.62, 0.12), Vector2(0.95, 0.3), Vector2(0.98, 0.42), Vector2(0.86, 0.48), Vector2(0, 0.5)], 24, frame, 0, 0.6)
	for i in 6:
		var a := TAU * i / 6.0
		var e := TAU * (i + 1) / 6.0
		var p := Vector3(cos(a), 0, sin(a)) * 0.72
		var q := Vector3(cos(e), 0, sin(e)) * 0.72
		var n := (p + q).normalized()
		_flaeche(b, [p + Vector3.UP * 6.85, q + Vector3.UP * 6.85, q * 1.08 + Vector3.UP * 8.3, p * 1.08 + Vector3.UP * 8.3], n, Color("#9affe6") if i % 2 == 0 else Color("#7fe6ff"), 0, -1.0)
		_rohr(b, [p * 1.03 + Vector3.UP * 6.8, p * 1.12 + Vector3.UP * 8.35], 0.055, frame, 0, 0.7, 7)
		var mid := (p + q) * 0.53
		_rohr(b, [mid * 0.97 + Vector3.UP * 6.85, mid * 1.05 + Vector3.UP * 8.3], 0.022, frame, 0, 0.7, 5)
		_rohr(b, [p * 1.06 + Vector3.UP * 7.6, q * 1.06 + Vector3.UP * 7.6], 0.026, frame, 0, 0.7, 5)
		for k in 3:   # Eiszapfen
			var at := p.lerp(q, (k + 0.5) / 3.0) * 1.42 + Vector3.UP * 8.33
			b.spike(at, at + Vector3.DOWN * (0.22 + 0.16 * absf(sin(i * 2.0 + k * 1.7))), 0.045, Color("#d6f1ff"), 15, 0.8, 5)
	b.grid(6, 12, func(u: float, v: float) -> Vector3:
		var a := TAU * roundf(u * 12.0) / 12.0
		var wide := lerpf(1.12, 0.06, pow(v, 0.7)) * (1.0 if roundi(u * 12.0) % 2 == 0 else 0.9)
		return Vector3(cos(a) * wide, 8.3 + 1.1 * v, sin(a) * wide), frame, 0, 0.55)
	for i in 6:
		var a := TAU * (i + 0.5) / 6.0
		b.blob(Vector3(cos(a) * 0.6, 8.62, sin(a) * 0.6), Vector3(0.36, 0.12, 0.34), Color("#f4f9ff"), 5, 0.0, 0.25, i, 0.5)
	b.blob(Vector3(0, 9.05, 0), Vector3(0.36, 0.16, 0.36), Color("#f8fcff"), 5, 0.0, 0.2, 9, 0.5)
	_riese(b, Vector3(0, 9.1, 0), Vector3(0, 9.62, 0), 0.1, Color("#8affe0"), -1.0, 3)
	# Schwebende Lichter ziehen um die Säule
	for i in 12:
		var y := 2.5 + i * 0.34
		b.move(2, Vector3(0, y, 0), 0.35 + 0.1 * (i % 3), 0.0, i * 0.7)
		b.blob(Vector3(cos(i * 1.9) * 0.95, y, sin(i * 1.9) * 0.95), Vector3.ONE * (0.07 + 0.03 * (i % 3)), [Color("#8affe0"), Color("#ff9af2"), Color("#9aa8ff")][i % 3], 0, -1.0, 0.0, 0, 0.5)
	b.move(0)


func m_post_neon(b: M) -> void:
	var dark := Color("#23264c")
	var steel := Color("#4a5080")
	var pink := Color("#ff4ac0")
	var cyan := Color("#5ae8ff")
	# Sockel mit Schrauben und Lüftung
	_kasten(b, Vector3(0, 0.45, 0), Vector3(2.0, 0.9, 2.0), dark, 12, 0.4, Vector3.ZERO, 0.12)
	_kasten(b, Vector3(0, 0.98, 0), Vector3(1.6, 0.2, 1.6), steel, 0, 0.6, Vector3.ZERO, 0.06)
	for i in 4:
		var turn := Basis(Vector3.UP, i * PI / 2.0)
		for x: float in [-0.8, 0.8]:
			_stift(b, turn * Vector3(x, 0.2, 1.0), turn * Vector3.BACK, 0.055, 0.04, Color("#8d94c0"), 0, 0.8)
			_stift(b, turn * Vector3(x, 0.7, 1.0), turn * Vector3.BACK, 0.055, 0.04, Color("#8d94c0"), 0, 0.8)
		for k in 4:
			_kasten(b, turn * Vector3(0, 0.3 + k * 0.12, 1.01), Vector3(0.9, 0.05, 0.05), steel, 0, 0.5, Vector3(0.5, i * PI / 2.0, 0), 0.012)
		_rohr(b, [turn * Vector3(-0.8, 1.12, 0.82), turn * Vector3(0.8, 1.12, 0.82)], 0.03, cyan if i % 2 == 0 else pink, 0, -1.0, 6)
	# Achteckige Säule aus Platten, in den Fugen Leuchtröhren
	for row in 4:
		var y := 1.1 + row * 1.8
		b.lathe_at(Vector3(0, y, 0), [Vector2(0.0, 0.0), Vector2(0.52, 0.0), Vector2(0.56, 0.05), Vector2(0.56, 1.62), Vector2(0.52, 1.68), Vector2(0.0, 1.68)], 8, dark if row % 2 == 0 else dark.lightened(0.07), 12, 0.45)
		b.ring(Vector3(0, y + 1.74, 0), 0.5, 0.055, Vector3.UP, [cyan, pink, Color("#ffe45a"), cyan][row], 0, -1.0, 20)
		for i in 4:
			var turn := Basis(Vector3.UP, i * PI / 2.0 + PI / 8.0)
			_rohr(b, [turn * Vector3(0, y + 0.12, 0.6), turn * Vector3(0, y + 1.56, 0.6)], 0.03, pink if (i + row) % 2 == 0 else cyan, 0, -1.0, 6)
			for e: float in [0.12, 1.56]:
				_kasten(b, turn * Vector3(0, y + e, 0.6), Vector3(0.12, 0.1, 0.12), steel, 0, 0.6, Vector3(0, i * PI / 2.0 + PI / 8.0, 0), 0.02)
	# Anzeigen mit Pfeilen in beide Fahrtrichtungen
	for s: float in [-1.0, 1.0]:
		_kasten(b, Vector3(0, 3.9, s * 0.68), Vector3(1.0, 1.5, 0.16), Color("#12142e"), 0, 0.8, Vector3.ZERO, 0.04)
		for x: float in [-0.5, 0.5]:
			_rohr(b, [Vector3(x, 3.15, s * 0.76), Vector3(x, 4.65, s * 0.76)], 0.028, cyan, 0, -1.0, 6)
		for k in 3:
			b.move(13, Vector3.ZERO, 2.4, 0.0, k * 0.9)
			_rohr(b, [Vector3(-0.28, 3.4 + k * 0.38, s * 0.78), Vector3(0, 3.6 + k * 0.38, s * 0.78), Vector3(0.28, 3.4 + k * 0.38, s * 0.78)], 0.045, Color("#ffe45a"), 0, -1.0, 6)
		b.move(0)
	# Kabel
	for i in 3:
		var a := 0.9 + i * 0.5
		_rohr(b, range(9).map(func(k: int) -> Vector3: return Vector3(cos(a), 0, sin(a)) * (0.62 + 0.16 * sin(PI * k / 8.0)) + Vector3.UP * (1.1 + k * 0.8)), 0.035, Color("#15162a"), 0, 0.3, 6)
	# Schwebende Ringe
	for i in 3:
		var y: float = [2.6, 5.6, 7.6][i]
		b.move(2, Vector3(0, y, 0), [0.8, -1.1, 0.9][i])
		b.ring(Vector3(0, y, 0), 1.12, 0.05, Vector3(0.14, 1, 0.1 * (i - 1)).normalized(), [Color("#ffe45a"), cyan, pink][i], 0, -1.0, 36)
		for k in 3:
			var a := TAU * k / 3.0
			b.blob(Vector3(cos(a) * 1.12, y - 0.16 * cos(a) - 0.1 * (i - 1) * sin(a), sin(a) * 1.12), Vector3.ONE * 0.1, Color("#f4fbff"), 0, -1.0, 0.0, 0, 0.5)
	b.move(0)
	# Kugel im Käfig
	b.lathe_at(Vector3(0, 8.3, 0), [Vector2(0.56, 0), Vector2(0.72, 0.08), Vector2(0.72, 0.2), Vector2(0.4, 0.3), Vector2(0, 0.3)], 16, steel, 0, 0.6)
	b.blob(Vector3(0, 9.2, 0), Vector3.ONE * 0.6, Color("#c8f4ff"), 0, -1.0, 0.0, 0, 1.0)
	for i in 4:
		var a := PI * i / 4.0
		b.ring(Vector3(0, 9.2, 0), 0.66, 0.028, Vector3(cos(a), 0, sin(a)), steel, 0, 0.7, 24)
	b.ring(Vector3(0, 9.2, 0), 0.67, 0.035, Vector3.UP, pink, 0, -1.0, 24)


## Schwebender Fels als Sockel, unten spitz, mit Kristallen und leuchtenden Adern.
func _himmelsfels(b: M, c: Color, tones: Array, seed_: int) -> void:
	b.blob(Vector3(0, 0.1, 0), Vector3(1.35, 0.55, 1.35), c, 1, 0.1, 0.3, seed_, 1.0)
	b.blob(Vector3(0.05, -0.35, 0), Vector3(1.0, 0.6, 0.95), c.darkened(0.15), 1, 0.1, 0.35, seed_ + 1, 0.8)
	for i in 14:
		var a := i * 2.4 + seed_
		var d := 0.75 + 0.35 * sin(i * 3.1)
		var foot := Vector3(cos(a) * d, 0.35, sin(a) * d)
		_kristall(b, foot, foot + Vector3(cos(a) * 0.25, 0.4 + 0.35 * absf(sin(i * 1.7)), sin(a) * 0.25), 0.1, tones[i % tones.size()], -1.0 if i % 3 else 0.8, i + seed_)


func m_post_saturn(b: M) -> void:
	var gold := Color("#e8b84a")
	var violet := Color("#7a5cc8")
	_himmelsfels(b, Color("#6b54ac"), [Color("#ffd27a"), Color("#e0a8ff"), Color("#8ae6ff")], 3)
	# Gewundene Säule aus drei Strängen mit goldenen Schellen
	for k in 3:
		_rohr(b, range(25).map(func(i: int) -> Vector3:
			var a := TAU * (k / 3.0 + i / 16.0)
			var wide := 0.3 + 0.25 * pow(absf(i / 12.0 - 1.0), 3.0)
			return Vector3(cos(a) * wide, 0.3 + i * 0.245, sin(a) * wide)), 0.24, violet.lightened(0.1 * k), 0, 0.65, 10)
	_rohr(b, [Vector3(0, 0.4, 0), Vector3(0, 6.2, 0)], 0.13, Color("#ffe08a"), 0, -1.0, 8)
	for i in 4:
		var y := 1.2 + i * 1.3
		b.lathe_at(Vector3(0, y, 0), [Vector2(0.58, 0), Vector2(0.7, 0.05), Vector2(0.7, 0.15), Vector2(0.58, 0.2)], 20, gold, 0, 0.85)
		for k in 6:
			var a := TAU * k / 6.0 + i * 0.5
			b.blob(Vector3(cos(a) * 0.7, y + 0.1, sin(a) * 0.7), Vector3.ONE * 0.06, [Color("#ff8ad6"), Color("#8ae6ff")][k % 2], 0, -1.0, 0.0, 0, 0.3)
	b.lathe_at(Vector3(0, 6.05, 0), [Vector2(0.3, 0), Vector2(0.75, 0.14), Vector2(0.95, 0.3), Vector2(0.9, 0.4), Vector2(0.7, 0.36), Vector2(0, 0.34)], 24, gold, 0, 0.85)
	# Planet mit Wolkenbändern, darum dreht der Ring mit Eisbrocken
	var hub := Vector3(0, 7.7, 0)
	var bands: Array[Color] = [Color("#f6dcae"), Color("#e6ab6a"), Color("#fbeacb"), Color("#d98f58"), Color("#f2cc92"), Color("#c97c52"), Color("#f8e2ba")]
	b.move(2, hub, 0.25)
	b.grid(28, 32, func(u: float, v: float) -> Vector3:
		var a := TAU * u
		return hub + Vector3(cos(a) * sin(PI * v), -cos(PI * v), sin(a) * sin(PI * v)) * 1.32, Color.WHITE, 5, 0.35, func(u: float, v: float) -> Color:
			var y := v * 11.0 + 0.35 * sin(u * TAU * 3.0 + v * 17.0) + 0.15 * sin(u * TAU * 7.0)
			var c := bands[posmod(floori(y), 7)].lerp(bands[posmod(floori(y) + 1, 7)], smoothstep(0.55, 1.0, y - floorf(y)))
			var spot := Vector2((u - 0.3) * 9.0, (v - 0.62) * 13.0).length()
			return c.lerp(Color("#b8553a"), 1.0 - smoothstep(0.5, 1.0, spot)))
	b.move(0)
	var tilt := Basis.from_euler(Vector3(0.32, 0, 0.2))
	for ring_: Array in [[1.62, 1.92, Color("#e8cfa0")], [1.98, 2.18, Color("#b99bd8")], [2.23, 2.33, Color("#f6e8c8")]]:
		for up: float in [1.0, -1.0]:
			b.inside = up < 0.0
			b.grid(1, 48, func(u: float, v: float) -> Vector3:
				var a := TAU * u
				return hub + tilt * Vector3(cos(a), 0.012 * up, sin(a)) * lerpf(ring_[1], ring_[0], v), ring_[2], 0, 0.6)
		b.inside = false
	b.move(2, hub, 0.5)
	for i in 16:
		var a := TAU * i / 16.0
		b.blob(hub + tilt * Vector3(cos(a), 0.0, sin(a)) * (2.0 + 0.2 * sin(i * 2.7)), Vector3.ONE * (0.05 + 0.03 * (i % 3)), Color("#f4f0ff"), 15, 0.6, 0.3, i, 0.3)
	b.move(0)


func m_post_galaxie(b: M) -> void:
	var night := Color("#3d3598")
	var silver := Color("#c9cdf0")
	var tones: Array[Color] = [Color("#5ae8ff"), Color("#ff7ae8"), Color("#ffe45a")]
	_himmelsfels(b, Color("#4a3f9e"), tones, 5)
	b.lathe_at(Vector3(0, 0.35, 0), [Vector2(0.95, 0), Vector2(0.9, 0.2), Vector2(0.6, 0.45), Vector2(0.46, 1.0), Vector2(0.4, 3.0), Vector2(0.4, 4.6), Vector2(0.5, 5.7), Vector2(0.85, 6.2), Vector2(1.05, 6.35), Vector2(1.0, 6.48), Vector2(0.0, 6.42)], 24, night, 0, 0.7)
	for y: float in [0.62, 2.2, 4.4, 6.72]:
		b.ring(Vector3(0, y, 0), 0.86 if y < 1.0 else (1.05 if y > 6.0 else 0.43), 0.045, Vector3.UP, silver, 0, 0.85, 24)
	for i in 3:   # Sternenbänder winden sich um die Säule
		_rohr(b, range(33).map(func(k: int) -> Vector3:
			var t := k / 32.0
			var a := TAU * (i / 3.0 + t * 1.6)
			var wide := 0.66 + 0.14 * sin(t * PI)
			return Vector3(cos(a) * wide, 0.9 + t * 5.6, sin(a) * wide)), 0.065, tones[i], 0, -1.0, 6, func(_u: float, v: float) -> float: return 0.25 + sin(PI * v))
	for i in 26:   # eingelassene Sterne
		var a := i * 2.4
		var y := 1.6 + 4.2 * i / 26.0
		b.blob(Vector3(cos(a) * 0.42, y, sin(a) * 0.42), Vector3.ONE * (0.03 + 0.018 * (i % 3)), Color("#fff6d8"), 0, -1.0, 0.0, 0, 0.3)
	# Kern mit drei Spiralarmen aus Sternen
	var hub := Vector3(0, 7.9, 0)
	b.blob(hub, Vector3(0.6, 0.48, 0.6), Color("#fff2dc"), 0, -1.0, 0.0, 0, 1.0)
	b.move(2, hub, 0.7)
	for arm in 3:
		var way := range(18).map(func(k: int) -> Vector3:
			var a := TAU * arm / 3.0 + k * 0.17
			var d := 0.5 + k * 0.096
			return hub + Vector3(cos(a) * d, 0.12 * cos(a) * d * 0.5, sin(a) * d))
		_rohr(b, way, 0.19, tones[arm], 0, -1.0, 7, func(_u: float, v: float) -> float: return 1.0 - 0.9 * v)
		for k in 11:
			var a := TAU * arm / 3.0 + k * 0.28 + 0.25
			var d := 0.75 + k * 0.13
			b.blob(hub + Vector3(cos(a) * d, 0.06 * cos(a) * d + 0.1 * sin(k * 2.0), sin(a) * d), Vector3.ONE * (0.07 - 0.003 * k), Color("#ffffff").lerp(tones[arm], 0.35), 0, -1.0, 0.0, 0, 0.3)
	b.move(0)


func m_post_pharao(b: M) -> void:
	var sand := Color("#dcbf86")
	var blue := Color("#2b7f9c")
	var red := Color("#b8482e")
	var gold := Color("#e8b23e")
	_kasten(b, Vector3(0, 0.35, 0), Vector3(2.6, 0.8, 2.6), sand.darkened(0.06), 1, 0.0, Vector3.ZERO, 0.08)
	_kasten(b, Vector3(0, 0.95, 0), Vector3(2.15, 0.42, 2.15), sand, 1, 0.0, Vector3.ZERO, 0.06)
	b.lathe_at(Vector3(0, 1.14, 0), [Vector2(1.02, 0), Vector2(1.08, 0.12), Vector2(1.0, 0.26), Vector2(0.8, 0.3)], 24, sand.lightened(0.1), 1, 0.0)
	# Papyrussäule aus acht Stängeln, bemalte Bänder
	b.grid(20, 48, func(u: float, v: float) -> Vector3:
		var a := TAU * u
		var r := (0.76 + 0.1 * sin(PI * minf(v * 1.3, 1.0))) * (0.88 + 0.12 * sqrt(absf(sin(a * 4.0))))
		return Vector3(cos(a) * r, 1.4 + v * 5.7, sin(a) * r), sand, 1, 0.0, func(u: float, v: float) -> Color:
			var row := roundi(v * 20)
			if row in [1, 18]: return blue
			if row in [2, 17, 19]: return gold
			if row == 16: return red
			return sand.darkened(0.25 * (1.0 - sqrt(absf(sin(TAU * u * 4.0))))))
	for y: float in [3.0, 5.0]:
		b.lathe_at(Vector3(0, y, 0), [Vector2(0.86, 0), Vector2(0.93, 0.04), Vector2(0.93, 1.02), Vector2(0.86, 1.06)], 28, sand.lightened(0.12), 5, 0.05)
		for e: float in [0.07, 0.99]:
			b.ring(Vector3(0, y + e, 0), 0.93, 0.035, Vector3.UP, blue, 5, 0.2, 28)
		for i in 10:   # Zeichen rundum
			var a := TAU * i / 10.0
			var turn := Basis(Vector3.UP, -a)
			var spot := func(up: float, side: float) -> Vector3: return Vector3(0, y + 0.53 + up, 0) + turn * Vector3(0.94, 0, side)
			var tone: Color = [blue, red, gold][i % 3]
			match (i + int(y)) % 5:
				0:   # Anch
					_rohr(b, range(9).map(func(k: int) -> Vector3: return spot.call(0.06 + 0.11 * (1.0 - cos(TAU * k / 8.0)), 0.09 * sin(TAU * k / 8.0))), 0.026, gold, 0, 0.7, 5)
					_rohr(b, [spot.call(0.06, 0.0), spot.call(-0.3, 0.0)], 0.03, gold, 0, 0.7, 5)
					_rohr(b, [spot.call(0.03, -0.14), spot.call(0.03, 0.14)], 0.028, gold, 0, 0.7, 5)
				1:   # Auge
					for s: float in [1.0, -0.6]:
						_rohr(b, range(9).map(func(k: int) -> Vector3: return spot.call(0.12 * s * sin(PI * k / 8.0), -0.2 + 0.05 * k)), 0.024, blue, 5, 0.1, 5)
					b.blob(spot.call(0.02, 0.0), Vector3.ONE * 0.065, Color("#2a2430"), 5, 0.4, 0.0, 0, 0.35)
					_rohr(b, [spot.call(-0.07, 0.03), spot.call(-0.2, 0.08), spot.call(-0.24, 0.18)], 0.022, blue, 5, 0.1, 5)
				2:   # Wasser
					for row in 3:
						_rohr(b, range(9).map(func(k: int) -> Vector3: return spot.call(-0.17 + row * 0.17 + (0.035 if k % 2 else -0.035), -0.2 + 0.05 * k)), 0.02, blue, 5, 0.1, 4)
				3:   # Sonne
					_scheibe(b, spot.call(0.08, 0.0) + turn * Vector3(0.02, 0, 0), turn * Vector3.RIGHT, 0.14, gold, red, 0, 0.6, 12)
					for k in 3:
						_rohr(b, [spot.call(-0.1, -0.09 + 0.09 * k), spot.call(-0.3, -0.14 + 0.14 * k)], 0.02, red, 5, 0.1, 4)
				4:   # Feder
					_rohr(b, [spot.call(-0.3, 0.0), spot.call(0.0, 0.02), spot.call(0.3, -0.05)], 0.055, tone, 5, 0.1, 5, func(_u: float, v: float) -> float: return 0.3 + sin(PI * v))
	# Lotuskapitell mit Blättern
	b.lathe_at(Vector3(0, 7.05, 0), [Vector2(0.68, 0), Vector2(0.74, 0.3), Vector2(0.95, 0.65), Vector2(1.22, 0.92), Vector2(1.2, 1.0), Vector2(0, 1.0)], 32, sand.lightened(0.08), 1, 0.0)
	for i in 16:
		var a := TAU * i / 16.0
		var d := Vector3(cos(a), 0, sin(a))
		_rohr(b, [d * 0.74 + Vector3.UP * 7.05, d * 0.8 + Vector3.UP * 7.4, d * 1.02 + Vector3.UP * 7.75, d * 1.27 + Vector3.UP * 7.98], 0.12, [blue, red, blue, gold][i % 4], 5, 0.1, 6, func(_u: float, v: float) -> float: return 0.35 + 0.9 * sin(PI * (0.15 + 0.7 * v)))
	_kasten(b, Vector3(0, 8.24, 0), Vector3(2.1, 0.4, 2.1), sand.lightened(0.1), 1, 0.0, Vector3.ZERO, 0.05)
	_kasten(b, Vector3(0, 8.47, 0), Vector3(2.3, 0.12, 2.3), gold, 0, 0.8, Vector3.ZERO, 0.03)
	# Goldene Sonnenscheibe zwischen Hörnern, sieht in beide Fahrtrichtungen
	b.lathe_at(Vector3(0, 8.52, 0), [Vector2(0.6, 0), Vector2(0.55, 0.1), Vector2(0.25, 0.2), Vector2(0.18, 0.32), Vector2(0, 0.34)], 18, gold, 0, 0.85)
	b.blob(Vector3(0, 9.55, 0), Vector3(0.62, 0.62, 0.16), Color("#ff9a3a"), 0, -1.0, 0.0, 0, 0.9)
	b.ring(Vector3(0, 9.55, 0), 0.64, 0.07, Vector3.BACK, gold, 0, 0.9, 30)
	for s: float in [-1.0, 1.0]:
		_rohr(b, [Vector3(s * 0.1, 8.75, 0), Vector3(s * 0.55, 8.85, 0), Vector3(s * 0.92, 9.25, 0), Vector3(s * 1.0, 9.8, 0), Vector3(s * 0.8, 10.4, 0)], 0.13, gold.lightened(0.1), 0, 0.85, 9, func(_u: float, v: float) -> float: return 1.0 - 0.88 * v * v)


func m_post_basalt(b: M) -> void:
	var stone := Color("#403b4e")
	var spots := [[Vector3(0, 0, 0), 8.0, 0.62], [Vector3(0.75, 0, 0.35), 5.6, 0.5], [Vector3(-0.72, 0, 0.42), 4.4, 0.5], [Vector3(0.1, 0, -0.85), 6.4, 0.52], [Vector3(0.95, 0, -0.55), 2.7, 0.45], [Vector3(-0.85, 0, -0.55), 3.3, 0.47], [Vector3(0.15, 0, 1.0), 2.3, 0.46], [Vector3(-1.2, 0, 0.0), 1.3, 0.4], [Vector3(1.35, 0, 0.1), 1.2, 0.4]]
	for i in spots.size():
		var at: Vector3 = spots[i][0]
		var tall: float = spots[i][1]
		var r: float = spots[i][2]
		var parts := maxi(1, roundi(tall / 1.1))
		for k in 6:
			var a := TAU * k / 6.0 + 0.2 * sin(i * 3.0)
			var e := TAU * (k + 1) / 6.0 + 0.2 * sin(i * 3.0)
			var p := Vector3(cos(a), 0, sin(a)) * r
			var q := Vector3(cos(e), 0, sin(e)) * r
			var n := (p + q).normalized()
			for part in parts:
				var low := -0.4 + (tall + 0.4) * part / parts
				var high := -0.4 + (tall + 0.4) * (part + 1) / parts
				var bulge := 1.0 + 0.035 * sin(part * 2.7 + i)
				var tone := stone.lightened(0.09 * sin(part * 1.9 + k * 1.3 + i))
				_flaeche(b, [at + p * bulge + Vector3.UP * (low + 0.05), at + q * bulge + Vector3.UP * (low + 0.05), at + q * bulge + Vector3.UP * (high - 0.05), at + p * bulge + Vector3.UP * (high - 0.05)], n, tone, 1, 0.12)
				_flaeche(b, [at + p * bulge + Vector3.UP * (high - 0.05), at + q * bulge + Vector3.UP * (high - 0.05), at + q * 0.93 + Vector3.UP * high, at + p * 0.93 + Vector3.UP * high], (n + Vector3.UP).normalized(), tone.lightened(0.14), 1, 0.12)
				if part > 0:
					_flaeche(b, [at + p * 0.93 + Vector3.UP * low, at + q * 0.93 + Vector3.UP * low, at + q * bulge + Vector3.UP * (low + 0.05), at + p * bulge + Vector3.UP * (low + 0.05)], (n + Vector3.DOWN).normalized(), tone.darkened(0.3), 1, 0.1)
			_flaeche(b, [at + p * 0.93 + Vector3.UP * tall, at + q * 0.93 + Vector3.UP * tall, at + Vector3.UP * (tall + 0.03)], Vector3.UP, stone.lightened(0.16), 1, 0.12)
	# Lava läuft in den Fugen herab und sammelt sich am Fuß
	for i in 7:
		var a := i * 0.9 + 0.35
		var from: float = [5.4, 3.1, 6.2, 2.4, 4.2, 5.0, 3.6][i]
		var d := Vector3(cos(a), 0, sin(a))
		_rohr(b, range(12).map(func(k: int) -> Vector3:
			var t := k / 11.0
			return d * (0.62 + 0.75 * t * t + 0.04 * sin(k * 2.2 + i)) + Vector3(0.05 * sin(k * 1.7 + i), lerpf(from, 0.05, t), 0.05 * cos(k * 2.3))), 0.085, Color("#ff7a1c"), 0, -1.0, 6, func(_u: float, v: float) -> float: return 0.35 + 0.9 * v)
		b.blob(d * 1.32 + Vector3.UP * 0.05, Vector3(0.36, 0.12, 0.3), Color("#ffa030"), 0, -1.0, 0.25, i, 0.5)
	for i in 10:
		var a := i * 2.4
		b.blob(Vector3(cos(a) * 1.35, 0.02, sin(a) * 1.3), Vector3(0.34, 0.24 + 0.08 * (i % 3), 0.32), stone.darkened(0.12), 1, 0.05, 0.36, i, 0.5)
	# Feuerschale
	b.lathe_at(Vector3(0, 7.95, 0), [Vector2(0.35, 0), Vector2(0.62, 0.14), Vector2(0.85, 0.42), Vector2(0.92, 0.58), Vector2(0.84, 0.62), Vector2(0.72, 0.5), Vector2(0, 0.42)], 20, Color("#5a4a48"), 0, 0.5)
	b.blob(Vector3(0, 8.42, 0), Vector3(0.72, 0.13, 0.72), Color("#ff8a24"), 0, -1.0, 0.25, 3, 0.7)
	for i in 9:
		var a := i * 2.4
		var d: float = 0.0 if i == 0 else 0.42
		var tall := 1.75 if i == 0 else 0.75 + 0.35 * absf(sin(i * 2.0))
		var foot := Vector3(cos(a) * d, 8.4, sin(a) * d)
		b.move(4 if i % 2 == 0 else 6, foot, 3.0 + 0.4 * i, 0.12, i * 0.9)
		_rohr(b, [foot, foot + Vector3(0.05 * sin(i), tall * 0.35, 0.04), foot + Vector3(-0.07 * cos(i), tall * 0.7, -0.05), foot + Vector3(0.05, tall, 0)], 0.27 if i == 0 else 0.19, Color("#ffcf4a") if i % 2 == 0 else Color("#ff7a20"), 0, -1.0, 8, func(_u: float, v: float) -> float: return [0.75, 1.0, 0.6, 0.02][roundi(v * 3.0)])
	b.move(0)
	for i in 8:
		b.move(11, Vector3(0, 8.7, 0), 0.4 + 0.05 * i, 2.2, i * 0.125)
		b.blob(Vector3(0.4 * sin(i * 2.0), 8.7, 0.4 * cos(i * 2.0)), Vector3.ONE * 0.045, Color("#ffc05a"), 0, -1.0, 0.0, 0, 0.3)
	b.move(0)
