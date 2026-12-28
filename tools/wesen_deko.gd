extends "res://tools/wesen_modelle.gd"
## Kleine Requisiten am Streckenrand. Vorn ist -Z, Maße und Standpunkt wie bei den ersten Fassungen.
##   godot --headless --path . --xr-mode off -s tools/wesen_deko.gd -- [nur=kerze,toast] [probe=<Datei.res>]
const LACK := 0
const FELS := 1
const HOLZ := 2
const LAUB := 3
const SAND := 4
const GLATT := 5
const LEDER := 6
const BLECH := 12
const STRICK := 13
const EIS := 15
const STAHL := Color("#8b93a4")
const DUNKEL := Color("#23263a")
const MESSING := Color("#d9a32a")

## Höchstens so viele Dreiecke in der feinen Fassung
var hoechstens := {}


func _init() -> void:
	fern = {antenne = 380}


## Wie in der Grundlage, dazu zwei Listen je Modell: Teile, die in der groben Fassung länger halten (_wichtig),
## und Kleinkram, der dort fehlt oder durch etwas Einfaches ersetzt wird (_nur_nah, _nur_fern).
func _bauen(job: Dictionary) -> void:
	super(job)
	var b: M = job.b
	var near := PackedByteArray()
	near.resize(b.points.size())
	for part: Array in b.get_meta("nah", []):
		for i in range(part[0], part[1]):
			near[i] = 1
	var worth := PackedFloat32Array()
	worth.resize(b.points.size())
	worth.fill(1.0)
	for part: Array in b.get_meta("wert", []):
		for i in range(part[0], part[1]):
			worth[i] = part[2]
	if b.has_meta("wert") or b.has_meta("nah") or b.has_meta("fern"):
		var g := _duenner(b, worth, near, fern.get(job.kind, 450), 0.6)
		for build: Callable in b.get_meta("fern", []):
			build.call(g)
		job.b_lod = g
	var most: int = hoechstens.get(job.kind, 6000)
	if b.corners.size() / 3 > most:
		near.fill(0)
		job.b = _duenner(b, worth, near, most, 1.0)


## b auf target Dreiecke ausgedünnt, ohne die Ecken in weg.
func _duenner(b: M, worth: PackedFloat32Array, weg: PackedByteArray, target: int, dark: float) -> M:
	var f := Figuren.Form.new()
	f.points = b.points
	f.normals = b.normals
	f.colors = b.colors
	f.uvs = b.uvs
	for t in range(0, b.corners.size(), 3):
		var a := b.corners[t]
		var c := b.corners[t + 1]
		var d := b.corners[t + 2]
		if weg[a] == 1:
			continue
		var turned := (b.points[d] - b.points[a]).cross(b.points[c] - b.points[a]).dot(b.normals[a] + b.normals[c] + b.normals[d]) < 0.0
		f.corners.append_array(PackedInt32Array([a, d, c] if turned else [a, c, d]))
	var kept := Figuren.simplify(f, f.corners, worth, target)
	var g := M.new()
	g._moving = b._moving
	var to: Dictionary[int, int] = {}
	for i in kept:
		if not to.has(i):
			to[i] = g.points.size()
			g.points.append(b.points[i])
			g.normals.append(b.normals[i])
			g.colors.append(b.colors[i])
			g.uvs.append(Vector2(b.uvs[i].x, b.uvs[i].y * dark))
			g._moves_a.append_array(b._moves_a.slice(i * 4, i * 4 + 4))
			g._moves_b.append_array(b._moves_b.slice(i * 4, i * 4 + 4))
		g.corners.append(to[i])
	return g


func _merke(b: M, liste: String, what: Variant) -> void:
	var all: Array = b.get_meta(liste, [])
	all.append(what)
	b.set_meta(liste, all)


## Alles seit Ecke start zählt in der groben Fassung w-mal so viel.
func _wichtig(b: M, start: int, w := 6.0) -> void:
	_merke(b, "wert", [start, b.points.size(), w])


## Alles seit Ecke start fehlt in der groben Fassung.
func _nur_nah(b: M, start: int) -> void:
	_merke(b, "nah", [start, b.points.size()])


## build(g) baut etwas, das es nur in der groben Fassung gibt.
func _nur_fern(b: M, build: Callable) -> void:
	_merke(b, "fern", build)


## Bewegung m = [Art, Drehpunkt, Tempo, Ausschlag, Versatz] für harte Teile, leer = still.
func _los(b: M, m: Array) -> void:
	if m.is_empty():
		b.move(0)
	else:
		b.move(m[0], m[1], m[2], m[3], m[4])


## Haut bauen, die sich als Ganzes mit m bewegt.
func _haut(b: M, k: Koerper, m: Array, cell: float, target: int) -> void:
	if not m.is_empty():
		k.swing(m[0], b.place.affine_inverse() * (m[1] as Vector3), m[2], m[3], m[4], Vector3(0, -100, 0), Vector3(0, -99, 0))
	k.into(b, cell, target)


## Schlauch durch die Punkte, dazwischen geschwungen. flat drückt ihn platt (Band, Blatt).
func _rohr(b: M, way: Array, thick: Array, c: Color, skin: int, gloss := 0.0, sides := 8, fein := 3, flat := 1.0, tint := Callable(), quer := Vector3.ZERO) -> void:
	var at := PackedVector3Array()
	var r := PackedFloat32Array()
	var last := way.size() - 1
	for i in last:
		for k in fein + (1 if i == last - 1 else 0):
			var t := float(k) / fein
			at.append((way[i] as Vector3).cubic_interpolate(way[i + 1], way[maxi(i - 1, 0)], way[mini(i + 2, last)], t))
			r.append(lerpf(thick[mini(i, thick.size() - 1)], thick[mini(i + 1, thick.size() - 1)], t))
	var xs := PackedVector3Array()
	var ys := PackedVector3Array()
	var side := quer
	for i in at.size():
		var d := (at[mini(i + 1, at.size() - 1)] - at[maxi(i - 1, 0)]).normalized()
		if side == Vector3.ZERO:
			side = d.cross(Vector3.RIGHT if absf(d.x) < 0.8 else Vector3.UP)
		side = (side - d * side.dot(d)).normalized()
		xs.append(side)
		ys.append(side.cross(d))
	var rows := at.size() + 1
	b.grid(rows, sides, func(u: float, v: float) -> Vector3:
		var row := roundi(v * rows)
		if row == 0:
			return at[0]
		if row == rows:
			return at[-1]
		var a := TAU * u
		return at[row - 1] + (xs[row - 1] * cos(a) + ys[row - 1] * sin(a) * flat) * r[row - 1], c, skin, gloss, tint)
	_pol(b, b.points.size() - (rows + 1) * (sides + 1), sides, at[0] - at[1])
	_pol(b, b.points.size() - sides - 1, sides, at[-1] - at[-2])


## Normale einer Reihe, die auf einen Punkt zusammenfällt.
func _pol(b: M, from: int, cols: int, n: Vector3) -> void:
	var way := (b.place.basis.inverse().transposed() * n).normalized()
	for i in cols + 1:
		b.normals[from + i] = way


## Wie M.ring, mit weniger Dreiecken.
func _ring(b: M, at: Vector3, radius: float, thick: float, axis: Vector3, c: Color, skin: int, gloss := 0.0, segments := 20, stretch := Vector3.ONE, tint := Callable(), rows := 6) -> void:
	var before := b.place
	var up := axis.normalized()
	# Liegende Ringe: erste Achse längs x, dritte längs z
	var side := (Vector3.RIGHT - up * up.x).normalized() if absf(up.y) > 0.7 else (Vector3.UP - up * up.y).normalized()
	b.place = before * Transform3D(Basis(side, up, side.cross(up)).scaled_local(stretch), at)
	b.grid(rows, segments, func(u: float, v: float) -> Vector3:
		var a := TAU * u
		var h := TAU * v
		return Vector3(cos(a) * (radius + cos(h) * thick), sin(h) * thick, sin(a) * (radius + cos(h) * thick)), c, skin, gloss, tint)
	b.place = before


## Quader aus 12 Dreiecken.
func _quader(b: M, at: Vector3, size: Vector3, c: Color, skin: int, gloss := 0.0) -> void:
	for d: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]:
		var u := Vector3(d.z, d.x, d.y)
		var w := d.cross(u)
		b.grid(1, 1, func(s: float, t: float) -> Vector3: return at + (d + u * (t * 2.0 - 1.0) + w * (s * 2.0 - 1.0)) * size * 0.5, c, skin, gloss)


## Drehkörper aus wenigen Dreiecken, Profil wie bei M.lathe.
func _walze(b: M, at: Vector3, profile: Array, sides: int, c: Color, skin: int, gloss := 0.0) -> void:
	b.grid(profile.size() - 1, sides, func(u: float, v: float) -> Vector3:
		var p: Vector2 = profile[roundi(v * (profile.size() - 1))]
		return at + Vector3(cos(TAU * u) * p.x, p.y, sin(TAU * u) * p.x), c, skin, gloss)


## Dreikantiger Stab, nur für die grobe Fassung.
func _stock(b: M, from: Vector3, to: Vector3, r: float, c: Color, skin: int, gloss := 0.0, spitz := 1.0) -> void:
	var d := (to - from).normalized()
	var x := d.cross(Vector3.RIGHT if absf(d.x) < 0.8 else Vector3.UP).normalized()
	var y := x.cross(d)
	b.grid(1, 3, func(u: float, v: float) -> Vector3: return from.lerp(to, v) + (x * cos(TAU * u) + y * sin(TAU * u)) * r * lerpf(1.0, spitz, v), c, skin, gloss)


## Kleine Kugel aus wenigen Dreiecken.
func _perle(b: M, at: Vector3, r: float, c: Color, skin := 0, gloss := 0.5, rows := 5, cols := 8, squash := Vector3.ONE) -> void:
	b.grid(rows, cols, func(u: float, v: float) -> Vector3:
		var a := TAU * u
		var h := PI * (v - 0.5)
		return at + Vector3(cos(a) * cos(h), sin(h), sin(a) * cos(h)) * r * squash, c, skin, gloss)


## Rundlicher Kasten (Überellipsoid): e klein = kantig, 1 = Kugel.
func _kasten(b: M, at: Vector3, size: Vector3, c: Color, skin: int, gloss := 0.0, e := 0.35, rows := 12, cols := 24, turn := Vector3.ZERO, tint := Callable()) -> void:
	var before := b.place
	b.place = before * Transform3D(Basis.from_euler(turn), at)
	b.grid(rows, cols, func(u: float, v: float) -> Vector3:
		var a := TAU * (u + 0.5 / cols)
		var h := PI * (v - 0.5)
		var w := pow(maxf(cos(h), 0.0), e)
		return Vector3(signf(cos(a)) * pow(absf(cos(a)), e) * w, signf(h) * pow(absf(sin(h)), e), signf(sin(a)) * pow(absf(sin(a)), e) * w) * size * 0.5, c, skin, gloss, tint)
	b.place = before


# --- Bausteine mit scharfen Kanten ---

## Ebenes Vieleck, Vorderseite zeigt nach weg. c = eine Farbe oder eine je Ecke.
func _flaeche(b: M, pts: Array, c: Variant, skin: int, gloss: float, weg: Vector3) -> void:
	var n: Vector3 = (pts[1] - pts[0]).cross(pts[2] - pts[0]).normalized()
	if n.dot(weg) < 0.0:
		n = -n
	var s := b.points.size()
	for i in pts.size():
		b._add(pts[i], n, M.shade(c[i] if c is Array else c, gloss), skin)
	for i in range(1, pts.size() - 1):
		b.corners.append_array([s, s + i, s + i + 1])


## Aufgemalter Strich von a nach c, Breite w, auf einer Fläche mit Normale n.
func _strich(b: M, a: Vector3, c: Vector3, w: float, n: Vector3, tone: Color, gloss := 0.0, skin := LACK) -> void:
	var d := (c - a).normalized()
	var s := d.cross(n).normalized() * w * 0.5
	var e := d * w * 0.45
	_flaeche(b, [a - e - s, c + e - s, c + e + s, a - e + s], tone, skin, gloss, n)


## Buchstaben als Linienzüge auf einem Feld 2 x 4, je zwei Ziffern ein Punkt.
const ZEICHEN := {A = "00042420 0222", B = "0004142312 0212212010 1000", C = "24040020", D = "00041423211000", E = "24040020 0212", F = "0004 0424 0212", G = "240400202212", H = "0004 2024 0222", I = "1014",
	K = "0004 0224 0220", L = "040020", M = "0004122420", N = "00042024", O = "0004242000", P = "0004242202", R = "0004242202 0220", S = "240402222000", T = "0424 1410", U = "04002024", V = "041024",
	W = "0400122024", X = "0024 0420", Y = "0412 2412 1210", Z = "04240020"}
const ZIFFERN := {"0": "0004242000", "1": "031410", "2": "042422020020", "3": "04242000 0222", "4": "040222 2420", "5": "240402222000", "7": "042410", ".": "1010", "-": "0222"}


## Schrift aus Strichen, mid = Mitte, h = Höhe. Sie zeigt nach right x up.
func _schrift(b: M, text: String, mid: Vector3, h: float, right: Vector3, up: Vector3, c: Color, gloss := 0.0, w := 0.17, skin := LACK) -> void:
	var one := h * 0.25
	var n := right.cross(up).normalized()
	var x := -(text.length() * 3.0 - 1.0) * 0.5
	for letter in text:
		var code: String = ZEICHEN.get(letter, ZIFFERN.get(letter, ""))
		for line in code.split(" ", false):
			for i in range(0, line.length() - 2, 2):
				var p := mid + right * (x + int(line[i])) * one + up * (int(line[i + 1]) - 2.0) * one
				var q := mid + right * (x + int(line[i + 2])) * one + up * (int(line[i + 3]) - 2.0) * one
				_strich(b, p, q, h * w, n, c, gloss, skin)
		x += 3.0


## Quader mit gerundeten Kanten: ebene Flächen, weiche Fasen, 44 Dreiecke. tint(ecke mit +-1) -> Farbe.
func _block(b: M, at: Vector3, size: Vector3, c: Color, skin: int, gloss := 0.0, e := 0.02, turn := Vector3.ZERO, tint := Callable()) -> void:
	var before := b.place
	b.place = before * Transform3D(Basis.from_euler(turn), at)
	var h := size * 0.5
	e = minf(e, minf(h.x, minf(h.y, h.z)) * 0.9)
	var dirs: Array[Vector3] = [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]
	var at_: Array[PackedInt32Array] = []
	var own: Array[Array] = []
	for f in 6:
		var d := dirs[f]
		var map := PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0])
		var mine := []
		for code in 8:
			if bool(code & (1 << (f / 2))) != (f % 2 == 0):
				continue
			var s := Vector3(1 if code & 1 else -1, 1 if code & 2 else -1, 1 if code & 4 else -1)
			map[code] = b.points.size()
			mine.append(code)
			b._add(s * h - (s - d) * e, d, M.shade(tint.call(s) if tint.is_valid() else c, gloss), skin)
		at_.append(map)
		own.append(mine)
	for f in 6:
		var m: Array = own[f]
		b.corners.append_array([at_[f][m[0]], at_[f][m[1]], at_[f][m[2]], at_[f][m[1]], at_[f][m[3]], at_[f][m[2]]])
		for g in range(f + 1, 6):
			if g / 2 == f / 2:
				continue
			var both: Array = m.filter(func(k: int) -> bool: return k in own[g])
			b.corners.append_array([at_[f][both[0]], at_[f][both[1]], at_[g][both[0]], at_[f][both[1]], at_[g][both[1]], at_[g][both[0]]])
	for k in 8:
		b.corners.append_array([at_[0 if k & 1 else 1][k], at_[2 if k & 2 else 3][k], at_[4 if k & 4 else 5][k]])
	b.place = before


## Maserung für alles seit Ecke start: 0.25 längs x, 0.5 längs z.
func _maser(b: M, start: int, way: float) -> void:
	for i in range(start, b.points.size()):
		b.uvs[i].x = floorf(b.uvs[i].x) + way


## Brett oder Balken, Maserung längs der längsten Seite, jedes etwas anders im Ton und leicht verkantet.
func _brett(b: M, at: Vector3, size: Vector3, c: Color, r: RandomNumberGenerator, turn := Vector3.ZERO, e := 0.014, schief := 0.012) -> void:
	var start := b.points.size()
	var tone := c.darkened(r.randf() * 0.22).lightened(r.randf() * 0.1)
	var long := 0 if size.x > size.y and size.x > size.z else (1 if size.y > size.z else 2)
	var worn := r.randf_range(0.08, 0.25)
	_block(b, at, size, tone, HOLZ, 0.0, e, turn + Vector3(r.randf_range(-1, 1), r.randf_range(-1, 1), r.randf_range(-1, 1)) * schief, func(s: Vector3) -> Color: return tone.darkened(worn if s[long] > 0.0 else worn * 0.4))
	_maser(b, start, [0.25, 0.0, 0.5][long])


## Lage mit y-Achse nach up.
func _richt(at: Vector3, up: Vector3) -> Transform3D:
	var y := up.normalized()
	var x := (Vector3.RIGHT - y * y.x).normalized() if absf(y.x) < 0.9 else (Vector3.BACK - y * y.z).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), at)


## Drehkörper mit scharfen Kanten, Profil [Radius, Höhe] von unten nach oben. Flache Knicke werden weich. tint(u, Profilpunkt).
func _dreh(b: M, lage: Transform3D, profil: Array, sides: int, c: Color, skin: int, gloss := 0.0, tint := Callable(), weich := 0.75) -> void:
	var before := b.place
	b.place = before * lage
	var ns: Array[Vector2] = []
	for i in profil.size() - 1:
		var d: Vector2 = profil[i + 1] - profil[i]
		ns.append(Vector2(d.y, -d.x).normalized())
	for i in ns.size():
		var na := ns[i] if i == 0 or ns[i].dot(ns[i - 1]) < weich else (ns[i] + ns[i - 1]).normalized()
		var nb := ns[i] if i == ns.size() - 1 or ns[i].dot(ns[i + 1]) < weich else (ns[i] + ns[i + 1]).normalized()
		var p: Vector2 = profil[i]
		var q: Vector2 = profil[i + 1]
		var s := b.points.size()
		for k in sides + 1:
			var u := float(k) / sides
			var way := Vector3(cos(TAU * u), 0, sin(TAU * u))
			b._add(way * p.x + Vector3.UP * p.y, way * na.x + Vector3.UP * na.y, M.shade(tint.call(u, p) if tint.is_valid() else c, gloss), skin)
			b._add(way * q.x + Vector3.UP * q.y, way * nb.x + Vector3.UP * nb.y, M.shade(tint.call(u, q) if tint.is_valid() else c, gloss), skin)
		for k in sides:
			var t := s + k * 2
			if p.x > 0.00001:
				b.corners.append_array([t, t + 2, t + 1])
			if q.x > 0.00001:
				b.corners.append_array([t + 1, t + 2, t + 3])
	b.place = before


func _hoch(points: Array) -> Array:
	return points.map(func(p: Array) -> Vector2: return Vector2(p[0], p[1]))


## Stab mit gefasten Enden.
func _stab(b: M, a: Vector3, to: Vector3, r0: float, r1: float, c: Color, skin: int, gloss := 0.0, sides := 8, deckel := true) -> void:
	var h := a.distance_to(to)
	var e := minf(minf(r0, r1) * 0.25, h * 0.3)
	_dreh(b, _richt(a, to - a), [Vector2(0, 0), Vector2(r0 - e, 0), Vector2(r0, e), Vector2(r1, h - e), Vector2(r1 - e, h), Vector2(0, h)] if deckel else [Vector2(r0, 0), Vector2(r1, h)], sides, c, skin, gloss)


## Niete oder Schraubenkopf auf einer Fläche mit Normale n.
func _niete(b: M, at: Vector3, n: Vector3, r: float, c := STAHL, sides := 6, gloss := 0.7) -> void:
	_dreh(b, _richt(at, n), [Vector2(r, 0), Vector2(r * 0.82, r * 0.5), Vector2(0, r * 0.62)], sides, c, LACK, gloss)


## Ausgeschnittene Platte mit Fase: Umriss in der xy-Ebene von lage, Dicke längs z.
func _platte(b: M, lage: Transform3D, umriss: Array, tief: float, c: Color, skin: int, gloss := 0.0, e := 0.015, rand: Variant = null, tint := Callable()) -> void:
	var before := b.place
	b.place = before * lage
	var out := PackedVector2Array(umriss)
	if Geometry2D.is_polygon_clockwise(out):
		out.reverse()
	var count := out.size()
	var ns: Array[Vector2] = []
	for i in count:
		var d := out[(i + 1) % count] - out[i]
		ns.append(Vector2(d.y, -d.x).normalized())
	if ns[0].dot((out[0] + out[1]) * 0.5 + ns[0] * 0.001 - (out[0] + out[1]) * 0.5) < 0.0 or Geometry2D.is_point_in_polygon((out[0] + out[1]) * 0.5 + ns[0] * 0.002, out):
		for i in count:
			ns[i] = -ns[i]
	var inner := PackedVector2Array()
	for i in count:
		var mid := (ns[i] + ns[i - 1]).normalized()
		inner.append(out[i] - mid * e / maxf(mid.dot(ns[i]), 0.4))
	var tris := Geometry2D.triangulate_polygon(inner)
	var edge: Color = c if rand == null else rand
	for z: float in [-1.0, 1.0]:
		var s := b.points.size()
		for p in inner:
			b._add(Vector3(p.x, p.y, z * tief * 0.5), Vector3(0, 0, z), M.shade(tint.call(p) if tint.is_valid() else c, gloss), skin)
		for i in tris:
			b.corners.append(s + i)
		for i in count:
			var k := (i + 1) % count
			var na := (ns[i] + ns[i - 1]).normalized() if ns[i].dot(ns[i - 1]) > 0.7 else ns[i]
			var nb := (ns[i] + ns[k]).normalized() if ns[i].dot(ns[k]) > 0.7 else ns[i]
			var t := b.points.size()
			b._add(Vector3(out[i].x, out[i].y, z * (tief * 0.5 - e)), Vector3(na.x, na.y, 0), M.shade(edge, gloss), skin)
			b._add(Vector3(out[k].x, out[k].y, z * (tief * 0.5 - e)), Vector3(nb.x, nb.y, 0), M.shade(edge, gloss), skin)
			b._add(Vector3(out[i].x, out[i].y, 0), Vector3(na.x, na.y, 0), M.shade(edge, gloss), skin)
			b._add(Vector3(out[k].x, out[k].y, 0), Vector3(nb.x, nb.y, 0), M.shade(edge, gloss), skin)
			b.corners.append_array([s + i, s + k, t, s + k, t + 1, t, t, t + 1, t + 2, t + 1, t + 3, t + 2])
	b.place = before


func _wuerfel(seed_: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	return r


## Flamme aus drei Zungen ineinander, flackert um den Fuß.
func _flamme(b: M, at: Vector3, h: float, r: float, speed: float, shift: float, biegen := Vector3.ZERO) -> void:
	b.move(10, b.place * at, speed, 0.15, shift)
	for part: Array in [[1.0, 1.0, Color("#ff5a14"), Color("#ff8c1e")], [0.72, 0.72, Color("#ffa01e"), Color("#ffc83a")], [0.45, 0.46, Color("#ffd84a"), Color("#fff2b0")]]:
		var tall: float = h * part[0]
		var wide: float = r * part[1]
		var front := Vector3(0, 0, -r * (1.0 - part[1]) * 0.75)
		_rohr(b, [at + front, at + front + Vector3(0, tall * 0.22, 0) + biegen * 0.1, at + front + Vector3(0, tall * 0.55, 0) + biegen * 0.45, at + Vector3(0, tall, 0) + biegen], [wide * 0.55, wide, wide * 0.6, 0.004], part[2], LACK, -1.0, 7, 2, 1.0,
			func(_u: float, v: float) -> Color: return (part[3] as Color).lerp(part[2], v))
	b.move(0)


# --- Schmiede und Neonstadt ---

func m_waffenstaender(b: M) -> void:
	var r := _wuerfel(3)
	var wood := Color("#9a6236")
	var iron := Color("#4a4e5c")
	var steel := Color("#c3c9d6")
	_paar(func(x: float) -> void:
		_brett(b, Vector3(x, 0.86, 0), Vector3(0.13, 1.66, 0.13), Color("#6b4527"), r, Vector3.ZERO, 0.022, 0.0)
		_block(b, Vector3(x, 0.05, -0.045), Vector3(0.24, 0.1, 0.25), Color("#54341d"), HOLZ, 0.0, 0.02)
		_dreh(b, _richt(Vector3(x, 1.67, 0), Vector3.UP), _hoch([[0.095, 0], [0.095, 0.03], [0.05, 0.075], [0, 0.09]]), 8, iron, LACK, 0.4)
		for y: float in [0.12, 1.6]:
			_block(b, Vector3(x, y, 0), Vector3(0.145, 0.05, 0.145), iron, LACK, 0.35, 0.008)
			_paar(func(s: float) -> void: _niete(b, Vector3(x + s * 0.045, y, -0.073), Vector3.FORWARD, 0.012, steel))
		# Seilbünde an den Kreuzungen
		for y: float in [0.5, 1.35]:
			for i in 4:
				_ring(b, Vector3(x, y - 0.03 + i * 0.02, -0.008), 0.092, 0.012, Vector3(0.25 * (1 if i % 2 else -1), 1, 0.1), Color("#b99a63").darkened(0.12 * (i % 2)), STRICK, 0.0, 10, Vector3.ONE, Callable(), 4))
	for y: float in [0.5, 1.35]:
		_brett(b, Vector3(0, y, -0.01), Vector3(2.3, 0.1, 0.09), wood, r, Vector3.ZERO, 0.02, 0.004)
		_paar(func(x: float) -> void:
			_block(b, Vector3(x * 1.13, y, -0.01), Vector3(0.05, 0.112, 0.102), iron, LACK, 0.35, 0.008)
			_niete(b, Vector3(x * 1.13, y, -0.062), Vector3.FORWARD, 0.014, steel))
	# Äxte
	for ax: float in [-0.7, 0.25]:
		var start := b.points.size()
		_dreh(b, _richt(Vector3(ax, 0.07, -0.125), Vector3.UP), _hoch([[0, 0], [0.022, 0], [0.034, 0.02], [0.034, 0.08], [0.026, 0.12], [0.027, 1.1], [0.031, 1.69], [0, 1.69]]), 8, Color("#7a4f30"), HOLZ, 0.05)
		for i in 9:
			_ring(b, Vector3(ax, 0.3 + i * 0.034, -0.125), 0.029, 0.011, Vector3(0.35, 1, 0), Color("#4b2a1c").lightened(0.06 * (i % 2)), LEDER, 0.1, 8, Vector3.ONE, Callable(), 4)
		for y: float in [0.285, 0.61, 1.2, 1.76]:
			_dreh(b, _richt(Vector3(ax, y, -0.125), Vector3.UP), _hoch([[0.036, -0.018], [0.042, -0.01], [0.042, 0.01], [0.036, 0.018]]), 8, MESSING, LACK, 0.6)
		_wichtig(b, start, 5.0)
		start = b.points.size()
		_paar(func(x: float) -> void:
			var form := [[0.0, 0.1], [0.1, 0.11], [0.2, 0.18], [0.33, 0.335], [0.385, 0.2], [0.4, 0.0], [0.385, -0.2], [0.33, -0.335], [0.2, -0.18], [0.1, -0.11], [0.0, -0.1]]
			_platte(b, Transform3D(Basis.IDENTITY, Vector3(ax, 1.6, -0.125)), form.map(func(p: Array) -> Vector2: return Vector2(p[0] * x, p[1])), 0.045, steel, LACK, 0.55, 0.02, Color("#eef2f8"),
				func(p: Vector2) -> Color: return Color("#8f97a8").lerp(Color("#dfe4ee"), smoothstep(0.12, 0.36, absf(p.x))))
			# Gravur: Bogen und Knoten
			for i in 6:
				var a := lerpf(-0.75, 0.75, i / 6.0)
				var c := lerpf(-0.75, 0.75, (i + 1) / 6.0)
				_strich(b, Vector3(ax + x * 0.29 * cos(a), 1.6 + sin(a) * 0.29, -0.149), Vector3(ax + x * 0.29 * cos(c), 1.6 + sin(c) * 0.29, -0.149), 0.013, Vector3.FORWARD, Color("#5b6375"), 0.3)
			for q: Array in [[0.12, 0.0, 0.17, 0.05], [0.17, 0.05, 0.22, 0.0], [0.22, 0.0, 0.17, -0.05], [0.17, -0.05, 0.12, 0.0]]:
				_strich(b, Vector3(ax + x * q[0], 1.6 + q[1], -0.149), Vector3(ax + x * q[2], 1.6 + q[3], -0.149), 0.012, Vector3.FORWARD, MESSING, 0.5))
		_block(b, Vector3(ax, 1.6, -0.125), Vector3(0.1, 0.25, 0.085), Color("#767e90"), LACK, 0.5, 0.02)
		_niete(b, Vector3(ax, 1.6, -0.168), Vector3.FORWARD, 0.03, MESSING, 8)
		_dreh(b, _richt(Vector3(ax, 1.77, -0.125), Vector3.UP), _hoch([[0.03, 0], [0.038, 0.02], [0.018, 0.05], [0, 0.165]]), 6, steel, LACK, 0.6)
		_wichtig(b, start, 3.0)
	# Schwerter
	for ax: float in [-0.25, 0.7]:
		var z := -0.125
		var rows := [[0.45, 0.06], [0.8, 0.064], [1.2, 0.06], [1.5, 0.052], [1.6, 0.036], [1.68, 0.0]]
		var start := b.points.size()
		for i in rows.size() - 1:
			for sx: float in [-1.0, 1.0]:
				for sz: float in [-1.0, 1.0]:
					var lo: Array = rows[i]
					var hi: Array = rows[i + 1]
					var tone := Color("#b9c0ce") if sx * sz > 0.0 else Color("#e4e9f2")
					var d0 := 0.017
					var d1 := 0.017 if hi[1] > 0.0 else 0.0
					var pts := [Vector3(ax, lo[0], z + sz * d0), Vector3(ax + sx * lo[1], lo[0], z), Vector3(ax + sx * hi[1], hi[0], z), Vector3(ax, hi[0], z + sz * d1)]
					_flaeche(b, pts if hi[1] > 0.0 else pts.slice(0, 3), tone, LACK, 0.65, Vector3(sx * 0.3, 0, sz))
		_paar(func(s: float) -> void: _strich(b, Vector3(ax, 0.5, z + s * 0.0185), Vector3(ax, 1.3, z + s * 0.0185), 0.022, Vector3(0, 0, s), Color("#848da0"), 0.5))
		_dreh(b, _richt(Vector3(ax, 0.14, z), Vector3.UP), _hoch([[0.026, 0], [0.034, 0.1], [0.03, 0.2], [0.028, 0.26]]), 8, Color("#4a1f1e"), LEDER, 0.1)
		for i in 6:
			_ring(b, Vector3(ax, 0.17 + i * 0.038, z), 0.031, 0.006, Vector3(0.4, 1, 0), MESSING.darkened(0.1), LACK, 0.5, 8, Vector3.ONE, Callable(), 4)
		_rohr(b, [Vector3(ax - 0.205, 0.45, z), Vector3(ax - 0.12, 0.42, z), Vector3(ax, 0.415, z), Vector3(ax + 0.12, 0.42, z), Vector3(ax + 0.205, 0.45, z)], [0.018, 0.026, 0.036, 0.026, 0.018], MESSING, LACK, 0.7, 7, 2)
		_paar(func(x: float) -> void: _perle(b, Vector3(ax + x * 0.2, 0.452, z), 0.028, MESSING.lightened(0.1), LACK, 0.7, 4, 7))
		_perle(b, Vector3(ax, 0.1, z), 0.055, MESSING, LACK, 0.7, 5, 9)
		_niete(b, Vector3(ax, 0.1, z - 0.045), Vector3.FORWARD, 0.026, Color("#c8202c"), 6, 0.9)
		_niete(b, Vector3(ax, 0.415, z - 0.03), Vector3.FORWARD, 0.022, Color("#2a62c4"), 6, 0.9)
		_wichtig(b, start, 5.0)
	# Halteösen aus Leder
	for ax: float in [-0.7, -0.25, 0.25, 0.7]:
		for y: float in [0.5, 1.35]:
			_block(b, Vector3(ax, y, -0.09), Vector3(0.17 if y > 1.0 and ax in [-0.25, 0.7] else 0.12, 0.055, 0.15), Color("#5d331f"), LEDER, 0.1, 0.02)
			_paar(func(s: float) -> void: _niete(b, Vector3(ax + s * 0.045, y, -0.166), Vector3.FORWARD, 0.01, MESSING))


func m_getraenkeautomat(b: M) -> void:
	for part: Array in [[0.6, Color("#2f58cc"), Color("#ff4fc4"), "EISKALT", 0], [-0.6, Color("#c62a34"), Color("#5ae8ff"), "LIMO", 2]]:
		var before := b.place
		b.place = before * Transform3D(Basis.IDENTITY, Vector3(part[0], 0, 0))
		var body: Color = part[1]
		var glow: Color = part[2]
		var dark := body.darkened(0.45)
		# Gehäuse aus Rahmen um den Schacht, Rückseite, Sockel
		_block(b, Vector3(0, 1.05, 0.12), Vector3(1.05, 1.98, 0.6), body, LACK, 0.55, 0.05, Vector3.ZERO, func(s: Vector3) -> Color: return body.darkened(0.25 if s.y < 0.0 else 0.0))
		_paar(func(x: float) -> void: _block(b, Vector3(x * 0.475, 1.05, -0.3), Vector3(0.1, 1.98, 0.26), body, LACK, 0.55, 0.03, Vector3.ZERO, func(s: Vector3) -> Color: return body.darkened(0.25 if s.y < 0.0 else 0.0)))
		_block(b, Vector3(0, 0.51, -0.29), Vector3(0.9, 0.86, 0.24), body, LACK, 0.55, 0.02, Vector3.ZERO, func(s: Vector3) -> Color: return body.darkened(0.2 if s.y < 0.0 else 0.0))
		_block(b, Vector3(0, 2.01, -0.015), Vector3(1.05, 0.13, 0.83), body, LACK, 0.55, 0.035)
		_block(b, Vector3(0, 1.99, -0.003), Vector3(1.075, 0.055, 0.87), glow, LACK, -1.0, 0.02)
		_block(b, Vector3(0, 0.045, 0), Vector3(0.96, 0.09, 0.74), Color("#1b1c28"), BLECH, 0.0, 0.01)
		# Beleuchteter Schacht mit drei Böden
		_flaeche(b, [Vector3(-0.43, 0.95, -0.185), Vector3(0.43, 0.95, -0.185), Vector3(0.43, 1.95, -0.185), Vector3(-0.43, 1.95, -0.185)], [Color("#a9c6dc"), Color("#a9c6dc"), Color("#eaf6ff"), Color("#eaf6ff")], LACK, -1.0, Vector3.FORWARD)
		_block(b, Vector3(0, 1.925, -0.33), Vector3(0.8, 0.03, 0.06), Color.WHITE, LACK, -1.0, 0.01)
		var colors := [Color("#42b85a"), Color("#d8ae1c"), Color("#3a95dc"), Color("#d8484e")]
		for row in 3:
			var y := 0.985 + row * 0.32
			_block(b, Vector3(0, y, -0.3), Vector3(0.86, 0.03, 0.23), Color("#dfe5ee"), LACK, 0.5, 0.006)
			_block(b, Vector3(0, y, -0.425), Vector3(0.86, 0.055, 0.02), dark, LACK, 0.4, 0.005)
			for i in 4:
				var x := -0.3 + i * 0.2
				var tone: Color = colors[(i + row + part[4]) % 4]
				_dreh(b, Transform3D(Basis.IDENTITY, Vector3(x, y + 0.016, -0.35)), _hoch([[0.042, 0], [0.055, 0.02], [0.055, 0.17], [0.042, 0.195], [0.038, 0.186], [0, 0.186]]), 9, tone, LACK, 0.75,
					func(_u: float, p: Vector2) -> Color: return Color("#d5dbe4") if p.y < 0.01 or p.y > 0.18 else tone)
				_flaeche(b, [Vector3(x - 0.028, y + 0.1, -0.4075), Vector3(x, y + 0.055, -0.4085), Vector3(x + 0.028, y + 0.1, -0.4075), Vector3(x, y + 0.145, -0.4085)], Color.WHITE, LACK, 0.3, Vector3.FORWARD)
				_strich(b, Vector3(x + 0.03, y, -0.4365), Vector3(x - 0.03, y, -0.4365), 0.026, Vector3.FORWARD, Color("#fff2a8"), -1.0)
		# Fensterrahmen
		for q: Array in [[Vector3(0, 1.945, -0.43), Vector3(0.9, 0.035, 0.03)], [Vector3(0, 0.945, -0.43), Vector3(0.9, 0.035, 0.03)], [Vector3(-0.433, 1.445, -0.43), Vector3(0.035, 1.0, 0.03)], [Vector3(0.433, 1.445, -0.43), Vector3(0.035, 1.0, 0.03)]]:
			_block(b, q[0], q[1], Color("#c7ced9"), LACK, 0.7, 0.008)
		# Bedienfeld: Anzeige, Tasten, Münzschlitz, Scheinfach
		_block(b, Vector3(-0.21, 0.79, -0.415), Vector3(0.4, 0.22, 0.03), Color("#20222f"), LACK, 0.4, 0.012)
		_block(b, Vector3(-0.13, 0.855, -0.432), Vector3(0.2, 0.06, 0.01), Color("#0f2a1c"), LACK, 0.6, 0.004)
		_schrift(b, "1.50", Vector3(-0.13, 0.855, -0.4385), 0.042, Vector3.LEFT, Vector3.UP, Color("#6dffa0"), -1.0)
		for i in 8:
			_block(b, Vector3(-0.055 - (i % 4) * 0.05, 0.785 - (i / 4) * 0.045, -0.434), Vector3(0.036, 0.03, 0.016), Color("#e8ebf2") if i < 7 else Color("#48d070"), LACK, 0.4, 0.006)
		_block(b, Vector3(-0.35, 0.8, -0.434), Vector3(0.09, 0.15, 0.014), STAHL, LACK, 0.7, 0.006)
		_strich(b, Vector3(-0.35, 0.84, -0.4425), Vector3(-0.35, 0.8, -0.4425), 0.012, Vector3.FORWARD, Color("#101018"))
		_niete(b, Vector3(-0.35, 0.755, -0.441), Vector3.FORWARD, 0.016, MESSING, 8)
		_block(b, Vector3(0.22, 0.79, -0.418), Vector3(0.36, 0.2, 0.02), glow, LACK, -1.0, 0.01)
		_flaeche(b, [Vector3(0.38, 0.71, -0.43), Vector3(0.06, 0.71, -0.43), Vector3(0.06, 0.87, -0.43), Vector3(0.38, 0.87, -0.43)], body.darkened(0.3), LACK, 0.5, Vector3.FORWARD)
		for i in 3:   # Tropfen
			var at := Vector3(0.31 - i * 0.09, 0.78 + 0.015 * (i % 2), -0.432)
			_flaeche(b, [at + Vector3(0, 0.055, 0), at + Vector3(-0.026, 0, 0), at + Vector3(-0.018, -0.026, 0), at + Vector3(0.018, -0.026, 0), at + Vector3(0.026, 0, 0)], Color("#c9f4ff"), LACK, -1.0, Vector3.FORWARD)
		# Ausgabefach mit Klappe
		_block(b, Vector3(0, 0.5, -0.415), Vector3(0.74, 0.26, 0.03), Color("#c7ced9"), LACK, 0.7, 0.012)
		_block(b, Vector3(0, 0.5, -0.43), Vector3(0.68, 0.2, 0.02), Color("#15161f"), LACK, 0.3, 0.006)
		_block(b, Vector3(0, 0.515, -0.44), Vector3(0.64, 0.15, 0.014), Color("#2c3044"), LACK, 0.6, 0.006, Vector3(0.12, 0, 0))
		_block(b, Vector3(0, 0.455, -0.455), Vector3(0.24, 0.022, 0.022), STAHL, LACK, 0.7, 0.006)
		_schrift(b, part[3], Vector3(0, 0.25, -0.412), 0.13, Vector3.LEFT, Vector3.UP, Color("#fdf6e4") if part[4] == 0 else Color("#ffe27a"), 0.3, 0.2)
		_strich(b, Vector3(0.4, 0.15, -0.412), Vector3(-0.4, 0.15, -0.412), 0.016, Vector3.FORWARD, glow, -1.0)
		# Seiten: Sicken, Lüftung, Kratzer, Schrauben
		_paar(func(x: float) -> void:
			var n := Vector3(x, 0, 0)
			for i in 7:
				_block(b, Vector3(x * 0.525, 0.3 + i * 0.045, 0.12), Vector3(0.016, 0.02, 0.4), dark, LACK, 0.3, 0.005)
			for z: float in [-0.08, 0.32]:
				_strich(b, Vector3(x * 0.5265, 0.75, z), Vector3(x * 0.5265, 1.8, z), 0.014, n, dark, 0.3)
			for q: Array in [[0.14, -0.3, 0.2, -0.22], [0.2, 0.3, 0.13, 0.37], [0.6, -0.36, 0.7, -0.33]]:
				_strich(b, Vector3(x * 0.5262, q[0], q[1]), Vector3(x * 0.5262, q[2], q[3]), 0.008, n, Color("#c9ccd6"), 0.2)
			for y: float in [0.16, 0.92, 1.88]:
				_niete(b, Vector3(x * 0.478, y, -0.43), Vector3.FORWARD, 0.013, STAHL))
		b.place = before


func m_solarpanel(b: M) -> void:
	var alu := Color("#dfe4ee")
	var before := b.place
	var tilt := Transform3D(Basis.from_euler(Vector3(-0.6, 0, 0)), Vector3(0, 1.605, 0))
	b.place = before * tilt
	# Rahmen
	_paar(func(s: float) -> void:
		_block(b, Vector3(0, 0, s * 0.79), Vector3(3.0, 0.1, 0.06), alu, LACK, 0.6, 0.014)
		_block(b, Vector3(s * 1.47, 0, 0), Vector3(0.06, 0.1, 1.62), alu, LACK, 0.6, 0.014)
		_paar(func(t: float) -> void:
			_niete(b, Vector3(s * 1.47, 0.05, t * 0.79), Vector3.UP, 0.02)
			_block(b, Vector3(s * 1.47, 0, t * 0.79), Vector3(0.085, 0.112, 0.085), Color("#aab2c2"), LACK, 0.5, 0.012)))
	_block(b, Vector3(0, -0.005, 0), Vector3(2.9, 0.05, 1.54), Color("#c9d2e2"), LACK, 0.4, 0.004)
	# Zellen: Achtecke mit abgeschrägten Ecken, Sammelschienen darüber
	var cw := 0.352
	var cd := 0.378
	for i in 8:
		for k in 4:
			var at := Vector3((i - 3.5) * 0.36, 0.024, (k - 1.5) * 0.385)
			var hx := cw * 0.5
			var hz := cd * 0.5
			var f := 0.045
			var tone := Color("#1f3aa8").lerp(Color("#3557d6"), 0.5 + 0.5 * sin(i * 2.1 + k * 3.7))
			_flaeche(b, [at + Vector3(-hx + f, 0, -hz), at + Vector3(hx - f, 0, -hz), at + Vector3(hx, 0, -hz + f), at + Vector3(hx, 0, hz - f), at + Vector3(hx - f, 0, hz), at + Vector3(-hx + f, 0, hz), at + Vector3(-hx, 0, hz - f), at + Vector3(-hx, 0, -hz + f)],
				[tone, tone, tone.lightened(0.06), tone.lightened(0.16), tone.lightened(0.2), tone.lightened(0.2), tone.lightened(0.16), tone.lightened(0.06)], LACK, 0.9, Vector3.UP)
			for s: float in [-0.085, 0.0, 0.085]:
				_strich(b, at + Vector3(s, 0.002, -hz + 0.012), at + Vector3(s, 0.002, hz - 0.012), 0.009, Vector3.UP, Color("#b9c8ea"), 0.7)
			for s: float in [-0.13, -0.065, 0.065, 0.13]:
				_strich(b, at + Vector3(-hx + 0.012, 0.0015, s), at + Vector3(hx - 0.012, 0.0015, s), 0.004, Vector3.UP, Color("#6f8be0"), 0.6)
	# Rückseite: Querträger, Anschlussdose, Kabel
	for z: float in [-0.42, 0.42]:
		_block(b, Vector3(0, -0.075, z), Vector3(2.7, 0.06, 0.07), Color("#8f98a9"), LACK, 0.5, 0.012)
		for x: float in [-1.2, -0.4, 0.4, 1.2]:
			_niete(b, Vector3(x, -0.105, z), Vector3.DOWN, 0.018)
	_block(b, Vector3(0, -0.11, 0), Vector3(0.12, 0.08, 1.3), Color("#767f92"), LACK, 0.5, 0.014)
	_block(b, Vector3(0.45, -0.06, 0.05), Vector3(0.22, 0.06, 0.16), Color("#1f2230"), LACK, 0.3, 0.014)
	b.place = before
	# Kopfgelenk, Mast, Fuß
	_stab(b, Vector3(-0.17, 1.44, 0), Vector3(0.17, 1.44, 0), 0.075, 0.075, Color("#6a7286"), LACK, 0.5, 12)
	_paar(func(x: float) -> void:
		_niete(b, Vector3(x * 0.17, 1.44, 0), Vector3(x, 0, 0), 0.045, MESSING, 6)
		_block(b, Vector3(x * 0.09, 1.49, 0), Vector3(0.03, 0.2, 0.2), Color("#8a93a5"), LACK, 0.5, 0.012)
		_stab(b, Vector3(x * 0.05, 1.05, 0.02), Vector3(x * 0.5, 1.63, 0.18), 0.02, 0.02, Color("#8a93a5"), LACK, 0.5, 7))
	_dreh(b, Transform3D.IDENTITY, _hoch([[0, 0], [0.48, 0], [0.5, 0.02], [0.5, 0.06], [0.47, 0.085], [0.24, 0.1], [0.17, 0.13], [0.125, 0.22], [0.1, 0.36], [0.085, 0.42], [0.085, 1.36], [0.1, 1.38], [0.1, 1.42], [0, 1.43]]), 20, Color("#8b93a8"), LACK, 0.45, func(_u: float, p: Vector2) -> Color: return Color("#8b93a8").darkened(0.3 * smoothstep(0.35, 0.0, p.y)))
	for i in 8:
		var a := TAU * i / 8.0
		_dreh(b, Transform3D(Basis.IDENTITY, Vector3(cos(a) * 0.38, 0.09, sin(a) * 0.38)), _hoch([[0.034, 0], [0.034, 0.025], [0.018, 0.028], [0.018, 0.05], [0, 0.055]]), 6, Color("#c9cfda"), LACK, 0.7)
		_platte(b, Transform3D(Basis(Vector3.UP, a), Vector3(0, 0, 0)), [Vector2(0.09, 0.1), Vector2(0.27, 0.1), Vector2(0.09, 0.32)], 0.016, Color("#7b849a"), LACK, 0.4, 0.003)
	for y: float in [0.6, 1.02]:
		_dreh(b, Transform3D(Basis.IDENTITY, Vector3(0, y, 0)), _hoch([[0.086, -0.03], [0.1, -0.024], [0.1, 0.024], [0.086, 0.03]]), 14, Color("#6a7286"), LACK, 0.5)
	# Schaltkasten mit Blitz und Leuchte
	_block(b, Vector3(0, 0.8, -0.13), Vector3(0.26, 0.34, 0.13), Color("#e4e8f0"), LACK, 0.4, 0.02)
	_block(b, Vector3(0, 0.8, -0.198), Vector3(0.21, 0.28, 0.012), Color("#cfd6e2"), LACK, 0.4, 0.006)
	_platte(b, Transform3D(Basis.IDENTITY, Vector3(0, 0.77, -0.207)), _hoch([[0.02, 0.085], [-0.045, -0.015], [-0.008, -0.01], [-0.02, -0.085], [0.045, 0.02], [0.008, 0.015]]), 0.012, Color("#ffc21e"), LACK, 0.4, 0.002)
	_niete(b, Vector3(0.07, 0.905, -0.204), Vector3.FORWARD, 0.016, Color("#6dff9a"), 8, -1.0)
	_niete(b, Vector3(-0.07, 0.905, -0.204), Vector3.FORWARD, 0.012, STAHL)
	_rohr(b, [Vector3(0.05, 0.97, -0.13), Vector3(0.09, 1.2, -0.12), Vector3(0.28, 1.45, 0.02), Vector3(0.45, 1.53, 0.02)], [0.014], Color("#1b1c28"), GLATT, 0.2, 6, 3)
	_rohr(b, [Vector3(-0.05, 0.64, -0.13), Vector3(-0.06, 0.4, -0.12), Vector3(-0.1, 0.16, -0.17), Vector3(-0.12, 0.05, -0.32)], [0.016], Color("#1b1c28"), GLATT, 0.2, 6, 3)


func m_schriftrolle(b: M) -> void:
	var paper := Color("#ecd9ac")
	var ink := Color("#4a2f22")
	var n := FastNoiseLite.new()
	n.frequency = 2.2
	# Blatt zwischen den Rollen: von der Vorderseite der oberen zur Oberseite der unteren
	var blatt := func(x: float, t: float) -> Vector3:
		var p := Vector3(0, 0.98, 0.045).bezier_interpolate(Vector3(0, 0.62, 0.03), Vector3(0, 0.38, -0.02), Vector3(0, 0.312, -0.17), t)
		p.x = x * (0.755 + 0.02 * n.get_noise_2d(t * 9.0, signf(x) * 5.0) * smoothstep(0.8, 1.0, absf(x)))
		p.z += 0.016 * sin(x * 5.0 + t * 3.0) * sin(PI * t) - 0.02 * x * x * sin(PI * t)
		return p
	for side: float in [-1.0, 1.0]:
		b.inside = side > 0.0
		b.grid(16, 22, func(u: float, v: float) -> Vector3: return blatt.call(1.0 - 2.0 * u, v) + Vector3(0, 0, side * 0.004), paper, GLATT, 0.0, func(u: float, v: float) -> Color:
			var edge := smoothstep(0.75, 1.0, absf(1.0 - 2.0 * u))
			return paper.lerp(Color("#a8793f"), clampf(edge * 0.6 + 0.35 * maxf(0.0, n.get_noise_2d(u * 5.0, v * 5.0 + 3.0)) + 0.25 * smoothstep(0.12, 0.0, v), 0.0, 0.8)))
	b.inside = false
	# Rollen als Spirale, die man an den Enden sieht
	for part: Array in [[Vector3(0, 0.98, 0.2), 0.0], [Vector3(0, 0.16, -0.2), PI * 0.5]]:
		var c: Vector3 = part[0]
		_dreh(b, _richt(c - Vector3(0.775, 0, 0), Vector3.RIGHT), _hoch([[0, 0.012], [0.05, 0.006], [0.148, 0], [0.157, 0.012], [0.153, 0.4], [0.155, 0.8], [0.152, 1.2], [0.157, 1.538], [0.148, 1.55], [0.05, 1.544], [0, 1.538]]), 20, paper, GLATT, 0.0,
			func(u: float, p: Vector2) -> Color: return paper.lerp(Color("#a8793f"), clampf(0.55 * smoothstep(0.6, 0.77, absf(p.y - 0.775)) + 0.12 * sin(u * TAU * 3.0), 0.0, 0.7)))
		_paar(func(x: float) -> void:
			for i in 26:
				var a := i * 0.62
				var a2 := (i + 1) * 0.62
				var r0 := 0.045 + 0.1 * i / 26.0
				var r1 := 0.045 + 0.1 * (i + 1) / 26.0
				_strich(b, c + Vector3(x * 0.7775, cos(a) * r0, sin(a) * r0), c + Vector3(x * 0.7775, cos(a2) * r1, sin(a2) * r1), 0.009, Vector3(x, 0, 0), Color("#8a6236"))
			# Gedrechselte Griffe
			_dreh(b, _richt(c + Vector3(x * 0.77, 0, 0), Vector3(x, 0, 0)), _hoch([[0.075, 0], [0.085, 0.015], [0.075, 0.035], [0.05, 0.045], [0.046, 0.07], [0.062, 0.085], [0.062, 0.1], [0.045, 0.115]]), 12, Color("#7a4a28"), HOLZ, 0.15)
			_dreh(b, _richt(c + Vector3(x * 0.88, 0, 0), Vector3(x, 0, 0)), _hoch([[0.05, 0], [0.062, 0.012], [0.05, 0.028], [0.085, 0.05], [0.107, 0.095], [0.1, 0.14], [0.065, 0.175], [0.03, 0.19], [0.026, 0.2], [0, 0.21]]), 14, Color("#eab32c"), LACK, 0.65))
	# Schrift: Zeilen aus Runen, eine große Anfangsrune, unten ein Zierstrich
	var rune := ["0004 0422", "0004 0322 0220", "1014 0323", "0024 0420", "0004 2024 0420", "1014 0212", "000422", "04022420"]
	var r := _wuerfel(8)
	for row in 6:
		var t := 0.17 + row * 0.1
		var x := 0.62 if row > 1 else 0.36
		while x > (-0.6 if row != 5 else -0.05):
			if r.randf() < 0.17:
				x -= 0.045
				continue
			for line: String in (rune[r.randi() % 8] as String).split(" "):
				for i in range(0, line.length() - 2, 2):
					var p: Vector3 = blatt.call((x - int(line[i]) * 0.014) / 0.755, t - (int(line[i + 1]) - 2) * 0.0155)
					var q: Vector3 = blatt.call((x - int(line[i + 2]) * 0.014) / 0.755, t - (int(line[i + 3]) - 2) * 0.0155)
					var away := Vector3(0, 0.12 + 0.6 * t * t, -1).normalized()
					_strich(b, p + away * 0.009, q + away * 0.009, 0.0085, away, ink)
			x -= 0.052
	for q: Array in [[0.62, 0.13, 0.62, 0.31], [0.62, 0.13, 0.47, 0.13], [0.47, 0.13, 0.47, 0.31], [0.47, 0.31, 0.62, 0.31], [0.59, 0.29, 0.545, 0.15], [0.545, 0.15, 0.5, 0.29], [0.57, 0.23, 0.52, 0.23]]:
		var p: Vector3 = blatt.call(q[0] / 0.755, q[1])
		var s: Vector3 = blatt.call(q[2] / 0.755, q[3])
		_strich(b, p + Vector3(0, 0.002, -0.01), s + Vector3(0, 0.002, -0.01), 0.014, Vector3.FORWARD, Color("#b3262a"))
	# Siegel mit Band
	var seal: Vector3 = blatt.call(-0.55, 0.68)
	var up := Vector3(0, 0.5, -1).normalized()
	_paar(func(x: float) -> void: _rohr(b, [seal + up * 0.012, seal + up * 0.03 + Vector3(x * 0.03, -0.07, -0.02), seal + Vector3(x * 0.07, -0.13, -0.09)], [0.03, 0.03, 0.032], Color("#a81c2a"), STRICK, 0.0, 6, 3, 0.15, Callable(), Vector3.RIGHT))
	_dreh(b, _richt(seal + up * 0.008, up), _hoch([[0.078, 0], [0.086, 0.012], [0.078, 0.024], [0.06, 0.024], [0.056, 0.016], [0, 0.016]]), 14, Color("#c4202e"), LACK, 0.6)
	for i in 5:
		var side := up.cross(Vector3.RIGHT).normalized()
		var a := TAU * i * 2.0 / 5.0
		var c := TAU * (i + 1) * 2.0 / 5.0
		_strich(b, seal + up * 0.026 + (Vector3.RIGHT * sin(a) - side * cos(a)) * 0.042, seal + up * 0.026 + (Vector3.RIGHT * sin(c) - side * cos(c)) * 0.042, 0.009, up, Color("#7d101c"), 0.5)


func m_klimaanlage(b: M) -> void:
	for part: Array in [[Vector3(0, 0, 0), 1.0, 0.58, 0.36, 1.2, 1.0, 0.55], [Vector3(1.4, 0, 0.2), 0.8, 0.46, 0.29, 0.96, 0.8, 0.44]]:
		var before := b.place
		b.place = before * Transform3D(Basis.IDENTITY, part[0])
		var deep: float = part[1]
		var fy: float = part[2]
		var fr: float = part[3]
		var wide: float = part[4]
		var tall: float = part[5]
		var cy: float = part[6]
		var front := -deep * 0.5
		var shell := Color("#c3c8d4")
		var rost := func(s: Vector3) -> Color: return shell.darkened(0.22) if s.y < 0.0 else shell
		_block(b, Vector3(0, cy, 0.03), Vector3(wide - 0.02, tall, deep - 0.06), shell, LACK, 0.25, 0.03, Vector3.ZERO, rost)
		# Vorderblech mit runder Öffnung
		b.grid(1, 40, func(u: float, v: float) -> Vector3:
			var a := TAU * u
			var way := Vector2(cos(a), sin(a))
			var box := Vector2(wide * 0.5 - 0.02, tall * 0.5 - 0.02)
			var c := Vector2(0, cy - fy)
			var far := 9.0
			if absf(way.x) > 0.001:
				far = minf(far, box.x / absf(way.x))
			if absf(way.y) > 0.001:
				far = minf(far, (box.y + signf(way.y) * c.y) / absf(way.y))
			var p := way * lerpf(far, fr, v)
			return Vector3(-p.x, fy + p.y, front - 0.002), shell, LACK, 0.25, func(u: float, v: float) -> Color: return shell.darkened(0.2 * smoothstep(0.0, -1.0, sin(TAU * u)) * (1.0 - v)))
		_flaeche(b, range(20).map(func(i: int) -> Vector3: return Vector3(cos(TAU * i / 20.0) * fr, fy + sin(TAU * i / 20.0) * fr, front + 0.028)), Color("#171a26"), LACK, 0.1, Vector3.FORWARD)
		_ring(b, Vector3(0, fy, front - 0.012), fr + 0.012, 0.028, Vector3.BACK, Color("#2c3042"), LACK, 0.4, 28, Vector3.ONE, Callable(), 6)
		# Flügelrad
		b.move(3, before * (part[0] + Vector3(0, fy, front - 0.012)), 9.0, 0.3)
		for i in 5:
			var a0 := TAU * i / 5.0
			for side: float in [-1.0, 1.0]:
				b.inside = side > 0.0
				b.grid(3, 4, func(u: float, v: float) -> Vector3:
					var rad := lerpf(0.05, fr - 0.03, v)
					var a := a0 + (u - 0.5) * lerpf(0.75, 1.0, v) + 0.35 * v
					return Vector3(cos(a) * rad, fy + sin(a) * rad, front - 0.004 + (u - 0.5) * 0.03 * (1.3 - v) + side * 0.002), Color("#8d95a8"), LACK, 0.4, func(u: float, _v: float) -> Color: return Color("#737c90").lerp(Color("#b4bccb"), u))
			b.inside = false
		_dreh(b, _richt(Vector3(0, fy, front + 0.01), Vector3.FORWARD), _hoch([[0.075, 0], [0.075, 0.02], [0.05, 0.036], [0, 0.04]]), 12, Color("#4a5064"), LACK, 0.5)
		b.move(0)
		# Schutzgitter
		for i in 3:
			_ring(b, Vector3(0, fy, front - 0.036), fr * (0.32 + i * 0.29), 0.007, Vector3.BACK, Color("#5b6277"), LACK, 0.5, 24, Vector3.ONE, Callable(), 4)
		for i in 8:
			var a := TAU * (i + 0.5) / 8.0
			_stab(b, Vector3(cos(a) * 0.05, fy + sin(a) * 0.05, front - 0.036), Vector3(cos(a) * (fr + 0.012), fy + sin(a) * (fr + 0.012), front - 0.034), 0.007, 0.007, Color("#5b6277"), LACK, 0.5, 5, false)
		_niete(b, Vector3(0, fy, front - 0.034), Vector3.FORWARD, 0.055, Color("#3a3f52"), 10, 0.5)
		# Ecken, Lamellen, Deckel, Füße
		_paar(func(x: float) -> void:
			for y: float in [cy - tall * 0.5 + 0.05, cy + tall * 0.5 - 0.05]:
				_niete(b, Vector3(x * (wide * 0.5 - 0.055), y, front - 0.003), Vector3.FORWARD, 0.016)
			for i in 9:
				_block(b, Vector3(x * (wide * 0.5 - 0.006), cy - tall * 0.3 + i * tall * 0.075, 0.03), Vector3(0.022, tall * 0.045, deep * 0.62), shell.darkened(0.12), LACK, 0.2, 0.006, Vector3(0, 0, x * -0.5))
			_block(b, Vector3(x * wide * 0.417, 0.03, 0), Vector3(0.1, 0.06, deep * 0.96), Color("#1c1d2a"), GLATT, 0.1, 0.012))
		_block(b, Vector3(0, cy + tall * 0.5 - 0.012, 0.02), Vector3(wide, 0.024 + 0.02, deep - 0.05), shell.lightened(0.12), LACK, 0.3, 0.012)
		for i in 7:
			_strich(b, Vector3(-wide * 0.3, cy + tall * 0.5 + 0.0112, -deep * 0.24 + i * deep * 0.08), Vector3(wide * 0.3, cy + tall * 0.5 + 0.0112, -deep * 0.24 + i * deep * 0.08), 0.02, Vector3.UP, Color("#33384a"))
		# Typenschild und Rostfahnen
		var plate := Vector3(wide * 0.33, cy - tall * 0.42, front - 0.006)
		_flaeche(b, [plate + Vector3(0.12, -0.035, 0), plate + Vector3(-0.12, -0.035, 0), plate + Vector3(-0.12, 0.035, 0), plate + Vector3(0.12, 0.035, 0)], Color("#2f6fc0"), LACK, 0.5, Vector3.FORWARD)
		_schrift(b, "KLIMA", plate + Vector3(0, 0, -0.002), 0.04, Vector3.LEFT, Vector3.UP, Color.WHITE)
		var warn := Vector3(-wide * 0.4, cy - tall * 0.38, front - 0.006)
		_flaeche(b, [warn + Vector3(0.045, -0.035, 0), warn + Vector3(-0.045, -0.035, 0), warn + Vector3(0, 0.045, 0)], Color("#ffc21e"), LACK, 0.4, Vector3.FORWARD)
		_strich(b, warn + Vector3(0, 0.018, -0.002), warn + Vector3(0, -0.006, -0.002), 0.01, Vector3.FORWARD, Color("#17171f"))
		_strich(b, warn + Vector3(0, -0.02, -0.002), warn + Vector3(0, -0.024, -0.002), 0.01, Vector3.FORWARD, Color("#17171f"))
		b.place = before
	# Isolierte Leitungen zwischen den Geräten, Ventil
	_rohr(b, [Vector3(0.58, 0.3, 0.3), Vector3(0.72, 0.31, 0.32), Vector3(0.8, 0.26, 0.34), Vector3(0.95, 0.27, 0.36)], [0.034], Color("#2b2e3c"), GLATT, 0.1, 8, 4)
	_rohr(b, [Vector3(0.58, 0.42, 0.18), Vector3(0.7, 0.42, 0.18), Vector3(0.8, 0.36, 0.2), Vector3(0.95, 0.37, 0.22)], [0.022], Color("#c0703a"), LACK, 0.6, 8, 4)
	for x: float in [0.62, 0.9]:
		_ring(b, Vector3(x, 0.3 if x < 0.7 else 0.262, 0.3 if x < 0.7 else 0.355), 0.036, 0.01, Vector3.RIGHT, STAHL, LACK, 0.6, 10, Vector3.ONE, Callable(), 4)


func m_sonnenliege(b: M) -> void:
	var white := Color("#f3eee4")
	var teal := Color("#35b9dc")
	# Schirm: acht Bahnen, zwischen den Streben durchhängend, mit Volant
	var hub := Vector3(1.1, 0, 0)
	var haut := func(u: float, v: float) -> Vector3:
		var a := TAU * u
		var bay := 0.5 - 0.5 * cos(a * 8.0)
		var rad := lerpf(0.03, 1.09, v) * (1.0 - 0.035 * bay * v)
		return hub + Vector3(cos(a) * rad, 2.17 - 0.4 * pow(v, 1.45) - 0.035 * bay * sin(PI * minf(v * 1.1, 1.0)), sin(a) * rad)
	var bahn := func(u: float, v: float) -> Color:
		return (white if int(u * 8.0 - 0.001) % 2 == 0 else Color("#f7c566")).darkened(0.12 * v * v)
	for bay in 8:
		for side: float in [-1.0, 1.0]:
			b.inside = side < 0.0
			b.grid(5, 4, func(u: float, v: float) -> Vector3: return haut.call((bay + u) / 8.0, v) - Vector3(0, 0.0 if side > 0.0 else 0.008, 0), white, GLATT, 0.0, func(_u: float, v: float) -> Color: return (bahn.call((bay + 0.5) / 8.0, v) as Color).darkened(0.0 if side > 0.0 else 0.25))
			b.grid(1, 6, func(u: float, v: float) -> Vector3:
				var p: Vector3 = haut.call((bay + u) / 8.0, 1.0)
				var drop := 0.05 + 0.045 * absf(sin(PI * u * 2.0))
				return p + Vector3(0, -v * drop, 0) + (p - hub - Vector3.UP * p.y).normalized() * 0.004 * side, white, GLATT, 0.0, func(_u: float, v: float) -> Color: return (white if bay % 2 else Color("#f7c566")).darkened(0.1 * v))
	b.inside = false
	for i in 8:
		var a := TAU * i / 8.0
		var tip: Vector3 = haut.call(i / 8.0, 1.0)
		_stab(b, hub + Vector3(cos(a) * 0.04, 2.12, sin(a) * 0.04), tip - Vector3(0, 0.02, 0), 0.008, 0.008, Color("#c9b28a"), LACK, 0.2, 5, false)
		_stab(b, hub + Vector3(cos(a) * 0.04, 1.72, sin(a) * 0.04), hub + Vector3(cos(a) * 0.55, 1.985, sin(a) * 0.55), 0.007, 0.007, STAHL, LACK, 0.5, 5, false)
		_perle(b, tip - Vector3(0, 0.005, 0), 0.018, white, LACK, 0.4, 3, 5)
	_dreh(b, Transform3D(Basis.IDENTITY, hub), _hoch([[0, -0.02], [0.3, -0.02], [0.31, 0.0], [0.3, 0.05], [0.09, 0.09], [0.06, 0.12], [0.06, 0.3], [0.036, 0.31], [0.036, 2.13], [0.05, 2.14], [0.05, 2.17], [0.02, 2.18], [0.032, 2.2], [0, 2.225]]), 14, white, LACK, 0.35, func(_u: float, p: Vector2) -> Color: return Color("#b9b4c6") if p.y < 0.31 else white)
	_dreh(b, Transform3D(Basis.IDENTITY, hub + Vector3(0, 1.68, 0)), _hoch([[0.036, 0], [0.06, 0.01], [0.06, 0.07], [0.036, 0.08]]), 12, STAHL, LACK, 0.5)
	_stab(b, hub + Vector3(0, 1.15, -0.03), hub + Vector3(0, 1.15, -0.09), 0.025, 0.02, STAHL, LACK, 0.5, 8)
	_stab(b, hub + Vector3(0, 1.15, -0.085), hub + Vector3(0.09, 1.11, -0.085), 0.01, 0.01, STAHL, LACK, 0.5, 6)
	# Gestell
	_paar(func(x: float) -> void:
		_rohr(b, [Vector3(x * 0.345, 0.32, -0.74), Vector3(x * 0.345, 0.325, -0.3), Vector3(x * 0.345, 0.325, 0.45), Vector3(x * 0.345, 0.325, 0.62)], [0.026], white, LACK, 0.4, 8, 2)
		_rohr(b, [Vector3(x * 0.345, 0.33, 0.42), Vector3(x * 0.345, 0.62, 0.76), Vector3(x * 0.345, 0.95, 1.12)], [0.024], white, LACK, 0.4, 8, 2)
		for z: float in [-0.65, 0.42]:
			_stab(b, Vector3(x * 0.32, 0.0, z), Vector3(x * 0.34, 0.33, z), 0.028, 0.028, white, LACK, 0.4, 9)
			_stab(b, Vector3(x * 0.32, 0.0, z), Vector3(x * 0.321, 0.05, z), 0.036, 0.036, Color("#3a3d4c"), GLATT, 0.1, 9)
		_stab(b, Vector3(x * 0.345, 0.3, 0.6), Vector3(x * 0.345, 0.68, 0.84), 0.014, 0.014, STAHL, LACK, 0.5, 6)
		_niete(b, Vector3(x * 0.372, 0.33, 0.45), Vector3(x, 0, 0), 0.022, MESSING))
	for q: Array in [[0.325, -0.74], [0.18, 0.42], [0.18, -0.65], [0.95, 1.12]]:
		_stab(b, Vector3(-0.345, q[0], q[1]), Vector3(0.345, q[0], q[1]), 0.02, 0.02, white, LACK, 0.4, 7)
	# Polster in Kammern, mit Knöpfen
	var polster := func(at: Vector3, size: Vector3, turn: float, c: Color) -> void:
		_kasten(b, at, size, c, GLATT, 0.0, 0.42, 8, 16, Vector3(turn, 0, 0))
	for i in 5:
		polster.call(Vector3(0, 0.395, -0.65 + i * 0.235), Vector3(0.74, 0.1, 0.245), 0.0, teal if i % 2 == 0 else white)
		_paar(func(x: float) -> void: _niete(b, Vector3(x * 0.17, 0.44, -0.65 + i * 0.235), Vector3.UP, 0.018, Color("#1f7f9c"), 6, 0.2))
	for i in 4:
		var t := (i + 0.5) / 4.0
		polster.call(Vector3(0, lerpf(0.39, 0.99, t), lerpf(0.41, 1.1, t)), Vector3(0.74, 0.1, 0.24), -0.72, teal if i % 2 else white)
	_kasten(b, Vector3(0, 0.96, 0.955), Vector3(0.54, 0.12, 0.17), Color("#ff9f6b"), GLATT, 0.0, 0.6, 8, 14, Vector3(-0.72, 0, 0))
	# Eimer mit Henkel, Schaufel und Seestern
	var pail := Color("#e0487a")
	_dreh(b, Transform3D(Basis.IDENTITY, Vector3(0.85, 0, -0.6)), _hoch([[0, 0], [0.07, 0], [0.076, 0.01], [0.1, 0.21], [0.108, 0.215], [0.108, 0.235], [0.096, 0.235], [0.09, 0.19], [0, 0.2]]), 16, pail, LACK, 0.4, func(_u: float, p: Vector2) -> Color: return Color("#e9cf96") if p.x < 0.092 and p.y > 0.18 else (Color("#ffd35c") if p.y > 0.2 else pail))
	_rohr(b, [Vector3(0.745, 0.215, -0.6), Vector3(0.77, 0.28, -0.63), Vector3(0.85, 0.31, -0.65), Vector3(0.93, 0.28, -0.63), Vector3(0.955, 0.215, -0.6)], [0.008], white, LACK, 0.4, 5, 3)
	_stab(b, Vector3(0.87, 0.17, -0.58), Vector3(0.93, 0.35, -0.55), 0.012, 0.012, Color("#ffd35c"), LACK, 0.4, 6)
	_platte(b, Transform3D(Basis.from_euler(Vector3(-PI / 2.0, 0.3, 0)), Vector3(0.62, 0.012, -0.72)), range(10).map(func(i: int) -> Vector2: return Vector2.from_angle(TAU * i / 10.0) * (0.09 if i % 2 == 0 else 0.038)), 0.03, Color("#ff8a4c"), SAND, 0.0, 0.012)


func m_glutbecken(b: M) -> void:
	var iron := Color("#565c74")
	var edge := Color("#8a92a8")
	_dreh(b, Transform3D.IDENTITY, _hoch([[0, 0], [0.48, 0], [0.5, 0.015], [0.5, 0.07], [0.47, 0.09], [0.4, 0.1], [0.38, 0.14], [0.27, 0.2], [0.17, 0.27], [0.14, 0.33], [0.185, 0.37], [0.185, 0.41], [0.14, 0.45], [0.125, 0.55], [0.13, 0.72], [0.15, 0.82], [0.2, 0.86], [0.2, 0.9], [0.3, 0.96], [0.5, 1.07], [0.66, 1.2], [0.74, 1.32], [0.755, 1.33], [0.8, 1.35], [0.8, 1.46], [0.785, 1.5], [0.73, 1.5], [0.71, 1.47], [0.62, 1.38], [0, 1.34]]), 30, iron, LACK, 0.4,
		func(u: float, p: Vector2) -> Color: return (Color("#ff7a24").lerp(iron, smoothstep(0.45, 0.74, p.x)) if p.y > 1.33 and p.x < 0.72 else (edge if p.x > 0.76 else iron.darkened(0.12 * sin(u * TAU * 9.0) * sin(p.y * 40.0)))))
	for i in 16:
		var a := TAU * i / 16.0
		_niete(b, Vector3(cos(a) * 0.8, 1.405, sin(a) * 0.8), Vector3(cos(a), 0, sin(a)), 0.024, MESSING, 7)
	# Rippen an der Schale, Tragringe, Krallenfüße
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		var way := Vector3(cos(a), 0, sin(a))
		_rohr(b, [way * 0.19 + Vector3(0, 0.88, 0), way * 0.42 + Vector3(0, 1.01, 0), way * 0.67 + Vector3(0, 1.19, 0), way * 0.775 + Vector3(0, 1.34, 0)], [0.016, 0.02, 0.022, 0.016], edge, LACK, 0.5, 6, 2)
	for i in 4:
		var a := TAU * i / 4.0
		var way := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-sin(a), 0, cos(a))
		_niete(b, way * 0.7 + Vector3(0, 1.24, 0), (way - Vector3.UP * 0.4).normalized(), 0.055, edge, 8)
		_ring(b, way * 0.745 + Vector3(0, 1.17, 0), 0.075, 0.013, side.cross(Vector3.UP).normalized(), MESSING, LACK, 0.6, 14, Vector3.ONE, Callable(), 5)
		_rohr(b, [way.rotated(Vector3.UP, 0.78) * 0.2 + Vector3(0, 0.27, 0), way.rotated(Vector3.UP, 0.78) * 0.36 + Vector3(0, 0.2, 0), way.rotated(Vector3.UP, 0.78) * 0.47 + Vector3(0, 0.1, 0), way.rotated(Vector3.UP, 0.78) * 0.53 + Vector3(0, 0.025, 0)], [0.03, 0.045, 0.045, 0.028], edge, LACK, 0.45, 7, 2)
	# Glühende Kohlen
	var r := _wuerfel(5)
	for i in 22:
		var a := i * 2.4
		var rad := 0.6 * sqrt((i + 0.5) / 22.0)
		var s := r.randf_range(0.085, 0.13)
		var hot := i % 3 != 0
		b.blob(Vector3(cos(a) * rad, 1.4 + 0.07 * (1.0 - rad), sin(a) * rad), Vector3(s * 1.2, s, s) , Color("#ff6a1c") if hot else Color("#2c2026"), LACK if hot else FELS, -1.0 if hot else 0.0, 0.5, i, 0.42, func(_u: float, v: float) -> Color: return (Color("#ff9a30").lerp(Color("#b8280c"), smoothstep(0.3, 1.0, v)) if hot else Color("#5a2018").lerp(Color("#26202a"), smoothstep(0.2, 0.6, v))))
	var spots := [[0.0, 0.0, 0.88, 0.17, 14.0], [0.16, 0.0, 0.62, 0.13, 9.0], [0.08, 0.14, 0.58, 0.13, 10.0], [-0.08, 0.14, 0.56, 0.13, 11.0], [-0.16, 0.0, 0.54, 0.13, 12.0], [-0.08, -0.14, 0.76, 0.13, 13.0], [0.08, -0.14, 0.78, 0.13, 14.0]]
	for i in spots.size():
		var q: Array = spots[i]
		_flamme(b, Vector3(q[0] * 1.5, 1.4, q[1] * 1.5), q[2], q[3], q[4], i * 1.7, Vector3(-q[0], 0, -q[1]) * 0.7)


func m_antenne(b: M) -> void:
	var dark := Color("#3a3e52")
	var alu := Color("#d5dbe5")
	_block(b, Vector3(0, 0.07, 0), Vector3(0.9, 0.22, 0.9), Color("#86848f"), GLATT, 0.0, 0.04)
	_dreh(b, Transform3D(Basis.IDENTITY, Vector3(0, 0.18, 0)), _hoch([[0.2, 0], [0.2, 0.03], [0.17, 0.035], [0, 0.035]]), 12, STAHL, LACK, 0.5)
	for i in 6:
		var a := TAU * i / 6.0
		_niete(b, Vector3(cos(a) * 0.165, 0.213, sin(a) * 0.165), Vector3.UP, 0.022)
	# Gittermast
	var leg := func(i: int, y: float) -> Vector3:
		var a := TAU * i / 3.0 + 0.52
		var rad := lerpf(0.11, 0.055, y / 3.1)
		return Vector3(cos(a) * rad, y, sin(a) * rad)
	var mast := b.points.size()
	for i in 3:
		_stab(b, leg.call(i, 0.2), leg.call(i, 3.1), 0.014, 0.011, dark, LACK, 0.4, 6, false)
		for k in 14:
			var y := 0.22 + k * 0.2
			_stab(b, leg.call(i, y), leg.call((i + 1) % 3, y + 0.2), 0.007, 0.007, dark.lightened(0.1), LACK, 0.4, 4, false)
			if k % 2 == 0:
				_stab(b, leg.call(i, y), leg.call((i + 1) % 3, y), 0.007, 0.007, dark.lightened(0.1), LACK, 0.4, 4, false)
	_nur_nah(b, mast)
	_nur_fern(b, func(g: M) -> void: _stock(g, Vector3(0, 0.1, 0), Vector3(0, 3.2, 0), 0.08, dark, LACK))
	_dreh(b, Transform3D(Basis.IDENTITY, Vector3(0, 3.06, 0)), _hoch([[0, 0], [0.075, 0], [0.075, 0.035], [0.03, 0.05], [0.026, 1.24], [0.05, 1.25], [0.05, 1.29], [0, 1.3]]), 10, dark, LACK, 0.4)
	# Dipolreihe mit Isolatoren
	for i in 4:
		var w: float = [0.9, 1.2, 1.5, 1.8][i]
		var y := 3.2 + i * 0.3
		var start := b.points.size()
		_stab(b, Vector3(-w * 0.5, y, -0.035), Vector3(w * 0.5, y, -0.035), 0.013, 0.013, alu, LACK, 0.6, 7)
		_wichtig(b, start, 8.0)
		_block(b, Vector3(0, y, -0.02), Vector3(0.09, 0.07, 0.09), Color("#23263a"), LACK, 0.3, 0.012)
		_paar(func(x: float) -> void:
			_perle(b, Vector3(x * w * 0.5, y, -0.035), 0.022, Color("#f0554e"), LACK, 0.4, 3, 6)
			_dreh(b, _richt(Vector3(x * 0.055, y, -0.035), Vector3(x, 0, 0)), _hoch([[0.026, 0], [0.026, 0.02], [0.016, 0.03], [0.026, 0.04], [0.026, 0.06], [0.013, 0.07]]), 7, Color("#f2efe8"), LACK, 0.5))
	# Schüssel, schaut nach vorn oben
	var look := Vector3(0, 0.45, -1).normalized()
	var at := Vector3(0, 2.42, -0.2)
	var bowl: Array = []
	for i in 7:
		var t := i / 6.0
		bowl.append(Vector2(0.625 * t, 0.2 * t * t))
	_dreh(b, _richt(at, look), [Vector2(0, -0.022)] + bowl.slice(1).map(func(p: Vector2) -> Vector2: return p + Vector2(0.006, -0.02)) + [Vector2(0.638, 0.195), Vector2(0.625, 0.205)], 24, Color("#c9cfda"), LACK, 0.35)
	var back: Array = bowl.duplicate()
	back.reverse()
	_dreh(b, _richt(at, look), back, 24, Color("#f3f4f7"), LACK, 0.3, func(u: float, p: Vector2) -> Color: return Color("#f6f7fa").darkened(0.1 * float(int(u * 24.0) % 6 == 0) + 0.14 * smoothstep(0.35, 0.0, p.x)))
	var lnb := at + look * 0.5
	var lay := _richt(at, look)
	for i in 3:
		var a := TAU * i / 3.0 + PI / 2.0
		_stab(b, lay * Vector3(cos(a) * 0.52, 0.14, sin(a) * 0.52), lnb, 0.009, 0.009, dark, LACK, 0.4, 5, false)
	_dreh(b, _richt(lnb - look * 0.06, look), _hoch([[0, 0], [0.05, 0], [0.055, 0.02], [0.035, 0.05], [0.035, 0.1], [0.055, 0.12], [0.055, 0.15], [0, 0.16]]), 10, Color("#e23640"), LACK, 0.5)
	_stab(b, at - look * 0.02, Vector3(0, 2.36, -0.03), 0.05, 0.05, dark, LACK, 0.4, 9)
	_block(b, Vector3(0, 2.36, 0), Vector3(0.2, 0.18, 0.18), dark, LACK, 0.4, 0.02)
	# Kabel, Schaltkasten
	_rohr(b, [Vector3(0.02, 2.3, -0.09), Vector3(0.09, 2.0, -0.08), Vector3(0.08, 1.2, -0.09), Vector3(0.1, 0.6, -0.12), Vector3(0.1, 0.45, -0.2)], [0.011], Color("#17181f"), GLATT, 0.2, 5, 3)
	_block(b, Vector3(0.1, 0.36, -0.25), Vector3(0.3, 0.36, 0.16), Color("#dfe3ea"), LACK, 0.4, 0.02)
	_block(b, Vector3(0.1, 0.36, -0.332), Vector3(0.25, 0.3, 0.012), Color("#c5ccd8"), LACK, 0.4, 0.006)
	for i in 4:
		_strich(b, Vector3(0.18, 0.27 + i * 0.025, -0.34), Vector3(0.02, 0.27 + i * 0.025, -0.34), 0.009, Vector3.FORWARD, Color("#3a3e52"))
	_niete(b, Vector3(0.17, 0.46, -0.338), Vector3.FORWARD, 0.014, Color("#6dff9a"), 6, -1.0)
	_niete(b, Vector3(0.13, 0.46, -0.338), Vector3.FORWARD, 0.014, Color("#ffd23a"), 6, -1.0)
	# Abspannung mit Spannschloss und Bodenanker
	for a: float in [0.0, TAU / 3.0, -TAU / 3.0]:
		var foot := Vector3(cos(a), 0, sin(a)) * 0.98 + Vector3(0, 0.05, 0)
		var top := Vector3(0, 2.8, 0) + Vector3(cos(a), 0, sin(a)) * 0.05
		var start := b.points.size()
		_stab(b, top, foot, 0.006, 0.006, Color("#4a4e60"), LACK, 0.4, 4, false)
		_wichtig(b, start, 10.0)
		var way := (top - foot).normalized()
		_stab(b, foot + way * 0.12, foot + way * 0.28, 0.018, 0.018, STAHL, LACK, 0.6, 6)
		_dreh(b, Transform3D(Basis.IDENTITY, foot - Vector3(0, 0.09, 0)), _hoch([[0.032, 0], [0.032, 0.06], [0.015, 0.075], [0.015, 0.11], [0, 0.115]]), 7, Color("#5c6074"), LACK, 0.4)
	# Warnlicht
	_dreh(b, Transform3D(Basis.IDENTITY, Vector3(0, 4.33, 0)), _hoch([[0.07, 0], [0.07, 0.03], [0.05, 0.035]]), 10, dark, LACK, 0.4)
	b.move(13, b.place * Vector3(0, 4.45, 0), 2.2, 1.0)
	_dreh(b, Transform3D(Basis.IDENTITY, Vector3(0, 4.36, 0)), _hoch([[0.07, 0], [0.09, 0.03], [0.095, 0.08], [0.07, 0.15], [0.035, 0.18], [0, 0.19]]), 12, Color("#ff3a4a"), LACK, -1.0)
	b.move(0)


