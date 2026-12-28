extends "res://tools/wesen_modelle.gd"
## 29 weitere Banden mit echten Einzelteilen. Die Fahrbahn liegt bei -X, ein Teil ist so lang wie Props.BARRIER_GAP,
## damit sie lückenlos stehen. Die grobe Fassung für die Ferne bleibt die alte.

const STAHL := Color("#a9b1bd")


func _init() -> void:
	for name_ in ["leitplanke", "neon", "modul", "western", "kristall", "bausteine", "absperrung", "eis", "buecher", "asche", "rope", "tempel", "zaun", "eisen",
			"star", "leuchtstein", "energie", "mine", "basar", "basalt",
			"friedhof", "sandstein", "keks", "knochen", "candy", "bambus", "snow", "krallen", "pilz"]:
		fern["barrier_" + name_] = 0


# --- Sparsame Grundformen ---

## Ebene Fläche aus drei oder vier Ecken, zeigt nach n.
func _flaeche(b: M, spots: Array, n: Vector3, c: Color, skin: int, gloss := 0.0) -> void:
	var start := b.points.size()
	var front := n.dot((spots[2] - spots[0]).cross(spots[1] - spots[0])) > 0.0
	for p: Vector3 in spots:
		b._add(p, n, M.shade(c, gloss), skin)
	for i in range(1, spots.size() - 1):
		b.corners.append_array(PackedInt32Array([start, start + i, start + i + 1] if front else [start, start + i + 1, start + i]))


## Kasten mit abgeschrägten Kanten, 44 Dreiecke.
func _kasten(b: M, at: Vector3, size: Vector3, c: Color, skin: int, gloss := 0.0, turn := Vector3.ZERO, edge := 0.02) -> void:
	var before := b.place
	b.place = before * Transform3D(Basis.from_euler(turn), at)
	var h := size * 0.5
	var e := minf(edge, minf(h.x, minf(h.y, h.z)) * 0.6)
	var k := h - Vector3.ONE * e
	var light := c.lightened(0.06)
	for a in 3:
		var u := (a + 1) % 3
		var w := (a + 2) % 3
		for s: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[a] = s
			var spots := []
			for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var p := Vector3.ZERO
				p[a] = s * h[a]
				p[u] = q.x * k[u]
				p[w] = q.y * k[w]
				spots.append(p)
			_flaeche(b, spots, n, c, skin, gloss)
			for t: float in [-1.0, 1.0]:   # Kante längs a zwischen u-Seite s und w-Seite t
				var m := Vector3.ZERO
				m[u] = s
				m[w] = t
				var four := []
				for q: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(1, 1), Vector2(-1, 1)]:
					var p := Vector3.ZERO
					p[a] = q.x * k[a]
					p[u] = s * (h[u] if q.y == 0.0 else k[u])
					p[w] = t * (k[w] if q.y == 0.0 else h[w])
					four.append(p)
				_flaeche(b, four, m.normalized(), light, skin, gloss)
	for i in 8:
		var s := Vector3(1 if i & 1 else -1, 1 if i & 2 else -1, 1 if i & 4 else -1)
		_flaeche(b, [s * Vector3(h.x, k.y, k.z), s * Vector3(k.x, h.y, k.z), s * Vector3(k.x, k.y, h.z)], s.normalized(), light, skin, gloss)
	b.place = before


## Zieht einen Querschnitt (x, y) von z0 nach z1. smooth rundet flache Knicke.
func _zug(b: M, form: Array, z0: float, z1: float, c: Color, skin: int, gloss := 0.0, smooth := false) -> void:
	var area := 0.0
	for i in form.size():
		area += form[i].cross(form[(i + 1) % form.size()])
	if area < 0.0:
		form = form.duplicate()
		form.reverse()
	var out := []
	for i in form.size():
		var way: Vector2 = form[(i + 1) % form.size()] - form[i]
		out.append(Vector2(way.y, -way.x).normalized())
	for i in form.size():
		var p: Vector2 = form[i]
		var q: Vector2 = form[(i + 1) % form.size()]
		var n: Vector2 = out[i]
		var np := n
		var nq := n
		if smooth and n.dot(out[i - 1]) > 0.5:
			np = (n + out[i - 1]).normalized()
		if smooth and n.dot(out[(i + 1) % form.size()]) > 0.5:
			nq = (n + out[(i + 1) % form.size()]).normalized()
		var start := b.points.size()
		for x: Array in [[p, z0, np], [q, z0, nq], [q, z1, nq], [p, z1, np]]:
			b._add(Vector3(x[0].x, x[0].y, x[1]), Vector3(x[2].x, x[2].y, 0), M.shade(c, gloss), skin)
		b.corners.append_array(PackedInt32Array([start, start + 1, start + 2, start, start + 2, start + 3] if z0 > z1 else [start, start + 2, start + 1, start, start + 3, start + 2]))
	var flat := Geometry2D.triangulate_polygon(PackedVector2Array(form))
	for z: Array in [[z0, signf(z0 - z1)], [z1, signf(z1 - z0)]]:
		for i in range(0, flat.size(), 3):
			_flaeche(b, [0, 1, 2].map(func(k: int) -> Vector3: return Vector3(form[flat[i + k]].x, form[flat[i + k]].y, z[0])), Vector3(0, 0, z[1]), c.darkened(0.1), skin, gloss)


## Rohr durch alle Punkte. thick(u, v) verändert den Radius, u rundum, v längs.
func _rohr(b: M, way: Array, r: float, c: Color, skin: int, gloss := 0.0, sides := 8, thick := Callable(), tint := Callable()) -> void:
	var up: Array[Vector3] = []
	for i in way.size():
		up.append((way[mini(i + 1, way.size() - 1)] - way[maxi(i - 1, 0)]).normalized())
	var side := up[0].cross(Vector3.RIGHT if absf(up[0].x) < 0.9 else Vector3.FORWARD).normalized()
	b.grid(way.size() - 1, sides, func(u: float, v: float) -> Vector3:
		var i := roundi(v * (way.size() - 1))
		var s := (side - up[i] * side.dot(up[i])).normalized()
		var wide: float = r * (thick.call(u, v) if thick.is_valid() else 1.0)
		return way[i] + (s * cos(TAU * u) + s.cross(up[i]) * sin(TAU * u)) * wide, c, skin, gloss, tint)


## Runde Scheibe, außen eine zweite Farbe.
func _scheibe(b: M, at: Vector3, n: Vector3, r: float, c: Color, rim: Color, skin: int, gloss := 0.0, sides := 8) -> void:
	var s := n.cross(Vector3.RIGHT if absf(n.x) < 0.9 else Vector3.FORWARD).normalized()
	var t := s.cross(n)
	for i in sides:
		var a := TAU * i / sides
		var e := TAU * (i + 1) / sides
		var p := s * cos(a) + t * sin(a)
		var q := s * cos(e) + t * sin(e)
		_flaeche(b, [at, at + p * r * 0.72, at + q * r * 0.72], n, c, skin, gloss)
		_flaeche(b, [at + p * r * 0.72, at + p * r, at + q * r, at + q * r * 0.72], n, rim, skin, gloss)


## Zylinder mit gefaster Kante: Bolzen, Noppe, Deckel.
func _stift(b: M, at: Vector3, n: Vector3, r: float, h: float, c: Color, skin := 0, gloss := 0.5, sides := 6) -> void:
	var e := minf(r, h) * 0.25
	_rohr(b, [at, at + n * (h - e)], r, c, skin, gloss, sides)
	var s := n.cross(Vector3.RIGHT if absf(n.x) < 0.9 else Vector3.FORWARD).normalized()
	var t := s.cross(n)
	for i in sides:
		var p := s * cos(TAU * i / sides) + t * sin(TAU * i / sides)
		var q := s * cos(TAU * (i + 1) / sides) + t * sin(TAU * (i + 1) / sides)
		_flaeche(b, [at + p * r + n * (h - e), at + q * r + n * (h - e), at + q * (r - e) + n * h, at + p * (r - e) + n * h], ((p + q) * 0.5 + n).normalized(), c.lightened(0.08), skin, gloss)
		_flaeche(b, [at + n * h, at + p * (r - e) + n * h, at + q * (r - e) + n * h], n, c, skin, gloss)


## Baumstamm mit unruhiger Rinde und Schnittflächen.
func _stamm(b: M, from: Vector3, to: Vector3, ra: float, rb: float, bark: Color, cut: Color, seed_: int, rows := 5, sides := 9) -> void:
	var rough := FastNoiseLite.new()
	rough.seed = seed_
	rough.frequency = 1.3
	var way := []
	for i in rows + 1:
		var v := float(i) / rows
		var p := from.lerp(to, v)
		way.append(p + Vector3(rough.get_noise_1d(v * 3.0), 0.0, rough.get_noise_1d(v * 3.0 + 9.0)) * 0.05 * sin(PI * v))
	_rohr(b, way, 1.0, bark, 2, 0.0, sides, func(u: float, v: float) -> float: return lerpf(ra, rb, v) * (1.0 + 0.22 * rough.get_noise_3d(cos(TAU * u) * 1.4, v * 2.0, sin(TAU * u) * 1.4)),
		func(u: float, v: float) -> Color: return bark.darkened(0.2 + 0.5 * rough.get_noise_3d(cos(TAU * u) * 2.0, v * 5.0, sin(TAU * u) * 2.0)))
	var n := (to - from).normalized()
	_scheibe(b, to, n, rb, cut, cut.darkened(0.45), 2, 0.0, sides)
	_scheibe(b, from, -n, ra, cut, cut.darkened(0.45), 2, 0.0, sides)


## Sechseckiger Kristall mit Spitze, jede Fläche im eigenen Ton. gloss -1 leuchtet.
func _kristall(b: M, foot: Vector3, top: Vector3, r: float, c: Color, gloss: float, seed_: int) -> void:
	var up := (top - foot).normalized()
	var s := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD).normalized()
	var t := s.cross(up)
	var long := foot.distance_to(top)
	var tip := top + (s * sin(seed_ * 2.3) + t * cos(seed_ * 1.7)) * r * 0.3
	for i in 6:
		var a := TAU * (i + 0.5 * sin(seed_)) / 6.0
		var e := TAU * (i + 1 + 0.5 * sin(seed_)) / 6.0
		var p := s * cos(a) + t * sin(a)
		var q := s * cos(e) + t * sin(e)
		var hp := foot + up * long * (0.7 + 0.07 * sin(i * 2.0 + seed_))
		var hq := foot + up * long * (0.7 + 0.07 * sin(((i + 1) % 6) * 2.0 + seed_))
		var n := ((p + q) * 0.5).normalized()
		var tone := c.darkened(0.16 * (0.5 + 0.5 * sin(i * 2.6 + seed_)))
		_flaeche(b, [foot + p * r * 0.82, foot + q * r * 0.82, hq + q * r, hp + p * r], n, tone, 15, gloss)
		_flaeche(b, [hp + p * r, hq + q * r, tip], (n + up * 0.6).normalized(), tone.lightened(0.3), 15, gloss)


## Seilwindung um einen Pfosten
func _wickel(b: M, at: Vector3, r: float, thick: float, axis: Vector3, c: Color) -> void:
	var s := axis.cross(Vector3.RIGHT if absf(axis.x) < 0.9 else Vector3.FORWARD).normalized()
	var t := s.cross(axis.normalized())
	_rohr(b, range(12).map(func(i: int) -> Vector3: return at + (s * cos(TAU * i / 11.0) + t * sin(TAU * i / 11.0)) * r), thick, c, 13, 0.0, 5)


# --- Die Banden ---

func m_barrier_leitplanke(b: M) -> void:
	var form: Array = [Vector2(-0.03, 0.40), Vector2(-0.11, 0.44), Vector2(-0.11, 0.52), Vector2(-0.02, 0.58), Vector2(-0.02, 0.66), Vector2(-0.11, 0.72), Vector2(-0.11, 0.80), Vector2(-0.03, 0.84)]
	var back := form.map(func(p: Vector2) -> Vector2: return p + Vector2(0.022, 0.0))
	back.reverse()
	_zug(b, form + back, -1.8, 1.8, STAHL, 0, 0.55, true)
	# Stoß: das nächste Blech liegt darüber, mit acht Schrauben
	_zug(b, _dick(form, 0.014), -0.16, 0.16, STAHL.lightened(0.08), 0, 0.6, true)
	for y: float in [0.48, 0.76]:
		for z: float in [-0.11, 0.11]:
			_stift(b, Vector3(-0.122, y, z), Vector3.LEFT, 0.017, 0.016, Color("#6c727c"), 0, 0.7)
	for z: float in [-0.9, 0.9]:
		# Doppel-T-Pfosten mit Abstandhalter
		_kasten(b, Vector3(0.115, 0.42, z), Vector3(0.012, 0.98, 0.1), STAHL.darkened(0.3), 0, 0.35, Vector3.ZERO, 0.004)
		for x: float in [0.06, 0.17]:
			_kasten(b, Vector3(x, 0.42, z), Vector3(0.014, 0.98, 0.12), STAHL.darkened(0.22), 0, 0.35, Vector3.ZERO, 0.004)
		_kasten(b, Vector3(0.02, 0.62, z), Vector3(0.07, 0.2, 0.09), STAHL.darkened(0.4), 0, 0.3)
		_stift(b, Vector3(-0.02, 0.62, z), Vector3.LEFT, 0.026, 0.02, Color("#6c727c"), 0, 0.7)
		_kasten(b, Vector3(0.12, 0.0, z), Vector3(0.34, 0.08, 0.34), Color("#8a8880"), 1, 0.0)
		# Handlauf auf Stützen
		_rohr(b, [Vector3(0.115, 0.88, z), Vector3(0.115, 1.0, z)], 0.024, STAHL.darkened(0.2), 0, 0.5, 6)
	_rohr(b, [Vector3(0.115, 1.02, -1.8), Vector3(0.115, 1.02, 1.8)], 0.034, STAHL.lightened(0.05), 0, 0.6, 8)
	# Rückstrahler, abwechselnd rot und weiß
	for i in 6:
		var z := -1.5 + i * 0.6
		_kasten(b, Vector3(-0.026, 0.62, z), Vector3(0.016, 0.058, 0.34 if absf(z) > 0.4 else 0.2), Color("#ff3a3a") if i % 2 == 0 else Color("#f4f6fa"), 0, -1.0, Vector3.ZERO, 0.006)


## Aus einer offenen Linie ein Blech der Dicke t, zur Straße hin versetzt.
func _dick(line: Array, t: float) -> Array:
	var back := line.duplicate()
	back.reverse()
	return line.map(func(p: Vector2) -> Vector2: return p - Vector2(t, 0.0)) + back


func m_barrier_neon(b: M) -> void:
	var dark := Color("#262a58")
	_zug(b, [Vector2(-0.2, 0.0), Vector2(-0.2, 0.1), Vector2(-0.12, 0.28), Vector2(-0.1, 0.42), Vector2(0.1, 0.42), Vector2(0.12, 0.28), Vector2(0.2, 0.1), Vector2(0.2, 0.0)], -2.0, 2.0, dark, 12, 0.45)
	_zug(b, [Vector2(-0.05, 0.92), Vector2(-0.05, 0.96), Vector2(0.05, 0.96), Vector2(0.05, 0.92)], -2.0, 2.0, dark.lightened(0.1), 0, 0.6)
	for i in 4:
		var z := -1.5 + i
		_kasten(b, Vector3(0, 0.69, z), Vector3(0.15, 0.58, 0.09), dark.lightened(0.08), 0, 0.6, Vector3.ZERO, 0.02)
		_kasten(b, Vector3(-0.078, 0.7, z), Vector3(0.012, 0.34, 0.022), Color("#38e0ff"), 0, -1.0, Vector3.ZERO, 0.004)
		_kasten(b, Vector3(0, 0.16, z), Vector3(0.36, 0.05, 0.1), dark.darkened(0.3), 0, 0.5)
		for y: float in [0.46, 0.92]:
			_stift(b, Vector3(-0.075, y + 0.02 * (1 if y < 0.6 else -1), z), Vector3.LEFT, 0.014, 0.012, Color("#8d94b8"), 0, 0.8)
		# Scheibe mit Rahmen und Leuchtzeichen
		for at: float in [z + 0.5] if i < 3 else [1.77, -1.77]:
			_kasten(b, Vector3(0.0, 0.69, at), Vector3(0.03, 0.44, 0.88 if i < 3 else 0.42), Color("#171a44"), 0, 1.0, Vector3.ZERO, 0.006)
		if i < 3:
			for k in 3:
				var c := z + 0.36 + k * 0.14
				_rohr(b, [Vector3(-0.03, 0.82, c - 0.04), Vector3(-0.03, 0.7, c + 0.05), Vector3(-0.03, 0.58, c - 0.04)], 0.014, [Color("#ffe25a"), Color("#ffb04a"), Color("#ff6ac8")][k] if i % 2 == 0 else [Color("#7af0ff"), Color("#5ab4ff"), Color("#a07aff")][k], 0, -1.0, 5)
	# Röhren oben und unten, mit Fassungen
	_rohr(b, [Vector3(0, 1.0, -2.0), Vector3(0, 1.0, 2.0)], 0.036, Color("#ff5ac6"), 0, -1.0, 8)
	_rohr(b, [Vector3(-0.13, 0.36, -2.0), Vector3(-0.13, 0.36, 2.0)], 0.018, Color("#38e0ff"), 0, -1.0, 6)
	for i in 8:
		_kasten(b, Vector3(0, 0.99, -1.75 + i * 0.5), Vector3(0.09, 0.085, 0.045), dark.darkened(0.2), 0, 0.6, Vector3.ZERO, 0.012)


func m_barrier_modul(b: M) -> void:
	var body := Color("#cfd4e0")
	var orange := Color("#ff7a2a")
	var dark := Color("#3a3d52")
	var round_ := func(w: float, y0: float, y1: float, r: float) -> Array:
		var form := []
		for corner: Array in [[w - r, y1 - r, 0.0], [-w + r, y1 - r, 90.0], [-w + r, y0 + r, 180.0], [w - r, y0 + r, 270.0]]:
			for k in 4:
				var a := deg_to_rad(corner[2] + k * 30.0)
				form.append(Vector2(corner[0] + cos(a) * r, corner[1] + sin(a) * r))
		return form
	_zug(b, round_.call(0.2, 0.08, 0.72, 0.12), -1.44, 1.44, body, 0, 0.4, true)
	for s: float in [-1.0, 1.0]:
		_zug(b, round_.call(0.245, 0.03, 0.77, 0.14), s * 1.42, s * 1.8, orange, 0, 0.5, true)
		_zug(b, round_.call(0.26, 0.015, 0.785, 0.15), s * 1.5, s * 1.56, orange.darkened(0.25), 0, 0.5, true)
		_zug(b, round_.call(0.26, 0.015, 0.785, 0.15), s * 1.66, s * 1.72, orange.darkened(0.25), 0, 0.5, true)
		_kasten(b, Vector3(0, 0.03, s * 0.8), Vector3(0.36, 0.12, 0.3), dark, 0, 0.3)
		# Tafeln mit Schrauben
		_kasten(b, Vector3(-0.2, 0.42, s * 0.92), Vector3(0.03, 0.4, 0.78), body.lightened(0.35), 0, 0.45, Vector3.ZERO, 0.012)
		_kasten(b, Vector3(-0.213, 0.29, s * 0.92), Vector3(0.012, 0.045, 0.7), orange, 0, 0.5, Vector3.ZERO, 0.004)
		for y: float in [0.27, 0.57]:
			for z: float in [-0.34, 0.34]:
				_stift(b, Vector3(-0.213, y, s * 0.92 + z), Vector3.LEFT, 0.015, 0.012, Color("#7c8296"), 0, 0.7)
		# Beschriftung aus Strichen
		for k in 5:
			_flaeche(b, [Vector3(-0.2162, 0.42, s * 0.92 - 0.2 + k * 0.06), Vector3(-0.2162, 0.49 + 0.02 * (k % 2), s * 0.92 - 0.2 + k * 0.06), Vector3(-0.2162, 0.49 + 0.02 * (k % 2), s * 0.92 - 0.175 + k * 0.06 + 0.01 * (k % 3)), Vector3(-0.2162, 0.42, s * 0.92 - 0.175 + k * 0.06 + 0.01 * (k % 3))], Vector3.LEFT, dark, 0, 0.3)
	# Mitte: Lüftung und Statuslicht
	_kasten(b, Vector3(-0.195, 0.42, 0), Vector3(0.03, 0.42, 0.84), dark, 0, 0.4, Vector3.ZERO, 0.012)
	for i in 5:
		_kasten(b, Vector3(-0.21, 0.28 + i * 0.055, 0.12), Vector3(0.02, 0.022, 0.46), Color("#8a90a6"), 0, 0.5, Vector3(0, 0, 0.5), 0.005)
	b.move(13, Vector3.ZERO, 1.6)
	_stift(b, Vector3(-0.21, 0.5, -0.28), Vector3.LEFT, 0.045, 0.025, Color("#5ad8ff"), 0, -1.0, 10)
	b.move(0)
	_stift(b, Vector3(-0.21, 0.36, -0.28), Vector3.LEFT, 0.03, 0.02, Color("#7aff9a"), 0, -1.0, 8)
	# Haltegriff
	_rohr(b, [Vector3(0, 0.98, -1.8), Vector3(0, 0.98, 1.8)], 0.03, dark.lightened(0.1), 0, 0.6, 8)
	for i in 4:
		_rohr(b, [Vector3(0, 0.7, -1.35 + i * 0.9), Vector3(0, 0.98, -1.35 + i * 0.9)], 0.02, dark.lightened(0.1), 0, 0.6, 6)
		_stift(b, Vector3(0, 0.71, -1.35 + i * 0.9), Vector3.UP, 0.045, 0.03, dark, 0, 0.5, 8)


func m_barrier_western(b: M) -> void:
	var bark := Color("#6b4830")
	var cut := Color("#d9b27a")
	var rope := Color("#d9bd86")
	for i in 2:
		var z := -0.8 + i * 1.6
		_stamm(b, Vector3(-0.4, -0.06, z - 0.07), Vector3(0.2, 1.2, z - 0.05), 0.085, 0.065, bark, cut, 3 + i)
		_stamm(b, Vector3(0.4, -0.06, z + 0.07), Vector3(-0.2, 1.2, z + 0.05), 0.08, 0.065, bark.darkened(0.12), cut, 8 + i)
		for k in 3:
			_wickel(b, Vector3(0.0, 0.83 + 0.035 * (k - 1), z), 0.13, 0.021, Vector3(0.35 * (k - 1), 1, 0.25), rope.darkened(0.06 * k))
		_rohr(b, [Vector3(-0.12, 0.8, z + 0.1), Vector3(-0.15, 0.68, z + 0.12), Vector3(-0.14, 0.56, z + 0.11)], 0.014, rope, 13, 0.0, 5)
	_stamm(b, Vector3(0, 1.02, -1.62), Vector3(0, 1.0, 1.62), 0.085, 0.075, bark.lightened(0.08), cut, 14, 9)
	_stamm(b, Vector3(-0.17, 0.4, -1.6), Vector3(-0.15, 0.43, 1.6), 0.062, 0.055, bark.lightened(0.03), cut, 15, 7)
	# Astlöcher und ein Hufeisen
	for spot: Vector3 in [Vector3(-0.085, 1.03, 0.45), Vector3(-0.08, 0.99, -0.35)]:
		_scheibe(b, spot, Vector3(-1, 0.1, 0).normalized(), 0.034, bark.darkened(0.55), bark.darkened(0.2), 2, 0.0, 7)
	var shoe := []
	for i in 9:
		var a := -0.75 * PI + i * 1.5 * PI / 8.0
		shoe.append(Vector3(-0.1, 0.84 - cos(a) * 0.1, sin(a) * 0.085))
	_rohr(b, shoe, 0.018, Color("#8b8f98"), 0, 0.6, 6)
	_rohr(b, [Vector3(-0.09, 1.0, 0), Vector3(-0.1, 0.92, 0)], 0.008, rope, 13, 0.0, 4)
	for i in 7:
		var foot := Vector3(-0.34 + 0.06 * (i % 3), -0.02, -0.86 + 0.045 * i)
		b.spike(foot, foot + Vector3(-0.05 + 0.03 * (i % 4), 0.2 + 0.04 * (i % 3), 0.02 * (i % 5) - 0.04), 0.014, Color("#b59a52"), 3, 0.0, 3)


func _brocken(b: M, count: int, long: float, c: Color, skin: int, gloss: float, high: float, seed_: int) -> void:
	for i in count:
		var z := -long * 0.5 + (i + 0.5) * long / count
		b.blob(Vector3(0.04 * sin(i * 2.9 + seed_), high * 0.3, z), Vector3(0.24 + 0.03 * sin(i * 1.7), high * (0.85 + 0.2 * sin(i * 2.3 + seed_)), long / count * 0.68), c.darkened(0.12 * (0.5 + 0.5 * sin(i * 3.1))), skin, gloss, 0.32, seed_ + i, 0.5,
			func(_u: float, v: float) -> Color: return c.lerp(c.darkened(0.45), smoothstep(0.55, 0.1, v)))


func m_barrier_kristall(b: M) -> void:
	_brocken(b, 5, 2.6, Color("#574688"), 1, 0.1, 0.24, 4)
	var tones: Array[Color] = [Color("#ff9ad8"), Color("#8ae6ff"), Color("#c79aff"), Color("#ffc4ec"), Color("#a8b8ff")]
	for i in 15:
		var z := -1.2 + i * 0.1714
		var tall := 0.42 + 0.68 * absf(sin(i * 2.17 + 0.6))
		var x := 0.1 * sin(i * 3.7)
		_kristall(b, Vector3(x, 0.08, z), Vector3(x * 2.0, 0.12 + tall, z + 0.16 * sin(i * 1.9)), 0.05 + 0.055 * tall, tones[i % 5], -1.0 if i % 3 != 1 else 0.9, i)
	for i in 8:
		var z := -1.15 + i * 0.32
		var x := -0.2 if i % 2 == 0 else 0.2
		_kristall(b, Vector3(x, 0.1, z), Vector3(x * 1.7, 0.3 + 0.06 * (i % 3), z + 0.06 * sin(i)), 0.035, tones[(i + 2) % 5], -1.0, i + 20)


func m_barrier_bausteine(b: M) -> void:
	var tones: Array[Color] = [Color("#e8383a"), Color("#2f77d8"), Color("#ffc42a"), Color("#2fb85a"), Color("#a05af0"), Color("#ff8a2a")]
	var pick := 0
	for row in 3:
		var z := -1.2
		for long: float in [[1.2, 1.2], [0.6, 1.2, 0.6], [1.2, 0.6, 0.6]][row]:
			_kasten(b, Vector3(0, 0.14 + row * 0.28, z + long * 0.5), Vector3(0.49, 0.276, long - 0.008), tones[[0, 1, 2, 5, 3, 4, 0, 2][pick]], 0, 0.65, Vector3.ZERO, 0.014)
			if row == 2:
				for k in roundi(long / 0.3):
					for x: float in [-0.13, 0.13]:
						_stift(b, Vector3(x, 0.84, z + 0.15 + k * 0.3), Vector3.UP, 0.088, 0.062, tones[[0, 1, 2, 5, 3, 4, 0, 2][pick]], 0, 0.65, 10)
			pick += 1
			z += long


func m_barrier_absperrung(b: M) -> void:
	var red := Color("#e0303a")
	var white := Color("#f2f1ee")
	var form: Array = [Vector2(-0.27, 0.0), Vector2(-0.27, 0.12), Vector2(-0.16, 0.3), Vector2(-0.13, 0.5), Vector2(-0.12, 0.8), Vector2(-0.09, 0.86), Vector2(0.09, 0.86), Vector2(0.12, 0.8), Vector2(0.13, 0.5), Vector2(0.16, 0.3), Vector2(0.27, 0.12), Vector2(0.27, 0.0)]
	_zug(b, form.map(func(p: Vector2) -> Vector2: return p * Vector2(0.9, 0.96)), -1.5, 1.5, Color("#4a2a30"), 0, 0.1)
	for i in 4:
		var z := -1.5 + i * 0.75
		var c := red if i % 2 == 0 else white
		_zug(b, form, z + 0.012, z + 0.738, c, 0, 0.3, true)
		# Vertiefte Griffmulde, Rippen, Verschluss
		_kasten(b, Vector3(-0.128, 0.62, z + 0.375), Vector3(0.02, 0.2, 0.44), c.darkened(0.14), 0, 0.3, Vector3(0, 0, -0.03), 0.008)
		for k in 3:
			_kasten(b, Vector3(-0.139, 0.62, z + 0.235 + k * 0.14), Vector3(0.012, 0.16, 0.04), c.lightened(0.05), 0, 0.35, Vector3(0, 0, -0.03), 0.004)
		_stift(b, Vector3(0, 0.855, z + 0.375), Vector3.UP, 0.05, 0.03, Color("#33343c"), 0, 0.4, 8)
	for z: float in [-0.75, 0.75]:
		_kasten(b, Vector3(0, 0.055, z), Vector3(0.56, 0.1, 0.3), Color("#1c1b22"), 0, 0.1, Vector3.ZERO, 0.004)
	# Gitter obenauf
	var iron := Color("#565b66")
	for z: float in [-1.0, 1.0]:
		_rohr(b, [Vector3(0, 0.84, z), Vector3(0, 1.22, z)], 0.02, iron, 0, 0.5, 6)
	_rohr(b, [Vector3(0, 1.22, -1.5), Vector3(0, 1.22, 1.5)], 0.024, iron, 0, 0.5, 7)
	_rohr(b, [Vector3(0, 0.93, -1.5), Vector3(0, 0.93, 1.5)], 0.012, iron, 0, 0.5, 5)
	for i in 20:
		var z := -1.425 + i * 0.15
		_rohr(b, [Vector3(0, 0.93, z), Vector3(0, 1.21, z)], 0.007, iron.lightened(0.15), 0, 0.5, 3)
	# Warnleuchte
	_kasten(b, Vector3(0, 1.25, 0), Vector3(0.1, 0.06, 0.16), Color("#26272e"), 0, 0.4)
	b.move(13, Vector3.ZERO, 3.2)
	_stift(b, Vector3(0.03, 1.36, 0), Vector3.LEFT, 0.085, 0.07, Color("#ffb01e"), 0, -1.0, 12)
	b.move(0)
	b.ring(Vector3(0, 1.36, 0), 0.088, 0.014, Vector3.RIGHT, Color("#26272e"), 0, 0.4, 12)


func m_barrier_eis(b: M) -> void:
	_brocken(b, 4, 2.6, Color("#8cc8f0"), 15, 0.6, 0.26, 9)
	for i in 13:
		var z := -1.2 + i * 0.2
		var tall := 0.4 + 0.75 * absf(sin(i * 1.83 + 0.9))
		var x := 0.11 * sin(i * 2.9 + 1.0)
		_kristall(b, Vector3(x, 0.06, z), Vector3(x * 2.4, 0.12 + tall, z + 0.17 * sin(i * 2.4)), 0.055 + 0.06 * tall, [Color("#bfe6fb"), Color("#8fcdf4"), Color("#dff6ff")][i % 3], 0.85, i + 5)
	for i in 5:   # Schnee in den Ritzen
		b.blob(Vector3(-0.12 + 0.08 * (i % 3), 0.24, -1.05 + i * 0.52), Vector3(0.16, 0.07, 0.2), Color("#f4f9ff"), 5, 0.0, 0.3, i, 0.42)
	for i in 9:   # Splitter am Boden
		var z := -1.2 + i * 0.29
		_kristall(b, Vector3(-0.27 + 0.05 * (i % 3), 0.0, z), Vector3(-0.36 + 0.06 * (i % 2), 0.2 + 0.04 * (i % 3), z + 0.05), 0.03, Color("#cfeeff"), 0.85, i + 30)


func m_barrier_buecher(b: M) -> void:
	var tones: Array[Color] = [Color("#a8302f"), Color("#2f5f9c"), Color("#c98a2a"), Color("#2f7a4a"), Color("#6a3f8c"), Color("#2f757f"), Color("#7a3b22")]
	var gold := Color("#e8bd58")
	var z := -1.3
	for i in 7:
		var w: float = [0.4, 0.34, 0.42, 0.3, 0.38, 0.4, 0.36][i]
		var tall: float = [0.94, 1.0, 0.82, 0.97, 0.88, 1.0, 0.8][i]
		var c := tones[i]
		for s: float in [0.0, 1.0]:   # Deckel
			_kasten(b, Vector3(0.0, tall * 0.5, z + 0.016 + s * (w - 0.032)), Vector3(0.58, tall, 0.028), c, 6, 0.25, Vector3.ZERO, 0.008)
		_kasten(b, Vector3(0.0, tall * 0.5, z + w * 0.5), Vector3(0.52, tall - 0.06, w - 0.05), Color("#efe0ba"), 5, 0.0, Vector3.ZERO, 0.004)
		for k in 5:   # Blätter von oben
			var s := z + 0.045 + (k + 0.25) * (w - 0.09) / 5.0
			_flaeche(b, [Vector3(-0.255, tall - 0.0285, s), Vector3(0.255, tall - 0.0285, s), Vector3(0.255, tall - 0.0285, s + 0.012), Vector3(-0.255, tall - 0.0285, s + 0.012)], Vector3.UP, Color("#bfa878"), 5)
		var from := z
		var back := func(y0: float, y1: float, bulge: float, tone: Color, gloss: float) -> void:
			var spots := []
			for k in 7:
				spots.append(Vector3(-0.27 - (0.06 + bulge) * sin(PI * k / 6.0) - bulge, 0, from + 0.004 + (w - 0.008) * k / 6.0))
			for k in 6:
				var p: Vector3 = spots[k]
				var q: Vector3 = spots[k + 1]
				var n := Vector3(-(q.z - p.z), 0, q.x - p.x).normalized()
				_flaeche(b, [p + Vector3.UP * y0, q + Vector3.UP * y0, q + Vector3.UP * y1, p + Vector3.UP * y1], n, tone, 6 if gloss < 0.5 else 0, gloss)
		back.call(0.0, tall, 0.0, c.lightened(0.04), 0.25)
		for y: float in [0.06, 0.24, 0.76, 0.93]:   # Bünde
			back.call(tall * y, tall * y + 0.028, 0.012, gold if y == 0.06 or y == 0.93 else c.darkened(0.25), 0.7 if y == 0.06 or y == 0.93 else 0.3)
		back.call(tall * 0.58, tall * 0.7, 0.004, c.darkened(0.45), 0.2)
		var mid := Vector3(-0.343, 0, z + w * 0.5)
		for k in 3:   # Titelzeilen
			var half := 0.07 - 0.02 * k
			_flaeche(b, [mid + Vector3(0, tall * 0.675 - k * 0.032, -half), mid + Vector3(0, tall * 0.675 - k * 0.032, half), mid + Vector3(0, tall * 0.675 - k * 0.032 + 0.013, half), mid + Vector3(0, tall * 0.675 - k * 0.032 + 0.013, -half)], Vector3.LEFT, gold, 0, 0.7)
		for k in 4:   # Schmuckstern
			var a := TAU * k / 4.0
			var tip := Vector3(0, sin(a), cos(a)) * 0.075
			var wide := Vector3(0, cos(a), -sin(a)) * 0.022
			var heart := mid + Vector3(0, tall * 0.41, 0)
			_flaeche(b, [heart, heart + tip * 0.35 + wide, heart + tip], Vector3.LEFT, gold, 0, 0.7)
			_flaeche(b, [heart, heart + tip, heart + tip * 0.35 - wide], Vector3.LEFT, gold.darkened(0.15), 0, 0.7)
		z += w


## Färbt Risse im Holz glühend, was zwischen from und dem Ende gebaut wurde.
func _glut(b: M, from: int, seed_: int, wide: float) -> void:
	var crack := FastNoiseLite.new()
	crack.seed = seed_
	crack.frequency = 2.6
	for i in range(from, b.points.size()):
		var v := absf(crack.get_noise_3dv(b.points[i]))
		if v < wide:
			b.colors[i] = Color(Color("#ff5a10").lerp(Color("#ffc24a"), 1.0 - v / wide), 0.0)


func m_barrier_asche(b: M) -> void:
	var coal := Color("#2b2630")
	var ash := Color("#8b8790")
	for i in 2:
		var z := -0.75 + i * 1.5
		var from := b.points.size()
		_stamm(b, Vector3(0, -0.08, z), Vector3(0.03, 0.96, z + 0.03), 0.13, 0.105, coal, coal.darkened(0.3), 4 + i, 9, 11)
		_glut(b, from, 3 + i, 0.024)
		for k in 6:   # abgebrochene Spitzen
			var a := TAU * k / 6.0 + i
			var foot := Vector3(0.03 + cos(a) * 0.065, 0.92, z + 0.03 + sin(a) * 0.065)
			b.spike(foot, foot + Vector3(cos(a) * 0.02, 0.1 + 0.07 * sin(k * 2.2 + i), sin(a) * 0.02), 0.04, coal, 2, 0.0, 4)
		b.blob(Vector3(0.03, 0.95, z + 0.03), Vector3(0.075, 0.035, 0.075), Color("#ff8a2a"), 0, -1.0, 0.3, i, 0.4)
		b.blob(Vector3(0, -0.02, z), Vector3(0.26, 0.09, 0.28), ash, 4, 0.0, 0.35, i + 4, 0.5)
		for k in 2:   # Funken
			b.move(11, Vector3(0.03, 1.0, z), 0.5 + 0.2 * k, 0.7, i * 0.5 + k * 0.37)
			b.blob(Vector3(0.05 * k, 1.02, z + 0.04 * k), Vector3.ONE * 0.016, Color("#ffb04a"), 0, -1.0, 0.0, 0, 0.3)
		b.move(0)
	for rail: Array in [[0.72, 0.075, 0.0], [0.38, 0.068, 0.03]]:
		var from := b.points.size()
		_stamm(b, Vector3(-0.11, rail[0] + rail[2], -1.52), Vector3(-0.11, rail[0] - rail[2], 1.52), rail[1], rail[1] * 0.9, coal.lightened(0.04), coal, int(rail[0] * 20), 16, 9)
		_glut(b, from, int(rail[0] * 30), 0.026)
	for i in 3:
		b.blob(Vector3(-0.14 + 0.1 * i, 0.0, -0.1 + 0.2 * sin(i * 3.0)), Vector3(0.12, 0.05, 0.13), ash.darkened(0.2), 4, 0.0, 0.4, i, 0.4)


func m_barrier_rope(b: M) -> void:
	var wood := Color("#8a6a4c")
	var rope := Color("#dcc190")
	for i in 2:
		var z := -1.0 + i * 2.0
		_stamm(b, Vector3(0, -0.1, z), Vector3(0, 0.96, z), 0.125, 0.115, wood, Color("#e8cc98"), i + 2, 6, 11)
		_stift(b, Vector3(0, 0.95, z), Vector3.UP, 0.15, 0.06, Color("#ead0a0"), 2, 0.05, 12)
		for y: float in [0.8, 0.45]:
			for k in 3:
				_wickel(b, Vector3(0, y + (k - 1) * 0.042, z), 0.128, 0.022, Vector3(0.05 * (k - 1), 1, 0.04), rope.darkened(0.05 * k))
		b.blob(Vector3(0, -0.03, z), Vector3(0.3, 0.09, 0.32), Color("#f0dcae"), 4, 0.0, 0.25, i, 0.5)
	# Gedrehtes Tau mit Durchhang
	for line: Array in [[0.8, 0.2], [0.45, 0.17]]:
		var way := []
		for i in 41:
			var z := -2.0 + i * 0.1
			var t := fposmod(z + 1.0, 2.0) * 0.5
			way.append(Vector3(0, line[0] - line[1] * 4.0 * t * (1.0 - t), z))
		_rohr(b, way, 0.036, rope, 13, 0.0, 6, func(u: float, v: float) -> float: return 1.0 + 0.28 * cos(TAU * (2.0 * u - v * 14.0)),
			func(u: float, v: float) -> Color: return rope.darkened(0.16 - 0.16 * cos(TAU * (2.0 * u - v * 14.0))))
	# Seestern und Muschel
	for k in 5:
		var a := TAU * k / 5.0 + 0.3
		b.spike(Vector3(-0.13, 0.64, -1.0), Vector3(-0.142, 0.64 + sin(a) * 0.1, -1.0 + cos(a) * 0.1), 0.026, Color("#f07a4a"), 5, 0.1, 5)
	b.blob(Vector3(-0.2, 0.07, 1.12), Vector3(0.06, 0.035, 0.05), Color("#f6d8d0"), 5, 0.4, 0.1, 2, 0.45)


func m_barrier_tempel(b: M) -> void:
	var wall := Color("#d8d2c4")
	var stone := Color("#8f8a88")
	var red := Color("#a5302c")
	var tile := Color("#c8492f")
	for i in 5:   # Sockelsteine
		for s: float in [-1.0, 1.0]:
			_kasten(b, Vector3(s * 0.14, 0.1, -1.2 + i * 0.6), Vector3(0.27, 0.22 + 0.02 * (i % 2), 0.585), stone.lightened(0.05 * sin(i * 2.0 + s)), 1, 0.0, Vector3.ZERO, 0.025)
	_zug(b, [Vector2(-0.2, 0.2), Vector2(-0.2, 0.68), Vector2(0.2, 0.68), Vector2(0.2, 0.2)], -1.5, 1.5, wall, 5, 0.0)
	for z: float in [-1.0, 0.0, 1.0]:   # Balken und Gitterfenster
		_kasten(b, Vector3(0, 0.45, z), Vector3(0.45, 0.52, 0.09), red, 2, 0.35, Vector3.ZERO, 0.012)
		_stift(b, Vector3(-0.225, 0.45, z), Vector3.LEFT, 0.026, 0.02, Color("#e2b24a"), 0, 0.8, 8)
		if z < 0.9:
			_kasten(b, Vector3(-0.2, 0.44, z + 0.5), Vector3(0.03, 0.28, 0.5), Color("#3a2420"), 2, 0.1, Vector3.ZERO, 0.006)
			for k in 4:
				_kasten(b, Vector3(-0.215, 0.44, z + 0.335 + k * 0.11), Vector3(0.022, 0.28, 0.02), red.lightened(0.08), 2, 0.3, Vector3.ZERO, 0.004)
			for y: float in [0.36, 0.52]:
				_kasten(b, Vector3(-0.217, y, z + 0.5), Vector3(0.02, 0.02, 0.5), red.lightened(0.08), 2, 0.3, Vector3.ZERO, 0.004)
	for s: float in [-1.0, 1.0]:
		_kasten(b, Vector3(s * 0.21, 0.7, 0), Vector3(0.07, 0.07, 3.0), Color("#2d8a8b"), 2, 0.3, Vector3.ZERO, 0.012)
	# Dach: Untergrund, darauf runde Ziegelreihen
	_zug(b, [Vector2(-0.35, 0.74), Vector2(-0.33, 0.78), Vector2(-0.16, 0.88), Vector2(0, 1.0), Vector2(0.16, 0.88), Vector2(0.33, 0.78), Vector2(0.35, 0.74), Vector2(0, 0.76)], -1.5, 1.5, tile.darkened(0.35), 1, 0.1)
	for i in 14:
		var z := -1.5 + (i + 0.5) * 3.0 / 14.0
		var c := tile.lightened(0.05 * sin(i * 2.4))
		for s: float in [-1.0, 1.0]:
			_rohr(b, [Vector3(s * 0.02, 1.0, z), Vector3(s * 0.17, 0.89, z), Vector3(s * 0.36, 0.785, z)], 0.048, c, 5, 0.35, 7)
			_scheibe(b, Vector3(s * 0.362, 0.785, z), Vector3(s, -0.25, 0).normalized(), 0.05, Color("#e2b24a"), c.darkened(0.15), 0, 0.4, 7)
	_rohr(b, [Vector3(0, 1.03, -1.5), Vector3(0, 1.03, 1.5)], 0.06, tile.darkened(0.2), 5, 0.4, 9)
	_scheibe(b, Vector3(0, 1.03, -1.5), Vector3.FORWARD, 0.06, tile, tile.darkened(0.2), 5, 0.3, 9)
	_scheibe(b, Vector3(0, 1.03, 1.5), Vector3.BACK, 0.06, tile, tile.darkened(0.2), 5, 0.3, 9)


func m_barrier_zaun(b: M) -> void:
	var wood := Color("#7c5538")
	var cut := Color("#e0bc84")
	for i in 2:
		var z := -0.75 + i * 1.5
		_stamm(b, Vector3(0, -0.14, z), Vector3(0.02 * (i * 2 - 1), 1.1, z + 0.02), 0.105, 0.09, wood, cut, 5 + i, 6, 10)
		for y: float in [0.8, 0.42]:   # Nägel
			_stift(b, Vector3(-0.165, y, z), Vector3.LEFT, 0.014, 0.012, Color("#4b4a4e"), 0, 0.5)
	for rail: Array in [[0.82, 0.04, 21], [0.44, -0.03, 24]]:
		_stamm(b, Vector3(-0.12, rail[0] - rail[1], -1.55), Vector3(-0.12, rail[0] + rail[1], 1.55), 0.062, 0.055, wood.lightened(0.1), cut, rail[2], 9, 8)
	# Efeu am ersten Pfosten, Baumpilze am zweiten
	for i in 12:
		var a := i * 1.1
		var at := Vector3(cos(a) * 0.115, 0.08 + i * 0.075, -0.75 + sin(a) * 0.115)
		var out := Vector3(cos(a), 0.35, sin(a)).normalized()
		var side := out.cross(Vector3.UP).normalized()
		var down := side.cross(out)
		_flaeche(b, [at + down * 0.055, at + side * 0.05, at - down * 0.045, at - side * 0.05], out, Color("#8a3b22").lerp(Color("#c8782a"), fposmod(i * 0.37, 1.0)), 3)
	for i in 3:
		b.blob(Vector3(-0.1, 0.22 + i * 0.09, 0.72 + 0.05 * (i % 2)), Vector3(0.075 - i * 0.012, 0.022, 0.08 - i * 0.012), Color("#e2b98a"), 5, 0.1, 0.12, i, 0.45, func(_u: float, v: float) -> Color: return Color("#f4e4c4") if v < 0.4 else Color("#c07a3c"))
	# Laub am Fuß
	for i in 26:
		var z := -1.4 + i * 0.112
		var x := -0.24 + 0.4 * fposmod(i * 0.618, 1.0)
		var tilt := Vector3(0.5 * sin(i * 2.1), 1.0, 0.5 * cos(i * 1.3)).normalized()
		var s := tilt.cross(Vector3.FORWARD).normalized() * (0.05 + 0.02 * (i % 3))
		var t := s.normalized().cross(tilt) * 0.07
		var at := Vector3(x, 0.03 + 0.015 * (i % 4), z)
		_flaeche(b, [at - t, at + s, at + t, at - s], tilt, [Color("#b04a22"), Color("#d8862a"), Color("#a0301f"), Color("#c9a03a")][i % 4], 3)


func m_barrier_eisen(b: M) -> void:
	var iron := Color("#454a5a")
	var copper := Color("#d8824a")
	_zug(b, [Vector2(-0.12, 0.0), Vector2(-0.12, 0.05), Vector2(-0.09, 0.08), Vector2(0.09, 0.08), Vector2(0.12, 0.05), Vector2(0.12, 0.0)], -1.5, 1.5, iron.darkened(0.2), 12, 0.3)
	# Blech mit Kupferbändern und Nieten
	_kasten(b, Vector3(-0.03, 0.34, 0), Vector3(0.05, 0.46, 3.0), iron.lightened(0.05), 12, 0.35, Vector3.ZERO, 0.01)
	for y: float in [0.15, 0.53]:
		_kasten(b, Vector3(-0.062, y, 0), Vector3(0.03, 0.07, 3.0), copper, 0, 0.6, Vector3.ZERO, 0.01)
		for i in 10:
			_stift(b, Vector3(-0.077, y, -1.35 + i * 0.3), Vector3.LEFT, 0.02, 0.014, copper.lightened(0.15), 0, 0.7)
	for i in 3:
		var z := -1.0 + i * 1.0
		# Pfosten mit Kragen und Lanzenspitze
		_kasten(b, Vector3(0, 0.52, z), Vector3(0.12, 1.0, 0.12), iron, 0, 0.45, Vector3.ZERO, 0.02)
		_kasten(b, Vector3(0, 0.62, z), Vector3(0.155, 0.045, 0.155), copper, 0, 0.6, Vector3.ZERO, 0.012)
		b.lathe_at(Vector3(0, 1.0, z), [Vector2(0.09, 0.0), Vector2(0.095, 0.03), Vector2(0.05, 0.06), Vector2(0.075, 0.12), Vector2(0.03, 0.22), Vector2(0.0, 0.27)], 8, copper, 0, 0.65)
	for i in 12:
		var z := -1.375 + i * 0.25
		if absf(fposmod(z + 0.5, 1.0) - 0.5) < 0.01:
			continue
		# Gedrehte Stäbe
		_rohr(b, range(7).map(func(k: int) -> Vector3: return Vector3(0, 0.56 + k * 0.06, z)), 0.026, iron.lightened(0.08), 0, 0.5, 4, func(_u: float, _v: float) -> float: return 1.0)
		b.spike(Vector3(0, 0.98, z), Vector3(0, 1.13, z), 0.034, copper, 0, 0.6, 4)
	_kasten(b, Vector3(0, 0.95, 0), Vector3(0.05, 0.05, 3.0), iron, 0, 0.45, Vector3.ZERO, 0.008)
	# Schnörkel zwischen den Pfosten
	for m: float in [-0.5, 0.5]:
		for s: float in [-1.0, 1.0]:
			var way := []
			for k in 13:
				var a := k * 0.55
				way.append(Vector3(-0.035, 0.76, m + s * 0.11) + Vector3(0, sin(a), s * cos(a)) * (0.1 - 0.0065 * k))
			_rohr(b, way, 0.013, copper.darkened(0.1), 0, 0.6, 5)


## Schmaler Reif, sparsamer als b.ring.
func _reif(b: M, at: Vector3, r: float, thick: float, axis: Vector3, c: Color, skin: int, gloss := 0.0, segments := 12) -> void:
	var s := axis.cross(Vector3.RIGHT if absf(axis.x) < 0.9 else Vector3.FORWARD).normalized()
	var t := s.cross(axis.normalized())
	_rohr(b, range(segments + 1).map(func(i: int) -> Vector3: return at + (s * cos(TAU * i / segments) + t * sin(TAU * i / segments)) * r), thick, c, skin, gloss, 4)


## Fünfzackiger Stern mit gewölbten Flächen, Blick entlang x.
func _stern(b: M, at: Vector3, r: float, deep: float, c: Color, gloss: float) -> void:
	for i in 10:
		var p: Array[Vector3] = []
		for k: int in [i, i + 1]:
			var a := PI / 2.0 + TAU * k / 10.0
			var wide := r if k % 2 == 0 else r * 0.47
			p.append(Vector3(0, sin(a) * wide, cos(a) * wide))
		for side: float in [-1.0, 1.0]:
			var mid := at + Vector3(side * deep, 0, 0)
			var rim: Array[Vector3] = []
			for q in p:
				rim.append(at + Vector3(side * deep * 0.3, 0, 0) + q)
			var n := (rim[1] - rim[0]).cross(mid - rim[0]).normalized()
			_flaeche(b, [rim[0], rim[1], mid], n if n.x * side > 0.0 else -n, c.lightened(0.18) if i % 2 == 0 else c, 0, gloss)
		var out := Vector3(0, p[0].y + p[1].y, p[0].z + p[1].z).normalized()
		_flaeche(b, [at + p[0] + Vector3(-deep * 0.3, 0, 0), at + p[1] + Vector3(-deep * 0.3, 0, 0), at + p[1] + Vector3(deep * 0.3, 0, 0), at + p[0] + Vector3(deep * 0.3, 0, 0)], out, c.darkened(0.12), 0, gloss)


func m_barrier_star(b: M) -> void:
	var gold := Color("#e8c25a")
	var night := Color("#5b4fae")
	for i in 2:
		var z := -1.0 + i * 2.0
		b.lathe_at(Vector3(0, 0, z), [Vector2(0.24, 0), Vector2(0.25, 0.05), Vector2(0.19, 0.09), Vector2(0.13, 0.16), Vector2(0.075, 0.24), Vector2(0.06, 0.42), Vector2(0.085, 0.46), Vector2(0.06, 0.5), Vector2(0.055, 0.64), Vector2(0.09, 0.68), Vector2(0.03, 0.74), Vector2(0, 0.75)], 14, night, 0, 0.7)
		for y: float in [0.07, 0.46, 0.68]:
			_reif(b, Vector3(0, y, z), 0.225 if y < 0.1 else 0.085, 0.014, Vector3.UP, gold, 0, 0.85, 14)
		b.move(6, Vector3(0, 0.7, z), 1.1, 0.07, i * 1.7)
		_stern(b, Vector3(0, 1.0, z), 0.3, 0.1, Color("#ffd85a"), -1.0)
		_reif(b, Vector3(0, 1.0, z), 0.36, 0.014, Vector3.RIGHT, gold, 0, 0.85, 22)
		b.move(0)
	# Leuchtröhren in goldenen Schellen, dazwischen eine Kette kleiner Sterne
	for rail: Array in [[0.57, Color("#ff9ae0")], [0.34, Color("#7aeaff")]]:
		_rohr(b, [Vector3(-0.1, rail[0], -2.02), Vector3(-0.1, rail[0], 2.02)], 0.045, rail[1], 0, -1.0, 8)
		for z: float in [-1.0, 1.0]:
			_rohr(b, [Vector3(-0.1, rail[0], z - 0.06), Vector3(-0.1, rail[0], z + 0.06)], 0.062, gold, 0, 0.85, 10)
			b.rod(Vector3(-0.1, rail[0], z), Vector3(0, rail[0], z), 0.025, 0.025, gold, 0, 0.85, 6)
	for i in 8:
		var z := -1.75 + i * 0.5
		if absf(absf(z) - 1.0) < 0.2:
			continue
		b.move(13, Vector3.ZERO, 1.6, 0.0, i * 0.8)
		_stern(b, Vector3(-0.1, 0.455, z), 0.075, 0.03, [Color("#fff2b0"), Color("#d8c8ff")][i % 2], -1.0)
	b.move(0)


func m_barrier_leuchtstein(b: M) -> void:
	_brocken(b, 6, 3.0, Color("#6f7fae"), 1, 0.1, 0.26, 7)
	for i in 5:   # Schneehauben
		b.blob(Vector3(0.03 * sin(i * 2.0), 0.24 + 0.03 * sin(i * 3.1), -1.22 + i * 0.6), Vector3(0.17, 0.07, 0.27), Color("#f2f7fd"), 5, 0.0, 0.25, i, 0.6)
	var tones: Array[Color] = [Color("#9affdc"), Color("#a8b4ff"), Color("#ffa8f0"), Color("#8ae6ff"), Color("#c8a8ff")]
	for i in 13:
		var z := -1.38 + i * 0.23
		var tall := 0.3 + 0.62 * absf(sin(i * 1.83 + 0.9))
		var x := 0.09 * sin(i * 3.1)
		_kristall(b, Vector3(x, 0.1, z), Vector3(x * 2.2, 0.16 + tall, z + 0.12 * sin(i * 2.3)), 0.055 + 0.055 * tall, tones[i % 5], -1.0 if i % 3 != 2 else 0.9, i + 3)
	for i in 5:
		b.move(11, Vector3(0, 0.4, -1.2 + i * 0.6), 0.35, 0.8, i * 0.21)
		b.blob(Vector3(0.08 * sin(i * 2.0), 0.45, -1.2 + i * 0.6), Vector3.ONE * 0.018, tones[i], 0, -1.0, 0.0, 0, 0.3)
	b.move(0)


func m_barrier_energie(b: M) -> void:
	var hull := Color("#3a3f86")
	var steel := Color("#cdd3ea")
	for i in 2:
		var z := -0.8 + i * 1.6
		b.lathe_at(Vector3(0, 0, z), [Vector2(0.24, 0), Vector2(0.25, 0.06), Vector2(0.2, 0.12), Vector2(0.12, 0.15), Vector2(0, 0.15)], 14, steel, 0, 0.7)
		b.lathe_at(Vector3(0, 0.13, z), [Vector2(0.1, 0), Vector2(0.1, 0.16), Vector2(0.075, 0.19), Vector2(0.075, 0.42), Vector2(0.1, 0.45), Vector2(0.1, 0.66), Vector2(0.13, 0.7), Vector2(0.13, 0.76), Vector2(0.05, 0.79), Vector2(0, 0.79)], 12, hull, 0, 0.6)
		for y: float in [0.34, 0.41, 0.48]:   # Spulen
			_reif(b, Vector3(0, y, z), 0.1, 0.022, Vector3.UP, Color("#e08a4a"), 0, 0.8, 14)
		_reif(b, Vector3(0, 0.86, z), 0.135, 0.016, Vector3.UP, Color("#6af0ff"), 0, -1.0, 16)
		for k in 6:
			var a := TAU * k / 6.0
			_stift(b, Vector3(cos(a) * 0.19, 0.11, z + sin(a) * 0.19), Vector3.UP, 0.02, 0.02, Color("#8f97bd"), 0, 0.8)
		for k in 3:   # Greifer um die Kugel
			var a := TAU * k / 3.0 + 0.5
			var d := Vector3(cos(a), 0, sin(a))
			var foot := Vector3(0, 0.88, z)
			_rohr(b, [foot + d * 0.1, foot + d * 0.17 + Vector3.UP * 0.07, foot + d * 0.17 + Vector3.UP * 0.17, foot + d * 0.1 + Vector3.UP * 0.25], 0.018, steel, 0, 0.8, 6)
		b.move(10, Vector3(0, 1.04, z), 2.2, 0.07, i * 1.5)
		b.blob(Vector3(0, 1.04, z), Vector3.ONE * 0.12, Color("#ff8af0"), 0, -1.0, 0.0, 0, 0.8)
		b.move(0)
	# Drei Strahlen aus je zwei umeinander laufenden Fäden, an den Enden nahtlos
	for k in 3:
		var y: float = [0.32, 0.55, 0.78][k]
		var tone: Color = [Color("#6af0ff"), Color("#c58aff"), Color("#6af0ff")][k]
		for part in 2:
			var way := range(25).map(func(i: int) -> Vector3:
				var a := TAU * i / 6.0 + part * PI
				return Vector3(-0.05 + 0.045 * cos(a), y + 0.045 * sin(a) + 0.03 * sin(TAU * i / 24.0), -1.61 + 3.22 * i / 24.0))
			_rohr(b, way, 0.016 if part else 0.026, tone if part == 0 else tone.lightened(0.45), 0, -1.0, 4)


func m_barrier_mine(b: M) -> void:
	var wood := Color("#7d5836")
	var iron := Color("#565a6a")
	for i in 2:
		var z := -0.95 + i * 1.9
		_stamm(b, Vector3(0.06, -0.08, z), Vector3(0.06, 1.0, z), 0.125, 0.115, wood.darkened(0.18), wood.lightened(0.2), 3 + i, 8, 11)
		for y: float in [0.94, 0.12]:
			_reif(b, Vector3(0.06, y, z), 0.125, 0.018, Vector3.UP, iron, 0, 0.6, 14)
		_rohr(b, [Vector3(0.12, 0.7, z), Vector3(0.42, 0.0, z)], 0.055, wood.darkened(0.1), 2, 0.0, 7)
	# Bohlen mit Fugen, Kerben und Nägeln
	for row in 3:
		var y: float = [0.24, 0.5, 0.76][row]
		var split: float = [0.25, -0.35, 0.1][row]
		for part in 2:
			var from := -1.5 if part == 0 else split + 0.012
			var to := split - 0.012 if part == 0 else 1.5
			var tone := wood.lightened(0.06 * sin(row * 2.0 + part * 3.0))
			_kasten(b, Vector3(-0.1, y + 0.012 * sin(row * 3.0 + part), (from + to) / 2.0), Vector3(0.075, 0.21, to - from), tone, 2, 0.0, Vector3(0.012 * sin(row * 5.0 + part * 2.0), 0, 0), 0.016)
		for z: float in [-0.95, 0.95]:
			for d: float in [-0.055, 0.055]:
				_stift(b, Vector3(-0.138, y + d, z + d * 0.5), Vector3.LEFT, 0.018, 0.012, iron, 0, 0.7)
	# Grubenlampe
	b.rod(Vector3(-0.02, 0.98, -0.95), Vector3(-0.2, 1.02, -0.95), 0.014, 0.014, iron, 0, 0.6, 5)
	b.move(6, Vector3(-0.2, 1.02, -0.95), 1.6, 0.14)
	_reif(b, Vector3(-0.2, 0.96, -0.95), 0.045, 0.008, Vector3.BACK, iron, 0, 0.6, 10)
	b.lathe_at(Vector3(-0.2, 0.66, -0.95), [Vector2(0.075, 0), Vector2(0.08, 0.04), Vector2(0.055, 0.06), Vector2(0, 0.06)], 10, Color("#c9963c"), 0, 0.8)
	b.blob(Vector3(-0.2, 0.79, -0.95), Vector3(0.05, 0.075, 0.05), Color("#ffd27a"), 0, -1.0, 0.0, 0, 0.45)
	b.lathe_at(Vector3(-0.2, 0.86, -0.95), [Vector2(0.085, 0), Vector2(0.07, 0.03), Vector2(0.03, 0.06), Vector2(0, 0.065)], 10, Color("#c9963c"), 0, 0.8)
	for k in 4:
		var a := TAU * k / 4.0 + 0.4
		b.rod(Vector3(-0.2 + cos(a) * 0.066, 0.7, -0.95 + sin(a) * 0.066), Vector3(-0.2 + cos(a) * 0.066, 0.87, -0.95 + sin(a) * 0.066), 0.007, 0.007, iron, 0, 0.6, 4)
	b.move(0)
	# Schiene am Fuß, Schwellen, Gold und Geröll
	for x: float in [-0.34, -0.2]:
		_zug(b, [Vector2(x - 0.03, 0.0), Vector2(x + 0.03, 0.0), Vector2(x + 0.012, 0.03), Vector2(x + 0.022, 0.075), Vector2(x - 0.022, 0.075), Vector2(x - 0.012, 0.03)], -1.5, 1.5, iron.lightened(0.15), 0, 0.7)
	for i in 5:
		_kasten(b, Vector3(-0.27, -0.005, -1.2 + i * 0.6), Vector3(0.3, 0.05, 0.12), wood.darkened(0.25), 2, 0.0, Vector3(0, 0.04 * sin(i * 3.0), 0), 0.012)
	for i in 7:
		var gold := i % 2 == 0
		b.blob(Vector3(0.18 + 0.08 * sin(i * 2.0), 0.05, -1.3 + i * 0.43), Vector3(0.1, 0.08, 0.11), Color("#f0b83a") if gold else Color("#6a5c58"), 0 if gold else 1, 0.8 if gold else 0.0, 0.4, i, 0.4)


func m_barrier_basar(b: M) -> void:
	var wood := Color("#6e4a2c")
	var brass := Color("#d8a548")
	for z: float in [-1.42, 1.42]:
		b.lathe_at(Vector3(0, 0, z), [Vector2(0.11, 0), Vector2(0.115, 0.05), Vector2(0.06, 0.1), Vector2(0.05, 0.3), Vector2(0.065, 0.34), Vector2(0.05, 0.38), Vector2(0.045, 0.85), Vector2(0.065, 0.89), Vector2(0.04, 0.95), Vector2(0, 0.96)], 10, wood, 2, 0.2)
		b.blob(Vector3(0, 1.03, z), Vector3(0.075, 0.085, 0.075), brass, 0, 0.85, 0.0, 0, 0.6)
		b.spike(Vector3(0, 1.09, z), Vector3(0, 1.2, z), 0.025, brass, 0, 0.85, 7)
		for y: float in [0.34, 0.89]:
			_reif(b, Vector3(0, y, z), 0.062, 0.012, Vector3.UP, brass, 0, 0.85, 12)
	var hang := func(z: float) -> float: return 0.86 - 0.1 * (1.0 - pow(z / 1.42, 2.0))
	_rohr(b, range(15).map(func(i: int) -> Vector3: return Vector3(-0.02, hang.call(-1.42 + 2.84 * i / 14.0), -1.42 + 2.84 * i / 14.0)), 0.02, Color("#d2b47a"), 13, 0.0, 6)
	# Gewebte Bahn in Falten: Streifen, Borte und Rauten
	var stripes: Array[Color] = [Color("#b02e34"), Color("#efe2c6"), Color("#1f6f86"), Color("#efe2c6"), Color("#d98a2c"), Color("#efe2c6")]
	var gold := Color("#e6bf62")
	var cloth := func(side: float) -> void:
		b.grid(12 if side > 0.0 else 3, 56 if side > 0.0 else 28, func(u: float, v: float) -> Vector3:
			var z := lerpf(-1.36, 1.36, u)
			return Vector3(-0.02 + 0.035 * sin(u * 34.0) * (0.35 + 0.65 * v) + side * 0.004, lerpf(hang.call(z) - 0.01, 0.13 + 0.012 * sin(u * 34.0 + 1.0), v), z), Color.WHITE, 13, 0.0, func(u: float, v: float) -> Color:
				var col := roundi(u * 56)
				var row := roundi(v * 12)
				if side < 0.0: return gold if row in [0, 12] else stripes[(mini(col, 55) / 5) % 6]
				if row <= 1 or row >= 11: return gold
				if row == 2 or row == 10: return Color("#7c2430") if col % 2 == 0 else gold
				var tone := stripes[(col / 5) % 6]
				var d := absi(col % 10 - 7) + absi(row - 6)
				return gold if d == 2 else (Color("#7c2430") if d < 2 else tone))
	b.move(6, Vector3(0, 0.85, 0), 0.9, 0.035)
	cloth.call(1.0)
	b.inside = true
	cloth.call(-1.0)
	b.inside = false
	for i in 16:   # Troddeln
		var z := -1.32 + i * 0.176
		var x := -0.02 + 0.035 * sin((z + 1.36) / 2.72 * 34.0)
		b.rod(Vector3(x, 0.14, z), Vector3(x, 0.04, z), 0.012, 0.024, gold if i % 2 == 0 else Color("#b02e34"), 13, 0.0, 4)
	b.move(0)
	# Tonkrug und Gewürzsäcke dahinter
	b.lathe_at(Vector3(0.3, 0, 0.85), [Vector2(0.09, 0), Vector2(0.17, 0.14), Vector2(0.18, 0.24), Vector2(0.1, 0.38), Vector2(0.075, 0.43), Vector2(0.11, 0.47), Vector2(0.08, 0.46), Vector2(0, 0.4)], 14, Color("#b8683c"), 1, 0.15)
	_reif(b, Vector3(0.3, 0.25, 0.85), 0.18, 0.012, Vector3.UP, Color("#efe2c6"), 1, 0.0, 14)
	for i in 2:
		var at := Vector3(0.32, 0.14, -0.7 + i * 0.42)
		b.blob(at, Vector3(0.18, 0.17, 0.18), Color("#c8ab7a"), 13, 0.0, 0.12, i, 0.7)
		_reif(b, at + Vector3.UP * 0.13, 0.12, 0.03, Vector3.UP, Color("#b4966a"), 13, 0.0, 12)
		b.blob(at + Vector3.UP * 0.14, Vector3(0.115, 0.075, 0.115), [Color("#e0861e"), Color("#a82c1c")][i], 4, 0.0, 0.08, i, 0.5)


func m_barrier_basalt(b: M) -> void:
	# Sechseckige Säulen in zwei Reihen, in den Fugen glüht Lava
	var stone := Color("#3f3a4c")
	for row in 2:
		for i in 7 - row:
			var z := -0.96 + i * 0.32 + row * 0.16
			var x := -0.13 + row * 0.27
			var tall := 0.62 + 0.34 * absf(sin(i * 2.3 + row * 1.1 + 0.5)) + row * 0.16
			var tone := stone.lightened(0.07 * sin(i * 3.0 + row)).lerp(Color("#5a4a5e"), 0.2 * (i % 2))
			var spots: Array[Vector3] = []
			for k in 6:
				var a := TAU * k / 6.0 + PI / 6.0
				spots.append(Vector3(cos(a) * 0.172, 0, sin(a) * 0.172))
			var tilt := Vector3(0.03 * sin(i * 4.0), 0, 0.03 * cos(i * 3.0))
			for k in 6:
				var p := spots[k]
				var q := spots[(k + 1) % 6]
				var n := (p + q).normalized()
				var foot := Vector3(x, -0.06, z)
				var before := 0.0
				for part in 3:   # Querrisse
					var high: float = tall * [0.36, 0.7, 1.0][part]
					var wide: float = 1.0 - 0.05 * part
					var up := foot + Vector3.UP * high + tilt * high
					var low := foot + Vector3.UP * before + tilt * before
					_flaeche(b, [low + p * wide, low + q * wide, up + q * wide, up + p * wide], n, tone.darkened(0.05 * part * (k % 2)), 1, 0.12)
					before = high
				var top := foot + Vector3.UP * tall + tilt * tall
				_flaeche(b, [top + p * 0.975, top + q * 0.975, top + q * 0.8 + Vector3.UP * 0.03, top + p * 0.8 + Vector3.UP * 0.03], (n + Vector3.UP).normalized(), tone.lightened(0.18), 1, 0.12)
				_flaeche(b, [top + p * 0.8 + Vector3.UP * 0.03, top + q * 0.8 + Vector3.UP * 0.03, top + Vector3.UP * 0.02], Vector3.UP, tone.lightened(0.1), 1, 0.12)
	# Glutadern vor den Fugen
	for i in 6:
		var z := -0.8 + i * 0.32
		var high := 0.32 + 0.2 * absf(sin(i * 1.7))
		_rohr(b, range(6).map(func(k: int) -> Vector3: return Vector3(-0.215 + 0.012 * sin(k * 2.0 + i), 0.02 + high * k / 5.0, z + 0.014 * sin(k * 2.6 + i))), 0.028, Color("#ff7a1c"), 0, -1.0, 5, func(_u: float, v: float) -> float: return 1.0 - 0.75 * v)
	for i in 6:
		b.blob(Vector3(-0.33, 0.0, -0.9 + i * 0.36), Vector3(0.12, 0.06 + 0.02 * (i % 3), 0.17), Color("#ff8a24") if i % 3 == 1 else stone.darkened(0.15), 0 if i % 3 == 1 else 1, -1.0 if i % 3 == 1 else 0.1, 0.35, i, 0.4)
	for i in 3:
		b.move(11, Vector3(-0.25, 0.3, -0.6 + i * 0.6), 0.55, 0.9, i * 0.33)
		b.blob(Vector3(-0.25, 0.3, -0.6 + i * 0.6), Vector3.ONE * 0.016, Color("#ffb04a"), 0, -1.0, 0.0, 0, 0.3)
	b.move(0)


func m_barrier_friedhof(b: M) -> void:
	var stone := Color("#6d6890")
	var iron := Color("#2c2c3c")
	for i in 4:   # Sockel aus Quadern, darauf Deckplatten
		_kasten(b, Vector3(0.012 * sin(i * 3.0), 0.12, -1.125 + i * 0.75), Vector3(0.34, 0.28, 0.735), stone.lightened(0.06 * sin(i * 2.3)), 1, 0.05, Vector3.ZERO, 0.03)
	for i in 3:
		_kasten(b, Vector3(0, 0.295, -1.0 + i), Vector3(0.42, 0.085, 0.985), stone.lightened(0.14 + 0.04 * (i % 2)), 1, 0.08, Vector3.ZERO, 0.02)
	for i in 3:   # Pfeiler
		_kasten(b, Vector3(0, 0.45 + i * 0.235, -1.26), Vector3(0.36 - 0.015 * (i % 2), 0.225, 0.36 - 0.015 * (i % 2)), stone.lightened(0.05 * (i % 2)), 1, 0.05, Vector3(0, 0.02 * sin(i * 4.0), 0), 0.03)
	_kasten(b, Vector3(0, 1.055, -1.26), Vector3(0.46, 0.08, 0.46), stone.lightened(0.16), 1, 0.08, Vector3.ZERO, 0.02)
	# Totenkopf mit leuchtenden Augen auf dem Pfeiler
	var bone := Color("#d8d2c4")
	b.blob(Vector3(0, 1.24, -1.26), Vector3(0.14, 0.125, 0.12), bone, 5, 0.1, 0.05, 2, 0.6)
	_kasten(b, Vector3(-0.09, 1.13, -1.26), Vector3(0.12, 0.08, 0.13), bone.darkened(0.06), 5, 0.1, Vector3.ZERO, 0.02)
	for z: float in [-0.055, 0.055]:
		b.blob(Vector3(-0.118, 1.225, -1.26 + z), Vector3(0.03, 0.044, 0.04), Color("#241c2c"), 5, 0.0, 0.0, 0, 0.35)
		b.blob(Vector3(-0.142, 1.225, -1.26 + z), Vector3(0.012, 0.018, 0.018), Color("#7aff8a"), 0, -1.0, 0.0, 0, 0.3)
	for k in 3:
		_kasten(b, Vector3(-0.152, 1.12, -1.3 + k * 0.04), Vector3(0.006, 0.05, 0.006), Color("#4a4450"), 5, 0.0, Vector3.ZERO, 0.0)
	# Schmiedeeisen: Stäbe mit Lanzenspitzen, dazwischen Ringe
	for y: float in [0.46, 0.98]:
		_kasten(b, Vector3(0, y, 0.22), Vector3(0.035, 0.05, 2.58), iron, 0, 0.45, Vector3.ZERO, 0.008)
	for i in 9:
		var z := -0.92 + i * 0.29
		var top := 1.12 + 0.06 * (i % 2)
		b.rod(Vector3(0, 0.33, z), Vector3(0, top, z), 0.017, 0.017, iron, 0, 0.45, 6)
		b.lathe_at(Vector3(0, top - 0.02, z), [Vector2(0.018, 0), Vector2(0.034, 0.025), Vector2(0.018, 0.05), Vector2(0.044, 0.09), Vector2(0.0, 0.22)], 6, iron.lightened(0.12), 0, 0.6)
		if i < 8:
			_reif(b, Vector3(0, 0.88, z + 0.145), 0.082, 0.012, Vector3.RIGHT, iron.lightened(0.08), 0, 0.5, 10)
	for i in 10:   # Efeu
		var at := Vector3(-0.2, 0.36 + 0.16 * absf(sin(i * 1.9)), -1.12 + i * 0.1)
		_flaeche(b, [at, at + Vector3(-0.03, 0.05, 0.05), at + Vector3(-0.02, 0.12, 0), at + Vector3(-0.03, 0.05, -0.05)], Vector3.LEFT, Color("#4a7a4a").lightened(0.1 * sin(i * 2.0)), 3)


func m_barrier_sandstein(b: M) -> void:
	var sand := Color("#d6b67a")
	var paint: Array[Color] = [Color("#2f7f96"), Color("#b8482e"), Color("#a87a2a")]
	var cuts := [[0.0, 0.92, 1.72, 2.6], [0.0, 0.62, 1.42, 2.1, 2.6]]
	for row in 2:
		for i in cuts[row].size() - 1:
			var from: float = cuts[row][i] - 1.3
			var to: float = cuts[row][i + 1] - 1.3
			_kasten(b, Vector3(0.014 * sin(i * 3.0 + row * 2.0), 0.21 + row * 0.42, (from + to) / 2.0), Vector3(0.36, 0.41, to - from - 0.012), sand.lightened(0.06 * sin(i * 2.7 + row)), 1, 0.0, Vector3(0, 0.012 * sin(i * 5.0), 0), 0.035)
	for i in 2:
		_kasten(b, Vector3(0, 0.885, -0.65 + i * 1.3), Vector3(0.46, 0.1, 1.285), sand.lightened(0.16), 1, 0.05, Vector3.ZERO, 0.025)
	var x := -0.19
	# Bemaltes Schriftband: Auge, Anch, Wasser, Sonne, Feder
	for y: float in [0.45, 0.81]:
		_kasten(b, Vector3(x - 0.005, y, 0), Vector3(0.012, 0.022, 2.58), paint[0], 5, 0.1, Vector3.ZERO, 0.0)
	var eye := Vector3(x, 0.64, -1.02)
	_rohr(b, range(9).map(func(i: int) -> Vector3: return eye + Vector3(0, 0.07 * sin(PI * i / 8.0), -0.15 + 0.3 * i / 8.0)), 0.014, paint[0], 5, 0.1, 5)
	_rohr(b, range(9).map(func(i: int) -> Vector3: return eye + Vector3(0, -0.045 * sin(PI * i / 8.0), -0.15 + 0.3 * i / 8.0)), 0.014, paint[0], 5, 0.1, 5)
	b.blob(eye, Vector3(0.02, 0.045, 0.045), Color("#2a2430"), 5, 0.4, 0.0, 0, 0.4)
	_rohr(b, [eye + Vector3(0, -0.05, 0.02), eye + Vector3(0, -0.1, 0.06), eye + Vector3(0, -0.12, 0.12), eye + Vector3(0, -0.09, 0.14)], 0.012, paint[0], 5, 0.1, 5)
	var ankh := Vector3(x, 0.6, -0.58)
	_rohr(b, range(11).map(func(i: int) -> Vector3: return ankh + Vector3(0, 0.03 + 0.055 * (1.0 - cos(TAU * i / 10.0)), 0.05 * sin(TAU * i / 10.0))), 0.016, Color("#e0a83a"), 0, 0.7, 5)
	_rohr(b, [ankh + Vector3(0, 0.03, 0), ankh + Vector3(0, -0.12, 0)], 0.018, Color("#e0a83a"), 0, 0.7, 5)
	_rohr(b, [ankh + Vector3(0, 0.02, -0.08), ankh + Vector3(0, 0.02, 0.08)], 0.016, Color("#e0a83a"), 0, 0.7, 5)
	for k in 3:
		_rohr(b, range(9).map(func(i: int) -> Vector3: return Vector3(x, 0.56 + k * 0.07 + 0.018 * (1 if i % 2 else -1), -0.32 + i * 0.05)), 0.012, paint[0], 5, 0.1, 4)
	var sun := Vector3(x, 0.63, 0.42)
	_scheibe(b, sun + Vector3(-0.012, 0, 0), Vector3.LEFT, 0.08, Color("#e0a83a"), Color("#b8482e"), 0, 0.6, 14)
	for s: float in [-1.0, 1.0]:
		for k in 3:
			_rohr(b, [sun + Vector3(0, 0.05 - k * 0.045, s * 0.09), sun + Vector3(0, 0.075 - k * 0.06, s * (0.27 - k * 0.05))], 0.015, paint[k % 3], 5, 0.1, 5, func(_u: float, v: float) -> float: return 1.0 - 0.6 * v)
	var bird := Vector3(x, 0.62, 1.0)
	_rohr(b, [bird + Vector3(0, 0.12, -0.12), bird + Vector3(0, 0.1, -0.04), bird + Vector3(0, 0.02, 0.0), bird + Vector3(0, -0.03, 0.08), bird + Vector3(0, -0.05, 0.18)], 0.034, paint[1], 5, 0.1, 6, func(_u: float, v: float) -> float: return 0.35 + 1.2 * sin(PI * minf(v + 0.08, 1.0)))
	for z: float in [-0.01, 0.05]:
		_rohr(b, [bird + Vector3(0, -0.04, z), bird + Vector3(0, -0.13, z)], 0.01, paint[2], 5, 0.1, 4)
	for i in 5:   # verwehter Sand
		b.blob(Vector3(-0.2, -0.01, -1.05 + i * 0.52), Vector3(0.17, 0.05 + 0.02 * (i % 2), 0.32), Color("#e6cc94"), 4, 0.0, 0.2, i, 0.5)


## Runder Keks mit Blick zur Fahrbahn.
func _keks(b: M, at: Vector3, r: float, thick: float, c: Color, seed_: int, cream := false) -> void:
	var before := b.place
	b.place = before * Transform3D(Basis(Vector3.BACK, PI / 2.0), at)
	var rim := func(u: float, v: float) -> Color: return c.darkened(0.16 * (1.0 - absf(v * 2.0 - 1.0))).lightened(0.05 * sin(v * 23.0))
	if cream:
		for y: float in [-1.0, 1.0]:
			b.lathe_at(Vector3(0, y * thick * 0.62 - thick * 0.3, 0), [Vector2(0, 0), Vector2(r * 0.95, 0), Vector2(r, thick * 0.14), Vector2(r, thick * 0.46), Vector2(r * 0.95, thick * 0.6), Vector2(r * 0.7, thick * 0.56), Vector2(r * 0.66, thick * 0.62), Vector2(0, thick * 0.6)], 18, c, 5, 0.05)
		b.lathe_at(Vector3(0, -thick * 0.34, 0), [Vector2(r * 0.9, 0), Vector2(r * 0.96, thick * 0.34), Vector2(r * 0.9, thick * 0.68)], 22, Color("#fbf3e4"), 5, 0.1)
		for i in 12:   # geprägter Rand
			var a := TAU * i / 12.0
			b.blob(Vector3(cos(a) * r * 0.84, thick * 0.92, sin(a) * r * 0.84), Vector3(0.028, 0.014, 0.028), c.lightened(0.12), 5, 0.05, 0.0, 0, 0.25)
	else:
		b.grid(9, 22, func(u: float, v: float) -> Vector3:
			var a := TAU * u
			var wide := sin(PI * v)
			var out := r * pow(maxf(wide, 0.0), 0.35) * (1.0 + 0.03 * sin(a * 3.0 + seed_) + 0.018 * sin(a * 7.0 + seed_ * 2.0))
			return Vector3(cos(a) * out, -cos(PI * v) * thick * (0.62 + 0.38 * wide) + 0.02 * wide * sin(a * 5.0 + v * 20.0 + seed_), sin(a) * out), c, 4, 0.0, rim)
		for i in 9:   # Schokostücke
			var a := i * 2.4 + seed_
			var d := r * (0.18 + 0.62 * sqrt((i + 0.5) / 9.0))
			_kasten(b, Vector3(cos(a) * d, thick * 0.93, sin(a) * d), Vector3(0.075, 0.05, 0.065), Color("#4a2a1c"), 5, 0.4, Vector3(0.4 * sin(i * 3.0), i * 1.3, 0.3 * cos(i * 2.0)), 0.014)
	b.place = before


func m_barrier_keks(b: M) -> void:
	_keks(b, Vector3(0, 0.43, -0.87), 0.44, 0.1, Color("#d9a05a"), 1)
	_keks(b, Vector3(0, 0.43, 0.87), 0.43, 0.12, Color("#4a3230"), 4, true)
	# Brownie mit Zuckerguss, Nasen und Streuseln
	_kasten(b, Vector3(0, 0.38, 0), Vector3(0.24, 0.78, 0.84), Color("#5c3826"), 4, 0.05, Vector3.ZERO, 0.05)
	_kasten(b, Vector3(0, 0.8, 0), Vector3(0.29, 0.1, 0.89), Color("#ffa9cf"), 5, 0.5, Vector3.ZERO, 0.045)
	for i in 6:
		var long := 0.1 + 0.13 * absf(sin(i * 2.3 + 1.0))
		b.blob(Vector3(-0.125, 0.78 - long * 0.5, -0.36 + i * 0.144), Vector3(0.035, long * 0.75, 0.06), Color("#ffa9cf"), 5, 0.5, 0.0, 0, 0.35)
	for i in 14:
		var tone: Color = [Color("#6ad0f0"), Color("#ffe45a"), Color("#ff5a7a"), Color("#8ae08a")][i % 4]
		var at := Vector3(0.1 * sin(i * 2.7), 0.855, -0.38 + i * 0.058)
		var way := Vector3(sin(i * 1.7), 0, cos(i * 1.7)) * 0.03
		_rohr(b, [at - way, at + way], 0.013, tone, 0, 0.5, 4)
	for i in 6:   # Walnüsse
		b.blob(Vector3(-0.125, 0.15 + 0.2 * (i % 2) + 0.06 * sin(i * 2.0), -0.32 + i * 0.13), Vector3(0.02, 0.04, 0.05), Color("#d8a868"), 4, 0.0, 0.25, i, 0.4)
	for i in 6:   # Krümel
		b.blob(Vector3(-0.22 + 0.05 * sin(i * 3.0), 0.02, -1.1 + i * 0.44), Vector3.ONE * (0.03 + 0.015 * (i % 3)), Color("#c98f4c"), 4, 0.0, 0.3, i, 0.3)


## Knochen mit zwei Gelenkköpfen an jedem Ende.
func _knochen(b: M, from: Vector3, to: Vector3, r: float, c: Color, side: Vector3) -> void:
	_rohr(b, range(9).map(func(i: int) -> Vector3: return from.lerp(to, i / 8.0) + side.cross((to - from).normalized()) * r * 0.5 * sin(PI * i / 8.0)), r, c, 5, 0.15, 10, func(u: float, v: float) -> float: return 0.78 + 1.1 * pow(absf(v * 2.0 - 1.0), 5.0) + 0.05 * sin(u * 19.0), func(u: float, v: float) -> Color: return c.darkened(0.2 * pow(absf(v * 2.0 - 1.0), 4.0) + 0.05 * absf(sin(u * 14.0))))
	for at: Vector3 in [from, to]:
		var out := (at - (from + to) * 0.5).normalized()
		for s: float in [-1.0, 1.0]:
			b.blob(at + side * s * r * 0.95 + out * r * 0.35, Vector3.ONE * r * 1.35, c.lightened(0.05), 5, 0.15, 0.08, int(s) + 3, 0.45)


func m_barrier_knochen(b: M) -> void:
	var bone := Color("#e2d6b8")
	for i in 2:
		var z := -0.72 + i * 1.44
		_rohr(b, [Vector3(0.05, -0.05, z), Vector3(0.03, 0.4, z + 0.02), Vector3(0.05, 0.85, z), Vector3(0.0, 1.12, z - 0.03)], 0.095, bone.darkened(0.2), 5, 0.1, 9, func(_u: float, v: float) -> float: return 1.1 - 0.95 * v * v)
		for k in 2:
			_wickel(b, Vector3(0.02, 0.71 + k * 0.06, z), 0.115, 0.026, Vector3(0.4 * k - 0.2, 1, 0.3).normalized(), Color("#9a7848"))
		b.blob(Vector3(0.05, -0.02, z), Vector3(0.22, 0.1, 0.24), Color("#8a7258"), 1, 0.0, 0.35, i, 0.5)
	_knochen(b, Vector3(-0.1, 0.74, -1.27), Vector3(-0.1, 0.74, 1.27), 0.085, bone, Vector3.UP)
	_knochen(b, Vector3(-0.06, 0.36, -1.24), Vector3(-0.08, 0.44, 1.24), 0.055, bone.darkened(0.06), Vector3.UP)
	# Schädel eines kleinen Dreihorns
	var h := Vector3(-0.2, 0.42, 0)
	b.blob(h + Vector3(0.1, 0.06, 0), Vector3(0.05, 0.27, 0.3), bone.darkened(0.12), 5, 0.1, 0.06, 5, 0.6)
	for k in 7:
		var a := PI * k / 6.0
		b.spike(h + Vector3(0.1, 0.06 + sin(a) * 0.24, cos(a) * 0.27), h + Vector3(0.09, 0.06 + sin(a) * 0.36, cos(a) * 0.4), 0.045, bone.lightened(0.05), 5, 0.1, 6)
	b.blob(h, Vector3(0.16, 0.15, 0.15), bone, 5, 0.15, 0.05, 6, 0.6)
	b.blob(h + Vector3(-0.13, -0.09, 0), Vector3(0.12, 0.085, 0.09), bone.lightened(0.04), 5, 0.15, 0.05, 7, 0.5)
	b.spike(h + Vector3(-0.2, -0.08, 0), h + Vector3(-0.27, -0.17, 0), 0.05, bone.darkened(0.3), 5, 0.3, 7)
	b.spike(h + Vector3(-0.15, -0.02, 0), h + Vector3(-0.22, 0.13, 0), 0.032, bone.lightened(0.1), 5, 0.3, 8)
	for s: float in [-1.0, 1.0]:
		_rohr(b, [h + Vector3(-0.07, 0.11, s * 0.08), h + Vector3(-0.15, 0.22, s * 0.11), h + Vector3(-0.27, 0.28, s * 0.13)], 0.036, bone.lightened(0.1), 5, 0.3, 8, func(_u: float, v: float) -> float: return 1.0 - 0.93 * v)
		b.blob(h + Vector3(-0.105, 0.015, s * 0.115), Vector3(0.038, 0.042, 0.026), Color("#2c2320"), 5, 0.0, 0.0, 0, 0.45)
		b.blob(h + Vector3(-0.225, -0.05, s * 0.04), Vector3(0.018, 0.018, 0.012), Color("#2c2320"), 5, 0.0, 0.0, 0, 0.3)


func m_barrier_candy(b: M) -> void:
	var red := Color("#e8304a")
	var white := Color("#fff6f0")
	# Zuckerstange: Streifen folgen der Drehung
	for k in 8:
		var c := red if k % 2 == 0 else white
		b.grid(26, 2, func(u: float, v: float) -> Vector3:
			var a := TAU * ((k + u) / 8.0 + v * 2.0)
			return Vector3(-0.02 + sin(a) * 0.135, 0.74 + cos(a) * 0.135, lerpf(-1.31, 1.31, v)), c, 0, 0.75)
	# Zwei Geleebonbons mit Zuckerkörnern tragen sie
	for i in 2:
		var z := -0.65 + i * 1.3
		var tone: Color = [Color("#4ab8f0"), Color("#ffc83a")][i]
		b.lathe_at(Vector3(0, 0, z), [Vector2(0.3, 0), Vector2(0.325, 0.05), Vector2(0.31, 0.2), Vector2(0.26, 0.42), Vector2(0.18, 0.57), Vector2(0.09, 0.625), Vector2(0, 0.635)], 20, tone, 0, 0.35)
		for k in 34:
			var a := k * 2.39996
			var y := 0.04 + 0.5 * (k + 0.5) / 34.0
			var wide := lerpf(0.325, 0.2, pow(y / 0.55, 1.8))
			var at := Vector3(cos(a) * wide, y, z + sin(a) * wide)
			b.spike(at, at + Vector3(cos(a), 0.3, sin(a)) * 0.022, 0.016, tone.lightened(0.65), 0, 0.6, 3)
	# Lolli mit Wirbel
	b.rod(Vector3(0.02, 0, 0), Vector3(-0.04, 0.36, 0), 0.02, 0.02, white, 5, 0.3, 7)
	b.lathe_at(Vector3(0, 0, 0), [Vector2(0.1, -0.02), Vector2(0.05, 0.05), Vector2(0, 0.06)], 9, Color("#ffd0e4"), 5, 0.3)
	b.blob(Vector3(-0.05, 0.44, 0), Vector3(0.05, 0.19, 0.19), white, 0, 0.8, 0.0, 0, 0.9)
	for arm in 3:
		_rohr(b, range(11).map(func(i: int) -> Vector3:
			var a := TAU * (arm / 3.0 + i / 13.0)
			var d := 0.018 * i
			return Vector3(-0.05 - 0.05 * sqrt(maxf(0.0, 1.0 - d * d / 0.0361)), 0.44 + sin(a) * d, cos(a) * d)), 0.02, [red, Color("#ff8ac8"), Color("#8a5af0")][arm], 0, 0.8, 5)
	# Eingewickelte Bonbons
	for i in 2:
		var at := Vector3(-0.2, 0.09, -1.15 + i * 2.3)
		var tone: Color = [Color("#7ae08a"), Color("#c08aff")][i]
		b.blob(at, Vector3(0.09, 0.09, 0.11), tone, 0, 0.7, 0.0, 0, 0.7)
		_reif(b, at, 0.092, 0.012, Vector3.BACK, white, 0, 0.6, 10)
		for s: float in [-1.0, 1.0]:
			b.spike(at + Vector3(0, 0, s * 0.19), at + Vector3(0, 0, s * 0.08), 0.075, tone.lightened(0.25), 0, 0.7, 8)


func m_barrier_bambus(b: M) -> void:
	var cane := Color("#a3b14e")
	var old := Color("#c2b068")
	var stick := func(from: Vector3, to: Vector3, r: float, c: Color, nodes: int, seed_: int) -> void:
		var rows := nodes * 4
		_rohr(b, range(rows + 1).map(func(i: int) -> Vector3: return from.lerp(to, i / float(rows))), r, c, 0, 0.4, 7, func(_u: float, v: float) -> float: return [1.16, 0.97, 0.95, 0.97][roundi(v * rows + seed_ % 3) % 4], func(u: float, v: float) -> Color:
			return c.darkened(0.3) if roundi(v * rows + seed_ % 3) % 4 == 0 else c.lightened(0.08 * sin(u * 12.0 + seed_)).lerp(Color("#7f9a3c"), 0.35 * absf(sin(v * 5.0 + seed_))))
		for at: Vector3 in [from, to]:
			var out := (at - (from + to) * 0.5).normalized()
			_scheibe(b, at + out * 0.002, out, r * 0.93, c.lightened(0.35), Color("#4c4a24"), 2, 0.0, 7)
	for i in 3:
		var z := -1.0 + i
		stick.call(Vector3(0.05, -0.05, z), Vector3(0.05, 1.08 + 0.05 * (i % 2), z), 0.07, cane.darkened(0.06 * i), 4, i)
		for y: float in [0.3, 0.6, 0.9]:
			_wickel(b, Vector3(0.0, y, z), 0.108, 0.02, Vector3(0.0, 1.0, 0.9 if i % 2 == 0 else -0.9).normalized(), Color("#8a6a3e"))
	for i in 3:
		var y: float = [0.3, 0.6, 0.9][i]
		stick.call(Vector3(-0.06, y + 0.015 * sin(i * 2.0), -1.52), Vector3(-0.06, y - 0.015 * sin(i * 2.0), 1.52), 0.052, old if i == 1 else cane.lightened(0.08), 7, i + 4)
	for i in 3:   # junge Triebe mit Blättern
		var z := -0.55 + i * 0.62
		var foot := Vector3(0.12, 0, z)
		var top := foot + Vector3(0.04, 1.0 + 0.3 * (i % 2), 0.05)
		b.move(4, foot, 1.2, 0.05, i * 1.3)
		b.rod(foot, top, 0.022, 0.012, Color("#7fa03c"), 0, 0.3, 6)
		for k in 7:
			var at := foot.lerp(top, 0.4 + 0.1 * k)
			var a := k * 2.4 + i
			var out := Vector3(cos(a), -0.25, sin(a))
			var wide := out.cross(Vector3.UP).normalized() * 0.055
			var n := wide.cross(out).normalized()
			for up: float in [1.0, -1.0]:
				_flaeche(b, [at, at + out * 0.1 + wide, at + out * 0.4, at + out * 0.1 - wide], n * up, Color("#7db544").lightened(0.12 * sin(k * 2.0)), 3)
		b.move(0)


func m_barrier_snow(b: M) -> void:
	var snow := Color("#f3f8fd")
	# Schneewall mit gefrästen Kanten
	b.grid(26, 12, func(u: float, v: float) -> Vector3:
		var a := PI * u
		var z := lerpf(-1.21, 1.21, v)
		var high := 0.42 + 0.05 * sin(v * TAU) + 0.035 * sin(v * TAU * 3.0 + 1.0)
		var wide := 0.42 + 0.035 * sin(v * TAU * 2.0)
		var lump := 1.0 + 0.07 * sin(a * 5.0 + v * TAU * 4.0) * sin(a)
		return Vector3(-cos(a) * wide * lump, -0.04 + pow(sin(a), 0.75) * high * lump, z), snow, 5, 0.1, func(u: float, _v: float) -> Color: return snow.lerp(Color("#bcd4ec"), 0.55 * pow(absf(u * 2.0 - 1.0), 2.0)))
	for i in 9:   # Brocken vom Räumfahrzeug
		var z := -1.08 + i * 0.27
		b.blob(Vector3(-0.3 + 0.07 * sin(i * 2.7), 0.08 + 0.07 * (i % 2), z), Vector3(0.12, 0.09, 0.12) * (0.8 + 0.4 * absf(sin(i * 1.9))), snow.darkened(0.03 * (i % 3)), 5, 0.1, 0.3, i, 0.35)
	# Fangzaun: Stangen in Rot und Weiß, dazwischen ein Netz
	var red := Color("#e23a40")
	for i in 2:
		var z := -0.6 + i * 1.2
		for k in 6:
			var y := 0.3 + k * 0.17
			_rohr(b, [Vector3(0.04, y, z), Vector3(0.04, y + 0.17, z)], 0.033, red if k % 2 == 0 else snow, 0, 0.45, 8)
		b.blob(Vector3(0.04, 1.33, z), Vector3.ONE * 0.05, Color("#ffd24a"), 0, 0.5, 0.0, 0, 0.45)
		b.blob(Vector3(0.04, 1.37, z), Vector3(0.05, 0.022, 0.05), snow, 5, 0.0, 0.0, 0, 0.4)
	var net := Color("#ff7a2a")
	for y: float in [0.62, 1.2]:
		_rohr(b, [Vector3(0.04, y, -1.2), Vector3(0.04, y, -0.6), Vector3(0.04, y - 0.025, 0), Vector3(0.04, y, 0.6), Vector3(0.04, y, 1.2)], 0.013, red, 13, 0.0, 5)
	for i in 16:
		for s: float in [-1.0, 1.0]:
			var z := -1.05 + i * 0.15
			if z + s * 0.29 < -1.21 or z + s * 0.29 > 1.36 or (s > 0.0 and z > 1.0):
				continue
			_rohr(b, [Vector3(0.04, 0.62, z), Vector3(0.04, 1.2, clampf(z + s * 0.3, -1.2, 1.2))], 0.009, net, 13, 0.0, 3)


func m_barrier_krallen(b: M) -> void:
	_brocken(b, 5, 2.6, Color("#4c4354"), 1, 0.05, 0.27, 3)
	_brocken(b, 4, 2.2, Color("#5e4f5c"), 1, 0.05, 0.17, 8)
	for i in 6:
		var z := -1.08 + i * 0.432
		var tall := 0.72 + 0.4 * absf(sin(i * 2.1 + 0.7))
		var lean := 0.12 * sin(i * 1.7)
		var foot := Vector3(0.12, 0.08, z)
		var way := range(10).map(func(k: int) -> Vector3:
			var t := k / 9.0
			return foot + Vector3(0.16 * sin(t * 2.2) - 0.42 * t * t, tall * t, lean * t))
		_rohr(b, way, 0.125, Color.WHITE, 5, 0.45, 9, func(u: float, v: float) -> float: return (1.0 - 0.97 * pow(v, 1.4)) * (1.0 + 0.06 * sin(v * 60.0) * (1.0 - v)) * (1.12 if absf(u - 0.5) < 0.07 else 1.0), func(_u: float, v: float) -> Color:
			return Color("#3a2c30").lerp(Color("#e8d8b4"), smoothstep(0.05, 0.75, v)))
		if i % 2 == 0:
			_reif(b, foot + Vector3(0.06, tall * 0.24, lean * 0.24), 0.125, 0.024, Vector3(-0.3, 1, 0).normalized(), Color("#d8a03a"), 0, 0.8, 12)
	for i in 5:   # Schuppen und Glut
		b.blob(Vector3(-0.25, 0.04, -1.0 + i * 0.5), Vector3(0.05, 0.03, 0.09), Color("#ff7a2a") if i % 2 else Color("#8c2f34"), 0, -1.0 if i % 2 else 0.6, 0.2, i, 0.4)


func m_barrier_pilz(b: M) -> void:
	var caps: Array[Color] = [Color("#e23c4a"), Color("#f59a34"), Color("#8a4ae0"), Color("#3a86ea")]
	var pale := Color("#f2e8d8")
	for i in 4:
		var z := -0.96 + i * 0.64
		var tall: float = [0.5, 0.66, 0.56, 0.62][i]
		var wide: float = [0.34, 0.37, 0.33, 0.35][i]
		var at := Vector3(0.05 * sin(i * 2.6), 0, z)
		b.lathe_at(at, [Vector2(0.17, -0.03), Vector2(0.175, 0.06), Vector2(0.13, 0.16), Vector2(0.11, tall * 0.6), Vector2(0.12, tall)], 10, pale, 5, 0.05)
		b.lathe_at(at + Vector3.UP * tall * 0.62, [Vector2(0.1, -0.02), Vector2(0.17, -0.05), Vector2(0.18, -0.035), Vector2(0.1, 0.05)], 9, pale.lightened(0.2), 5, 0.05)
		# Hut, darunter Lamellen
		b.lathe_at(at + Vector3.UP * tall, [Vector2(wide * 0.86, 0.0), Vector2(wide, 0.015), Vector2(wide * 1.02, 0.05), Vector2(wide * 0.93, 0.14), Vector2(wide * 0.7, 0.235), Vector2(wide * 0.36, 0.295), Vector2(0, 0.31)], 16, caps[i], 0, 0.55)
		for k in 14:
			var a := TAU * k / 14.0
			var d := Vector3(cos(a), 0, sin(a))
			var e := Vector3(cos(a + 0.224), 0, sin(a + 0.224))
			var g := Vector3(cos(a + 0.449), 0, sin(a + 0.449))
			var low := at + Vector3.UP * (tall - 0.02)
			_flaeche(b, [low + d * 0.1, low + d * wide * 0.87 + Vector3.UP * 0.02, low + e * wide * 0.87 + Vector3.UP * 0.045, low + e * 0.1 + Vector3.UP * 0.03], Vector3.DOWN + e * 0.2, pale.darkened(0.12), 5)
			_flaeche(b, [low + e * 0.1 + Vector3.UP * 0.03, low + e * wide * 0.87 + Vector3.UP * 0.045, low + g * wide * 0.87 + Vector3.UP * 0.02, low + g * 0.1], Vector3.DOWN - e * 0.2, pale.darkened(0.25), 5)
		for k in 7:   # Tupfen
			var a := k * 2.4 + i
			var t := 0.2 + 0.72 * (k / 7.0)
			var dot := at + Vector3(cos(a) * wide * t, tall + 0.31 * sqrt(1.0 - t * t * 0.88), sin(a) * wide * t)
			_scheibe(b, dot + Vector3.UP * 0.006, Vector3(cos(a) * t * 0.9, 1.0, sin(a) * t * 0.9).normalized(), 0.05 * (1.25 - 0.3 * (k % 3)), Color("#fff8ec"), Color("#fff8ec"), 5, 0.1, 7)
	for i in 5:   # kleine Leuchtpilze und Gras
		var at := Vector3(-0.2 + 0.05 * sin(i * 3.0), 0, -1.15 + i * 0.56)
		b.rod(at, at + Vector3(0, 0.12, 0), 0.02, 0.016, pale, 5, 0.1, 6)
		b.lathe_at(at + Vector3(0, 0.11, 0), [Vector2(0.06, 0), Vector2(0.05, 0.03), Vector2(0, 0.05)], 7, Color("#8affd8"), 0, -1.0)
	for i in 14:
		var at := Vector3(-0.12 + 0.14 * sin(i * 2.4), 0, -1.22 + i * 0.185)
		b.spike(at, at + Vector3(0.03 * sin(i * 5.0), 0.17 + 0.05 * (i % 3), 0.05 * cos(i * 3.0)), 0.016, Color("#5f9a3e").lightened(0.1 * (i % 2)), 3, 0.0, 3)
