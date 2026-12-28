extends "res://tools/wesen_zaeune.gd"
## Containerstapel, Hafenlicht, Spiegelei, Blaubeeren und Zahnräder. Aufruf mit
##   nur=container2,containerstapel,hafenlicht,spiegelei,blaubeeren,zahnraeder   (sonst baut es auch die Banden)


## Ort, Farbe, Streifen, Drehung
const ZWEI := [[Vector3(0, 0, 0), "#b0432c", "#efe4d6", 0.0], [Vector3(0.02, 2.04, 0.12), "#5a3aa4", "#f4c23e", 0.035]]
const FUENF := [[Vector3(0, 0, 0), "#b0432c", "#efe4d6", -PI / 2.0], [Vector3(2.15, 0, 0.29), "#2a559e", "#ffffff", -PI / 2.0],
	[Vector3(0.1, 2.04, 0.1), "#d9962a", "#3a3f4e", -PI / 2.0 + 0.03], [Vector3(2.2, 2.04, -0.1), "#2f8f5a", "#f4e6b0", -PI / 2.0 - 0.02],
	[Vector3(1.1, 4.08, 0.2), "#c9ccd2", "#d8483a", -PI / 2.0 + 0.04]]


func _init() -> void:
	# Beim Ausdünnen zerfallen sie: Container haben unten eine eigene grobe Fassung (g_…), sonst bleibt die alte.
	fern = {container2 = 1, containerstapel = 1, hafenlicht = 0, spiegelei = 0, blaubeeren = 0, zahnraeder = 0}


func _bauen(job: Dictionary) -> void:
	super(job)
	if has_method("g_" + job.kind):
		var b := M.new()
		call("g_" + job.kind, b)
		_shade(b.points, b.normals, b.uvs, b.corners, AABB(Vector3(-3, 0, -3), Vector3(7, 6, 6)), 60.0, true)
		job.b_lod = b


## Grobe Container: Kasten mit dunklem Rahmen oben und unten und dem Farbstreifen.
func _grob(b: M, boxes: Array) -> void:
	var before := b.place
	for box: Array in boxes:
		b.place = before * Transform3D(Basis(Vector3.UP, box[3]), box[0])
		_kasten(b, Vector3(0, 1.0, 0), Vector3(5.06, 1.86, 1.98), Color(box[1]).darkened(0.06), 0, 0.3, Vector3.ZERO, 0.0)
		for y: float in [0.08, 1.93]:
			_kasten(b, Vector3(0, y, 0), Vector3(5.2, 0.15, 2.1), Color(box[1]).darkened(0.25), 0, 0.3, Vector3.ZERO, 0.0)
		_kasten(b, Vector3(0, 1.03, 0), Vector3(3.2, 0.34, 2.02), Color(box[2]), 0, 0.3, Vector3.ZERO, 0.0)
	b.place = before


func g_container2(b: M) -> void:
	_grob(b, ZWEI)


func g_containerstapel(b: M) -> void:
	_grob(b, FUENF)


## Seecontainer, 5.2 lang in x, 2 hoch, 2.06 tief. Wellblech ringsum, Türen bei +X.
func _container(b: M, c: Color, stripe: Color, fine := true) -> void:
	var soft := 0.015 if fine else 0.0
	var frame := c.darkened(0.25)
	var l := 2.56
	var d := 1.0
	for z: float in [-d, d]:
		var n := Vector3(0, 0, signf(z))
		for i in 18:   # Sicken
			var x := -2.47 + i * 0.2745
			var steps := [x, x + 0.09, x + 0.134, x + 0.225, x + 0.2745]
			for k in 4:
				var a: float = steps[k]
				var e: float = minf(steps[k + 1], 2.47)
				var za: float = 0.0 if k < 2 else 0.055
				var ze: float = 0.0 if k in [0, 3] else 0.055
				var tone := c.lightened(0.05) if k == 0 else (c.darkened(0.08) if k == 2 else c)
				for part in 3:
					var low: float = [0.16, 0.86, 1.2][part]
					var high: float = [0.86, 1.2, 1.86][part]
					var paint := tone.lerp(stripe, 0.85) if part == 1 and i > 2 and i < 15 else tone
					_flaeche(b, [Vector3(a, low, z - n.z * za), Vector3(e, low, z - n.z * ze), Vector3(e, high, z - n.z * ze), Vector3(a, high, z - n.z * za)], (n + Vector3((ze - za) * 8.0 * n.z * n.z, 0, 0)).normalized(), paint, 0, 0.35)
		_kasten(b, Vector3(0, 0.08, z), Vector3(5.0, 0.17, 0.1), frame, 0, 0.4, Vector3.ZERO, 0.02)
		_kasten(b, Vector3(0, 1.93, z), Vector3(5.0, 0.14, 0.1), frame, 0, 0.4, Vector3.ZERO, 0.02)
		for x: float in [-1.0, 1.0]:   # Staplertaschen
			_kasten(b, Vector3(x * 0.62, 0.08, z + n.z * 0.045), Vector3(0.36, 0.1, 0.03), Color("#1c1d26"), 0, 0.1, Vector3.ZERO, 0.0)
	for i in 14:   # Dach
		var x := -2.45 + i * 0.35
		_flaeche(b, [Vector3(x, 1.95, -d), Vector3(x + 0.25, 1.95, -d), Vector3(x + 0.25, 1.95, d), Vector3(x, 1.95, d)], Vector3.UP, c.lightened(0.06), 0, 0.3)
		_flaeche(b, [Vector3(x + 0.25, 1.95, -d), Vector3(x + 0.35, 1.91, -d), Vector3(x + 0.35, 1.91, d), Vector3(x + 0.25, 1.95, d)], Vector3(0.3, 1, 0).normalized(), c.darkened(0.1), 0, 0.3)
	# Rückwand und Türen mit Stangen
	for s: float in [-1.0, 1.0]:
		var x := s * (l - 0.05)
		for i in 2:
			var z := -0.49 + i * 0.98
			_kasten(b, Vector3(x, 1.0, z), Vector3(0.06, 1.74, 0.95), c, 0, 0.35, Vector3.ZERO, 0.02)
			for k in 3 if fine else 0:
				_kasten(b, Vector3(x + s * 0.03, 0.45 + k * 0.55, z), Vector3(0.03, 0.36, 0.78), c.darkened(0.08), 0, 0.35, Vector3.ZERO, 0.012)
			if s > 0.0:
				for k in 2:
					var at := Vector3(x + 0.085, 0, z - 0.24 + k * 0.48)
					_rohr(b, [at + Vector3.UP * 0.12, at + Vector3.UP * 1.88], 0.024, Color("#c4c9d2"), 0, 0.8, 6)
					for y: float in [0.22, 1.0, 1.78]:
						_kasten(b, at + Vector3(-0.02, y, 0), Vector3(0.05, 0.07, 0.1), Color("#8d939f"), 0, 0.6, Vector3.ZERO, soft * 0.7)
					_kasten(b, at + Vector3(0.03, 0.8, 0.1), Vector3(0.02, 0.04, 0.26), Color("#c4c9d2"), 0, 0.8, Vector3.ZERO, soft * 0.5)
		for z: float in [-d, d]:
			_kasten(b, Vector3(s * (l - 0.04), 1.0, z), Vector3(0.14, 1.8, 0.14), frame, 0, 0.4, Vector3.ZERO, soft * 1.6)
			for y: float in [0.07, 1.93]:   # Eckbeschläge
				_kasten(b, Vector3(s * (l + 0.02), y, z * 1.02), Vector3(0.22, 0.17, 0.2), Color("#4a4e5c"), 0, 0.5, Vector3.ZERO, 0.025)
				if fine:
					b.blob(Vector3(s * (l + 0.02), y, z * 1.02 + signf(z) * 0.098), Vector3(0.05, 0.035, 0.012), Color("#15161c"), 0, 0.0, 0.0, 0, 0.25)


func m_container2(b: M) -> void:
	_stapel(b, ZWEI, true)


func m_containerstapel(b: M) -> void:
	_stapel(b, FUENF, false)


func _stapel(b: M, boxes: Array, fine: bool) -> void:
	var before := b.place
	for box: Array in boxes:
		b.place = before * Transform3D(Basis(Vector3.UP, box[3]), box[0])
		_container(b, Color(box[1]), Color(box[2]), fine)
	b.place = before


func m_hafenlicht(b: M) -> void:
	var steel := Color("#7d8a9e")
	_kasten(b, Vector3(0, 0.22, 0), Vector3(0.76, 0.5, 0.76), Color("#a3a5aa"), 1, 0.0, Vector3.ZERO, 0.05)
	_kasten(b, Vector3(0, 0.5, 0), Vector3(0.46, 0.05, 0.46), steel, 0, 0.6, Vector3.ZERO, 0.012)
	for i in 4:
		var a := PI / 4.0 + i * PI / 2.0
		_stift(b, Vector3(cos(a) * 0.26, 0.52, sin(a) * 0.26), Vector3.UP, 0.03, 0.05, Color("#c9ced8"), 0, 0.8)
	for i in 6:   # Warnstreifen am Sockel
		_kasten(b, Vector3(-0.32 + i * 0.128, 0.36, -0.385), Vector3(0.07, 0.16, 0.012), Color("#f2b92e") if i % 2 == 0 else Color("#23242c"), 0, 0.3, Vector3(0, 0, 0.35), 0.0)
	b.lathe_at(Vector3(0, 0.5, 0), [Vector2(0.15, 0), Vector2(0.15, 0.18), Vector2(0.12, 0.26), Vector2(0.11, 2.6), Vector2(0.125, 2.62), Vector2(0.125, 2.72), Vector2(0.095, 2.75), Vector2(0.075, 5.35), Vector2(0, 5.36)], 10, steel, 0, 0.55)
	_kasten(b, Vector3(0, 1.35, -0.13), Vector3(0.2, 0.42, 0.1), Color("#d9dde4"), 0, 0.4, Vector3.ZERO, 0.02)
	b.blob(Vector3(0.05, 1.46, -0.185), Vector3.ONE * 0.018, Color("#5aff8a"), 0, -1.0, 0.0, 0, 0.3)
	for i in 14:   # Steigsprossen
		var y := 1.9 + i * 0.26
		_rohr(b, [Vector3(-0.2 if i % 2 else 0.2, y, 0.02), Vector3(0, y, 0.02)], 0.014, Color("#c9ced8"), 0, 0.6, 5)
	# Traverse mit drei Strahlern nach -Z
	_kasten(b, Vector3(0, 5.88, 0), Vector3(1.8, 0.1, 0.12), steel, 0, 0.55, Vector3.ZERO, 0.02)
	for s: float in [-1.0, 1.0]:
		_rohr(b, [Vector3(0, 5.35, 0), Vector3(s * 0.62, 5.84, 0)], 0.025, steel, 0, 0.55, 6)
	for i in 3:
		var at := Vector3(-0.6 + i * 0.6, 5.97, -0.14)
		_kasten(b, at + Vector3(0, 0, 0.06), Vector3(0.48, 0.32, 0.2), Color("#3b4152"), 0, 0.4, Vector3(0.35, 0, 0), 0.03)
		for k in 5:   # Kühlrippen
			_kasten(b, at + Vector3(-0.18 + k * 0.09, 0.07, 0.17), Vector3(0.02, 0.26, 0.09), Color("#525a6e"), 0, 0.4, Vector3(0.35, 0, 0), 0.0)
		for row in 2:
			for k in 3:
				_kasten(b, at + Vector3(-0.14 + k * 0.14, 0.05 - row * 0.125, -0.052 + 0.045 * row), Vector3(0.115, 0.1, 0.02), Color("#fff4d0"), 0, -1.0, Vector3(0.35, 0, 0), 0.0)
		_kasten(b, at + Vector3(0, 0.19, -0.1), Vector3(0.5, 0.02, 0.2), Color("#3b4152"), 0, 0.4, Vector3(0.2, 0, 0), 0.0)
	_rohr(b, range(7).map(func(i: int) -> Vector3: return Vector3(0.6 - 0.6 * i / 6.0, 5.82 - 0.16 * sin(PI * i / 6.0), 0.09)), 0.014, Color("#1e2028"), 0, 0.2, 5)


func m_spiegelei(b: M) -> void:
	var white := Color("#fffaf0")
	var rim := func(a: float) -> float: return 1.06 * (1.0 + 0.1 * sin(a * 3.0 + 0.6) + 0.055 * sin(a * 5.0) + 0.02 * sin(a * 13.0))
	# Eiweiß: krosser Rand, Blasen, zum Dotter hin dicker
	b.grid(16, 56, func(u: float, v: float) -> Vector3:
		var a := TAU * u
		var out := 1.0 - v
		var r: float = rim.call(a) * out
		var high := 0.13 * pow(1.0 - pow(out, 5.0), 0.6) + 0.07 * exp(-pow((out - 0.38) * 5.0, 2.0)) + 0.018 * sin(a * 9.0 + out * 14.0) * out * (1.0 - out) * 3.0
		return Vector3(cos(a) * r, -0.05 + high, sin(a) * r), white, 5, 0.55, func(u: float, v: float) -> Color:
			var crisp := smoothstep(0.86, 1.0, 1.0 - v + 0.05 * sin(u * TAU * 11.0))
			return white.lerp(Color("#c8853a"), crisp * 0.85).darkened(0.03 * sin(u * 60.0 + v * 20.0)))
	for i in 11:   # Blasen
		var a := i * 2.4
		var d := 0.62 + 0.26 * sin(i * 1.7)
		b.blob(Vector3(cos(a) * d, 0.06, sin(a) * d), Vector3(0.075, 0.035, 0.075) * (0.7 + 0.5 * (i % 3) * 0.5), white.lightened(0.2), 5, 0.6, 0.0, 0, 0.35)
	# Dotter
	b.blob(Vector3(0.05, 0.1, 0), Vector3(0.41, 0.33, 0.41), Color("#ffb01e"), 5, 0.95, 0.0, 0, 1.3)
	b.ring(Vector3(0.05, 0.12, 0), 0.4, 0.035, Vector3.UP, Color("#fff6e4"), 5, 0.6, 28)
	# Pfeffer, Salz und Schnittlauch
	for i in 34:
		var a := i * 2.4
		var d := 0.12 + 0.8 * sqrt((i + 0.5) / 34.0)
		var on := d < 0.36
		var y := 0.1 + 0.325 * sqrt(maxf(0.0, 1.0 - d * d / 0.168)) if on else 0.09
		b.blob(Vector3(0.05 + cos(a) * d, y, sin(a) * d), Vector3.ONE * (0.013 + 0.005 * (i % 3)), Color("#2a2420"), 1, 0.0, 0.0, 0, 0.2)
	for i in 9:
		var a := i * 2.4 + 1.0
		var d := 0.46 + 0.07 * (i % 5)
		var at := Vector3(cos(a) * d, 0.12, sin(a) * d)
		var way := Vector3(sin(i * 2.0), 0.15, cos(i * 2.0)) * 0.055
		_rohr(b, [at - way, at + way], 0.022, Color("#5aa03a"), 0, 0.3, 6)


func m_blaubeeren(b: M) -> void:
	var spots := [[Vector3(-0.66, 0.44, 0.0), 0.44], [Vector3(0.28, 0.46, -0.0), 0.44], [Vector3(-0.2, 0.42, 0.72), 0.42], [Vector3(0.78, 0.44, 0.72), 0.44], [Vector3(0.08, 1.02, 0.36), 0.43]]
	for i in spots.size():
		var at: Vector3 = spots[i][0]
		var r: float = spots[i][1]
		var up := Vector3(0.45 * sin(i * 2.3), 1.0, 0.45 * cos(i * 1.7) - 0.3).normalized()
		var side := up.cross(Vector3.RIGHT).normalized()
		var before := b.place
		b.place = before * Transform3D(Basis(side.cross(up).normalized(), up, side).orthonormalized(), at)
		b.grid(20, 26, func(u: float, v: float) -> Vector3:
			var a := TAU * u
			var y := -cos(PI * v)
			var wide := sin(PI * v) * (1.0 + 0.015 * sin(a * 3.0 + i))
			var dent := 0.16 * exp(-pow(wide * 3.2, 2.0)) if y > 0.0 else 0.0
			return Vector3(cos(a) * wide, y * 0.92 - dent, sin(a) * wide) * r, Color.WHITE, 5, 0.3, func(u: float, v: float) -> Color:
				# Reif: heller Schleier mit Wischspuren
				var haze := 0.45 + 0.3 * sin(u * TAU * 2.0 + v * 5.0 + i) + 0.15 * sin(u * TAU * 5.0 - v * 9.0)
				return Color("#2c3a9c").lerp(Color("#8a9ce0"), clampf(haze, 0.0, 0.8)).darkened(0.45 * smoothstep(0.9, 1.0, v)))
		for k in 5:   # Krönchen
			var a := TAU * k / 5.0
			var d := Vector3(cos(a), 0, sin(a))
			var e := Vector3(-sin(a), 0, cos(a))
			var foot := d * r * 0.2 + Vector3.UP * r * 0.8
			for s: float in [1.0, -1.0]:
				_flaeche(b, [foot - e * r * 0.14, foot + e * r * 0.14, foot + d * r * 0.24 + e * r * 0.05 + Vector3.UP * r * 0.17, foot + d * r * 0.24 - e * r * 0.05 + Vector3.UP * r * 0.17], (Vector3.UP * s - d * s * 0.6).normalized(), Color("#232c6e").lightened(0.12 if s > 0.0 else 0.0), 5, 0.1)
		b.place = before
	for i in 3:   # Blätter
		var a := 2.6 + i * 1.9
		var out := Vector3(cos(a), 0, sin(a))
		var across := Vector3(-sin(a), 0, cos(a))
		var foot := Vector3(0.05, 0.12 + 0.02 * i, 0.36) + out * 0.35
		for up: float in [1.0, -1.0]:
			b.inside = up < 0.0
			b.grid(8, 6, func(u: float, v: float) -> Vector3:
				var s := u * 2.0 - 1.0
				return foot + out * v * 0.72 + across * s * 0.21 * sin(PI * pow(v, 0.8)) + Vector3.UP * (0.16 * sin(PI * v) - 0.05 * absf(s) + 0.004 * up), Color("#5c9a3a"), 3, 0.2, func(u: float, _v: float) -> Color: return Color("#9cc85a") if absf(u - 0.5) < 0.05 else Color("#4f8f38"))
		b.inside = false
	for i in 6:   # Wassertropfen
		var spot: Array = spots[i % 5]
		var d := Vector3(sin(i * 2.1), 0.45, -absf(cos(i * 2.1))).normalized()
		b.blob(spot[0] + d * spot[1] * 0.985, Vector3.ONE * (0.028 + 0.01 * (i % 2)), Color("#dff0ff"), 15, 1.0, 0.0, 0, 0.35)


func _zahnrad(b: M, at: Vector3, r: float, count: int, thick: float, c: Color, phase: float, spokes: int) -> void:
	var step := TAU / count
	var root := r - 0.1
	var tip := r + 0.085
	var hole := r * 0.74
	var ring_ := func(a: float, d: float, z: float) -> Vector3: return at + Vector3(cos(a) * d, sin(a) * d, z)
	for i in count:
		var a := phase + i * step
		var w0 := a - step * 0.3
		var w1 := a + step * 0.3
		var t0 := a - step * 0.16
		var t1 := a + step * 0.16
		var next := w0 + step
		var out := Vector3(cos(a), sin(a), 0)
		var side := Vector3(-sin(a), cos(a), 0)
		_flaeche(b, [ring_.call(t0, tip, -thick), ring_.call(t1, tip, -thick), ring_.call(t1, tip, thick), ring_.call(t0, tip, thick)], out, c.lightened(0.15), 0, 0.65)
		_flaeche(b, [ring_.call(w0, root, -thick), ring_.call(t0, tip, -thick), ring_.call(t0, tip, thick), ring_.call(w0, root, thick)], (out * 0.3 - side).normalized(), c, 0, 0.65)
		_flaeche(b, [ring_.call(w1, root, -thick), ring_.call(t1, tip, -thick), ring_.call(t1, tip, thick), ring_.call(w1, root, thick)], (out * 0.3 + side).normalized(), c, 0, 0.65)
		_flaeche(b, [ring_.call(w1, root, -thick), ring_.call(next, root, -thick), ring_.call(next, root, thick), ring_.call(w1, root, thick)], Vector3(cos(a + step / 2.0), sin(a + step / 2.0), 0), c.darkened(0.3), 0, 0.4)
		_flaeche(b, [ring_.call(w0, hole, -thick), ring_.call(next, hole, -thick), ring_.call(next, hole, thick), ring_.call(w0, hole, thick)], -Vector3(cos(a), sin(a), 0), c.darkened(0.25), 0, 0.4)
		for z: float in [-thick, thick]:
			var n := Vector3(0, 0, signf(z))
			_flaeche(b, [ring_.call(w0, root, z), ring_.call(w1, root, z), ring_.call(t1, tip, z), ring_.call(t0, tip, z)], n, c.lightened(0.05), 0, 0.6)
			for part: Array in [[w0, w1], [w1, next]]:
				_flaeche(b, [ring_.call(part[0], hole, z), ring_.call(part[1], hole, z), ring_.call(part[1], root, z), ring_.call(part[0], root, z)], n, c, 0, 0.6)
	for i in spokes:
		var a := phase + TAU * i / spokes
		var way := range(5).map(func(k: int) -> Vector3: return ring_.call(a + 0.35 * sin(PI * k / 4.0) * 0.4, lerpf(r * 0.12, hole + 0.02, k / 4.0), 0.0))
		_rohr(b, way, thick * 0.62, c.darkened(0.06), 0, 0.55, 7, func(_u: float, v: float) -> float: return 1.15 - 0.35 * sin(PI * v))
	for s: float in [-1.0, 1.0]:
		var n := Vector3(0, 0, s)
		_stift(b, at + n * thick * 0.5, n, r * 0.24, thick * 0.85, c.lightened(0.08), 0, 0.7, 14)
		_stift(b, at + n * thick * 1.3, n, r * 0.11, thick * 0.55, Color("#3a3f4e"), 0, 0.6, 10)
		for k in 6:
			var a := phase + TAU * k / 6.0
			_stift(b, at + Vector3(cos(a), sin(a), 0) * r * 0.175 + n * thick * 1.32, n, 0.022, 0.02, Color("#e8d8a8"), 0, 0.8)
		for k in count / 2:   # Nieten im Kranz
			var a := phase + TAU * k / (count / 2)
			_stift(b, ring_.call(a, (hole + root) / 2.0, s * thick), n, 0.026, 0.018, c.lightened(0.3), 0, 0.8, 5)


func m_zahnraeder(b: M) -> void:
	var big := Vector3(0, 1.7, 0)
	var gold := Vector3(1.5, 0.937, 0)
	var steel := Vector3(-1.42, 0.896, 0)
	var s := 0.55
	var to_gold := atan2(gold.y - big.y, gold.x - big.x)
	var to_steel := atan2(steel.y - big.y, steel.x - big.x)
	var off := fposmod(to_steel - to_gold, TAU / 20.0)
	b.move(3, big, s)
	_zahnrad(b, big, 1.02, 20, 0.11, Color("#d8824a"), to_gold, 6)
	b.move(3, gold, -s * 20.0 / 13.0)
	_zahnrad(b, gold, 0.663, 13, 0.1, Color("#e8b83a"), to_gold + PI + PI / 13.0, 5)
	b.move(3, steel, -s * 20.0 / 12.0)
	_zahnrad(b, steel, 0.612, 12, 0.1, Color("#8f98ae"), to_steel + PI + off * 20.0 / 12.0 + PI / 12.0, 5)
	b.move(0)
	# Gestell: Balken, Lagerböcke, Schrauben
	var iron := Color("#474d60")
	_kasten(b, Vector3(0, 0.08, 0.08), Vector3(4.0, 0.22, 0.66), Color("#7a5232"), 2, 0.0, Vector3.ZERO, 0.03)
	for x: float in [-1.8, -0.6, 0.6, 1.8]:
		_kasten(b, Vector3(x, 0.085, 0.08), Vector3(0.12, 0.25, 0.7), iron, 0, 0.5, Vector3.ZERO, 0.015)
		_stift(b, Vector3(x, 0.21, -0.14), Vector3.UP, 0.035, 0.03, Color("#a8afc0"), 0, 0.8)
	for spot: Vector3 in [big, gold, steel]:
		for z: float in [-0.21, 0.24]:
			_rohr(b, [Vector3(spot.x - 0.22, 0.18, z), Vector3(spot.x - 0.05, spot.y, z)], 0.045, iron, 0, 0.5, 6)
			_rohr(b, [Vector3(spot.x + 0.22, 0.18, z), Vector3(spot.x + 0.05, spot.y, z)], 0.045, iron, 0, 0.5, 6)
			_stift(b, spot + Vector3(0, 0, z), Vector3(0, 0, signf(z)), 0.1, 0.05, Color("#6a7288"), 0, 0.6, 12)
	# Ölkanne auf dem Balken
	b.lathe_at(Vector3(0.75, 0.19, 0.28), [Vector2(0.1, 0), Vector2(0.105, 0.12), Vector2(0.03, 0.2), Vector2(0.02, 0.24), Vector2(0, 0.24)], 12, Color("#b83a34"), 0, 0.6)
	_rohr(b, [Vector3(0.75, 0.42, 0.28), Vector3(0.72, 0.52, 0.26), Vector3(0.62, 0.58, 0.24)], 0.016, Color("#c9ced8"), 0, 0.7, 5)
