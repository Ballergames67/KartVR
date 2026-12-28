extends "res://tools/wesen_modelle.gd"
## Tiere im Meer und in der Luft: Hai, Delfin, Rochen, Krake, Wale, Quallen, Seepferdchen, Schildkröte, Sternenfuchs
## und die Schwärme am Himmel. Bewegung wird nach dem Bauen je Ecke gesetzt (_bewege), so reißt nirgends etwas auf.

const FELS_ := 1

## Winzige Dreiecke am Rand der Kreisbahn, damit das Modell nicht zu früh ausgeblendet wird (auch in der groben Fassung).
var marken := {
	hai_kreis = [Vector3(-4.2, 1.9, 0)],
	rochen_kreis = [Vector3(-3.6, 1.6, 0)],
	delfin_sprung = [Vector3(-4.5, -8.6, 0), Vector3(4.5, 3.2, 0)],
}


func _init() -> void:
	fern = {hai = 500, hai_kreis = 500, delfin = 450, delfin_sprung = 450, rochen = 450, rochen_kreis = 450, krake_gross = 1000, wal = 700, sternenwal = 900,
		qualle = 1000, nebelqualle = 600, seepferdchen = 600, clownfische = 650, schildkroete = 600, sternenfuchs = 600, tentakel = 900,
		moewen = 650, kraniche = 650, adler = 600, geier = 650, fledermaeuse = 700, drachen = 700, flugsaurier = 700}


## Schwärme und Weichtiere: Beim Ausdünnen fielen Federn und Fäden weg, darum wird die grobe Fassung eigens gebaut (Meta "grob").
const GROB: Array[String] = ["moewen", "kraniche", "adler", "geier", "fledermaeuse", "drachen", "flugsaurier", "qualle", "nebelqualle", "krake_gross", "tentakel"]


func _grob() -> M:
	var t := M.new()
	t.set_meta("grob", true)
	return t


func _bauen(job: Dictionary) -> void:
	super(job)
	if job.kind in GROB:
		var g := _grob()
		call("m_" + job.kind, g)
		var box := AABB(g.points[0], Vector3.ZERO)
		for p in g.points:
			box = box.expand(p)
		_shade(g.points, g.normals, g.uvs, g.corners, box, 60.0, box.position.y > -0.5)
		for i in g.colors.size():
			g.uvs[i].y = 0.0 if g.colors[i].a < 0.1 else g.uvs[i].y * 0.6
		job.b_lod = g
	for key: String in ["b", "b_lod"]:
		var old: M = job[key]
		var part := M.new()
		for field: String in ["points", "normals", "colors", "uvs", "corners", "_moves_a", "_moves_b", "_moving"]:
			part.set(field, old.get(field))
		job[key] = part
		for p: Vector3 in marken.get(job.kind, []):
			part.move(0)
			var start := part.points.size()
			for i in 3:
				part._add(p, Vector3.UP, Color("#2c2e40"), 0)
				part.corners.append(start + i)


# --- Helfer ---

func _kurve(way: Array, t: float) -> Vector3:
	var last := way.size() - 1
	var x := clampf(t, 0.0, 1.0) * last
	var i := mini(int(x), last - 1)
	return (way[i] as Vector3).cubic_interpolate(way[i + 1], way[maxi(i - 1, 0)], way[mini(i + 2, last)], x - i)


func _zahl(values: Array, t: float) -> float:
	var x := clampf(t, 0.0, 1.0) * (values.size() - 1)
	var i := mini(int(x), values.size() - 2)
	return lerpf(values[i], values[i + 1], smoothstep(0.0, 1.0, x - i))


## Schlauch durch die Punkte. exact = Unterteilung auch in der groben Fassung beibehalten. bump(u, v) vervielfacht den Halbmesser, squash drückt ihn quer zur Seite side flach.
func _rohr(b: M, way: Array, radii: Array, c: Color, skin: int, gloss: float, cols: int, rows: int, tint := Callable(), side := Vector3.RIGHT, squash := 1.0, bump := Callable(), exact := false) -> void:
	if b.has_meta("grob") and not exact:
		cols = 3 if cols < 14 else 7
		rows = clampi(rows / 3, 1, 14) if cols < 7 else 14
	var spots := PackedVector3Array()
	var sides := PackedVector3Array()
	var ways := PackedVector3Array()
	var s := side
	for r in rows + 1:
		var t := float(r) / rows
		var to := (_kurve(way, t + 0.01) - _kurve(way, t - 0.01)).normalized()
		s = s - to * s.dot(to)
		s = s.normalized() if s.length() > 0.01 else to.cross(Vector3(0.3, 0.8, 0.5)).normalized()
		spots.append(_kurve(way, t))
		sides.append(s)
		ways.append(to)
	b.grid(rows, cols, func(u: float, v: float) -> Vector3:
		var r := roundi(v * rows)
		var a := TAU * u
		var wide := _zahl(radii, v) * (float(bump.call(u, v)) if bump.is_valid() else 1.0)
		return spots[r] + (sides[r] * cos(a) + sides[r].cross(ways[r]) * sin(a) * squash) * wide, c, skin, gloss, tint)


## Flosse oder Flügelblatt zwischen Vorder- und Hinterkante (Punkte von der Wurzel zur Spitze), thick = halbe Dicke an der Wurzel.
func _blatt(b: M, front: Array, back: Array, thick: float, c: Color, skin: int, gloss: float, rows: int, cols: int, tint := Callable(), wave := Callable()) -> void:
	var way := (_kurve(front, 1.0) + _kurve(back, 1.0) - front[0] - back[0] as Vector3).normalized()
	var chord: Vector3 = (front[0] - back[0]).normalized()
	b.grid(rows, cols, func(u: float, v: float) -> Vector3:
		var f := _kurve(front, v)
		var h := _kurve(back, v)
		if wave.is_valid():
			h += (h - f) * float(wave.call(v))
		var half := (f - h) * 0.5 * sqrt(maxf(0.0, 1.0 - pow(maxf(0.0, (v - 0.8) / 0.2), 2.0)))   # runde Spitze
		if half.length() < thick * 0.12:
			half = chord * thick * 0.12
		var out := half.cross(way).normalized()
		var a := TAU * u
		return (f + h) * 0.5 + half * cos(a) + out * sin(a) * (0.6 + 0.4 * cos(a)) * thick * (1.0 - 0.8 * v), c, skin, gloss, tint)


## Eine Feder: flache Raute, vorn rund. up = Oberseite, lift biegt die Spitze hoch.
func _feder(b: M, root: Vector3, tip: Vector3, wide: float, up: Vector3, c: Color, end: Color, rows := 3, lift := 0.0) -> void:
	var way := tip - root
	var dir := way.normalized()
	var flat := dir.cross(up).normalized()
	var over := flat.cross(dir)
	b.grid(rows, 4, func(u: float, v: float) -> Vector3:
		var a := TAU * u
		var w := wide * _zahl([0.6, 0.95, 1.05, 1.0, 0.5], v)
		return root + way * v + up * lift * v * v + flat * cos(a) * w + over * sin(a) * maxf(wide * 0.13, 0.004), c, FELL, 0.0,
		func(u: float, v: float) -> Color: return c.lerp(end, smoothstep(0.55, 0.8, v)).darkened(0.18 if u > 0.4 and u < 0.6 else 0.0))


## Auge wie in der Grundlage, aber Iris und Pupille sind auf eine Kugel gemalt: saubere Kreise statt ausgefranster Schnittkanten.
func _auge(b: M, at: Vector3, r: float, to: Vector3, iris := Color("#4a2a14"), lid := Color("#3a2a20"), white := Color("#f4efe6"), closed := 0.28) -> void:
	if b.has_meta("grob"):
		_auglein(b, at, r, to, iris, white, 5)
		return
	var before := b.place
	var z := to.normalized()
	var x := Vector3.UP.cross(z).normalized()
	b.place = before * Transform3D(Basis(x, z.cross(x), z), at)
	var ring := [0.02, 0.44, 0.48, 0.74, 0.94, 1.0, 1.5, 2.2]
	b.grid(7, 16, func(u: float, v: float) -> Vector3:
		var h: float = ring[roundi(v * 7)]
		var bulge := 1.0 + 0.07 * smoothstep(1.1, 0.5, h)
		return Vector3(cos(TAU * u) * sin(h), sin(TAU * u) * sin(h), cos(h) * bulge) * r, white, 0, 0.95,
		func(u: float, v: float) -> Color:
			var row := roundi(v * 7)
			if row < 2:
				return Color("#0c0a0c")
			return iris.darkened(0.35) if row == 2 or row == 4 else (iris.lightened(0.12 - 0.18 * sin(TAU * u)) if row == 3 else white))
	b.blob(Vector3(r * 0.3, r * 0.36, r * 0.9), Vector3.ONE * r * 0.17, Color.WHITE, 0, -1.0, 0.0, 0, 0.3)
	for part: Array in [[1.0, closed], [-1.0, closed * 0.45]]:
		b.grid(4, 10, func(u: float, v: float) -> Vector3:
			var a := PI * u
			var h: float = lerpf(PI / 2.0, PI / 2.0 - PI * part[1] * 1.15, v) * part[0]
			return Vector3(-cos(a) * cos(h), sin(h), sin(a) * cos(h)) * r * 1.1, lid, FELL)
	b.place = before


## Sparsames Auge für Schwarmtiere: eine Halbkugel mit gemalter Pupille.
func _auglein(b: M, at: Vector3, r: float, to: Vector3, iris: Color, white := Color("#f2ede2"), cols := 8) -> void:
	var z := to.normalized()
	var x := Vector3.UP.cross(z).normalized()
	var y := z.cross(x)
	var ring := [0.03, 0.5, 0.56, 0.86, 0.92, 1.3, 1.75]
	b.grid(6, cols, func(u: float, v: float) -> Vector3:
		var h: float = ring[roundi(v * 6)]
		return at + (z * cos(h) + (x * cos(TAU * u) + y * sin(TAU * u)) * sin(h)) * r, white, 0, 0.9,
		func(u: float, v: float) -> Color:
			var row := roundi(v * 6)
			if row == 1 and u > 0.1 and u < 0.3:
				return Color.WHITE
			return Color("#0d0b10") if row < 2 else (iris if row < 4 else white))


## Setzt die Bewegung aller Ecken ab from: rule(p) -> [Art, Drehpunkt, Tempo, Ausschlag, Versatz] oder [].
func _bewege(b: M, from: int, rule: Callable, spin := 0.0) -> void:
	b._moving = true
	var back := b.place.affine_inverse()
	for i in range(from, b.points.size()):
		var r: Array = rule.call(back * b.points[i])
		if r.is_empty():
			r = [0, Vector3.ZERO, 0.0, 0.0, 0.0]
		var pivot: Vector3 = b.place * (r[1] as Vector3)
		b._moves_a[i * 4] = pivot.x
		b._moves_a[i * 4 + 1] = pivot.y
		b._moves_a[i * 4 + 2] = pivot.z
		b._moves_a[i * 4 + 3] = r[0]
		b._moves_b[i * 4] = r[2]
		b._moves_b[i * 4 + 1] = r[3]
		b._moves_b[i * 4 + 2] = r[4]
		b._moves_b[i * 4 + 3] = spin


## Setzt eine Abschrift von t an den Ort at. shift versetzt den Takt, spin = Umlauf um die Modellmitte, paint färbt um.
func _stempel(b: M, t: M, at: Transform3D, shift := 0.0, spin := 0.0, paint := Callable()) -> void:
	b._moving = true
	var start := b.points.size()
	var turn := at.basis.inverse().transposed()
	var size := at.basis.get_scale().y
	for i in t.points.size():
		b.points.append(at * t.points[i])
		b.normals.append((turn * t.normals[i]).normalized())
		b.colors.append(paint.call(t.colors[i]) if paint.is_valid() else t.colors[i])
		b.uvs.append(t.uvs[i])
		var pivot := at * Vector3(t._moves_a[i * 4], t._moves_a[i * 4 + 1], t._moves_a[i * 4 + 2])
		var kind := t._moves_a[i * 4 + 3]
		b._moves_a.append_array([pivot.x, pivot.y, pivot.z, kind if kind > 0.0 else 7.0])
		b._moves_b.append_array([t._moves_b[i * 4], t._moves_b[i * 4 + 1] * (size if kind > 6.5 else 1.0), t._moves_b[i * 4 + 2] + shift, spin])
	for i in t.corners:
		b.corners.append(start + i)


## Schwarm auf Kreisbahnen: jedes Tier blickt in Flugrichtung (Umlauf gegen den Uhrzeigersinn).
func _schwarm(b: M, t: M, spots: Array, spin: float, beat: float, paints := []) -> void:
	for i in spots.size():
		var p: Vector3 = spots[i]
		_stempel(b, t, Transform3D(Basis(Vector3.UP, atan2(-p.z, p.x)), p), i * beat, spin, paints[i % paints.size()] if not paints.is_empty() else Callable())


## Spiegelt: baut dasselbe für rechts und links.
func _gespiegelt(b: M, build: Callable) -> void:
	var before := b.place
	build.call()
	b.place = before * Transform3D(Basis.from_scale(Vector3(-1, 1, 1)), Vector3.ZERO)
	build.call()
	b.place = before


## Nächste Ecke der Haut ab from: [Ort, Normale] in eigenen Koordinaten.
func _nah(b: M, from: int, to: Vector3, end := -1) -> Array:
	var back := b.place.affine_inverse()
	var best := 1e9
	var hit := from
	for i in range(from, b.points.size() if end < 0 else end):
		var d := (back * b.points[i]).distance_squared_to(to)
		if d < best:
			best = d
			hit = i
	return [back * b.points[hit], (back.basis * b.normals[hit]).normalized()]


## Verstreute Orte auf der Haut, mindestens gap auseinander, wo wanted(p, n) wahr ist.
func _streu(b: M, from: int, count: int, gap: float, wanted: Callable, seed_ := 1) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var back := b.place.affine_inverse()
	var end := b.points.size()
	var out := []
	for turn in count * 60:
		if out.size() >= count:
			break
		var i := rng.randi_range(from, end - 1)
		var p := back * b.points[i]
		var n := (back.basis * b.normals[i]).normalized()
		if wanted.call(p, n) and not out.any(func(o: Array) -> bool: return (o[0] as Vector3).distance_to(p) < gap):
			out.append([p, n])
	return out


## Leuchtender Stern, flach auf der Haut: points Zacken.
func _stern(b: M, at: Vector3, n: Vector3, r: float, c: Color, zacken := 4) -> void:
	var side := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
	var over := side.cross(n)
	var deep := r * 0.22
	b.grid(2, zacken * 2, func(u: float, v: float) -> Vector3:
		var k := roundi(u * zacken * 2)
		var w := r * (1.0 if k % 2 == 0 else 0.34) * (1.0 if v > 0.2 else 0.03) * (0.98 if v > 0.8 else 1.0)
		var a := TAU * u
		return at + (side * cos(a) - over * sin(a)) * w + n * (deep if v < 0.2 else (0.0 if v < 0.8 else -deep)), c, 0, -1.0)


## Heller Fleck, flach auf der Haut.
func _fleck(b: M, at: Vector3, n: Vector3, r: float, c: Color) -> void:
	var side := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
	var over := side.cross(n)
	b.grid(1, 7, func(u: float, v: float) -> Vector3:
		return at + (side * cos(TAU * u) - over * sin(TAU * u)) * r * maxf(v, 0.03) - n * v * v * 0.01, c, HAUT, 0.3)


# --- Hai ---

func m_hai(b: M) -> void:
	_hai(b)


func m_hai_kreis(b: M) -> void:
	b.place = Transform3D(Basis.IDENTITY, Vector3(4.2, 0.6, 0))
	_hai(b, 0.38)


func _hai(b: M, spin := 0.0) -> void:
	var top := Color("#5a6c86")
	var dark := Color("#3f4e66")
	var low := Color("#eceff1")
	var k := Koerper.new(HAUT, 0.35)
	k.limb([Vector3(0, 1.5, -2.33), Vector3(0, 1.49, -2.05), Vector3(0, 1.45, -1.5), Vector3(0, 1.41, -0.7), Vector3(0, 1.41, 0.1), Vector3(0, 1.43, 0.95), Vector3(0, 1.47, 1.75), Vector3(0, 1.52, 2.3)],
		[0.07, 0.21, 0.4, 0.55, 0.54, 0.36, 0.16, 0.09], top, 0.1, 4)
	k.ball(Vector3(0, 1.17, -1.3), Vector3(0.33, 0.24, 0.62), low, 0.1)
	k.ball(Vector3(0, 1.13, -0.3), Vector3(0.42, 0.34, 0.9), low, 0.15)
	k.cut(Vector3(0, 1.19, -1.78), Vector3(0.36, 0.075, 0.3), Color("#7c2f38"), 0.03, Vector3(0.12, 0, 0))
	_paar(func(s: float) -> void:
		k.ball(Vector3(s * 0.27, 1.55, -1.62), Vector3(0.1, 0.07, 0.15), top, 0.08)
		k.cut(Vector3(s * 0.13, 1.4, -2.16), Vector3(0.03, 0.02, 0.05), dark, 0.02))
	k.relief = func(p: Vector3, n: Vector3) -> float:
		if absf(n.x) < 0.35 or absf(p.y - 1.42) > 0.27 or p.z < -1.2 or p.z > -0.55:
			return 0.0
		var d := absf(fposmod(p.z + 1.18 + (p.y - 1.42) * 0.25, 0.125) - 0.0625)
		return -0.03 * smoothstep(0.035, 0.0, d)
	k.tint = func(p: Vector3, n: Vector3, c: Color) -> Color:
		if c.r - c.b > 0.15:
			return c
		var line := 1.31 + 0.05 * sin(p.z * 3.1) + 0.03 * sin(p.z * 9.0)
		var out := low.lerp(top.lerp(dark, smoothstep(0.3, 1.0, n.y)), smoothstep(-0.035, 0.035, p.y - line))
		if absf(n.x) > 0.35 and absf(p.y - 1.42) < 0.25 and p.z > -1.2 and p.z < -0.56:
			out = out.darkened(0.55 * smoothstep(0.04, 0.0, absf(fposmod(p.z + 1.18 + (p.y - 1.42) * 0.25, 0.125) - 0.0625)))
		return out
	var from := b.points.size()
	k.into(b, 0.042, 4300)
	var end := b.points.size()
	var shade := func(u: float, v: float) -> Color: return top.lerp(dark, 0.35 + 0.65 * v)
	var fin := func(front: Array, back: Array, thick: float, rows: int) -> void: _blatt(b, front, back, thick, top, HAUT, 0.3, rows, 12, shade)
	fin.call([Vector3(0, 1.82, -0.6), Vector3(0, 2.4, -0.18), Vector3(0, 2.82, 0.32)], [Vector3(0, 1.8, 0.42), Vector3(0, 2.25, 0.2), Vector3(0, 2.8, 0.4)], 0.07, 8)
	fin.call([Vector3(0, 1.48, 1.95), Vector3(0, 1.98, 2.42), Vector3(0, 2.44, 2.95)], [Vector3(0, 1.45, 2.42), Vector3(0, 1.82, 2.62), Vector3(0, 2.4, 3.0)], 0.06, 8)
	fin.call([Vector3(0, 1.52, 1.95), Vector3(0, 1.13, 2.28), Vector3(0, 0.8, 2.62)], [Vector3(0, 1.52, 2.42), Vector3(0, 1.24, 2.5), Vector3(0, 0.82, 2.68)], 0.05, 7)
	fin.call([Vector3(0, 1.62, 1.35), Vector3(0, 1.75, 1.5), Vector3(0, 1.84, 1.66)], [Vector3(0, 1.6, 1.62), Vector3(0, 1.7, 1.65), Vector3(0, 1.82, 1.72)], 0.025, 4)
	fin.call([Vector3(0, 1.28, 1.3), Vector3(0, 1.14, 1.45), Vector3(0, 1.06, 1.6)], [Vector3(0, 1.3, 1.58), Vector3(0, 1.17, 1.6), Vector3(0, 1.07, 1.66)], 0.025, 4)
	_gespiegelt(b, func() -> void:
		_blatt(b, [Vector3(0.36, 1.24, -0.62), Vector3(1.05, 1.08, -0.3), Vector3(1.77, 0.84, 0.42)], [Vector3(0.36, 1.22, 0.2), Vector3(0.95, 1.06, 0.2), Vector3(1.72, 0.83, 0.53)], 0.07, top, HAUT, 0.3, 9, 12,
			func(u: float, v: float) -> Color: return low.lerp(Color(0.5, 0.56, 0.64), v) if u > 0.02 and u < 0.48 else top.lerp(dark, v))
		_blatt(b, [Vector3(0.16, 1.18, 0.62), Vector3(0.32, 1.04, 0.8), Vector3(0.42, 0.95, 1.0)], [Vector3(0.16, 1.18, 0.95), Vector3(0.28, 1.05, 0.98), Vector3(0.4, 0.95, 1.05)], 0.03, top, HAUT, 0.3, 4, 8, shade))
	_paar(func(s: float) -> void:
		var spot := _nah(b, from, Vector3(s * 0.4, 1.55, -1.66), end)
		_auge(b, spot[0] - spot[1] * 0.035, 0.088, Vector3(s, 0.12, -0.55), Color("#2c4a63"), dark, Color("#f4f2ec"), 0.3))
	# Zahnreihe im Oberkiefer
	for i in 13:
		var a := PI * (0.06 + 0.88 * i / 12.0)
		var spot := _nah(b, from, Vector3(cos(a) * 0.3, 1.27, -1.74 - sin(a) * 0.27), end)
		b.spike(spot[0] + Vector3(0, 0.03, 0), spot[0] + Vector3(0, -0.075, 0.01), 0.026, Color("#fbf8f0"), 0, 0.6, 3)
	_bewege(b, from, func(p: Vector3) -> Array:
		if absf(p.x) > 0.62:
			return [6, Vector3(signf(p.x) * 0.5, 1.15, -0.2), 1.6, 0.16 * smoothstep(0.6, 1.2, absf(p.x)), 0.0]
		var t := clampf((p.z + 1.3) / 4.3, 0.0, 1.0)
		return [12, Vector3.ZERO, 3.4, 0.03 + 0.36 * t * t, -2.4 * t], spin)


# --- Delfin ---

func m_delfin(b: M) -> void:
	_delfin(b)
	_bewege(b, 0, func(p: Vector3) -> Array:
		var t := clampf((p.z + 1.2) / 3.2, 0.0, 1.0)
		return [7, Vector3.ZERO, 5.0, 0.02 + 0.3 * t * t + 0.12 * maxf(0.0, absf(p.x) - 0.4) * (1.0 - t), -2.0 * t])


func m_delfin_sprung(b: M) -> void:
	b.place = Transform3D(Basis.IDENTITY, Vector3(0, 0.7, 0))
	_delfin(b)
	b.place = Transform3D.IDENTITY
	_bewege(b, 0, func(_p: Vector3) -> Array: return [1, Vector3(0, -1.9, 0), -1.3, 0.3, 0.0])


func _delfin(b: M) -> void:
	var top := Color("#4f7fb4")
	var dark := Color("#35608f")
	var mid := Color("#8db4d6")
	var low := Color("#f1f3f2")
	var k := Koerper.new(HAUT, 0.45)
	k.limb([Vector3(0, 0.95, -1.62), Vector3(0, 1.0, -1.25), Vector3(0, 1.0, -0.6), Vector3(0, 0.99, 0.05), Vector3(0, 0.97, 0.75), Vector3(0, 0.91, 1.35), Vector3(0, 0.89, 1.75)],
		[0.2, 0.34, 0.42, 0.43, 0.3, 0.14, 0.08], top, 0.1, 4)
	k.ball(Vector3(0, 1.1, -1.42), Vector3(0.25, 0.23, 0.27), top, 0.08)
	k.limb([Vector3(0, 0.87, -1.55), Vector3(0, 0.84, -1.82), Vector3(0, 0.85, -2.0)], [0.15, 0.095, 0.055], top, 0.06)
	k.ball(Vector3(0, 0.79, -1.72), Vector3(0.11, 0.06, 0.24), low, 0.04)
	k.cut(Vector3(0, 1.36, -1.14), Vector3(0.05, 0.03, 0.025), Color("#20364f"), 0.02)
	var mouth := func(z: float) -> float: return 0.835 + 0.13 * pow(clampf((z + 1.98) / 0.62, 0.0, 1.0), 2.2)
	k.relief = func(p: Vector3, _n: Vector3) -> float:
		return -0.02 * smoothstep(0.03, 0.0, absf(p.y - mouth.call(p.z))) if p.z < -1.32 else 0.0
	k.tint = func(p: Vector3, n: Vector3, c: Color) -> Color:
		if c.r + c.g + c.b < 0.8:
			return c
		var line := 0.86 + 0.07 * sin(p.z * 2.2 + 0.6)
		var out := low.lerp(mid, smoothstep(-0.03, 0.03, p.y - line))
		out = out.lerp(top.lerp(dark, smoothstep(0.4, 1.0, n.y)), smoothstep(-0.03, 0.04, p.y - line - 0.13 - 0.05 * sin(p.z * 2.6)))
		if p.z < -1.32:
			out = out.darkened(0.6 * smoothstep(0.022, 0.0, absf(p.y - mouth.call(p.z))))
		return out
	var from := b.points.size()
	k.into(b, 0.032, 4000)
	var end := b.points.size()
	var shade := func(_u: float, v: float) -> Color: return top.lerp(dark, 0.3 + 0.6 * v)
	_blatt(b, [Vector3(0, 1.3, -0.36), Vector3(0, 1.72, 0.0), Vector3(0, 1.98, 0.46)], [Vector3(0, 1.3, 0.48), Vector3(0, 1.6, 0.34), Vector3(0, 1.95, 0.52)], 0.055, top, HAUT, 0.4, 9, 12, shade)
	_gespiegelt(b, func() -> void:
		_blatt(b, [Vector3(0.28, 0.86, -0.72), Vector3(0.75, 0.72, -0.46), Vector3(1.15, 0.58, 0.05)], [Vector3(0.28, 0.84, -0.22), Vector3(0.7, 0.71, -0.1), Vector3(1.11, 0.57, 0.14)], 0.05, top, HAUT, 0.4, 8, 12, shade)
		_blatt(b, [Vector3(-0.02, 0.89, 1.5), Vector3(0.4, 0.9, 1.68), Vector3(0.75, 0.88, 2.0)], [Vector3(-0.02, 0.89, 1.92), Vector3(0.36, 0.89, 1.95), Vector3(0.74, 0.88, 2.05)], 0.05, top, HAUT, 0.4, 8, 12, shade))
	_paar(func(s: float) -> void:
		var spot := _nah(b, from, Vector3(s * 0.33, 1.0, -1.34), end)
		_auge(b, spot[0] - spot[1] * 0.03, 0.068, Vector3(s, 0.1, -0.45), Color("#3b2a1e"), dark, Color("#f4f2ec"), 0.25))


# --- Rochen ---

func m_rochen(b: M) -> void:
	_rochen(b)


func m_rochen_kreis(b: M) -> void:
	b.place = Transform3D(Basis.IDENTITY, Vector3(3.6, 0.5, 0))
	_rochen(b, 0.3)


func _rochen(b: M, spin := 0.0) -> void:
	var top := Color("#3f4f96")
	var dark := Color("#27305f")
	var low := Color("#eceaf2")
	var spots := FastNoiseLite.new()
	spots.noise_type = FastNoiseLite.TYPE_CELLULAR
	spots.frequency = 1.9
	var from := b.points.size()
	# Scheibe: Flügel von Spitze zu Spitze in einem Stück
	var front := [Vector3(0, 1.1, -1.08), Vector3(0.3, 1.1, -1.12), Vector3(0.62, 1.1, -0.98), Vector3(1.05, 1.09, -0.62), Vector3(1.55, 1.07, -0.2), Vector3(2.05, 1.03, 0.45)]
	var back := [Vector3(0, 1.08, 1.12), Vector3(0.3, 1.08, 1.05), Vector3(0.62, 1.08, 0.82), Vector3(1.05, 1.07, 0.55), Vector3(1.55, 1.06, 0.45), Vector3(2.03, 1.03, 0.55)]
	b.grid(44, 30, func(u: float, v: float) -> Vector3:
		var x := (1.0 - 2.0 * v)
		var t := absf(x)
		var f := _kurve(front, t)
		var h := _kurve(back, t)
		var a := TAU * u
		var high := (0.31 * exp(-t * t * 26.0) + 0.1 * exp(-t * t * 5.0)) * (1.0 if sin(a) > 0.0 else 0.85) + 0.014
		var p := (f + h) * 0.5 + (f - h) * 0.5 * cos(a)
		p.x *= signf(x) if x != 0.0 else 0.0
		p.y += sin(a) * high * (0.75 + 0.35 * cos(a)) 
		return p, top, HAUT, 0.35, func(u: float, v: float) -> Color:
			var t := absf(1.0 - 2.0 * v)
			if u > 0.52 and u < 0.98:
				# Bauch mit Kiemenspalten
				return low.lerp(Color("#8f8bb8"), smoothstep(0.55, 1.0, t))
			var z := cos(TAU * u)
			var n := spots.get_noise_3d((1.0 - 2.0 * v) * 3.0, z * 2.2, 0.0)
			var c := top.lerp(dark, 0.55 * absf(z) + 0.2 * t)
			# helle Schulterflecken
			var mark := smoothstep(0.1, 0.17, t) * smoothstep(0.5, 0.36, t) * smoothstep(0.05, 0.3, z) * smoothstep(0.86, 0.6, z)
			return c.lerp(Color("#d5dcf6"), maxf(mark * 0.8, smoothstep(-0.8, -0.95, n) * 0.4)))
	var end := b.points.size()
	for spot: Array in _streu(b, from, 34, 0.17, func(p: Vector3, n: Vector3) -> bool: return n.y > 0.5 and p.z > -0.3 and absf(p.x) < 1.7, 9):
		_fleck(b, spot[0] + spot[1] * 0.006, spot[1], 0.025 + 0.035 * fposmod(spot[0].x * 7.3 + spot[0].z * 11.0, 1.0), Color("#c9d3fa"))
	# Fünf Kiemenspalten je Seite am Bauch
	_paar(func(s: float) -> void:
		for i in 5:
			var z := -0.42 + 0.125 * i
			var way := []
			for q: float in [0.0, 0.5, 1.0]:
				var spot := _nah(b, from, Vector3(s * lerpf(0.17, 0.42 - 0.02 * i, q), 0.85, z + 0.05 * q), end)
				way.append(Vector3(s * lerpf(0.17, 0.42 - 0.02 * i, q), spot[0].y + 0.002, z + 0.05 * q - 0.03 * sin(PI * q)))
			_rohr(b, way, [0.004, 0.02, 0.004], Color("#6d6a92"), HAUT, 0.2, 4, 4, Callable(), Vector3.BACK, 0.4))
	# Kopflappen, Maul, Augen
	_gespiegelt(b, func() -> void:
		_blatt(b, [Vector3(0.36, 1.18, -0.92), Vector3(0.44, 1.12, -1.22), Vector3(0.33, 1.04, -1.44)], [Vector3(0.36, 1.0, -0.86), Vector3(0.42, 0.98, -1.12), Vector3(0.32, 0.98, -1.36)], 0.055, dark, HAUT, 0.35, 8, 10,
			func(u: float, _v: float) -> Color: return dark if u < 0.5 else top.lightened(0.15)))
	_rohr(b, [Vector3(-0.31, 1.06, -1.05), Vector3(-0.15, 1.03, -1.12), Vector3(0.15, 1.03, -1.12), Vector3(0.31, 1.06, -1.05)], [0.015, 0.045, 0.045, 0.015], Color("#1b1f3d"), HAUT, 0.2, 8, 10)
	_paar(func(s: float) -> void:
		b.blob(Vector3(s * 0.4, 1.19, -0.86), Vector3(0.09, 0.09, 0.13), dark, HAUT, 0.35, 0.0, 0, 0.6)
		_auge(b, Vector3(s * 0.45, 1.21, -0.9), 0.062, Vector3(s, 0.25, -0.5), Color("#d8a63a"), dark, Color("#f4f2ec"), 0.25))
	# Rückenflosse und Peitschenschwanz
	_blatt(b, [Vector3(0, 1.17, 0.78), Vector3(0, 1.36, 0.98), Vector3(0, 1.47, 1.2)], [Vector3(0, 1.12, 1.18), Vector3(0, 1.28, 1.18), Vector3(0, 1.46, 1.25)], 0.03, dark, HAUT, 0.3, 6, 8)
	_rohr(b, [Vector3(0, 1.1, 0.7), Vector3(0, 1.1, 1.3), Vector3(0, 1.08, 2.2), Vector3(0, 1.12, 3.1), Vector3(0, 1.16, 3.9)], [0.11, 0.065, 0.04, 0.025, 0.006], dark, HAUT, 0.3, 10, 26)
	_bewege(b, from, func(p: Vector3) -> Array:
		var t := maxf(0.0, absf(p.x) - 0.25)
		var back_ := maxf(0.0, p.z - 1.0)
		return [7, Vector3.ZERO, 1.7, -0.05 + 0.36 * t + 0.07 * back_, -0.55 * t - 0.5 * p.z - 0.2 * back_], spin)


# --- Große Krake ---

const ROSA := Color("#e9b9c9")


## Saugnäpfe in zwei Reihen an der Unterseite eines Arms. under = Unterseite an der Wurzel.
func _saugnaepfe(b: M, way: Array, radii: Array, under: Vector3, count: int, first := 0.12, last := 0.95, c := ROSA) -> void:
	if b.has_meta("grob"):
		return
	var u := under
	for i in 60:
		var t := i / 60.0
		var to := (_kurve(way, t + 0.01) - _kurve(way, t - 0.01)).normalized()
		u = (u - to * u.dot(to)).normalized()
		var next := roundi((t - first) / (last - first) * (count - 1))
		var here := first + (last - first) * next / float(count - 1)
		if next < 0 or next >= count or absf(here - t) > 0.5 / 60.0:
			continue
		var r := _zahl(radii, t)
		var side := u.cross(to)
		_paar(func(s: float) -> void:
			var n := (u + side * s * 0.62).normalized()
			var at := _kurve(way, t + (0.35 / count if s > 0.0 else 0.0)) + n * r * 0.93
			var w := r * 0.32
			var x := n.cross(to).normalized()
			var y := x.cross(n)
			var ring := [[0.75, -0.1], [1.0, 0.18], [0.72, 0.34], [0.4, 0.1]]
			b.grid(3, 7, func(p: float, v: float) -> Vector3:
				var q: Array = ring[roundi(v * 3)]
				return at + (x * cos(TAU * p) - y * sin(TAU * p) * -1.0) * w * q[0] + n * w * q[1], c, HAUT, 0.35,
				func(_p: float, v: float) -> Color: return c.darkened(0.45) if v > 0.9 else c))


func m_krake_gross(b: M) -> void:
	var skin := Color("#8a4fb0")
	var light := Color("#c79ade")
	var dark := Color("#5b2f82")
	var warts := FastNoiseLite.new()
	warts.frequency = 1.1
	var k := Koerper.new(HAUT, 0.35)
	k.ball(Vector3(0, 4.75, 0.35), Vector3(1.75, 1.68, 1.8), skin, 0.3, Vector3(-0.15, 0, 0))
	k.ball(Vector3(0, 2.7, -0.1), Vector3(1.2, 1.25, 1.15), skin, 0.6)
	k.ball(Vector3(0, 1.1, 0), Vector3(1.55, 0.85, 1.55), skin, 0.5)
	_paar(func(s: float) -> void: k.ball(Vector3(s * 0.8, 3.05, -0.75), Vector3(0.5, 0.52, 0.5), skin, 0.25))
	k.limb([Vector3(0.95, 2.1, 0.5), Vector3(1.35, 1.95, 0.35), Vector3(1.6, 1.9, 0.05)], [0.35, 0.3, 0.26], light, 0.15)   # Atemrohr
	k.cut(Vector3(1.72, 1.89, -0.12), Vector3(0.17, 0.17, 0.2), dark, 0.05)
	var arms := []
	for i in 8:
		var a := deg_to_rad(-10.0 + 45.0 * i)
		var d := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-d.z, 0, d.x) * (0.55 if i % 4 < 2 else -0.55)
		var way: Array
		var thick: Array
		if i % 2 == 0:
			way = [d * 0.8 + Vector3.UP * 1.35, d * 2.0 + Vector3.UP * 0.55, d * 3.4 + side * 0.8 + Vector3.UP * 0.28, d * 4.7 + side * 0.3 + Vector3.UP * 0.3, d * 5.45 - side * 0.4 + Vector3.UP * 0.75, d * 5.2 - side * 0.8 + Vector3.UP * 1.3, d * 4.7 - side * 0.7 + Vector3.UP * 1.2, d * 4.75 - side * 0.6 + Vector3.UP * 0.9]
			thick = [0.62, 0.52, 0.38, 0.28, 0.21, 0.15, 0.11, 0.07]
		else:
			way = [d * 0.8 + Vector3.UP * 1.4, d * 2.0 + Vector3.UP * 0.6, d * 3.2 + side * 0.4 + Vector3.UP * 0.95, d * 3.9 + side * 0.5 + Vector3.UP * 2.2, d * 3.65 + side * 0.2 + Vector3.UP * 3.5, d * 2.95 - side * 0.2 + Vector3.UP * 4.05, d * 2.55 - side * 0.3 + Vector3.UP * 3.55, d * 2.85 - side * 0.3 + Vector3.UP * 3.2]
			thick = [0.62, 0.52, 0.42, 0.32, 0.24, 0.17, 0.12, 0.07]
		arms.append([way, thick])
		k.limb(way, thick, skin, 0.22, 5)
	k.relief = func(p: Vector3, _n: Vector3) -> float: return 0.018 * smoothstep(0.1, 0.45, warts.get_noise_3dv(p * 2.6)) * smoothstep(1.2, 2.6, p.y)
	k.tint = func(p: Vector3, n: Vector3, c: Color) -> Color:
		if c.is_equal_approx(dark):
			return c
		var out := skin.lerp(dark, smoothstep(-0.1, 0.45, warts.get_noise_3dv(p * 0.7)) * 0.6)
		out = out.lerp(light, smoothstep(0.0, 0.5, warts.get_noise_3dv(p * 0.9 + Vector3(7, 0, 0))) * 0.6)
		return out.lerp(light, smoothstep(-0.25, -0.75, n.y) * 0.75)
	var from := b.points.size()
	if b.has_meta("grob"):
		var paint := func(_u: float, v: float) -> Color: return skin.lerp(light, 0.15 + 0.2 * v)
		b.blob(Vector3(0, 4.75, 0.35), Vector3(1.75, 1.68, 1.8), skin, HAUT, 0.35, 0.0, 0, 0.55)
		b.blob(Vector3(0, 2.4, -0.1), Vector3(1.3, 1.9, 1.3), skin, HAUT, 0.35, 0.0, 0, 0.4)
		for arm: Array in arms:
			_rohr(b, arm[0], arm[1], skin, HAUT, 0.35, 4, 8, paint, Vector3.RIGHT, 1.0, Callable(), true)
	else:
		k.into(b, 0.085, 6300)
	var end := b.points.size()
	for arm: Array in arms:
		_saugnaepfe(b, arm[0], arm[1], Vector3.DOWN, 7, 0.24, 0.88)
	_paar(func(s: float) -> void:
		var spot := _nah(b, from, Vector3(s * 1.05, 3.15, -1.2), end)
		_auge(b, spot[0] - spot[1] * 0.17, 0.36, Vector3(s * 0.55, 0.05, -1.0), Color("#e8a42c"), dark, Color("#f6f0e4"), 0.17))
	_bewege(b, from, func(p: Vector3) -> Array:
		var r := Vector2(p.x, p.z).length()
		if p.y > 3.6 and r < 2.1:
			return [10, Vector3(0, 3.6, 0.2), 1.2, 0.035 * smoothstep(3.6, 4.6, p.y), 0.0]
		var i := roundi(fposmod(rad_to_deg(atan2(p.z, p.x)) + 10.0, 360.0) / 45.0) % 8
		return [5, Vector3.ZERO, 1.1 + 0.1 * (i % 3), 0.09 * smoothstep(1.7, 4.0, r), float(i)] if r > 1.7 else [])


# --- Krakenarme im Piratenmeer ---

func m_tentakel(b: M) -> void:
	var skin := Color("#8e3f74")
	var dark := Color("#5c2450")
	var light := Color("#d28aa6")
	var spots := FastNoiseLite.new()
	spots.frequency = 1.3
	# Schaumige Wasserfläche
	b.grid(1 if b.has_meta("grob") else 6, 16 if b.has_meta("grob") else 48, func(u: float, v: float) -> Vector3:
		var a := TAU * u
		var r := lerpf(3.0, 0.0, v) * (1.0 - 0.03 * (1.0 + sin(a * 7.0) * cos(a * 3.0)) * (1.0 - v))
		return Vector3(cos(a) * maxf(r, 0.01), 0.02 + 0.03 * sin(v * 19.0), sin(a) * maxf(r, 0.01)), Color("#cfe5f0"), 0, 0.5,
		func(u: float, v: float) -> Color: return Color("#eef8fb") if roundi(v * 6) % 2 == 0 else Color("#a8cfe0"))
	var arms := [
		[[Vector3(-1.6, -0.95, 0.4), Vector3(-1.75, 1.2, 0.3), Vector3(-1.95, 3.2, 0.35), Vector3(-1.5, 5.3, 0.6), Vector3(-0.5, 6.35, 0.85), Vector3(0.35, 5.7, 0.95), Vector3(0.3, 4.9, 0.9), Vector3(-0.15, 4.95, 0.85)], 0.0, Vector3.RIGHT],
		[[Vector3(1.5, -0.95, -0.3), Vector3(1.75, 1.0, -0.35), Vector3(1.9, 2.7, -0.2), Vector3(1.5, 4.3, 0.15), Vector3(0.6, 5.15, 0.45), Vector3(-0.25, 4.6, 0.5), Vector3(-0.3, 3.9, 0.45), Vector3(0.1, 3.85, 0.4)], 1.6, Vector3.LEFT],
		[[Vector3(0.2, -0.95, 1.6), Vector3(0.1, 0.8, 1.45), Vector3(0.15, 2.3, 1.6), Vector3(0.3, 3.6, 2.2), Vector3(0.35, 4.15, 3.0), Vector3(0.3, 3.6, 3.75), Vector3(0.25, 3.0, 3.6), Vector3(0.25, 3.05, 3.25)], 3.2, Vector3.BACK],
		[[Vector3(0.3, -0.95, -1.6), Vector3(0.35, 0.6, -1.45), Vector3(0.3, 1.9, -1.6), Vector3(0.2, 2.95, -2.2), Vector3(0.15, 3.4, -3.0), Vector3(0.2, 2.9, -3.75), Vector3(0.25, 2.4, -3.6), Vector3(0.25, 2.45, -3.25)], 4.8, Vector3.FORWARD]]
	for arm: Array in arms:
		var from := b.points.size()
		var way: Array = arm[0]
		var thick := [0.72, 0.6, 0.5, 0.4, 0.3, 0.21, 0.14, 0.05]
		var under: Vector3 = arm[2]
		_rohr(b, way, thick, skin, HAUT, 0.45, 16, 38, func(u: float, v: float) -> Color:
			# u = 0 liegt auf der Unterseite (side = under)
			var low := smoothstep(0.35, 0.75, cos(TAU * u))
			var n := spots.get_noise_3d(cos(TAU * u) * 1.4, sin(TAU * u) * 1.4 + arm[1] * 5.0, v * 9.0)
			return skin.lerp(dark, smoothstep(-0.05, 0.35, n) * 0.75).lerp(light, low * 0.9), under, 1.0,
			func(u: float, v: float) -> float: return 1.0 + 0.05 * sin(v * 95.0) * smoothstep(0.2, -0.6, cos(TAU * u)) - 0.08 * smoothstep(0.8, 1.0, cos(TAU * u)))
		_saugnaepfe(b, way, thick, under, 14, 0.17, 0.96, Color("#f3cdd0"))
		_fleck(b, way[0], Vector3.DOWN, 0.73, dark)   # Boden unter Wasser
		# Schaumkranz, wo der Arm auftaucht
		var foot: Vector3 = _kurve(way, 0.062)
		var foam := b.points.size()
		if not b.has_meta("grob"): b.ring(Vector3(foot.x, 0.05, foot.z), 0.76, 0.1, Vector3.UP, Color("#f4fbfd"), 0, 0.2, 18, Vector3(1, 0.6, 1))
		_bewege(b, from, func(p: Vector3) -> Array: return [6, Vector3(way[0].x, 0, way[0].z), 1.3, 0.18 * smoothstep(0.2, 3.6, p.y), arm[1]])
		_bewege(b, foam, func(_p: Vector3) -> Array: return [10, Vector3(foot.x, 0.05, foot.z), 1.3, 0.05, arm[1]])


# --- Wale ---

func m_wal(b: M) -> void:
	_wal(b, Color("#4a6f9c"), Color("#2f4d74"), Color("#eef0ee"), false)


func m_sternenwal(b: M) -> void:
	b.place = Transform3D(Basis.from_scale(Vector3(1.217, 1.1, 1.172)), Vector3(0, 0, 0))
	_wal(b, Color("#4a45b4"), Color("#2a2470"), Color("#9f9ae6"), true)
	b.place = Transform3D.IDENTITY
	# Sterne aus dem Blasloch
	for i in 5:
		b.move(11, Vector3(0, 1.7, -1.9), 0.8, 2.4, i * 1.25)
		var a := i * 2.4
		_stern(b, Vector3(cos(a) * 0.4, 1.78, -1.95 + sin(a) * 0.35), Vector3(sin(a * 2.0) * 0.6, 0.3, -1).normalized(), 0.2, Color("#ffe88a"), 5)
	b.move(0)


func _wal(b: M, top: Color, dark: Color, low: Color, sterne: bool) -> void:
	var patches := FastNoiseLite.new()
	patches.frequency = 0.5
	patches.fractal_octaves = 3
	var nebel := [Color("#c85ad0"), Color("#4fb8e8")]
	var k := Koerper.new(HAUT, 0.3)
	k.limb([Vector3(0, -0.1, -2.75), Vector3(0, 0.0, -2.0), Vector3(0, 0.0, -0.8), Vector3(0, 0.05, 0.5), Vector3(0, 0.16, 1.9), Vector3(0, 0.36, 3.2), Vector3(0, 0.5, 4.5)],
		[0.72, 1.1, 1.36, 1.28, 0.86, 0.42, 0.2], top, 0.2, 4)
	k.ball(Vector3(0, -0.1, -0.7), Vector3(1.66, 1.2, 2.1), top, 0.3)
	k.ball(Vector3(0, -0.75, -1.9), Vector3(1.2, 0.72, 1.55), low, 0.2)
	k.ball(Vector3(0, 1.22, 2.0), Vector3(0.12, 0.2, 0.42), top, 0.2, Vector3(0.25, 0, 0))
	k.ball(Vector3(0, 0.75, 3.1), Vector3(0.1, 0.16, 0.7), top, 0.15, Vector3(0.12, 0, 0))
	_paar(func(s: float) -> void:
		k.ball(Vector3(s * 1.17, 0.02, -1.55), Vector3(0.24, 0.2, 0.32), top, 0.15)
		k.cut(Vector3(s * 0.1, 1.33, -1.75), Vector3(0.045, 0.1, 0.13), dark.darkened(0.5), 0.05, Vector3(0, s * -0.25, 0)))
	# Maul: läuft vorn hoch und senkt sich zum Auge in ein Lächeln
	var mouth := func(z: float) -> float:
		var t := clampf((z + 3.5) / 2.2, 0.0, 1.0)
		return -0.12 - 0.42 * sin(t * PI * 0.85) + 0.22 * t * t
	k.relief = func(p: Vector3, _n: Vector3) -> float:
		var out := 0.0
		if p.z < -1.25:
			out -= 0.07 * smoothstep(0.09, 0.0, absf(p.y - mouth.call(p.z)))
		var low_ := smoothstep(0.0, -0.2, p.y - (mouth.call(p.z) if p.z < -1.25 else -0.45)) * smoothstep(1.4, 0.2, p.z)
		if low_ > 0.0:
			var a := atan2(p.x, -p.y + 0.35)
			out -= 0.075 * low_ * pow(0.5 + 0.5 * cos(a * 21.0), 2.0)
		return out
	k.tint = func(p: Vector3, n: Vector3, c: Color) -> Color:
		var v := patches.get_noise_3dv(p * 1.3)
		var out := top.lerp(dark, smoothstep(0.2, 1.0, n.y) * 0.7 + smoothstep(0.0, 0.3, v) * 0.3)
		if sterne:
			out = out.lerp(nebel[0], smoothstep(0.12, 0.4, patches.get_noise_3dv(p * 1.1 + Vector3(9, 0, 0))) * 0.6)
			out = out.lerp(nebel[1], smoothstep(0.14, 0.4, patches.get_noise_3dv(p * 1.1 + Vector3(0, 0, 30))) * 0.6)
		var line: float = mouth.call(p.z) if p.z < -1.25 else lerpf(mouth.call(-1.25), -0.15, smoothstep(-1.25, 3.5, p.z)) + 0.09 * sin(p.z * 2.3)
		out = out.lerp(low, smoothstep(0.05, -0.05, p.y - line))
		if p.y < line and p.z < 1.2:
			out = out.lerp(dark, 0.45 * pow(0.5 + 0.5 * cos(atan2(p.x, -p.y + 0.35) * 21.0), 3.0) * smoothstep(1.2, 0.2, p.z))
		if p.z < -1.25:
			out = out.lerp(dark.darkened(0.4), 0.8 * smoothstep(0.05, 0.0, absf(p.y - mouth.call(p.z))))
		if c.r + c.g + c.b < dark.r + dark.g + dark.b - 0.25:
			return c
		return out
	var from := b.points.size()
	k.into(b, 0.07, 6800)
	var end := b.points.size()
	var shade := func(u: float, v: float) -> Color: return (low.lerp(top, v * 0.5) if u > 0.02 and u < 0.48 else top.lerp(dark, 0.2 + 0.6 * v))
	_gespiegelt(b, func() -> void:
		_blatt(b, [Vector3(1.15, -0.5, -1.15), Vector3(1.9, -0.62, -0.95), Vector3(2.6, -0.72, -0.35), Vector3(3.0, -0.75, 0.42)], [Vector3(1.15, -0.55, -0.1), Vector3(1.8, -0.66, 0.0), Vector3(2.4, -0.74, 0.3), Vector3(2.94, -0.76, 0.62)], 0.13, top, HAUT, 0.3, 14, 14, shade, func(v: float) -> float: return 0.05 * sin(v * 22.0))
		_blatt(b, [Vector3(-0.05, 0.5, 4.15), Vector3(0.6, 0.53, 4.35), Vector3(1.3, 0.55, 4.75), Vector3(1.8, 0.5, 5.4)], [Vector3(-0.05, 0.5, 4.95), Vector3(0.55, 0.52, 5.2), Vector3(1.2, 0.53, 5.28), Vector3(1.77, 0.5, 5.5)], 0.12, top, HAUT, 0.3, 14, 14, shade, func(v: float) -> float: return 0.05 * sin(v * 30.0)))
	_paar(func(s: float) -> void:
		var spot := _nah(b, from, Vector3(s * 1.4, 0.05, -1.7), end)
		_auge(b, spot[0] - spot[1] * 0.07, 0.19, Vector3(s, 0.1, -0.45), Color("#5a3d22") if not sterne else Color("#ffd86a"), dark, Color("#f4f2ec"), 0.3))
	if sterne:
		for spot: Array in _streu(b, from, 46, 0.55, func(p: Vector3, n: Vector3) -> bool: return p.y > -0.1 and n.y > -0.2 and p.z > -3.2 and absf(p.z + 1.7) + absf(p.y - 0.05) > 0.5, 4):
			var big := fposmod(spot[0].z * 7.7 + spot[0].x * 3.1, 1.0)
			_stern(b, spot[0] + spot[1] * 0.012, spot[1], 0.07 + 0.13 * big * big, Color("#fff6c8") if big > 0.4 else Color("#bfe6ff"))
	else:
		# Seepocken an Kinn, Stirn und Rücken
		var spots := _streu(b, from, 24, 0.16, func(p: Vector3, _n: Vector3) -> bool: return (p.z < -2.7 and p.y < -0.3) or (p.z < -2.4 and p.y > 0.75), 7)
		for spot: Array in spots:
			var r := 0.06 + 0.05 * fposmod(spot[0].x * 13.7 + spot[0].z * 5.1, 1.0)
			var at: Vector3 = spot[0]
			var n: Vector3 = spot[1]
			_rohr(b, [at - n * 0.03, at + n * r * 0.5, at + n * r * 0.85, at + n * r * 0.35], [r * 1.15, r * 0.85, r * 0.5, r * 0.16], Color("#cfcabc"), FELS_, 0.0, 7, 3,
				func(_u: float, v: float) -> Color: return Color("#d6d1c2") if v < 0.9 else Color("#5f5a52"))
	_bewege(b, from, func(p: Vector3) -> Array:
		var t := clampf((p.z + 3.6) / 9.1, 0.0, 1.0)
		return [7, Vector3.ZERO, 0.9, 0.22 + 0.75 * t * t + 0.3 * maxf(0.0, absf(p.x) - 1.3) * (1.0 - t), -2.2 * t])


# --- Quallen ---

func m_qualle(b: M) -> void:
	var t := _grob() if b.has_meta("grob") else M.new()
	_medusa(t, Color("#f08cc8"), Color("#cc3f96"), Color("#ffd2ec"), Color("#ffb4e0"), 0.95)
	_stempel(b, t, Transform3D.IDENTITY)
	_stempel(b, t, Transform3D(Basis(Vector3.UP, 1.1).scaled(Vector3.ONE * 0.75), Vector3(-1.8, 2.2, 1.6)), -1.8, 0.0, func(c: Color) -> Color: return Color.from_hsv(fposmod(c.h - 0.13, 1.0), c.s * 0.85, c.v, c.a))
	_stempel(b, t, Transform3D(Basis(Vector3.UP, 2.3).scaled(Vector3.ONE * 0.69), Vector3(2.4, 1.6, 1.0)), 2.4, 0.0, func(c: Color) -> Color: return Color.from_hsv(fposmod(c.h - 0.32, 1.0), c.s * 0.95, c.v, c.a))


## Qualle: Schirm mit Rippen und gewelltem Saum, vier krause Mundarme, dünne Fäden. Oben y = 0.68, unten -1.77.
func _medusa(b: M, bell: Color, deep: Color, light: Color, glow: Color, fine := 1.0) -> void:
	var from := b.points.size()
	var coarse := b.has_meta("grob")
	var waves := 3 if coarse else roundi(10 * fine)   # vier Ecken je Welle des Saums
	for part: float in [1.0, 0.0]:
		var outer := part > 0.5
		b.inside = not outer
		b.grid(((5 if outer else 2) if coarse else roundi((15 if outer else 5) * fine)), waves * 4, func(u: float, v: float) -> Vector3:
			var a := TAU * u
			var h := v * PI * 0.56
			var r := 0.78 * sin(h) * (1.0 + 0.04 * v * v + 0.035 * cos(a * waves) * v * v * v) * (1.0 if outer else lerpf(0.9, 1.0, v * v * v))
			var y := 0.68 - 0.82 * (1.0 - cos(h)) + 0.035 * cos(a * waves) * pow(v, 5.0) - (0.0 if outer else 0.07 * (1.0 - v))
			r = maxf(r, 0.002)
			return Vector3(cos(a) * r, y, -sin(a) * r), bell, HAUT, 0.4, func(u: float, v: float) -> Color:
				if not outer:
					return deep.darkened(0.15 * (1.0 - v))
				var rib := pow(0.5 + 0.5 * cos(TAU * u * waves), 3.0)
				# Vier Hufeisen scheinen durch den Schirm
				var q := Vector2(cos(TAU * u), sin(TAU * u)) * v
				var ring := 1.0
				for i in 4:
					var m := Vector2(cos(PI * 0.5 * i + 0.4), sin(PI * 0.5 * i + 0.4)) * 0.34
					ring = minf(ring, absf(q.distance_to(m) - 0.15))
				var c := light.lerp(bell, smoothstep(0.05, 0.6, v)).lerp(deep, smoothstep(0.75, 1.0, v) * 0.7)
				return c.lerp(deep, 0.75 * rib * smoothstep(0.3, 0.6, v)).lerp(deep, 0.75 * smoothstep(0.075, 0.03, ring)))
	b.inside = false
	# Leuchtperlen am Saum
	for i in 0 if coarse else waves:
		var a := TAU * (i + 0.5) / waves
		b.grid(3, 5, func(u: float, v: float) -> Vector3:
			var d := Vector3(cos(TAU * u) * sin(PI * v), cos(PI * v), -sin(TAU * u) * sin(PI * v))
			return Vector3(cos(a) * 0.775, -0.315, -sin(a) * 0.775) + d * 0.026, glow, 0, -1.0)
	# Mundarme: gekräuselte Bänder
	for i in 4:
		var a := TAU * i / 4.0 + 0.4
		var d := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-d.z, 0, d.x)
		b.grid(3 if coarse else roundi(18 * fine), 4 if coarse else 8, func(u: float, v: float) -> Vector3:
			var mid := d * (0.12 + 0.12 * sin(v * 5.0 + i)) + side * 0.08 * sin(v * 7.0 + i * 2.0) + Vector3.UP * (0.45 - 1.75 * v)
			var wide := (0.05 + 0.11 * sin(PI * minf(v * 1.15 + 0.12, 1.0))) * (1.0 - 0.6 * v)
			var w := cos(TAU * u)
			return mid + side * w * wide + d * (sin(TAU * u) * 0.022 + 0.05 * absf(w) * sin(v * 21.0 + (1.6 if w > 0.0 else 0.0)) * (1.0 - 0.5 * v)), bell, HAUT, 0.5,
			func(u: float, v: float) -> Color: return light.lerp(bell, absf(cos(TAU * u))).lerp(deep, v * 0.4))
	for i in range(0, 12, 3 if coarse else 1):
		var a := TAU * (i + 0.25) / 12.0
		var d := Vector3(cos(a), 0, sin(a))
		var long := 1.3 + 0.22 * sin(i * 2.3)
		_rohr(b, [d * 0.76 + Vector3.UP * -0.2, d * 0.72 + Vector3.UP * (-0.2 - long * 0.3), d.rotated(Vector3.UP, 0.2) * 0.62 + Vector3.UP * (-0.2 - long * 0.65), d.rotated(Vector3.UP, 0.05) * 0.66 + Vector3.UP * (-0.24 - long)], [0.022, 0.018, 0.013, 0.004], bell, HAUT, 0.4, 4, roundi(9 * fine),
			func(_u: float, v: float) -> Color: return deep.lerp(light, v))
	_bewege(b, from, func(p: Vector3) -> Array: return [7, Vector3.ZERO, 0.9, 0.7, -0.45 * maxf(0.0, 0.5 - p.y)])


func m_nebelqualle(b: M) -> void:
	b.place = Transform3D(Basis.from_scale(Vector3(1.22, 1.52, 1.22)), Vector3(0, 1.69, 0))
	var from := b.points.size()
	_medusa(b, Color("#8f78ea"), Color("#4f34b0"), Color("#d2c6ff"), Color("#7ff0ff"), 1.35)
	# Türkise und rosa Leuchtfäden zwischen den blassen
	for i in 7:
		var a := TAU * i / 7.0
		var d := Vector3(cos(a), 0, sin(a))
		var c := Color("#5fdcff") if i % 2 == 0 else Color("#ff8ae6")
		_rohr(b, [d * 0.55 + Vector3.UP * 0.0, d * 0.5 + Vector3.UP * -0.55, d.rotated(Vector3.UP, 0.35) * 0.55 + Vector3.UP * -1.1, d.rotated(Vector3.UP, 0.1) * 0.5 + Vector3.UP * (-1.5 - 0.09 * (i % 4))], [0.035, 0.03, 0.022, 0.004], c, 0, -1.0, 6, 16)
	for spot: Array in [] if b.has_meta("grob") else _streu(b, from, 22, 0.17, func(p: Vector3, n: Vector3) -> bool: return p.y > 0.05 and n.y > 0.15, 3):
		_stern(b, spot[0] + spot[1] * 0.01, spot[1], 0.05, Color("#c8fbff"))
	b.place = Transform3D.IDENTITY
	_bewege(b, from, func(p: Vector3) -> Array: return [7, Vector3.ZERO, 1.3, 0.4, -0.5 * maxf(0.0, 2.3 - p.y)])


# --- Seepferdchen ---

func m_seepferdchen(b: M) -> void:
	var t := M.new()
	_seepferd(t)
	_stempel(b, t, Transform3D(Basis(Vector3.UP, 0.35), Vector3(-0.62, 0.2, 0.0)))
	_stempel(b, t, Transform3D(Basis(Vector3.UP, -0.45).scaled(Vector3.ONE * 0.74), Vector3(0.76, 0.92, 0.3)), 2.0, 0.0, func(c: Color) -> Color:
		return Color.from_hsv(fposmod(c.h - 0.2, 1.0), minf(c.s * 0.62, 1.0), c.v, c.a) if c.s > 0.25 else c)


func _seepferd(b: M) -> void:
	var gold := Color("#e6a52e")
	var dark := Color("#b06a1a")
	var light := Color("#fae3a0")
	var way: Array = [Vector3(0, 2.38, -0.1), Vector3(0, 2.18, 0.16), Vector3(0, 1.85, 0.14), Vector3(0, 1.45, 0.02), Vector3(0, 1.08, 0.08), Vector3(0, 0.75, 0.14), Vector3(0, 0.42, 0.06), Vector3(0, 0.15, -0.14), Vector3(0, 0.13, -0.38), Vector3(0, 0.32, -0.46), Vector3(0, 0.4, -0.31), Vector3(0, 0.28, -0.26)]
	var k := Koerper.new(HAUT, 0.3)
	k.limb(way, [0.17, 0.16, 0.25, 0.3, 0.2, 0.14, 0.11, 0.09, 0.075, 0.058, 0.045, 0.03], gold, 0.05, 5)
	k.ball(Vector3(0, 2.45, -0.14), Vector3(0.17, 0.19, 0.22), gold, 0.06)
	k.limb([Vector3(0, 2.42, -0.26), Vector3(0, 2.33, -0.5), Vector3(0, 2.29, -0.68)], [0.1, 0.055, 0.06], gold, 0.06)
	k.ball(Vector3(0, 2.28, -0.71), Vector3(0.055, 0.075, 0.045), gold, 0.02)
	k.cut(Vector3(0, 2.28, -0.76), Vector3(0.022, 0.03, 0.03), Color("#7a3c18"), 0.015)
	_paar(func(s: float) -> void: k.ball(Vector3(s * 0.13, 2.47, -0.24), Vector3(0.07, 0.08, 0.09), gold, 0.04))
	# Knochenringe entlang des Leibs
	var spots := PackedVector3Array()
	var run := PackedFloat32Array()
	for i in 111:
		spots.append(_kurve(way, i / 110.0))
		run.append(0.0 if i == 0 else run[i - 1] + spots[i].distance_to(spots[i - 1]))
	var along := func(p: Vector3) -> float:
		var best := 1e9
		var hit := 0
		for i in 111:
			var d := spots[i].distance_squared_to(p)
			if d < best:
				best = d
				hit = i
		return run[hit]
	var body := func(p: Vector3) -> float: return smoothstep(2.3, 2.1, p.y) if p.z > -0.5 or p.y < 1.0 else 0.0
	k.relief = func(p: Vector3, _n: Vector3) -> float:
		var a: float = along.call(p)
		return (0.03 * pow(absf(cos(a * PI / 0.13)), 4.0) - 0.01) * float(body.call(p)) * smoothstep(3.7, 2.6, a)
	k.tint = func(p: Vector3, n: Vector3, c: Color) -> Color:
		if c.b < 0.12 and c.r < 0.55:
			return c
		var a: float = along.call(p)
		var ring := pow(absf(cos(a * PI / 0.13)), 3.0) * float(body.call(p))
		var out := gold.lerp(light, smoothstep(0.3, -0.9, n.z) * 0.75 * smoothstep(0.5, 1.0, p.y))
		out = out.lerp(dark, (1.0 - ring) * 0.5 * float(body.call(p)) + 0.25 * smoothstep(0.0, 1.0, n.z))
		return out
	k.into(b, 0.024, 3300)
	var end := b.points.size()
	# Krönchen
	for q: Array in [[Vector3(0, 2.6, -0.12), Vector3(0, 2.8, -0.1)], [Vector3(0.07, 2.58, -0.1), Vector3(0.13, 2.74, -0.06)], [Vector3(-0.07, 2.58, -0.1), Vector3(-0.13, 2.74, -0.06)], [Vector3(0, 2.57, 0.0), Vector3(0, 2.72, 0.09)], [Vector3(0, 2.57, -0.22), Vector3(0, 2.68, -0.3)]]:
		_rohr(b, [q[0], (q[0] + q[1]) * 0.5, q[1]], [0.045, 0.026, 0.012], dark, HAUT, 0.3, 6, 4)
	for y: float in [1.95, 1.7, 1.45]:   # Dornen am Rücken
		var spot := _nah(b, 0, Vector3(0, y + 0.08, 0.6), end)
		_rohr(b, [spot[0] - spot[1] * 0.02, spot[0] + Vector3(0, 0.015, 0.06), spot[0] + Vector3(0, 0.05, 0.1)], [0.035, 0.02, 0.006], dark, HAUT, 0.3, 5, 3)
	_paar(func(s: float) -> void:
		var spot := _nah(b, 0, Vector3(s * 0.24, 2.48, -0.27), end)
		_auge(b, spot[0] - spot[1] * 0.03, 0.062, Vector3(s, 0.05, -0.55), Color("#5a2c12"), dark, Color("#f6f0e0"), 0.2))
	_bewege(b, 0, func(_p: Vector3) -> Array: return [7, Vector3.ZERO, 1.5, 0.06, 0.0])
	# Rückenflosse, gefächert und gestreift
	var from := b.points.size()
	_blatt(b, [Vector3(0, 1.62, 0.22), Vector3(0, 1.72, 0.42), Vector3(0, 1.76, 0.64)], [Vector3(0, 1.12, 0.2), Vector3(0, 1.16, 0.4), Vector3(0, 1.26, 0.6)], 0.022, light, HAUT, 0.3, 8, 20,
		func(u: float, v: float) -> Color: return light.lerp(gold, pow(0.5 + 0.5 * cos(cos(TAU * u) * 26.0), 2.0) * 0.8).lerp(dark, 0.5 * smoothstep(0.85, 1.0, v)))
	_bewege(b, from, func(_p: Vector3) -> Array: return [5, Vector3(0, 1.4, 0.22), 14.0, 0.35, 0.0])
	from = b.points.size()
	_gespiegelt(b, func() -> void:
		_blatt(b, [Vector3(0.12, 2.3, 0.05), Vector3(0.2, 2.33, 0.13), Vector3(0.25, 2.33, 0.22)], [Vector3(0.12, 2.14, 0.05), Vector3(0.2, 2.1, 0.14), Vector3(0.25, 2.12, 0.23)], 0.014, light, HAUT, 0.3, 4, 8))
	_bewege(b, from, func(p: Vector3) -> Array: return [5, Vector3(signf(p.x) * 0.12, 2.2, 0.06), 14.0, 0.3 * signf(p.x), 1.0])


# --- Clownfische ---

func m_clownfische(b: M) -> void:
	var t := M.new()
	_clownfisch(t)
	for spot: Array in [[Vector3(1.7, 1.0, 0.0), 0.0], [Vector3(1.37, 1.45, -1.72), 1.3], [Vector3(-0.6, 1.9, -2.63), 2.6], [Vector3(-1.53, 2.35, -0.74), 3.9], [Vector3(-1.98, 1.0, 0.95), 5.2], [Vector3(-0.6, 1.45, 2.63), 6.5], [Vector3(1.06, 1.9, 1.33), 7.8]]:
		var p: Vector3 = spot[0]
		_stempel(b, t, Transform3D(Basis(Vector3.UP, atan2(-p.z, p.x)), p), spot[1], 0.5)


func _clownfisch(b: M) -> void:
	var orange := Color("#ea5c0c")
	var white := Color("#fbf6ea")
	var black := Color("#231a18")
	var k := Koerper.new(HAUT, 0.45)
	k.ball(Vector3(0, 0, -0.05), Vector3(0.15, 0.26, 0.34), orange, 0.05)
	k.ball(Vector3(0, -0.01, -0.24), Vector3(0.13, 0.19, 0.2), orange, 0.08)
	k.limb([Vector3(0, 0, 0.15), Vector3(0, 0.01, 0.38)], [0.15, 0.075], orange, 0.08)
	k.cut(Vector3(0, -0.05, -0.45), Vector3(0.05, 0.012, 0.05), Color("#7a2c14"), 0.015)
	var band := func(z: float, y: float) -> float:
		# weiße Binden mit schwarzem Rand, 0 = Mitte der Binde
		var d := 1e9
		for q: Array in [[-0.2, 0.026], [0.07, 0.032], [0.34, 0.02]]:
			d = minf(d, absf(z - q[0] - 0.25 * y * y * signf(q[0])) - q[1] - 0.02 * cos(y * 9.0))
		return d
	k.tint = func(p: Vector3, _n: Vector3, c: Color) -> Color:
		if c.g < 0.3:
			return c
		var d: float = band.call(p.z, p.y)
		return white if d < 0.0 else (black if d < 0.022 else orange.lerp(Color("#ffb04a"), smoothstep(0.0, -0.2, p.y)))
	k.gloss = 0.2
	k.into(b, 0.024, 560)
	var edge := func(_u: float, v: float) -> Color: return orange if v < 0.72 else (black if v < 0.9 else white)
	_blatt(b, [Vector3(0, 0.2, -0.2), Vector3(0, 0.36, -0.08), Vector3(0, 0.42, 0.06)], [Vector3(0, 0.12, 0.3), Vector3(0, 0.27, 0.32), Vector3(0, 0.34, 0.3)], 0.02, orange, HAUT, 0.3, 5, 8, edge)
	_blatt(b, [Vector3(0, -0.2, 0.0), Vector3(0, -0.32, 0.1), Vector3(0, -0.38, 0.2)], [Vector3(0, -0.12, 0.28), Vector3(0, -0.24, 0.31), Vector3(0, -0.33, 0.32)], 0.018, orange, HAUT, 0.3, 4, 8, edge)
	_blatt(b, [Vector3(0, 0.08, 0.36), Vector3(0, 0.17, 0.48), Vector3(0, 0.2, 0.64)], [Vector3(0, -0.08, 0.36), Vector3(0, -0.17, 0.48), Vector3(0, -0.2, 0.64)], 0.02, orange, HAUT, 0.3, 5, 8, edge)
	_gespiegelt(b, func() -> void:
		_blatt(b, [Vector3(0.13, 0.0, -0.13), Vector3(0.2, 0.0, -0.02), Vector3(0.24, -0.02, 0.1)], [Vector3(0.13, -0.12, -0.12), Vector3(0.19, -0.16, 0.0), Vector3(0.23, -0.14, 0.1)], 0.014, orange, HAUT, 0.3, 4, 6, edge))
	_paar(func(s: float) -> void: _auglein(b, Vector3(s * 0.098, 0.07, -0.33), 0.048, Vector3(s, 0.1, -0.45), Color("#d8761c")))
	# Schwimmschlag: der Kopf hält still, der Schwanz schlägt aus
	_bewege(b, 0, func(p: Vector3) -> Array:
		if absf(p.x) > 0.16:
			return [5, Vector3(0, 0, -0.35), 7.0, 0.1, 0.0]
		return [5, Vector3(0, 0, -0.35), 7.0, 0.05 + 0.3 * smoothstep(-0.2, 0.55, p.z), -1.2 * smoothstep(-0.2, 0.6, p.z)])


# --- Schildkröte ---

func m_schildkroete(b: M) -> void:
	var shell := Color("#6e7a34")
	var dark := Color("#3d4a22")
	var amber := Color("#c79a48")
	var skin := Color("#7fa35c")
	var cream := Color("#ece2b8")
	# Schilde: Mitte, Seiten, Rand
	var seeds: Array[Vector2] = []
	for z: float in [-0.62, -0.28, 0.1, 0.48, 0.82]:
		seeds.append(Vector2(0, z))
	for z: float in [-0.44, -0.06, 0.34, 0.68]:
		seeds.append(Vector2(0.44 if z < 0.6 else 0.36, z))
		seeds.append(Vector2(-0.44 if z < 0.6 else -0.36, z))
	var plate := func(x: float, z: float) -> Vector3:
		# x = Abstand zur Fuge, y = Abstand zur Mitte, z = Nummer
		var d1 := 1e9
		var d2 := 1e9
		var hit := 0
		for i in seeds.size():
			var d := seeds[i].distance_to(Vector2(x, z))
			if d < d1:
				d2 = d1
				d1 = d
				hit = i
			elif d < d2:
				d2 = d
		return Vector3(d2 - d1, d1, hit)
	var outline := func(a: float) -> Vector2:
		var c := cos(a)
		var s := sin(a)
		return Vector2(c * 0.88 * (1.0 - 0.1 * s * smoothstep(0.0, 1.0, s)), 0.14 + s * (0.98 if s > 0.0 else 0.84))
	b.grid(24, 60, func(u: float, v: float) -> Vector3:
		var a := TAU * u
		var o: Vector2 = outline.call(a)
		var r := cos(v * PI * 0.5) if v < 0.999 else 0.0
		var x := o.x * r
		var z := 0.14 + (o.y - 0.14) * r
		var y := 0.02 + 0.5 * pow(sin(v * PI * 0.5), 0.9)
		if v > 0.12:
			var p: Vector3 = plate.call(x, z)
			y += 0.035 * smoothstep(0.0, 0.07, p.x) - 0.02 + 0.02 * smoothstep(0.2, 0.0, p.y)
		else:
			x *= 1.0 + 0.03 * absf(sin(a * 12.0))
			z = 0.14 + (z - 0.14) * (1.0 + 0.03 * absf(sin(a * 12.0)))
		return Vector3(x, y, z), shell, HAUT, 0.4, func(u: float, v: float) -> Color:
			var a := TAU * u
			var o: Vector2 = outline.call(a)
			var r := cos(v * PI * 0.5)
			if v < 0.12:
				return amber.lerp(dark, smoothstep(0.75, 1.0, absf(cos(a * 12.0))) * 0.8)
			var p: Vector3 = plate.call(o.x * r, 0.14 + (o.y - 0.14) * r)
			var away := Vector2(o.x * r, 0.14 + (o.y - 0.14) * r) - seeds[int(p.z)]
			var ray := pow(0.5 + 0.5 * cos(atan2(away.y, away.x) * 9.0), 2.0)
			var c := shell.lerp(amber, ray * smoothstep(0.03, 0.16, p.y) * 0.75).lerp(dark, smoothstep(0.1, 0.0, p.y) * 0.5)
			return c.lerp(dark.darkened(0.3), smoothstep(0.06, 0.02, p.x)))
	# Bauchpanzer: Querreihen mit Naht in der Mitte
	b.inside = true
	b.grid(18, 12, func(u: float, v: float) -> Vector3:
		var row := roundi(v * 18)
		var q := (row - (0.3 if row % 3 == 1 else (-0.3 if row % 3 == 2 else 0.0))) / 18.0
		var z := cos(PI * q)
		var o: Vector2 = outline.call(asin(-z) if absf(z) < 1.0 else -PI * 0.5 * signf(z))
		var w := 0.9 * sqrt(maxf(0.0, 1.0 - z * z)) + 0.002
		var x := sin((u - 0.5) * PI) * w
		var deep := maxf(0.0, 1.0 - z * z - x * x / 0.81)
		return Vector3(x, 0.035 - 0.24 * pow(deep, 0.6), o.y), cream, HAUT, 0.3,
		func(u: float, v: float) -> Color: return amber.darkened(0.25) if absf(u - 0.5) < 0.01 or roundi(v * 18) % 3 == 0 else cream.lerp(amber, 0.25 * absf(u - 0.5)))
	b.inside = false
	var scales := FastNoiseLite.new()
	scales.noise_type = FastNoiseLite.TYPE_CELLULAR
	scales.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	scales.frequency = 1.0
	var k := Koerper.new(HAUT, 0.3)
	k.limb([Vector3(0, 0.08, -0.5), Vector3(0, 0.13, -0.85), Vector3(0, 0.17, -1.1)], [0.27, 0.2, 0.17], skin, 0.08)
	k.ball(Vector3(0, 0.2, -1.28), Vector3(0.2, 0.2, 0.26), skin, 0.06)
	k.ball(Vector3(0, 0.14, -1.52), Vector3(0.11, 0.115, 0.14), skin, 0.06)
	k.ball(Vector3(0, 0.05, -1.4), Vector3(0.13, 0.06, 0.18), cream, 0.05)
	k.cut(Vector3(0, 0.1, -1.6), Vector3(0.12, 0.01, 0.12), Color("#5a3a28"), 0.015, Vector3(0.12, 0, 0))
	_paar(func(s: float) -> void: k.ball(Vector3(s * 0.12, 0.27, -1.36), Vector3(0.07, 0.05, 0.09), skin, 0.04))
	k.limb([Vector3(0, 0.0, 0.9), Vector3(0, -0.02, 1.12), Vector3(0, -0.04, 1.24)], [0.12, 0.06, 0.02], skin, 0.05)
	k.tint = func(p: Vector3, _n: Vector3, c: Color) -> Color:
		if c.r < 0.4:
			return c
		var n := scales.get_noise_3dv(p * 9.0)
		return c.lerp(dark, 0.7 * smoothstep(-0.72, -0.9, n)) if c.r < 0.8 else c
	var from := b.points.size()
	k.into(b, 0.021, 1900)
	var end := b.points.size()
	var paint := func(u: float, v: float) -> Color:
		var n := scales.get_noise_2d(cos(TAU * u) * 3.0, v * 9.0)
		if u > 0.02 and u < 0.48:
			return cream.lerp(skin, v * 0.4)
		return skin.darkened(0.1).lerp(cream, smoothstep(0.85, 1.0, absf(cos(TAU * u))) * 0.7).lerp(dark, 0.75 * smoothstep(-0.5, -0.85, n))
	_gespiegelt(b, func() -> void:
		_blatt(b, [Vector3(0.45, 0.02, -0.66), Vector3(0.95, 0.06, -0.88), Vector3(1.5, 0.04, -0.72), Vector3(1.95, -0.04, -0.1)], [Vector3(0.45, 0.0, -0.22), Vector3(0.9, 0.02, -0.38), Vector3(1.4, 0.02, -0.3), Vector3(1.88, -0.05, 0.02)], 0.06, skin, HAUT, 0.3, 18, 16, paint)
		_blatt(b, [Vector3(0.4, 0.0, 0.72), Vector3(0.75, -0.02, 0.86), Vector3(1.02, -0.06, 1.12)], [Vector3(0.3, 0.0, 0.98), Vector3(0.6, -0.03, 1.16), Vector3(0.92, -0.07, 1.25)], 0.045, skin, HAUT, 0.3, 9, 12, paint))
	_paar(func(s: float) -> void:
		var spot := _nah(b, from, Vector3(s * 0.2, 0.23, -1.4), end)
		_auge(b, spot[0] - spot[1] * 0.022, 0.056, Vector3(s, 0.12, -0.55), Color("#4a3014"), dark, Color("#f4f0e2"), 0.3))
	_bewege(b, 0, func(p: Vector3) -> Array:
		var t := maxf(0.0, absf(p.x) - 0.5)
		if p.z > 0.6 and absf(p.x) < 1.1:
			t *= 0.35 * (1.0 - smoothstep(0.6, 0.8, p.z)) + 0.25
		return [7, Vector3.ZERO, 1.7, -0.1 + 0.5 * t, -0.7 * t])


# --- Sternenfuchs ---

func m_sternenfuchs(b: M) -> void:
	var fur := Color("#4b3f9e")
	var dark := Color("#2a2263")
	var light := Color("#d9ccf7")
	var pink := Color("#e08ad8")
	var rough := FastNoiseLite.new()
	rough.frequency = 1.0
	rough.fractal_octaves = 3
	# Schwebender Fels
	var r := Koerper.new(FELS_, 0.0)
	r.ball(Vector3(-0.06, -0.3, 0.02), Vector3(1.3, 0.34, 1.28), dark, 0.2)
	r.limb([Vector3(0, -0.45, 0), Vector3(0.12, -0.9, 0.05), Vector3(0.02, -1.52, -0.02)], [0.85, 0.5, 0.1], dark, 0.25)
	for i in 7:   # Zapfen rundum
		var a := i * 0.9 + 0.3
		var d := Vector3(cos(a), 0, sin(a)) * (0.62 + 0.12 * sin(i * 2.3))
		r.limb([d + Vector3(0, -0.38, 0), d * 0.94 + Vector3(0, -0.8 - 0.14 * sin(i * 1.7), 0)], [0.36, 0.07], dark, 0.1)
	r.grain = 0.0
	r.relief = func(p: Vector3, n: Vector3) -> float:
		var ridge := absf(rough.get_noise_3dv(p * Vector3(1.6, 0.7, 1.6)))
		return (0.11 * ridge - 0.04) * smoothstep(1.0, 0.75, n.y)
	r.tint = func(p: Vector3, n: Vector3, _c: Color) -> Color:
		var c := Color("#5d5488").lerp(Color("#372f5e"), smoothstep(-0.2, 0.4, rough.get_noise_3dv(p * 2.0)) * 0.8 + 0.2 * smoothstep(0.0, -1.0, n.y))
		return c.lerp(Color("#5fae9e").lerp(Color("#7f6ad0"), smoothstep(-0.2, 0.2, rough.get_noise_3dv(p * 3.0))), smoothstep(0.55, 0.8, n.y) * smoothstep(-0.25, -0.08, p.y))
	r.into(b, 0.05, 2300)
	for q: Array in [[Vector3(-0.85, -0.1, -0.45), Vector3(-1.0, 0.32, -0.55), 0.09], [Vector3(-0.72, -0.1, -0.58), Vector3(-0.7, 0.16, -0.72), 0.065], [Vector3(0.85, -0.12, 0.5), Vector3(1.02, 0.24, 0.6), 0.08]]:
		b.spike(q[0], q[1], q[2], Color("#8ae6ff"), 15, 0.8)
	# Fuchs, sitzend
	var k := Koerper.new(FELL, 0.0)
	k.ball(Vector3(0, 0.42, 0.26), Vector3(0.27, 0.36, 0.33), fur, 0.1)
	k.limb([Vector3(0, 0.45, 0.22), Vector3(0, 0.78, 0.0), Vector3(0, 1.06, -0.1)], [0.27, 0.23, 0.17], fur, 0.1)
	k.ball(Vector3(0, 0.78, -0.13), Vector3(0.16, 0.24, 0.13), light, 0.08)
	_paar(func(s: float) -> void:
		k.ball(Vector3(s * 0.22, 0.26, 0.18), Vector3(0.13, 0.26, 0.28), fur, 0.06, Vector3(0.3, 0, 0))
		k.ball(Vector3(s * 0.25, 0.05, -0.05), Vector3(0.08, 0.055, 0.15), dark, 0.05)
		k.limb([Vector3(s * 0.13, 0.75, -0.06), Vector3(s * 0.13, 0.38, -0.16), Vector3(s * 0.13, 0.1, -0.18)], [0.1, 0.066, 0.058], fur, 0.05)
		k.ball(Vector3(s * 0.13, 0.055, -0.23), Vector3(0.072, 0.055, 0.1), dark, 0.04)
		k.ball(Vector3(s * 0.13, 1.17, -0.24), Vector3(0.1, 0.085, 0.13), light, 0.07, Vector3(0, s * -0.4, 0))
		k.limb([Vector3(s * 0.13, 1.4, -0.12), Vector3(s * 0.18, 1.58, -0.1), Vector3(s * 0.21, 1.75, -0.08)], [0.1, 0.07, 0.014], fur, 0.04)
		k.cut(Vector3(s * 0.18, 1.55, -0.195), Vector3(0.045, 0.13, 0.05), pink, 0.03, Vector3(0.0, 0, s * -0.25)))
	k.ball(Vector3(0, 1.27, -0.18), Vector3(0.235, 0.2, 0.22), fur, 0.06)
	k.limb([Vector3(0, 1.22, -0.32), Vector3(0, 1.18, -0.44), Vector3(0, 1.17, -0.52)], [0.12, 0.08, 0.05], fur, 0.05)
	k.ball(Vector3(0, 1.13, -0.46), Vector3(0.06, 0.035, 0.11), light, 0.03)
	k.limb([Vector3(0.0, 0.28, 0.5), Vector3(0.12, 0.3, 0.82), Vector3(0.2, 0.62, 1.08), Vector3(0.17, 1.05, 1.12), Vector3(0.1, 1.4, 0.95), Vector3(0.06, 1.58, 0.82)], [0.1, 0.18, 0.25, 0.24, 0.15, 0.03], fur, 0.08)
	k.grain = 0.0
	k.relief = func(p: Vector3, _n: Vector3) -> float:
		var h := rough.get_noise_3dv(p * Vector3(13, 4.5, 13))
		return h * (0.022 if p.z > 0.55 else 0.011) * (0.4 if p.y > 1.1 and p.z < 0.3 else 1.0)
	k.tint = func(p: Vector3, n: Vector3, c: Color) -> Color:
		if c.r > 0.7:
			return c
		var out := c.lerp(dark, smoothstep(-0.05, 0.3, rough.get_noise_3dv(p * Vector3(12, 3.5, 12))) * 0.6)
		if p.z > 0.5:   # Schweif: zur Spitze hin heller Nebel
			out = out.lerp(pink, 0.55 * smoothstep(0.5, 1.2, p.y)).lerp(light, smoothstep(1.2, 1.45, p.y + 0.05 * rough.get_noise_3dv(p * 9.0)))
		elif p.y > 1.52:
			out = out.lerp(dark, 0.8)
		elif p.y < 0.35 and p.z < 0.0:
			out = out.lerp(dark, 0.8)
		return out
	var from := b.points.size()
	k.into(b, 0.021, 3500)
	var end := b.points.size()
	b.blob(Vector3(0, 1.19, -0.565), Vector3(0.042, 0.033, 0.03), Color("#1a1430"), 0, 0.8, 0.0, 0, 0.5)
	_paar(func(s: float) -> void:
		var spot := _nah(b, from, Vector3(s * 0.125, 1.31, -0.37), end)
		_auge(b, spot[0] - spot[1] * 0.03, 0.062, Vector3(s * 0.6, 0.05, -1.0), Color("#35a8e0"), dark, Color("#f2f0fa"), 0.22))
	for spot: Array in _streu(b, from, 30, 0.13, func(p: Vector3, n: Vector3) -> bool: return (p.z > -0.05 or p.y < 0.7) and p.y > 0.15 and n.y > -0.4, 6):
		if spot[0].z < 0.45 and spot[0].distance_to(Vector3(0, 0.8, -0.2)) < 0.22:
			continue
		_stern(b, spot[0] + spot[1] * 0.008, spot[1], 0.022 + 0.03 * fposmod(spot[0].y * 9.3, 1.0), Color("#fff3c0") if fposmod(spot[0].x * 17.0, 1.0) > 0.4 else Color("#a8ecff"))
	_bewege(b, from, func(p: Vector3) -> Array:
		if p.z > 0.46:
			return [6, Vector3(0, 0.3, 0.4), 2.2, 0.25 * smoothstep(0.46, 1.0, p.z + maxf(0.0, p.y - 0.4) * 0.6), 0.0]
		if p.y > 0.98:
			return [6, Vector3(0, 1.05, -0.1), 1.1, 0.09 * smoothstep(0.98, 1.2, p.y), 0.0]
		return [])


# --- Schwärme am Himmel ---

## Flügelschlag für alle Teile eines Tiers: Heben wächst mit der Spannweite, die Spitzen hinken nach, der Rumpf hält dagegen.
## So passt er in jede Flugrichtung (Art 8 dreht nur um z). wide = halbe Spannweite.
func _schlag(b: M, wide: float, speed: float, amount: float, root: float, lag := 0.7) -> void:
	_bewege(b, 0, func(p: Vector3) -> Array:
		var t := maxf(0.0, absf(p.x) - root) / wide
		return [7, Vector3.ZERO, speed, amount * wide * (t * (0.75 + 0.35 * t) - 0.07), -lag * t])


## Vogelflügel rechts: Arm mit Deckfedern, dazu Schwingen. wide = Halbspannweite, deep = Flügeltiefe.
## wish: arm, tip (Farben), hand (Zahl Handschwingen), elbow (Zahl Armschwingen), finger (0 geschlossen .. 1 gespreizt), at = Schulter
func _schwinge(b: M, wide: float, deep: float, wish: Dictionary) -> void:
	var at: Vector3 = wish.at
	var arm: Color = wish.arm
	var quill: Color = wish.get("quill", arm)
	var tip: Color = wish.tip
	var finger: float = wish.get("finger", 0.0)
	var bow: float = wish.get("bow", 0.06)
	var front := [at, at + Vector3(wide * 0.2, wide * bow, -deep * 0.12), at + Vector3(wide * 0.44, wide * bow * 1.5, -deep * 0.38), at + Vector3(wide * 0.62, wide * bow * 1.4, -deep * 0.24), at + Vector3(wide * 0.74, wide * bow * 1.1, -deep * 0.02)]
	if b.has_meta("grob"):
		var edge := [at + Vector3(0, 0, deep * 0.98), at + Vector3(wide * 0.3, wide * bow, deep * 0.98), at + Vector3(wide * 0.62, wide * bow * 1.2, deep * 0.86), Vector3(wide, at.y + wide * bow * 0.6, at.z + deep * 0.16)]
		_blatt(b, [front[0], front[1], front[2], Vector3(wide * 0.99, at.y + wide * bow * 0.6, at.z + deep * 0.02)], edge, deep * 0.05, arm, FELL, 0.0, 4, 4, func(u: float, v: float) -> Color:
			var c: Color = wish.get("lead", arm)
			return tip if v > 0.8 else (quill if absf(u - 0.5) < 0.1 else c.lerp(arm, 0.5)))
		return
	var back := [at + Vector3(0, 0, deep * 0.62), at + Vector3(wide * 0.2, wide * bow * 0.8, deep * 0.45), at + Vector3(wide * 0.44, wide * bow * 1.3, deep * 0.12), at + Vector3(wide * 0.62, wide * bow * 1.3, deep * 0.08), at + Vector3(wide * 0.73, wide * bow * 1.1, deep * 0.1)]
	_blatt(b, front, back, deep * 0.085, arm, FELL, 0.0, wish.get("rows", 7), 8, func(u: float, v: float) -> Color:
		var c: Color = wish.get("lead", arm)
		return c.lerp(arm, smoothstep(0.9, 0.2, cos(TAU * u))) if u > 0.5 else wish.get("under", arm))
	var inner: int = wish.elbow
	for i in inner:
		var t := (i + 0.35) / inner
		var root := _kurve(back, t * 0.62) + Vector3(0, -0.004, -deep * 0.16)
		var long := deep * lerpf(0.62, 0.72, t)
		_feder(b, root, root + Vector3(wide * 0.05 * t, -wide * 0.015, long), wide * 0.56 / inner * 0.74, Vector3.UP, quill.darkened(0.06 * (i % 2)), wish.get("trail", quill), 2)
	var outer: int = wish.hand
	for i in outer:
		var t := float(i) / (outer - 1)
		var root := (_kurve(back, lerpf(0.6, 1.0, t)) + _kurve(front, lerpf(0.6, 1.0, t))) * 0.5
		var end := Vector3(wide * lerpf(0.56, 1.0, pow(t, 0.75)), at.y + wide * bow * 0.6, at.z + deep * lerpf(0.86, 0.14, t * t))
		if finger > 0.0:
			end.z += deep * 0.12 * sin(t * PI)
		_feder(b, root, end, wide * lerpf(0.06, 0.036, finger) * (1.0 - 0.25 * t), Vector3.UP, quill.darkened(0.06 * (i % 2)), tip if t >= float(wish.get("black", 0.0)) else wish.get("trail", quill), 3 if finger > 0.0 or i > outer / 2 else 2, wide * 0.09 * finger * t)


## Fächer aus Schwanzfedern.
func _stoss(b: M, at: Vector3, long: float, spread: float, count: int, wide: float, c: Color, end: Color, wedge := 0.0) -> void:
	if b.has_meta("grob"):
		_feder(b, at, at + Vector3(0, 0, long), sin(spread) * long * 1.4, Vector3.UP, c, end, 1)
		return
	for i in count:
		var t := lerpf(-1.0, 1.0, float(i) / (count - 1))
		var a := t * spread
		_feder(b, at + Vector3(t * wide * 0.8, 0.004 * (i % 2), 0), at + Vector3(sin(a) * long, 0.006 * (i % 2) - 0.02 * absf(t), cos(a) * long * (1.0 - wedge * absf(t))), wide, Vector3.UP, c, end, 2)


func m_moewen(b: M) -> void:
	var white := Color("#f6f5f1")
	var grey := Color("#a9b4c4")
	var black := Color("#2a2b32")
	var beak := Color("#f0b02e")
	var grob := b.has_meta("grob")
	var t := _grob() if grob else M.new()
	var k := Koerper.new(FELL, 0.0)
	k.ball(Vector3(0, 0.06, -0.52), Vector3(0.088, 0.088, 0.11), white, 0.04)
	k.limb([Vector3(0, 0.05, -0.5), Vector3(0, 0.03, -0.36), Vector3(0, 0.0, -0.1), Vector3(0, 0.0, 0.18), Vector3(0, 0.03, 0.42)], [0.07, 0.075, 0.145, 0.13, 0.045], white, 0.05, 3)
	k.into(t, 0.032, 38 if grob else 270)
	_rohr(t, [Vector3(0, 0.05, -0.58), Vector3(0, 0.045, -0.7), Vector3(0, 0.01, -0.79)], [0.036, 0.026, 0.006], beak, 0, 0.4, 6, 3, func(_u: float, v: float) -> Color: return beak if v < 0.5 else Color("#e0602a"))
	if not grob: _paar(func(s: float) -> void:
		_auglein(t, Vector3(s * 0.062, 0.085, -0.56), 0.024, Vector3(s, 0.15, -0.35), Color("#e8c23a"), Color("#e8d9a0"), 5)
		_rohr(t, [Vector3(s * 0.05, -0.09, 0.2), Vector3(s * 0.05, -0.08, 0.42), Vector3(s * 0.055, -0.07, 0.52)], [0.014, 0.012, 0.02], beak, HAUT, 0.2, 4, 2))
	_stoss(t, Vector3(0, 0.02, 0.36), 0.32, 0.42, 5, 0.062, white, white)
	_gespiegelt(t, func() -> void: _schwinge(t, 1.43, 0.4, {at = Vector3(0.06, 0.06, -0.24), arm = grey, lead = white, under = white, quill = grey.lightened(0.12), trail = white, tip = black, black = 0.45, hand = 7, elbow = 6, bow = 0.07, rows = 6}))
	_schlag(t, 1.43, 5.0, 0.45, 0.06)
	_schwarm(b, t, [Vector3(9.4, -0.71, 0.07), Vector3(1.72, -0.15, 6.63), Vector3(-4.77, 0.1, 5.44), Vector3(-8.27, 0.08, 2.41), Vector3(-5.13, -0.39, -7.09), Vector3(2.92, -0.19, -5.39)], 0.28, 1.3)


func m_kraniche(b: M) -> void:
	var white := Color("#f2f1ee")
	var black := Color("#26262c")
	var grob := b.has_meta("grob")
	var t := _grob() if grob else M.new()
	var k := Koerper.new(FELL, 0.0)
	k.limb([Vector3(0, 0.12, -1.0), Vector3(0, 0.1, -0.86), Vector3(0, 0.05, -0.55), Vector3(0, 0.0, -0.25), Vector3(0, 0.0, 0.08), Vector3(0, 0.03, 0.36)], [0.055, 0.05, 0.045, 0.15, 0.16, 0.06], white, 0.05, 4)
	k.tint = func(p: Vector3, n: Vector3, _c: Color) -> Color:
		if p.z < -0.92 and p.y > 0.14:
			return Color("#d23a30")   # rote Haube
		return black if p.z < -0.45 and p.z > -0.97 and (n.y < 0.5 or p.z > -0.8) else white
	k.into(t, 0.026, 90 if grob else 420)
	_rohr(t, [Vector3(0, 0.115, -1.04), Vector3(0, 0.1, -1.12), Vector3(0, 0.085, -1.22)], [0.026, 0.017, 0.005], Color("#8d8a6a"), 0, 0.3, 5, 2)
	_paar(func(s: float) -> void:
		if not grob: _auglein(t, Vector3(s * 0.04, 0.13, -1.0), 0.018, Vector3(s, 0.1, -0.3), Color("#c8452a"), black, 5)
		# lange Beine nach hinten gestreckt
		_rohr(t, [Vector3(s * 0.05, -0.06, 0.2), Vector3(s * 0.05, -0.04, 0.5), Vector3(s * 0.045, -0.03, 0.8), Vector3(s * 0.05, -0.05, 0.92)], [0.03, 0.018, 0.014, 0.022], black, HAUT, 0.2, 5, 5))
	_stoss(t, Vector3(0, 0.03, 0.28), 0.34, 0.4, 5, 0.055, white, black)
	_gespiegelt(t, func() -> void: _schwinge(t, 1.95, 0.55, {at = Vector3(0.07, 0.06, -0.3), arm = white, quill = white, trail = white.darkened(0.08), tip = black, hand = 9, elbow = 9, finger = 0.45, bow = 0.04, rows = 9}))
	_schlag(t, 1.95, 4.5, 0.5, 0.07)
	_schwarm(b, t, [Vector3(10.57, -0.71, 0.08), Vector3(-2.05, -0.15, 7.43), Vector3(-7.98, 0.1, -1.59), Vector3(-2.71, 0.08, -9.3)], 0.22, 1.3)


## Adler und Geier: gleicher Bau, andere Farben, Kopf und Schwanz.
func _greif(t: M, size: float, body: Color, dark: Color, head: Color, geier: bool) -> void:
	t.place = Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3.ZERO)
	var rough := FastNoiseLite.new()
	rough.frequency = 1.0
	var k := Koerper.new(FELL, 0.0)
	k.limb([Vector3(0, 0.08, -1.08), Vector3(0, 0.06, -0.86), Vector3(0, 0.0, -0.45), Vector3(0, -0.02, 0.0), Vector3(0, 0.02, 0.48), Vector3(0, 0.05, 0.8)],
		[0.15, 0.12 if geier else 0.17, 0.25, 0.27, 0.2, 0.08], body, 0.08, 4)
	if geier:   # Halskrause aus Daunen
		k.ball(Vector3(0, 0.03, -0.72), Vector3(0.21, 0.19, 0.11), Color("#d9cdb8"), 0.04)
	else:
		k.ball(Vector3(0, 0.1, -1.08), Vector3(0.16, 0.15, 0.2), body, 0.05)
	_paar(func(s: float) -> void: k.limb([Vector3(s * 0.13, -0.16, 0.25), Vector3(s * 0.12, -0.2, 0.5)], [0.12, 0.05], body, 0.06))
	k.relief = func(p: Vector3, _n: Vector3) -> float: return 0.014 * rough.get_noise_3dv(p * Vector3(16, 16, 5)) if not geier or p.z > -0.8 else 0.0
	k.tint = func(p: Vector3, _n: Vector3, c: Color) -> Color:
		if c.r > 0.75 and geier:
			return c
		if p.z < (-0.78 if geier else -0.62 + 0.06 * sin(p.x * 40.0 + p.y * 31.0)):
			return head
		return c.lerp(dark, 0.6 * smoothstep(-0.1, 0.3, rough.get_noise_3dv(p * Vector3(14, 14, 5))))
	k.into(t, 0.04, 100 if t.has_meta("grob") else 620)
	# Hakenschnabel
	var beak := Color("#e9b13a") if not geier else Color("#cbb892")
	_rohr(t, [Vector3(0, 0.1, -1.2), Vector3(0, 0.11, -1.32), Vector3(0, 0.05, -1.42), Vector3(0, -0.02, -1.4)], [0.085, 0.07, 0.04, 0.006], beak, 0, 0.45, 7, 6, func(_u: float, v: float) -> Color: return beak if v < 0.75 else beak.darkened(0.6))
	if not t.has_meta("grob"): _paar(func(s: float) -> void:
		_auglein(t, Vector3(s * 0.105, 0.15, -1.15), 0.042, Vector3(s, 0.1, -0.6), Color("#f0b428") if not geier else Color("#7a3a20"), dark, 8)
		if not geier:   # strenge Braue
			_rohr(t, [Vector3(s * 0.06, 0.2, -1.26), Vector3(s * 0.13, 0.2, -1.15), Vector3(s * 0.13, 0.18, -1.0)], [0.012, 0.03, 0.01], head, FELL, 0.0, 5, 3)
		# Fänge
		_rohr(t, [Vector3(s * 0.12, -0.2, 0.46), Vector3(s * 0.12, -0.21, 0.6)], [0.036, 0.03], beak, HAUT, 0.2, 5, 1)
		for a: float in [-0.5, 0.0, 0.5]:
			_rohr(t, [Vector3(s * 0.12, -0.21, 0.58), Vector3(s * 0.12 + a * 0.12, -0.23, 0.68), Vector3(s * 0.12 + a * 0.13, -0.29, 0.72)], [0.024, 0.02, 0.004], beak, HAUT, 0.3, 4, 2, func(_u: float, v: float) -> Color: return beak if v < 0.8 else Color("#2a2420")))
	t.place = Transform3D.IDENTITY


func m_adler(b: M) -> void:
	var brown := Color("#6b4526")
	var dark := Color("#3b2616")
	var white := Color("#f3eee2")
	var grob := b.has_meta("grob")
	var t := _grob() if grob else M.new()
	_greif(t, 1.12, brown, dark, white, false)
	_stoss(t, Vector3(0, 0.05, 0.78), 0.62, 0.55, 9, 0.095, white, white.darkened(0.08))
	_gespiegelt(t, func() -> void: _schwinge(t, 2.76, 0.92, {at = Vector3(0.14, 0.1, -0.52), arm = brown, lead = Color("#a87a40"), under = dark.lightened(0.1), quill = dark.lightened(0.06), trail = dark.lightened(0.16), tip = dark.darkened(0.3), hand = 9, elbow = 11, finger = 1.0, bow = 0.035, rows = 10}))
	_schlag(t, 2.76, 1.8, 0.3, 0.14, 0.5)
	_schwarm(b, t, [Vector3(14.1, -0.71, 0.1), Vector3(-7.31, -0.15, 7.21), Vector3(-3.49, 0.1, -10.27)], 0.25, 1.3)


func m_geier(b: M) -> void:
	var brown := Color("#6e5540")
	var dark := Color("#33271f")
	var grob := b.has_meta("grob")
	var t := _grob() if grob else M.new()
	_greif(t, 0.93, brown, dark, Color("#d99a86"), true)
	_stoss(t, Vector3(0, 0.04, 0.62), 0.42, 0.6, 6, 0.09, dark, dark.lightened(0.12), 0.1)
	_gespiegelt(t, func() -> void: _schwinge(t, 2.3, 0.86, {at = Vector3(0.12, 0.09, -0.44), arm = brown, lead = Color("#a08564"), under = brown.lightened(0.12), quill = dark, trail = dark.lightened(0.14), tip = dark.darkened(0.35), hand = 8, elbow = 8, finger = 1.0, bow = 0.045, rows = 7}))
	_schlag(t, 2.3, 1.6, 0.25, 0.12, 0.5)
	_schwarm(b, t, [Vector3(10.57, -0.71, 0.08), Vector3(-2.05, -0.15, 7.43), Vector3(-7.98, 0.1, -1.59), Vector3(-2.71, 0.08, -9.3)], 0.25, 1.3)


## Flughaut rechts: Arm (Schulter, Ellbogen, Handgelenk), Finger als Spitzen von vorn nach hinten, body = Ansatz hinten am Rumpf.
## fine = Unterteilung je Feld, scallop = wie tief die Haut zwischen den Fingern eingezogen ist.
func _flughaut(b: M, arm: Array, tips: Array, body: Vector3, thick: float, haut: Color, unten: Color, bone: Color, fine := Vector2i(4, 4), scallop := 0.22, cols := 5) -> void:
	var wrist: Vector3 = arm[2]
	var coarse := b.has_meta("grob")
	if coarse:
		fine = Vector2i(2 if tips.size() != 3 else 1, 2 if tips.size() == 1 else 1)
	var ribs := []
	for q: Vector3 in tips:
		ribs.append([wrist, wrist.lerp(q, 0.5) + Vector3(0, wrist.distance_to(q) * 0.04, -wrist.distance_to(q) * 0.05), q])
	ribs.append([arm[0], (arm[0] + body) * 0.5, body])
	for i in tips.size():
		var last: bool = i == tips.size() - 1
		var sheet := func(s: float, t: float) -> Vector3:
			var pull := 1.0 - scallop * sin(PI * s) * (1.35 if last else 1.0)
			var p := _kurve(ribs[i], t * pull)
			var q := _kurve(ribs[i + 1], t * pull)
			var out := p.lerp(q, s)
			if last:   # am Arm entlang statt quer hinüber
				out += (_kurve([arm[2], arm[1], arm[0]], s) - (arm[2] as Vector3).lerp(arm[0], s)) * (1.0 - t)
			return out - Vector3(0, 0.12, 0) * sin(PI * s) * t * p.distance_to(q) * 0.5
		var n: Vector3 = (sheet.call(0.5, 0.6) - sheet.call(0.5, 0.4)).cross(sheet.call(0.6, 0.5) - sheet.call(0.4, 0.5))
		var wide := fine.x * (2 if last else 1)
		for upper: bool in [true, false]:
			b.inside = (n.y < 0.0) == upper
			b.grid(fine.y, wide, func(u: float, v: float) -> Vector3: return sheet.call(u, v) + Vector3(0, thick * (0.12 if upper else -0.12), 0), haut, HAUT, 0.25,
				func(u: float, v: float) -> Color:
					var c := haut if upper else unten
					return c.lerp(bone, 0.45 * pow(absf(cos(PI * u)), 5.0)).darkened(0.16 * sin(PI * u) * (1.0 - v)))
		b.inside = false
	if not coarse or tips.size() != 3: _rohr(b, arm, [thick * 1.5, thick * 1.1, thick], bone, HAUT, 0.25, 3 if coarse else cols, 2 if coarse else 5, Callable(), Vector3.RIGHT, 1.0, Callable(), true)
	for i in 0 if coarse else tips.size():
		_rohr(b, ribs[i], [thick * 0.85, thick * 0.55, thick * 0.12], bone, HAUT, 0.25, maxi(3, cols - 1), 4 if cols > 4 else 3)


func m_fledermaeuse(b: M) -> void:
	var fur := Color("#5a4160")
	var dark := Color("#33233f")
	var skin := Color("#6e4a72")
	var grob := b.has_meta("grob")
	var t := _grob() if grob else M.new()
	var k := Koerper.new(FELL, 0.0)
	k.ball(Vector3(0, 0.0, 0.05), Vector3(0.095, 0.09, 0.22), fur, 0.04)
	k.ball(Vector3(0, 0.03, -0.24), Vector3(0.1, 0.09, 0.1), fur, 0.04)
	k.ball(Vector3(0, 0.0, -0.34), Vector3(0.05, 0.04, 0.05), Color("#b08a8e"), 0.03)
	_paar(func(s: float) -> void:
		k.limb([Vector3(s * 0.06, 0.09, -0.24), Vector3(s * 0.1, 0.17, -0.22), Vector3(s * 0.115, 0.235, -0.2)], [0.045, 0.045, 0.01], fur, 0.02))
	k.tint = func(p: Vector3, n: Vector3, c: Color) -> Color:
		return c.lerp(Color("#a8848c"), 0.7 * smoothstep(0.3, -0.7, n.y)) if p.y < 0.1 else c.lerp(Color("#c98a92"), smoothstep(-0.2, -0.8, n.z))
	k.into(t, 0.022, 44 if grob else 250)
	if not grob: _paar(func(s: float) -> void: _auglein(t, Vector3(s * 0.052, 0.05, -0.31), 0.024, Vector3(s * 0.5, 0.1, -1), Color("#f0b83a"), Color("#f0b83a"), 5))
	_gespiegelt(t, func() -> void: _flughaut(t, [Vector3(0.06, 0.04, -0.12), Vector3(0.24, 0.1, -0.02), Vector3(0.42, 0.13, -0.2)], [Vector3(0.92, 0.08, -0.02), Vector3(0.78, 0.05, 0.26), Vector3(0.5, 0.03, 0.34)], Vector3(0.05, 0.0, 0.24), 0.014, skin, skin.darkened(0.25), dark, Vector2i(3, 3), 0.24, 4))
	_schlag(t, 0.92, 11.0, 0.7, 0.05, 0.9)
	_schwarm(b, t, [Vector3(7.05, -0.71, 0.05), Vector3(2.91, -0.15, 4.23), Vector3(-0.12, 0.1, 5.43), Vector3(-1.54, 0.08, 6.27), Vector3(-5.91, -0.39, 2.86), Vector3(-4.36, -0.19, -1.45), Vector3(-3.22, 0.5, -3.81), Vector3(0.24, 0.96, -5.65), Vector3(5.82, 0.08, -2.61)], 0.5, 1.3)


func m_drachen(b: M) -> void:
	var red := Color("#b8391f")
	var dark := Color("#6e1c14")
	var belly := Color("#f0c878")
	var horn := Color("#e8dcc0")
	var grob := b.has_meta("grob")
	var t := _grob() if grob else M.new()
	var scales := FastNoiseLite.new()
	scales.noise_type = FastNoiseLite.TYPE_CELLULAR
	scales.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	scales.frequency = 1.0
	var k := Koerper.new(HAUT, 0.25)
	k.limb([Vector3(0, 0.95, -3.0), Vector3(0, 0.85, -2.6), Vector3(0, 0.45, -1.9), Vector3(0, 0.05, -1.1), Vector3(0, -0.05, -0.3), Vector3(0, 0.0, 0.6), Vector3(0, 0.1, 1.4), Vector3(0, 0.0, 2.2), Vector3(0, 0.12, 2.8)],
		[0.26, 0.2, 0.22, 0.42, 0.52, 0.36, 0.17, 0.09, 0.04], red, 0.12, 4)
	k.ball(Vector3(0, 1.0, -3.05), Vector3(0.28, 0.25, 0.32), red, 0.08)
	k.limb([Vector3(0, 0.95, -3.2), Vector3(0, 0.88, -3.5), Vector3(0, 0.88, -3.68)], [0.19, 0.14, 0.12], red, 0.06)
	k.cut(Vector3(0, 0.83, -3.65), Vector3(0.2, 0.012, 0.3), dark, 0.02)
	_paar(func(s: float) -> void:
		k.cut(Vector3(s * 0.06, 0.96, -3.78), Vector3(0.025, 0.02, 0.04), dark, 0.02)
		k.ball(Vector3(s * 0.16, 1.14, -3.12), Vector3(0.09, 0.07, 0.15), red, 0.05)
		k.limb([Vector3(s * 0.3, -0.15, 0.35), Vector3(s * 0.42, -0.4, 0.6), Vector3(s * 0.38, -0.5, 1.0), Vector3(s * 0.38, -0.52, 1.2)], [0.24, 0.17, 0.08, 0.1], red, 0.08)
		k.limb([Vector3(s * 0.3, -0.2, -0.85), Vector3(s * 0.4, -0.45, -0.7), Vector3(s * 0.38, -0.55, -0.98)], [0.16, 0.09, 0.08], red, 0.06))
	k.tint = func(p: Vector3, n: Vector3, c: Color) -> Color:
		if c.r < 0.6:
			return c
		var under := smoothstep(-0.45, -0.75, n.y) * (1.0 if absf(p.x) < 0.3 else 0.0)
		var out := red.lerp(dark, 0.75 * smoothstep(-0.6, -0.9, scales.get_noise_3dv(p * 5.5)) + 0.35 * smoothstep(0.5, 1.0, n.y))
		return out.lerp(belly.darkened(0.25 * pow(absf(sin(p.z * 13.0)), 6.0)), under)
	if grob:
		_rohr(t, [Vector3(0, 0.88, -3.74), Vector3(0, 0.92, -3.4), Vector3(0, 1.0, -3.05), Vector3(0, 0.85, -2.6), Vector3(0, 0.45, -1.9), Vector3(0, 0.05, -1.1), Vector3(0, -0.05, -0.3), Vector3(0, 0.0, 0.6), Vector3(0, 0.1, 1.4), Vector3(0, 0.0, 2.2), Vector3(0, 0.12, 2.9)],
			[0.06, 0.15, 0.27, 0.2, 0.21, 0.42, 0.52, 0.36, 0.17, 0.09, 0.02], red, HAUT, 0.25, 5, 10, func(u: float, _v: float) -> Color: return belly if absf(u - 0.2) < 0.05 or absf(u - 0.4) < 0.05 else red, Vector3.UP, 1.0, Callable(), true)
	else:
		k.into(t, 0.055, 880)
	var end := t.points.size()
	_paar(func(s: float) -> void:
		_rohr(t, [Vector3(s * 0.14, 1.16, -2.95), Vector3(s * 0.22, 1.36, -2.72), Vector3(s * 0.25, 1.52, -2.4)], [0.07, 0.045, 0.006], horn, 0, 0.3, 6, 5)
		if grob: return
		_rohr(t, [Vector3(s * 0.24, 0.98, -2.9), Vector3(s * 0.38, 1.0, -2.75), Vector3(s * 0.45, 1.04, -2.6)], [0.05, 0.03, 0.005], horn, 0, 0.3, 5, 3)
		_auglein(t, Vector3(s * 0.185, 1.08, -3.24), 0.072, Vector3(s, 0.12, -0.7), Color("#f2c62a"), Color("#f2dc8a"), 8)
		_rohr(t, [Vector3(s * 0.13, 1.13, -3.36), Vector3(s * 0.235, 1.16, -3.25), Vector3(s * 0.21, 1.13, -3.08)], [0.02, 0.045, 0.015], dark, HAUT, 0.25, 5, 3)   # Braue
		for q: Array in [[Vector3(s * 0.38, -0.54, 1.22), Vector3(0, -0.05, 0.14)], [Vector3(s * 0.38, -0.58, -1.02), Vector3(0, -0.07, -0.1)]]:
			for a: float in [-1.0, 0.0, 1.0]:
				_rohr(t, [q[0], q[0] + q[1] * 0.6 + Vector3(a * 0.07, 0, 0), q[0] + q[1] + Vector3(a * 0.09, -0.03, 0)], [0.035, 0.025, 0.004], horn, 0, 0.3, 4, 2))
	# Zackenkamm vom Nacken bis zum Schwanz
	for i in 0 if grob else 13:
		var z := lerpf(-2.6, 2.3, i / 12.0)
		var spot := _nah(t, 0, Vector3(0, _zahl([1.05, 0.7, 0.5, 0.45, 0.4, 0.28, 0.12], (z + 2.6) / 4.9) + 0.1, z), end)
		var h := 0.24 * _zahl([0.7, 0.8, 1.0, 1.0, 0.8, 0.6, 0.45], (z + 2.6) / 4.9)
		var p: Vector3 = spot[0]
		_blatt(t, [Vector3(0, p.y - 0.05, z - 0.13), Vector3(0, p.y + h * 0.6, z), Vector3(0, p.y + h, z + 0.16)], [Vector3(0, p.y - 0.05, z + 0.13), Vector3(0, p.y + h * 0.5, z + 0.13), Vector3(0, p.y + h * 0.98, z + 0.18)], 0.03, dark, HAUT, 0.3, 2, 4)
	if not grob:   # Pfeilspitze am Schwanz
		_blatt(t, [Vector3(0, 0.1, 2.7), Vector3(0.0, 0.1, 2.82), Vector3(0, 0.12, 2.98)], [Vector3(0, 0.1, 2.66), Vector3(0.24, 0.1, 2.72), Vector3(0.02, 0.12, 2.98)], 0.03, dark, HAUT, 0.3, 3, 6)
		_blatt(t, [Vector3(0, 0.1, 2.7), Vector3(0.0, 0.1, 2.82), Vector3(0, 0.12, 2.98)], [Vector3(0, 0.1, 2.66), Vector3(-0.24, 0.1, 2.72), Vector3(-0.02, 0.12, 2.98)], 0.03, dark, HAUT, 0.3, 3, 6)
	_gespiegelt(t, func() -> void:
		_flughaut(t, [Vector3(0.28, 0.32, -0.75), Vector3(1.0, 0.6, -0.4), Vector3(1.75, 0.72, -0.95)], [Vector3(3.46, 0.55, -0.35), Vector3(3.1, 0.45, 0.65), Vector3(2.3, 0.38, 1.25), Vector3(1.35, 0.32, 1.4)], Vector3(0.2, 0.12, 1.05), 0.075, Color("#e07a30"), Color("#f0a850"), dark, Vector2i(3, 4), 0.2, 5)
		if not grob: _rohr(t, [Vector3(1.75, 0.72, -0.95), Vector3(1.82, 0.8, -1.1), Vector3(1.86, 0.8, -1.24)], [0.05, 0.035, 0.005], horn, 0, 0.3, 5, 2))
	_schlag(t, 3.46, 3.2, 0.5, 0.28, 0.8)
	var turn := func(by: float, sat: float, val: float) -> Callable: return func(c: Color) -> Color:
		return Color.from_hsv(fposmod(c.h + by, 1.0), clampf(c.s * sat, 0.0, 1.0), c.v * val, c.a) if c.s > 0.35 else c
	_schwarm(b, t, [Vector3(12.92, -0.71, 0.09), Vector3(-6.7, -0.15, 6.61), Vector3(-3.2, 0.1, -9.42)], 0.3, 1.0, [turn.call(0.0, 1.0, 1.0), turn.call(0.24, 0.8, 0.85), turn.call(0.75, 0.75, 0.95)])


func m_flugsaurier(b: M) -> void:
	var skin := Color("#b8743c")
	var dark := Color("#6b3a22")
	var light := Color("#ecd2a4")
	var crest := Color("#d8452a")
	var grob := b.has_meta("grob")
	var t := _grob() if grob else M.new()
	var rough := FastNoiseLite.new()
	rough.frequency = 1.0
	var k := Koerper.new(HAUT, 0.15)
	k.limb([Vector3(0, 0.36, -0.62), Vector3(0, 0.26, -0.42), Vector3(0, 0.08, -0.12), Vector3(0, 0.0, 0.2), Vector3(0, 0.02, 0.7), Vector3(0, 0.05, 1.1)], [0.14, 0.1, 0.17, 0.24, 0.17, 0.06], skin, 0.06, 4)
	k.ball(Vector3(0, 0.4, -0.66), Vector3(0.14, 0.14, 0.2), skin, 0.05)
	_paar(func(s: float) -> void:
		k.limb([Vector3(s * 0.12, -0.06, 0.62), Vector3(s * 0.2, -0.12, 1.0), Vector3(s * 0.18, -0.08, 1.45), Vector3(s * 0.19, -0.1, 1.68)], [0.1, 0.06, 0.035, 0.045], skin, 0.05))
	k.tint = func(p: Vector3, n: Vector3, c: Color) -> Color:
		var out := c.lerp(dark, 0.7 * smoothstep(0.0, 0.25, sin(p.z * 9.0 + rough.get_noise_3dv(p * 4.0) * 3.0) * 0.4) * smoothstep(0.1, 0.6, n.y))
		return out.lerp(light, smoothstep(-0.2, -0.6, n.y))
	k.into(t, 0.036, 62 if grob else 660)
	# Schnabel oben und unten, leicht offen, und der Knochenkamm
	_rohr(t, [Vector3(0, 0.4, -0.78), Vector3(0, 0.36, -1.05), Vector3(0, 0.3, -1.36)], [0.11, 0.06, 0.008], light, 0, 0.3, 8, 5, func(_u: float, v: float) -> Color: return skin.lerp(light, smoothstep(0.0, 0.4, v)))
	_rohr(t, [Vector3(0, 0.31, -0.74), Vector3(0, 0.25, -1.0), Vector3(0, 0.2, -1.24)], [0.075, 0.042, 0.006], light, 0, 0.3, 7, 4)
	_blatt(t, [Vector3(0, 0.44, -0.82), Vector3(0, 0.66, -0.55), Vector3(0, 0.83, -0.1)], [Vector3(0, 0.4, -0.5), Vector3(0, 0.55, -0.35), Vector3(0, 0.76, -0.04)], 0.05, crest, HAUT, 0.3, 2 if grob else 8, 4 if grob else 10, func(_u: float, v: float) -> Color: return crest.lerp(Color("#f2b23a"), 0.5 + 0.5 * sin(v * 14.0)))
	if not grob: _paar(func(s: float) -> void:
		_auglein(t, Vector3(s * 0.115, 0.45, -0.72), 0.048, Vector3(s, 0.12, -0.5), Color("#f2b62a"), light, 8)
		for a: float in [-1.0, 0.0, 1.0]:
			_rohr(t, [Vector3(s * 0.19, -0.1, 1.68), Vector3(s * 0.19 + a * 0.05, -0.11, 1.82), Vector3(s * 0.19 + a * 0.07, -0.14, 1.93)], [0.024, 0.018, 0.004], dark, HAUT, 0.2, 4, 2))
	_gespiegelt(t, func() -> void:
		_flughaut(t, [Vector3(0.12, 0.1, -0.12), Vector3(0.6, 0.2, 0.12), Vector3(1.25, 0.24, -0.42)], [Vector3(3.27, 0.1, 0.62)], Vector3(0.16, -0.02, 0.95), 0.05, skin.lightened(0.1), light.darkened(0.1), dark, Vector2i(4, 7), 0.3, 6)
		for a: float in [] if grob else [-1.0, 0.0, 1.0]:
			_rohr(t, [Vector3(1.25, 0.24, -0.42), Vector3(1.27 + a * 0.06, 0.25, -0.55), Vector3(1.28 + a * 0.08, 0.2, -0.64)], [0.03, 0.02, 0.004], dark, HAUT, 0.2, 4, 2))
	_schlag(t, 3.27, 3.2, 0.42, 0.12, 0.8)
	var turn := func(by: float, sat: float) -> Callable: return func(c: Color) -> Color:
		return Color.from_hsv(fposmod(c.h + by, 1.0), c.s * sat, c.v, c.a) if c.s > 0.3 else c
	_schwarm(b, t, [Vector3(14.1, -0.71, 0.1), Vector3(-2.73, -0.15, 9.9), Vector3(-10.64, 0.1, -2.12), Vector3(-3.61, 0.08, -12.4)], 0.28, 1.0, [turn.call(0.0, 1.0), turn.call(0.5, 0.65), turn.call(0.86, 0.7), turn.call(0.03, 1.0)])
