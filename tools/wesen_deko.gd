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
	fern = {}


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
	var start := b.points.size()
	var dirs: Array[Vector3] = [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]
	for d in dirs:
		for code in 8:
			var s := Vector3(1 if code & 1 else -1, 1 if code & 2 else -1, 1 if code & 4 else -1)
			b._add(s * h - (s - d * absf(s.dot(d))) * e if s.dot(d) > 0.0 else Vector3.ZERO, d, M.shade(tint.call(s) if tint.is_valid() else c, gloss), skin)
	for f in 6:
		var own: Array = range(8).filter(func(k: int) -> bool: return bool(k & (1 << (f / 2))) == (f % 2 == 0))
		b.corners.append_array([start + f * 8 + own[0], start + f * 8 + own[1], start + f * 8 + own[2], start + f * 8 + own[1], start + f * 8 + own[3], start + f * 8 + own[2]])
		for g in range(f + 1, 6):
			if g / 2 == f / 2:
				continue
			var both: Array = own.filter(func(k: int) -> bool: return bool(k & (1 << (g / 2))) == (g % 2 == 0))
			b.corners.append_array([start + f * 8 + both[0], start + f * 8 + both[1], start + g * 8 + both[0], start + f * 8 + both[1], start + g * 8 + both[1], start + g * 8 + both[0]])
	for k in 8:
		b.corners.append_array([start + (0 if k & 1 else 1) * 8 + k, start + (2 if k & 2 else 3) * 8 + k, start + (4 if k & 4 else 5) * 8 + k])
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


