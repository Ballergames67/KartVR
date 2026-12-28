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
	# Was _nur_fern baut, kommt zu diesen Zahlen dazu; die Summe bleibt bei höchstens 450.
	fern = {antenne = 380, getraenkeautomat = 296, waffenstaender = 370, haengebruecke = 40, hologramm = 10, miniplanet = 300, glutbecken = 280, buecherreihe = 10, buchstapel = 10, sauerstofftanks = 100, zuckerstange = 175, zuckerwatte = 250, sonnenliege = 424}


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
	var start := b.points.size()
	for letter in text:
		var code: String = ZEICHEN.get(letter, ZIFFERN.get(letter, ""))
		for line in code.split(" ", false):
			for i in range(0, line.length() - 2, 2):
				var p := mid + right * (x + int(line[i])) * one + up * (int(line[i + 1]) - 2.0) * one
				var q := mid + right * (x + int(line[i + 2])) * one + up * (int(line[i + 3]) - 2.0) * one
				_strich(b, p, q if p != q else q + right * h * 0.02, h * w, n, c, gloss, skin)
		x += 3.0
	_nur_nah(b, start)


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


## Flamme: geschwungener Mantel von Weißgelb unten nach Rot, dazu kleine helle Zungen am Fuß. Flackert um den Fuß.
func _flamme(b: M, at: Vector3, h: float, r: float, speed: float, shift: float, biegen := Vector3.ZERO) -> void:
	b.move(10, b.place * at, speed, 0.15, shift)
	var side := Vector3(cos(shift), 0, sin(shift)) * r * 0.55
	_rohr(b, [at, at + Vector3(0, h * 0.18, 0) + side * 0.5, at + Vector3(0, h * 0.45, 0) + side * 0.2 + biegen * 0.3, at + Vector3(0, h * 0.72, 0) - side * 0.5 + biegen * 0.7, at + Vector3(0, h, 0) + side * 0.3 + biegen], [r * 0.75, r, r * 0.72, r * 0.34, 0.003], Color.WHITE, LACK, -1.0, 9, 2, 1.0,
		func(_u: float, v: float) -> Color: return Color("#fff0a0").lerp(Color("#ffb428"), smoothstep(0.1, 0.35, v)).lerp(Color("#ff5a14"), smoothstep(0.38, 0.75, v)).lerp(Color("#d8260c"), smoothstep(0.8, 1.0, v)))
	for i in 3:
		var a := shift + TAU * i / 3.0
		var out_ := Vector3(cos(a), 0, sin(a)) * r
		_rohr(b, [at + out_ * 0.75, at + out_ * 1.05 + Vector3(0, h * 0.14, 0), at + out_ * 0.85 + Vector3(0, h * (0.32 + 0.07 * i), 0) + biegen * 0.2], [r * 0.3, r * 0.34, 0.003], Color.WHITE, LACK, -1.0, 6, 2, 1.0,
			func(_u: float, v: float) -> Color: return Color("#fff6c0").lerp(Color("#ffc638"), smoothstep(0.2, 0.7, v)).lerp(Color("#ff8a1e"), smoothstep(0.75, 1.0, v)))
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
	_nur_nah(b, 0)
	_nur_fern(b, func(g: M) -> void:
		_paar(func(x: float) -> void:
			_quader(g, Vector3(x, 0.86, 0), Vector3(0.13, 1.72, 0.13), Color("#5d3c22"), HOLZ)
			_quader(g, Vector3(x, 0.05, -0.045), Vector3(0.24, 0.1, 0.25), Color("#54341d"), HOLZ))
		for y: float in [0.5, 1.35]:
			_quader(g, Vector3(0, y, -0.01), Vector3(2.3, 0.1, 0.09), wood.darkened(0.1), HOLZ))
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
		var kasten := b.points.size()
		var ort := b.place
		_block(b, Vector3(0, 1.05, 0.12), Vector3(1.05, 1.98, 0.6), body, LACK, 0.55, 0.05, Vector3.ZERO, func(s: Vector3) -> Color: return body.darkened(0.25 if s.y < 0.0 else 0.0))
		_paar(func(x: float) -> void: _block(b, Vector3(x * 0.475, 1.05, -0.3), Vector3(0.1, 1.98, 0.26), body, LACK, 0.55, 0.03, Vector3.ZERO, func(s: Vector3) -> Color: return body.darkened(0.25 if s.y < 0.0 else 0.0)))
		_block(b, Vector3(0, 0.51, -0.29), Vector3(0.9, 0.86, 0.24), body, LACK, 0.55, 0.02, Vector3.ZERO, func(s: Vector3) -> Color: return body.darkened(0.2 if s.y < 0.0 else 0.0))
		_block(b, Vector3(0, 2.01, -0.015), Vector3(1.05, 0.13, 0.83), body, LACK, 0.55, 0.035)
		_block(b, Vector3(0, 1.99, -0.003), Vector3(1.075, 0.055, 0.87), glow, LACK, -1.0, 0.02)
		_block(b, Vector3(0, 0.045, 0), Vector3(0.96, 0.09, 0.74), Color("#1b1c28"), BLECH, 0.0, 0.01)
		_nur_nah(b, kasten)
		_nur_fern(b, func(g: M) -> void:
			g.place = ort
			_quader(g, Vector3(0, 1.08, 0.12), Vector3(1.05, 1.98, 0.6), body, LACK, 0.55)
			_paar(func(x: float) -> void: _quader(g, Vector3(x * 0.475, 1.08, -0.3), Vector3(0.1, 1.98, 0.26), body, LACK, 0.55))
			_quader(g, Vector3(0, 0.515, -0.29), Vector3(0.9, 0.85, 0.24), body, LACK, 0.55)
			_quader(g, Vector3(0, 1.985, -0.003), Vector3(1.075, 0.06, 0.87), glow, LACK, -1.0)
			_quader(g, Vector3(0, 0.05, 0), Vector3(0.96, 0.1, 0.74), Color("#1b1c28"), LACK, 0.0)
			g.place = Transform3D.IDENTITY)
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
		var fach := b.points.size()
		var platz := b.place
		_block(b, Vector3(0, 0.5, -0.415), Vector3(0.74, 0.26, 0.03), Color("#c7ced9"), LACK, 0.7, 0.012)
		_block(b, Vector3(0, 0.5, -0.43), Vector3(0.68, 0.2, 0.02), Color("#15161f"), LACK, 0.3, 0.006)
		_block(b, Vector3(0, 0.515, -0.44), Vector3(0.64, 0.15, 0.014), Color("#2c3044"), LACK, 0.6, 0.006, Vector3(0.12, 0, 0))
		_block(b, Vector3(0, 0.455, -0.455), Vector3(0.24, 0.022, 0.022), STAHL, LACK, 0.7, 0.006)
		_nur_nah(b, fach)
		_nur_fern(b, func(g: M) -> void:
			g.place = platz
			_flaeche(g, [Vector3(0.36, 0.38, -0.425), Vector3(-0.36, 0.38, -0.425), Vector3(-0.36, 0.62, -0.425), Vector3(0.36, 0.62, -0.425)], Color("#262938"), LACK, 0.4, Vector3.FORWARD)
			g.place = Transform3D.IDENTITY)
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
			var leg := b.points.size()
			_stab(b, Vector3(x * 0.32, 0.0, z), Vector3(x * 0.34, 0.33, z), 0.028, 0.028, white, LACK, 0.4, 9)
			_stab(b, Vector3(x * 0.32, 0.0, z), Vector3(x * 0.321, 0.05, z), 0.036, 0.036, Color("#3a3d4c"), GLATT, 0.1, 9)
			_nur_nah(b, leg)
			_nur_fern(b, func(g: M) -> void: _stab(g, Vector3(x * 0.32, 0.0, z), Vector3(x * 0.34, 0.33, z), 0.034, 0.034, white, LACK, 0.4, 3, false))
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
	_dreh(b, Transform3D(Basis.IDENTITY, Vector3(0.85, 0, -0.6)), _hoch([[0, 0], [0.07, 0], [0.076, 0.01], [0.0985, 0.198], [0.1, 0.21], [0.108, 0.215], [0.108, 0.235], [0.096, 0.235], [0.09, 0.19], [0, 0.2]]), 16, pail, LACK, 0.4, func(_u: float, p: Vector2) -> Color: return Color("#e9cf96") if p.x < 0.097 and p.y > 0.18 else (Color("#ffd35c") if p.y > 0.205 else pail))
	_rohr(b, [Vector3(0.745, 0.215, -0.6), Vector3(0.77, 0.28, -0.63), Vector3(0.85, 0.31, -0.65), Vector3(0.93, 0.28, -0.63), Vector3(0.955, 0.215, -0.6)], [0.008], white, LACK, 0.4, 5, 3)
	_stab(b, Vector3(0.87, 0.17, -0.58), Vector3(0.93, 0.35, -0.55), 0.012, 0.012, Color("#ffd35c"), LACK, 0.4, 6)
	_platte(b, Transform3D(Basis.from_euler(Vector3(-PI / 2.0, 0.3, 0)), Vector3(0.62, 0.012, -0.72)), range(10).map(func(i: int) -> Vector2: return Vector2.from_angle(TAU * i / 10.0) * (0.09 if i % 2 == 0 else 0.038)), 0.03, Color("#ff8a4c"), SAND, 0.0, 0.012)


func m_glutbecken(b: M) -> void:
	var iron := Color("#565c74")
	var edge := Color("#8a92a8")
	var start := b.points.size()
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
	_nur_nah(b, start)
	_nur_fern(b, func(g: M) -> void: _dreh(g, Transform3D.IDENTITY, _hoch([[0.5, 0], [0.48, 0.1], [0.15, 0.3], [0.135, 0.72], [0.2, 0.88], [0.66, 1.2], [0.8, 1.36], [0.79, 1.5], [0.7, 1.46], [0, 1.4]]), 10, iron, LACK, 0.4,
		func(_u: float, p: Vector2) -> Color: return Color("#ff7a24") if p.x < 0.72 and p.y > 1.38 else (edge if p.x > 0.76 else iron)))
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


## Ausgefüllter Leuchtstoffschlauch auf Haltern.
func _neon(b: M, way: Array, r: float, c: Color, fein := 1) -> void:
	_rohr(b, way, [r], c, LACK, -1.0, 7, fein, 1.0, func(u: float, _v: float) -> Color: return c.lerp(Color.WHITE, 0.45 * maxf(0.0, -sin(TAU * u))))


func m_neonschild(b: M) -> void:
	var metal := Color("#3a3f5c")
	var board := Color("#1c1d42")
	_block(b, Vector3(0, 2.3, 0.01), Vector3(2.6, 1.5, 0.12), board, LACK, 0.35, 0.03)
	# Rahmenprofil, Blechfugen, Schrauben
	_paar(func(s: float) -> void:
		_block(b, Vector3(0, 2.3 + s * 0.735, 0), Vector3(2.62, 0.07, 0.19), metal, LACK, 0.5, 0.018)
		_block(b, Vector3(s * 1.285, 2.3, 0), Vector3(0.07, 1.5, 0.19), metal, LACK, 0.5, 0.018)
		_strich(b, Vector3(s * 0.43, 1.61, -0.0515), Vector3(s * 0.43, 2.99, -0.0515), 0.012, Vector3.FORWARD, Color("#0e0f26"), 0.2)
		for y: float in [1.68, 2.3, 2.92]:
			for x: float in [0.39, 0.47, 1.2]:
				_niete(b, Vector3(s * x, y, -0.05), Vector3.FORWARD, 0.016, Color("#6a7196"))
		for t: float in [-1.0, 1.0]:
			_block(b, Vector3(s * 1.24, 2.3 + t * 0.69, -0.02), Vector3(0.18, 0.18, 0.17), metal.lightened(0.12), LACK, 0.5, 0.02)
			_niete(b, Vector3(s * 1.24, 2.3 + t * 0.69, -0.105), Vector3.FORWARD, 0.03, MESSING))
	# Doppelter Leuchtrahmen
	for part: Array in [[1.40, 0.8, 0.034, Color("#4fe0ff")], [1.12, 0.57, 0.016, Color("#ff5ac8")]]:
		var way: Array = []
		var c := 0.2
		for q: Array in [[1, 1], [-1, 1], [-1, -1], [1, -1]]:
			for k in 4:
				var a := (k / 3.0) * PI / 2.0 + (0.0 if q == [1, 1] else (PI / 2.0 if q == [-1, 1] else (PI if q == [-1, -1] else -PI / 2.0)))
				way.append(Vector3(q[0] * (part[0] - c) + cos(a) * c, 2.32 + q[1] * (part[1] - c) + sin(a) * c, -0.125 if part[2] > 0.02 else -0.075))
		way.append(way[0])
		var start := b.points.size()
		_neon(b, way, part[2], part[3])
		if part[2] < 0.02:
			_nur_nah(b, start)
	for x: float in [-0.95, -0.3, 0.3, 0.95]:
		_paar(func(s: float) -> void: _block(b, Vector3(x, 2.32 + s * 0.8, -0.1), Vector3(0.05, 0.1, 0.05), Color("#c9cfe0"), LACK, 0.5, 0.012))
	# Drei Winkel: innen gefüllt, außen Schlauch
	for q: Array in [[0.52, Color("#5af39a")], [-0.03, Color("#ffe05a")], [-0.58, Color("#ff48bc")]]:
		var x: float = q[0]
		var c: Color = q[1]
		var form := _hoch([[0.275, 0.0], [0.03, 0.3], [-0.24, 0.3], [0.005, 0.0], [-0.24, -0.3], [0.03, -0.3]])
		_platte(b, Transform3D(Basis.IDENTITY, Vector3(x, 2.3, -0.075)), form.map(func(p: Vector2) -> Vector2: return p * 0.82 + Vector2(0.004, 0)), 0.04, c.darkened(0.35), LACK, -1.0, 0.008)
		var way: Array = form.map(func(p: Vector2) -> Vector3: return Vector3(x + p.x * 0.97, 2.3 + p.y * 0.97, -0.125))
		way.append(way[0])
		for i in 6:
			_stab(b, way[i], way[i + 1], 0.019, 0.019, c.lightened(0.15), LACK, -1.0, 6, false)
			_perle(b, way[i], 0.02, c.lightened(0.15), LACK, -1.0, 3, 6)
	# Pfosten mit Fuß, Schellen, Streben, Trafo mit Kabeln
	_paar(func(s: float) -> void:
		_stab(b, Vector3(s * 0.9, -0.03, 0.02), Vector3(s * 0.9, 1.64, 0.02), 0.06, 0.055, metal, LACK, 0.45, 12)
		_dreh(b, Transform3D(Basis.IDENTITY, Vector3(s * 0.9, -0.04, -0.03)), _hoch([[0.125, 0], [0.125, 0.04], [0.09, 0.055], [0.07, 0.12], [0.06, 0.14]]), 12, metal.darkened(0.2), LACK, 0.4)
		for i in 4:
			var a := TAU * (i + 0.5) / 4.0
			_niete(b, Vector3(s * 0.9 + cos(a) * 0.1, 0.0, -0.03 + sin(a) * 0.1), Vector3.UP, 0.016)
		for y: float in [0.5, 1.1]:
			_dreh(b, Transform3D(Basis.IDENTITY, Vector3(s * 0.9, y, 0.02)), _hoch([[0.058, -0.03], [0.07, -0.024], [0.07, 0.024], [0.058, 0.03]]), 12, Color("#ff5ac8") if y > 1.0 else STAHL, LACK, -1.0 if y > 1.0 else 0.5)
		_stab(b, Vector3(s * 0.88, 1.12, 0.03), Vector3(s * 0.45, 1.58, 0.03), 0.022, 0.022, metal, LACK, 0.45, 7)
		_rohr(b, [Vector3(s * 0.3, 1.58, 0.05), Vector3(s * 0.45, 1.4, 0.06), Vector3(s * 0.75, 1.3, 0.05), Vector3(s * 0.86, 1.15, 0.05)], [0.013], Color("#14151f"), GLATT, 0.2, 5, 3))
	_block(b, Vector3(0, 1.62, 0.02), Vector3(0.62, 0.16, 0.13), Color("#5a6080"), LACK, 0.4, 0.02)
	for i in 5:
		_strich(b, Vector3(0.2 - i * 0.05, 1.58, -0.0465), Vector3(0.2 - i * 0.05, 1.66, -0.0465), 0.016, Vector3.FORWARD, Color("#191a2c"))
	_niete(b, Vector3(-0.2, 1.62, -0.044), Vector3.FORWARD, 0.018, Color("#6dff9a"), 8, -1.0)
	_niete(b, Vector3(-0.26, 1.62, -0.044), Vector3.FORWARD, 0.018, Color("#ff5a4a"), 8, -1.0)
	for i in 4:
		_block(b, Vector3(0, 1.85 + i * 0.3, 0.085), Vector3(2.3, 0.05, 0.03), metal, LACK, 0.4, 0.01)


func m_neonlaterne(b: M) -> void:
	var navy := Color("#34356e")
	var cyan := Color("#5ae8ff")
	var pink := Color("#ff4fc4")
	# Mast mit Kanneluren
	_dreh(b, Transform3D.IDENTITY, _hoch([[0, 0], [0.27, 0], [0.28, 0.02], [0.28, 0.07], [0.25, 0.1], [0.2, 0.12], [0.17, 0.2], [0.15, 0.24], [0.14, 0.62], [0.15, 0.65], [0.15, 0.7], [0.12, 0.74], [0.085, 0.8]]), 18, navy, LACK, 0.5, func(_u: float, p: Vector2) -> Color: return navy.darkened(0.35 * smoothstep(0.4, 0.0, p.y)))
	b.grid(6, 24, func(u: float, v: float) -> Vector3:
		var a := TAU * u
		var rad := lerpf(0.085, 0.058, v) * (1.0 if roundi(u * 24.0) % 2 == 0 else 0.86)
		return Vector3(cos(a) * rad, lerpf(0.78, 4.18, v), sin(a) * rad), navy, LACK, 0.5)
	for i in 6:
		var a := TAU * (i + 0.5) / 6.0
		_niete(b, Vector3(cos(a) * 0.235, 0.105, sin(a) * 0.235), Vector3.UP, 0.024)
	# Wartungsklappe
	_block(b, Vector3(0, 0.43, -0.142), Vector3(0.13, 0.28, 0.02), navy.lightened(0.12), LACK, 0.5, 0.008)
	_niete(b, Vector3(0.035, 0.52, -0.152), Vector3.FORWARD, 0.01, STAHL)
	_platte(b, Transform3D(Basis.IDENTITY, Vector3(0, 0.42, -0.155)), _hoch([[0.02, 0.07], [-0.036, -0.012], [-0.006, -0.008], [-0.016, -0.07], [0.036, 0.016], [0.006, 0.012]]), 0.01, Color("#ffd23a"), LACK, -1.0, 0.002)
	# Leuchtringe in Fassungen
	for y: float in [1.4, 1.7, 2.0]:
		_ring(b, Vector3(0, y, 0), 0.098, 0.028, Vector3.UP, pink, LACK, -1.0, 20, Vector3.ONE, func(_u: float, v: float) -> Color: return pink.lerp(Color.WHITE, 0.4 * maxf(0.0, cos(TAU * v))), 7)
		_paar(func(s: float) -> void: _dreh(b, Transform3D(Basis.IDENTITY, Vector3(0, y + s * 0.045, 0)), _hoch([[0.075, -0.018], [0.108, -0.012], [0.108, 0.012], [0.075, 0.018]]), 14, STAHL, LACK, 0.6))
	for i in 3:
		_neon(b, [Vector3(0, 2.2, -0.082), Vector3(0, 2.9, -0.08), Vector3(0, 3.6, -0.074)] if i == 0 else [Vector3(0.078 * (1 if i == 1 else -1), 2.3, 0.03), Vector3(0.07 * (1 if i == 1 else -1), 3.3, 0.025)], 0.011, cyan if i == 0 else pink)
	# Arm mit Verstrebung
	_dreh(b, Transform3D(Basis.IDENTITY, Vector3(0, 4.14, 0)), _hoch([[0.06, 0], [0.085, 0.02], [0.085, 0.09], [0.06, 0.11]]), 14, STAHL, LACK, 0.6)
	_rohr(b, [Vector3(0, 4.15, 0), Vector3(0, 4.45, -0.02), Vector3(0, 4.7, -0.2), Vector3(0, 4.795, -0.5), Vector3(0, 4.8, -0.95)], [0.058, 0.055, 0.05, 0.045, 0.04], navy, LACK, 0.5, 10, 4)
	_rohr(b, [Vector3(0, 4.18, -0.05), Vector3(0, 4.34, -0.22), Vector3(0, 4.62, -0.4), Vector3(0, 4.76, -0.62)], [0.016], STAHL, LACK, 0.6, 6, 3)
	_ring(b, Vector3(0, 4.52, -0.235), 0.07, 0.012, Vector3.RIGHT, pink, LACK, -1.0, 14, Vector3.ONE, Callable(), 5)
	# Leuchtenkopf mit Kühlrippen, Leuchtfeld aus einzelnen Punkten
	_block(b, Vector3(0, 4.755, -1.0), Vector3(0.36, 0.08, 0.8), navy.lightened(0.05), LACK, 0.5, 0.035)
	for i in 7:
		_block(b, Vector3(0, 4.81, -1.24 + i * 0.07), Vector3(0.22, 0.05, 0.022), STAHL.darkened(0.15), LACK, 0.5, 0.006)
	_block(b, Vector3(0, 4.7, -1.0), Vector3(0.33, 0.055, 0.78), cyan, LACK, -1.0, 0.024)
	for i in 10:
		_paar(func(x: float) -> void: _niete(b, Vector3(x * 0.075, 4.674, -1.32 + i * 0.071), Vector3.DOWN, 0.026, Color("#f2ffff"), 6, -1.0))
	_niete(b, Vector3(0, 4.76, -1.4), Vector3.FORWARD, 0.022, Color("#ff5a4a"), 8, -1.0)
	_dreh(b, Transform3D(Basis.IDENTITY, Vector3(0, 4.76, -0.68)), _hoch([[0.05, 0], [0.05, 0.05], [0.035, 0.08], [0, 0.09]]), 10, Color("#8fe9ff"), LACK, 0.9)
	# Aufkleber
	_flaeche(b, [Vector3(0.05, 1.05, -0.0835), Vector3(-0.05, 1.05, -0.0835), Vector3(-0.05, 1.2, -0.083), Vector3(0.05, 1.2, -0.083)], Color("#ffd23a"), LACK, 0.4, Vector3.FORWARD)
	_schrift(b, "07", Vector3(0, 1.125, -0.086), 0.08, Vector3.LEFT, Vector3.UP, Color("#191a2c"))


func m_hologramm(b: M) -> void:
	var navy := Color("#26286a")
	var cyan := Color("#49d2ff")
	var pink := Color("#ff4fc4")
	var start := b.points.size()
	# Projektor: Sockel in Stufen, Leuchtring, Linse, Felder
	_dreh(b, Transform3D.IDENTITY, _hoch([[0, 0], [2.2, 0], [2.2, 0.1], [2.12, 0.16], [2.08, 0.4], [1.95, 0.5], [1.95, 0.56], [1.78, 0.6], [1.75, 0.68], [1.55, 0.7], [1.5, 0.62], [0.9, 0.56], [0.85, 0.62], [0.6, 0.66], [0, 0.7]]), 36, navy, LACK, 0.5,
		func(_u: float, p: Vector2) -> Color: return Color("#1b1c4a") if p.x < 1.52 and p.x > 0.87 else (cyan.darkened(0.2) if p.x < 0.62 else navy.lightened(0.08 * float(p.y > 0.45))))
	_ring(b, Vector3(0, 0.66, 0), 1.65, 0.045, Vector3.UP, cyan, LACK, -1.0, 36, Vector3.ONE, Callable(), 5)
	_dreh(b, Transform3D(Basis.IDENTITY, Vector3(0, 0.62, 0)), _hoch([[0.8, 0], [0.72, 0.06], [0.45, 0.11], [0, 0.14]]), 20, Color("#9ff0ff"), LACK, -1.0, func(_u: float, p: Vector2) -> Color: return cyan.lerp(Color.WHITE, smoothstep(0.75, 0.1, p.x)))
	for i in 12:
		var a := TAU * i / 12.0
		var before := b.place
		b.place = before * Transform3D(Basis(Vector3.UP, a), Vector3.ZERO)
		_block(b, Vector3(0, 0.28, -2.08), Vector3(0.62, 0.2, 0.06), Color("#3b3e8c"), LACK, 0.5, 0.02, Vector3(-0.17, 0, 0))
		if i % 2 == 0:
			_block(b, Vector3(0, 0.285, -2.115), Vector3(0.42, 0.05, 0.02), pink if i % 4 == 0 else cyan, LACK, -1.0, 0.008, Vector3(-0.17, 0, 0))
		else:
			for k in 4:
				_strich(b, Vector3(0.15 - k * 0.1, 0.23, -2.118), Vector3(0.15 - k * 0.1, 0.34, -2.1), 0.035, Vector3(0, 0.17, -1).normalized(), Color("#14153a"))
		_niete(b, Vector3(0.36, 0.05, -2.13), Vector3(0.2, 0, -1).normalized(), 0.035, STAHL)
		b.place = before
	# Lichtfäden vom Projektor zum Bild
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		_stab(b, Vector3(cos(a) * 0.7, 0.68, sin(a) * 0.7), Vector3(cos(a) * 1.5, 2.2, sin(a) * 1.5), 0.014, 0.006, Color("#8feaff"), LACK, -1.0, 4, false)
	var spin := [2, Vector3(0, 4.2, 0), 0.8, 0.3, 0.0]
	_los(b, spin)
	# Kreisende Ringe mit Teilstrichen
	for q: Array in [[5.6, 2.38], [1.6, 2.18]]:
		_ring(b, Vector3(0, q[0], 0), q[1], 0.042, Vector3.UP, pink, LACK, -1.0, 36, Vector3.ONE, Callable(), 5)
		for i in 24:
			var a := TAU * i / 24.0
			var way := Vector3(cos(a), 0, sin(a))
			_stab(b, way * (q[1] - (0.22 if i % 6 == 0 else 0.13)) + Vector3(0, q[0], 0), way * (q[1] - 0.04) + Vector3(0, q[0], 0), 0.014, 0.014, pink.lightened(0.3), LACK, -1.0, 4, false)
	_nur_nah(b, start)
	_nur_fern(b, func(g: M) -> void:
		g.move(0)
		_dreh(g, Transform3D.IDENTITY, _hoch([[2.2, 0], [2.2, 0.12], [1.95, 0.54], [1.72, 0.68], [0, 0.66]]), 12, navy, LACK, 0.5, func(_u: float, p: Vector2) -> Color: return cyan if p.x < 0.1 else navy)
		_dreh(g, Transform3D.IDENTITY, _hoch([[1.76, 0.69], [1.55, 0.705]]), 12, cyan, LACK, -1.0)
		_los(g, spin)
		for q: Array in [[5.6, 2.38], [1.6, 2.18]]:
			_ring(g, Vector3(0, q[0], 0), q[1], 0.06, Vector3.UP, pink, LACK, -1.0, 11, Vector3.ONE, Callable(), 3)
		g.move(0))
	# Das Bild: ein Rennwagen aus Licht mit hellen Kanten
	start = b.points.size()
	var k := Koerper.new(LACK, 0.3)
	k.grain = 0.0
	var body := Color("#38c4ff")
	k.limb([Vector3(0, 3.0, 1.25), Vector3(0, 3.05, 0.2), Vector3(0, 2.95, -0.9), Vector3(0, 2.85, -1.6)], [0.52, 0.62, 0.42, 0.2], body, 0.2)
	k.ball(Vector3(0, 3.0, 0.45), Vector3(0.98, 0.42, 0.95), body, 0.25)
	k.ball(Vector3(0, 2.75, -1.5), Vector3(0.85, 0.1, 0.24), body, 0.08)
	k.ball(Vector3(0, 3.5, 0.95), Vector3(0.36, 0.42, 0.55), body, 0.2)
	k.cut(Vector3(0, 3.62, 0.12), Vector3(0.44, 0.5, 0.5), body.darkened(0.35), 0.08)
	k.tint = func(p: Vector3, _n: Vector3, c: Color) -> Color: return c.lerp(Color("#b6f3ff"), 0.55 * float(fposmod(p.y, 0.16) < 0.035))
	_haut(b, k, spin, 0.07, 1500)
	_los(b, spin)
	var glanz := Color("#d8fbff")
	_paar(func(x: float) -> void:
		for z: float in [-1.0, 1.0]:
			var hub := Vector3(x * 1.05, 2.9, z)
			_ring(b, hub, 0.5, 0.155, Vector3.RIGHT, Color("#a8ecff"), LACK, -1.0, 18, Vector3.ONE, func(u: float, v: float) -> Color: return Color("#55c8f5").lerp(Color("#d8fbff"), 0.5 + 0.5 * cos(TAU * v) * signf(sin(u * TAU * 9.0))), 7)
			_dreh(b, _richt(hub, Vector3(x, 0, 0)), _hoch([[0.13, -0.06], [0.13, 0.07], [0.07, 0.1], [0, 0.1]]), 8, glanz, LACK, -1.0)
			for i in 5:
				var a := TAU * i / 5.0
				_stab(b, hub + Vector3(x * 0.03, cos(a) * 0.12, sin(a) * 0.12), hub + Vector3(x * 0.03, cos(a) * 0.38, sin(a) * 0.38), 0.03, 0.03, glanz, LACK, -1.0, 4, false)
			_stab(b, hub, Vector3(x * 0.4, 2.95, z), 0.05, 0.05, Color("#8fe4ff"), LACK, -1.0, 6, false)
		# Zierkanten, Heckflügel-Stützen
		_neon(b, [Vector3(x * 0.2, 2.98, -1.65), Vector3(x * 0.42, 3.2, -0.8), Vector3(x * 0.62, 3.42, 0.1), Vector3(x * 0.55, 3.45, 0.9)], 0.022, glanz, 3)
		_stab(b, Vector3(x * 0.55, 3.3, 1.3), Vector3(x * 0.6, 4.25, 1.7), 0.045, 0.045, Color("#8fe4ff"), LACK, -1.0, 6, false)
		_platte(b, Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(x * 1.15, 4.3, 1.75)), _hoch([[-0.32, -0.16], [0.32, -0.16], [0.32, 0.16], [-0.2, 0.16]]), 0.05, Color("#8fe4ff"), LACK, -1.0, 0.012))
	_block(b, Vector3(0, 4.3, 1.75), Vector3(2.3, 0.06, 0.5), body, LACK, -1.0, 0.025, Vector3(0.12, 0, 0))
	_neon(b, [Vector3(-1.14, 4.33, 1.5), Vector3(1.14, 4.33, 1.5)], 0.02, glanz)
	# Fahrer mit Helm und Lenkrad
	_perle(b, Vector3(0, 4.02, 0.3), 0.33, Color("#6fdcff"), LACK, -1.0, 8, 14)
	b.grid(3, 8, func(u: float, v: float) -> Vector3:
		var a := lerpf(-1.1, 1.1, u)
		return Vector3(sin(a) * 0.342, 3.96 + 0.16 * v, 0.3 - cos(a) * 0.342), Color("#f2ffff"), LACK, -1.0)
	_dreh(b, Transform3D(Basis.IDENTITY, Vector3(0, 3.4, 0.35)), _hoch([[0.33, 0], [0.3, 0.2], [0.14, 0.32]]), 12, Color("#4fcdff"), LACK, -1.0)
	_ring(b, Vector3(0, 3.62, -0.2), 0.17, 0.026, Vector3(0, 0.6, 1), glanz, LACK, -1.0, 14, Vector3.ONE, Callable(), 5)
	_nur_nah(b, start)
	_nur_fern(b, func(g: M) -> void:
		_los(g, spin)
		var rumpf := [[1.42, 0.05], [1.2, 0.48], [0.45, 0.68], [-0.9, 0.42], [-1.68, 0.05]]
		for i in 4:
			_stab(g, Vector3(0, 2.95 + 0.1 * rumpf[i][0], rumpf[i][0]), Vector3(0, 2.95 + 0.1 * rumpf[i + 1][0], rumpf[i + 1][0]), rumpf[i][1], rumpf[i + 1][1], body, LACK, -1.0, 6, false)
		_perle(g, Vector3(0, 3.88, 0.3), 0.33, Color("#6fdcff"), LACK, -1.0, 3, 5)
		_quader(g, Vector3(0, 4.3, 1.75), Vector3(2.3, 0.12, 0.5), Color("#8fe4ff"), LACK, -1.0)
		_paar(func(x: float) -> void:
			_stab(g, Vector3(x * 0.4, 3.2, 1.2), Vector3(x * 0.6, 4.3, 1.7), 0.06, 0.06, Color("#8fe4ff"), LACK, -1.0, 3, false)
			for z: float in [-1.0, 1.0]:
				for ecke in 6:
					var e := Vector3(0, cos(TAU * ecke / 6.0), sin(TAU * ecke / 6.0))
					var f := Vector3(0, cos(TAU * (ecke + 1) / 6.0), sin(TAU * (ecke + 1) / 6.0))
					var links := Vector3(x * 0.9, 2.9, z)
					var rechts := Vector3(x * 1.2, 2.9, z)
					_flaeche(g, [links + e * 0.65, links + f * 0.65, rechts + f * 0.65, rechts + e * 0.65], Color("#8fe0fa"), LACK, -1.0, e + f)
				for q: Array in [[0.9, 0.65, -1.0, "#8fe0fa"], [1.2, 0.65, 1.0, "#a8ecff"], [1.21, 0.3, 1.0, "#e6fcff"]]:
					_flaeche(g, range(6).map(func(m: int) -> Vector3: return Vector3(x * float(q[0]), 2.9 + cos(TAU * m / 6.0) * float(q[1]), z + sin(TAU * m / 6.0) * float(q[1]))), Color(q[3]), LACK, -1.0, Vector3(x * float(q[2]), 0, 0)))
		g.move(0))
	b.move(0)


func m_energiekristall(b: M) -> void:
	var violet := Color("#c04ae6")
	var lift := [7, Vector3.ZERO, 1.5, 0.2, 0.0]
	_los(b, lift)
	# Sechskantiger Kristall: Spitze, Gürtel, Prisma, lange Spitze unten; jede Fläche mit eigenem Ton, leuchtende Kanten
	var rows := [[-0.3, 0.0], [0.75, 0.46], [1.2, 0.55], [1.62, 0.5], [2.7, 0.0]]
	var spot := func(i: int, row: int) -> Vector3:
		var a := TAU * i / 6.0 + 0.2
		return Vector3(cos(a) * rows[row][1], rows[row][0], sin(a) * rows[row][1] * 0.88)
	for i in 6:
		var a := TAU * (i + 0.5) / 6.0 + 0.2
		var way := Vector3(cos(a), 0, sin(a))
		for row in 4:
			var p: Array = [spot.call(i, row), spot.call(i + 1, row), spot.call(i + 1, row + 1), spot.call(i, row + 1)]
			var mid: Vector3 = (p[0] + p[1] + p[2] + p[3]) * 0.25
			var tone := violet.lightened(0.12 * absf(sin(i * 2.3 + row * 1.7))).darkened(0.18 * absf(cos(i * 1.3 + row)))
			var n := way + Vector3.UP * (0.25 if row > 1 else -0.25)
			var ink := func(at: Vector3) -> Color: return tone.lerp(Color("#f3a0ff"), 0.45 * smoothstep(0.6, 0.0, absf(at.y - 1.2)))
			# geschliffen: jede Fläche in vier Dreiecke um einen leicht erhobenen Punkt
			var high: Vector3 = mid + n.normalized() * 0.03
			for e in 4:
				if p[e].distance_to(p[(e + 1) % 4]) > 0.001:
					_flaeche(b, [p[e], p[(e + 1) % 4], high], [ink.call(p[e]), ink.call(p[(e + 1) % 4]), (ink.call(high) as Color).lightened(0.1)], LACK, 0.85, n)
			_stab(b, p[0], p[3], 0.011, 0.011, Color("#ffc4ff"), LACK, -1.0, 4, false)
			if row > 0:
				_stab(b, p[0], p[1], 0.009, 0.009, Color("#ffc4ff"), LACK, -1.0, 4, false)
	# Splitter, die mitschweben
	for i in 7:
		var a := TAU * i / 7.0 + 0.5
		var at := Vector3(cos(a) * 0.7, 0.35 + 1.75 * fposmod(i * 0.41, 1.0), sin(a) * 0.62)
		b.move(7, Vector3.ZERO, 1.5 + 0.25 * (i % 3), 0.16, i * 1.3)
		var long := 0.13 + 0.06 * (i % 3)
		var lean := Vector3(cos(a) * 0.3, 1, sin(a) * 0.3).normalized()
		b.spike(at, at + lean * long, 0.055, violet.lightened(0.25), LACK, 0.85, 5)
		b.spike(at, at - lean * long * 0.8, 0.055, violet, LACK, 0.85, 5)
	# Ring aus zwei Bändern mit Runen, dazu drei Lichtkugeln mit eigenem Reif
	var spin := [2, Vector3(0, 1.2, 0), 1.6, 0.3, 0.0]
	_los(b, spin)
	var cyan := Color("#5ae8ff")
	var axis := Vector3(0.0, 1, 0.42).normalized()
	_ring(b, Vector3(0, 1.2, 0), 0.985, 0.022, axis, cyan, LACK, -1.0, 44, Vector3.ONE, Callable(), 6)
	_ring(b, Vector3(0, 1.2, 0), 0.86, 0.012, axis, Color("#b8f6ff"), LACK, -1.0, 40, Vector3.ONE, Callable(), 5)
	var lay := _richt(Vector3(0, 1.2, 0), axis)
	for i in 24:
		var a := TAU * i / 24.0
		var p := lay * Vector3(cos(a) * 0.885, 0, sin(a) * 0.885)
		var q := lay * Vector3(cos(a + (0.06 if i % 3 == 0 else 0.0)) * 0.965, 0, sin(a + (0.06 if i % 3 == 0 else 0.0)) * 0.965)
		_stab(b, p, q, 0.01, 0.01, cyan, LACK, -1.0, 4, false)
	for i in 3:
		var a := TAU * i / 3.0
		var at := lay * Vector3(cos(a) * 1.0, 0, sin(a) * 1.0)
		_perle(b, at, 0.105, Color("#ffffff"), LACK, -1.0, 7, 12)
		_ring(b, at, 0.145, 0.008, Vector3(cos(a), 0.6, sin(a)), Color("#ff9af0"), LACK, -1.0, 16, Vector3.ONE, Callable(), 4)
	b.move(0)


## Halbmesser eines fünfzackigen Sterns in Richtung a (0 = oben, dort eine Spitze); rund 0 = gerade Kanten, 1 = wellig.
func _sternrand(a: float, r: float, innen: float, rund: float) -> float:
	var w := absf(fposmod(a / TAU * 5.0 + 0.5, 1.0) - 0.5) * 2.0   # 0 = Spitze, 1 = Tal
	var ang := w * PI / 5.0
	var s := r * innen * sin(PI / 5.0) / (r * sin(ang) + innen * sin(PI / 5.0 - ang))
	return lerpf(s, r * lerpf(0.94, innen / r * 1.04, 0.5 - 0.5 * cos(PI * w)), rund)


## Wölbung des Sterns (0..1) in Richtung a beim Anteil v zwischen Mitte und Rand.
func _sternwoelbung(a: float, v: float) -> float:
	return cos(v * PI / 2.0) * (1.0 - 0.17 * absf(fposmod(a / TAU * 5.0 + 0.5, 1.0) - 0.5) * 2.0 * pow(sin(PI * v), 2.0))


## Stern mit runden Zacken, bauchig, Mitte bei at: beide Seiten als Gitter. dick(v) = Wölbung.
func _stern(b: M, at: Vector3, r: float, innen: float, tief: float, turn: float, rund: float, c: Color, gloss: float, rows: int, cols: int, tint := Callable()) -> void:
	for side: float in [-1.0, 1.0]:
		var mitte := b.points.size()
		b.grid(rows, cols, func(u: float, v: float) -> Vector3:
			var a := -TAU * u * side
			var far := _sternrand(a, r, innen, rund) * sin(v * PI / 2.0)
			return at + Vector3(sin(a + turn) * far, cos(a + turn) * far, side * tief * 0.5 * _sternwoelbung(a, v)), c, LACK, gloss, tint)
		_pol(b, mitte, cols, Vector3(0, 0, side))
		# Kante der Vorder- und Rückseite zeigt nach außen, damit keine Naht bleibt
		var s := b.points.size() - cols - 1
		for i in cols + 1:
			var way := (b.points[s + i] - b.place * at)
			b.normals[s + i] = Vector3(way.x, way.y, 0).normalized()


func m_sternschnuppe(b: M) -> void:
	# Schweif: sechs Bänder mit hellem Kern, zum Ende hin dünner
	var tails := [[Color("#e43c50"), Vector3(-0.1, 0.85, 0), Vector3(-1.62, -0.25, 0), 0.0], [Color("#f08a24"), Vector3(-0.22, 1.0, 0), Vector3(-2.04, -0.09, 0), 0.04], [Color("#f2cf32"), Vector3(-0.32, 1.2, 0), Vector3(-2.46, 0.06, 0), 0.0],
		[Color("#3fc466"), Vector3(-0.4, 1.4, 0), Vector3(-2.36, 0.51, 0), 0.04], [Color("#3f9cf0"), Vector3(-0.44, 1.56, 0), Vector3(-2.3, 0.78, 0), 0.0], [Color("#8f50e0"), Vector3(-0.44, 1.72, 0), Vector3(-2.27, 1.0, 0), 0.04]]
	for i in tails.size():
		var q: Array = tails[i]
		var from: Vector3 = q[1]
		var to: Vector3 = q[2]
		var c: Color = q[0]
		var way := (to - from).normalized()
		var side := Vector3(-way.y, way.x, 0)
		var bow := side * 0.07 * (1.0 if i % 2 else -1.0)
		_rohr(b, [from, from.lerp(to, 0.2) + bow * 0.4, from.lerp(to, 0.5) + bow, from.lerp(to, 0.8) + bow * 0.4, to], [0.11, 0.155, 0.12, 0.06, 0.004], c, LACK, -1.0, 12, 3, 1.0, func(_u: float, v: float) -> Color: return c.lightened(0.08 * (1.0 - v)))
		_paar(func(z: float) -> void: _rohr(b, [from.lerp(to, 0.12) + bow * 0.25 + Vector3(0, 0, z * 0.1), from.lerp(to, 0.35) + bow * 0.75 + Vector3(0, 0, z * 0.115), from.lerp(to, 0.66) + bow * 0.75 + Vector3(0, 0, z * 0.075)], [0.02, 0.05, 0.004], c.lightened(0.4), LACK, -1.0, 6, 3))
		# Funken am Weg
		for k in 2:
			var at := from.lerp(to, 0.5 + 0.3 * k) + side * (0.13 if i % 2 else -0.12) + Vector3(0, 0, -0.09 + 0.18 * ((i + k) % 2))
			var s := 0.075 - 0.02 * k
			_platte(b, Transform3D(Basis(Vector3.BACK, i * 0.7), at), range(8).map(func(m: int) -> Vector2: return Vector2.from_angle(TAU * m / 8.0) * (s if m % 2 == 0 else s * 0.32)), 0.03, Color("#fffbe0"), LACK, -1.0, 0.01)
	# Stern: außen warm, innen hell, dazu ein erhabener kleiner Stern
	var turn := 0.28
	_stern(b, Vector3(-0.03, 1.36, 0), 0.76, 0.36, 0.26, turn, 0.35, Color("#ffe25a"), -1.0, 8, 60, func(_u: float, v: float) -> Color: return Color("#fff6c4").lerp(Color("#ffcb2e"), smoothstep(0.35, 1.0, v)))
	_stern(b, Vector3(-0.03, 1.36, 0), 0.4, 0.2, 0.32, turn, 0.35, Color("#fffbe4"), -1.0, 4, 40)
	for i in 5:
		var a := TAU * i / 5.0 + turn
		_paar(func(z: float) -> void: _perle(b, Vector3(-0.03 + sin(a) * 0.55, 1.36 + cos(a) * 0.55, z * 0.075), 0.035, Color.WHITE, LACK, -1.0, 4, 7))


func m_lachstern(b: M) -> void:
	var lift := [7, Vector3.ZERO, 1.8, 0.18, 0.0]
	_los(b, lift)
	var gold := Color("#ffd332")
	_stern(b, Vector3(0, 1.26, -0.03), 1.11, 0.62, 0.42, 0.0, 0.5, gold, 0.5, 12, 70, func(u: float, v: float) -> Color: return Color("#ffd42e").lerp(Color("#f09a12"), smoothstep(0.4, 1.0, v) * 0.75).lightened(0.1 * maxf(0.0, cos(TAU * u)) * v))
	var z := func(x: float, y: float) -> float:   # Vorderseite des Sterns an dieser Stelle
		var a := atan2(x, y - 1.26)
		var v := asin(minf(1.0, Vector2(x, y - 1.26).length() / _sternrand(a, 1.11, 0.62, 0.5))) * 2.0 / PI
		return -0.03 - 0.21 * _sternwoelbung(a, v)
	# Augen mit Glanz, Lider, Brauen
	_paar(func(x: float) -> void:
		var at := Vector3(x * 0.235, 1.3, z.call(0.235, 1.3))
		_perle(b, at, 0.145, Color("#fbfaf4"), LACK, 0.9, 8, 14, Vector3(0.82, 1.05, 0.45))
		_perle(b, at + Vector3(-x * 0.012, -0.008, -0.03), 0.105, Color("#7a4418"), LACK, 0.9, 6, 12, Vector3(0.82, 1.0, 0.42))
		_perle(b, at + Vector3(-x * 0.014, -0.008, -0.05), 0.074, Color("#100c12"), LACK, 1.0, 6, 10, Vector3(0.82, 1.0, 0.4))
		_perle(b, at + Vector3(0.032, 0.05, -0.077), 0.026, Color.WHITE, LACK, -1.0, 4, 7)
		_perle(b, at + Vector3(-0.022, -0.04, -0.076), 0.013, Color.WHITE, LACK, -1.0, 3, 6)
		var braue: Array = [[0.14, 1.495], [0.19, 1.525], [0.25, 1.53], [0.335, 1.485]].map(func(q: Array) -> Vector3: return Vector3(x * q[0], q[1], float(z.call(q[0], q[1])) - 0.012))
		_rohr(b, braue, [0.012, 0.021, 0.021, 0.008], Color("#a8631a"), GLATT, 0.1, 6, 3)
		_perle(b, Vector3(x * 0.46, 1.08, z.call(0.46, 1.08) + 0.012), 0.12, Color("#ff8a92"), LACK, 0.4, 6, 12, Vector3(1.0, 0.62, 0.3)))
	# Lachender Mund mit Zähnen und Zunge
	var mund := func(u: float, v: float, tief: float) -> Vector3:
		var x := (u * 2.0 - 1.0) * 0.2
		var top := 1.02 + 0.045 * pow(absf(u * 2.0 - 1.0), 2.0)
		var low := top - 0.17 * sqrt(maxf(0.0, 1.0 - pow(u * 2.0 - 1.0, 2.0)))
		var y := lerpf(low, top, v)
		return Vector3(x, y, float(z.call(x, y)) - tief)
	for q: Array in [[0.0, 1.0, 0.014, Color("#6e1424")], [0.0, 0.42, 0.021, Color("#ff6a78")], [0.78, 1.0, 0.021, Color("#fffaf0")]]:
		b.inside = true
		b.grid(3, 16, func(u: float, v: float) -> Vector3: return mund.call(lerpf(0.06, 0.94, u) if q[2] > 0.015 else u, lerpf(q[0], q[1], v), q[2]), q[3], LACK, 0.5)
		b.inside = false
		if b.normals[b.normals.size() - 30].z > 0.0:
			for i in range(b.normals.size() - 68, b.normals.size()):
				b.normals[i] = -b.normals[i]
	var lip: Array = []
	for i in 13:
		lip.append(mund.call(i / 12.0, 1.0, 0.012))
	for i in 11:
		lip.append(mund.call(1.0 - (i + 1) / 12.0, 0.0, 0.012))
	lip.append(lip[0])
	_rohr(b, lip, [0.013], Color("#a8631a"), GLATT, 0.1, 5, 1)
	b.move(0)


func m_miniplanet(b: M) -> void:
	var n := FastNoiseLite.new()
	n.frequency = 1.1
	n.fractal_octaves = 3
	var spots := [[Vector3(-0.35, 0.35, -0.87), 0.24], [Vector3(0.5, -0.2, -0.84), 0.17], [Vector3(0.1, 0.72, -0.69), 0.14], [Vector3(-0.62, -0.35, -0.7), 0.13], [Vector3(0.75, 0.4, 0.5), 0.26], [Vector3(-0.5, 0.2, 0.84), 0.22], [Vector3(-0.9, 0.1, 0.1), 0.16], [Vector3(0.3, -0.6, 0.74), 0.18], [Vector3(0.93, 0.05, -0.35), 0.13]]
	var krater := func(d: Vector3, list: Array) -> float:
		var high := 0.0
		for q: Array in list:
			var t: float = d.distance_to((q[0] as Vector3).normalized()) / q[1]
			if t < 1.5:
				high += (-0.05 * smoothstep(0.9, 0.55, t) + 0.028 * exp(-pow((t - 1.0) * 5.0, 2.0))) * q[1] * 5.0
		return high
	var kugel := func(at: Vector3, r: float, rows: int, cols: int, list: Array, tint: Callable, rough: float) -> void:
		b.grid(rows, cols, func(u: float, v: float) -> Vector3:
			var d := Vector3(cos(TAU * u) * cos(PI * (v - 0.5)), sin(PI * (v - 0.5)), sin(TAU * u) * cos(PI * (v - 0.5)))
			return at + d * r * (1.0 + float(krater.call(d, list)) + rough * n.get_noise_3dv(d * 2.0)), Color.WHITE, LACK, 0.35, func(u: float, v: float) -> Color:
			var d := Vector3(cos(TAU * u) * cos(PI * (v - 0.5)), sin(PI * (v - 0.5)), sin(TAU * u) * cos(PI * (v - 0.5)))
			return (tint.call(d) as Color).darkened(clampf(-float(krater.call(d, list)) * 6.0, 0.0, 0.4)).lightened(clampf(float(krater.call(d, list)) * 4.0, 0.0, 0.3)))
	var tones := [Color("#d9582c"), Color("#ff9a55"), Color("#ee7236"), Color("#ffc083"), Color("#e2622f"), Color("#ffa566"), Color("#c94c28")]
	kugel.call(Vector3(0, 1.2, 0), 0.785, 26, 44, spots, func(d: Vector3) -> Color:
		var f := clampf((d.y * 0.5 + 0.5) * 6.0 + 0.38 * n.get_noise_3d(d.x * 1.4, d.y * 3.0, d.z * 1.4), 0.0, 5.99)
		return (tones[int(f)] as Color).lerp(tones[int(f) + 1], smoothstep(0.35, 0.65, fposmod(f, 1.0))), 0.012)
	# Ringe: flache Bänder mit Lücke, dazwischen Brocken
	b.move(2, b.place * Vector3(0, 1.2, 0), 0.5, 0.3)
	var axis := Vector3(0.0, 1, 0.42).normalized()
	var lay := _richt(Vector3(0, 1.2, 0), axis)
	var start := b.points.size()
	for q: Array in [[1.06, 1.2, Color("#fff0c8")], [1.23, 1.36, Color("#f2cf96")], [1.42, 1.53, Color("#ff9ec4")]]:
		_dreh(b, lay, [Vector2(q[0], -0.008), Vector2(q[1], -0.012), Vector2(q[1], 0.012), Vector2(q[0], 0.008), Vector2(q[0], -0.008)], 48, q[2], LACK, 0.6, func(u: float, p: Vector2) -> Color: return (q[2] as Color).darkened(0.12 * (0.5 + 0.5 * sin(u * TAU * 7.0 + p.x * 20.0))))
	_nur_nah(b, start)
	_nur_fern(b, func(g: M) -> void:
		g.move(2, Vector3(0, 1.2, 0), 0.5, 0.3)
		for q: Array in [[1.06, 1.36, Color("#f8dfae")], [1.42, 1.53, Color("#ff9ec4")]]:
			_dreh(g, lay, [Vector2(q[1], 0.006), Vector2(q[0], 0.006)], 18, q[2], LACK, 0.6)
			_dreh(g, lay, [Vector2(q[0], -0.006), Vector2(q[1], -0.006)], 18, (q[2] as Color).darkened(0.1), LACK, 0.6)
		g.move(0))
	start = b.points.size()
	var r := _wuerfel(4)
	for i in 22:
		var a := TAU * i / 22.0 + r.randf() * 0.2
		var rad: float = [1.215, 1.39, 1.0][i % 3]
		_perle(b, lay * Vector3(cos(a) * rad, r.randf_range(-0.03, 0.03), sin(a) * rad), r.randf_range(0.018, 0.042), Color("#ffe9d0").darkened(r.randf() * 0.25), FELS, 0.1, 3, 5)
	_nur_nah(b, start)
	# Mond
	b.move(2, b.place * Vector3(0, 1.2, 0), 1.2, 0.3)
	kugel.call(Vector3(1.7, 1.5, 0.3), 0.197, 12, 20, [[Vector3(0.2, 0.3, -0.9), 0.4], [Vector3(-0.7, -0.1, -0.6), 0.32], [Vector3(0.5, -0.6, -0.4), 0.28], [Vector3(0.6, 0.5, 0.6), 0.45]], func(d: Vector3) -> Color: return Color("#8fd8fb").lerp(Color("#5fb4e6"), 0.5 + 0.9 * n.get_noise_3dv(d * 2.0)), 0.01)
	b.move(0)


func m_kerze(b: M) -> void:
	var brass := Color("#dba62c")
	# Leuchter: Teller mit Perlrand, Schaft, Tülle
	_dreh(b, Transform3D.IDENTITY, _hoch([[0, -0.03], [0.42, -0.03], [0.44, 0.0], [0.62, 0.04], [0.74, 0.11], [0.755, 0.14], [0.735, 0.16], [0.6, 0.095], [0.42, 0.06], [0.25, 0.07], [0.19, 0.11], [0.15, 0.17], [0.145, 0.22], [0.2, 0.27], [0.2, 0.3], [0.15, 0.34], [0.17, 0.4], [0.29, 0.46], [0.335, 0.5], [0.335, 0.54], [0.3, 0.555], [0.285, 0.5], [0, 0.49]]), 32, brass, LACK, 0.7,
		func(u: float, p: Vector2) -> Color: return brass.darkened(0.25 * smoothstep(0.2, 0.05, p.y) * float(p.x < 0.45)).lightened(0.05 * sin(u * TAU * 8.0)))
	for i in 28:
		var a := TAU * i / 28.0
		_perle(b, Vector3(cos(a) * 0.742, 0.152, sin(a) * 0.742), 0.024, brass.lightened(0.12), LACK, 0.75, 3, 6)
	for i in 10:   # Blattrelief auf dem Teller
		var a := TAU * i / 10.0
		var way := Vector3(cos(a), 0, sin(a))
		_rohr(b, [way * 0.44 + Vector3(0, 0.066, 0), way * 0.53 + Vector3(0, 0.088, 0), way * 0.63 + Vector3(0, 0.115, 0)], [0.008, 0.035, 0.004], brass.lightened(0.08), LACK, 0.7, 6, 2, 0.35, Callable(), Vector3(-sin(a), 0, cos(a)))
	# Henkel mit Daumenplatte
	_ring(b, Vector3(0.83, 0.2, 0), 0.185, 0.034, Vector3.BACK, brass, LACK, 0.7, 22, Vector3.ONE, Callable(), 8)
	_kasten(b, Vector3(0.84, 0.405, 0), Vector3(0.24, 0.045, 0.16), brass.lightened(0.06), LACK, 0.7, 0.7, 6, 14, Vector3(0, 0, -0.12))
	# Kerze mit Schmelzrand und Wachsnasen
	var wax := Color("#f3e8d6")
	var k := Koerper.new(GLATT, 0.25)
	k.grain = 0.0
	k.limb([Vector3(0, 0.5, 0), Vector3(0, 1.2, 0), Vector3(0, 1.78, 0)], [0.262, 0.258, 0.255], wax, 0.02, 3)
	for q: Array in [[0.4, 1.86, 0.84, 0.05], [1.3, 1.84, 1.25, 0.045], [2.2, 1.87, 0.95, 0.052], [3.1, 1.85, 1.42, 0.042], [3.9, 1.86, 0.88, 0.055], [4.8, 1.84, 1.1, 0.045], [5.6, 1.86, 1.35, 0.05]]:
		var way := Vector3(cos(q[0]), 0, sin(q[0]))
		k.limb([way * 0.2 + Vector3(0, q[1], 0), way * 0.262 + Vector3(0, q[1] - 0.12, 0), way * 0.262 + Vector3(0, q[2], 0)], [q[3], q[3] * 0.85, q[3] * 0.8], wax, 0.03, 3)
		k.ball(way * 0.27 + Vector3(0, q[2] - 0.01, 0), Vector3(1, 1.3, 1) * q[3] * 1.05, wax, 0.02)
	k.ball(Vector3(0, 0.55, 0), Vector3(0.3, 0.045, 0.3), wax, 0.03)
	k.cut(Vector3(0, 1.98, 0), Vector3(0.205, 0.16, 0.205), wax, 0.03)
	k.tint = func(p: Vector3, _n: Vector3, c: Color) -> Color: return c.lerp(Color("#ffc988"), 0.75 * smoothstep(1.35, 1.95, p.y)).darkened(0.08 * smoothstep(1.0, 0.5, p.y))
	_haut(b, k, [], 0.024, 2300)
	_dreh(b, Transform3D(Basis.IDENTITY, Vector3(0, 1.845, 0)), _hoch([[0.185, 0], [0, 0.004]]), 14, Color("#ffd9a0"), LACK, 0.95)
	_rohr(b, [Vector3(0, 1.82, 0), Vector3(0.004, 1.92, 0), Vector3(0.022, 2.01, 0)], [0.018, 0.016, 0.014], Color("#221c1e"), GLATT, 0.0, 6, 2)
	# Flamme: blauer Fuß, gelber Mantel, heller Kern
	b.move(10, b.place * Vector3(0, 2.0, 0), 8.0, 0.14)
	b.grid(12, 16, func(u: float, v: float) -> Vector3:
		var rad := 0.132 * pow(sin(PI * pow(v, 0.62)), 0.9) if v < 1.0 else 0.0
		return Vector3(cos(TAU * u) * rad + 0.02 * v * v, 1.96 + 0.64 * v, sin(TAU * u) * rad), Color("#ffc23a"), LACK, -1.0, func(_u: float, v: float) -> Color: return Color("#5a8cff").lerp(Color("#ffb02e"), smoothstep(0.02, 0.22, v)).lerp(Color("#fff0a0"), smoothstep(0.35, 0.85, v)))
	b.move(0)


## Buch im eigenen Raum: Rücken zeigt nach -z, Höhe längs y, Dicke längs x, Tiefe längs z, Mitte unten bei 0.
func _buch(b: M, lage: Transform3D, dick: float, hoch: float, tief: float, c: Color, r: RandomNumberGenerator, art := 0, titel := "") -> void:
	var before := b.place
	b.place = before * lage
	var start := b.points.size()
	var platz := b.place
	var gold := Color("#e8b430")
	var d := 0.035
	var paper := Color("#eadfc4")
	var skin := LEDER if art % 2 == 0 else GLATT
	# Deckel, Seiten mit Blattschichten, Lesebändchen
	_paar(func(s: float) -> void: _block(b, Vector3(s * (dick * 0.5 - d * 0.5), hoch * 0.5, 0.04), Vector3(d, hoch, tief - 0.09), c, skin, 0.15, 0.012, Vector3.ZERO, func(q: Vector3) -> Color: return c.darkened(0.15 if q.y < 0.0 else 0.0)))
	_block(b, Vector3(0, hoch * 0.5, 0.02), Vector3(dick - d * 1.6, hoch - 0.09, tief - 0.13), paper, GLATT, 0.0, 0.008)
	for i in 5:
		var x := (dick - d * 2.4) * ((i + 0.5) / 5.0 - 0.5)
		_paar(func(s: float) -> void: _strich(b, Vector3(x, hoch * 0.5 + s * (hoch * 0.5 - 0.0435), -tief * 0.5 + 0.12), Vector3(x, hoch * 0.5 + s * (hoch * 0.5 - 0.0435), tief * 0.5 - 0.06), 0.008, Vector3(0, s, 0), Color("#b9a67e")))
		_strich(b, Vector3(x, 0.07, tief * 0.5 - 0.0435), Vector3(x, hoch - 0.07, tief * 0.5 - 0.0435), 0.008, Vector3.BACK, Color("#b9a67e"))
	# Runder Rücken mit Bünden
	b.grid(6, 8, func(u: float, v: float) -> Vector3:
		var a := PI * (u - 0.5)
		return Vector3(-sin(a) * dick * 0.5, hoch * lerpf(0.0, 1.0, v), -tief * 0.5 + 0.085 - cos(a) * 0.085), c, skin, 0.2, func(_u: float, v: float) -> Color: return c.darkened(0.12 + 0.14 * (1.0 - v)))
	if b.normals[b.normals.size() - 32].dot((b.place.basis * Vector3.FORWARD)) < 0.0:
		for i in range(b.normals.size() - 63, b.normals.size()):
			b.normals[i] = -b.normals[i]
	for y: float in [0.0, 1.0]:
		_flaeche(b, range(9).map(func(i: int) -> Vector3: return Vector3(-sin(PI * (i / 8.0 - 0.5)) * dick * 0.5, hoch * y, -tief * 0.5 + 0.085 - cos(PI * (i / 8.0 - 0.5)) * 0.085)), c.darkened(0.3), skin, 0.0, Vector3(0, y - 0.5, 0))
	for y: float in [0.1, 0.24, 0.76, 0.9]:
		b.grid(3, 8, func(u: float, v: float) -> Vector3:
			var a := PI * (u - 0.5)
			var more := 0.014 * sin(PI * v) + 0.001
			return Vector3(-sin(a) * (dick * 0.5 + more), hoch * y + (v - 0.5) * 0.05, -tief * 0.5 + 0.085 - cos(a) * (0.085 + more)), gold if y in [0.24, 0.76] else c.darkened(0.25), LACK, 0.6 if y in [0.24, 0.76] else 0.2)
		if b.normals[b.normals.size() - 14].dot((b.place.basis * Vector3.FORWARD)) < 0.0:
			for i in range(b.normals.size() - 36, b.normals.size()):
				b.normals[i] = -b.normals[i]
	# Prägung: Zeichen oder Titel längs des Rückens
	var z := -tief * 0.5 - 0.004
	var s := minf(dick * 0.3, 0.12)
	if titel != "":
		_schrift(b, titel, Vector3(0, hoch * 0.5, z), minf(dick * 0.42, 0.17), Vector3.DOWN, Vector3.LEFT, gold, 0.6, 0.16)
	elif art % 3 == 0:
		_platte(b, Transform3D(Basis.IDENTITY, Vector3(0, hoch * 0.5, z + 0.002)), range(10).map(func(i: int) -> Vector2: return Vector2.from_angle(TAU * i / 10.0 + PI / 2.0) * (s if i % 2 == 0 else s * 0.42)), 0.02, gold, LACK, 0.7, 0.004)
	elif art % 3 == 1:
		for k in 2:
			for i in 4:
				var a := TAU * i / 4.0
				var q := s * (1.0 - 0.45 * k)
				_strich(b, Vector3(cos(a) * q, hoch * 0.5 + sin(a) * q * 1.5, z), Vector3(cos(a + PI / 2.0) * q, hoch * 0.5 + sin(a + PI / 2.0) * q * 1.5, z), 0.014, Vector3.FORWARD, gold, 0.6)
	else:
		_ring(b, Vector3(0, hoch * 0.5, z + 0.006), s * 0.8, 0.012, Vector3.BACK, gold, LACK, 0.7, 16, Vector3.ONE, Callable(), 4)
		_niete(b, Vector3(0, hoch * 0.5, z + 0.006), Vector3.FORWARD, s * 0.35, gold, 8)
	for y: float in [0.31, 0.69]:
		_strich(b, Vector3(-dick * 0.24, hoch * y, z + 0.004), Vector3(dick * 0.24, hoch * y, z + 0.004), 0.012, Vector3.FORWARD, gold, 0.6)
	if r.randf() < 0.5:
		_rohr(b, [Vector3(0, hoch - 0.05, -tief * 0.3), Vector3(0.01, hoch + 0.0, tief * 0.1), Vector3(0.0, hoch * 0.93, tief * 0.5 - 0.02), Vector3(0.02, hoch * 0.8, tief * 0.5 - 0.02)], [0.018], Color("#d63a44"), STRICK, 0.0, 5, 2, 0.2, Callable(), Vector3.RIGHT)
	b.place = before
	_nur_nah(b, start)
	_nur_fern(b, func(g: M) -> void:
		g.place = platz
		var x := dick * 0.5
		var z0 := -tief * 0.5 + 0.085
		var z1 := tief * 0.5
		_paar(func(t: float) -> void:
			_flaeche(g, [Vector3(t * x, 0, z0), Vector3(t * x, hoch, z0), Vector3(t * x, hoch, z1), Vector3(t * x, 0, z1)], c, skin, 0.15, Vector3(t, 0, 0))
			var y := hoch * (0.5 + 0.5 * t)
			_flaeche(g, [Vector3(-x, y, z0), Vector3(x, y, z0), Vector3(x, y, z1), Vector3(-x, y, z1)], paper, GLATT, 0.0, Vector3(0, t, 0))
			_flaeche(g, [Vector3(-x, y, z0), Vector3(-x * 0.6, y, z0 - 0.07), Vector3(x * 0.6, y, z0 - 0.07), Vector3(x, y, z0)], c.darkened(0.3), skin, 0.0, Vector3(0, t, 0)))
		_flaeche(g, [Vector3(-x, 0, z1), Vector3(x, 0, z1), Vector3(x, hoch, z1), Vector3(-x, hoch, z1)], paper, GLATT, 0.0, Vector3.BACK)
		var kante := [Vector3(-x, 0, z0), Vector3(-x * 0.6, 0, z0 - 0.07), Vector3(x * 0.6, 0, z0 - 0.07), Vector3(x, 0, z0)]
		for k in 3:
			var e: Vector3 = kante[k]
			var f: Vector3 = kante[k + 1]
			var out_: Vector3 = [Vector3(-1, 0, -1.3), Vector3.FORWARD, Vector3(1, 0, -1.3)][k]
			_flaeche(g, [e, f, f + Vector3.UP * hoch, e + Vector3.UP * hoch], c.darkened(0.1), skin, 0.2, out_)
			for t: float in [0.24, 0.76]:
				var up := out_.normalized() * 0.008 + Vector3.UP * hoch * t
				_flaeche(g, [e + up - Vector3.UP * 0.03, f + up - Vector3.UP * 0.03, f + up + Vector3.UP * 0.03, e + up + Vector3.UP * 0.03], gold, LACK, 0.6, out_)
		g.place = Transform3D.IDENTITY)


func m_buecherreihe(b: M) -> void:
	var r := _wuerfel(6)
	var books := [[-1.32, 0.35, 2.01, "#2f6076", ""], [-0.96, 0.32, 2.59, "#2f7046", "SAGEN"], [-0.6, 0.37, 2.31, "#9c4d24", ""], [-0.21, 0.38, 1.81, "#2c6340", ""], [0.12, 0.26, 2.47, "#a65326", "ATLAS"], [0.48, 0.44, 2.44, "#96302f", ""], [0.92, 0.4, 1.74, "#245088", ""], [1.34, 0.41, 2.09, "#28588f", "MAGIE"], [1.75, 0.37, 1.81, "#964a22", ""]]
	for i in books.size():
		var q: Array = books[i]
		_buch(b, Transform3D(Basis.IDENTITY, Vector3(q[0], -0.03, 0.0)), q[1], q[2] - 0.03, 1.29, Color(q[3]), r, i, q[4])
	# Das letzte Buch lehnt sich an
	var lean := 0.32
	_buch(b, Transform3D(Basis(Vector3.BACK, lean), Vector3(2.69, 0.03, 0.0)), 0.36, 2.12, 1.28, Color("#2f68a6"), r, 9, "KARTE")


func m_buchstapel(b: M) -> void:
	var r := _wuerfel(9)
	# Liegend: Rücken nach links, darüber leicht verdreht
	var stack := [[0.0, 0.41, 2.1, 1.66, "#96302f", -0.08, 0.0, "HELDEN"], [0.42, 0.32, 2.0, 1.7, "#28588f", -0.05, 0.03, ""], [0.75, 0.48, 2.16, 1.8, "#357d49", 0.06, -0.03, "DRACHEN"], [1.24, 0.3, 1.6, 1.32, "#cc922f", 0.02, 0.05, ""], [1.55, 0.35, 1.88, 1.66, "#7448a4", -0.08, -0.04, "STERNE"]]
	for i in stack.size():
		var q: Array = stack[i]
		# Buch-Achsen: Dicke x -> oben, Rücken -z -> nach vorn, Höhe y -> nach rechts (+x)
		var basis := Basis(Vector3.UP, q[6]) * Basis(Vector3.DOWN, Vector3.RIGHT, Vector3.BACK)
		_buch(b, Transform3D(basis, Vector3(q[5] - q[2] * 0.5, q[0] + q[1] * 0.5, 0.0)), q[1], q[2], q[3], Color(q[4]), r, i, q[7])
	# Eines lehnt rechts am Stapel
	_buch(b, Transform3D(Basis(Vector3.BACK, 0.19), Vector3(1.385, 0.045, 0.2)), 0.34, 1.47, 1.78, Color("#6b42a0"), r, 3)
	# Brille obenauf
	var start := b.points.size()
	for x: float in [-0.35, 0.0]:
		_ring(b, Vector3(x, 1.925, -0.3), 0.13, 0.014, Vector3(0, 1, 0.05), Color("#3a2a22"), LACK, 0.6, 18, Vector3.ONE, Callable(), 5)
	_stab(b, Vector3(-0.22, 1.93, -0.3), Vector3(-0.13, 1.93, -0.3), 0.012, 0.012, Color("#3a2a22"), LACK, 0.6, 6)
	_paar(func(s: float) -> void: _stab(b, Vector3(-0.175 + s * 0.305, 1.925, -0.3), Vector3(-0.175 + s * 0.33, 1.915, 0.15), 0.011, 0.009, Color("#3a2a22"), LACK, 0.6, 6))
	_nur_nah(b, start)


func m_buntstifte(b: M) -> void:
	var blue := Color("#2360c4")
	# Becher mit Wulst, Sternen und Goldband
	_dreh(b, Transform3D.IDENTITY, _hoch([[0, 0], [0.54, 0], [0.575, 0.025], [0.585, 0.08], [0.59, 0.12], [0.6, 0.14], [0.6, 0.18], [0.59, 0.2], [0.605, 0.9], [0.61, 1.22], [0.628, 1.25], [0.628, 1.29], [0.6, 1.305], [0.57, 1.28], [0.56, 0.8], [0, 0.76]]), 32, blue, LACK, 0.75, func(_u: float, p: Vector2) -> Color: return blue.darkened(0.45) if p.x < 0.58 and p.y > 0.5 else blue.lightened(0.1 * p.y))
	_ring(b, Vector3(0, 1.0, 0), 0.622, 0.03, Vector3.UP, Color("#eec032"), LACK, 0.7, 32, Vector3.ONE, Callable(), 6)
	for i in 8:
		var a := TAU * i / 8.0 - PI / 2.0
		var way := Vector3(cos(a), 0, sin(a))
		var size: float = [0.15, 0.09][i % 2]
		_platte(b, Transform3D(Basis(Vector3.UP.cross(way), Vector3.UP, way), way * 0.603 + Vector3(0, 0.55 + 0.14 * (i % 2), 0)), range(10).map(func(k: int) -> Vector2: return Vector2.from_angle(TAU * k / 10.0 + PI / 2.0) * (size if k % 2 == 0 else size * 0.45)), 0.035, Color("#ffdf6a") if i % 2 == 0 else Color("#e8f1ff"), LACK, 0.6, 0.01)
	# Sechskantstifte: Lack mit Goldstreifen, gewellter Schnitt, Holz, Mine
	var stifte := [[Vector3(-0.08, 0.2, 0.05), Vector3(-0.6, 2.62, 0.46), "#f0c02c"], [Vector3(0.02, 0.2, -0.16), Vector3(0.25, 2.64, -0.63), "#f0892c"], [Vector3(0.18, 0.2, 0.0), Vector3(0.7, 2.62, 0.02), "#e0402f"], [Vector3(-0.16, 0.2, -0.08), Vector3(-0.52, 2.65, -0.34), "#3fae48"], [Vector3(0.0, 0.2, 0.18), Vector3(0.21, 2.65, 0.59), "#3a78d8"]]
	for i in stifte.size():
		var q: Array = stifte[i]
		var c := Color(q[2])
		var before := b.place
		b.place = before * _richt(q[0], q[1] - q[0]) * Transform3D(Basis(Vector3.UP, i * 0.4), Vector3.ZERO)
		var h: float = (q[1] as Vector3).distance_to(q[0])
		var cut := h - 0.44
		for side in 6:
			var a0 := TAU * side / 6.0
			var a1 := TAU * (side + 1) / 6.0
			var p := Vector3(cos(a0), 0, sin(a0)) * 0.105
			var s := Vector3(cos(a1), 0, sin(a1)) * 0.105
			var out := (p + s).normalized()
			var tone := c.lightened(0.1 * (side % 2))
			var mid := (p + s) * 0.5
			# Lack mit geschwungener Oberkante
			var pts: Array = [p + Vector3.UP * 0.5, s + Vector3.UP * 0.5]
			var top: Array = []
			for k in 5:
				var t := k / 4.0
				top.append(s.lerp(p, t) + Vector3.UP * (cut + 0.07 * sin(PI * t)) - out * 0.012 * sin(PI * t))
			_flaeche(b, pts + top, tone, LACK, 0.8, out)
			# Holzkegel und Mine
			for k in 4:
				var a := top[k + 1] as Vector3
				var d := top[k] as Vector3
				var up := Vector3.UP * (h - 0.13)
				var ra := Vector3(a.x, 0, a.z).normalized() * 0.034
				var rd := Vector3(d.x, 0, d.z).normalized() * 0.034
				_flaeche(b, [a, d, up + rd, up + ra], [Color("#d8a868"), Color("#d8a868"), Color("#f0cf98"), Color("#f0cf98")], HOLZ, 0.0, out + Vector3.UP * 0.25)
				_flaeche(b, [up + ra, up + rd, Vector3.UP * h], c, LACK, 0.4, out + Vector3.UP * 0.25)
			if side % 2 == 0:
				_strich(b, mid + Vector3.UP * (cut - 0.5) + out * 0.001, mid + Vector3.UP * (cut - 0.1) + out * 0.001, 0.02, out, Color("#ffe9a8"), 0.7)
			for y: float in [cut - 0.6, cut - 0.66]:
				_strich(b, p.lerp(s, 0.12) + Vector3.UP * y + out * 0.0015, p.lerp(s, 0.88) + Vector3.UP * y + out * 0.0015, 0.024, out, Color("#eec032"), 0.8)
		b.place = before


# --- Wüste, Baustelle, Brücke ---

func m_wegweiser(b: M) -> void:
	var r := _wuerfel(12)
	var wood := Color("#c48a50")
	# Pfosten mit Rissen und Seil
	_dreh(b, Transform3D.IDENTITY, _hoch([[0.105, -0.05], [0.09, 0.3], [0.082, 0.9], [0.086, 1.6], [0.078, 2.2], [0.074, 2.5], [0.05, 2.52], [0, 2.52]]), 11, Color("#5d3a22"), HOLZ, 0.0, func(u: float, p: Vector2) -> Color: return Color("#5d3a22").darkened(0.2 * absf(sin(u * TAU * 2.5 + p.y))).lightened(0.12 * smoothstep(1.0, 2.5, p.y)))
	for i in 5:
		_ring(b, Vector3(0, 0.93 + i * 0.026, 0), 0.087, 0.014, Vector3(0.12 * (1 if i % 2 else -1), 1, 0), Color("#c9ab72").darkened(0.12 * (i % 2)), STRICK, 0.0, 12, Vector3.ONE, Callable(), 4)
	_rohr(b, [Vector3(0.05, 0.95, -0.09), Vector3(0.1, 0.87, -0.12), Vector3(0.07, 0.76, -0.11), Vector3(0.1, 0.68, -0.1)], [0.013, 0.012, 0.011, 0.016], Color("#c9ab72"), STRICK, 0.0, 5, 3)
	# Drei Pfeilbretter mit ausgesplitterten Enden
	for q: Array in [[0.2, 2.14, 1.0, "FORT", 0.05], [-0.2, 1.71, -1.0, "MINE", -0.06], [0.2, 1.32, 1.0, "ZIEL", -0.03]]:
		var x: float = q[2]
		var form := _hoch([[0.75, 0.0], [0.52, 0.215], [0.46, 0.2], [0.1, 0.215], [-0.3, 0.205], [-0.66, 0.215], [-0.69, 0.13], [-0.74, 0.1], [-0.68, 0.04], [-0.75, -0.03], [-0.7, -0.09], [-0.745, -0.15], [-0.7, -0.21], [-0.2, -0.205], [0.12, -0.215], [0.46, -0.2], [0.52, -0.215]])
		var before := b.place
		b.place = before * Transform3D(Basis.from_euler(Vector3(0.0, 0.05 * x, q[4])), Vector3(q[0], q[1], -0.115))
		var start := b.points.size()
		var tone := wood.lightened(r.randf() * 0.12).darkened(r.randf() * 0.15)
		_platte(b, Transform3D.IDENTITY, form.map(func(p: Vector2) -> Vector2: return Vector2(p.x * x, p.y)), 0.075, tone, HOLZ, 0.0, 0.018, tone.darkened(0.35), func(p: Vector2) -> Color: return tone.darkened(0.25 * smoothstep(0.45, 0.75, absf(p.x))))
		_maser(b, start, 0.25)
		# Risse und Astlöcher
		for c: Array in [[-0.74, 0.03, -0.38, 0.05], [-0.72, -0.1, -0.5, -0.085], [0.3, 0.15, 0.56, 0.13], [0.1, -0.16, 0.42, -0.15], [-0.4, 0.17, -0.1, 0.165]]:
			_strich(b, Vector3(c[0] * x, c[1], -0.039), Vector3(c[2] * x, c[3], -0.039), 0.009, Vector3.FORWARD, Color("#5a3a20"))
		_niete(b, Vector3(0.36 * x, -0.12, -0.036), Vector3.FORWARD, 0.022, Color("#6d4526"), 7, 0.0)
		# Eingebrannte Schrift und Pfeil
		_schrift(b, q[3], Vector3(-0.08 * x, 0, -0.0405), 0.21, Vector3.LEFT, Vector3.UP, Color("#3f2412"), 0.0, 0.2, HOLZ)
		for t: float in [-1.0, 1.0]:
			_strich(b, Vector3(0.62 * x, 0, -0.0405), Vector3(0.5 * x, 0.1 * t, -0.0405), 0.035, Vector3.FORWARD, Color("#b3352a"))
		b.place = before
		for t: float in [-1.0, 1.0]:
			_niete(b, Vector3(t * 0.035, q[1] + t * 0.13, -0.155), Vector3.FORWARD, 0.02, Color("#5b5f6c"), 7, 0.5)
	# Hut auf der Spitze: geschwungene Krempe, eingedrückte Krone, Band
	var hut := Color("#8d5a34")
	for side: float in [-1.0, 1.0]:
		b.inside = side < 0.0
		b.grid(4, 28, func(u: float, v: float) -> Vector3:
			var a := TAU * u
			var rad := lerpf(0.12, 0.26, v)
			return Vector3(cos(a) * rad, 2.53 + 0.07 * v * v * pow(absf(cos(a)), 2.0) - 0.015 * v * pow(absf(sin(a)), 2.0) + side * 0.006, sin(a) * rad), hut, LEDER, 0.05, func(_u: float, v: float) -> Color: return hut.darkened(0.2 * smoothstep(0.7, 1.0, v)))
	b.inside = false
	b.grid(8, 24, func(u: float, v: float) -> Vector3:
		var a := TAU * u
		var rad := 0.135 * pow(cos(v * PI / 2.0), 0.45) * lerpf(1.0, 0.92, v)
		var dent := 0.05 * exp(-pow(sin(a) * rad / 0.05, 2.0)) * smoothstep(0.55, 1.0, v)
		return Vector3(cos(a) * rad, 2.53 + 0.235 * sin(v * PI / 2.0) - dent, sin(a) * rad), hut, LEDER, 0.05)
	_dreh(b, Transform3D(Basis.IDENTITY, Vector3(0, 2.545, 0)), _hoch([[0.137, 0], [0.142, 0.01], [0.141, 0.035], [0.134, 0.045]]), 20, Color("#3f2618"), LEDER, 0.2)
	_niete(b, Vector3(0, 2.567, -0.138), Vector3.FORWARD, 0.024, MESSING, 6)
	# Steine und Grasbüschel am Fuß
	for q: Array in [[0.2, 0.06, 0.12, 0.29, 3], [-0.16, -0.02, 0.1, 0.17, 5], [0.06, -0.04, -0.13, 0.13, 8], [-0.1, -0.06, -0.1, 0.1, 11]]:
		b.blob(Vector3(q[0], q[1], q[2]), Vector3(q[3], q[3] * 0.85, q[3]), Color("#b86a3a"), FELS, 0.0, 0.42, q[4], 0.75 if q[3] > 0.2 else 0.5, func(_u: float, v: float) -> Color: return Color("#a05528").lerp(Color("#d08a55"), v))
	_bueschel(b, Vector3(-0.2, -0.03, -0.06), Vector3.UP, 9, 0.26, 0.012, 0.16, Color("#b9a455"), 3, LAUB, 0.35)


func m_paletten(b: M) -> void:
	var r := _wuerfel(21)
	var wood := Color("#a87045")
	for i in 5:
		var before := b.place
		b.place = before * Transform3D(Basis(Vector3.UP, [0.02, -0.03, 0.035, -0.015, 0.01][i]), Vector3([0.0, 0.02, -0.03, 0.015, 0.0][i], i * 0.162, 0))
		for x: float in [-0.56, 0.0, 0.56]:
			_brett(b, Vector3(x, 0.05, 0), Vector3(0.1, 0.1, 1.1), wood.darkened(0.2), r, Vector3.ZERO, 0.008, 0.006)
		for k in 5:
			_brett(b, Vector3(0, 0.124, -0.49 + k * 0.245), Vector3(1.29 + r.randf_range(-0.02, 0.02), 0.042, 0.17), wood, r, Vector3.ZERO, 0.007, 0.006)
		if i == 4 or i == 2:
			for x: float in [-0.56, 0.0, 0.56]:
				for t: float in [-0.04, 0.04]:
					_niete(b, Vector3(x + t * 0.5, 0.146, -0.49 + t), Vector3.UP, 0.01, Color("#6a6f7c"), 5, 0.4)
		if i % 2 == 0:
			_schrift(b, "KL 07", Vector3(0.0, 0.05, -0.5525), 0.05, Vector3.LEFT, Vector3.UP, Color("#3a2414"))
		b.place = before
	# Säcke im Verband, Nähte an den Enden, Aufdruck
	var jute := Color("#d9c5a0")
	for k in 8:
		var x := -0.3 if k % 2 == 0 else 0.3
		var z := -0.25 if (k / 2) % 2 == 0 else 0.25
		var y := 0.945 if k < 4 else 1.235
		var before := b.place
		b.place = before * Transform3D(Basis.from_euler(Vector3(r.randf_range(-0.03, 0.03), r.randf_range(-0.07, 0.07), r.randf_range(-0.04, 0.04))), Vector3(x + r.randf_range(-0.015, 0.015), y, z))
		var tone := jute.darkened(r.randf() * 0.14)
		b.grid(9, 16, func(u: float, v: float) -> Vector3:
			# längs x, Querschnitt ein Kissen, die Enden laufen in eine flache Naht aus
			var t := v * 2.0 - 1.0
			var a := TAU * (u + 0.03)
			var full := pow(maxf(0.0, 1.0 - pow(absf(t), 3.4)), 0.5)
			var bulge := 1.0 + 0.05 * sin(t * 7.0 + a * 2.0 + k)
			return Vector3(t * 0.265, signf(sin(a)) * pow(absf(sin(a)), 0.7) * maxf(0.15 * full * bulge, 0.008), signf(cos(a)) * pow(absf(cos(a)), 0.6) * lerpf(0.185, 0.225, full)), tone, SAND, 0.0, func(_u: float, v: float) -> Color: return tone.darkened(0.25 * smoothstep(0.78, 1.0, absf(v * 2.0 - 1.0))))
		_paar(func(s: float) -> void:
			_block(b, Vector3(s * 0.262, 0, 0), Vector3(0.03, 0.018, 0.37), tone.darkened(0.15), STRICK, 0.0, 0.005)
			for i in 6:
				_strich(b, Vector3(s * 0.25, 0.0105, -0.15 + i * 0.06), Vector3(s * 0.272, 0.0105, -0.13 + i * 0.06), 0.008, Vector3.UP, Color("#7b4a2a")))
		if z < 0.0:
			for q: Array in [[0.1, 0.05], [-0.1, 0.05]]:
				_strich(b, Vector3(0.13, q[0] * 0.55, -0.232), Vector3(-0.13, q[0] * 0.55, -0.232), 0.013, Vector3.FORWARD, Color("#3a6aa8"))
			_schrift(b, "ZEMENT" if k < 4 else "SAND", Vector3(0, 0, -0.2335), 0.062, Vector3.LEFT, Vector3.UP, Color("#a83a2c"))
		b.place = before
	# Kiste mit Rahmen, Diagonalen, Griffen und Stempel
	var before := b.place
	b.place = before * Transform3D(Basis.IDENTITY, Vector3(1.305, 0, 0.1))
	_block(b, Vector3(0, 0.25, 0), Vector3(0.63, 0.44, 0.43), Color("#5e3d24"), HOLZ, 0.0, 0.01)
	for i in 4:
		for s: float in [-1.0, 1.0]:
			_brett(b, Vector3(0, 0.085 + i * 0.112, s * 0.222), Vector3(0.64, 0.104, 0.022), Color("#b58654"), r, Vector3.ZERO, 0.006, 0.004)
			_brett(b, Vector3(s * 0.322, 0.085 + i * 0.112, 0), Vector3(0.022, 0.104, 0.44), Color("#b58654"), r, Vector3.ZERO, 0.006, 0.004)
		_brett(b, Vector3(0, 0.472, -0.168 + i * 0.112), Vector3(0.66, 0.024, 0.104), Color("#bd8f5c"), r, Vector3.ZERO, 0.006, 0.004)
	for s: float in [-1.0, 1.0]:
		for t: float in [-1.0, 1.0]:
			_brett(b, Vector3(s * 0.305, 0.25, t * 0.24), Vector3(0.085, 0.49, 0.024), Color("#94653a"), r, Vector3.ZERO, 0.007, 0.0)
			_niete(b, Vector3(s * 0.305, 0.06 if s * t > 0.0 else 0.44, t * 0.252), Vector3(0, 0, t), 0.012, Color("#6a6f7c"), 5, 0.4)
		_brett(b, Vector3(0, 0.25 + s * 0.21, -0.24), Vector3(0.53, 0.07, 0.022), Color("#94653a"), r, Vector3.ZERO, 0.006, 0.0)
	_brett(b, Vector3(0, 0.25, -0.238), Vector3(0.6, 0.065, 0.02), Color("#94653a"), r, Vector3(0, 0, 0.58), 0.006, 0.0)
	for z: float in [-0.12, 0.12]:
		_block(b, Vector3(0, 0.487, z), Vector3(0.67, 0.008, 0.05), Color("#e2ddd0"), LACK, 0.4, 0.002)
		_block(b, Vector3(0.337, 0.25, z), Vector3(0.008, 0.48, 0.05), Color("#e2ddd0"), LACK, 0.4, 0.002)
	b.place = before


func m_sauerstofftanks(b: M) -> void:
	# Riffelblech mit Rand, Ecken und Warnstreifen
	var plate := Color("#6a7088")
	var start := b.points.size()
	_block(b, Vector3(0, 0.045, 0.32), Vector3(1.88, 0.09, 1.62), plate, LACK, 0.3, 0.02)
	for i in 14:
		for k in 5:
			var at := Vector3(-0.82 + i * 0.126, 0.0915, -0.36 + k * 0.34)
			var way := Vector3(0.03, 0, 0.03 if (i + k) % 2 else -0.03)
			_strich(b, at - way, at + way, 0.018, Vector3.UP, plate.lightened(0.3), 0.4)
	_paar(func(s: float) -> void:
		_block(b, Vector3(0, 0.095, 0.32 + s * 0.785), Vector3(1.86, 0.05, 0.05), plate.darkened(0.25), LACK, 0.4, 0.012)
		_block(b, Vector3(s * 0.915, 0.095, 0.32), Vector3(0.05, 0.05, 1.6), plate.darkened(0.25), LACK, 0.4, 0.012)
		for z: float in [-0.42, 1.06]:
			_niete(b, Vector3(s * 0.84, 0.09, z), Vector3.UP, 0.035, STAHL, 6))
	_nur_nah(b, start)
	_nur_fern(b, func(g: M) -> void: _quader(g, Vector3(0, 0.05, 0.32), Vector3(1.88, 0.1, 1.62), plate, LACK, 0.3))
	start = b.points.size()
	for i in 12:
		var x := 0.84 - i * 0.15
		_flaeche(b, [Vector3(x, 0.012, -0.4915), Vector3(x - 0.075, 0.012, -0.4915), Vector3(x - 0.125, 0.076, -0.4915), Vector3(x - 0.05, 0.076, -0.4915)], Color("#ffc62a"), LACK, 0.3, Vector3.FORWARD)
	_nur_nah(b, start)
	var tanks := [[Vector3(-0.45, 0, 0.0), Color("#3790e4"), "O2"], [Vector3(0.4, 0, 0.15), Color("#e0702c"), "H2"], [Vector3(0, 0, 0.75), Color("#3790e4"), "O2"]]
	for q: Array in tanks:
		var at: Vector3 = q[0]
		var c: Color = q[1]
		var before := b.place
		b.place = before * Transform3D(Basis.IDENTITY, at)
		start = b.points.size()
		_dreh(b, Transform3D.IDENTITY, _hoch([[0.3, 0.09], [0.33, 0.1], [0.33, 0.16], [0.3, 0.17], [0.34, 0.22], [0.358, 0.3], [0.36, 0.4], [0.36, 1.2], [0.363, 1.205], [0.363, 1.3], [0.36, 1.305], [0.36, 1.4], [0.345, 1.52], [0.3, 1.63], [0.22, 1.72], [0.12, 1.775], [0.1, 1.79]]), 24, c, LACK, 0.75,
			func(_u: float, p: Vector2) -> Color: return Color("#454a5e") if p.y < 0.2 else (Color("#f4f4f0") if p.y > 1.202 and p.y < 1.303 else c.darkened(0.25 * smoothstep(0.7, 0.2, p.y))))
		# Spannband mit Schloss
		_dreh(b, Transform3D(Basis.IDENTITY, Vector3(0, 0.7, 0)), _hoch([[0.362, -0.05], [0.385, -0.045], [0.385, 0.045], [0.362, 0.05]]), 24, Color("#dfe2ec"), LACK, 0.6)
		_block(b, Vector3(0, 0.7, -0.4), Vector3(0.13, 0.13, 0.035), STAHL, LACK, 0.7, 0.012)
		_niete(b, Vector3(0, 0.7, -0.417), Vector3.FORWARD, 0.03, Color("#d23a3a"), 6)
		_nur_nah(b, start)
		_nur_fern(b, func(g: M) -> void:
			var lay := Transform3D(Basis.IDENTITY, at)
			_dreh(g, lay, _hoch([[0.33, 0.09], [0.36, 0.3], [0.36, 1.42], [0.29, 1.65], [0.1, 1.79]]), 9, c, LACK, 0.75, func(_u: float, p: Vector2) -> Color: return c.darkened(0.3 * float(p.y < 0.2)))
			_dreh(g, lay, _hoch([[0.368, 1.2], [0.368, 1.3]]), 9, Color("#f4f4f0"), LACK, 0.6)
			_dreh(g, lay, _hoch([[0.385, 0.65], [0.385, 0.75]]), 9, Color("#dfe2ec"), LACK, 0.6))
		# Aufschrift und Raute
		_schrift(b, q[2], Vector3(0, 1.0, -0.3635), 0.2, Vector3.LEFT, Vector3.UP, Color("#fdfdf8"), 0.3, 0.19)
		_flaeche(b, [Vector3(0, 0.36, -0.3625), Vector3(0.09, 0.45, -0.3625), Vector3(0, 0.54, -0.3625), Vector3(-0.09, 0.45, -0.3625)], Color("#ffd23a"), LACK, 0.4, Vector3.FORWARD)
		_strich(b, Vector3(0, 0.43, -0.364), Vector3(0, 0.49, -0.364), 0.02, Vector3.FORWARD, Color("#1b1c24"))
		_strich(b, Vector3(0, 0.4, -0.364), Vector3(0, 0.405, -0.364), 0.02, Vector3.FORWARD, Color("#1b1c24"))
		# Ventil mit Handrad und Druckanzeige
		_dreh(b, Transform3D(Basis.IDENTITY, Vector3(0, 1.77, 0)), _hoch([[0.1, 0], [0.1, 0.03], [0.065, 0.045], [0.065, 0.13], [0.085, 0.14], [0.085, 0.17], [0.04, 0.18], [0.03, 0.2], [0, 0.2]]), 12, MESSING, LACK, 0.7)
		_stab(b, Vector3(0, 1.86, 0), Vector3(0, 1.86, -0.13), 0.032, 0.028, MESSING, LACK, 0.7, 8)
		_dreh(b, _richt(Vector3(0, 1.86, -0.12), Vector3.FORWARD), _hoch([[0.075, 0], [0.08, 0.01], [0.08, 0.035], [0.066, 0.04], [0.064, 0.034], [0, 0.034]]), 14, STAHL, LACK, 0.6, func(_u: float, p: Vector2) -> Color: return Color("#fbfbf6") if p.x < 0.065 and p.y > 0.03 else STAHL)
		_strich(b, Vector3(0, 1.86, -0.1555), Vector3(-0.035, 1.895, -0.1555), 0.01, Vector3.FORWARD, Color("#d8262e"))
		_ring(b, Vector3(0.0, 1.9, 0.115), 0.06, 0.014, Vector3.BACK, Color("#c93038"), LACK, 0.5, 14, Vector3.ONE, Callable(), 5)
		_stab(b, Vector3(0, 1.88, 0.03), Vector3(0, 1.9, 0.12), 0.018, 0.018, STAHL, LACK, 0.6, 6)
		b.place = before
	# Schläuche mit Kupplungen
	for q: Array in [[tanks[0][0], tanks[1][0], 2.1], [tanks[1][0], tanks[2][0], 2.02]]:
		var a: Vector3 = q[0] + Vector3(0, 1.94, 0)
		var c: Vector3 = q[1] + Vector3(0, 1.94, 0)
		_rohr(b, [a, a + Vector3(0, 0.08, 0) + (c - a) * 0.12, a.lerp(c, 0.5) + Vector3(0, q[2] - 1.97, 0), c + Vector3(0, 0.08, 0) - (c - a) * 0.12, c], [0.034], Color("#22242f"), GLATT, 0.25, 8, 5)
		for e: Vector3 in [a, c]:
			_dreh(b, Transform3D(Basis.IDENTITY, e - Vector3(0, 0.02, 0)), _hoch([[0.045, 0], [0.05, 0.01], [0.05, 0.05], [0.04, 0.06]]), 8, STAHL, LACK, 0.7)


func m_haengebruecke(b: M) -> void:
	var r := _wuerfel(17)
	var dark := Color("#5e3f2b")
	var plank := Color("#8f6340")
	var rope := Color("#b2966c")
	var hang := func(x: float) -> float: return 3.19 + 0.033 * x * x
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var at := Vector3(sx * 5.0, 0, sz * 0.8)
			_dreh(b, Transform3D(Basis.IDENTITY, at), _hoch([[0.215, -0.13], [0.2, 0.2], [0.185, 1.5], [0.19, 3.0], [0.175, 4.6], [0.17, 5.35], [0.14, 5.4], [0, 5.42]]), 10, dark, HOLZ, 0.0, func(u: float, p: Vector2) -> Color: return dark.darkened(0.22 * absf(sin(u * TAU * 2.5 + p.y * 0.8))).lerp(Color("#5c6a3a"), 0.4 * smoothstep(0.7, 0.0, p.y)))
			_dreh(b, Transform3D(Basis.IDENTITY, at + Vector3(0, 5.36, 0)), _hoch([[0.2, 0], [0.22, 0.03], [0.21, 0.07], [0.0, 0.17]]), 8, Color("#7b5638"), HOLZ, 0.0)
			# Seilwicklungen an den Befestigungen
			for y: float in [4.02, 5.02]:
				for i in 4:
					_ring(b, at + Vector3(0, y - 0.09 + i * 0.055, 0), 0.19, 0.03, Vector3(0.06 * (1 if i % 2 else -1), 1, 0), rope.darkened(0.12 * (i % 2)), STRICK, 0.0, 10, Vector3.ONE, Callable(), 4)
			# Kopfband unter der Bühne
			_stab(b, at + Vector3(sx * 0.12, 2.9, 0), at + Vector3(sx * 0.95, 3.88, 0), 0.075, 0.075, dark.lightened(0.08), HOLZ, 0.0, 6, false)
		# Bühne: Balken und Bohlen
		for z: float in [-0.75, 0.75]:
			_brett(b, Vector3(sx * 5.4, 3.93, z), Vector3(1.78, 0.13, 0.14), dark, r, Vector3.ZERO, 0.02, 0.0)
		for i in 7:
			_brett(b, Vector3(sx * (4.63 + i * 0.257), 4.045, 0), Vector3(0.235, 0.085, 2.15 + r.randf_range(-0.05, 0.03)), Color("#a5713f"), r, Vector3.ZERO, 0.016, 0.008)
		# Schräge Bretterwand als Aufgang mit Wangen und Leisten
		var low := Vector3(sx * 5.92, 0.02, 0)
		var top := Vector3(sx * 6.46, 3.97, 0)
		var turn := Vector3(0, 0, -sx * atan2(0.54, 3.95))
		for z: float in [-0.68, 0.68]:
			_brett(b, (low + top) * 0.5 + Vector3(-sx * 0.05, 0, z), Vector3(0.09, 3.98, 0.12), dark, r, turn, 0.014, 0.0)
		for i in 12:
			_brett(b, low.lerp(top, (i + 0.5) / 12.0), Vector3(0.055, 0.29, 1.58 + r.randf_range(-0.05, 0.03)), plank, r, turn, 0.012, 0.014)
	_nur_fern(b, func(g: M) -> void:
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-0.8, 0.8]:
				_stab(g, Vector3(sx * 5.0, -0.13, sz), Vector3(sx * 5.0, 5.5, sz), 0.2, 0.17, dark, HOLZ, 0.0, 4, false)
			_quader(g, Vector3(sx * 5.4, 4.02, 0), Vector3(1.8, 0.16, 2.15), Color("#a5713f"), HOLZ)
			_flaeche(g, [Vector3(sx * 5.9, 0, -0.78), Vector3(sx * 5.9, 0, 0.78), Vector3(sx * 6.46, 3.97, 0.78), Vector3(sx * 6.46, 3.97, -0.78)], plank, HOLZ, 0.0, Vector3(sx, -0.1, 0))
			_flaeche(g, [Vector3(sx * 5.86, 0, -0.78), Vector3(sx * 5.86, 0, 0.78), Vector3(sx * 6.42, 3.97, 0.78), Vector3(sx * 6.42, 3.97, -0.78)], plank.darkened(0.2), HOLZ, 0.0, Vector3(-sx, 0.1, 0))
		for i in 8:
			var a := -4.8 + i * 1.2
			var c := a + 1.2
			for t: float in [-1.0, 1.0]:
				var y := 0.04 * t + 0.04
				_flaeche(g, [Vector3(a, float(hang.call(a)) + y, -0.72), Vector3(a, float(hang.call(a)) + y, 0.72), Vector3(c, float(hang.call(c)) + y, 0.72), Vector3(c, float(hang.call(c)) + y, -0.72)], plank.darkened(0.12 * (i % 2)), HOLZ, 0.0, Vector3(0, t, 0))
			for sz: float in [-0.74, 0.74]:
				for up: float in [0.0, 1.0]:
					_stab(g, Vector3(a, float(hang.call(a)) + up, sz), Vector3(c, float(hang.call(c)) + up, sz), 0.045, 0.045, rope, STRICK, 0.0, 3, false)
				_stab(g, Vector3(a + 0.6, float(hang.call(a + 0.6)), sz), Vector3(a + 0.6, float(hang.call(a + 0.6)) + 1.0, sz), 0.02, 0.02, rope, STRICK, 0.0, 3, false))
	# Laufbohlen, auf den Seilen gebunden
	for i in 23:
		var x := (i - 11) * 0.427
		var y: float = hang.call(x)
		_brett(b, Vector3(x, y + 0.045, r.randf_range(-0.02, 0.02)), Vector3(0.345, 0.07, 1.42 + r.randf_range(-0.07, 0.03)), plank, r, Vector3(0, 0, atan(0.066 * x)), 0.013, 0.02)
	# Vier Tragseile, unten und als Handlauf, mit Hängern
	for sz: float in [-1.0, 1.0]:
		for up: float in [0.0, 1.0]:
			var way: Array = []
			for i in 9:
				var x := -5.0 + i * 1.25
				way.append(Vector3(x, float(hang.call(x)) + up - 0.01, sz * 0.74))
			var start := b.points.size()
			_rohr(b, way, [0.042], rope, STRICK, 0.0, 6, 3, 1.0, func(u: float, v: float) -> Color: return rope.darkened(0.22 * float(int(u * 6.0 + v * 48.0) % 3 == 0)))
			_nur_nah(b, start)
		for i in 12:
			var x := (i - 5.5) * 0.854
			var y: float = hang.call(x)
			_stab(b, Vector3(x, y, sz * 0.74), Vector3(x, y + 1.0, sz * 0.74), 0.017, 0.017, rope.darkened(0.08), STRICK, 0.0, 4, false)
			_perle(b, Vector3(x, y + 1.0, sz * 0.74), 0.06, rope.darkened(0.1), STRICK, 0.0, 3, 6)
			_perle(b, Vector3(x, y - 0.01, sz * 0.74), 0.06, rope.darkened(0.1), STRICK, 0.0, 3, 6)


# --- Süßes ---

func m_zuckerstange(b: M) -> void:
	# Stange: das Gitter dreht sich mit den Streifen, so bleiben ihre Kanten scharf
	var weg := func(t: float) -> Array:   # Ort und Richtung, t in Metern
		if t < 2.7:
			return [Vector3(0, t, 0), Vector3.UP]
		var a := (t - 2.7) / 0.5
		if a < PI:
			return [Vector3(0.5 - cos(a) * 0.5, 2.7 + sin(a) * 0.5, 0), Vector3(sin(a), cos(a), 0)]
		return [Vector3(1.0, 2.7 - (t - 2.7 - PI * 0.5), 0), Vector3.DOWN]
	var ganz := 2.7 + PI * 0.5 + 0.22
	var red := Color("#d8283a")
	var white := Color("#fbf4f2")
	var schritte := [0.0, 0.012, 0.09, 0.17, 0.182, 0.225, 0.231, 0.262, 0.268, 0.5]
	var spalten: Array = schritte + schritte.slice(1).map(func(x: float) -> float: return x + 0.5)
	var cols := spalten.size() - 1
	var rows := 66
	var start := b.points.size()
	b.grid(rows, cols, func(u: float, v: float) -> Vector3:
		var row := roundi(v * rows)
		var t := ganz * clampf((row - 2.0) / (rows - 4.0), 0.0, 1.0)
		var r := 0.165 * (0.0 if row in [0, rows] else (0.8 if row in [1, rows - 1] else 1.0))
		var q: Array = weg.call(t + (0.03 if row >= rows - 1 else (-0.03 if row <= 1 else 0.0)))
		var way: Vector3 = q[1]
		var side := Vector3(way.y, -way.x, 0)
		var s: float = spalten[roundi(u * cols)]
		var a := TAU * s + t * 4.6
		r *= 1.0 + 0.035 * sin(fposmod(s, 0.5) * TAU * 2.0 - 0.6)
		return q[0] + (side * cos(a) + Vector3.BACK * sin(a)) * r, white, LACK, 0.75, func(u: float, _v: float) -> Color:
			var s := fposmod(spalten[roundi(u * cols)], 0.5)
			return red if s > 0.006 and s < 0.175 else (red.lightened(0.1) if s > 0.227 and s < 0.265 else white))
	_nur_nah(b, start)
	_nur_fern(b, func(g: M) -> void:
		var grob := [0.0, 0.02, 0.21, 0.23, 0.5, 0.52, 0.71, 0.73, 1.0]
		g.grid(17, 8, func(u: float, v: float) -> Vector3:
			var q: Array = weg.call(ganz * v)
			var way: Vector3 = q[1]
			var a := TAU * float(grob[roundi(u * 8.0)]) + ganz * v * 4.6
			return q[0] + (Vector3(way.y, -way.x, 0) * cos(a) + Vector3.BACK * sin(a)) * 0.165, white, LACK, 0.75, func(u: float, _v: float) -> Color: return red if roundi(u * 8.0) % 4 in [1, 2] else white))
	# Schneehaufen mit Geleefrüchten
	var k := Koerper.new(GLATT)
	k.grain = 0.0
	var snow := Color("#eef3fb")
	k.ball(Vector3(0, -0.02, 0), Vector3(0.56, 0.13, 0.56), snow, 0.05)
	k.ball(Vector3(0.05, 0.07, 0.03), Vector3(0.33, 0.13, 0.3), snow, 0.08)
	k.ball(Vector3(-0.28, 0.02, -0.18), Vector3(0.2, 0.12, 0.18), snow, 0.08)
	k.ball(Vector3(0.3, 0.0, 0.25), Vector3(0.2, 0.12, 0.2), snow, 0.08)
	k.relief = func(p: Vector3, _n: Vector3) -> float: return 0.008 * sin(p.x * 19.0) * sin(p.z * 23.0)
	_haut(b, k, [], 0.03, 700)
	# Schneekappe oben
	var kappe := Koerper.new(GLATT)
	kappe.grain = 0.0
	kappe.limb([Vector3(0.12, 3.17, 0), Vector3(0.32, 3.31, 0), Vector3(0.55, 3.335, 0), Vector3(0.8, 3.25, 0)], [0.05, 0.085, 0.09, 0.05], snow, 0.03)
	kappe.ball(Vector3(0.3, 3.22, -0.12), Vector3(0.07, 0.11, 0.06), snow, 0.04)
	kappe.ball(Vector3(0.6, 3.24, 0.12), Vector3(0.07, 0.12, 0.06), snow, 0.04)
	kappe.relief = func(p: Vector3, _n: Vector3) -> float: return minf(0.0, 3.36 - p.y)
	_haut(b, kappe, [], 0.022, 420)
	for q: Array in [[Vector3(-0.3, 0.13, -0.33), Color("#48c25e")], [Vector3(0.26, 0.13, -0.32), Color("#ff9a2e")], [Vector3(-0.02, 0.12, -0.43), Color("#e0407a")]]:
		_dreh(b, Transform3D(Basis.IDENTITY, q[0] - Vector3(0, 0.04, 0)), _hoch([[0.075, 0], [0.08, 0.02], [0.066, 0.075], [0.035, 0.105], [0, 0.112]]), 12, q[1], LACK, 0.5)
	# Stechpalme: gezackte Blätter mit Mittelrippe, Beeren, Schleife
	var leaf := Color("#2c8a46")
	for q: Array in [[0.32, 1.0], [PI - 0.32, 1.0], [1.35, 0.72], [-0.55, 0.66], [PI + 0.55, 0.66]]:
		var lay := Transform3D(Basis(Vector3.BACK, q[0]), Vector3(0, 1.5, -0.18))
		var f: float = q[1]
		var before := b.place
		b.place = before * lay
		for side: float in [-1.0, 1.0]:
			b.inside = side > 0.0
			b.grid(12, 4, func(u: float, v: float) -> Vector3:
				var w := (0.115 * sin(PI * pow(v, 0.8)) + (0.045 if roundi(v * 12.0) % 3 == 1 else 0.0) * (1.0 - v * 0.5)) * f
				var t := u * 2.0 - 1.0
				return Vector3((0.06 + v * 0.44) * f, -t * w, -0.05 * sin(PI * v) + 0.035 * absf(t) + side * 0.004), leaf, LAUB, 0.35, func(u: float, v: float) -> Color: return leaf.lightened(0.22 * (1.0 - smoothstep(0.0, 0.5, absf(u * 2.0 - 1.0)))).darkened(0.12 * v))
		b.inside = false
		b.place = before
	for at: Vector3 in [Vector3(-0.055, 1.53, -0.235), Vector3(0.06, 1.535, -0.235), Vector3(0.0, 1.44, -0.24)]:
		_perle(b, at, 0.066, Color("#d42030"), LACK, 0.85, 7, 12)
		_niete(b, at + Vector3(0.005, -0.01, -0.064), Vector3.FORWARD, 0.01, Color("#3a1010"), 5, 0.2)
	_paar(func(x: float) -> void: _rohr(b, [Vector3(x * 0.02, 1.42, -0.2), Vector3(x * 0.07, 1.28, -0.22), Vector3(x * 0.1, 1.14, -0.19), Vector3(x * 0.17, 1.02, -0.2)], [0.03, 0.05, 0.05, 0.055], Color("#e8b430"), LACK, 0.4, 6, 3, 0.16, Callable(), Vector3.RIGHT))


## Umriss einer Kastenbrotscheibe um die Mitte: Winkel -> Halbmesser, Breite rund 1.6, Höhe rund 1.6.
func _brotrand(a: float) -> float:
	var way := Vector2(cos(a), sin(a))
	var best := 9.0
	# unten ein Quader mit runden Ecken, oben zwei Wölbungen
	var p := 7.0
	best = pow(pow(absf(way.x) / 0.72, p) + pow(absf(way.y) / 0.76, p), -1.0 / p)
	if way.y > 0.0:
		var top := pow(pow(absf(way.x) / 0.87, 3.2) + pow(absf(way.y) / 0.83, 3.2), -1.0 / 3.2)
		best = lerpf(best, top, smoothstep(0.12, 0.42, way.y))
	return best


func m_toast(b: M) -> void:
	var n := FastNoiseLite.new()
	n.frequency = 5.5
	n.fractal_octaves = 2
	var r := _wuerfel(5)
	var scheibe := func(lage: Transform3D, seed_: float) -> void:
		var before := b.place
		b.place = before * lage
		var d := 0.155
		# [Anteil am Rand, Tiefe, Kruste]
		var ringe := [[0.0, -1.0, 0.0], [0.2, -1.0, 0.0], [0.38, -1.0, 0.0], [0.54, -1.0, 0.0], [0.68, -1.0, 0.0], [0.79, -1.0, 0.0], [0.87, -0.98, 0.0], [0.905, -0.99, 0.75], [0.955, -0.98, 1.0], [0.99, -0.72, 1.0], [1.0, 0.0, 1.0], [0.99, 0.72, 1.0], [0.955, 0.98, 1.0], [0.9, 0.98, 0.6], [0.6, 1.0, 0.0], [0.3, 1.0, 0.0], [0.0, 1.0, 0.0]]
		var rows := ringe.size() - 1
		var start := b.points.size()
		b.grid(rows, 48, func(u: float, v: float) -> Vector3:
			var q: Array = ringe[roundi(v * rows)]
			var a := -TAU * u
			var far: float = _brotrand(a) * q[0]
			var p := Vector2(cos(a), sin(a)) * far
			var pore: float = 0.022 * minf(0.0, n.get_noise_3d(p.x * 1.6, p.y * 1.6, seed_) + 0.05) * 2.2 * (1.0 - q[2]) * float(q[1] < 0.0)
			var crust: float = 0.008 * n.get_noise_3d(cos(a) * 1.5, sin(a) * 1.5, seed_ + q[1]) * q[2]
			return Vector3(p.x * (1.0 + crust), p.y * (1.0 + crust), q[1] * (d + pore)), Color.WHITE, SAND, 0.0, func(u: float, v: float) -> Color:
			var q: Array = ringe[roundi(v * rows)]
			var a := -TAU * u
			var p := Vector2(cos(a), sin(a)) * _brotrand(a) * float(q[0])
			var toast := smoothstep(-0.25, 0.5, n.get_noise_3d(p.x * 0.5, p.y * 0.5, seed_ + 9.0)) * 0.5
			var crumb := Color("#f3dfb2").lerp(Color("#d9a055"), toast + 0.3 * smoothstep(0.6, 0.9, q[0])).darkened(0.3 * smoothstep(-0.05, -0.4, n.get_noise_3d(p.x * 1.6, p.y * 1.6, seed_)))
			if q[1] > 0.0:   # Rückseite: wenige Ringe, daher ruhige Farbe
				crumb = Color("#eccf98").lerp(Color("#d6a25c"), smoothstep(0.5, 0.95, q[0]))
			return crumb.lerp(Color("#b06a2a").lerp(Color("#8a4a1c"), 0.5 + 0.5 * n.get_noise_2d(a * 0.4, seed_)), q[2]))
		_pol(b, start, 48, Vector3.FORWARD)
		_pol(b, b.points.size() - 49, 48, Vector3.BACK)
		# Poren als kleine dunkle Mulden
		for i in 16:
			var a := r.randf() * TAU
			var far := _brotrand(a) * r.randf_range(0.2, 0.84)
			var s := r.randf_range(0.012, 0.028)
			_flaeche(b, range(6).map(func(k: int) -> Vector3: return Vector3(cos(a) * far + cos(TAU * k / 6.0) * s * 1.3, sin(a) * far + sin(TAU * k / 6.0) * s, -d - 0.0035)), Color("#c08a48"), SAND, 0.0, Vector3.FORWARD)
		b.place = before
	var front := Transform3D(Basis.from_euler(Vector3(0.16, 0.0, 0.0)).scaled_local(Vector3(1.09, 1.07, 1.1)), Vector3(-0.03, 0.8, -0.2))
	scheibe.call(front, 1.0)
	scheibe.call(Transform3D(Basis.from_euler(Vector3(0.2, -0.14, -0.05)).scaled_local(Vector3(1.05, 1.06, 1.1)), Vector3(0.44, 0.82, 0.38)), 7.0)
	# Marmelade mit Nasen und Kernen, Butter schmilzt
	var before := b.place
	b.place = before * front
	var jam := Color("#c4222f")
	var k := Koerper.new(LACK, 0.85)
	k.grain = 0.0
	k.ball(Vector3(0.02, 0.1, -0.15), Vector3(0.5, 0.4, 0.05), jam, 0.05)
	k.ball(Vector3(-0.3, 0.02, -0.15), Vector3(0.26, 0.3, 0.05), jam, 0.05)
	k.ball(Vector3(0.36, 0.2, -0.15), Vector3(0.22, 0.24, 0.05), jam, 0.05)
	for q: Array in [[-0.38, -0.15, -0.44, 0.075], [-0.12, -0.2, -0.33, 0.06], [0.14, -0.2, -0.62, 0.08], [0.4, 0.0, -0.36, 0.065]]:
		k.limb([Vector3(q[0], q[1], -0.155), Vector3(q[0] + 0.01, q[2], -0.165)], [q[3], q[3] * 0.75], jam, 0.05, 3)
		k.ball(Vector3(q[0] + 0.01, q[2], -0.175), Vector3(1, 1.15, 0.8) * q[3], jam, 0.02)
	k.relief = func(p: Vector3, _n: Vector3) -> float: return 0.011 * sin(p.x * 17.0 + p.y * 6.0) * sin(p.y * 15.0)
	k.tint = func(p: Vector3, _n: Vector3, c: Color) -> Color: return c.darkened(0.25 * smoothstep(-0.3, 0.3, sin(p.x * 11.0) * sin(p.y * 9.0)))
	_haut(b, k, [], 0.026, 1300)
	for i in 14:
		var a := i * 2.4
		var far := 0.34 * sqrt((i + 0.5) / 14.0)
		_niete(b, Vector3(cos(a) * far * 1.15, 0.06 + sin(a) * far * 0.85, -0.206), Vector3.FORWARD, 0.017, Color("#7a0f1c"), 5, 0.6)
	var gelb := Color("#ffe07a")
	_kasten(b, Vector3(0.09, 0.2, -0.205), Vector3(0.52, 0.46, 0.045), gelb.lightened(0.1), LACK, 0.8, 0.8, 6, 16, Vector3(0, 0, 0.2))
	_block(b, Vector3(0.09, 0.24, -0.265), Vector3(0.35, 0.31, 0.12), gelb, LACK, 0.55, 0.035, Vector3(0.05, 0.08, 0.22))
	b.place = before
	# Krümel
	for q: Array in [[0.22, -0.74, 0.095], [-0.58, -0.75, 0.085], [0.62, -0.87, 0.08], [-0.94, -0.52, 0.06], [0.92, -0.5, 0.06], [-0.2, -0.9, 0.04], [0.42, -0.62, 0.035]]:
		b.blob(Vector3(q[0], q[2] * 0.62, q[1]), Vector3.ONE * q[2], Color("#c98a48") if q[2] != 0.085 else Color("#eccb90"), SAND, 0.0, 0.35, roundi(q[0] * 100.0), 0.5)


func m_croissant(b: M) -> void:
	var n := FastNoiseLite.new()
	n.frequency = 2.6
	# Mittellinie: Sichel, die Spitzen zeigen nach hinten
	var weg := func(t: float) -> Vector3: return Vector3(1.17 * sin(t * 1.35) / sin(1.35), 0.41 - 0.09 * t * t, -0.27 + 0.87 * pow(absf(t), 2.1))
	var rows := 104
	var stufe := func(u: float, t: float) -> float:   # 0..1 innerhalb einer Teiglage, Lagen laufen schräg um die Rolle
		return absf(t) * 5.6 + 0.42 - 0.3 * cos(TAU * (u - 0.25)) * (1.0 - 0.4 * absf(t)) + 0.05 * n.get_noise_2d(u * 3.0, t)
	b.grid(rows, 26, func(u: float, v: float) -> Vector3:
		var t := v * 2.0 - 1.0
		var c: Vector3 = weg.call(t)
		var d := ((weg.call(minf(t + 0.02, 1.0)) as Vector3) - (weg.call(maxf(t - 0.02, -1.0)) as Vector3)).normalized()
		var side := d.cross(Vector3.UP).normalized()
		var top := side.cross(d).normalized()
		var a := TAU * u
		var f := fposmod(stufe.call(u, t), 1.0)
		var lage := floorf(stufe.call(u, t))
		var dick := 0.5 * pow(maxf(0.0, 1.0 - pow(absf(t), 2.3)), 0.62) * (1.0 - 0.05 * lage) + 0.0
		var ridge := 0.93 + 0.13 * (1.0 - pow(f, 1.6)) * smoothstep(0.0, 0.07, f)
		var streif := 0.012 * sin(a * 9.0 + t * 14.0 + 6.0 * n.get_noise_2d(t * 3.0, u * 2.0))
		var p := c + (side * cos(a) * 0.98 + top * sin(a)) * dick * (ridge + streif)
		p.y = maxf(p.y, -0.05 + 0.02 * absf(cos(a)))
		return p, Color.WHITE, GLATT, 0.4, func(u: float, v: float) -> Color:
		var t := v * 2.0 - 1.0
		var f := fposmod(stufe.call(u, t), 1.0)
		var back := sin(TAU * u)
		var c := Color("#cf8433").lerp(Color("#8e4a17"), smoothstep(0.55, 0.05, f) * 0.75).lerp(Color("#f0c57c"), 0.85 * smoothstep(0.8, 1.0, f))
		c = c.lerp(Color("#dca055"), 0.5 * smoothstep(-0.2, -0.8, back))
		return c.darkened(0.12 * maxf(0.0, sin(TAU * u * 9.0 + t * 14.0))).darkened(0.25 * smoothstep(0.85, 1.0, absf(t))))
	# Blättchen und Krümel
	var r := _wuerfel(2)
	for i in 9:
		var a := r.randf() * TAU
		b.blob(Vector3(cos(a) * r.randf_range(0.5, 0.95), 0.012, -0.12 + sin(a) * 0.52), Vector3(r.randf_range(0.03, 0.06), 0.014, r.randf_range(0.025, 0.045)), Color("#d89a4c"), GLATT, 0.2, 0.7, i, 0.35)
	for i in 34:   # Hagelzucker
		var t := r.randf_range(-0.72, 0.72)
		var c: Vector3 = weg.call(t)
		var a := r.randf_range(0.7, PI - 0.7)
		var dick := 0.5 * pow(1.0 - pow(absf(t), 2.3), 0.62) * (1.0 - 0.05 * floorf(stufe.call(a / TAU, t))) * (0.945 + 0.13 * (1.0 - pow(fposmod(stufe.call(a / TAU, t), 1.0), 1.6)))
		var d := ((weg.call(t + 0.02) as Vector3) - (weg.call(t - 0.02) as Vector3)).normalized()
		var side := d.cross(Vector3.UP).normalized()
		_block(b, c + (side * cos(a) * 0.98 + side.cross(d).normalized() * sin(a)) * dick, Vector3.ONE * r.randf_range(0.022, 0.034), Color("#fffaf0"), LACK, 0.5, 0.006, Vector3(r.randf() * 3.0, r.randf() * 3.0, 0))


func m_zuckerwatte(b: M) -> void:
	var pink := Color("#ee84c4")
	var white := Color("#fbf3f2")
	var rot := Color("#e0447a")
	# Dach: zehn Bahnen mit Volant und Lichterkette
	var mitte := Vector3(0, 0, 0.2)
	var dach := func(u: float, v: float) -> Vector3:
		var a := TAU * u
		var bay := 0.5 - 0.5 * cos(a * 10.0)
		var rad := lerpf(0.02, 1.12, v) * (1.0 - 0.025 * bay * v)
		return mitte + Vector3(cos(a) * rad, 2.64 - 0.47 * pow(v, 0.9) - 0.04 * bay * sin(PI * v), sin(a) * rad)
	for bay in 10:
		var tone := white if bay % 2 == 0 else Color("#ff9ad2")
		for side: float in [-1.0, 1.0]:
			b.inside = side < 0.0
			b.grid(4, 3, func(u: float, v: float) -> Vector3: return dach.call((bay + u) / 10.0, v) - Vector3(0, 0.0 if side > 0.0 else 0.01, 0), tone, GLATT, 0.0, func(_u: float, v: float) -> Color: return tone.darkened(0.08 * v if side > 0.0 else 0.2))
			b.grid(1, 6, func(u: float, v: float) -> Vector3:
				var p: Vector3 = dach.call((bay + u) / 10.0, 1.0)
				return p + Vector3(0, -v * (0.05 + 0.06 * sin(PI * u)), 0) + (p - mitte - Vector3.UP * p.y).normalized() * 0.004 * side, tone, GLATT, 0.0)
		b.inside = false
		_perle(b, (dach.call(bay / 10.0, 1.0) as Vector3) - Vector3(0, 0.075, 0), 0.034, [Color("#ffe27a"), Color("#8fe9ff"), Color("#ff9ad2")][bay % 3], LACK, -1.0, 4, 7)
	_dreh(b, Transform3D(Basis.IDENTITY, mitte + Vector3(0, 2.62, 0)), _hoch([[0.06, 0], [0.05, 0.03], [0.02, 0.04], [0.035, 0.065], [0, 0.09]]), 10, MESSING, LACK, 0.7)
	# Wagenkasten mit Rahmen, Feldern, Tresen
	var start := b.points.size()
	_block(b, Vector3(0, 0.62, 0), Vector3(1.42, 0.66, 0.82), pink, LACK, 0.4, 0.05)
	_block(b, Vector3(0, 0.98, 0), Vector3(1.5, 0.07, 0.9), white, LACK, 0.5, 0.025)
	_block(b, Vector3(0, 0.29, 0), Vector3(1.46, 0.06, 0.86), rot, LACK, 0.5, 0.02)
	_block(b, Vector3(0, 0.63, -0.412), Vector3(1.24, 0.52, 0.02), rot, LACK, 0.4, 0.01)
	_block(b, Vector3(0, 0.63, -0.42), Vector3(1.18, 0.46, 0.02), Color("#ffe3f1"), LACK, 0.4, 0.008)
	_paar(func(x: float) -> void:
		for y: float in [0.45, 0.63, 0.81]:
			_niete(b, Vector3(x * 0.54, y, -0.43), Vector3.FORWARD, 0.026, [Color("#ffd23a"), Color("#6fc4ff"), Color("#ff7ac2")][roundi((y - 0.45) / 0.18)], 7, 0.6))
	_schrift(b, "SUPER", Vector3(0, 0.735, -0.4325), 0.15, Vector3.LEFT, Vector3.UP, rot, 0.4, 0.2)
	_schrift(b, "ZUCKER", Vector3(0, 0.52, -0.4325), 0.13, Vector3.LEFT, Vector3.UP, Color("#7a4ac0"), 0.4, 0.2)
	_paar(func(x: float) -> void:
		_block(b, Vector3(x * 0.71, 0.62, -0.38), Vector3(0.07, 0.64, 0.09), white, LACK, 0.5, 0.02)
		_block(b, Vector3(x * 0.712, 0.63, 0.02), Vector3(0.02, 0.46, 0.6), Color("#ffc4e4"), LACK, 0.4, 0.008)
		# Gedrehte Dachstangen
		_dreh(b, Transform3D(Basis.IDENTITY, Vector3(x * 0.65, 0.98, 0.2)), _hoch([[0.055, 0], [0.055, 0.03], [0.032, 0.05]]), 10, MESSING, LACK, 0.7)
		b.grid(18, 8, func(u: float, v: float) -> Vector3:
			var a := TAU * u + v * 14.0
			return Vector3(x * 0.65 + cos(a) * 0.03, 1.0 + v * 1.24, 0.2 + sin(a) * 0.03), white, LACK, 0.6, func(u: float, _v: float) -> Color: return rot if int(u * 8.0 + 0.5) % 4 < 2 else white)
		# Speichenrad
		var hub := Vector3(x * 0.8, 0.32, 0.1)
		_ring(b, hub, 0.305, 0.042, Vector3.RIGHT, Color("#4a3a4c"), GLATT, 0.2, 26, Vector3.ONE, Callable(), 6)
		_ring(b, hub, 0.262, 0.022, Vector3.RIGHT, white, LACK, 0.5, 24, Vector3.ONE, Callable(), 5)
		_dreh(b, _richt(hub - Vector3(x * 0.05, 0, 0), Vector3(x, 0, 0)), _hoch([[0.05, 0], [0.05, 0.075], [0.03, 0.095], [0, 0.1]]), 10, MESSING, LACK, 0.7)
		for i in 8:
			var a := TAU * i / 8.0
			_stab(b, hub + Vector3(0, cos(a) * 0.04, sin(a) * 0.04), hub + Vector3(0, cos(a) * 0.255, sin(a) * 0.255), 0.013, 0.013, white, LACK, 0.5, 5, false)
		_stab(b, Vector3(x * 0.5, 0.3, 0.38), Vector3(x * 0.5, 0.72, 0.72), 0.02, 0.02, STAHL, LACK, 0.6, 7)
		_stab(b, Vector3(x * 0.55, 0.0, -0.3), Vector3(x * 0.55, 0.28, -0.3), 0.028, 0.03, white, LACK, 0.5, 8))
	_nur_nah(b, start)
	_nur_fern(b, func(g: M) -> void:
		_quader(g, Vector3(0, 0.62, 0), Vector3(1.42, 0.68, 0.82), pink, LACK, 0.4)
		_quader(g, Vector3(0, 0.98, 0), Vector3(1.5, 0.07, 0.9), white, LACK, 0.5)
		_flaeche(g, [Vector3(0.6, 0.38, -0.425), Vector3(-0.6, 0.38, -0.425), Vector3(-0.6, 0.88, -0.425), Vector3(0.6, 0.88, -0.425)], Color("#ffe3f1"), LACK, 0.4, Vector3.FORWARD)
		_paar(func(x: float) -> void:
			var hub := Vector3(x * 0.8, 0.32, 0.1)
			_stab(g, Vector3(x * 0.65, 0.98, 0.2), Vector3(x * 0.65, 2.24, 0.2), 0.036, 0.036, Color("#f0a0b8"), LACK, 0.5, 4, false)
			_ring(g, hub, 0.3, 0.05, Vector3.RIGHT, Color("#4a3a4c"), GLATT, 0.2, 10, Vector3.ONE, Callable(), 3)
			for k in 2:
				var d := Vector3(0, cos(k * PI / 2.0), sin(k * PI / 2.0)) * 0.27
				var e := Vector3(0, -d.z, d.y).normalized() * 0.025
				for t: float in [-1.0, 1.0]:
					_flaeche(g, [hub - d - e, hub - d + e, hub + d + e, hub + d - e], white, LACK, 0.5, Vector3(t, 0, 0))))
	_stab(b, Vector3(-0.8, 0.32, 0.1), Vector3(0.8, 0.32, 0.1), 0.025, 0.025, STAHL, LACK, 0.6, 7, false)
	_stab(b, Vector3(-0.56, 0.72, 0.72), Vector3(0.56, 0.72, 0.72), 0.026, 0.026, rot, LACK, 0.5, 8)
	# Drei Zuckerwatten in Papiertüten auf einer Halterung
	_block(b, Vector3(0, 1.2, -0.15), Vector3(1.24, 0.03, 0.12), white, LACK, 0.5, 0.01)
	_paar(func(x: float) -> void: _stab(b, Vector3(x * 0.58, 1.0, -0.15), Vector3(x * 0.58, 1.2, -0.15), 0.016, 0.016, STAHL, LACK, 0.6, 6, false))
	for q: Array in [[0.5, Color("#ffe39a")], [0.0, Color("#9fd6ff")], [-0.5, Color("#ff9fd8")]]:
		var x: float = q[0]
		var c: Color = q[1]
		_dreh(b, Transform3D(Basis.IDENTITY, Vector3(x, 1.03, -0.15)), _hoch([[0, 0], [0.012, 0], [0.075, 0.42]]), 12, white, GLATT, 0.0, func(u: float, _p: Vector2) -> Color: return rot if int(u * 12.0) % 3 == 0 else white)
		var k := Koerper.new(GLATT)
		k.grain = 0.0
		k.ball(Vector3(x, 1.6, -0.15), Vector3(0.17, 0.16, 0.17), c, 0.04)
		for i in 9:
			var a := i * 2.4
			var y := 1.0 - (i + 0.5) / 4.5
			k.ball(Vector3(x + cos(a) * 0.125 * sqrt(1.0 - y * y), 1.6 + y * 0.115, -0.15 + sin(a) * 0.125 * sqrt(1.0 - y * y)), Vector3.ONE * (0.075 + 0.015 * (i % 3)), c.lightened(0.12 * (i % 2)), 0.025)
		k.relief = func(p: Vector3, _n: Vector3) -> float: return 0.006 * sin(p.x * 70.0 + p.y * 30.0) * sin(p.y * 60.0 - p.z * 40.0)
		_haut(b, k, [], 0.02, 520)
	# Zuckertopf mit gesponnener Watte auf dem Tresen
	_dreh(b, Transform3D(Basis.IDENTITY, Vector3(0, 1.01, 0.17)), _hoch([[0.2, 0], [0.24, 0.03], [0.27, 0.14], [0.285, 0.15], [0.275, 0.165], [0.23, 0.06], [0, 0.05]]), 20, STAHL.lightened(0.25), LACK, 0.75)
	b.blob(Vector3(0, 1.1, 0.17), Vector3(0.19, 0.07, 0.19), Color("#ffc0e6"), GLATT, 0.0, 0.5, 3, 0.7)


