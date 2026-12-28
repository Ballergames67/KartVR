extends "res://tools/wesen_modelle.gd"
## Menschen, Zwerge, Roboter, Spielzeug und andere Figuren am Streckenrand.
## +x ist die rechte Seite der Figur, sie schaut nach -Z.
const LACK := 0
const FELS := 1
const HOLZ := 2
const SCHNEE := 5
const LEDER := 6
const GLATT := 5
const BLECH := 12
## Gewebe 13 ist sehr grob: für Strick, Teppich. Kleidung bekommt die glatte Fläche, damit man die Falten sieht.
const STRICK := 13
const STOFF := 5
const TEINT := Color("#dd9a72")


## Höchstens so viele Dreiecke in der feinen Fassung
var hoechstens := {goldbuddha = 11500, zwergenkoenig = 12000, drachenflieger = 9500, gummibaer = 8000, schaukelpferd = 10000, teppichflieger = 10500, schmiedezwerg = 10500, zwergmusik = 10500,
	astronaut_flagge = 8500, clown = 7000, moench = 7000, skifahrer = 7000, ringastronaut = 7000, fernrohr = 8500, aufziehroboter = 7000, roboter = 7000, schneemann = 6800, schneemann2 = 7000, gespenst = 7000, astronaut = 7000}


func _init() -> void:
	fern = {goldbuddha = 800, zwergenkoenig = 510, drachenflieger = 620, gummibaer = 600, schaukelpferd = 520, teppichflieger = 500,
		schmiedezwerg = 480, zwergmusik = 480, astronaut_flagge = 600, clown = 520, moench = 550, skifahrer = 520, ringastronaut = 500, fernrohr = 520}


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
	var most: int = hoechstens.get(job.kind, 7000)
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


# --- Gemeinsame Bausteine ---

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


## Stofffalten: Grate aus Rauschen, dazu Stauchringe um die Gelenke.
func _falten(amp: float, dicht := 5.0, gelenke: Array = [], seed_ := 1, lang := 0.45, weit := 0.12) -> Callable:
	var n := FastNoiseLite.new()
	n.seed = seed_
	n.frequency = 1.0
	n.fractal_type = FastNoiseLite.FRACTAL_NONE
	return func(p: Vector3, _n: Vector3) -> float:
		var w := n.get_noise_3d(p.x * dicht, p.y * dicht * lang, p.z * dicht)
		var high := amp * (pow(clampf(1.0 - absf(w) * 2.2, 0.0, 1.0), 2.0) - 0.35)
		for g: Vector3 in gelenke:
			var d := p.distance_to(g)
			if d < weit * 2.2:
				high += sin(d / weit * 9.0 + w * 5.0) * exp(-d * d / (weit * weit)) * amp * 0.9
		return high


## Auge, sparsamer als _auge: Kugel, Iris und Pupille als Kappen, zwei Lider. zu = wie weit geschlossen (0.6 = ganz).
func _blick(b: M, at: Vector3, r: float, to: Vector3, iris := Color("#4a2f1c"), lid := TEINT, zu := 0.27, white := Color("#f6f1e8"), stoff := HAUT, glanz := 0.0) -> void:
	var start := b.points.size()
	var before := b.place
	var z := to.normalized()
	var x := Vector3.UP.cross(z).normalized()
	b.place = before * Transform3D(Basis(x, z.cross(x), z), at)
	if zu < 0.55:
		_perle(b, Vector3.ZERO, r, white, stoff if stoff == FELS else 0, 0.9 if stoff != FELS else 0.0, 5, 10)
		for part: Array in [[0.62, 1.02, iris, 0.9], [0.34, 1.045, Color("#0b090b"), 1.0]]:
			b.grid(2, 11, func(u: float, v: float) -> Vector3:
				var a := TAU * u
				return Vector3(cos(a) * sin(part[0] * v), sin(a) * sin(part[0] * v), cos(part[0] * v)) * r * part[1], part[2], 0, part[3], func(_u: float, v: float) -> Color: return (part[2] as Color).darkened(0.45 * smoothstep(0.6, 1.0, v)))
			_pol(b, b.points.size() - 36, 11, Vector3.BACK)
		_perle(b, Vector3(r * 0.24, r * 0.3, r * 0.96), r * 0.15, Color.WHITE, 0, -1.0, 3, 5)
	for part: Array in [[1.0, zu], [-1.0, maxf(zu * 0.45, 1.05 - zu if zu > 0.55 else 0.0)]]:
		b.grid(3, 8, func(u: float, v: float) -> Vector3:
			var a := PI * u
			var h: float = lerpf(PI / 2.0, PI / 2.0 - PI * part[1] * 1.15, v) * part[0]
			return Vector3(-cos(a) * cos(h), sin(h), sin(a) * cos(h)) * r * 1.1, lid, stoff, glanz)
	b.place = before
	if zu > 0.55:
		return
	_nur_nah(b, start)
	var a := b.move_a
	var c := b.move_b
	_nur_fern(b, func(g: M) -> void:
		var own := g.place
		g.place = before * Transform3D(Basis(x, z.cross(x), z), at)
		g.move_a = a
		g.move_b = c
		_perle(g, Vector3.ZERO, r * 1.05, white.lerp(lid, 0.3), 0, 0.5, 3, 6)
		g.grid(1, 6, func(u: float, v: float) -> Vector3: return Vector3(cos(TAU * u) * 0.62 * v, sin(TAU * u) * 0.62 * v, 1.12 - 0.2 * v) * r, iris.darkened(0.5), 0, 0.8)
		_pol(g, g.points.size() - 14, 6, Vector3.BACK)
		g.place = own
		g.move(0))


## Hand mit Daumen und vier Fingern. dir = Fingerrichtung, innen = wohin die Handfläche zeigt, daumen = Seite des Daumens,
## griff 0 = flach, 1 = Faust.
func _hand(b: M, at: Vector3, dir: Vector3, innen: Vector3, daumen: Vector3, s: float, c: Color, griff := 0.2, m: Array = [], fan := 0.12, skin := HAUT, target := 320) -> void:
	var k := Koerper.new(skin, 0.1)
	var d := dir.normalized()
	var n := (innen - d * innen.dot(d)).normalized()
	var q := d.cross(n)
	if q.dot(daumen) < 0.0:
		q = -q
	k.limb([at - d * 0.03 * s, at + d * 0.03 * s], [0.032 * s, 0.036 * s], c, 0.02 * s, 1)
	k.ball(at + d * 0.055 * s, Vector3.ONE * 0.04 * s, c, 0.02 * s)
	k.ball(at + d * 0.06 * s + q * 0.02 * s, Vector3.ONE * 0.032 * s, c, 0.03 * s)
	k.ball(at + d * 0.06 * s - q * 0.022 * s, Vector3.ONE * 0.032 * s, c, 0.03 * s)
	for i in 4:
		var long: float = [0.082, 0.092, 0.085, 0.066][i] * s
		var way := (d + q * (1.5 - i) * fan).normalized()
		var p := at + d * 0.08 * s + q * (1.5 - i) * 0.0225 * s
		var spots: Array = [p]
		for step: Array in [[0.7, 0.42], [1.9, 0.33], [2.9, 0.25]]:
			p += (way * cos(griff * step[0]) + n * sin(griff * step[0])) * long * step[1]
			spots.append(p)
		k.limb(spots, [0.0145 * s, 0.0135 * s, 0.013 * s, 0.0115 * s], c, 0.006 * s, 2)
	var root := at + d * 0.03 * s + q * 0.034 * s
	var mid := root + (d * 0.75 + q * (0.8 - griff * 0.4) + n * (0.2 + griff * 0.5)).normalized() * 0.042 * s
	k.limb([root, mid, mid + (d * 1.0 - q * 0.5 * griff + n * griff * 0.8).normalized() * 0.036 * s], [0.02 * s, 0.017 * s, 0.013 * s], c, 0.012 * s, 2)
	_haut(b, k, m, 0.0078 * s, target)


## Arm mit Ärmel, Bündchen und Hand. o: jacke, buendchen, haut, dick, griff, dir, innen, daumen, m, kurz (kurzer Ärmel), hand (Größe).
func _arm(b: M, a: Vector3, e: Vector3, h: Vector3, o: Dictionary) -> void:
	var f: float = o.get("dick", 1.0)
	var way := (h - e).normalized()
	var m: Array = o.get("m", [])
	var skin: Color = o.get("haut", TEINT)
	var tone: Color = o.jacke
	var k := Koerper.new(o.get("stoff", STOFF))
	if o.get("kurz", false):
		var mid := a.lerp(e, 0.72)
		k.limb([a, mid], [0.074 * f, 0.075 * f], tone, 0.02, 3)
		k.relief = _falten(0.007 * f, 9.0, [], 5)
		_haut(b, k, m, 0.013 * f, 240)
		var u := Koerper.new(HAUT)
		u.limb([a.lerp(e, 0.4), e, h], [0.048 * f, 0.043 * f, 0.034 * f], skin, 0.02)
		_haut(b, u, m, 0.012 * f, 200)
	else:
		k.limb([a, e, h - way * 0.02], [0.076 * f, 0.062 * f, 0.052 * f], tone, 0.02)
		k.limb([h - way * 0.035 * f, h + way * 0.012 * f], [0.057 * f, 0.055 * f], o.get("buendchen", tone.darkened(0.25)), 0.008, 1)
		k.relief = _falten(0.009 * f, 8.0, [e, a], 7, 0.6, 0.09 * f)
		_haut(b, k, m, 0.013 * f, o.get("ziel", 400))
	_hand(b, h + way * 0.02 * f, o.get("dir", way), o.get("innen", Vector3.FORWARD), o.get("daumen", Vector3.UP), o.get("hand", 1.0) * f, o.get("handschuh", skin), o.get("griff", 0.25), m, o.get("fan", 0.12), HAUT)


## Schuh mit Sohle, at = Knöchel, dir = Zehenrichtung (waagerecht).
func _schuh(b: M, at: Vector3, dir: Vector3, s: float, c: Color, m: Array = [], sohle := Color("#e9e2d4"), hoch := 0.0, skin := LEDER, target := 260) -> void:
	var before := b.place
	var z := -dir.normalized()
	b.place = before * Transform3D(Basis(Vector3.UP.cross(z).normalized(), Vector3.UP, z), at)
	var k := Koerper.new(skin, 0.25)
	k.ball(Vector3(0, -0.02, 0.015) * s, Vector3(0.052, 0.05, 0.062) * s, c, 0.03 * s)
	k.limb([Vector3(0, -0.028, 0) * s, Vector3(0, -0.036, -0.1) * s, Vector3(0, -0.036, -0.15) * s], [0.045 * s, 0.05 * s, 0.043 * s], c, 0.03 * s, 3)
	if hoch > 0.0:
		k.limb([Vector3(0, -0.01, 0.01) * s, Vector3(0, hoch, 0.01) * s], [0.056 * s, 0.062 * s], c, 0.02 * s, 2)
	k.limb([Vector3(0, -0.075, 0.04) * s, Vector3(0, -0.075, -0.15) * s], [0.05 * s, 0.056 * s], sohle, 0.012 * s, 2)
	k.tint = func(p: Vector3, _n: Vector3, old: Color) -> Color:
		return sohle.darkened(0.15) if p.y < -0.066 * s else old
	k.relief = func(p: Vector3, _n: Vector3) -> float:
		return -maxf(0.0, -0.092 * s - p.y)
	_haut(b, k, m, 0.012 * s, target)
	b.place = before


## Kopf mit Augen, Nase, Mund und Ohren. at = Mitte des Schädels, s = 1 entspricht 26 cm Höhe.
## o: haut, lippe, iris, turn (Euler), zu, nase, braue, haar, frisur ("kurz", "lang", "ohne"), m, offen, ohr, ziel.
func _kopf(b: M, at: Vector3, s: float, o: Dictionary = {}) -> void:
	var before := b.place
	b.place = before * Transform3D(Basis.from_euler(o.get("turn", Vector3.ZERO)).scaled(Vector3.ONE * s), at)
	var skin: Color = o.get("haut", TEINT)
	var lip: Color = o.get("lippe", skin.lerp(Color("#b0453f"), 0.45))
	var m: Array = o.get("m", [])
	var big: float = o.get("nase", 1.0)
	var k := Koerper.new(o.get("stoff", HAUT), o.get("glanz", 0.12))
	k.ball(Vector3(0, 0.02, 0.012), Vector3(0.116, 0.128, 0.126), skin, 0.05)
	k.ball(Vector3(0, -0.06, -0.035), Vector3(0.082, 0.07, 0.084), skin, 0.06)
	k.ball(Vector3(0, -0.105, -0.075), Vector3(0.036, 0.026, 0.03), skin, 0.04)
	k.limb([Vector3(-0.07, 0.052, -0.088), Vector3(0, 0.046, -0.114), Vector3(0.07, 0.052, -0.088)], [0.018, 0.02, 0.018], skin, 0.03)
	_paar(func(x: float) -> void:
		k.cut(Vector3(x * 0.047, 0.012, -0.128), Vector3(0.032, 0.026, 0.022), skin.darkened(0.12), 0.02)
		k.ball(Vector3(x * 0.058, -0.04, -0.085), Vector3(0.034, 0.03, 0.03), skin.lerp(Color("#d8705c"), o.get("wange", 0.22)), 0.035)
		k.ball(Vector3(x * 0.016 * big, -0.032, -0.128 - 0.008 * big), Vector3(0.012, 0.01, 0.014) * big, skin, 0.012)
		if o.get("ohr", 1.0) > 0.0:
			k.ball(Vector3(x * 0.122, 0.0 - 0.02 * (o.get("ohr", 1.0) - 1.0), 0.012), Vector3(0.014, 0.036 * o.get("ohr", 1.0), 0.024), skin, 0.014, Vector3(0, x * 0.4, 0))
			k.cut(Vector3(x * 0.137, 0.003, 0.002), Vector3(0.009, 0.02, 0.012), skin.darkened(0.3), 0.01))
	k.limb([Vector3(0, 0.02, -0.112), Vector3(0, -0.026, -0.13 - 0.016 * big)], [0.013, 0.02 * big], skin, 0.02, 3)
	k.limb([Vector3(-0.038, -0.064, -0.103), Vector3(0, -0.071, -0.121), Vector3(0.038, -0.064, -0.103)], [0.006, 0.0105, 0.006], lip, 0.012)
	k.limb([Vector3(-0.034, -0.07, -0.103), Vector3(0, -0.085, -0.116), Vector3(0.034, -0.07, -0.103)], [0.005, 0.0115, 0.005], lip.lightened(0.08), 0.012)
	if o.get("offen", 0.0) > 0.0:
		k.cut(Vector3(0, -0.079, -0.12), Vector3(0.03, 0.016 * o.offen, 0.03), Color("#5a1d1c"), 0.008)
	k.limb([Vector3(0, -0.07, 0.02), Vector3(0, -0.21, 0.03)], [0.054, 0.06], skin, 0.04, 2)
	_haut(b, k, m, 0.0088, o.get("ziel", 950))
	_los(b, m)
	if o.get("offen", 0.0) > 0.0:
		_kasten(b, Vector3(0, -0.07, -0.104), Vector3(0.044, 0.012, 0.016), Color("#f7f3ea"), 0, 0.6, 0.6, 4, 8)
	else:
		_rohr(b, [Vector3(-0.043, -0.06, -0.106), Vector3(-0.02, -0.074, -0.124), Vector3(0, -0.077, -0.129), Vector3(0.02, -0.074, -0.124), Vector3(0.043, -0.06, -0.106)], [0.0015, 0.0032, 0.0036, 0.0032, 0.0015], Color("#5a2622"), HAUT, 0.0, 5, 2)
	_paar(func(x: float) -> void:
		_blick(b, Vector3(x * 0.046, 0.011, -0.095 if o.get("zu", 0.27) < 0.55 else -0.088), 0.0305, Vector3(x * 0.16, -0.02, -1), o.get("iris", Color("#4b3220")), skin.darkened(0.06), o.get("zu", 0.27), o.get("weiss", Color("#f6f1e8")), o.get("stoff", HAUT), o.get("glanz", 0.0))
		_rohr(b, [Vector3(x * 0.02, 0.06, -0.126), Vector3(x * 0.05, 0.068, -0.121), Vector3(x * 0.086, 0.046, -0.091)], [0.005, 0.0085, 0.003], o.get("braue", Color("#4a3020")), FELL, 0.0, 5, 2, 0.6))
	if o.get("frisur", "ohne") != "ohne":
		var hair: Color = o.get("haar", Color("#5a3820"))
		var w := Koerper.new(FELL)
		w.ball(Vector3(0, 0.036, 0.022), Vector3(0.13, 0.13, 0.132), hair, 0.03)
		w.cut(Vector3(0, -0.035, -0.12), Vector3(0.108, 0.105, 0.1), hair.darkened(0.3), 0.02)
		w.cut(Vector3(0, -0.13, -0.02), Vector3(0.15, 0.1, 0.1), hair.darkened(0.3), 0.02)
		w.limb([Vector3(-0.09, 0.09, -0.075), Vector3(-0.02, 0.105, -0.115), Vector3(0.075, 0.075, -0.1)], [0.02, 0.028, 0.016], hair, 0.03)
		if o.has("muetze"):
			# unter der Mütze kein Haar, sonst sticht es durch
			w.cut(Vector3(0, 0.215, 0), Vector3(0.32, 0.14, 0.32), hair.darkened(0.3), 0.01)
		if o.frisur == "lang":
			w.limb([Vector3(0, 0.0, 0.12), Vector3(0, -0.1, 0.135), Vector3(0, -0.22, 0.1)], [0.07, 0.065, 0.025], hair, 0.05)
		w.relief = func(p: Vector3, _n: Vector3) -> float:
			return sin(atan2(p.x, p.z + 0.02) * 26.0 + p.y * 40.0) * 0.0028
		_haut(b, w, m, 0.01, 420)
	b.move(0)
	b.place = before


## Mensch im Stehen, Gehen oder Sitzen: Hose, Jacke, Arme, Hände, Schuhe. [0] = linke Seite (-x), [1] = rechte (+x).
func _mensch(b: M, o: Dictionary) -> void:
	var g := {hose = Color("#3d5478"), jacke = Color("#c4402f"), schuh = Color("#6b4128"), haut = TEINT, becken = Vector3(0, 0.78, 0), brust = Vector3(0, 1.1, 0), hals = Vector3(0, 1.3, 0.01),
		schulter = 0.17, dick = 1.0, knie = [Vector3(-0.1, 0.43, -0.03), Vector3(0.1, 0.43, -0.03)], fuss = [Vector3(-0.1, 0.095, 0), Vector3(0.1, 0.095, 0)], zehen = Vector3.FORWARD,
		ellbogen = [Vector3(-0.27, 1.0, 0.03), Vector3(0.27, 1.0, 0.03)], hand = [Vector3(-0.27, 0.78, -0.06), Vector3(0.27, 0.78, -0.06)], arme = [{}, {}], m = [], kragen = null, weit = 1.0, ziel = 1200, seed = 1, saum = Color(0, 0, 0, 0), stoff = STOFF}
	g.merge(o, true)
	var f: float = g.dick
	var k := Koerper.new(g.stoff)
	k.grain = 0.0
	k.ball(g.becken, Vector3(0.15, 0.13, 0.125) * f, g.hose, 0.05)
	for i in 2:
		var x := i * 2.0 - 1.0
		k.limb([g.becken + Vector3(x * 0.075 * f, -0.03, 0), g.knie[i], g.fuss[i] + Vector3(0, 0.035, 0)], [0.093 * f * g.weit, 0.072 * f * g.weit, 0.062 * f], g.hose, 0.025)
		k.limb([g.fuss[i] + Vector3(0, 0.05, 0), g.fuss[i] + Vector3(0, 0.015, 0)], [0.066 * f, 0.068 * f], g.hose.darkened(0.15), 0.008, 1)
		k.ball(g.hals + Vector3(x * (g.schulter - 0.03), -0.075, 0), Vector3(0.07, 0.06, 0.065) * f, g.jacke, 0.05)
	k.ball(g.brust, Vector3(0.175, 0.17, 0.122) * f, g.jacke, 0.06)
	k.ball(g.becken.lerp(g.brust, 0.45), Vector3(0.155, 0.19, 0.125) * f, g.jacke, 0.05)
	k.limb([g.becken + Vector3(0, 0.03, 0), g.becken + Vector3(0, 0.07, 0)], [0.135 * f, 0.135 * f], g.jacke, 0.02, 1)
	k.ball(g.becken + Vector3(0, 0.045, 0), Vector3(0.165, 0.04, 0.138) * f, g.jacke if g.saum.a == 0.0 else g.saum, 0.01)
	k.limb([g.hals + Vector3(0, -0.08, 0), g.hals + Vector3(0, 0.0, 0)], [0.09 * f, 0.068 * f], g.jacke, 0.04, 2)
	k.relief = _falten(0.011, 6.5, [g.knie[0], g.knie[1], g.becken + Vector3(0, 0.12, 0)], g.seed)
	if g.has("tint"):
		k.tint = g.tint
	_haut(b, k, g.m, 0.0165, g.ziel)
	for i in 2:
		var x := i * 2.0 - 1.0
		var a := {jacke = g.jacke, haut = g.haut, daumen = Vector3(0, 0.4, -1), innen = Vector3(-x, 0, 0), m = g.m, dick = 1.0}
		a.merge(g.arme[i], true)
		_arm(b, g.hals + Vector3(x * g.schulter, -0.075, 0), g.ellbogen[i], g.hand[i], a)
		if g.schuh != null:
			_schuh(b, g.fuss[i], g.zehen, 1.0, g.schuh, g.m)
	_los(b, g.m)
	_ring(b, g.becken + Vector3(0, 0.018, 0), 0.16 * f, 0.026, Vector3.UP, g.jacke.darkened(0.12) if g.saum.a == 0.0 else g.saum, g.stoff, 0.0, 18, Vector3(1, 1.6, 0.84), Callable(), 5)
	if g.kragen != null:
		_ring(b, g.hals + Vector3(0, 0.005, 0), 0.066 * f, 0.017, Vector3(0, 1, 0.12), g.kragen, STOFF, 0.0, 14)
	b.move(0)


## Raumanzug mit Helm, Rucksack, Schläuchen und Wülsten. Füße bei y = 0, Höhe 2.05.
func _raumanzug(b: M, farbe: Color, ellbogen: Array, hand: Array, m: Array, arm_m: Array, griff := [0.35, 0.25], beine := []) -> void:
	var white := Color("#eceae4")
	var grey := Color("#8f939c")
	var knee: Array = beine[0] if beine.size() else [Vector3(-0.2, 0.46, -0.05), Vector3(0.2, 0.46, -0.05)]
	var foot: Array = beine[1] if beine.size() else [Vector3(-0.21, 0.13, 0), Vector3(0.21, 0.13, 0)]
	var k := Koerper.new(STOFF)
	k.grain = 0.0
	k.ball(Vector3(0, 0.8, 0), Vector3(0.27, 0.2, 0.22), white, 0.08)
	k.ball(Vector3(0, 1.08, 0), Vector3(0.3, 0.29, 0.235), white, 0.1)
	k.limb([Vector3(0, 1.2, 0), Vector3(0, 1.4, 0)], [0.24, 0.18], white, 0.06, 2)
	for i in 2:
		var x := i * 2.0 - 1.0
		k.ball(Vector3(x * 0.3, 1.24, 0), Vector3(0.13, 0.13, 0.13), white, 0.08)
		k.limb([Vector3(x * 0.14, 0.76, 0), knee[i], foot[i] + Vector3(0, 0.1, 0)], [0.155, 0.135, 0.125], white, 0.04)
		k.limb([foot[i] + Vector3(0, 0.13, 0), foot[i] + Vector3(0, 0.09, 0)], [0.142, 0.142], grey, 0.01, 1)
	var joints: Array = [knee[0], knee[1]]
	var puff := _falten(0.012, 5.0, joints, 3, 0.7, 0.13)
	k.relief = func(p: Vector3, n: Vector3) -> float:
		return float(puff.call(p, n)) + (0.016 * sin((p.y - 0.9) * 75.0) if p.y > 0.84 and p.y < 0.97 else 0.0)
	_haut(b, k, m, 0.022, 1300)
	for i in 2:
		var x := i * 2.0 - 1.0
		var a := Vector3(x * 0.32, 1.24, 0)
		var own: Array = arm_m[i]
		var way: Vector3 = (hand[i] - ellbogen[i]).normalized()
		var u := Koerper.new(STOFF)
		u.limb([a, ellbogen[i], hand[i]], [0.125, 0.108, 0.092], white, 0.03)
		u.limb([hand[i] - way * 0.05, hand[i] - way * 0.01], [0.105, 0.105], grey, 0.008, 1)
		u.relief = _falten(0.012, 6.0, [ellbogen[i]], 9, 0.7, 0.12)
		_haut(b, u, own, 0.02, 440)
		_los(b, own)
		b.rod(a.lerp(ellbogen[i], 0.5), a.lerp(ellbogen[i], 0.72), 0.13, 0.126, farbe, STOFF, 0.0, 14)
		_hand(b, hand[i] + way * 0.01, way, Vector3(-x * 0.3, 0, -1) if way.y > 0.3 else Vector3(-x, 0, 0), Vector3(-x, 0, 0) if way.y > 0.3 else Vector3(0, 0, -1), 1.75, farbe, griff[i], own, 0.2, STOFF, 340)
		var dir := Vector3.FORWARD if beine.is_empty() else Vector3(x * 0.1, 0, -1)
		_schuh(b, foot[i] + Vector3(0, 0.03, 0), dir, 1.7, farbe, m, Color("#5b5e66"), 0.02, STOFF, 260)
	_los(b, m)
	# Helm: Schale, Dichtring, goldenes Visier mit Spiegelung
	_ring(b, Vector3(0, 1.41, 0), 0.215, 0.032, Vector3.UP, grey, 0, 0.5, 26, Vector3.ONE)
	b.blob(Vector3(0, 1.68, 0.01), Vector3(0.335, 0.335, 0.335), Color("#f4f3ef"), 0, 0.6, 0.0, 0, 0.9)
	var before := b.place
	b.place = before * Transform3D(Basis.from_euler(Vector3(0.06, 0, 0)), Vector3(0, 1.67, 0.0))
	b.grid(7, 24, func(u: float, v: float) -> Vector3:
		var a := TAU * u
		var t := 0.92 * v
		return Vector3(-cos(a) * sin(t) * 1.08, sin(a) * sin(t) * 0.88, -cos(t)) * lerpf(0.356, 0.349, v), Color("#c98a2a"), 0, 1.0, func(u: float, v: float) -> Color:
			var y := sin(TAU * u) * v
			return Color("#5a3413").lerp(Color("#f2b548"), smoothstep(-0.55, 0.35, y)).lerp(Color("#fff0c0"), 0.75 * smoothstep(0.35, 0.8, y)))
	_pol(b, b.points.size() - 8 * 25, 24, Vector3.FORWARD)
	_rohr(b, range(17).map(func(i: int) -> Vector3:
		var a := TAU * i / 16.0
		return Vector3(-cos(a) * sin(0.92) * 1.08, sin(a) * sin(0.92) * 0.88, -cos(0.92)) * 0.35), [0.02], farbe, 0, 0.4, 6, 1)
	b.place = before
	_paar(func(x: float) -> void:
		b.rod(Vector3(x * 0.31, 1.68, 0.02), Vector3(x * 0.365, 1.68, 0.02), 0.075, 0.06, grey, 0, 0.4, 14)
		_rohr(b, [Vector3(x * 0.1, 1.24, -0.2), Vector3(x * 0.24, 1.12, -0.26), Vector3(x * 0.33, 0.98, -0.1), Vector3(x * 0.24, 0.94, 0.2)], [0.022], grey, 0, 0.2, 7, 4))
	# Brusttafel mit Knöpfen, Rucksack mit Ventilen
	_kasten(b, Vector3(0, 1.1, -0.235), Vector3(0.27, 0.19, 0.08), farbe, 0, 0.35, 0.3, 8, 20)
	for i in 3:
		_perle(b, Vector3(-0.075 + i * 0.075, 1.14, -0.274), 0.02, [Color("#ff5a4d"), Color("#ffd34d"), Color("#59d98a")][i], 0, -1.0, 4, 7)
	_kasten(b, Vector3(0, 1.07, -0.275), Vector3(0.19, 0.045, 0.012), Color("#1c2733"), 0, 0.8, 0.3, 6, 12)
	_kasten(b, Vector3(0, 1.1, 0.33), Vector3(0.48, 0.6, 0.23), Color("#c9ccd2"), BLECH, 0.3, 0.3, 12, 24)
	_kasten(b, Vector3(0, 1.17, 0.44), Vector3(0.3, 0.28, 0.05), grey, BLECH, 0.3, 0.3, 6, 16)
	_paar(func(x: float) -> void:
		b.rod(Vector3(x * 0.16, 0.82, 0.41), Vector3(x * 0.16, 1.0, 0.41), 0.055, 0.055, farbe, 0, 0.5, 12)
		b.rod(Vector3(x * 0.15, 1.38, 0.33), Vector3(x * 0.15, 1.45, 0.33), 0.03, 0.022, grey, 0, 0.5, 10))
	b.move(0)


# --- Raumfahrer ---

func m_astronaut(b: M) -> void:
	var wave := [6, Vector3(0.32, 1.24, 0), 3.5, 0.3, 0.0]
	_raumanzug(b, Color("#e0702c"), [Vector3(-0.53, 1.0, -0.02), Vector3(0.6, 1.16, -0.1)], [Vector3(-0.58, 0.79, -0.2), Vector3(0.72, 1.48, -0.2)], [], [[], wave])


func m_astronaut_flagge(b: M) -> void:
	var dust := Color("#a9abb4")
	var n := FastNoiseLite.new()
	n.frequency = 1.6
	b.inside = true
	b.grid(12, 30, func(u: float, v: float) -> Vector3:
		var a := TAU * u
		var r := 1.12 * v if v < 0.95 else 1.12
		var y := 0.05 * n.get_noise_2d(cos(a) * r * 2.0, sin(a) * r * 2.0) + 0.02
		for spot: Vector3 in [Vector3(-0.55, 0.25, 0.4), Vector3(0.95, 0.2, 0.35), Vector3(0.1, 0.16, -0.5)]:
			var d := Vector2(cos(a) * r * 1.27 + 0.28 - spot.x, sin(a) * r * 0.7 - spot.z).length() / spot.y
			y += 0.05 * exp(-pow((d - 1.0) * 3.0, 2.0)) - 0.05 * exp(-d * d * 2.0)
		return Vector3(cos(a) * r * 1.27 + 0.28, y - (0.17 if v > 0.95 else 0.08 * pow(v, 6.0)), sin(a) * r * 0.7), dust, FELS)
	b.inside = false
	var before := b.place
	b.place = before * Transform3D(Basis.from_euler(Vector3(0, -0.12, 0)), Vector3(-0.1, 0.0, 0))
	_raumanzug(b, Color("#2f62b8"), [Vector3(-0.47, 1.0, 0.02), Vector3(0.56, 1.12, -0.08)], [Vector3(-0.5, 0.78, -0.12), Vector3(0.64, 1.36, -0.2)], [], [[], []], [0.35, 1.0])
	b.place = before
	var pole := Vector3(0.58, 0, -0.33)
	b.rod(pole + Vector3(0, -0.05, 0), pole + Vector3(0, 2.68, 0), 0.026, 0.022, Color("#d5d8de"), 0, 0.7, 10)
	_perle(b, pole + Vector3(0, 2.69, 0), 0.036, Color("#e7bd55"), 0, 0.8)
	b.rod(pole + Vector3(0, 2.6, 0), pole + Vector3(1.1, 2.6, 0), 0.012, 0.012, Color("#d5d8de"), 0, 0.6, 7)
	# Fahne: Stoff mit Falten, Stern in der Mitte
	var cloth := func(u: float, v: float, off: float) -> Vector3:
		return pole + Vector3(0.02 + u * 1.09, 2.59 - 0.72 * (1.0 - v), sin(u * 13.0 + v * 1.5) * 0.035 * (1.15 - v * 0.7) + off)
	var edge := func(_u: float, v: float) -> Color: return Color("#d9652b") if v > 0.07 and v < 0.93 else Color("#b84c1e")
	b.grid(8, 26, func(u: float, v: float) -> Vector3: return cloth.call(u, v, 0.006), Color.WHITE, STOFF, 0.0, edge)
	b.inside = true
	b.grid(8, 26, func(u: float, v: float) -> Vector3: return cloth.call(u, v, -0.006), Color.WHITE, STOFF, 0.0, edge)
	for side: float in [-1.0, 1.0]:
		b.inside = side < 0.0
		b.grid(3, 10, func(u: float, v: float) -> Vector3:
			var a := TAU * u + PI / 2.0
			var far := (0.26 if roundi(u * 10.0) % 2 == 0 else 0.115) * v
			return cloth.call(0.5 + cos(a) * far / 1.09, 0.5 + sin(a) * far / 0.72, side * 0.013), Color("#f7f0de"), STOFF)
		_pol(b, b.points.size() - 44, 10, Vector3(0, 0, side))
	b.inside = false


func m_ringastronaut(b: M) -> void:
	var sway := [6, Vector3(0, 0.8, 0), 1.0, 0.22, 0.0]
	var before := b.place
	b.place = before * Transform3D(Basis.IDENTITY, Vector3(0, 0.18, 0))
	_raumanzug(b, Color("#7a4fc4"), [Vector3(-0.52, 1.06, -0.1), Vector3(0.58, 1.18, -0.06)], [Vector3(-0.62, 0.88, -0.28), Vector3(0.68, 1.5, -0.12)], sway, [sway, sway], [0.3, 0.12],
		[[Vector3(-0.22, 0.5, -0.16), Vector3(0.24, 0.48, -0.06)], [Vector3(-0.24, 0.2, 0.08), Vector3(0.27, 0.14, 0.04)]])
	b.place = before
	_los(b, sway)
	_kasten(b, Vector3(0, 1.08, 0.48), Vector3(0.12, 0.12, 0.08), Color("#6f737c"), BLECH, 0.4, 0.4, 6, 12)
	var start := b.points.size()
	_nur_fern(b, func(g: M) -> void:
		_los(g, sway)
		var way: Array = [Vector3(0, 1.08, 0.5), Vector3(0.05, 1.0, 0.8), Vector3(0.32, 0.45, 1.1), Vector3(0.12, -0.1, 1.55), Vector3(-0.28, -0.55, 1.95), Vector3(-0.1, -1.05, 2.4), Vector3(0.02, -1.4, 2.62)]
		for i in way.size() - 1:
			_stock(g, way[i], way[i + 1], 0.035, Color("#e6c47c"), STOFF)
		g.move(0))
	_rohr(b, [Vector3(0, 1.08, 0.5), Vector3(0.05, 1.0, 0.8), Vector3(0.32, 0.45, 1.1), Vector3(0.12, -0.1, 1.55), Vector3(-0.28, -0.55, 1.95), Vector3(-0.1, -1.05, 2.4), Vector3(0.02, -1.38, 2.6)], [0.032], Color("#e0b04a"), STOFF, 0.1, 8, 8, 1.0,
		func(_u: float, v: float) -> Color: return Color("#e0b04a") if int(v * 60.0) % 2 == 0 else Color("#f3e6c4"))
	_ring(b, Vector3(0.02, -1.4, 2.62), 0.035, 0.012, Vector3.RIGHT, Color("#c3c7cf"), 0, 0.7, 12)
	b.move(0)
	_nur_nah(b, start)


# --- Menschen ---

func m_skifahrer(b: M) -> void:
	var bob := [7, Vector3(0, 0.12, 0), 5.31, 0.012, 4.0]
	var red := Color("#cc3a2c")
	var before := b.place
	b.place = before * Transform3D(Basis.IDENTITY, Vector3(0, 0.03, 0))
	_mensch(b, {jacke = red, hose = Color("#2f4f86"), schuh = null, becken = Vector3(0, 0.78, 0.1), brust = Vector3(0, 1.09, 0.0), hals = Vector3(0, 1.29, -0.05), m = bob, dick = 1.08, kragen = Color("#f0ede6"),
		knie = [Vector3(-0.13, 0.48, -0.12), Vector3(0.13, 0.48, -0.12)], fuss = [Vector3(-0.13, 0.15, 0.02), Vector3(0.13, 0.15, 0.02)],
		ellbogen = [Vector3(-0.33, 1.0, 0.0), Vector3(0.33, 1.0, 0.0)], hand = [Vector3(-0.38, 0.93, -0.24), Vector3(0.38, 0.93, -0.24)],
		arme = [{jacke = Color("#efece4"), buendchen = red, handschuh = Color("#26262c"), griff = 1.0, dir = Vector3(0.1, -0.1, -1), innen = Vector3(1, 0, 0), daumen = Vector3.UP, hand = 1.15}, {jacke = Color("#efece4"), buendchen = red, handschuh = Color("#26262c"), griff = 1.0, dir = Vector3(-0.1, -0.1, -1), innen = Vector3(-1, 0, 0), daumen = Vector3.UP, hand = 1.15}]})
	_kopf(b, Vector3(0, 1.485, -0.09), 1.16, {turn = Vector3(0.02, 0, 0), iris = Color("#3f6b8c"), haar = Color("#6a3d22"), frisur = "lang", m = bob, muetze = true, offen = 0.8})
	_los(b, bob)
	# Reißverschluss, Rucksack, Mütze mit Bommel, Skibrille auf der Stirn
	_rohr(b, [Vector3(0, 0.82, -0.045), Vector3(0, 0.96, -0.1), Vector3(0, 1.1, -0.14), Vector3(0, 1.2, -0.138), Vector3(0, 1.27, -0.125)], [0.01], Color("#e8e4da"), 0, 0.4, 5, 2)
	var hat := Transform3D(Basis.from_euler(Vector3(0.12, 0, 0)).scaled(Vector3.ONE * 1.16), Vector3(0, 1.54, -0.08))
	b.place = before * Transform3D(Basis.IDENTITY, Vector3(0, 0.03, 0)) * hat
	b.lathe([Vector2(0.137, 0.0), Vector2(0.15, 0.012), Vector2(0.15, 0.05), Vector2(0.139, 0.06), Vector2(0.133, 0.1), Vector2(0.1, 0.15), Vector2(0.05, 0.178), Vector2(0, 0.183)], 28, Color("#3a72c2"), STRICK, 0.0, 0.0, func(u: float, v: float) -> Color:
		return (Color("#f2efe8") if int(v * 7.0) % 2 == 0 else Color("#3a72c2")).darkened(0.18 * (0.5 + 0.5 * sin(u * TAU * 28.0))))
	_bueschel(b, Vector3(0, 0.185, 0), Vector3.UP, 9, 0.05, 0.012, 0.05, Color("#f4f1ea"), 4, STOFF, 0.0)
	_perle(b, Vector3(0, 0.195, 0), 0.034, Color("#f4f1ea"), STOFF, 0.0)
	_kasten(b, Vector3(0, 0.035, -0.142), Vector3(0.2, 0.07, 0.05), Color("#23252b"), LEDER, 0.3, 0.45, 8, 18)
	_kasten(b, Vector3(0, 0.036, -0.158), Vector3(0.17, 0.05, 0.034), Color("#e98a2c"), 0, 1.0, 0.5, 8, 16)
	b.place = before
	_paar(func(x: float) -> void:
		b.move(0)
		# Ski mit hochgezogener Spitze, Bindung, Skischuh
		b.grid(20, 8, func(u: float, v: float) -> Vector3:
			var z := lerpf(-1.12, 0.79, v)
			var up := 0.2 * pow(clampf((-0.78 - z) / 0.34, 0.0, 1.0), 2.0) + 0.05 * pow(clampf((z - 0.66) / 0.14, 0.0, 1.0), 2.0)
			var a := TAU * u
			var w := (0.05 + 0.012 * absf(z + 0.1)) * sqrt(clampf(minf(z + 1.121, 0.791 - z) / 0.07, 0.001, 1.0))
			return Vector3(x * 0.13 - clampf(cos(a) * 1.4, -1.0, 1.0) * w, 0.008 + up + clampf(sin(a) * 1.4, -1.0, 1.0) * 0.013, z), Color("#dfb23a"), LACK, 0.7, func(u: float, v: float) -> Color:
				return Color("#2a3448") if sin(TAU * u) < -0.3 else (Color("#c8342a") if fposmod(v * 6.0, 1.0) < 0.35 else Color("#e6bd48")))
		_kasten(b, Vector3(x * 0.13, 0.04, -0.13), Vector3(0.09, 0.05, 0.07), Color("#2b2d33"), 0, 0.4, 0.35, 6, 12)
		_kasten(b, Vector3(x * 0.13, 0.045, 0.14), Vector3(0.08, 0.07, 0.09), Color("#2b2d33"), 0, 0.4, 0.35, 6, 12)
		_schuh(b, Vector3(x * 0.13, 0.125, 0.03), Vector3.FORWARD, 1.05, Color("#e9e7e2"), [], Color("#33353c"), 0.15, LACK, 300)
		for i in 3:
			_kasten(b, Vector3(x * 0.13, 0.13 + i * 0.05, -0.045 + i * 0.02), Vector3(0.11, 0.014, 0.05), Color("#c8342a"), 0, 0.5, 0.4, 4, 10)
		_los(b, bob)
		# Stock mit Griff, Schlaufe und Teller
		var top := Vector3(x * 0.375, 1.06, -0.32)
		var tip := Vector3(x * 0.5, 0.02, 0.18)
		b.rod(top.lerp(tip, 0.14), tip, 0.011, 0.007, Color("#b9bec8"), 0, 0.7, 7)
		b.rod(top.lerp(tip, 0.15), top, 0.018, 0.022, Color("#26262c"), LEDER, 0.2, 8)
		_ring(b, top.lerp(tip, 0.93), 0.045, 0.008, tip - top, Color("#26262c"), 0, 0.2, 12)
		b.rod(top.lerp(tip, 0.925), top.lerp(tip, 0.935), 0.04, 0.04, Color("#3a3c44"), 0, 0.2, 10))
	b.move(0)


func m_fernrohr(b: M) -> void:
	var bob := [7, Vector3(0, 0, 1.5), 6.48, 0.012, 4.5]
	var before := b.place
	b.place = before * Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.92), Vector3(-0.045, 0, 0.6))
	_mensch(b, {jacke = Color("#e0b03c"), hose = Color("#7c3448"), schuh = Color("#3667b5"), becken = Vector3(0, 0.76, 0.05), brust = Vector3(0, 1.06, -0.02), hals = Vector3(0, 1.26, -0.06), m = bob, kragen = Color("#f3ead2"), dick = 0.95,
		knie = [Vector3(-0.1, 0.42, -0.02), Vector3(0.1, 0.42, -0.06)], fuss = [Vector3(-0.11, 0.095, 0.06), Vector3(0.11, 0.095, -0.02)], saum = Color("#c4932a"),
		ellbogen = [Vector3(-0.29, 1.06, -0.17), Vector3(0.31, 1.06, -0.17)], hand = [Vector3(-0.1, 1.33, -0.4), Vector3(0.2, 1.33, -0.4)],
		arme = [{kurz = true, griff = 0.55, dir = Vector3(0.35, 0.8, -0.4), innen = Vector3(1, 0, 0), daumen = Vector3(0, 0, 1)}, {kurz = true, griff = 0.55, dir = Vector3(-0.35, 0.8, -0.4), innen = Vector3(-1, 0, 0), daumen = Vector3(0, 0, 1)}]})
	_kopf(b, Vector3(0, 1.48, -0.1), 1.12, {haut = Color("#c98a63"), iris = Color("#3a2415"), haar = Color("#2e1d14"), frisur = "lang", braue = Color("#2e1d14"), m = bob, muetze = true, offen = 0.7})
	_los(b, bob)
	# Schirmmütze, Rucksack mit Klappe und Riemen
	var cap := Color("#c93a30")
	b.place *= Transform3D(Basis.IDENTITY.scaled(Vector3(1.12, 1.15, 1.16)), Vector3(0, 1.53, -0.095))
	b.lathe([Vector2(0.145, 0), Vector2(0.15, 0.01), Vector2(0.147, 0.05), Vector2(0.12, 0.1), Vector2(0.07, 0.128), Vector2(0, 0.137)], 24, cap, STOFF, 0.0, 0.0, func(u: float, _v: float) -> Color: return cap.darkened(0.25 if fposmod(u * 6.0, 1.0) < 0.09 else 0.0))
	_perle(b, Vector3(0, 0.138, 0), 0.014, cap.darkened(0.2), STOFF, 0.0, 4, 6)
	_kasten(b, Vector3(0, 0.006, 0.165), Vector3(0.2, 0.018, 0.17), cap.darkened(0.15), STOFF, 0.0, 0.6, 6, 18, Vector3(0.12, 0, 0))
	b.place = before * Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.92), Vector3(-0.045, 0, 0.6))
	var pack := Color("#4c7a52")
	_kasten(b, Vector3(0, 1.03, 0.16), Vector3(0.27, 0.34, 0.15), pack, STOFF, 0.0, 0.45, 12, 20, Vector3(0.05, 0, 0))
	_kasten(b, Vector3(0, 1.14, 0.18), Vector3(0.28, 0.15, 0.15), pack.darkened(0.2), STOFF, 0.0, 0.45, 8, 18, Vector3(0.05, 0, 0))
	_kasten(b, Vector3(0, 0.96, 0.235), Vector3(0.18, 0.13, 0.05), pack.lightened(0.08), STOFF, 0.0, 0.4, 6, 14)
	_kasten(b, Vector3(0, 1.07, 0.262), Vector3(0.035, 0.05, 0.02), Color("#d8b255"), 0, 0.7, 0.4, 4, 8)
	_paar(func(x: float) -> void:
		_rohr(b, [Vector3(x * 0.09, 1.2, 0.12), Vector3(x * 0.115, 1.235, 0.0), Vector3(x * 0.125, 1.12, -0.13), Vector3(x * 0.14, 0.96, -0.09), Vector3(x * 0.15, 0.9, 0.1)], [0.02], Color("#6b4a2c"), LEDER, 0.1, 6, 3, 0.4, Callable(), Vector3(x, 0.2, 0)))
	b.place = before
	b.move(0)
	# Fernrohr auf Säule: Messing, Lack, Linsen
	var brass := Color("#cf9f42")
	var blue := Color("#2f5fae")
	b.lathe_at(Vector3(0, 0, -0.1), [Vector2(0, 0), Vector2(0.3, 0), Vector2(0.31, 0.02), Vector2(0.3, 0.05), Vector2(0.2, 0.075), Vector2(0.11, 0.1), Vector2(0.075, 0.16), Vector2(0.055, 0.24), Vector2(0.05, 0.6), Vector2(0.05, 1.0), Vector2(0.07, 1.06), Vector2(0.08, 1.12), Vector2(0.05, 1.18), Vector2(0, 1.18)], 24, Color("#30353f"), BLECH, 0.4)
	for y: float in [0.2, 0.62, 1.03]:
		_ring(b, Vector3(0, y, -0.1), 0.058, 0.014, Vector3.UP, brass, 0, 0.8, 18)
	for i in 6:
		_perle(b, Vector3(cos(TAU * i / 6.0) * 0.255, 0.066, -0.1 + sin(TAU * i / 6.0) * 0.255), 0.02, brass, 0, 0.7, 4, 6)
	_paar(func(x: float) -> void:
		_kasten(b, Vector3(x * 0.115, 1.3, -0.1), Vector3(0.03, 0.32, 0.09), Color("#30353f"), BLECH, 0.4, 0.4, 6, 12)
		b.rod(Vector3(x * 0.1, 1.41, -0.1), Vector3(x * 0.16, 1.41, -0.1), 0.035, 0.03, brass, 0, 0.8, 12))
	b.place = before * Transform3D(Basis.from_euler(Vector3(PI / 2.0 + 0.13, 0, 0)), Vector3(0, 1.42, -0.1))
	# Achse zeigt mit -y nach vorn
	b.lathe([Vector2(0.0, -0.33), Vector2(0.09, -0.335), Vector2(0.098, -0.37), Vector2(0.118, -0.37), Vector2(0.12, -0.33), Vector2(0.108, -0.26), Vector2(0.102, -0.24), Vector2(0.1, 0.12), Vector2(0.085, 0.16), Vector2(0.06, 0.18), Vector2(0.056, 0.27), Vector2(0.05, 0.28), Vector2(0.048, 0.36), Vector2(0.062, 0.375), Vector2(0.06, 0.4), Vector2(0.035, 0.41), Vector2(0, 0.4)], 24, blue, 0, 0.75, 0.0, func(_u: float, v: float) -> Color:
		return Color("#9fd4e8") if v < 0.12 else (brass if v < 0.3 or v > 0.72 or absf(v - 0.62) < 0.02 else blue))
	b.place = before


# --- Kloster ---

## Sitzt mit gekreuzten Beinen, Hände im Schoß. Sitzfläche bei y = 0, Höhe 1.42.
func _lotossitz(b: M, robe: Color, skin: Color, stoff: int, haut: int, glanz: float, m: Array, fein: float) -> void:
	var k := Koerper.new(stoff, glanz)
	k.grain = 0.0
	k.ball(Vector3(0, 0.17, 0.05), Vector3(0.27, 0.17, 0.22), robe, 0.08)
	k.limb([Vector3(0, 0.2, 0.05), Vector3(0, 0.5, 0.03), Vector3(0, 0.76, 0.0)], [0.21, 0.185, 0.18], robe, 0.08)
	k.ball(Vector3(0, 0.74, -0.01), Vector3(0.235, 0.2, 0.155), robe, 0.08)
	k.ball(Vector3(0, 0.1, -0.24), Vector3(0.3, 0.075, 0.2), robe, 0.08)
	_paar(func(x: float) -> void:
		k.limb([Vector3(x * 0.15, 0.17, 0.02), Vector3(x * 0.5, 0.14, -0.15), Vector3(x * 0.3, 0.1, -0.36), Vector3(x * 0.02, 0.09, -0.4)], [0.16, 0.13, 0.1, 0.07], robe, 0.05)
		k.ball(Vector3(x * 0.2, 0.86, 0.0), Vector3(0.11, 0.09, 0.1), robe if x < 0.0 else skin, 0.05))
	k.limb([Vector3(0, 0.85, 0), Vector3(0, 1.0, -0.01)], [0.1, 0.075], skin, 0.05, 2)
	# Ärmel links weit und offen
	k.limb([Vector3(-0.25, 0.86, 0), Vector3(-0.42, 0.56, 0.0), Vector3(-0.24, 0.33, -0.24)], [0.105, 0.105, 0.115], robe, 0.03)
	var n := FastNoiseLite.new()
	n.seed = 4
	n.frequency = 3.0
	k.relief = func(p: Vector3, _n: Vector3) -> float:
		if p.x > 0.09 + (0.85 - p.y) * 0.35 and p.y > 0.55:
			return 0.0
		var from := Vector3(-0.24, 0.98, 0.0) if p.y > 0.32 else Vector3(0, 0.45, 0.1)
		var d := p.distance_to(from)
		return (pow(0.5 + 0.5 * sin(d * 52.0 + n.get_noise_3dv(p) * 5.0), 2.0) - 0.4) * 0.027 * smoothstep(0.08, 0.2, d)
	k.tint = func(p: Vector3, _n: Vector3, c: Color) -> Color:
		return skin if p.y > 0.58 and p.x > 0.05 + (0.92 - p.y) * 0.42 else c
	_haut(b, k, m, 0.0175, roundi(2300 * fein))
	var arm := Koerper.new(haut, glanz)
	arm.limb([Vector3(0.22, 0.86, 0), Vector3(0.4, 0.56, 0.0), Vector3(0.17, 0.32, -0.26)], [0.082, 0.066, 0.045], skin, 0.03)
	_haut(b, arm, m, 0.016, roundi(380 * fein))
	var fist := Koerper.new(haut, glanz)
	fist.limb([Vector3(-0.27, 0.34, -0.22), Vector3(-0.17, 0.3, -0.29)], [0.06, 0.045], skin, 0.02, 2)
	_haut(b, fist, m, 0.014, 160)
	_hand(b, Vector3(-0.14, 0.285, -0.31), Vector3(1, -0.05, -0.12), Vector3.UP, Vector3(0, 0.3, 1), 1.4, skin, 0.16, m, 0.06, haut, roundi(320 * fein))
	_hand(b, Vector3(0.14, 0.33, -0.3), Vector3(-1, -0.05, -0.12), Vector3.UP, Vector3(0, 0.3, 1), 1.4, skin, 0.16, m, 0.06, haut, roundi(320 * fein))
	# Fuß schaut unter dem Gewand hervor
	var foot := Koerper.new(haut, glanz)
	foot.limb([Vector3(-0.1, 0.17, -0.37), Vector3(-0.2, 0.21, -0.36), Vector3(-0.31, 0.215, -0.31)], [0.045, 0.05, 0.048], skin, 0.03, 3)
	for i in 5:
		foot.ball(Vector3(-0.355 + absf(i - 1.0) * 0.006, 0.225 + 0.0 * i, -0.345 + i * 0.022), Vector3.ONE * (0.018 - i * 0.0015), skin, 0.008)
	_haut(b, foot, m, 0.012, 260)
	_los(b, m)
	_rohr(b, [Vector3(-0.2, 0.78, 0.15), Vector3(-0.21, 0.93, 0.07), Vector3(-0.15, 0.95, -0.09), Vector3(-0.02, 0.83, -0.18), Vector3(0.14, 0.62, -0.205), Vector3(0.23, 0.42, -0.17), Vector3(0.25, 0.3, -0.02)], [0.03, 0.05, 0.05, 0.05, 0.045, 0.04, 0.03], robe.darkened(0.18), stoff, glanz, 8, 4, 0.32, Callable(), Vector3(0.6, 0.6, 0))
	b.move(0)


func m_moench(b: M) -> void:
	var bob := [7, Vector3(0, 0.8, 0), 1.1, 0.16, 0.0]
	var skin := Color("#cf8a5c")
	var red := Color("#a5282c")
	# Kissen mit Naht, Steppung und Quasten
	b.lathe([Vector2(0, 0), Vector2(0.6, 0.0), Vector2(0.665, 0.035), Vector2(0.685, 0.08), Vector2(0.665, 0.125), Vector2(0.5, 0.165), Vector2(0.25, 0.15), Vector2(0, 0.12)], 40, red, STOFF, 0.0, 0.0, func(u: float, v: float) -> Color:
		return Color("#d8a63c") if absf(v - 0.47) < 0.06 else red.darkened(0.28 * pow(absf(cos(u * PI * 12.0)), 6.0)))
	for i in 4:
		var a := TAU * (i + 0.5) / 4.0
		var way := Vector3(cos(a), 0, sin(a))
		_perle(b, way * 0.665 + Vector3(0, 0.08, 0), 0.03, Color("#d8a63c"), STOFF, 0.0, 4, 6)
	var before := b.place
	b.place = before * Transform3D(Basis.IDENTITY, Vector3(0, 0.7, 0))
	_lotossitz(b, Color("#dd7f22"), skin, STOFF, HAUT, 0.0, bob, 1.0)
	_kopf(b, Vector3(0, 1.2, -0.035), 1.5, {haut = skin, zu = 0.6, braue = Color("#6d5442"), ohr = 1.25, m = bob, turn = Vector3(-0.08, 0, 0), ziel = 1200})
	_los(b, bob)
	# Gebetskette
	for i in 22:
		var a := TAU * i / 22.0
		var down := 0.5 - 0.5 * cos(a)
		_perle(b, Vector3(sin(a) * (0.115 + 0.045 * down), 0.985 - down * 0.33, 0.065 - 0.285 * pow(down, 0.55)), 0.024 if i != 11 else 0.034, Color("#5a2a1a") if i != 11 else Color("#d8a63c"), HOLZ, 0.5, 4, 6)
	b.place = before
	b.move(0)
	# Schale auf Ständer, Tee, Dampf
	var brass := Color("#c79b3d")
	b.lathe_at(Vector3(0.9, 0, -0.2), [Vector2(0, 0), Vector2(0.13, 0), Vector2(0.135, 0.02), Vector2(0.06, 0.045), Vector2(0.035, 0.1), Vector2(0.035, 0.2), Vector2(0.06, 0.25), Vector2(0.13, 0.28), Vector2(0.18, 0.35), Vector2(0.2, 0.43), Vector2(0.19, 0.44), Vector2(0.175, 0.415), Vector2(0, 0.405)], 24, brass, LACK, 0.7)
	b.lathe_at(Vector3(0.9, 0.4, -0.2), [Vector2(0.176, 0.0), Vector2(0.17, 0.012), Vector2(0, 0.012)], 20, Color("#6b3f1c"), LACK, 0.9)
	_ring(b, Vector3(0.9, 0.3, -0.2), 0.152, 0.01, Vector3.UP, Color("#7d3a2a"), LACK, 0.6, 20)
	for i in 5:
		b.move(11, Vector3(0.9 + 0.02 * sin(i * 2.4), 0.5, -0.19), 0.7, 1.4, i * 1.257)
		b.blob(Vector3(0.9 + 0.02 * sin(i * 2.4), 0.5, -0.19), Vector3.ONE * 0.075, Color("#e9edf2"), SCHNEE, 0.0, 0.0, 0, 0.5)
	b.move(0)


func m_goldbuddha(b: M) -> void:
	var gold := Color("#c98708")
	b.lathe([Vector2(0, -0.15), Vector2(2.55, -0.15), Vector2(2.58, 0.05), Vector2(2.42, 0.2), Vector2(2.3, 0.28), Vector2(2.34, 0.6), Vector2(2.44, 0.7), Vector2(2.4, 0.86), Vector2(2.0, 0.92), Vector2(0, 0.95)], 44, Color("#9b98a0"), FELS, 0.0, 0.025)
	var petals := b.points.size()
	for part: Array in [[12, 1.72, 0.92, 0.95, 0.0, 0.45], [10, 1.36, 1.1, 0.95, 0.5, 0.43]]:
		for i in int(part[0]):
			var a: float = TAU * (i + part[4]) / part[0]
			var out_ := Vector3(cos(a), 0, sin(a))
			var side := Vector3(-sin(a), 0, cos(a))
			var at: Vector3 = out_ * part[1] + Vector3.UP * part[2]
			_rohr(b, [at - out_ * 0.4, at + out_ * 0.18 + Vector3.UP * 0.02, at + out_ * 0.5 + Vector3.UP * part[3] * 0.32, at + out_ * 0.58 + Vector3.UP * part[3] * 0.68], [0.2, part[5], part[5] * 0.85, 0.02], Color("#c65a93"), GLATT, 0.1, 7, 2, 0.24,
				func(u: float, v: float) -> Color: return Color("#a63a78").lerp(Color("#f6cfdf"), smoothstep(0.25, 1.0, v)).darkened(0.18 * absf(cos(TAU * u))), side)
	_nur_nah(b, petals)
	_nur_fern(b, func(g: M) -> void:
		# Blütenkranz als Zackenband, außen und innen
		for way: float in [1.0, -1.0]:
			g.grid(1, 24, func(u: float, v: float) -> Vector3:
				var a := TAU * u * way
				var tip := roundi(u * 24.0) % 2 == 0
				var rad := lerpf(1.6, 2.3 if tip else 2.0, v)
				return Vector3(cos(a) * rad, lerpf(0.92, 1.56 if tip else 1.08, v), sin(a) * rad), Color("#c65a93"), GLATT, 0.1, func(_u: float, v: float) -> Color: return Color("#a63a78").lerp(Color("#eab4cc"), v)))
	b.lathe_at(Vector3(0, 0.9, 0), [Vector2(0, 0), Vector2(1.55, 0), Vector2(1.72, 0.3), Vector2(1.7, 0.6), Vector2(1.6, 0.68), Vector2(0, 0.7)], 32, Color("#a86c10"), LACK, 0.5)
	var before := b.place
	b.place = before * Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 3.3), Vector3(0, 1.56, 0.12))
	_lotossitz(b, gold, gold.lightened(0.06), LACK, LACK, 0.7, [], 1.15)
	_kopf(b, Vector3(0, 1.19, -0.035), 1.36, {haut = gold.lightened(0.06), stoff = LACK, glanz = 0.7, wange = 0.0, zu = 0.6, ohr = 1.75, braue = gold.darkened(0.35), lippe = gold.darkened(0.12), ziel = 1500})
	# Lockenhaar mit Scheitelhöcker, Stirnpunkt
	var k := Koerper.new(LACK, 0.55)
	var curl := gold.darkened(0.18)
	k.ball(Vector3(0, 1.245, 0.0), Vector3(0.178, 0.168, 0.182), curl, 0.03)
	k.ball(Vector3(0, 1.42, 0.01), Vector3(0.082, 0.075, 0.082), curl, 0.04)
	k.cut(Vector3(0, 1.13, -0.16), Vector3(0.155, 0.16, 0.125), curl, 0.015)
	k.cut(Vector3(0, 1.03, 0.0), Vector3(0.25, 0.13, 0.12), curl, 0.02)
	k.relief = func(p: Vector3, _n: Vector3) -> float:
		var q := p - Vector3(0, 1.25, 0)
		return 0.008 * sin(atan2(q.x, q.z) * 18.0) * sin(q.y * 95.0)
	_haut(b, k, [], 0.012, 1300)
	_perle(b, Vector3(0, 1.262, -0.192), 0.013, Color("#b3262a"), 15, 0.9, 5, 8)
	b.place = before
	# Strahlenkranz: Ring mit Zacken und innerem Reif
	_ring(b, Vector3(0, 5.33, 0.98), 1.66, 0.075, Vector3.BACK, gold, LACK, 0.7, 36)
	_ring(b, Vector3(0, 5.33, 0.98), 1.42, 0.03, Vector3.BACK, gold.lightened(0.1), LACK, 0.8, 32)
	for i in 24:
		var a := TAU * i / 24.0
		var way := Vector3(cos(a), sin(a), 0)
		_perle(b, Vector3(0, 5.33, 0.98) + way * 1.54, 0.055, gold.lightened(0.15), LACK, 0.8, 4, 6)
	b.rod(Vector3(0, 3.2, 0.85), Vector3(0, 3.98, 0.98), 0.1, 0.07, gold, LACK, 0.6, 10)
	b.rod(Vector3(0, 6.66, 0.98), Vector3(0, 6.99, 0.98), 0.06, 0.03, gold, LACK, 0.6, 8)


## Alle Ecken ab start wandern als Welle: Versatz wächst mit z.
func _welle(b: M, start: int, m: Array, je_meter: float) -> void:
	b._moving = true
	for i in range(start, b.points.size()):
		var a := [m[1].x, m[1].y, m[1].z, float(m[0])]
		var c := [m[2], m[3], m[4] + je_meter * b.points[i].z, 0.0]
		for k in 4:
			b._moves_a[i * 4 + k] = a[k]
			b._moves_b[i * 4 + k] = c[k]


func m_drachenflieger(b: M) -> void:
	var red := Color("#cf2f2a")
	var gold := Color("#f0b93a")
	var green := Color("#2f9a72")
	var line := func(z: float) -> Vector3:
		return Vector3(sin(z * 0.62) * 0.35 * smoothstep(-0.5, 2.0, z), 0.34 * sin(z * 0.55 + 0.4) * smoothstep(-0.8, 1.5, z), z)
	# Leib aus Papier über Reifen: zwischen den Reifen eingefallen
	var rings := 22
	b.grid(rings * 3, 14, func(u: float, v: float) -> Vector3:
		var z := lerpf(-0.75, 11.2, v)
		var bow := absf(sin(v * rings * PI))
		var r := lerpf(0.44, 0.1, pow(v, 1.5)) * (1.0 - 0.13 * bow)
		var mid: Vector3 = line.call(z)
		var a := TAU * u
		return mid + Vector3(-cos(a) * r, sin(a) * r * 0.92, 0), red, GLATT, 0.15, func(u: float, v: float) -> Color:
			var belly := smoothstep(-0.55, -0.75, sin(TAU * u))
			var tone := red if int(v * rings) % 2 == 0 else gold
			var row := v * rings
			var scale := 0.22 * smoothstep(0.55, 0.95, fposmod(row * 1.0 + 0.35 * absf(sin(u * TAU * 3.5)), 1.0))
			return tone.darkened(scale).lerp(Color("#f6e2b0"), belly * 0.8))
	# Rückenkamm, Seitenflossen, Schwanzquaste
	for i in 17:
		var z := 0.0 + i * 0.64
		var at: Vector3 = line.call(z)
		var r := lerpf(0.42, 0.1, pow((z + 0.75) / 11.95, 1.5))
		var high := 0.5 * (1.0 - z / 13.0)
		_rohr(b, [at + Vector3(0, r * 0.7, -0.1), at + Vector3(0, r * 0.95 + high * 0.55, 0.12), at + Vector3(0, r + high * 0.9, 0.5)], [0.17, 0.12, 0.008], green, GLATT, 0.1, 6, 2, 0.16, func(_u: float, v: float) -> Color: return green.lerp(gold, v * v), Vector3(0, 0.2, 1))
	for z: float in [1.0, 4.4, 7.6]:
		_paar(func(x: float) -> void:
			var at: Vector3 = line.call(z)
			var size := 1.0 - z * 0.06
			for f in 3:
				_rohr(b, [at + Vector3(x * 0.25 * size, -0.05, f * 0.1), at + Vector3(x * (0.75 - f * 0.1) * size, 0.12 - f * 0.05, 0.25 + f * 0.24), at + Vector3(x * (1.3 - f * 0.22) * size, 0.02 - f * 0.06, 0.55 + f * 0.36)], [0.07, 0.13 * size, 0.008], gold, GLATT, 0.1, 6, 3, 0.14, func(_u: float, v: float) -> Color: return red.lerp(gold, smoothstep(0.1, 0.8, v)), Vector3(0, 0, 1)))
	for i in 7:
		var a := TAU * i / 7.0
		_rohr(b, [line.call(11.1), line.call(11.45) + Vector3(cos(a), sin(a), 0) * 0.16, line.call(11.85) + Vector3(cos(a) * 0.3, sin(a) * 0.26, -0.05 * (i % 3))], [0.05, 0.05, 0.006], gold if i % 2 else red, STOFF, 0.0, 5, 2, 0.4)
	# Kopf: Maul offen, Nüstern, Wülste
	var k := Koerper.new(GLATT, 0.25)
	k.ball(Vector3(0, 0.12, -0.75), Vector3(0.42, 0.4, 0.44), red, 0.1)
	k.limb([Vector3(0, 0.1, -1.0), Vector3(0, 0.08, -1.35), Vector3(0, 0.14, -1.66)], [0.33, 0.25, 0.23], red, 0.1)
	k.limb([Vector3(0, -0.18, -0.85), Vector3(0, -0.3, -1.2), Vector3(0, -0.27, -1.5)], [0.24, 0.16, 0.13], red.darkened(0.12), 0.08)
	k.cut(Vector3(0, -0.12, -1.45), Vector3(0.3, 0.085, 0.45), Color("#5a1015"), 0.04, Vector3(-0.1, 0, 0))
	_paar(func(x: float) -> void:
		k.ball(Vector3(x * 0.13, 0.28, -1.7), Vector3(0.12, 0.1, 0.13), gold, 0.06)
		k.cut(Vector3(x * 0.15, 0.27, -1.81), Vector3(0.045, 0.04, 0.05), Color("#5a1015"), 0.02)
		k.ball(Vector3(x * 0.25, 0.4, -1.0), Vector3(0.15, 0.1, 0.2), gold, 0.07, Vector3(0.2, x * 0.3, x * -0.4))
		k.ball(Vector3(x * 0.34, -0.02, -0.85), Vector3(0.14, 0.17, 0.2), gold, 0.08)
		k.limb([Vector3(x * 0.33, 0.25, -0.62), Vector3(x * 0.6, 0.38, -0.4), Vector3(x * 0.78, 0.36, -0.15)], [0.09, 0.12, 0.02], green, 0.05))
	k.relief = func(p: Vector3, _n: Vector3) -> float:
		return 0.012 * sin(p.z * 34.0) * smoothstep(-0.05, 0.2, p.y) if p.z < -1.05 else 0.0
	_haut(b, k, [], 0.036, 2300)
	_paar(func(x: float) -> void:
		_blick(b, Vector3(x * 0.27, 0.33, -1.13), 0.125, Vector3(x * 0.75, 0.12, -1), Color("#d98a1c"), gold.darkened(0.15), 0.2)
		_rohr(b, [Vector3(x * 0.17, 0.42, -0.72), Vector3(x * 0.27, 0.82, -0.5), Vector3(x * 0.24, 1.1, -0.1), Vector3(x * 0.38, 1.36, 0.1)], [0.08, 0.065, 0.045, 0.01], Color("#efdca6"), HOLZ, 0.4, 8, 3)
		_rohr(b, [Vector3(x * 0.255, 0.86, -0.45), Vector3(x * 0.42, 1.02, -0.36), Vector3(x * 0.5, 1.2, -0.38)], [0.04, 0.03, 0.006], Color("#efdca6"), HOLZ, 0.4, 6, 2)
		# Barteln
		_rohr(b, [Vector3(x * 0.2, 0.2, -1.74), Vector3(x * 0.55, 0.42, -1.88), Vector3(x * 0.95, 0.2, -1.6), Vector3(x * 1.36, 0.36, -1.3)], [0.032, 0.026, 0.018, 0.005], gold, STOFF, 0.2, 6, 4)
		for i in 5:
			b.spike(Vector3(x * (0.19 - i * 0.004), -0.09, -1.68 + i * 0.13), Vector3(x * (0.19 - i * 0.004), -0.2 - (0.06 if i == 0 else 0.0), -1.69 + i * 0.13), 0.032, Color("#fbf4e2"), LACK, 0.6, 4)
			b.spike(Vector3(x * (0.12 + i * 0.012), -0.22, -1.56 + i * 0.13), Vector3(x * (0.12 + i * 0.012), -0.11, -1.57 + i * 0.13), 0.026, Color("#fbf4e2"), LACK, 0.6, 4))
	_rohr(b, [Vector3(0, -0.2, -1.1), Vector3(0, -0.17, -1.45), Vector3(0, -0.2, -1.78), Vector3(0, -0.14, -1.9)], [0.09, 0.09, 0.06, 0.01], Color("#e0647a"), HAUT, 0.4, 8, 3, 0.35, Callable(), Vector3.RIGHT)
	_bueschel(b, Vector3(0, -0.36, -1.42), Vector3(0, -0.45, 0.6), 12, 0.27, 0.035, 0.16, Color("#f3e7cc"), 3, STOFF, 0.1)
	# Mähne
	for i in 15:
		var a := lerpf(-0.35, PI + 0.35, i / 14.0)
		var out_ := Vector3(cos(a), sin(a), 0)
		_rohr(b, [Vector3(0, 0.1, -0.62) + out_ * 0.33, Vector3(0, 0.1, -0.32) + out_ * 0.62, Vector3(0, 0.1, 0.1 + 0.12 * (i % 2)) + out_ * 0.74], [0.09, 0.085, 0.008], [green, gold, Color("#f3e7cc")][i % 3], STOFF, 0.0, 6, 2, 0.4, Callable(), Vector3(-out_.y, out_.x, 0))
	_welle(b, 0, [7, Vector3.ZERO, 1.8, 0.6, 0.0], -0.55)


# --- Winter ---

func _schneemann(b: M, hat: Color, band: Color, scarf: Color, buttons: Color, holly: bool) -> void:
	var snow := Color("#f3f6fb")
	var n := FastNoiseLite.new()
	n.seed = 8
	n.frequency = 3.2
	var k := Koerper.new(SCHNEE)
	k.ball(Vector3(0, 0.52, 0), Vector3(0.61, 0.56, 0.6), snow, 0.06)
	k.ball(Vector3(0, 1.24, 0), Vector3(0.44, 0.4, 0.43), snow, 0.07)
	k.ball(Vector3(0, 1.8, -0.01), Vector3(0.31, 0.3, 0.31), snow, 0.05)
	# Anhaftender Schnee, Mulden vom Rollen, Schneefuß
	for i in 9:
		var a := i * 2.4
		k.ball(Vector3(cos(a) * 0.4, 0.07, sin(a) * 0.4), Vector3(0.24, 0.1, 0.22), snow, 0.14)
	for i in 5:
		k.ball(Vector3(cos(i * 2.1) * 0.4, 0.93 + 0.03 * sin(i), sin(i * 2.1) * 0.38), Vector3(0.12, 0.06, 0.1), snow, 0.06)
	_paar(func(x: float) -> void:
		k.ball(Vector3(x * 0.16, 1.73, -0.23), Vector3(0.08, 0.07, 0.07), snow.lerp(Color("#f0b7ae"), 0.25), 0.06)
		k.cut(Vector3(x * 0.11, 1.87, -0.31), Vector3(0.055, 0.055, 0.05), Color("#c9d6e8"), 0.03)
		k.ball(Vector3(x * 0.41, 1.31, 0.0), Vector3(0.09, 0.08, 0.08), snow, 0.05))
	k.relief = func(p: Vector3, _n: Vector3) -> float:
		return n.get_noise_3dv(p) * 0.03 + n.get_noise_3dv(p * 3.1) * 0.011 - maxf(0.0, -0.03 - p.y)
	k.tint = func(p: Vector3, nn: Vector3, c: Color) -> Color:
		return c.lerp(Color("#bcd0ea"), 0.35 * clampf(-nn.y, 0.0, 1.0) + 0.12 * clampf(-n.get_noise_3dv(p) * 2.0, 0.0, 1.0))
	_haut(b, k, [], 0.036, 2600)
	var coal := Color("#1d1c20")
	_nur_fern(b, func(g: M) -> void:
		_stock(g, Vector3(0, 1.79, -0.27), Vector3(0, 1.765, -0.64), 0.06, Color("#e8782a"), HOLZ, 0.0, 0.1)
		for at: Vector3 in [Vector3(-0.11, 1.87, -0.3), Vector3(0.11, 1.87, -0.3), Vector3(0, 1.38, -0.4), Vector3(0, 1.2, -0.44), Vector3(0, 0.72, -0.58)]:
			_perle(g, at, 0.05, coal if at.y > 1.5 else buttons, 0, 0.3, 2, 5))
	_paar(func(x: float) -> void:
		b.blob(Vector3(x * 0.11, 1.87, -0.3), Vector3(0.045, 0.05, 0.035), coal, FELS, 0.5, 0.25, 3, 0.5)
		_perle(b, Vector3(x * 0.11 + 0.012, 1.885, -0.334), 0.009, Color.WHITE, 0, -1.0, 3, 5)
		_rohr(b, [Vector3(x * 0.05, 1.975, -0.3), Vector3(x * 0.12, 1.99, -0.285), Vector3(x * 0.18, 1.945, -0.255)], [0.012, 0.014, 0.008], Color("#4a3424"), HOLZ, 0.0, 5, 2))
	for i in 7:
		var a := (i - 3) / 3.0
		b.blob(Vector3(a * 0.15, 1.685 + a * a * 0.05, -0.318 + a * a * 0.035), Vector3.ONE * 0.023, coal, FELS, 0.4, 0.3, i, 0.32)
	# Möhre mit Rillen
	_rohr(b, [Vector3(0, 1.79, -0.27), Vector3(0.0, 1.785, -0.4), Vector3(0.015, 1.77, -0.52), Vector3(0.0, 1.765, -0.645)], [0.055, 0.045, 0.03, 0.006], Color("#e8782a"), HOLZ, 0.15, 9, 4, 1.0, func(_u: float, v: float) -> Color: return Color("#ec7f2c").darkened(0.22 if int(v * 12.0) % 3 == 0 else 0.0))
	for i in 3:
		var y: float = [1.38, 1.2, 0.72][i]
		var z: float = [-0.395, -0.435, -0.575][i]
		b.rod(Vector3(0, y, z + 0.03), Vector3(0, y, z - 0.02), 0.045, 0.04, buttons, 0, 0.5, 12)
	# Zweige mit Fäustlingen
	_paar(func(x: float) -> void:
		var arm := [6, Vector3(x * 0.38, 1.3, 0), 3.0, 0.24 if x > 0.0 else 0.08, x]
		_los(b, arm)
		var wood := Color("#5b3f28")
		var start := b.points.size()
		_rohr(b, [Vector3(x * 0.34, 1.28, 0), Vector3(x * 0.58, 1.4, -0.03), Vector3(x * 0.74, 1.56, 0.0), Vector3(x * 0.92, 1.72, -0.02)], [0.032, 0.028, 0.024, 0.02], wood, HOLZ, 0.0, 6, 3)
		_rohr(b, [Vector3(x * 0.62, 1.43, -0.02), Vector3(x * 0.78, 1.42, -0.08), Vector3(x * 0.88, 1.46, -0.12)], [0.018, 0.013, 0.004], wood, HOLZ, 0.0, 5, 2)
		_rohr(b, [Vector3(x * 0.7, 1.52, 0.0), Vector3(x * 0.7, 1.65, 0.07), Vector3(x * 0.76, 1.74, 0.09)], [0.016, 0.011, 0.004], wood, HOLZ, 0.0, 5, 2)
		_nur_nah(b, start)
		_nur_fern(b, func(g: M) -> void:
			_los(g, arm)
			_stock(g, Vector3(x * 0.34, 1.28, 0), Vector3(x * 0.66, 1.46, -0.02), 0.034, wood, HOLZ)
			_stock(g, Vector3(x * 0.64, 1.44, -0.02), Vector3(x * 0.92, 1.73, -0.02), 0.028, wood, HOLZ)
			g.move(0))
		start = b.points.size()
		var mitten := Koerper.new(STRICK)
		mitten.limb([Vector3(x * 0.88, 1.68, -0.02), Vector3(x * 0.92, 1.74, -0.02)], [0.05, 0.052], Color("#f3efe6"), 0.01, 1)
		mitten.limb([Vector3(x * 0.92, 1.75, -0.02), Vector3(x * 0.985, 1.87, -0.02)], [0.05, 0.062], scarf, 0.02, 2)
		mitten.limb([Vector3(x * 0.93, 1.77, -0.02), Vector3(x * 0.87, 1.85, -0.03)], [0.03, 0.026], scarf, 0.02, 2)
		_haut(b, mitten, arm, 0.017, 260)
		_wichtig(b, start, 4.0))
	b.move(0)
	# Schal: umlaufend, zwei Enden mit Fransen
	var knit := func(u: float, v: float) -> Color:
		return (Color("#f1ece0") if fposmod(u * 9.0, 1.0) < 0.22 else scarf).darkened(0.12 * absf(sin(v * TAU * 3.0)))
	_ring(b, Vector3(0, 1.545, 0.0), 0.285, 0.075, Vector3(0.05, 1, 0.12), scarf, STRICK, 0.0, 30, Vector3(1, 1.0, 1), knit)
	_ring(b, Vector3(0, 1.6, 0.0), 0.255, 0.055, Vector3(-0.1, 1, 0.05), scarf, STRICK, 0.0, 26, Vector3.ONE, knit)
	for part: Array in [[Vector3(0.12, 1.56, -0.3), Vector3(0.22, 1.36, -0.43), Vector3(0.25, 1.1, -0.45)], [Vector3(0.2, 1.55, -0.26), Vector3(0.33, 1.4, -0.33), Vector3(0.4, 1.2, -0.31)]]:
		_rohr(b, part, [0.075, 0.08, 0.085], scarf, STRICK, 0.0, 10, 5, 0.28, func(_u: float, v: float) -> Color: return Color("#f1ece0") if v > 0.55 and v < 0.75 else scarf, Vector3(1, 0, 0.5))
		for i in 6:
			var root: Vector3 = part[2] + Vector3(0.065 * (i - 2.5) / 2.5, 0.01, 0.032 * (i - 2.5) / 2.5)
			_rohr(b, [root, root + Vector3(0.006 * sin(i * 2.0), -0.07, -0.004)], [0.012, 0.007], scarf.lightened(0.1), STRICK, 0.0, 4, 1)
	_ring(b, Vector3(0.16, 1.545, -0.28), 0.05, 0.045, Vector3(0.4, 0.3, 1), scarf.darkened(0.08), STRICK, 0.0, 12)
	# Zylinder
	var before := b.place
	b.place = before * Transform3D(Basis.from_euler(Vector3(0.05, 0, -0.1)), Vector3(0.02, 2.03, 0.0))
	b.lathe([Vector2(0.0, -0.01), Vector2(0.36, 0.0), Vector2(0.385, 0.03), Vector2(0.37, 0.045), Vector2(0.24, 0.025), Vector2(0.222, 0.06), Vector2(0.215, 0.2), Vector2(0.235, 0.38), Vector2(0.245, 0.41), Vector2(0.225, 0.425), Vector2(0, 0.415)], 30, hat, STOFF, 0.15)
	b.lathe([Vector2(0.224, 0.035), Vector2(0.232, 0.045), Vector2(0.228, 0.115), Vector2(0.217, 0.12)], 28, band, STOFF, 0.35)
	if holly:   # Stechpalme mit Beeren
		for i in 3:
			var a := -0.5 + i * 0.6
			var out_ := Vector3(sin(a), 0.0, -cos(a))
			_rohr(b, [out_ * 0.232 + Vector3(0, 0.07, 0), out_ * 0.27 + Vector3((i - 1) * 0.06, 0.14, 0), out_ * 0.25 + Vector3((i - 1) * 0.12, 0.22, 0)], [0.012, 0.05, 0.004], Color("#2c7a3c"), GLATT, 0.4, 6, 3, 0.2, Callable(), Vector3(cos(a), 0, sin(a)))
			_perle(b, out_ * 0.25 + Vector3(0, 0.075 + 0.02 * (i % 2), 0), 0.026, Color("#d42a2a"), 0, 0.8)
	else:
		_kasten(b, Vector3(0, 0.078, -0.228), Vector3(0.09, 0.08, 0.025), Color("#d8b04a"), 0, 0.8, 0.4, 6, 12)
		_kasten(b, Vector3(0, 0.078, -0.236), Vector3(0.055, 0.045, 0.022), band.darkened(0.3), STOFF, 0.0, 0.4, 5, 10)
	# Schneehaube auf der Krempe
	b.blob(Vector3(-0.22, 0.045, 0.14), Vector3(0.11, 0.035, 0.1), snow, SCHNEE, 0.0, 0.2, 2, 0.6)
	b.place = before


func m_schneemann(b: M) -> void:
	_schneemann(b, Color("#25252c"), Color("#b92c2c"), Color("#c93434"), Color("#1d1c20"), false)


func m_schneemann2(b: M) -> void:
	_schneemann(b, Color("#b82d2f"), Color("#2c7a3c"), Color("#2f8a48"), Color("#c93434"), true)


func m_lebkuchenmann(b: M) -> void:
	var dough := Color("#a9662f")
	var sway := [6, Vector3.ZERO, 2.6, 0.12, 0.0]
	var n := FastNoiseLite.new()
	n.frequency = 5.0
	var k := Koerper.new(4, 0.12)
	k.ball(Vector3(0, 1.72, 0), Vector3(0.44, 0.44, 0.125), dough, 0.09)
	k.limb([Vector3(0, 1.4, 0), Vector3(0, 0.9, 0)], [0.13, 0.13], dough, 0.1, 2)
	k.ball(Vector3(0, 1.02, 0), Vector3(0.39, 0.47, 0.135), dough, 0.1)
	_paar(func(x: float) -> void:
		k.ball(Vector3(x * 0.27, 0.42, 0), Vector3(0.215, 0.43, 0.13), dough, 0.09, Vector3(0, 0, x * 0.22)))
	k.ball(Vector3(-0.56, 1.06, 0), Vector3(0.38, 0.185, 0.12), dough, 0.1, Vector3(0, 0, 0.38))
	k.ball(Vector3(0.58, 1.36, 0), Vector3(0.4, 0.185, 0.12), dough, 0.1, Vector3(0, 0, 0.62))
	k.relief = func(p: Vector3, _n: Vector3) -> float:
		return n.get_noise_3dv(p) * 0.014 + n.get_noise_3dv(p * 3.5) * 0.007 - maxf(0.0, 0.004 - p.y)
	k.tint = func(p: Vector3, nn: Vector3, c: Color) -> Color:
		# Rand dunkler gebacken
		return c.lightened(0.1 * absf(nn.z)).lerp(Color("#6e3a18"), 0.6 * smoothstep(0.75, 0.1, absf(nn.z))).darkened(0.12 * maxf(0.0, n.get_noise_3dv(p * 2.0) * 2.0))
	_haut(b, k, sway, 0.03, 2300)
	_los(b, sway)
	var ice := Color("#fbf6ee")
	var icing := func(way: Array, r: float) -> void:
		_rohr(b, way, [r * 0.6, r, r * 0.6], ice, SCHNEE, 0.35, 6, 4)
	# Zuckerguss: Wellenlinien an Armen und Beinen, Haarlocke, Mund
	for part: Array in [[Vector3(-0.27, 0.3, 0), Vector3(-0.17, 0.045, 0)], [Vector3(0.27, 0.3, 0), Vector3(0.17, -0.045, 0)], [Vector3(-0.72, 1.0, 0), Vector3(-0.06, 0.15, 0)], [Vector3(0.74, 1.47, 0), Vector3(0.1, -0.135, 0)]]:
		for side: float in [-1.0, 1.0]:
			var way: Array = []
			for i in 7:
				var t := (i - 3) / 3.0
				var along := Vector3(part[1].y, -part[1].x, 0).normalized()
				way.append(part[0] + part[1] * t * 0.92 + along * (0.035 if i % 2 else -0.035) + Vector3(0, 0, side * (0.128 - 0.055 * t * t)))
			icing.call(way, 0.021)
	icing.call([Vector3(-0.2, 1.62, -0.115), Vector3(-0.11, 1.53, -0.125), Vector3(0, 1.5, -0.128), Vector3(0.11, 1.53, -0.125), Vector3(0.2, 1.62, -0.115)], 0.022)
	icing.call([Vector3(-0.22, 1.97, -0.09), Vector3(-0.12, 2.05, -0.075), Vector3(-0.02, 1.98, -0.1), Vector3(0.08, 2.06, -0.07), Vector3(0.2, 1.98, -0.09)], 0.022)
	_paar(func(x: float) -> void:
		_perle(b, Vector3(x * 0.15, 1.78, -0.118), 0.075, ice, SCHNEE, 0.4, 5, 12, Vector3(1, 1.15, 0.45))
		_perle(b, Vector3(x * 0.145, 1.775, -0.14), 0.04, Color("#2a1712"), 0, 0.9, 5, 10, Vector3(1, 1.1, 0.6))
		_perle(b, Vector3(x * 0.145 + 0.014, 1.795, -0.163), 0.011, Color.WHITE, 0, -1.0, 3, 5)
		_perle(b, Vector3(x * 0.27, 1.63, -0.1), 0.055, Color("#e98a8f"), SCHNEE, 0.2, 4, 10, Vector3(1, 0.8, 0.4))
		icing.call([Vector3(x * 0.08, 1.9, -0.11), Vector3(x * 0.15, 1.935, -0.105), Vector3(x * 0.22, 1.9, -0.098)], 0.014)
		# Fliege aus Zuckerguss
		_rohr(b, [Vector3(0, 1.36, -0.13), Vector3(x * 0.1, 1.37, -0.15), Vector3(x * 0.19, 1.37, -0.135)], [0.03, 0.075, 0.06], Color("#cf3037"), LACK, 0.5, 9, 3, 0.4, Callable(), Vector3.UP))
	_perle(b, Vector3(0, 1.36, -0.155), 0.04, Color("#b52228"), 0, 0.5, 5, 9)
	for i in 3:
		_perle(b, Vector3(0, 1.17 - i * 0.2, -0.142), 0.055, [Color("#d8383c"), Color("#3f9c4e"), Color("#e9b93a")][i], 0, 0.7, 6, 12, Vector3(1, 1, 0.55))
		_perle(b, Vector3(-0.018, 1.19 - i * 0.2, -0.166), 0.012, Color.WHITE, 0, 0.9, 3, 5)
	b.move(0)


# --- Geisterschloss ---

func m_gespenst(b: M) -> void:
	var bob := [7, Vector3(0, 0.55, 0), 1.6, 0.2, 0.0]
	var sheet := Color("#eef1f6")
	var deep := Color("#8f9cc0")
	var n := FastNoiseLite.new()
	n.frequency = 1.6
	var k := Koerper.new(STOFF, 0.05)
	k.grain = 0.0
	k.limb([Vector3(0, 1.75, 0), Vector3(0, 1.3, 0), Vector3(0, 0.85, 0.03), Vector3(0.03, 0.5, 0.12)], [0.45, 0.47, 0.52, 0.55], sheet, 0.1)
	k.limb([Vector3(0.3, 1.42, -0.05), Vector3(0.62, 1.5, -0.2), Vector3(0.88, 1.66, -0.28)], [0.2, 0.14, 0.11], sheet, 0.12)
	k.limb([Vector3(-0.3, 1.38, -0.05), Vector3(-0.56, 1.22, -0.22), Vector3(-0.74, 1.24, -0.36)], [0.2, 0.15, 0.11], sheet, 0.12)
	# Unten offen: ausgehöhlt
	k.cut(Vector3(0.02, 0.1, 0.1), Vector3(0.5, 0.62, 0.46), deep.darkened(0.35), 0.04)
	k.cut(Vector3(0, -0.22, 0.1), Vector3(1.2, 0.46, 1.2), deep, 0.02)
	_paar(func(x: float) -> void:
		k.cut(Vector3(x * 0.155, 1.78, -0.42), Vector3(0.075, 0.115, 0.1), Color("#15121f"), 0.03, Vector3(0, 0, x * 0.12)))
	k.cut(Vector3(0, 1.48, -0.46), Vector3(0.085, 0.11, 0.12), Color("#2a1024"), 0.03)
	k.relief = func(p: Vector3, _n: Vector3) -> float:
		var a := atan2(p.x, p.z)
		var low := smoothstep(1.55, 0.35, p.y) * smoothstep(0.75, 0.5, Vector2(p.x, p.z).length() - 0.12)
		var arm := smoothstep(0.42, 0.62, absf(p.x)) * smoothstep(1.0, 1.2, p.y)
		var w := n.get_noise_3dv(p)
		return low * 0.085 * (pow(0.5 + 0.5 * sin(a * 11.0 + w * 3.0), 1.5) - 0.45) + arm * 0.02 * sin(p.x * 42.0 + w * 6.0) + 0.012 * w
	k.tint = func(p: Vector3, nn: Vector3, c: Color) -> Color:
		if c.r < 0.7:
			return c
		var a := atan2(p.x, p.z)
		var low := smoothstep(1.5, 0.35, p.y)
		return c.lerp(deep, low * 0.5 * pow(0.5 - 0.5 * sin(a * 11.0 + n.get_noise_3dv(p) * 3.0), 1.5) + 0.25 * maxf(0.0, -nn.y))
	_haut(b, k, bob, 0.03, 4200)
	_los(b, bob)
	_paar(func(x: float) -> void:
		_perle(b, Vector3(x * 0.16, 1.765, -0.39), 0.034, Color("#9fe8ff"), 0, -1.0, 4, 8)
		_perle(b, Vector3(x * 0.285, 1.6, -0.345), 0.06, Color("#f0a7b8"), STOFF, 0.0, 4, 9, Vector3(1, 0.7, 0.45)))
	_perle(b, Vector3(0, 1.41, -0.41), 0.055, Color("#e0607a"), HAUT, 0.5, 5, 9, Vector3(1, 0.7, 1))
	# Zylinder, keck geneigt
	var before := b.place
	b.place = before * Transform3D(Basis.from_euler(Vector3(0.04, 0, 0.16)), Vector3(-0.04, 2.13, 0))
	var black := Color("#2b2438")
	b.lathe([Vector2(0.0, -0.02), Vector2(0.5, 0.0), Vector2(0.53, 0.045), Vector2(0.51, 0.06), Vector2(0.33, 0.02), Vector2(0.3, 0.06), Vector2(0.285, 0.25), Vector2(0.315, 0.46), Vector2(0.325, 0.49), Vector2(0.3, 0.51), Vector2(0, 0.49)], 30, black, STOFF, 0.35)
	b.lathe([Vector2(0.302, 0.03), Vector2(0.314, 0.045), Vector2(0.302, 0.14), Vector2(0.29, 0.145)], 28, Color("#a8327a"), STOFF, 0.5)
	_kasten(b, Vector3(0, 0.09, -0.305), Vector3(0.1, 0.1, 0.03), Color("#d8b04a"), 0, 0.8, 0.4, 5, 10)
	b.place = before
	# Kette mit Schelle und Kugel
	var iron := Color("#5a5d68")
	_ring(b, Vector3(0.8, 1.62, -0.25), 0.125, 0.028, Vector3(0.75, 0.45, -0.3), iron, BLECH, 0.5, 16)
	var links := b.points.size()
	for i in 13:
		var a: Vector3 = Vector3(0.82 + 0.02 * sin(i * 0.8), 1.49 - i * 0.104, -0.24)
		_ring(b, a, 0.042, 0.013, Vector3.RIGHT if i % 2 else Vector3.BACK, iron, 0, 0.5, 9, Vector3(1.5, 1, 1), Callable(), 5)
	_nur_nah(b, links)
	_nur_fern(b, func(g: M) -> void:
		_los(g, bob)
		_stock(g, Vector3(0.82, 1.52, -0.24), Vector3(0.82, 0.15, -0.24), 0.03, iron, 0, 0.3)
		g.move(0))
	b.blob(Vector3(0.83, -0.03, -0.24), Vector3.ONE * 0.2, Color("#33353d"), BLECH, 0.5, 0.02, 3, 0.75)
	b.rod(Vector3(0.83, 0.13, -0.24), Vector3(0.83, 0.2, -0.24), 0.05, 0.035, iron, 0, 0.5, 10)
	b.move(0)


# --- Spielzeugkiste ---

## Naht aus kleinen Stichen quer zum Weg.
func _stiche(b: M, way: Array, quer: Array, c: Color, long := 0.045, r := 0.007) -> void:
	for i in way.size():
		var q: Vector3 = quer[i % quer.size()]
		_rohr(b, [way[i] - q * long * 0.5, way[i] + q * long * 0.5], [r, r], c, STOFF, 0.0, 4, 1)


func m_teddy(b: M) -> void:
	var fur := Color("#9a5f34")
	var light := Color("#d9b384")
	var wave := [6, Vector3(0.44, 1.24, 0.02), 4.0, 0.26, 0.0]
	var k := Koerper.new(FELL)
	k.grain = 0.0
	k.ball(Vector3(0, 0.66, 0.1), Vector3(0.52, 0.56, 0.42), fur, 0.08)
	k.ball(Vector3(0, 0.98, 0.06), Vector3(0.42, 0.4, 0.34), fur, 0.1)
	k.ball(Vector3(0, 0.66, -0.1), Vector3(0.36, 0.4, 0.25), light, 0.03)
	k.ball(Vector3(0, 1.72, -0.02), Vector3(0.5, 0.45, 0.43), fur, 0.06)
	k.ball(Vector3(0, 1.57, -0.38), Vector3(0.23, 0.17, 0.18), light, 0.05)
	_paar(func(x: float) -> void:
		k.ball(Vector3(x * 0.24, 1.55, -0.22), Vector3(0.2, 0.18, 0.18), fur, 0.08)
		k.ball(Vector3(x * 0.4, 2.17, 0.0), Vector3(0.2, 0.21, 0.105), fur, 0.04, Vector3(0, x * 0.25, x * -0.3))
		k.cut(Vector3(x * 0.4, 2.17, -0.13), Vector3(0.12, 0.13, 0.07), light.darkened(0.1), 0.03)
		k.limb([Vector3(x * 0.3, 0.32, -0.02), Vector3(x * 0.5, 0.3, -0.42), Vector3(x * 0.58, 0.32, -0.72)], [0.27, 0.225, 0.215], fur, 0.05)
		k.ball(Vector3(x * 0.6, 0.34, -0.8), Vector3(0.225, 0.29, 0.15), fur, 0.06, Vector3(0, x * -0.15, 0))
		k.ball(Vector3(x * 0.62, 0.34, -0.93), Vector3(0.155, 0.205, 0.05), light, 0.01, Vector3(0, x * -0.15, 0)))
	k.limb([Vector3(-0.38, 1.16, 0.02), Vector3(-0.68, 0.92, -0.1), Vector3(-0.78, 0.66, -0.32)], [0.19, 0.165, 0.165], fur, 0.05)
	var n := FastNoiseLite.new()
	n.frequency = 7.0
	k.relief = func(p: Vector3, _n: Vector3) -> float:
		var seam := -0.016 * smoothstep(0.03, 0.0, absf(p.x)) if p.y > 0.3 and p.z < 0.5 else 0.0
		return n.get_noise_3dv(p) * 0.012 + seam - maxf(0.0, 0.03 - p.y)
	k.tint = func(p: Vector3, _n: Vector3, c: Color) -> Color:
		return c.lightened(0.1 * maxf(0.0, n.get_noise_3dv(p * 0.6) * 2.0)).darkened(0.1 * maxf(0.0, -n.get_noise_3dv(p * 0.7) * 2.0))
	_haut(b, k, [], 0.031, 3100)
	var arm := Koerper.new(FELL)
	arm.grain = 0.0
	arm.limb([Vector3(0.38, 1.2, 0.02), Vector3(0.72, 1.36, -0.02), Vector3(0.9, 1.68, -0.08), Vector3(0.93, 1.86, -0.1)], [0.185, 0.17, 0.165, 0.17], fur, 0.05)
	arm.ball(Vector3(0.93, 1.83, -0.235), Vector3(0.11, 0.13, 0.05), light, 0.01, Vector3(0.05, 0, 0))
	arm.relief = func(p: Vector3, _n: Vector3) -> float: return n.get_noise_3dv(p) * 0.012
	_haut(b, arm, wave, 0.028, 620)
	# Knopfaugen, Nase, gestickter Mund
	_paar(func(x: float) -> void:
		_perle(b, Vector3(x * 0.175, 1.77, -0.415), 0.07, Color("#1a100c"), 0, 1.0, 7, 12, Vector3(1, 1, 0.65))
		_perle(b, Vector3(x * 0.175, 1.77, -0.43), 0.052, Color("#6b3512"), 0, 1.0, 5, 11, Vector3(1, 1, 0.85))
		_perle(b, Vector3(x * 0.175, 1.77, -0.45), 0.03, Color("#0b0706"), 0, 1.0, 5, 9, Vector3(1, 1, 1.05))
		_perle(b, Vector3(x * 0.175 + 0.022, 1.795, -0.475), 0.012, Color.WHITE, 0, -1.0, 3, 5)
		_rohr(b, [Vector3(x * 0.1, 1.93, -0.405), Vector3(x * 0.18, 1.94, -0.387), Vector3(x * 0.27, 1.89, -0.35)], [0.012, 0.02, 0.008], fur.darkened(0.45), FELL, 0.0, 5, 2)
		_rohr(b, [Vector3(0, 1.545, -0.563), Vector3(x * 0.055, 1.475, -0.545), Vector3(x * 0.13, 1.5, -0.5)], [0.011, 0.011, 0.008], Color("#2a1712"), STOFF, 0.0, 5, 3))
	_perle(b, Vector3(0, 1.645, -0.545), 0.075, Color("#2a1712"), LEDER, 0.6, 6, 12, Vector3(1.05, 0.72, 0.6))
	_rohr(b, [Vector3(0, 1.62, -0.565), Vector3(0, 1.545, -0.563)], [0.01], Color("#2a1712"), STOFF, 0.0, 5, 1)
	# Schleife
	var red := Color("#c62f38")
	_ring(b, Vector3(0, 1.32, -0.02), 0.325, 0.045, Vector3(0, 1, 0.1), red, STOFF, 0.15, 26, Vector3(1, 1, 0.95))
	_paar(func(x: float) -> void:
		_rohr(b, [Vector3(x * 0.02, 1.29, -0.4), Vector3(x * 0.16, 1.33, -0.46), Vector3(x * 0.29, 1.34, -0.42), Vector3(x * 0.32, 1.33, -0.4)], [0.04, 0.09, 0.115, 0.06], red, STOFF, 0.2, 10, 3, 0.42, func(u: float, v: float) -> Color: return red.darkened(0.25 * pow(absf(cos(TAU * u * 1.5)), 4.0) * (1.0 - v)), Vector3.UP)
		_rohr(b, [Vector3(x * 0.02, 1.27, -0.4), Vector3(x * 0.08, 1.12, -0.41), Vector3(x * 0.14, 0.97, -0.38)], [0.03, 0.05, 0.055], red.darkened(0.08), STOFF, 0.2, 7, 2, 0.3, Callable(), Vector3.RIGHT))
	_perle(b, Vector3(0, 1.29, -0.435), 0.06, red.darkened(0.12), STOFF, 0.2, 5, 9)
	# Naht über Bauch und Kopf, Flicken
	var thread := Color("#4a2a18")
	var way: Array = []
	for i in 7:
		var y := 0.4 + i * 0.085
		way.append(Vector3(0, y, -0.1 - 0.25 * sqrt(maxf(0.0, 1.0 - pow((y - 0.66) / 0.4, 2.0))) - 0.002))
	_stiche(b, way, [Vector3(1, 0.25, 0)], thread, 0.06, 0.008)
	way = []
	for i in 6:
		var a := 0.55 + i * 0.27
		way.append(Vector3(0, 1.72 + sin(a) * 0.45, -0.02 - cos(a) * 0.43))
	_stiche(b, way, [Vector3(1, 0, 0.25)], thread, 0.06, 0.008)
	var before := b.place
	for part: Array in [[Vector3(-0.52, 0.522, -0.46), Vector3(PI / 2.0 - 0.05, 0.25, 0.0), Color("#4f7fb5")], [Vector3(0.265, 0.84, -0.262), Vector3(0.2, -0.6, -0.12), Color("#c9a13a")]]:
		b.place = before * Transform3D(Basis.from_euler(part[1]), part[0])
		var tone: Color = part[2]
		_kasten(b, Vector3.ZERO, Vector3(0.24, 0.22, 0.05), tone, STRICK, 0.0, 0.35, 8, 20, Vector3.ZERO, func(u: float, _v: float) -> Color: return tone.lightened(0.18 * float(int(u * 20.0) % 2)))
		for i in 12:
			var a := TAU * i / 12.0
			var on := Vector3(clampf(cos(a) * 1.35, -1, 1) * 0.112, clampf(sin(a) * 1.35, -1, 1) * 0.102, -0.022)
			var out_ := Vector3(on.x, on.y, 0).normalized()
			_rohr(b, [on - out_ * 0.02, on + out_ * 0.026 + Vector3(0, 0, 0.012)], [0.007], Color("#f1e8d6"), STOFF, 0.0, 4, 1)
	b.place = before


func m_aufziehroboter(b: M) -> void:
	var red := Color("#c93a35")
	var tin := Color("#a9c3cf")
	var blue := Color("#2e62b0")
	var brass := Color("#c9962e")
	var dark := Color("#30343c")
	# Rumpf mit Falzen, Nieten, Zierstreifen
	_kasten(b, Vector3(0, 1.12, 0.05), Vector3(0.88, 0.94, 0.6), red, LACK, 0.6, 0.18, 10, 24)
	for y: float in [0.7, 1.54]:
		_kasten(b, Vector3(0, y, 0.05), Vector3(0.92, 0.07, 0.64), brass, LACK, 0.7, 0.16, 5, 20)
	_kasten(b, Vector3(0, 1.13, -0.255), Vector3(0.62, 0.62, 0.05), Color("#f0e3c0"), LACK, 0.5, 0.25, 6, 16)
	for i in 4:
		_paar(func(x: float) -> void:
			_perle(b, Vector3(x * 0.37, 0.84 + i * 0.19, -0.255), 0.024, brass, LACK, 0.8, 4, 7)
			_perle(b, Vector3(x * 0.37, 0.84 + i * 0.19, 0.355), 0.024, brass, LACK, 0.8, 4, 7))
	# Uhr mit Zeiger, Lämpchen, Lüftungsschlitze
	b.rod(Vector3(0, 1.06, -0.27), Vector3(0, 1.06, -0.305), 0.17, 0.16, brass, LACK, 0.7, 22)
	b.rod(Vector3(0, 1.06, -0.3), Vector3(0, 1.06, -0.312), 0.135, 0.135, Color("#fbf7ea"), LACK, 0.6, 20)
	for i in 8:
		var a := TAU * i / 8.0
		_perle(b, Vector3(cos(a) * 0.108, 1.06 + sin(a) * 0.108, -0.312), 0.012, dark, LACK, 0.3, 3, 5, Vector3(1, 1, 0.5))
	b.move(3, Vector3(0, 1.06, -0.3), 2.0)
	_kasten(b, Vector3(0, 1.1, -0.32), Vector3(0.018, 0.12, 0.01), Color("#c62f2a"), LACK, 0.4, 0.5, 4, 8)
	b.move(0)
	_perle(b, Vector3(0, 1.06, -0.32), 0.02, brass, LACK, 0.8, 4, 7)
	for i in 3:
		var x := (i - 1) * 0.18
		_ring(b, Vector3(x, 1.34, -0.285), 0.05, 0.014, Vector3.BACK, brass, LACK, 0.7, 12, Vector3.ONE, Callable(), 4)
		b.move(13, Vector3(x, 1.34, -0.28), 3.0, 1.0, i * 2.1)
		_perle(b, Vector3(x, 1.34, -0.285), 0.046, [Color("#ff5a4d"), Color("#ffd34d"), Color("#5fe08a")][i], LACK, -1.0, 5, 10, Vector3(1, 1, 0.6))
		b.move(0)
	# Kopf
	b.rod(Vector3(0, 1.55, 0.05), Vector3(0, 1.72, 0.05), 0.15, 0.15, dark, LACK, 0.4, 16)
	for i in 2:
		_ring(b, Vector3(0, 1.61 + i * 0.055, 0.05), 0.15, 0.024, Vector3.UP, tin.darkened(0.25), LACK, 0.6, 18, Vector3.ONE, Callable(), 5)
	_kasten(b, Vector3(0, 1.94, 0.05), Vector3(0.62, 0.48, 0.5), tin, LACK, 0.65, 0.2, 10, 24)
	_kasten(b, Vector3(0, 2.17, 0.05), Vector3(0.56, 0.05, 0.45), brass, LACK, 0.7, 0.2, 4, 16)
	_paar(func(x: float) -> void:
		b.rod(Vector3(x * 0.14, 2.02, -0.18), Vector3(x * 0.14, 2.02, -0.235), 0.105, 0.095, brass, LACK, 0.75, 18)
		_perle(b, Vector3(x * 0.14, 2.02, -0.225), 0.078, Color("#ffe27a"), LACK, -1.0, 6, 14, Vector3(1, 1, 0.5))
		_perle(b, Vector3(x * 0.13, 2.015, -0.262), 0.03, dark, LACK, 0.9, 4, 9, Vector3(1, 1, 0.4))
		b.rod(Vector3(x * 0.3, 1.94, 0.05), Vector3(x * 0.37, 1.94, 0.05), 0.09, 0.07, red, LACK, 0.6, 14)
		_perle(b, Vector3(x * 0.375, 1.94, 0.05), 0.035, brass, LACK, 0.8, 4, 8))
	_kasten(b, Vector3(0, 1.815, -0.2), Vector3(0.36, 0.11, 0.03), dark, LACK, 0.4, 0.35, 4, 12)
	for i in 6:
		_kasten(b, Vector3(-0.13 + i * 0.052, 1.815, -0.217), Vector3(0.03, 0.08, 0.02), Color("#e9edf0"), LACK, 0.7, 0.4, 3, 6)
	var start := b.points.size()
	b.rod(Vector3(0, 2.18, 0.05), Vector3(0, 2.4, 0.05), 0.022, 0.016, brass, LACK, 0.7, 7)
	_nur_nah(b, start)
	_nur_fern(b, func(g: M) -> void: _stock(g, Vector3(0, 2.15, 0.05), Vector3(0, 2.42, 0.05), 0.025, brass, LACK, 0.5))
	start = b.points.size()
	_ring(b, Vector3(0, 2.22, 0.05), 0.04, 0.018, Vector3.UP, red, LACK, 0.6, 12, Vector3.ONE, Callable(), 5)
	_perle(b, Vector3(0, 2.44, 0.05), 0.06, red, LACK, 0.8, 6, 12)
	_wichtig(b, start, 6.0)
	# Arme aus Wellrohr mit Zangen, gehen im Takt
	_paar(func(x: float) -> void:
		b.move(4, Vector3(x * 0.55, 1.36, 0.05), 5.0, 0.32, 0.0 if x < 0.0 else PI)
		_perle(b, Vector3(x * 0.51, 1.36, 0.05), 0.115, brass, LACK, 0.7, 6, 14)
		_rohr(b, [Vector3(x * 0.52, 1.34, 0.05), Vector3(x * 0.6, 1.1, 0.03), Vector3(x * 0.61, 0.88, -0.06)], [0.075], tin.darkened(0.15), LACK, 0.55, 9, 3)
		for i in 4:
			var t := (i + 1.0) / 5.0
			_ring(b, Vector3(x * lerpf(0.54, 0.612, sqrt(t)), lerpf(1.32, 0.9, t), lerpf(0.05, -0.05, t * t)), 0.074, 0.018, Vector3(x * -0.12, 1, 0.12), tin, LACK, 0.6, 12, Vector3.ONE, Callable(), 4)
		b.rod(Vector3(x * 0.61, 0.9, -0.05), Vector3(x * 0.61, 0.81, -0.09), 0.088, 0.08, red, LACK, 0.6, 14)
		_rohr(b, [Vector3(x * 0.61, 0.82, -0.08), Vector3(x * 0.685, 0.74, -0.12), Vector3(x * 0.66, 0.64, -0.16)], [0.032, 0.034, 0.018], brass, LACK, 0.7, 7, 3)
		_rohr(b, [Vector3(x * 0.61, 0.82, -0.08), Vector3(x * 0.53, 0.74, -0.12), Vector3(x * 0.56, 0.64, -0.16)], [0.032, 0.034, 0.018], brass, LACK, 0.7, 7, 3)
		# Beine
		b.move(4, Vector3(x * 0.21, 0.6, 0.05), 5.0, 0.22, PI if x < 0.0 else 0.0)
		b.rod(Vector3(x * 0.21, 0.68, 0.05), Vector3(x * 0.21, 0.16, 0.05), 0.12, 0.13, tin.darkened(0.2), LACK, 0.55, 16)
		for i in 2:
			_ring(b, Vector3(x * 0.21, 0.32 + i * 0.16, 0.05), 0.125, 0.02, Vector3.UP, brass, LACK, 0.7, 16, Vector3.ONE, Callable(), 5)
		_kasten(b, Vector3(x * 0.21, 0.1, -0.03), Vector3(0.32, 0.2, 0.56), blue, LACK, 0.6, 0.35, 6, 18)
		_kasten(b, Vector3(x * 0.21, 0.02, -0.03), Vector3(0.35, 0.045, 0.6), dark, LACK, 0.2, 0.3, 4, 14))
	# Aufziehschlüssel
	b.rod(Vector3(0, 1.12, 0.33), Vector3(0, 1.12, 0.39), 0.1, 0.09, brass, LACK, 0.7, 16)
	b.move(3, Vector3(0, 1.12, 0.5), 3.0)
	b.rod(Vector3(0, 1.12, 0.36), Vector3(0, 1.12, 0.62), 0.035, 0.035, brass, LACK, 0.75, 12)
	_paar(func(x: float) -> void:
		_ring(b, Vector3(x * 0.16, 1.12, 0.62), 0.115, 0.036, Vector3.BACK, brass, LACK, 0.75, 22, Vector3(1, 1, 1)))
	_kasten(b, Vector3(0, 1.12, 0.62), Vector3(0.12, 0.1, 0.07), brass, LACK, 0.75, 0.5, 6, 12)
	b.move(0)


func m_gummiente(b: M) -> void:
	var yellow := Color("#efa800")
	var beak := Color("#e2611a")
	var k := Koerper.new(LACK, 0.72)
	k.ball(Vector3(0, 0.475, 0.12), Vector3(0.63, 0.485, 0.8), yellow, 0.1)
	k.ball(Vector3(0, 0.62, -0.36), Vector3(0.5, 0.42, 0.42), yellow, 0.12)
	k.limb([Vector3(0, 0.6, 0.65), Vector3(0, 0.78, 0.92), Vector3(0, 0.98, 1.06)], [0.3, 0.17, 0.07], yellow, 0.12)
	k.ball(Vector3(0, 1.2, -0.4), Vector3(0.43, 0.43, 0.42), yellow, 0.09)
	k.limb([Vector3(0, 1.6, -0.36), Vector3(0, 1.63, -0.28), Vector3(0.02, 1.6, -0.2)], [0.05, 0.035, 0.015], yellow, 0.06)
	_paar(func(x: float) -> void:
		k.ball(Vector3(x * 0.57, 0.62, 0.12), Vector3(0.12, 0.27, 0.42), yellow, 0.035, Vector3(-0.25, x * -0.12, x * 0.1))
		k.limb([Vector3(x * 0.6, 0.72, 0.4), Vector3(x * 0.62, 0.84, 0.62), Vector3(x * 0.6, 0.94, 0.72)], [0.12, 0.08, 0.035], yellow, 0.08)
		k.ball(Vector3(x * 0.28, 1.08, -0.68), Vector3(0.11, 0.09, 0.08), yellow.lerp(Color("#ee7d3a"), 0.4), 0.08))
	# Schnabel, leicht geöffnet
	k.ball(Vector3(0, 1.15, -0.84), Vector3(0.21, 0.065, 0.19), beak, 0.03, Vector3(0.16, 0, 0))
	k.ball(Vector3(0, 1.2, -0.78), Vector3(0.1, 0.07, 0.12), beak, 0.05)
	k.ball(Vector3(0, 1.05, -0.8), Vector3(0.155, 0.045, 0.14), beak.darkened(0.12), 0.02, Vector3(-0.15, 0, 0))
	k.cut(Vector3(0, 1.1, -0.92), Vector3(0.17, 0.014, 0.14), Color("#7a2412"), 0.012)
	_paar(func(x: float) -> void: k.cut(Vector3(x * 0.055, 1.235, -0.895), Vector3(0.016, 0.014, 0.02), beak.darkened(0.5), 0.01))
	k.relief = func(p: Vector3, n: Vector3) -> float:
		# Federrillen am Flügel, Standfläche
		var wing := smoothstep(0.55, 0.62, absf(p.x)) * smoothstep(0.32, 0.45, p.y) * absf(n.x)
		return wing * -0.03 * pow(0.5 + 0.5 * sin((p.z * 0.75 - p.y) * 34.0), 6.0) - maxf(0.0, 0.015 - p.y) * 1.0
	_haut(b, k, [], 0.029, 4600)
	_paar(func(x: float) -> void:
		_blick(b, Vector3(x * 0.2, 1.3, -0.685), 0.1, Vector3(x * 0.45, 0.06, -1), Color("#2b4f8c"), yellow, 0.1)
		_rohr(b, [Vector3(x * 0.13, 1.448, -0.722), Vector3(x * 0.21, 1.462, -0.68), Vector3(x * 0.3, 1.425, -0.622)], [0.008, 0.017, 0.008], Color("#7a4a10"), LACK, 0.4, 5, 3))


func m_schaukelpferd(b: M) -> void:
	var rock := [4, Vector3(0, 3.6, 0), 1.8, 0.12, 0.0]
	var white := Color("#efe8da")
	var red := Color("#b32b2b")
	var gold := Color("#d9a53a")
	var blue := Color("#2d5ba6")
	var n := FastNoiseLite.new()
	n.frequency = 2.0
	n.seed = 3
	var k := Koerper.new(LACK, 0.45)
	k.ball(Vector3(0, 2.38, 0.0), Vector3(0.52, 0.52, 0.95), white, 0.12)
	k.ball(Vector3(0, 2.42, -0.72), Vector3(0.47, 0.55, 0.48), white, 0.15)
	k.ball(Vector3(0, 2.45, 0.8), Vector3(0.5, 0.55, 0.5), white, 0.15)
	k.limb([Vector3(0, 2.6, -0.85), Vector3(0, 3.2, -1.25), Vector3(0, 3.85, -1.42)], [0.42, 0.3, 0.24], white, 0.14)
	k.ball(Vector3(0, 3.95, -1.55), Vector3(0.25, 0.29, 0.36), white, 0.08, Vector3(0.5, 0, 0))
	k.limb([Vector3(0, 3.85, -1.75), Vector3(0, 3.62, -2.08), Vector3(0, 3.48, -2.26)], [0.21, 0.16, 0.155], white, 0.08)
	k.ball(Vector3(0, 3.42, -2.2), Vector3(0.12, 0.08, 0.14), white, 0.05)
	k.cut(Vector3(0, 3.44, -2.34), Vector3(0.16, 0.018, 0.14), Color("#8a3a34"), 0.02, Vector3(0.7, 0, 0))
	_paar(func(x: float) -> void:
		k.ball(Vector3(x * 0.17, 3.78, -1.62), Vector3(0.09, 0.17, 0.2), white, 0.06, Vector3(0.5, 0, 0))
		k.cut(Vector3(x * 0.085, 3.53, -2.4), Vector3(0.03, 0.04, 0.04), Color("#6b2f2c"), 0.02)
		k.limb([Vector3(x * 0.14, 4.15, -1.4), Vector3(x * 0.21, 4.38, -1.44), Vector3(x * 0.19, 4.57, -1.5)], [0.09, 0.08, 0.018], white, 0.04)
		k.cut(Vector3(x * 0.19, 4.33, -1.51), Vector3(0.035, 0.1, 0.05), Color("#d89a8c"), 0.02)
		# Beine im Galopp, Hufe auf den Kufen
		k.limb([Vector3(x * 0.3, 2.25, -0.8), Vector3(x * 0.46, 1.55, -1.12), Vector3(x * 0.58, 1.0, -1.28), Vector3(x * 0.68, 0.52, -1.5)], [0.27, 0.165, 0.115, 0.12], white, 0.1)
		k.limb([Vector3(x * 0.32, 2.3, 0.85), Vector3(x * 0.46, 1.6, 0.95), Vector3(x * 0.58, 1.05, 1.32), Vector3(x * 0.68, 0.52, 1.5)], [0.31, 0.185, 0.12, 0.12], white, 0.1))
	k.tint = func(p: Vector3, _n: Vector3, c: Color) -> Color:
		if c.r - c.b > 0.2:
			return c
		var spot := smoothstep(0.12, 0.3, n.get_noise_3dv(p * 1.6)) * smoothstep(1.6, 2.4, p.y) * smoothstep(-1.4, 0.2, p.z)
		return c.lerp(Color("#9aa0aa"), 0.6 * spot).lerp(Color("#d8b9a0"), 0.5 * smoothstep(-2.05, -2.35, p.z))
	_haut(b, k, rock, 0.055, 3600)
	_los(b, rock)
	_paar(func(x: float) -> void:
		_blick(b, Vector3(x * 0.195, 3.97, -1.72), 0.085, Vector3(x * 1.0, 0.0, -0.55), Color("#4a2d18"), white.darkened(0.12), 0.24)
		_perle(b, Vector3(x * 0.235, 3.7, -1.72), 0.075, Color("#e08a80"), HOLZ, 0.3, 4, 10, Vector3(0.4, 1, 1))
		for z: float in [-1.5, 1.5]:
			var foot := Vector3(x * 0.685, 0.42, z)
			b.lathe_at(foot + Vector3(0, -0.08, 0), [Vector2(0, 0), Vector2(0.19, 0), Vector2(0.2, 0.05), Vector2(0.14, 0.24), Vector2(0, 0.24)], 14, Color("#4a3426"), HOLZ, 0.5)
		# Kufen: Kreisbogen um den Drehpunkt, vorn und hinten eingerollt
		var way: Array = []
		var start := b.points.size()
		for i in 21:
			var a := lerpf(-0.8, 0.8, i / 20.0)
			way.append(Vector3(x * 0.74, 3.6 - cos(a) * 3.53, sin(a) * 3.53))
		way.push_front(way[0] + Vector3(0, 0.2, -0.02))
		way.push_front(way[0] + Vector3(0, 0.1, 0.12))
		way.append(way[-1] + Vector3(0, 0.12, 0.05))
		_rohr(b, way, [0.1], red, LACK, 0.5, 7, 1)
		_nur_nah(b, start)
		_nur_fern(b, func(g: M) -> void:
			_los(g, rock)
			for i in 8:
				_stock(g, way[1 + i * 3 - (1 if i > 0 else 0)], way[mini(4 + i * 3 - 1, way.size() - 1)], 0.11, red, LACK, 0.4)
			g.move(0))
		# Steigbügel
		_rohr(b, [Vector3(x * 0.47, 2.7, -0.05), Vector3(x * 0.6, 2.3, -0.08), Vector3(x * 0.62, 1.85, -0.1)], [0.04], Color("#5a3420"), LEDER, 0.2, 6, 3, 0.4, Callable(), Vector3(0, 0, 1))
		_ring(b, Vector3(x * 0.62, 1.72, -0.1), 0.12, 0.025, Vector3(1, 0, 0), gold, LACK, 0.7, 14))
	for z: float in [-1.95, -1.1, 1.1, 1.95]:
		var y := 3.6 - sqrt(3.53 * 3.53 - z * z)
		b.rod(Vector3(-0.8, y + 0.06, z), Vector3(0.8, y + 0.06, z), 0.065, 0.065, gold.darkened(0.1), HOLZ, 0.4, 10)
	# Mähne und Schweif aus gedrehten Locken
	for i in 11:
		var t := i / 10.0
		var root := Vector3(0, 4.2, -1.4).lerp(Vector3(0, 2.95, -0.7), t) + Vector3(0, 0.0, 0.2 * sin(t * PI))
		_paar(func(x: float) -> void:
			var out_ := 0.24 + 0.1 * t
			_rohr(b, [root + Vector3(0, 0.02, 0), root + Vector3(x * out_ * 0.75, 0.02 - 0.05 * (i % 2), 0.05), root + Vector3(x * (out_ + 0.08), -0.22, 0.08 + 0.05 * (i % 3)), root + Vector3(x * out_, -0.44, 0.0)], [0.11, 0.105, 0.08, 0.015], gold.darkened(0.08 * (i % 3)), FELL, 0.15, 6, 2))
	_rohr(b, [Vector3(0, 4.3, -1.42), Vector3(0.04, 4.34, -1.68), Vector3(-0.03, 4.12, -1.86)], [0.11, 0.1, 0.02], gold, FELL, 0.15, 7, 3)
	for i in 6:
		var a := TAU * i / 6.0
		var off := Vector3(cos(a), 0.0, sin(a) * 0.6)
		_rohr(b, [Vector3(0, 2.75, 1.18), Vector3(0, 2.85, 1.55) + off * 0.1, Vector3(0, 2.2, 1.9) + off * 0.2, Vector3(0, 1.55, 1.8 + 0.1 * (i % 2)) + off * 0.13], [0.1, 0.13, 0.12, 0.015], gold.darkened(0.08 * (i % 3)), FELL, 0.15, 7, 3)
	# Sattel mit Decke und Gurt, Zaumzeug
	_kasten(b, Vector3(0, 2.72, 0.1), Vector3(1.12, 0.5, 0.95), red, STOFF, 0.0, 0.8, 10, 26, Vector3.ZERO, func(_u: float, v: float) -> Color: return gold if v < 0.36 else red)
	_ring(b, Vector3(0, 2.38, 0.05), 0.535, 0.035, Vector3.BACK, Color("#5a3420"), LEDER, 0.2, 26, Vector3(1.0, 1.0, 1.0), Callable(), 5)
	_kasten(b, Vector3(0, 2.95, 0.1), Vector3(0.62, 0.2, 0.7), blue, LEDER, 0.4, 0.8, 10, 22)
	_rohr(b, [Vector3(-0.24, 2.98, 0.42), Vector3(-0.12, 3.14, 0.47), Vector3(0.12, 3.14, 0.47), Vector3(0.24, 2.98, 0.42)], [0.06, 0.075, 0.075, 0.06], blue.darkened(0.15), LEDER, 0.4, 8, 3)
	_rohr(b, [Vector3(0, 2.98, -0.2), Vector3(0, 3.16, -0.28), Vector3(0, 3.2, -0.3)], [0.07, 0.05, 0.06], gold, LACK, 0.7, 8, 2)
	var strap := Color("#a32a2a")
	_ring(b, Vector3(0, 3.62, -2.06), 0.175, 0.024, Vector3(0, -0.6, -1), strap, LEDER, 0.3, 18, Vector3.ONE, Callable(), 5)
	_paar(func(x: float) -> void:
		_rohr(b, [Vector3(x * 0.175, 3.6, -2.05), Vector3(x * 0.235, 3.88, -1.62), Vector3(x * 0.22, 4.12, -1.35), Vector3(0, 4.24, -1.28)], [0.024], strap, LEDER, 0.3, 5, 3)
		_perle(b, Vector3(x * 0.185, 3.6, -2.05), 0.045, gold, LACK, 0.8, 4, 8)
		_rohr(b, [Vector3(x * 0.18, 3.58, -2.05), Vector3(x * 0.36, 3.2, -1.5), Vector3(x * 0.3, 3.15, -0.8), Vector3(0, 3.18, -0.32)], [0.02], strap, LEDER, 0.3, 5, 4))
	b.move(0)


# --- Mond, Neonstadt, Pilzwald, Bonbontal ---

func m_alien(b: M) -> void:
	var dust := Color("#a9abb4")
	var n := FastNoiseLite.new()
	n.frequency = 1.5
	# Krater mit aufgeworfenem Rand
	b.inside = true
	b.grid(11, 32, func(u: float, v: float) -> Vector3:
		var a := TAU * u
		var r := 1.18 * v
		var d := r / 0.82
		var y := 0.02 + 0.24 * exp(-pow((d - 1.0) * 4.2, 2.0)) * (1.0 + 0.5 * n.get_noise_2d(cos(a) * 2.0, sin(a) * 2.0)) + 0.05 * n.get_noise_2d(cos(a) * r * 2.6, sin(a) * r * 2.6) * v
		return Vector3(cos(a) * r, y - 0.07 * smoothstep(0.85, 1.0, v), sin(a) * r), dust, FELS, 0.0, func(_u: float, v: float) -> Color: return dust.darkened(0.3 * smoothstep(0.6, 0.3, v)))
	b.inside = false
	for i in 7:
		var a := i * 2.4 + 0.5
		b.blob(Vector3(cos(a) * (0.72 + 0.1 * (i % 3)), 0.25 - 0.02 * (i % 3), sin(a) * (0.72 + 0.1 * (i % 3))), Vector3(0.09, 0.07, 0.08) * (0.7 + 0.2 * (i % 3)), dust.darkened(0.12), FELS, 0.0, 0.35, i, 0.4)
	var hop := [7, Vector3.ZERO, 2.0, 0.1, 0.0]
	var green := Color("#69ad2f")
	var belly := Color("#b9dc7c")
	var before := b.place
	b.place = before * Transform3D(Basis.IDENTITY, Vector3(0, 0.12, 0))
	var k := Koerper.new(HAUT, 0.4)
	k.ball(Vector3(0, 0.52, 0), Vector3(0.29, 0.34, 0.25), green, 0.08)
	k.ball(Vector3(0, 0.5, -0.1), Vector3(0.21, 0.26, 0.17), belly, 0.03)
	k.ball(Vector3(0, 1.2, 0.0), Vector3(0.44, 0.38, 0.38), green, 0.1)
	k.ball(Vector3(0, 1.02, -0.06), Vector3(0.33, 0.2, 0.3), green, 0.1)
	k.cut(Vector3(0, 1.22, -0.36), Vector3(0.2, 0.2, 0.1), green.darkened(0.25), 0.05)
	k.cut(Vector3(0, 0.955, -0.36), Vector3(0.15, 0.05, 0.12), Color("#4a1530"), 0.025)
	_paar(func(x: float) -> void:
		k.limb([Vector3(x * 0.13, 0.35, 0), Vector3(x * 0.17, 0.17, -0.02), Vector3(x * 0.17, 0.06, -0.03)], [0.115, 0.085, 0.08], green, 0.06)
		k.limb([Vector3(x * 0.17, 0.045, 0.0), Vector3(x * 0.2, 0.04, -0.17)], [0.06, 0.055], green.darkened(0.15), 0.04)
		k.limb([Vector3(x * 0.2, 1.5, 0.0), Vector3(x * 0.25, 1.7, 0.0), Vector3(x * 0.34, 1.86, -0.02)], [0.05, 0.03, 0.026], green, 0.05)
		k.limb([Vector3(x * 0.41, 1.22, 0.02), Vector3(x * 0.56, 1.3, 0.05), Vector3(x * 0.68, 1.42, 0.06)], [0.1, 0.075, 0.02], green, 0.05)
		k.ball(Vector3(x * 0.26, 1.02, -0.25), Vector3(0.09, 0.07, 0.07), green.lerp(Color("#e88f6a"), 0.35), 0.06)
		k.limb([Vector3(x * 0.24, 0.7, 0), Vector3(x * 0.46, 0.68 if x > 0.0 else 0.6, -0.06), Vector3(x * 0.58, 0.9 if x > 0.0 else 0.5, -0.14)], [0.085, 0.065, 0.055], green, 0.05))
	n.seed = 5
	k.tint = func(p: Vector3, nn: Vector3, c: Color) -> Color:
		if c.g < 0.55 or c.r > 0.6:
			return c
		var spot := smoothstep(0.22, 0.36, n.get_noise_3dv(p * 4.5)) * smoothstep(-0.1, 0.3, nn.z + nn.y * 0.6)
		return c.lerp(Color("#35782f"), 0.75 * spot)
	k.relief = func(p: Vector3, nn: Vector3) -> float:
		return 0.008 * smoothstep(0.2, 0.4, n.get_noise_3dv(p * 4.5)) * smoothstep(-0.1, 0.3, nn.z + nn.y * 0.6)
	_haut(b, k, hop, 0.022, 2900)
	_hand(b, Vector3(0.59, 0.91, -0.145), Vector3(0.25, 1, -0.2), Vector3.FORWARD, Vector3.LEFT, 1.55, green.lightened(0.08), 0.12, hop, 0.3)
	_hand(b, Vector3(-0.59, 0.49, -0.145), Vector3(-0.35, -0.8, -0.4), Vector3.RIGHT, Vector3.FORWARD, 1.55, green.lightened(0.08), 0.2, hop, 0.25)
	_los(b, hop)
	_blick(b, Vector3(0, 1.235, -0.255), 0.205, Vector3(0.02, 0.0, -1), Color("#7a3fc0"), green.darkened(0.12), 0.2)
	_paar(func(x: float) -> void:
		_perle(b, Vector3(x * 0.36, 1.92, -0.02), 0.08, Color("#ffd84a"), LACK, -1.0, 6, 11)
		_kasten(b, Vector3(x * 0.06, 0.985, -0.325), Vector3(0.05, 0.055, 0.03), Color("#f8f4e4"), LACK, 0.7, 0.5, 5, 9))
	b.place = before
	b.move(0)


func m_roboter(b: M) -> void:
	var shell := Color("#e4e8ee")
	var cyan := Color("#3fb3d6")
	var dark := Color("#1d2028")
	var pink := Color("#ff3f96")
	_kasten(b, Vector3(0, 1.0, 0), Vector3(0.82, 0.74, 0.54), shell, LACK, 0.65, 0.4, 14, 28)
	_kasten(b, Vector3(0, 1.0, -0.235), Vector3(0.52, 0.44, 0.1), dark, LACK, 0.9, 0.35, 8, 20)
	_ring(b, Vector3(0, 0.66, 0.0), 0.3, 0.035, Vector3.UP, cyan, LACK, -1.0, 26, Vector3(1.05, 1, 0.68), Callable(), 5)
	b.rod(Vector3(0, 0.55, 0), Vector3(0, 0.68, 0), 0.2, 0.24, dark, LACK, 0.4, 18)
	# Herz auf dem Bildschirm, schlägt
	b.move(10, Vector3(0, 1.0, -0.29), 5.0, 0.09)
	b.grid(4, 24, func(u: float, v: float) -> Vector3:
		var a := TAU * u
		var x := 16.0 * pow(sin(a), 3.0)
		var y := 13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a)
		return Vector3(x * 0.0085 * v, 1.0 + (y + 2.0) * 0.0085 * v, -0.29 - 0.02 * sqrt(1.0 - v * v)), pink, LACK, -1.0)
	_pol(b, b.points.size() - 125, 24, Vector3.FORWARD)
	b.move(0)
	# Kopf mit Bildschirmgesicht
	b.rod(Vector3(0, 1.34, 0), Vector3(0, 1.47, 0), 0.11, 0.11, dark, LACK, 0.4, 14)
	for i in 2:
		_ring(b, Vector3(0, 1.38 + i * 0.05, 0), 0.115, 0.02, Vector3.UP, Color("#6b7280"), LACK, 0.5, 14, Vector3.ONE, Callable(), 5)
	_kasten(b, Vector3(0, 1.75, 0.0), Vector3(0.86, 0.62, 0.6), cyan, LACK, 0.7, 0.45, 14, 28)
	_kasten(b, Vector3(0, 1.75, -0.23), Vector3(0.68, 0.44, 0.18), shell, LACK, 0.6, 0.35, 9, 22)
	_kasten(b, Vector3(0, 1.75, -0.262), Vector3(0.61, 0.37, 0.15), dark, LACK, 0.95, 0.35, 9, 22)
	_paar(func(x: float) -> void:
		var eye := b.points.size()
		_perle(b, Vector3(x * 0.14, 1.79, -0.335), 0.066, Color("#7ff2ff"), LACK, -1.0, 6, 14, Vector3(0.85, 1.25, 0.25))
		_wichtig(b, eye, 8.0)
		_perle(b, Vector3(x * 0.14 + 0.018, 1.825, -0.352), 0.02, Color.WHITE, LACK, -1.0, 4, 7, Vector3(1, 1, 0.4))
		_perle(b, Vector3(x * 0.23, 1.68, -0.336), 0.032, pink, LACK, -1.0, 4, 8, Vector3(1.2, 0.7, 0.25))
		_rohr(b, [Vector3(0, 1.655, -0.338), Vector3(x * 0.04, 1.662, -0.338), Vector3(x * 0.085, 1.69, -0.337)], [0.011, 0.011, 0.007], Color("#7ff2ff"), LACK, -1.0, 5, 2)
		b.rod(Vector3(x * 0.41, 1.75, 0.0), Vector3(x * 0.48, 1.75, 0.0), 0.13, 0.11, shell, LACK, 0.6, 16)
		_ring(b, Vector3(x * 0.475, 1.75, 0.0), 0.085, 0.018, Vector3.RIGHT, pink, LACK, -1.0, 16, Vector3.ONE, Callable(), 4)
		# Arme aus Wellschlauch, der rechte winkt
		var arm := [4, Vector3(x * 0.42, 1.2, 0), 3.0, 0.45 if x > 0.0 else 0.18, x]
		_los(b, arm)
		_perle(b, Vector3(x * 0.42, 1.2, 0), 0.115, cyan, LACK, 0.7, 7, 14)
		var hand := Vector3(x * 0.58, 1.18, -0.36) if x > 0.0 else Vector3(x * 0.56, 0.84, -0.2)
		var mid := Vector3(x * 0.6, 0.98, -0.12) if x > 0.0 else Vector3(x * 0.6, 1.02, -0.02)
		var way: Array = [Vector3(x * 0.44, 1.18, 0), mid, hand]
		_rohr(b, way, [0.062], dark, LEDER, 0.3, 8, 4)
		for i in 7:
			var t := (i + 1.0) / 8.0
			var p: Vector3 = way[0].cubic_interpolate(mid, way[0], hand, t * 2.0) if t < 0.5 else mid.cubic_interpolate(hand, way[0], hand, t * 2.0 - 1.0)
			_ring(b, p, 0.062, 0.014, (hand - (way[0] as Vector3)).lerp(mid - way[0] if t < 0.5 else hand - mid, 0.8), Color("#3a3f4c"), LEDER, 0.3, 11, Vector3.ONE, Callable(), 4)
		var dir := (hand - mid).normalized()
		b.rod(hand - dir * 0.02, hand + dir * 0.06, 0.082, 0.088, shell, LACK, 0.6, 14)
		_hand(b, hand + dir * 0.05, dir, Vector3(-x, 0, 0) if x < 0.0 else Vector3(0, 0.4, -1), Vector3(0, 1, -0.4) if x < 0.0 else Vector3.LEFT, 1.35, cyan, 0.25, arm, 0.22, LACK, 380)
		b.move(0)
		# Raupenlaufwerk
		var belt: Array = []
		for i in 17:
			var a := TAU * i / 16.0
			belt.append(Vector3(x * 0.27, 0.23 + sin(a) * 0.165, cos(a) * 0.17 + signf(cos(a)) * 0.075 * minf(absf(cos(a)) * 4.0, 1.0)))
		b.grid(16, 6, func(u: float, v: float) -> Vector3:
			var p: Vector3 = belt[roundi(v * 16)]
			var out_ := (p - Vector3(x * 0.27, 0.23, 0)).normalized()
			var a := TAU * u
			return p + Vector3(cos(a) * 0.115, 0, 0) - out_ * sin(a) * 0.028, dark, LEDER, 0.2)
		for i in 16:
			var p: Vector3 = belt[i].lerp(belt[i + 1], 0.5)
			var out_ := (p - Vector3(x * 0.27, 0.23, 0)).normalized()
			_stock(b, p + out_ * 0.022 + Vector3(-0.11, 0, 0), p + out_ * 0.022 + Vector3(0.11, 0, 0), 0.02, Color("#3a3f4c"), LEDER)
		for z: float in [-0.09, 0.09]:
			b.rod(Vector3(x * 0.27 - 0.1, 0.23, z), Vector3(x * 0.27 + 0.1, 0.23, z), 0.125, 0.125, Color("#5b616e"), LACK, 0.5, 16)
			b.rod(Vector3(x * 0.27 + x * 0.1, 0.23, z), Vector3(x * 0.27 + x * 0.112, 0.23, z), 0.055, 0.045, cyan, LACK, -1.0, 12)
		_kasten(b, Vector3(x * 0.27, 0.5, 0), Vector3(0.2, 0.16, 0.2), shell.darkened(0.2), LACK, 0.5, 0.4, 7, 14))
	# Antenne mit blinkendem Licht
	var start := b.points.size()
	b.rod(Vector3(0.14, 2.02, 0), Vector3(0.14, 2.32, 0), 0.02, 0.014, dark, LACK, 0.5, 8)
	_nur_nah(b, start)
	_nur_fern(b, func(g: M) -> void: _stock(g, Vector3(0.14, 1.98, 0), Vector3(0.14, 2.34, 0), 0.02, dark, LACK))
	start = b.points.size()
	b.move(13, Vector3(0.14, 2.35, 0), 4.0, 1.0)
	_perle(b, Vector3(0.14, 2.36, 0), 0.055, Color("#fff27a"), LACK, -1.0, 6, 11)
	b.move(0)
	_wichtig(b, start)
	_perle(b, Vector3(0.14, 2.05, 0), 0.05, shell, LACK, 0.6, 4, 10, Vector3(1, 0.6, 1))


func m_waldgeist(b: M) -> void:
	var bob := [7, Vector3.ZERO, 2.4, 0.03, 0.0]
	var skin := Color("#cdb48c")
	var red := Color("#a81a16")
	var n := FastNoiseLite.new()
	n.frequency = 4.0
	var before := b.place
	b.place = before * Transform3D(Basis.IDENTITY, Vector3(0, 0.03, 0))
	var k := Koerper.new(HAUT, 0.05)
	k.grain = 0.0
	k.ball(Vector3(0, 0.3, 0), Vector3(0.255, 0.23, 0.235), skin, 0.06)
	k.ball(Vector3(0, 0.54, 0), Vector3(0.215, 0.24, 0.2), skin, 0.08)
	k.ball(Vector3(0, 0.47, -0.2), Vector3(0.045, 0.036, 0.045), skin.lerp(Color("#d98a6a"), 0.4), 0.02)
	_paar(func(x: float) -> void:
		k.limb([Vector3(x * 0.11, 0.18, 0), Vector3(x * 0.12, 0.05, -0.01), Vector3(x * 0.13, 0.035, -0.09)], [0.095, 0.07, 0.055], skin.darkened(0.12), 0.05)
		k.ball(Vector3(x * 0.13, 0.43, -0.155), Vector3(0.055, 0.04, 0.035), skin.lerp(Color("#d9604a"), 0.4), 0.03)
		k.limb([Vector3(x * 0.22, 0.4, 0), Vector3(x * 0.33, 0.36 if x < 0.0 else 0.42, -0.05), Vector3(x * 0.39, 0.29 if x < 0.0 else 0.53, -0.09)], [0.06, 0.045, 0.036], skin, 0.04))
	k.relief = func(p: Vector3, _n: Vector3) -> float:
		# Fasern wie am Pilzstiel
		return 0.005 * sin(atan2(p.x, p.z) * 30.0 + n.get_noise_3dv(p) * 4.0) * smoothstep(0.14, 0.2, Vector2(p.x, p.z).length()) * (0.3 if p.z < -0.1 and p.y > 0.36 else 1.0) - maxf(0.0, -0.022 - p.y)
	k.tint = func(p: Vector3, _n: Vector3, c: Color) -> Color: return c.lerp(Color("#8a6a44"), 0.55 * smoothstep(0.28, 0.0, p.y + 0.05 * sin(p.x * 30.0)))
	_haut(b, k, bob, 0.0165, 1700)
	_hand(b, Vector3(0.395, 0.535, -0.092), Vector3(0.3, 1, -0.2), Vector3.FORWARD, Vector3.LEFT, 0.78, skin, 0.15, bob, 0.25, HAUT, 260)
	_hand(b, Vector3(-0.395, 0.285, -0.092), Vector3(-0.35, -1, -0.3), Vector3.RIGHT, Vector3.FORWARD, 0.78, skin, 0.25, bob, 0.2, HAUT, 260)
	_los(b, bob)
	_paar(func(x: float) -> void:
		_blick(b, Vector3(x * 0.085, 0.565, -0.158), 0.05, Vector3(x * 0.2, 0, -1), Color("#3f7a3a"), skin.darkened(0.1), 0.2)
		_rohr(b, [Vector3(x * 0.04, 0.632, -0.196), Vector3(x * 0.09, 0.648, -0.186), Vector3(x * 0.135, 0.625, -0.16)], [0.006, 0.012, 0.005], Color("#7a5a3a"), FELL, 0.0, 5, 2))
	_rohr(b, [Vector3(-0.085, 0.418, -0.203), Vector3(-0.045, 0.39, -0.226), Vector3(0, 0.38, -0.234), Vector3(0.045, 0.39, -0.226), Vector3(0.085, 0.418, -0.203)], [0.005, 0.011, 0.013, 0.011, 0.005], Color("#6a2a22"), HAUT, 0.0, 6, 2)
	# Hut mit Lamellen, Kragen (Ring), Tupfen und Moos
	var dome := func(u: float, v: float) -> Vector3:
		var a := TAU * u
		var h := v * PI * 0.5
		var r := 0.5 * cos(h) * (1.0 + 0.03 * sin(a * 3.0 + 0.6))
		return Vector3(cos(a) * r, 0.66 + 0.51 * pow(sin(h), 0.9) + 0.02 * sin(a * 4.0) * (1.0 - v) + 0.012 * cos(h) * n.get_noise_2d(cos(a) * 3.0, sin(a) * 3.0 + v * 3.0), sin(a) * r)
	b.grid(11, 34, dome, red, HAUT, 0.3, func(_u: float, v: float) -> Color: return Color("#c8391c").lerp(red.darkened(0.12), smoothstep(0.0, 0.8, v)))
	b.grid(4, 44, func(u: float, v: float) -> Vector3:
		var a := TAU * u
		var edge: Vector3 = dome.call(u, 0.0)
		var r := lerpf(0.17, 1.0, v)
		var gill := 0.02 * (1.0 if roundi(u * 44.0) % 2 == 0 else -1.0) * sin(PI * v)
		return Vector3(edge.x * r, lerpf(0.72, edge.y, pow(v, 1.6)) - 0.012 * sin(PI * v) + gill, edge.z * r), Color("#ecdcbc"), HAUT, 0.0, func(u: float, _v: float) -> Color: return Color("#f0e2c6") if roundi(u * 44.0) % 2 else Color("#b99a72"))
	b.grid(3, 26, func(u: float, v: float) -> Vector3:
		var a := TAU * u
		return Vector3(cos(a) * (0.185 + 0.085 * v), 0.715 - 0.06 * v + 0.012 * sin(a * 9.0) * v, sin(a) * (0.175 + 0.08 * v)), skin.lightened(0.15), HAUT)
	for i in 15:
		var a := i * 2.4
		var v := 0.93 - 0.85 * sqrt(i / 14.0)
		var at: Vector3 = dome.call(fposmod(a / TAU, 1.0), v)
		var out_ := Vector3(at.x * 4.0, 1.2 * (at.y - 0.62) * 4.0, at.z * 4.0).normalized()
		var side := out_.cross(Vector3.RIGHT if absf(out_.x) < 0.8 else Vector3.UP).normalized()
		b.place = before * Transform3D(Basis(side, out_, side.cross(out_)), at + Vector3(0, 0.03, 0))
		_perle(b, Vector3(0, -0.004, 0), 0.03 + 0.03 * fposmod(i * 0.77, 1.0), Color("#f4ead4"), HAUT, 0.0, 5, 9, Vector3(1, 0.45, 0.85))
	b.place = before * Transform3D(Basis.IDENTITY, Vector3(0, 0.03, 0))
	# Ranke mit Blättern als Gürtel
	_ring(b, Vector3(0, 0.235, 0), 0.253, 0.017, Vector3(0.06, 1, 0), Color("#4a6b2c"), HOLZ, 0.0, 24, Vector3(1, 1, 0.92), Callable(), 5)
	for i in 6:
		var a := -PI / 2.0 + (i - 2.5) * 0.42
		var out_ := Vector3(cos(a), 0, sin(a) * 0.92)
		var at := out_ * 0.268 + Vector3(0, 0.23, 0)
		_rohr(b, [at, at + out_ * 0.022 + Vector3(0.02 * (i % 2), -0.045, 0), at + out_ * 0.012 + Vector3(0.03 * (i % 2), -0.1, 0)], [0.012, 0.036, 0.003], Color("#5f9a3a"), GLATT, 0.15, 6, 2, 0.2, Callable(), Vector3(-sin(a), 0, cos(a)))
	b.place = before
	b.move(0)


func _gummibaer(b: M, c: Color, m: Array, target: int) -> void:
	var k := Koerper.new(LACK, 0.92)
	k.ball(Vector3(0, 0.45, 0.04), Vector3(0.34, 0.4, 0.29), c, 0.08)
	k.ball(Vector3(0, 0.44, -0.12), Vector3(0.24, 0.27, 0.17), c, 0.06)
	k.ball(Vector3(0, 1.02, -0.02), Vector3(0.32, 0.31, 0.29), c, 0.07)
	k.ball(Vector3(0, 0.94, -0.27), Vector3(0.16, 0.115, 0.13), c, 0.045)
	k.ball(Vector3(0, 0.995, -0.385), Vector3(0.05, 0.036, 0.03), c, 0.015)
	k.cut(Vector3(0, 0.895, -0.39), Vector3(0.085, 0.014, 0.05), c.darkened(0.45), 0.018)
	_paar(func(x: float) -> void:
		k.ball(Vector3(x * 0.235, 1.315, 0.0), Vector3(0.13, 0.13, 0.085), c, 0.04)
		k.cut(Vector3(x * 0.24, 1.315, -0.1), Vector3(0.075, 0.075, 0.05), c.darkened(0.12), 0.03)
		k.cut(Vector3(x * 0.125, 1.08, -0.3), Vector3(0.055, 0.055, 0.05), c.darkened(0.15), 0.025)
		k.limb([Vector3(x * 0.29, 0.7, 0.0), Vector3(x * 0.37, 0.58, -0.14), Vector3(x * 0.23, 0.5, -0.27)], [0.135, 0.115, 0.115], c, 0.045)
		k.limb([Vector3(x * 0.2, 0.17, -0.02), Vector3(x * 0.27, 0.15, -0.24), Vector3(x * 0.27, 0.18, -0.37)], [0.17, 0.145, 0.14], c, 0.05)
		k.ball(Vector3(x * 0.27, 0.19, -0.42), Vector3(0.13, 0.165, 0.09), c, 0.04))
	k.relief = func(p: Vector3, _n: Vector3) -> float: return -maxf(0.0, 0.005 - p.y)
	k.tint = func(p: Vector3, n: Vector3, old: Color) -> Color:
		# Durchscheinend: dünne Stellen und Ränder heller und satter, unten dunkler
		var thin := smoothstep(0.55, 0.0, absf(n.z)) * 0.3 + smoothstep(0.24, 0.42, absf(p.x)) * 0.15 + smoothstep(1.2, 1.4, p.y) * 0.25
		return old.lightened(thin).darkened(0.25 * smoothstep(0.5, 0.0, p.y))
	_haut(b, k, m, 0.024, target)
	var start := b.points.size()
	_los(b, m)
	_paar(func(x: float) -> void:
		_perle(b, Vector3(x * 0.125, 1.08, -0.258), 0.045, c.darkened(0.72), LACK, 1.0, 6, 11, Vector3(0.9, 1.1, 0.9))
		_perle(b, Vector3(x * 0.125 + 0.014, 1.1, -0.298), 0.011, Color.WHITE, LACK, -1.0, 3, 5))
	b.move(0)
	_wichtig(b, start, 3.0)


func m_gummibaer(b: M) -> void:
	var before := b.place
	# Wackeln um den Fuß, jeder in seinem Takt
	for part: Array in [[Vector3(0.0, 0, 0.0), 1.02, 0.0, Color("#c8102e"), 0.0, 3400], [Vector3(0.93, 0, 0.25), 0.8, -0.3, Color("#3d9c1f"), 2.8, 2500], [Vector3(-0.86, 0, 0.3), 0.72, 0.35, Color("#e08a00"), -2.5, 2400]]:
		b.place = before * Transform3D(Basis.from_euler(Vector3(0, part[2], 0)).scaled(Vector3.ONE * part[1]), part[0])
		_gummibaer(b, part[3], [6, part[0] + Vector3(0, 0.03, 0), 4.0, 0.075, part[4]], part[5])
	b.place = before


# --- Rummelplatz ---

func m_clown(b: M) -> void:
	var blue := Color("#2b62c4")
	var yellow := Color("#efb928")
	var red := Color("#d02a2a")
	var white := Color("#f6f1ea")
	_mensch(b, {jacke = yellow, hose = blue, schuh = null, dick = 1.3, weit = 1.15, becken = Vector3(0, 0.74, 0.02), brust = Vector3(0, 1.06, 0.02), hals = Vector3(0, 1.28, 0.02), schulter = 0.2, ziel = 1400,
		knie = [Vector3(-0.15, 0.42, -0.06), Vector3(0.15, 0.42, -0.06)], fuss = [Vector3(-0.17, 0.14, 0.02), Vector3(0.17, 0.14, 0.02)],
		ellbogen = [Vector3(-0.42, 0.98, -0.1), Vector3(0.42, 0.98, -0.1)], hand = [Vector3(-0.52, 1.22, -0.26), Vector3(0.52, 1.3, -0.26)],
		arme = [{jacke = blue, buendchen = white, dick = 1.25, handschuh = white, dir = Vector3(-0.2, 0.9, -0.5), innen = Vector3(0, 0.4, -1), daumen = Vector3(-1, 0, 0), griff = 0.35, fan = 0.25}, {jacke = red, buendchen = white, dick = 1.25, handschuh = white, dir = Vector3(0.2, 0.9, -0.5), innen = Vector3(0, 0.4, -1), daumen = Vector3(1, 0, 0), griff = 0.35, fan = 0.25}]})
	_paar(func(x: float) -> void:
		_schuh(b, Vector3(x * 0.17, 0.145, 0.03), Vector3(x * 0.35, 0, -1), 1.55, red, [], Color("#8a1a1a"), 0.0, LACK, 420)
		_rohr(b, [Vector3(x * 0.17 - 0.05, 0.135, -0.1), Vector3(x * 0.19, 0.155, -0.11), Vector3(x * 0.21 + 0.05, 0.135, -0.1)], [0.014], white, STOFF, 0.0, 5, 2)
		# Rüschen an Bein und Ärmel
		_ring(b, Vector3(x * 0.17, 0.19, 0.02), 0.105, 0.032, Vector3.UP, white, STOFF, 0.0, 16, Vector3.ONE, Callable(), 5)
		_ring(b, Vector3(x * 0.51, 1.2 if x < 0.0 else 1.27, -0.25), 0.085, 0.028, Vector3(x * 0.1, 0.24, -0.16), white, STOFF, 0.0, 14, Vector3.ONE, Callable(), 5))
	# Knöpfe als Bommel
	for i in 3:
		_perle(b, Vector3(0, 1.12 - i * 0.13, -0.15 - 0.012 * i + (0.0 if i else 0.012)), 0.05, red, STRICK, 0.0, 6, 10)
	# Halskrause mit Falten, zwei Lagen
	for part: Array in [[0.26, 1.335, 0.035], [0.2, 1.37, 0.03]]:
		for side: float in [1.0, -1.0]:
			b.inside = side < 0.0
			b.grid(3, 44, func(u: float, v: float) -> Vector3:
				var a := TAU * u
				var r := lerpf(0.05, part[0], v)
				return Vector3(cos(a) * r, part[1] - 0.05 * v * v + sin(a * 11.0) * part[2] * v - side * 0.004, 0.02 + sin(a) * r), white, STOFF, 0.0, func(_u: float, v: float) -> Color: return red if v > 0.9 else white)
	b.inside = false
	# Kopf mit Schminke
	_kopf(b, Vector3(0, 1.56, -0.01), 1.28, {haut = Color("#f0d8c6"), lippe = Color("#d02a2a"), offen = 1.25, iris = Color("#2f7a4a"), braue = Color("#20304f"), m = [], ziel = 1200, weiss = white})
	_paar(func(x: float) -> void:
		_rohr(b, [Vector3(x * 0.065, 1.625, -0.166), Vector3(x * 0.063, 1.665, -0.165), Vector3(x * 0.06, 1.7, -0.15)], [0.022, 0.016, 0.003], blue, HAUT, 0.0, 7, 2, 0.35, Callable(), Vector3.RIGHT)
		_perle(b, Vector3(x * 0.09, 1.515, -0.128), 0.034, Color("#e8706a"), HAUT, 0.0, 4, 9, Vector3(1, 1, 0.5))
		var k := Koerper.new(FELL)
		var hair := Color("#e8601c")
		for i in 8:
			var a := i * 2.4
			k.ball(Vector3(x * (0.2 + 0.05 * cos(a)), 1.6 + 0.085 * sin(a) , 0.03 + 0.075 * cos(a * 1.7)), Vector3.ONE * 0.07, hair.lightened(0.08 * (i % 3)), 0.012)
		k.ball(Vector3(x * 0.21, 1.6, 0.03), Vector3.ONE * 0.09, hair, 0.02)
		var curl := FastNoiseLite.new()
		curl.frequency = 13.0
		k.relief = func(p: Vector3, _n: Vector3) -> float: return curl.get_noise_3dv(p) * 0.03
		_haut(b, k, [], 0.013, 640))
	_perle(b, Vector3(0, 1.527, -0.212), 0.056, red, LACK, 0.9, 7, 12)
	# Spitzhut mit Bommeln
	var before := b.place
	b.place = before * Transform3D(Basis.from_euler(Vector3(0.05, 0, -0.12)), Vector3(0.015, 1.69, 0.0))
	b.lathe([Vector2(0.125, 0.0), Vector2(0.13, 0.01), Vector2(0.09, 0.15), Vector2(0.045, 0.29), Vector2(0.008, 0.4), Vector2(0, 0.4)], 22, Color("#2f9a55"), STOFF, 0.1, 0.0, func(u: float, v: float) -> Color: return yellow if int(floorf(u * 5.0 + v * 2.0)) % 2 == 0 and v < 0.99 else Color("#2f9a55"))
	_perle(b, Vector3(0, 0.41, 0), 0.042, red, STRICK, 0.0, 6, 10)
	_ring(b, Vector3(0, 0.01, 0), 0.13, 0.022, Vector3.UP, white, STOFF, 0.0, 18, Vector3.ONE, Callable(), 5)
	b.place = before
	# Bälle im Kreis
	b.move(3, Vector3(0, 2.2, -0.38), 1.6)
	for i in 4:
		var a := TAU * i / 4.0 + 0.4
		var tone: Color = [red, blue, yellow, Color("#35a35a")][i]
		var at := Vector3(cos(a) * 0.77, 2.2 + sin(a) * 0.77, -0.38)
		_perle(b, at, 0.115, tone, LACK, 0.75, 9, 16)
		_ring(b, at, 0.108, 0.013, Vector3(sin(a), 0.4, 1), white, LACK, 0.6, 16, Vector3.ONE, Callable(), 4)
	b.move(0)


# --- Schmiede ---

## Zwerg, Füße bei y = 0, Höhe mit Helm 1.85. o: tunika, hose, bart, haut, stoff, helm ("horn", "krone"), ellbogen, hand, arme, sitzt.
func _zwerg(b: M, o: Dictionary) -> void:
	var here := b.place
	var g := {tunika = Color("#2f569c"), hose = Color("#4a3a2c"), bart = Color("#c4571e"), haut = Color("#d9946c"), leder = Color("#5b3820"), metall = Color("#8d95a3"), gold = Color("#cf9a35"), stein = false, helm = "horn", sitzt = false,
		ellbogen = [Vector3(-0.56, 0.9, 0.06), Vector3(0.56, 0.9, 0.06)], hand = [Vector3(-0.4, 0.68, -0.26), Vector3(0.4, 0.68, -0.26)], arme = [{}, {}], fein = 1.0}
	g.merge(o, true)
	var cloth := GLATT if g.stein else STOFF
	var hide := GLATT if g.stein else LEDER
	var k := Koerper.new(cloth)
	k.grain = 0.0
	k.ball(Vector3(0, 0.74, 0.0), Vector3(0.4, 0.34, 0.35), g.tunika, 0.08)
	k.ball(Vector3(0, 1.02, 0.02), Vector3(0.38, 0.24, 0.28), g.tunika, 0.1)
	_paar(func(x: float) -> void:
		k.ball(Vector3(x * 0.35, 1.1, 0.02), Vector3(0.15, 0.14, 0.15), g.tunika, 0.06)
		if g.sitzt:
			k.limb([Vector3(x * 0.2, 0.62, -0.05), Vector3(x * 0.3, 0.62, -0.42), Vector3(x * 0.32, 0.25, -0.44)], [0.21, 0.17, 0.14], g.hose, 0.06)
			k.limb([Vector3(x * 0.18, 0.64, 0.0), Vector3(x * 0.26, 0.66, -0.36)], [0.25, 0.22], g.tunika, 0.05, 2)
		else:
			k.limb([Vector3(x * 0.18, 0.55, 0), Vector3(x * 0.2, 0.3, -0.02), Vector3(x * 0.2, 0.2, 0.0)], [0.2, 0.155, 0.14], g.hose, 0.04))
	if not g.sitzt:   # Rockschoß der Tunika
		k.limb([Vector3(0, 0.6, 0), Vector3(0, 0.46, 0)], [0.35, 0.39], g.tunika, 0.05, 2)
		k.cut(Vector3(0, 0.13, 0), Vector3(0.56, 0.3, 0.54), g.tunika.darkened(0.45), 0.02)
		_paar(func(x: float) -> void: k.limb([Vector3(x * 0.18, 0.5, 0), Vector3(x * 0.2, 0.18, 0)], [0.165, 0.14], g.hose, 0.02, 2))
	var puff := _falten(0.017, 4.5, [Vector3(0, 0.6, -0.3), Vector3(-0.3, 0.62, -0.46) if g.sitzt else Vector3(-0.2, 0.3, 0), Vector3(0.3, 0.62, -0.46) if g.sitzt else Vector3(0.2, 0.3, 0)], 6)
	k.relief = func(p: Vector3, n: Vector3) -> float:
		var skirt := smoothstep(0.62, 0.44, p.y) * smoothstep(0.24, 0.34, Vector2(p.x, p.z).length())
		return float(puff.call(p, n)) + (0.016 * sin(atan2(p.x, p.z) * 15.0) * skirt if not g.sitzt else 0.0)
	_haut(b, k, [], 0.026, roundi(1500 * g.fein))
	for i in 2:
		var x := i * 2.0 - 1.0
		var a := {jacke = g.tunika, stoff = cloth, haut = g.haut, buendchen = g.leder, dick = 1.65, innen = Vector3(-x, 0, 0), daumen = Vector3(0, 0.6, -1), griff = 0.9, hand = 0.95, ziel = 480}
		a.merge(g.arme[i], true)
		if g.stein:
			a.handschuh = g.haut
		_arm(b, Vector3(x * 0.38, 1.1, 0.02), g.ellbogen[i], g.hand[i], a)
		var foot := Vector3(x * 0.32, 0.19, -0.42) if g.sitzt else Vector3(x * 0.21, 0.19, 0.0)
		_schuh(b, foot, Vector3(x * 0.25, 0, -1), 1.95, g.leder, [], g.leder.darkened(0.35), 0.04, hide, 360)
		_ring(b, foot + Vector3(0, 0.1, 0.01), 0.135, 0.045, Vector3.UP, g.leder.lightened(0.25) if not g.stein else g.leder, GLATT if g.stein else FELL, 0.0, 16, Vector3.ONE, Callable(), 5)
	# Gürtel mit Schnalle, Riemen über der Brust
	_ring(b, Vector3(0, 0.66, -0.01), 0.385, 0.05, Vector3.UP, g.leder, hide, 0.25, 28, Vector3(1.03, 1.35, 0.84 if g.sitzt else 0.92), Callable(), 5)
	_kasten(b, Vector3(0, 0.66, -0.395), Vector3(0.21, 0.17, 0.05), g.gold, GLATT if g.stein else LACK, 0.75, 0.35, 8, 18)
	_kasten(b, Vector3(0, 0.66, -0.415), Vector3(0.12, 0.09, 0.04), g.leder.darkened(0.2), hide, 0.1, 0.4, 6, 14)
	# Kopf: große Nase, buschige Brauen
	_kopf(b, Vector3(0, 1.39, -0.09), 1.42, {haut = g.haut, stoff = GLATT if g.stein else HAUT, glanz = 0.0 if g.stein else 0.12, nase = 1.75, iris = g.haut.darkened(0.5) if g.stein else Color("#3f6f8f"), weiss = g.haut.lightened(0.2) if g.stein else Color("#f6f1e8"), lippe = g.haut.darkened(0.2) if g.stein else Color("#b5604c"), braue = g.bart, ziel = roundi(1000 * g.fein), wange = 0.0 if g.stein else 0.3})
	var hairy := GLATT if g.stein else FELL
	_paar(func(x: float) -> void:
		_rohr(b, [Vector3(x * 0.03, 1.462, -0.275), Vector3(x * 0.08, 1.49, -0.272), Vector3(x * 0.145, 1.455, -0.22)], [0.018, 0.026, 0.008], g.bart, hairy, 0.0, 6, 3)
		# Schnurrbart
		_rohr(b, [Vector3(x * 0.01, 1.325, -0.292), Vector3(x * 0.09, 1.3, -0.3), Vector3(x * 0.17, 1.235, -0.27), Vector3(x * 0.235, 1.26, -0.235)], [0.03, 0.045, 0.034, 0.005], g.bart.lightened(0.06), hairy, 0.0, 8, 3))
	# Bart: breite Strähnen bis zum Gürtel
	var w := Koerper.new(hairy)
	w.grain = 0.0
	w.limb([Vector3(0, 1.24, -0.2), Vector3(0, 1.02, -0.32), Vector3(0, 0.78, -0.39)], [0.13, 0.15, 0.06], g.bart, 0.05)
	_paar(func(x: float) -> void:
		w.limb([Vector3(x * 0.155, 1.43, -0.07), Vector3(x * 0.155, 1.3, -0.14), Vector3(x * 0.11, 1.12, -0.25), Vector3(x * 0.1, 0.9, -0.34)], [0.035, 0.08, 0.12, 0.05], g.bart, 0.05)
		w.limb([Vector3(x * 0.13, 1.15, -0.24), Vector3(x * 0.2, 0.98, -0.3), Vector3(x * 0.17, 0.84, -0.35)], [0.09, 0.075, 0.02], g.bart, 0.04))
	w.cut(Vector3(0, 1.325, -0.3), Vector3(0.085, 0.055, 0.1), g.bart.darkened(0.3), 0.02)
	w.relief = func(p: Vector3, _n: Vector3) -> float:
		return 0.013 * sin(p.x * 95.0 + sin(p.y * 16.0) * 1.6 + p.z * 25.0)
	w.tint = func(p: Vector3, _n: Vector3, c: Color) -> Color:
		return c.darkened(0.22 * (0.5 - 0.5 * sin(p.x * 95.0 + sin(p.y * 16.0) * 1.6 + p.z * 25.0)))
	_haut(b, w, [], 0.0165, roundi(1000 * g.fein))
	for y: float in [0.8]:
		_ring(b, Vector3(0, y, -0.385), 0.055, 0.02, Vector3(0, 1, -0.3), g.gold, GLATT if g.stein else LACK, 0.7, 14, Vector3.ONE, Callable(), 5)
	# Hinterkopf: Haar
	var back := Koerper.new(hairy)
	back.grain = 0.0
	back.ball(Vector3(0, 1.4, 0.0), Vector3(0.195, 0.2, 0.18), g.bart, 0.04)
	back.limb([Vector3(0, 1.36, 0.1), Vector3(0, 1.2, 0.17)], [0.15, 0.1], g.bart, 0.05, 2)
	back.cut(Vector3(0, 1.36, -0.24), Vector3(0.24, 0.28, 0.19), g.bart, 0.02)
	back.relief = func(p: Vector3, _n: Vector3) -> float: return 0.008 * sin(p.x * 80.0 + p.y * 12.0)
	_haut(b, back, [], 0.02, 320)
	if g.helm == "horn":
		var metal: Color = g.metall
		b.lathe_at(Vector3(0, 1.455, -0.045), [Vector2(0.222, 0.0), Vector2(0.228, 0.02), Vector2(0.222, 0.09), Vector2(0.19, 0.19), Vector2(0.12, 0.265), Vector2(0.035, 0.295), Vector2(0.02, 0.33), Vector2(0, 0.335)], 26, metal, LACK, 0.55)
		_ring(b, Vector3(0, 1.48, -0.045), 0.226, 0.026, Vector3.UP, g.gold, LACK, 0.7, 28, Vector3(1, 1.3, 1), Callable(), 6)
		_rohr(b, [Vector3(0, 1.49, -0.275), Vector3(0, 1.56, -0.268), Vector3(0, 1.65, -0.238), Vector3(0, 1.728, -0.166), Vector3(0, 1.762, -0.085), Vector3(0, 1.762, -0.005), Vector3(0, 1.728, 0.076), Vector3(0, 1.65, 0.148), Vector3(0, 1.56, 0.178), Vector3(0, 1.49, 0.185)], [0.026], g.gold, LACK, 0.7, 7, 2, 0.6, Callable(), Vector3.RIGHT)
		for i in 10:
			var a := TAU * (i + 0.5) / 10.0
			_perle(b, Vector3(cos(a) * 0.25, 1.48, -0.045 + sin(a) * 0.25), 0.015, g.gold.lightened(0.2), LACK, 0.8, 3, 5)
		var horns := b.points.size()
		_paar(func(x: float) -> void:
			b.rod(Vector3(x * 0.19, 1.57, -0.045), Vector3(x * 0.245, 1.59, -0.045), 0.062, 0.052, g.gold, LACK, 0.7, 14)
			_nur_fern(b, func(f: M) -> void:
				var to := f.place
				f.place = here
				_stock(f, Vector3(x * 0.2, 1.57, -0.045), Vector3(x * 0.37, 1.65, -0.05), 0.055, Color("#e9dcc0"), HOLZ, 0.2, 0.8)
				_stock(f, Vector3(x * 0.36, 1.64, -0.05), Vector3(x * 0.415, 1.85, -0.07), 0.045, Color("#c9b894"), HOLZ, 0.2, 0.15)
				f.place = to)
			_rohr(b, [Vector3(x * 0.22, 1.58, -0.045), Vector3(x * 0.33, 1.61, -0.05), Vector3(x * 0.41, 1.72, -0.06), Vector3(x * 0.415, 1.85, -0.07)], [0.052, 0.046, 0.032, 0.005], Color("#e9dcc0"), HOLZ, 0.4, 9, 4, 1.0, func(_u: float, v: float) -> Color: return Color("#e9dcc0").lerp(Color("#6a5236"), smoothstep(0.7, 1.0, v)).darkened(0.12 * float(int(v * 14.0) % 2))))
		_nur_nah(b, horns)


func _hammer(b: M, hand: Vector3, dir: Vector3, long: float, head: Vector3, size: Vector3, grip := 0.12, steel := Color("#6f7682")) -> void:
	var d := dir.normalized()
	var start := b.points.size()
	b.rod(hand - d * grip, hand + d * long, 0.024, 0.021, Color("#7a4e2a"), HOLZ, 0.2, 9)
	var top := hand + d * long
	var before := b.place
	var z := head.normalized()
	b.place = before * Transform3D(Basis(d.cross(z), d, z), top)
	_kasten(b, Vector3.ZERO, size, steel, LACK, 0.5, 0.3, 8, 18)
	_kasten(b, Vector3(0, 0, -size.z * 0.43), Vector3(size.x * 1.14, size.y * 1.14, size.z * 0.16), steel.darkened(0.2), LACK, 0.5, 0.3, 5, 14)
	_kasten(b, Vector3(0, 0, size.z * 0.43), Vector3(size.x * 1.14, size.y * 1.14, size.z * 0.16), steel.darkened(0.2), LACK, 0.5, 0.3, 5, 14)
	var there := b.place
	b.place = before
	_nur_nah(b, start)
	var a := b.move_a
	var c := b.move_b
	_nur_fern(b, func(g: M) -> void:
		var own := g.place
		g.move_a = a
		g.move_b = c
		g.place = before
		_stock(g, hand - d * grip, top, 0.028, Color("#7a4e2a"), HOLZ)
		g.place = there
		_quader(g, Vector3.ZERO, size * Vector3(1.05, 1.05, 1.0), steel, LACK, 0.4)
		g.place = own
		g.move(0))


func m_schmiedezwerg(b: M) -> void:
	var before := b.place
	var at := Vector3(-0.22, 0, 0.48)
	b.place = before * Transform3D(Basis.IDENTITY, at)
	var swing := [4, at + Vector3(0.38, 1.1, 0.02), 4.0, 0.44, 0.0]
	_zwerg(b, {ellbogen = [Vector3(-0.5, 0.88, -0.12), Vector3(0.5, 1.08, -0.24)], hand = [Vector3(-0.2, 0.96, -0.5), Vector3(0.44, 1.32, -0.42)],
		arme = [{griff = 0.95, dir = Vector3(0.6, 0.1, -0.8), innen = Vector3(0.3, -1, 0), daumen = Vector3(0, 0.3, -1)}, {griff = 1.0, dir = Vector3(-0.2, 0.7, -0.7), innen = Vector3(-1, 0, 0), daumen = Vector3(0, 0.6, -1), m = swing}]})
	# Lederschürze
	b.grid(8, 12, func(u: float, v: float) -> Vector3:
		var a := lerpf(-0.75, 0.75, 1.0 - u)
		var y := lerpf(0.36, 0.64, v)
		return Vector3(sin(a) * 0.44, y, -cos(a) * (0.43 - 0.02 * v) + 0.015 * sin(a * 9.0) * (1.0 - v)), Color("#7a4c2a"), LEDER, 0.15)
	_los(b, swing)
	_hammer(b, Vector3(0.425, 1.39, -0.5), Vector3(0, 0.55, -0.84), 0.4, Vector3(0, 0.84, 0.55), Vector3(0.17, 0.17, 0.32))
	b.move(0)
	# Zange mit glühendem Eisen
	for x: float in [-0.012, 0.012]:
		_rohr(b, [Vector3(-0.2 + x * 2.0, 0.93, -0.4), Vector3(-0.04 + x, 0.98, -0.62), Vector3(0.12 - x, 1.03, -0.78)], [0.013], Color("#3b3f47"), LACK, 0.4, 6, 3)
	b.place = before
	# Amboss auf Eichenklotz
	var start := b.points.size()
	var wood := Color("#7a5232")
	b.lathe_at(Vector3(0.36, -0.02, -0.5), [Vector2(0, 0), Vector2(0.36, 0), Vector2(0.37, 0.03), Vector2(0.33, 0.25), Vector2(0.34, 0.5), Vector2(0.32, 0.53), Vector2(0, 0.53)], 22, wood, HOLZ)
	for y: float in [0.13, 0.41]:
		_ring(b, Vector3(0.36, y, -0.5), 0.343, 0.024, Vector3.UP, Color("#3b3f47"), BLECH, 0.4, 24, Vector3(1, 1.4, 1), Callable(), 5)
	var iron := Color("#565d69")
	_kasten(b, Vector3(0.36, 0.565, -0.5), Vector3(0.5, 0.12, 0.36), iron, LACK, 0.4, 0.3, 6, 18)
	b.grid(8, 20, func(u: float, v: float) -> Vector3:
		var a := TAU * u
		var w := 0.6 + 0.4 * pow(absf(v * 2.0 - 1.0), 2.0)
		return Vector3(0.36 + signf(cos(a)) * pow(absf(cos(a)), 0.45) * 0.19 * w, lerpf(0.6, 0.84, v), -0.5 + signf(sin(a)) * pow(absf(sin(a)), 0.45) * 0.13 * w), iron, LACK, 0.4)
	_kasten(b, Vector3(0.36, 0.91, -0.5), Vector3(0.62, 0.19, 0.3), iron.lightened(0.08), LACK, 0.55, 0.2, 9, 22)
	_rohr(b, [Vector3(0.62, 0.92, -0.5), Vector3(0.85, 0.925, -0.5), Vector3(1.08, 0.955, -0.5), Vector3(1.27, 0.98, -0.5)], [0.125, 0.105, 0.065, 0.008], iron.lightened(0.08), LACK, 0.55, 14, 3)
	_kasten(b, Vector3(0.02, 0.94, -0.5), Vector3(0.2, 0.11, 0.26), iron.lightened(0.08), LACK, 0.55, 0.3, 6, 14)
	_kasten(b, Vector3(0.06, 1.03, -0.35), Vector3(0.44, 0.045, 0.07), Color("#ff8a24"), LACK, -1.0, 0.4, 5, 14, Vector3(0, 0.5, 0))
	_nur_nah(b, start)
	_nur_fern(b, func(g: M) -> void:
		_walze(g, Vector3(0.36, -0.02, -0.5), [Vector2(0.37, 0), Vector2(0.33, 0.25), Vector2(0.34, 0.52), Vector2(0, 0.53)], 8, wood, HOLZ)
		_walze(g, Vector3(0.36, 0, -0.5), [Vector2(0.27, 0.5), Vector2(0.24, 0.62), Vector2(0.13, 0.7), Vector2(0.18, 0.84)], 6, iron, LACK, 0.4)
		_quader(g, Vector3(0.3, 0.91, -0.5), Vector3(0.74, 0.18, 0.28), iron.lightened(0.08), LACK, 0.4)
		_stock(g, Vector3(0.62, 0.92, -0.5), Vector3(1.27, 0.98, -0.5), 0.13, iron.lightened(0.08), LACK, 0.4, 0.1)
		_quader(g, Vector3(0.06, 1.03, -0.36), Vector3(0.42, 0.045, 0.09), Color("#ff8a24"), LACK, -1.0))
	start = b.points.size()
	# Funken
	for i in 3:
		b.move(13, Vector3(0.4, 1.3, -0.5), 5.0, 1.0, i)
		for j in 5:
			var a := i * 2.1 + j * 1.27
			var c := Vector3(0.2 + cos(a) * (0.16 + 0.05 * j), 1.1 + 0.05 * i + 0.055 * j, -0.5 + sin(a) * 0.2)
			var d := Vector3(cos(a), 0.8, sin(a)).normalized() * 0.05
			b.spike(c - d, c + d, 0.012, Color("#ffd65a"), LACK, -1.0, 3)
	b.move(0)
	_nur_nah(b, start)


func m_zwergmusik(b: M) -> void:
	var cheer := [4, Vector3(0.38, 1.1, 0.02), 4.0, 0.22, 2.0]
	var red := Color("#9c2a26")
	_zwerg(b, {tunika = red, bart = Color("#e6e0d2"), ellbogen = [Vector3(-0.6, 0.86, 0.0), Vector3(0.6, 1.1, -0.16)], hand = [Vector3(-0.36, 0.74, -0.32), Vector3(0.58, 1.42, -0.26)],
		arme = [{griff = 0.5, dir = Vector3(1, 0, -0.35), innen = Vector3(0.3, 0, 1), daumen = Vector3(0, 1, 0)}, {griff = 0.95, dir = Vector3(-0.35, 0.75, -0.55), innen = Vector3(-1, 0, -0.2), daumen = Vector3(0, 1, 0.5), m = cheer}]})
	var wood := Color("#9a6232")
	var iron := Color("#454b57")
	var mug := func(at: Vector3) -> void:
		var from := b.points.size()
		b.lathe_at(at, [Vector2(0, 0), Vector2(0.09, 0), Vector2(0.095, 0.015), Vector2(0.086, 0.1), Vector2(0.088, 0.19), Vector2(0.08, 0.195), Vector2(0, 0.185)], 16, wood.lightened(0.12), HOLZ, 0.2)
		for y: float in [0.035, 0.155]:
			_ring(b, at + Vector3(0, y, 0), 0.088, 0.009, Vector3.UP, iron, LACK, 0.6, 16, Vector3(1, 1.6, 1), Callable(), 4)
		_rohr(b, [at + Vector3(0.08, 0.16, 0), at + Vector3(0.155, 0.15, 0), at + Vector3(0.155, 0.05, 0), at + Vector3(0.085, 0.04, 0)], [0.016], iron, LACK, 0.5, 6, 3)
		b.blob(at + Vector3(0, 0.205, 0), Vector3(0.092, 0.05, 0.092), Color("#fbf6ea"), SCHNEE, 0.1, 0.25, 4, 0.6)
		_rohr(b, [at + Vector3(-0.07, 0.2, -0.05), at + Vector3(-0.093, 0.15, -0.055), at + Vector3(-0.09, 0.1, -0.05)], [0.02, 0.016, 0.01], Color("#fbf6ea"), SCHNEE, 0.1, 5, 2)
		_nur_nah(b, from)
		var a := b.move_a
		var c := b.move_b
		_nur_fern(b, func(g: M) -> void:
			g.move_a = a
			g.move_b = c
			_walze(g, at, [Vector2(0.09, 0), Vector2(0.09, 0.19)], 6, wood.lightened(0.12), HOLZ)
			_walze(g, at, [Vector2(0.095, 0.17), Vector2(0.09, 0.23), Vector2(0, 0.26)], 6, Color("#fbf6ea"), SCHNEE)
			g.move(0))
	_los(b, cheer)
	mug.call(Vector3(0.505, 1.43, -0.33))
	b.move(0)
	# Fass mit Dauben, Reifen, Zapfhahn
	var c := Vector3(0.95, -0.06, 0.2)
	var before := b.place
	var start := b.points.size()
	b.place = before * Transform3D(Basis.IDENTITY.scaled(Vector3(1.13, 1.0, 1.13)), c)
	b.grid(12, 40, func(u: float, v: float) -> Vector3:
		var a := TAU * u
		var bulge := 0.33 + 0.085 * sin(PI * v)
		var r := bulge * (1.0 - (0.022 if roundi(u * 40.0) % 4 == 0 else 0.0))
		return Vector3(cos(a) * r, v * 0.98, sin(a) * r), wood, HOLZ, 0.1, func(u: float, _v: float) -> Color:
			var i := roundi(u * 40.0)
			return wood.darkened(0.45) if i % 4 == 0 else wood.darkened(0.14 * float((i / 4) % 3)))
	b.lathe([Vector2(0.335, 0.98), Vector2(0.305, 0.985), Vector2(0.3, 0.95), Vector2(0, 0.95)], 28, wood.darkened(0.12), HOLZ, 0.1)
	b.lathe([Vector2(0, 0.0), Vector2(0.33, 0.0)], 20, wood.darkened(0.3), HOLZ)
	for y: float in [0.07, 0.28, 0.7, 0.91]:
		b.lathe([Vector2(0.335 + 0.085 * sin(PI * (y - 0.03) / 0.98), y - 0.032), Vector2(0.348 + 0.085 * sin(PI * y / 0.98), y - 0.028), Vector2(0.348 + 0.085 * sin(PI * y / 0.98), y + 0.028), Vector2(0.335 + 0.085 * sin(PI * (y + 0.03) / 0.98), y + 0.032)], 30, iron, BLECH, 0.45)
	b.rod(Vector3(0, 0.36, -0.4), Vector3(0, 0.36, -0.56), 0.035, 0.028, Color("#cf9a35"), LACK, 0.7, 12)
	b.rod(Vector3(0, 0.36, -0.52), Vector3(0, 0.27, -0.53), 0.024, 0.02, Color("#cf9a35"), LACK, 0.7, 10)
	_kasten(b, Vector3(0, 0.42, -0.5), Vector3(0.12, 0.03, 0.03), Color("#cf9a35"), LACK, 0.7, 0.5, 5, 10)
	b.place = before
	_nur_nah(b, start)
	_nur_fern(b, func(g: M) -> void:
		_walze(g, c, [Vector2(0.36, 0), Vector2(0.45, 0.3), Vector2(0.45, 0.68), Vector2(0.36, 0.98), Vector2(0, 0.95)], 8, wood, HOLZ)
		for y: float in [0.24, 0.66]:
			_walze(g, c, [Vector2(0.45, y), Vector2(0.462, y + 0.07)], 8, iron, BLECH, 0.3))
	mug.call(c + Vector3(-0.08, 0.95, -0.05))
	b.move(0)


func m_zwergenkoenig(b: M) -> void:
	var stone := Color("#8d8798")
	var dark := Color("#5d5966")
	var gold := Color("#c98f24")
	var start := b.points.size()
	# Stufen und Thron
	_kasten(b, Vector3(0, 0.36, -0.35), Vector3(6.0, 0.72, 4.3), dark, FELS, 0.0, 0.08, 8, 28)
	_kasten(b, Vector3(0, 0.78, -0.35), Vector3(5.86, 0.14, 4.16), gold, LACK, 0.6, 0.07, 5, 24)
	_kasten(b, Vector3(0, 0.98, -0.05), Vector3(4.4, 0.42, 3.5), stone, FELS, 0.0, 0.08, 6, 24)
	_kasten(b, Vector3(0, 1.95, 0.75), Vector3(2.9, 1.7, 1.7), dark, FELS, 0.0, 0.12, 8, 22)
	_kasten(b, Vector3(0, 3.4, 1.5), Vector3(2.9, 4.4, 0.55), dark, FELS, 0.0, 0.12, 8, 22)
	_kasten(b, Vector3(0, 5.55, 1.5), Vector3(3.25, 0.3, 0.68), gold, LACK, 0.6, 0.15, 5, 22)
	_paar(func(x: float) -> void:
		_kasten(b, Vector3(x * 1.55, 2.0, 0.5), Vector3(0.5, 1.95, 2.0), stone, FELS, 0.0, 0.14, 8, 20)
		_kasten(b, Vector3(x * 1.55, 3.03, 0.45), Vector3(0.62, 0.2, 2.15), gold, LACK, 0.6, 0.2, 5, 18)
		b.rod(Vector3(x * 1.5, 1.1, 1.5), Vector3(x * 1.5, 6.0, 1.5), 0.24, 0.2, stone, FELS, 0.0, 10)
		b.spike(Vector3(x * 1.5, 5.9, 1.5), Vector3(x * 1.5, 6.6, 1.5), 0.26, gold, LACK, 0.7, 6)
		# Runen auf den Stufen
		for i in 4:
			var c := Vector3(x * (0.55 + i * 0.6), 0.4, -2.5)
			_kasten(b, c, Vector3(0.07, 0.34, 0.05), gold, LACK, 0.6, 0.3, 4, 8)
			_kasten(b, c + Vector3(0.07, 0.07 * (1 - i % 3), 0), Vector3(0.2, 0.06, 0.05), gold, LACK, 0.6, 0.3, 4, 8, Vector3(0, 0, 0.7 if i % 2 else -0.7))
		# Feuerschale
		var f := Vector3(x * 2.4, 0.84, -1.9)
		b.lathe_at(f, [Vector2(0, 0), Vector2(0.27, 0), Vector2(0.28, 0.07), Vector2(0.13, 0.16), Vector2(0.1, 0.38), Vector2(0.2, 0.5), Vector2(0.36, 0.64), Vector2(0.38, 0.72), Vector2(0.32, 0.72), Vector2(0, 0.62)], 18, dark, FELS)
		_ring(b, f + Vector3(0, 0.71, 0), 0.36, 0.035, Vector3.UP, gold, LACK, 0.7, 18, Vector3.ONE, Callable(), 5)
		for i in 7:
			var a := TAU * i / 6.0
			var out_ := Vector3(cos(a), 0, sin(a)) * (0.18 if i < 6 else 0.0)
			b.move(10, f + out_ + Vector3(0, 0.76, 0), 9.0 + i, 0.16, i * 1.7)
			_rohr(b, [f + out_ * 0.6 + Vector3(0, 0.62, 0), f + out_ * 1.15 + Vector3(0, 0.8, 0), f + out_ * 0.6 + Vector3(0.03 * sin(i * 2.0), 1.05 if i < 6 else 1.3, 0)], [0.07, 0.11, 0.006], Color("#ff7a1c") if i % 2 else Color("#ffb52e"), LACK, -1.0, 6, 2)
			b.move(0))
	_nur_nah(b, start)
	_nur_fern(b, func(g: M) -> void:
		for part: Array in [[Vector3(0, 0.36, -0.35), Vector3(6.0, 0.72, 4.3), dark, FELS], [Vector3(0, 0.78, -0.35), Vector3(5.86, 0.14, 4.16), gold, LACK], [Vector3(0, 0.98, -0.05), Vector3(4.4, 0.42, 3.5), stone, FELS],
				[Vector3(0, 1.95, 0.75), Vector3(2.9, 1.7, 1.7), dark, FELS], [Vector3(0, 3.4, 1.5), Vector3(2.9, 4.4, 0.55), dark, FELS], [Vector3(0, 5.55, 1.5), Vector3(3.25, 0.3, 0.68), gold, LACK]]:
			_quader(g, part[0], part[1], part[2], part[3], 0.4 if part[3] == LACK else 0.0)
		_paar(func(x: float) -> void:
			_quader(g, Vector3(x * 1.55, 2.0, 0.5), Vector3(0.5, 1.95, 2.0), stone, FELS)
			_quader(g, Vector3(x * 1.55, 3.03, 0.45), Vector3(0.62, 0.2, 2.15), gold, LACK, 0.4)
			_stock(g, Vector3(x * 1.5, 5.0, 1.5), Vector3(x * 1.5, 6.6, 1.5), 0.26, gold, LACK, 0.4, 0.05)
			var f := Vector3(x * 2.4, 0.84, -1.9)
			_walze(g, f, [Vector2(0.28, 0), Vector2(0.12, 0.2), Vector2(0.38, 0.7), Vector2(0, 0.66)], 6, dark, FELS)
			g.move(10, f + Vector3(0, 0.76, 0), 9.0, 0.16, x)
			_walze(g, f, [Vector2(0.2, 0.62), Vector2(0.24, 0.82), Vector2(0.0, 1.3)], 5, Color("#ff9a24"), LACK, -1.0)
			g.move(0)))
	# Der König
	var before := b.place
	b.place = before * Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 3.55), Vector3(0, 1.17, 0.38))
	_zwerg(b, {stein = true, sitzt = true, helm = "krone", tunika = stone, hose = stone.darkened(0.1), haut = stone.lightened(0.12), bart = stone.lightened(0.05), leder = stone.darkened(0.25), gold = gold, fein = 1.05,
		ellbogen = [Vector3(-0.54, 0.84, -0.12), Vector3(0.54, 0.84, -0.12)], hand = [Vector3(-0.14, 0.76, -0.55), Vector3(0.14, 0.86, -0.55)],
		arme = [{griff = 0.9, dir = Vector3(0.8, 0.1, -0.5), innen = Vector3(0.3, 0, 1), daumen = Vector3(0, 1, 0)}, {griff = 0.9, dir = Vector3(-0.8, 0.1, -0.5), innen = Vector3(-0.3, 0, 1), daumen = Vector3(0, 1, 0)}]})
	# Umhang mit Falten
	var extra := b.points.size()
	b.grid(8, 26, func(u: float, v: float) -> Vector3:
		var a := lerpf(-1.75, 1.75, u)
		var y := lerpf(0.5, 1.2, v)
		var r := lerpf(0.46, 0.41, v) + 0.018 * sin(a * 12.0) * (1.0 - v)
		return Vector3(sin(a) * r, y, 0.02 + cos(a) * r * 0.72), stone.darkened(0.16), GLATT)
	# Streithammer steht zwischen den Füßen
	b.rod(Vector3(0, 0.12, -0.585), Vector3(0, 1.0, -0.585), 0.032, 0.03, stone.darkened(0.3), FELS, 0.0, 10)
	_perle(b, Vector3(0, 1.02, -0.585), 0.05, gold, LACK, 0.7, 6, 10)
	_kasten(b, Vector3(0, 0.13, -0.585), Vector3(0.44, 0.23, 0.22), stone.darkened(0.12), FELS, 0.0, 0.22, 8, 18)
	_paar(func(x: float) -> void:
		_kasten(b, Vector3(x * 0.2, 0.13, -0.585), Vector3(0.05, 0.25, 0.24), gold, LACK, 0.6, 0.2, 5, 14))
	_nur_nah(b, extra)
	var king := b.place
	_nur_fern(b, func(g: M) -> void:
		var to := g.place
		g.place = king
		_stock(g, Vector3(0, 0.12, -0.585), Vector3(0, 1.05, -0.585), 0.04, stone.darkened(0.3), FELS)
		_quader(g, Vector3(0, 0.13, -0.585), Vector3(0.44, 0.23, 0.22), stone.darkened(0.12), FELS)
		_paar(func(x: float) -> void:
			_quader(g, Vector3(x * 0.25, 0.64, -0.24), Vector3(0.24, 0.24, 0.42), stone.darkened(0.1), FELS)
			_quader(g, Vector3(x * 0.31, 0.36, -0.43), Vector3(0.18, 0.56, 0.18), stone.darkened(0.1), FELS))
		g.place = to)
	# Krone
	var crown := b.points.size()
	b.lathe_at(Vector3(0, 1.5, -0.045), [Vector2(0.205, 0.0), Vector2(0.228, 0.0), Vector2(0.232, 0.02), Vector2(0.236, 0.1), Vector2(0.225, 0.105), Vector2(0.21, 0.09)], 26, gold, LACK, 0.75)
	_perle(b, Vector3(0, 1.54, -0.045), 0.2, stone.lightened(0.05), FELS, 0.0, 6, 16, Vector3(1, 0.55, 1))
	for i in 9:
		var a := TAU * i / 9.0 - PI / 2.0
		var way := Vector3(cos(a), 0, sin(a))
		var top := 0.31 if i == 0 else 0.24
		_rohr(b, [Vector3(0, 1.57, -0.045) + way * 0.226, Vector3(0, 1.64, -0.045) + way * 0.235, Vector3(0, 1.6 + top, -0.045) + way * 0.255], [0.075, 0.055, 0.008], gold, LACK, 0.75, 7, 2, 0.28, Callable(), Vector3(-way.z, 0, way.x))
		_perle(b, Vector3(0, 1.555, -0.045) + way * 0.236, 0.026, [Color("#c4202c"), Color("#2a62c4"), Color("#2f9a55")][i % 3], 15, 0.9, 4, 8)
	_nur_nah(b, crown)
	_nur_fern(b, func(g: M) -> void:
		var to := g.place
		g.place = king
		for way: float in [1.0, -1.0]:
			g.grid(1, 18, func(u: float, v: float) -> Vector3:
				var a := TAU * u * way - PI / 2.0
				var tip := roundi(u * 18.0) % 2 == 0
				return Vector3(cos(a) * lerpf(0.225, 0.25, v), 1.5 + v * (0.35 if tip else 0.12), -0.045 + sin(a) * lerpf(0.225, 0.25, v)), gold, LACK, 0.6)
		g.place = to)
	b.place = before


# --- Oase ---

func m_teppichflieger(b: M) -> void:
	var fly := [7, Vector3.ZERO, 1.6, 0.42, 0.0]
	_los(b, fly)
	var red := Color("#9c1f33")
	var navy := Color("#26305f")
	var gold := Color("#dca63a")
	var cream := Color("#f0dfba")
	var wave := func(x: float, z: float) -> float:
		return 0.1 * sin(z * 2.1 + 0.5) + 0.04 * sin(z * 4.3 + x * 1.5) - 0.05 * pow(absf(x) / 1.1, 3.0) - 0.06
	var pattern := func(u: float, v: float) -> Color:
		var x := absf(u - 0.5) * 2.3
		var z := absf(v - 0.5) * 3.5
		var rim := minf(1.15 - x, 1.75 - z)
		if rim < 0.09:
			return gold
		if rim < 0.3:
			return navy if int((x if 1.15 - x > 1.75 - z else z) * 9.0) % 2 else cream
		if rim < 0.38:
			return gold
		var d := x * 1.5 + z
		if d < 0.28:
			return cream
		if d < 0.5:
			return navy
		if d < 0.68:
			return gold
		return red.lightened(0.12) if int(d * 5.0) % 2 else red
	for side: float in [1.0, -1.0]:
		b.inside = side < 0.0
		var rows := 38 if side > 0.0 else 16
		var cols := 26 if side > 0.0 else 6
		b.grid(rows, cols, func(u: float, v: float) -> Vector3:
			var x := (u - 0.5) * 2.24
			var z := (v - 0.5) * 3.44
			return Vector3(x, wave.call(x, z) + side * 0.018, z), red, STRICK if side > 0.0 else STOFF, 0.0, pattern if side > 0.0 else Callable())
	b.inside = false
	# Rand als Wulst, Fransen, Quasten
	_paar(func(x: float) -> void:
		var way: Array = range(15).map(func(i: int) -> Vector3:
			var z := (i / 14.0 - 0.5) * 3.44
			return Vector3(x * 1.12, wave.call(1.12, z), z))
		_rohr(b, way, [0.028], gold, STOFF, 0.0, 6, 1)
		for z: float in [-1.72, 1.72]:
			for i in 14:
				var a := x * (0.06 + i * 0.077)
				var root := Vector3(a, wave.call(a, z), z)
				_stock(b, root, root + Vector3(0.01 * sin(i * 2.0), -0.035 - 0.02 * (i % 2), signf(z) * 0.085), 0.013, cream, STOFF)
			var c := Vector3(x * 1.12, wave.call(1.12, z) - 0.01, z)
			_perle(b, c, 0.055, gold, LACK, 0.6, 6, 10)
			_rohr(b, [c, c + Vector3(x * 0.012, -0.08, 0), c + Vector3(x * 0.02, -0.17, 0)], [0.03, 0.05, 0.06], gold.darkened(0.1), STOFF, 0.0, 9, 2, 1.0, func(u: float, _v: float) -> Color: return gold if int(u * 9.0) % 2 else gold.darkened(0.3)))
	# Händler: Pluderhose, Weste, Schärpe, Turban
	var ground: float = wave.call(0.0, -0.1) + 0.02
	var before := b.place
	var teal := Color("#1f8a86")
	var skin := Color("#a8683f")
	b.place = before * Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.98), Vector3(0, ground, -0.1))
	_mensch(b, {jacke = teal, hose = Color("#e8d3a4"), haut = skin, schuh = Color("#b8322c"), dick = 1.08, weit = 1.5, m = fly, ziel = 1450, becken = Vector3(0, 0.78, 0.02), brust = Vector3(0, 1.08, 0.0), hals = Vector3(0, 1.27, -0.02), kragen = gold,
		knie = [Vector3(-0.17, 0.44, -0.07), Vector3(0.17, 0.44, 0.02)], fuss = [Vector3(-0.17, 0.095, -0.14), Vector3(0.17, 0.095, 0.12)],
		ellbogen = [Vector3(-0.4, 1.06, -0.06), Vector3(0.36, 1.22, 0.02)], hand = [Vector3(-0.42, 1.04, -0.3), Vector3(0.42, 1.48, -0.06)],
		arme = [{jacke = cream, buendchen = gold, griff = 0.5, dir = Vector3(0, 0.15, -1), innen = Vector3.UP, daumen = Vector3(-1, 0, 0)}, {jacke = cream, buendchen = gold, griff = 0.12, dir = Vector3(0.1, 1, -0.1), innen = Vector3.FORWARD, daumen = Vector3.LEFT, fan = 0.22}]})
	_kopf(b, Vector3(0, 1.46, -0.05), 1.16, {haut = skin, m = fly, braue = Color("#1f1612"), iris = Color("#2c1a0e"), nase = 1.35, offen = 0.9})
	var beard := Koerper.new(FELL)
	var black := Color("#241a16")
	beard.limb([Vector3(0, 1.355, -0.15), Vector3(0, 1.29, -0.175), Vector3(0, 1.2, -0.185)], [0.045, 0.038, 0.008], black, 0.03)
	_paar(func(x: float) -> void: beard.limb([Vector3(x * 0.125, 1.44, -0.05), Vector3(x * 0.1, 1.375, -0.1), Vector3(x * 0.03, 1.33, -0.155)], [0.012, 0.024, 0.03], black, 0.02))
	beard.relief = func(p: Vector3, _n: Vector3) -> float: return 0.003 * sin(p.x * 220.0)
	_haut(b, beard, fly, 0.009, 420)
	_los(b, fly)
	_paar(func(x: float) -> void:
		_rohr(b, [Vector3(x * 0.004, 1.403, -0.2), Vector3(x * 0.045, 1.4, -0.198), Vector3(x * 0.09, 1.385, -0.165), Vector3(x * 0.12, 1.42, -0.15)], [0.01, 0.014, 0.01, 0.002], black, FELL, 0.0, 6, 3)
		# Schuhspitzen eingerollt
		var foot := Vector3(-0.17, 0.05, -0.3) if x < 0.0 else Vector3(0.17, 0.05, -0.04)
		_rohr(b, [foot + Vector3(0, 0, 0.03), foot + Vector3(0, 0.02, -0.06), foot + Vector3(0, 0.09, -0.09), foot + Vector3(0, 0.1, -0.05)], [0.045, 0.032, 0.018, 0.012], Color("#b8322c"), LEDER, 0.3, 8, 3)
		_perle(b, foot + Vector3(0, 0.1, -0.045), 0.018, gold, LACK, 0.8, 4, 7)
		# Westenkante
		_rohr(b, [Vector3(x * 0.06, 1.26, -0.09), Vector3(x * 0.055, 1.14, -0.142), Vector3(x * 0.05, 0.98, -0.142), Vector3(x * 0.07, 0.86, -0.142)], [0.014], gold, STOFF, 0.2, 6, 2))
	# Schärpe
	for i in 3:
		_ring(b, Vector3(0, 0.845 + i * 0.04, 0.012), 0.166, 0.03, Vector3(0.06 * (i - 1), 1, 0.05), red.lightened(0.05 * i), STOFF, 0.1, 22, Vector3(1.03, 1, 0.86), Callable(), 5)
	_rohr(b, [Vector3(-0.1, 0.88, -0.15), Vector3(-0.14, 0.74, -0.2), Vector3(-0.15, 0.58, -0.2)], [0.03, 0.045, 0.06], red, STOFF, 0.1, 8, 3, 0.3, Callable(), Vector3.RIGHT)
	# Turban aus gewickelten Bahnen, Brosche mit Feder
	for part: Array in [[1.545, 0.135, 0.048, 0.18], [1.585, 0.132, 0.05, -0.2], [1.63, 0.112, 0.05, 0.12], [1.67, 0.08, 0.048, -0.1]]:
		_ring(b, Vector3(0, part[0], -0.035), part[1], part[2], Vector3(part[3], 1, 0.08), cream if part[3] > 0.0 else cream.darkened(0.12), STOFF, 0.0, 22, Vector3(1, 1, 1.05), Callable(), 6)
	_perle(b, Vector3(0, 1.66, -0.035), 0.1, red, STOFF, 0.1, 6, 14, Vector3(1, 0.75, 1))
	_perle(b, Vector3(0, 1.6, -0.215), 0.03, Color("#2a62c4"), 15, 0.9, 5, 9)
	_ring(b, Vector3(0, 1.6, -0.212), 0.03, 0.01, Vector3.BACK, gold, LACK, 0.8, 12, Vector3.ONE, Callable(), 4)
	_rohr(b, [Vector3(0, 1.61, -0.21), Vector3(0.01, 1.7, -0.22), Vector3(0.03, 1.79, -0.17), Vector3(0.05, 1.82, -0.09)], [0.008, 0.03, 0.03, 0.004], Color("#2f9a8a"), FELL, 0.2, 7, 3, 0.25, Callable(), Vector3.RIGHT)
	# Öllampe in der linken Hand
	b.lathe_at(Vector3(-0.42, 1.075, -0.42), [Vector2(0, 0), Vector2(0.045, 0), Vector2(0.03, 0.02), Vector2(0.075, 0.055), Vector2(0.08, 0.075), Vector2(0.045, 0.1), Vector2(0.03, 0.11), Vector2(0.012, 0.135), Vector2(0, 0.145)], 18, gold, LACK, 0.8)
	_rohr(b, [Vector3(-0.42, 1.14, -0.48), Vector3(-0.42, 1.15, -0.56), Vector3(-0.42, 1.2, -0.61)], [0.032, 0.02, 0.018], gold, LACK, 0.8, 8, 3)
	_rohr(b, [Vector3(-0.42, 1.16, -0.35), Vector3(-0.42, 1.18, -0.28), Vector3(-0.42, 1.12, -0.28), Vector3(-0.42, 1.12, -0.34)], [0.01], gold, LACK, 0.8, 6, 3)
	b.place = before
	b.move(0)
