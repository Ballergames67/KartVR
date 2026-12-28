extends "res://tools/wesen_zaeune.gd"
## Fünf Pfosten am Startbogen, vor dem man beim Countdown steht. Aufruf mit
##   nur=post_eis,post_kristall,post_ski,post_laterne_eis,post_neon   (sonst baut es auch die Banden)
## Boden bei y = 0.4, die Fahrbahn liegt je nach Seite links oder rechts.


func _init() -> void:
	fern = {post_eis = 420, post_kristall = 520, post_ski = 600, post_laterne_eis = 700, post_neon = 800}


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
