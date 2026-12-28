extends "res://tools/wesen_modelle.gd"
## Tiere der Strecken: Eis, Dschungel, Wasserfall, Spukschloss, Stadt, Vulkan, Strand, Wüste, Pilzwald, Bibliothek, Urzeit


func _init() -> void:
	fern = {mammut = 950, pinguine = 700, papagei = 600, tauben = 600, phoenix = 1000, trex = 900, langhals = 900, eule = 700, buecherwurm = 650,
		skarabaeus = 550, krabbe = 600, frosch = 550, salamander = 550, kristallschnecke = 600, schnecke = 600, affe = 550, robbe = 500, otter = 500, schwarze_katze = 500}


## Wie die Grundlage, aber dünne Stiele, Beine und Federn (_wert) überleben in der groben Fassung, Schnurrhaare fallen zuerst weg.
func _bauen(job: Dictionary) -> void:
	super(job)
	var b: M = job.b
	var f := Figuren.Form.new()
	f.points = b.points
	f.normals = b.normals
	f.colors = b.colors
	f.uvs = b.uvs
	for t in range(0, b.corners.size(), 3):
		var a := b.corners[t]
		var c := b.corners[t + 1]
		var d := b.corners[t + 2]
		var turned := (b.points[d] - b.points[a]).cross(b.points[c] - b.points[a]).dot(b.normals[a] + b.normals[c] + b.normals[d]) < 0.0
		f.corners.append_array(PackedInt32Array([a, d, c] if turned else [a, c, d]))
	var worth := PackedFloat32Array()
	worth.resize(f.points.size())
	worth.fill(1.0)
	for part: Array in b.get_meta("wert", []):
		for i in range(part[0], part[1]):
			worth[i] = part[2]
	var g := M.new()
	g._moving = b._moving
	var to: Dictionary[int, int] = {}
	for i in Figuren.simplify(f, f.corners, worth, fern.get(job.kind, 450)):
		if not to.has(i):
			to[i] = g.points.size()
			g.points.append(b.points[i])
			g.normals.append(b.normals[i])
			g.colors.append(b.colors[i])
			g.uvs.append(Vector2(b.uvs[i].x, b.uvs[i].y * 0.6))
			g._moves_a.append_array(b._moves_a.slice(i * 4, i * 4 + 4))
			g._moves_b.append_array(b._moves_b.slice(i * 4, i * 4 + 4))
		g.corners.append(to[i])
	job.b_lod = g


# --- Eigene Bausteine ---

## Merkt für alles ab Ecke start, wie wichtig es in der groben Fassung ist (1 = üblich).
func _wert(b: M, start: int, worth: float) -> void:
	var list: Array = b.get_meta("wert", [])
	list.append([start, b.points.size(), worth])
	b.set_meta("wert", list)


## Geschwungenes Rohr mit geschlossenen Enden: Stoßzahn, Stiel, Schnabel, Bein.
func _rohr(b: M, way: Array, thick: Array, c: Variant, skin := 6, gloss := 0.0, cols := 8, steps := 4, tint := Callable()) -> void:
	var spots := PackedVector3Array()
	var radii := PackedFloat32Array()
	var tones := PackedColorArray()
	var last := way.size() - 1
	for i in last:
		var p0: Vector3 = way[maxi(i - 1, 0)]
		var p3: Vector3 = way[mini(i + 2, last)]
		for k in steps + (1 if i == last - 1 else 0):
			var t := float(k) / steps
			spots.append((way[i] as Vector3).cubic_interpolate(way[i + 1], p0, p3, t))
			radii.append(lerpf(thick[i], thick[i + 1], t))
			tones.append((c[i] as Color).lerp(c[i + 1], t) if c is Array else c)
	var n := spots.size()
	var sides := PackedVector3Array()
	var ups := PackedVector3Array()
	var side := Vector3.ZERO
	for i in n:
		var up := (spots[mini(i + 1, n - 1)] - spots[maxi(i - 1, 0)]).normalized()
		if i == 0:
			side = up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD).normalized()
		side = (side - up * side.dot(up)).normalized()
		sides.append(side)
		ups.append(up)
	# Erste und letzte Reihe schließen die Enden.
	var start := b.points.size()
	b.grid(n + 1, cols, func(u: float, v: float) -> Vector3:
		var row := roundi(v * (n + 1))
		var i := clampi(row - 1, 0, n - 1)
		var r := radii[i] * (0.03 if row == 0 or row == n + 1 else 1.0)
		var a := TAU * u
		return spots[i] + (sides[i] * cos(a) + sides[i].cross(ups[i]) * sin(a)) * r, Color.WHITE, skin, gloss,
		func(u: float, v: float) -> Color:
			var i := clampi(roundi(v * (n + 1)) - 1, 0, n - 1)
			return tint.call(u, float(i) / (n - 1), tones[i]) if tint.is_valid() else tones[i])
	_wert(b, start, 0.15 if thick[0] < 0.006 else 3.0)


## Feder oder Blütenblatt: flach, gebogen, Farbe von c zur Spitze c2. up = Oberseite, droop biegt nach unten.
func _feder(b: M, root: Vector3, dir: Vector3, long: float, wide: float, up: Vector3, droop: float, c: Color, c2: Color, skin := 6, gloss := 0.1, rows := 4, round_ := 0.6) -> void:
	var way := dir.normalized()
	var flat := way.cross(up).normalized()
	var top := flat.cross(way)
	var start := b.points.size()
	b.grid(rows, 4, func(u: float, v: float) -> Vector3:
		var a := TAU * u
		var w := wide * (sin(PI * pow(lerpf(0.06, 1.0, v), 1.0 / round_ * 0.75)) * 0.75 + 0.25 * (1.0 - v)) if v < 0.999 else wide * 0.03
		return root + way * long * v - top * droop * long * v * v + flat * cos(a) * w + top * sin(a) * w * 0.16, c, skin, gloss,
		func(_u: float, v: float) -> Color: return c.lerp(c2, v * v))
	_wert(b, start, 2.5)


## Auge in einem Stück mit scharfen Farbrändern (rund 200 Dreiecke). slit < 1 macht die Pupille schmal.
func _blick(b: M, at: Vector3, r: float, to: Vector3, iris := Color("#4a2a14"), lid := Color("#3a2a20"), closed := 0.25, slit := 1.0, white := Color("#f4efe6"), glow := false, ring_ := 0.95) -> void:
	var before := b.place
	var z := to.normalized()
	var x := Vector3.UP.cross(z).normalized()
	b.place = before * Transform3D(Basis(x, z.cross(x), z), at)
	var start := b.points.size()
	var stops := [3.1, 2.2, 1.4, ring_, ring_ - 0.03, 0.52, 0.49, 0.0]
	b.grid(7, 12, func(u: float, v: float) -> Vector3:
		var k := roundi(v * 7)
		var a := TAU * u
		var out := Vector2(sin(a), cos(a))
		var t: float = maxf(stops[k], 0.02)
		if k in [5, 6]:
			t *= lerpf(1.0, sqrt(pow(out.x * slit, 2) + pow(out.y * 1.35, 2)), clampf((1.0 - slit) * 2.0, 0.0, 1.0))
		return Vector3(out.x * sin(t), out.y * sin(t), cos(t)) * r, white, 0, 0.95,
		func(_u: float, v: float) -> Color:
			var k := roundi(v * 7)
			return white if k <= 3 else (iris.darkened(0.25) if k == 4 else (iris if k == 5 else Color("#0b090c"))))
	if glow:
		for i in range(b.colors.size() - 13 * 8, b.colors.size()):
			if b.colors[i].v > 0.12:
				b.colors[i].a = 0.0
	_wert(b, start, 2.2)
	start = b.points.size()
	b.blob(Vector3(r * 0.3, r * 0.36, r * 0.86), Vector3.ONE * r * 0.17, Color.WHITE, 0, -1.0, 0.0, 0, 0.25)
	if closed > 0.0:
		for part: Array in [[1.0, closed], [-1.0, closed * 0.4]]:
			b.grid(3, 9, func(u: float, v: float) -> Vector3:
				var a := PI * u
				var h: float = lerpf(PI / 2.0, PI / 2.0 - PI * part[1] * 1.15, v) * part[0]
				return Vector3(-cos(a) * cos(h), sin(h), sin(a) * cos(h)) * r * 1.1, lid, 5, 0.1)
	_wert(b, start, 0.3)
	b.place = before


## Geschwungene Kerbe als Mund: folgt den Punkten, thick = Halbmesser.
func _mund(k: Koerper, way: Array, thick: float, c: Color) -> void:
	var thin := []
	for i in way.size():
		thin.append(thick * (0.55 if i == 0 or i == way.size() - 1 else 1.0))
	k.limb(way, thin, c, 0.01, 4)
	k._prims[-1].cut = true
	k._prims[-1].c = c


## Bewegung im örtlichen Raum von b.place
func _mv(b: M, kind: int, pivot: Vector3, speed: float, amount: float, shift := 0.0) -> void:
	b.move(kind, b.place * pivot, speed, amount, shift)


## Bewegt die ganze Haut gleich.
func _ganz(k: Koerper, kind: int, pivot: Vector3, speed: float, amount: float, shift := 0.0) -> void:
	k.swing(kind, pivot, speed, amount, shift, Vector3(0, -90, 0), Vector3(0, -80, 0))


func _rauschen(seed_: int, frequency: float) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = seed_
	n.frequency = frequency
	return n


## Flacher Quader aus zwölf Dreiecken, für Kleinkram.
func _platte(b: M, at: Vector3, size: Vector3, c: Color, skin: int, gloss := 0.0) -> void:
	for d: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]:
		var u := Vector3(absf(d.y) + absf(d.z), 0, absf(d.x))
		var w := u.cross(d)
		var start := b.points.size()
		for k: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			b._add(at + (d + u * k.x + w * k.y) * size * 0.5, d, M.shade(c, gloss), skin)
		b.corners.append_array(PackedInt32Array([start, start + 1, start + 2, start, start + 2, start + 3]))


## Buch, liegt mit dem Rücken nach -Z. at = Mitte unten.
func _buch(b: M, at: Vector3, size: Vector3, c: Color, gold := Color("#d9a83a")) -> void:
	var h := size * 0.5
	var t := size.y * 0.13
	var start := b.points.size()
	b.box(at + Vector3(0, size.y * 0.5, size.z * -0.025), Vector3(size.x * 0.95, size.y - t * 1.4, size.z * 0.95), Color("#d9c9a4"), 5, 0.0, Vector3.ZERO, 0.05)
	for y: float in [t * 0.5, size.y - t * 0.5]:
		b.box(at + Vector3(0, y, 0), Vector3(size.x, t, size.z), c, 6, 0.3, Vector3.ZERO, 0.3)
	_wert(b, start, 3.0)
	# Gewölbter Rücken mit Bünden
	b.grid(4, 7, func(u: float, v: float) -> Vector3:
		var a := PI * (u - 0.5)
		var x: float = [-1.0, -1.0, 0.0, 1.0, 1.0][roundi(v * 4)]
		var full := 0.02 if v < 0.1 or v > 0.9 else 0.98   # Enden geschlossen
		return at + Vector3(x * h.x * 0.99, h.y + sin(a) * h.y * full, -h.z * 0.93 - cos(a) * size.z * 0.05 * full), c.darkened(0.1), 6, 0.3)
	# Leseband und Seitenlagen
	for y: float in [0.3, 0.5, 0.7]:
		_platte(b, at + Vector3(0, size.y * y, size.z * -0.02), Vector3(size.x * 0.955, size.y * 0.02, size.z * 0.95), Color("#b39b70"), 5)
	for x: float in [-0.36, -0.2, 0.2, 0.36]:
		b.grid(2, 7, func(u: float, v: float) -> Vector3:
			var a := PI * (u - 0.5)
			return at + Vector3(size.x * x + (v - 0.5) * size.x * 0.035, h.y + sin(a) * h.y, -h.z * 0.93 - cos(a) * size.z * 0.05 - (0.012 if absf(v - 0.5) < 0.1 else -0.002)), gold, 0, 0.7)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_platte(b, at + Vector3(x * (h.x - 0.085), size.y - 0.003, z * (h.z - 0.085)), Vector3(0.18, 0.02, 0.18), gold, 0, 0.7)


# --- Gletscher ---

func m_mammut(b: M) -> void:
	var fur := Color("#6b4128")
	var dark := Color("#3b2318")
	var ivory := Color("#efe3c4")
	var streak := _rauschen(4, 1.0)
	# Schneesockel mit Eiszacken
	b.blob(Vector3(0.22, 0.1, -0.2), Vector3(3.8, 0.36, 2.85), Color("#eaf2fa"), 5, 0.15, 0.08, 5, 0.95)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	for i in 13:
		var a := TAU * i / 13.0 + rng.randf() * 0.25
		if absf(sin(a) + 1.0) < 0.12:
			continue
		var foot := Vector3(0.22 + cos(a) * 3.45, 0.0, -0.2 + sin(a) * 2.55)
		b.spike(foot, foot + Vector3(cos(a) * 0.35, rng.randf_range(0.5, 1.5), sin(a) * 0.3), rng.randf_range(0.16, 0.34), Color("#a9d8f5"), 15, 0.8)
	var k := Koerper.new(FELL)
	k.grain = 0.0
	k.ball(Vector3(0, 3.5, -0.7), Vector3(1.3, 1.5, 1.4), fur, 0.4)
	k.ball(Vector3(0, 4.55, -0.95), Vector3(0.8, 0.8, 0.9), fur, 0.5)
	k.ball(Vector3(0, 3.1, 0.5), Vector3(1.32, 1.35, 1.6), fur, 0.5)
	k.ball(Vector3(0, 3.1, 1.55), Vector3(1.1, 1.25, 1.05), fur, 0.4)
	k.ball(Vector3(0, 2.05, 0.2), Vector3(1.05, 0.75, 1.75), dark, 0.4)
	k.ball(Vector3(0, 4.7, -2.35), Vector3(0.82, 0.95, 0.8), fur, 0.3)
	k.ball(Vector3(0, 5.4, -2.2), Vector3(0.52, 0.5, 0.52), fur, 0.3)
	k.limb([Vector3(0, 4.3, -2.8), Vector3(0, 3.4, -3.42), Vector3(0, 2.3, -3.6), Vector3(0, 1.45, -3.85), Vector3(0, 1.25, -4.3), Vector3(0, 1.6, -4.62)],
		[0.55, 0.38, 0.28, 0.23, 0.19, 0.17], [fur, fur, fur.darkened(0.15), dark, dark, Color("#8a5a48")], 0.2)
	_paar(func(s: float) -> void:
		k.ball(Vector3(s * 0.42, 4.2, -2.85), Vector3(0.3, 0.4, 0.35), fur, 0.2)
		k.ball(Vector3(s * 0.46, 5.0, -2.92), Vector3(0.24, 0.13, 0.2), fur, 0.15)
		k.ball(Vector3(s * 0.98, 4.55, -1.95), Vector3(0.1, 0.52, 0.36), dark, 0.1, Vector3(0.2, s * 0.5, s * 0.25))
		for z: float in [-1.15, 1.5]:
			k.limb([Vector3(s * 0.72, 2.8, z), Vector3(s * 0.78, 1.5, z - 0.05), Vector3(s * 0.78, 0.35, z - 0.1)], [0.68, 0.48, 0.52], [fur, fur, dark], 0.3))
	k.relief = func(p: Vector3, n: Vector3) -> float:
		if p.z < -3.3:   # Ringe am Rüssel
			return 0.018 * sin(p.y * 22.0 - p.z * 14.0)
		var hang := streak.get_noise_3d(p.x * 2.6, p.y * 0.45, p.z * 2.6) + 0.6 * streak.get_noise_3d(p.x * 5.5 + 9.0, p.y * 0.9, p.z * 5.5)
		return 0.17 * hang * clampf(1.2 - absf(n.y), 0.2, 1.0) + 0.05 * absf(sin(p.y * 2.2 + hang * 2.0))
	k.tint = func(p: Vector3, n: Vector3, c: Color) -> Color:
		var hang := streak.get_noise_3d(p.x * 2.6, p.y * 0.45, p.z * 2.6)
		c = c.lerp(dark, clampf(-hang * 1.6, 0.0, 0.6)).lerp(Color("#9c6438"), clampf(hang * 1.5, 0.0, 0.6))
		var snow := smoothstep(0.72, 0.86, n.y + streak.get_noise_3d(p.x * 2.0, 3.0, p.z * 2.0) * 0.3) * smoothstep(4.0, 4.5, p.y)
		return c.lerp(Color("#eef4fb"), snow)
	k.swing(6, Vector3(0, 4.0, -3.0), 0.9, 0.16, 0.0, Vector3(0, 3.5, -3.35), Vector3(0, 1.5, -3.8), 0.9)
	k.into(b, 0.066, 5850)
	_paar(func(s: float) -> void:
		_blick(b, Vector3(s * 0.56, 4.72, -2.95), 0.185, Vector3(s * 0.75, 0.05, -0.7), Color("#6a3c18"), dark, 0.3)
		_rohr(b, [Vector3(s * 0.45, 4.0, -2.95), Vector3(s * 0.95, 3.05, -3.75), Vector3(s * 1.3, 2.7, -4.55), Vector3(s * 1.1, 3.05, -5.15), Vector3(s * 0.7, 3.7, -5.38)],
			[0.21, 0.2, 0.17, 0.11, 0.03], [ivory.darkened(0.25), ivory, ivory, ivory.lightened(0.2), Color.WHITE], 5, 0.45, 10, 5)
		for z: float in [-1.25, 1.4]:
			for x: float in [-0.26, 0.0, 0.26]:
				b.blob(Vector3(s * 0.78 + x, 0.36, z - 0.46 + absf(x) * 0.4), Vector3(0.12, 0.13, 0.09), Color("#b9a88c"), 6, 0.3, 0.0, 0, 0.35)
		# Zottelige Fellkante an Bauch, Brust und Wangen
		for i in 9:
			_bueschel(b, Vector3(s * 1.0, 2.35 + 0.12 * sin(i * 2.0), -1.55 + i * 0.42), Vector3(s * 0.22, -1, 0), 3, 1.0, 0.15, 0.4, fur.lerp(dark, 0.35 + 0.1 * (i % 3)), 30 + i, 6, 0.0)
		_bueschel(b, Vector3(s * 0.55, 3.85, -2.75), Vector3(s * 0.2, -1, -0.1), 5, 0.8, 0.1, 0.3, dark, 60, 6, 0.0))
	_bueschel(b, Vector3(0, 5.72, -2.35), Vector3(0, 0.45, -1), 12, 0.75, 0.09, 0.45, fur.lightened(0.08), 7, 6, 0.7)
	b.move(6, Vector3(0, 3.6, 2.5), 1.6, 0.2)
	_rohr(b, [Vector3(0, 3.65, 2.45), Vector3(0, 3.0, 2.85), Vector3(0, 2.3, 2.9)], [0.16, 0.1, 0.07], fur, 6, 0.0, 7, 3)
	_bueschel(b, Vector3(0, 2.4, 2.9), Vector3.DOWN, 7, 0.6, 0.07, 0.15, dark, 9)
	b.move(0)


func m_robbe(b: M) -> void:
	var gray := Color("#56626f")
	var pale := Color("#b9c1c9")
	var spots := _rauschen(3, 3.4)
	var k := Koerper.new(HAUT, 0.45)
	k.limb([Vector3(0, 0.13, 1.35), Vector3(0, 0.25, 0.8), Vector3(0, 0.38, 0.15), Vector3(0, 0.55, -0.35), Vector3(0, 0.85, -0.6)], [0.09, 0.24, 0.36, 0.33, 0.2], gray, 0.1)
	k.ball(Vector3(0, 0.36, -0.1), Vector3(0.38, 0.33, 0.5), gray, 0.15)
	k.ball(Vector3(0, 0.98, -0.68), Vector3(0.215, 0.21, 0.24), gray, 0.08)
	_paar(func(s: float) -> void:
		k.ball(Vector3(s * 0.05, 1.03, -0.9), Vector3(0.085, 0.066, 0.085), Color("#d9dad6"), 0.03)
		k.limb([Vector3(s * 0.26, 0.34, -0.3), Vector3(s * 0.45, 0.13, -0.3), Vector3(s * 0.5, 0.08, -0.25)], [0.13, 0.09, 0.06], gray, 0.08)
		k.ball(Vector3(s * 0.57, 0.065, -0.2), Vector3(0.17, 0.035, 0.12), gray.darkened(0.2), 0.05, Vector3(0, s * 0.5, 0))
		k.ball(Vector3(s * 0.13, 0.075, 1.46), Vector3(0.09, 0.03, 0.19), gray.darkened(0.2), 0.06, Vector3(0, s * 0.45, 0)))
	k.ball(Vector3(0, 0.93, -0.84), Vector3(0.09, 0.045, 0.1), pale, 0.03)
	_mund(k, [Vector3(-0.125, 1.01, -0.86), Vector3(-0.06, 0.965, -0.935), Vector3(0.0, 0.975, -0.955), Vector3(0.06, 0.965, -0.935), Vector3(0.125, 1.01, -0.86)], 0.01, Color("#3a2c34"))
	k.relief = func(p: Vector3, n: Vector3) -> float:   # Speckfalten am Hals, Finger in den Flossen
		if p.y < 0.12 and absf(p.x) > 0.3:
			return -0.012 * absf(sin(p.z * 45.0)) * maxf(n.y, 0.0)
		return -0.014 * pow(absf(sin(p.y * 13.0 - p.z * 7.0)), 8.0) * smoothstep(0.2, 0.0, absf(p.y - 0.68 + p.z * 0.1))
	k.tint = func(p: Vector3, n: Vector3, c: Color) -> Color:
		if c.r > c.g:
			return Color(c, 0.98)
		c = c.lerp(pale, smoothstep(0.1, -0.6, n.y) * 0.85) if p.y > 0.12 else c
		return c.lerp(Color("#39434f"), smoothstep(0.16, 0.24, spots.get_noise_3dv(p)) * 0.7 * smoothstep(-0.3, 0.3, n.y))
	var neck := Vector3(0, 0.6, -0.45)
	k.swing(6, neck, 1.5, 0.07, 0.0, Vector3(0, 0.62, -0.45), Vector3(0, 0.84, -0.6))
	k.into(b, 0.019, 4700)
	b.move(6, neck, 1.5, 0.07)
	_paar(func(s: float) -> void:
		_blick(b, Vector3(s * 0.138, 1.075, -0.79), 0.06, Vector3(s * 0.65, 0.2, -0.75), Color("#1d1410"), gray.darkened(0.3), 0.22, 1.0, Color("#2a201c"))
		for i in 3:
			_rohr(b, [Vector3(s * 0.1, 1.03 - i * 0.022, -0.93), Vector3(s * (0.22 + i * 0.01), 1.02 - i * 0.04, -0.98), Vector3(s * 0.31, 0.96 - i * 0.05, -0.97)], [0.004, 0.003, 0.001], Color("#f1ead8"), 5, 0.2, 3, 2))
	b.blob(Vector3(0, 1.09, -0.965), Vector3(0.05, 0.035, 0.036), Color("#17131a"), 0, 0.8, 0.0, 0, 0.5)
	# Wasserball
	var tones := [Color("#e0332e"), Color("#f7f3ea"), Color("#2f7fd6"), Color("#f7f3ea"), Color("#f5c02c"), Color("#f7f3ea")]
	b.blob(Vector3(0, 1.325, -0.955), Vector3.ONE * 0.205, Color.WHITE, 0, 0.6, 0.0, 0, 1.09, func(u: float, _v: float) -> Color: return tones[int(fposmod(u, 0.9999) * 6.0)])
	b.move(0)


func m_pinguine(b: M) -> void:
	_pinguin(b, Vector3(0, 0, 0), 0.0, 1.0, false, 0.0)
	_pinguin(b, Vector3(0.74, 0, 0.25), -0.3, 0.86, false, 2.0)
	_pinguin(b, Vector3(-0.72, 0, 0.3), 0.35, 0.9, false, 4.0)
	_pinguin(b, Vector3(0.35, 0, 0.82), -0.15, 0.6, true, 1.0)


func _pinguin(b: M, at: Vector3, yaw: float, size: float, chick: bool, shift: float) -> void:
	var before := b.place
	b.place = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * size), at)
	var black := Color("#8d929c") if chick else Color("#1c2029")
	var white := Color("#c9ccd2") if chick else Color("#f5f3ec")
	var orange := Color("#ef9a2a")
	var k := Koerper.new(FELL, 0.0 if chick else 0.25)
	k.grain = 0.0
	k.limb([Vector3(0, 0.2, 0.03), Vector3(0, 0.45, 0.0), Vector3(0, 0.8, 0.02), Vector3(0, 0.98, 0.0)], [0.2, 0.265, 0.17, 0.12], black, 0.08)
	k.ball(Vector3(0, 0.42, -0.08), Vector3(0.22, 0.27, 0.2), black, 0.1)
	k.ball(Vector3(0, 1.05, -0.02), Vector3(0.165, 0.16, 0.175), black, 0.06)
	k.limb([Vector3(0, 0.18, 0.15), Vector3(0, 0.05, 0.31)], [0.1, 0.03], black, 0.06)
	_paar(func(s: float) -> void:
		k.ball(Vector3(s * 0.11, 0.035, -0.12), Vector3(0.065, 0.03, 0.09), orange, 0.02)
		for t: float in [-0.05, 0.0, 0.05]:
			k.limb([Vector3(s * 0.11 + t * 0.7, 0.035, -0.17), Vector3(s * 0.11 + t * 1.3, 0.025, -0.25)], [0.026, 0.016], orange, 0.02))
	k.tint = func(p: Vector3, n: Vector3, c: Color) -> Color:
		if p.y < 0.075:
			return c
		if chick:
			return c.lerp(Color("#22252c"), smoothstep(1.05, 1.08, p.y + p.z * 0.4)).lerp(Color("#f4f4f2"), smoothstep(0.1, 0.07, absf(p.y - 1.03)) * smoothstep(0.05, -0.1, p.z))
		var front := smoothstep(0.02, 0.05, -p.z - 0.05 - 0.25 * maxf(0.0, absf(p.x) - 0.13)) * smoothstep(0.92, 0.88, p.y) * smoothstep(0.225, 0.205, absf(p.x))
		c = c.lerp(white, front)
		var neck := smoothstep(0.075, 0.055, Vector2(p.y - 0.97, p.z - 0.0).length()) * smoothstep(0.06, 0.08, absf(p.x))
		c = c.lerp(Color("#f7b52e"), maxf(neck, front * smoothstep(0.72, 0.9, p.y) * 0.75))
		return c.darkened(0.12 * clampf(-n.y, 0.0, 1.0))
	k.into(b, 0.022, 1350 if chick else 1650)
	_paar(func(s: float) -> void:
		_blick(b, Vector3(s * 0.085, 1.085, -0.143), 0.038, Vector3(s * 0.6, 0.1, -0.8), Color("#7a431c"), black, 0.2)
		_mv(b, 6, Vector3(s * 0.2, 0.8, 0), 5.0, 0.3 * s, shift)
		var arm := b.place
		b.place = arm * Transform3D(Basis(Vector3.BACK, s * 0.28), Vector3(s * 0.2, 0.8, 0.01))
		b.blob(Vector3(s * 0.045, -0.2, 0), Vector3(0.028, 0.25, 0.085), black, 6, 0.2, 0.0, 0, 0.6, func(u: float, _v: float) -> Color: return white if cos(TAU * u) * s < -0.35 else black)
		b.place = arm
		b.move(0))
	var beak := Color("#2a2a30") if chick else Color("#e8842a")
	_rohr(b, [Vector3(0, 1.04, -0.16), Vector3(0, 1.035, -0.25), Vector3(0, 1.005, -0.32)], [0.042, 0.028, 0.005], [Color("#23262e"), beak, Color("#23262e")], 0, 0.5, 8, 3)
	b.place = before


# --- Dschungel ---

func m_affe(b: M) -> void:
	var fur := Color("#7a4a28")
	var skin := Color("#e8bd93")
	var hair := _rauschen(5, 5.0)
	var k := Koerper.new(FELL)
	k.grain = 0.0
	k.limb([Vector3(0, 0.24, 0.12), Vector3(0, 0.5, 0.08), Vector3(0, 0.82, 0.02), Vector3(0, 1.0, 0.0)], [0.25, 0.235, 0.19, 0.12], fur, 0.08)
	k.ball(Vector3(0, 0.45, -0.06), Vector3(0.19, 0.24, 0.16), skin, 0.05)
	k.ball(Vector3(0, 1.27, -0.03), Vector3(0.265, 0.255, 0.24), fur, 0.05)
	_paar(func(s: float) -> void:
		k.ball(Vector3(s * 0.085, 1.32, -0.2), Vector3(0.105, 0.105, 0.07), skin, 0.03)
		k.ball(Vector3(s * 0.29, 1.28, 0.0), Vector3(0.09, 0.115, 0.04), fur, 0.03, Vector3(0, s * 0.35, 0))
		k.cut(Vector3(s * 0.3, 1.28, -0.045), Vector3(0.058, 0.08, 0.025), skin.darkened(0.08), 0.015)
		# Beine: sitzt mit angezogenen Knien
		k.limb([Vector3(s * 0.16, 0.2, 0.02), Vector3(s * 0.34, 0.3, -0.24), Vector3(s * 0.3, 0.1, -0.42)], [0.135, 0.1, 0.06], fur, 0.05)
		k.ball(Vector3(s * 0.3, 0.05, -0.47), Vector3(0.065, 0.045, 0.12), skin, 0.03)
		k.limb([Vector3(s * 0.26, 0.06, -0.43), Vector3(s * 0.2, 0.05, -0.5)], [0.03, 0.022], skin, 0.02))
	k.ball(Vector3(0, 1.17, -0.23), Vector3(0.155, 0.115, 0.11), skin, 0.04)
	k.ball(Vector3(0, 1.225, -0.33), Vector3(0.04, 0.025, 0.02), skin.darkened(0.25), 0.02)
	_mund(k, [Vector3(-0.115, 1.185, -0.305), Vector3(-0.06, 1.135, -0.335), Vector3(0, 1.12, -0.34), Vector3(0.06, 1.135, -0.335), Vector3(0.115, 1.185, -0.305)], 0.014, Color("#6e2f28"))
	# Linker Arm hält die Banane vor den Bauch
	k.limb([Vector3(-0.17, 0.86, 0.02), Vector3(-0.41, 0.64, -0.04), Vector3(-0.22, 0.52, -0.27)], [0.1, 0.075, 0.055], fur, 0.04)
	k.ball(Vector3(-0.17, 0.52, -0.31), Vector3(0.065, 0.055, 0.05), skin, 0.03)
	k.relief = func(p: Vector3, _n: Vector3) -> float: return 0.02 * hair.get_noise_3d(p.x, p.y * 0.3, p.z)
	k.tint = func(p: Vector3, _n: Vector3, c: Color) -> Color:
		return c if c.r > 0.65 else c.lerp(Color("#a56b3c"), clampf(hair.get_noise_3d(p.x, p.y * 0.3, p.z) * 1.6, 0.0, 0.7)).lerp(Color("#4c2a16"), clampf(-hair.get_noise_3d(p.x, p.y * 0.3, p.z) * 1.4, 0.0, 0.6))
	k.into(b, 0.0165, 4200)
	# Winkender Arm
	var arm := Koerper.new(FELL)
	arm.grain = 0.0
	arm.limb([Vector3(0.14, 0.87, 0.02), Vector3(0.44, 0.88, 0.0), Vector3(0.63, 1.22, -0.02)], [0.1, 0.078, 0.055], fur, 0.04)
	arm.ball(Vector3(0.655, 1.31, -0.03), Vector3(0.06, 0.07, 0.035), skin, 0.03)
	for i in 4:
		arm.limb([Vector3(0.62 + i * 0.024, 1.35, -0.03), Vector3(0.6 + i * 0.042, 1.45 - absf(i - 1.5) * 0.012, -0.045)], [0.019, 0.015], skin, 0.008)
	arm.limb([Vector3(0.605, 1.3, -0.03), Vector3(0.545, 1.36, -0.05)], [0.02, 0.015], skin, 0.01)
	arm.swing(6, Vector3(0.24, 0.9, 0), 5.0, 0.35, 0.0, Vector3(0.2, 0.88, 0), Vector3(0.42, 0.92, 0))
	arm.into(b, 0.013, 1000)
	_paar(func(s: float) -> void:
		_blick(b, Vector3(s * 0.088, 1.325, -0.225), 0.058, Vector3(s * 0.22, 0.02, -1), Color("#6b3a14"), skin.darkened(0.3), 0.2)
		b.blob(Vector3(s * 0.02, 1.22, -0.347), Vector3(0.009, 0.008, 0.007), Color("#4a231c"), 5, 0.0, 0.0, 0, 0.2))
	_bueschel(b, Vector3(0, 1.49, -0.05), Vector3(0, 1, -0.35), 8, 0.17, 0.022, 0.09, fur.lightened(0.08), 4, 6, 0.4)
	# Banane
	_rohr(b, [Vector3(-0.24, 0.43, -0.36), Vector3(-0.15, 0.5, -0.38), Vector3(-0.1, 0.62, -0.36), Vector3(-0.1, 0.7, -0.33)], [0.012, 0.036, 0.034, 0.012], [Color("#5a4a20"), Color("#f6d23a"), Color("#f6d23a"), Color("#7a8a2a")], 5, 0.3, 7, 3)
	b.move(5, Vector3(0, 0.15, 0.3), 1.6, 0.18)
	_rohr(b, [Vector3(0, 0.16, 0.28), Vector3(0.08, 0.08, 0.6), Vector3(0.22, 0.24, 0.87), Vector3(0.26, 0.52, 0.82), Vector3(0.18, 0.6, 0.62), Vector3(0.12, 0.47, 0.58)], [0.05, 0.045, 0.042, 0.04, 0.035, 0.022], fur, 6, 0.0, 8, 4)
	b.move(0)


func m_papagei(b: M) -> void:
	var bark := Color("#6d4a30")
	var knots := func(u: float, v: float, c: Color) -> Color: return c.darkened(0.25 * absf(sin(u * 19.0 + v * 7.0)))
	_rohr(b, [Vector3(0.04, -0.08, 0.03), Vector3(-0.03, 0.55, -0.02), Vector3(0.05, 1.15, 0.03), Vector3(0.0, 1.72, 0.0)], [0.105, 0.075, 0.065, 0.055], bark, 2, 0.0, 10, 4, knots)
	_rohr(b, [Vector3(-0.63, 1.66, 0.02), Vector3(-0.3, 1.72, -0.01), Vector3(0.05, 1.7, 0.01), Vector3(0.34, 1.73, 0.0), Vector3(0.63, 1.79, 0.02)], [0.028, 0.045, 0.055, 0.045, 0.026], bark, 2, 0.0, 8, 3, knots)
	_rohr(b, [Vector3(0.02, 1.2, 0.0), Vector3(0.17, 1.36, 0.06), Vector3(0.22, 1.46, 0.1)], [0.035, 0.022, 0.008], bark, 2, 0.0, 6, 2)
	for i in 5:
		_feder(b, Vector3(0.2, 1.42, 0.09), Vector3(cos(i * 1.4), 0.35, sin(i * 1.4) * 0.7), 0.17, 0.045, Vector3.UP, 0.4, Color("#3f7d2c"), Color("#7fb544"), 3, 0.1, 3)
	_ara(b, Vector3(-0.3, 1.74, 0), [Color("#2f9e3f"), Color("#f2c22e"), Color("#2b6fd0"), Color("#d8372e")], -1.5)
	_ara(b, Vector3(0.32, 1.76, 0), [Color("#d8302c"), Color("#f2c22e"), Color("#2458c8"), Color("#d8302c")], 1.6)


## Papagei auf einem Ast: Körper, Flügelband, Schwungfedern, Schwanz
func _ara(b: M, at: Vector3, tones: Array, shift: float) -> void:
	var before := b.place
	b.place = Transform3D(Basis(Vector3.UP, -0.25 * signf(at.x)), at)
	var body: Color = tones[0]
	var k := Koerper.new(FELL, 0.15)
	k.grain = 0.0
	k.limb([Vector3(0, 0.05, 0.08), Vector3(0, 0.22, 0.02), Vector3(0, 0.42, -0.01), Vector3(0, 0.56, -0.01)], [0.045, 0.115, 0.1, 0.075], body, 0.04)
	k.ball(Vector3(0, 0.62, -0.03), Vector3(0.1, 0.1, 0.115), body, 0.03)
	_paar(func(s: float) -> void:
		k.ball(Vector3(s * 0.105, 0.32, 0.035), Vector3(0.035, 0.16, 0.085), body, 0.02, Vector3(0.25, 0, s * 0.08))
		k.ball(Vector3(s * 0.045, 0.07, -0.01), Vector3(0.035, 0.06, 0.04), body, 0.03))
	k.relief = func(p: Vector3, _n: Vector3) -> float: return 0.006 * absf(sin(p.y * 60.0 + 3.0 * absf(sin(atan2(p.x, p.z) * 7.0))))
	k.tint = func(p: Vector3, n: Vector3, c: Color) -> Color:
		if absf(p.x) > 0.1 and p.y < 0.45:
			c = c.lerp(tones[1], smoothstep(0.32, 0.3, p.y)).lerp(tones[2], smoothstep(0.24, 0.22, p.y))
		var cheek := smoothstep(0.075, 0.06, Vector2(p.y - 0.61, p.z + 0.075).length()) * smoothstep(0.04, 0.055, absf(p.x))
		return c.lerp(Color("#f6f1e6"), cheek).darkened(0.12 * absf(sin(p.y * 60.0 + 3.0 * absf(sin(atan2(p.x, p.z) * 7.0))))).darkened(0.15 * clampf(-n.y, 0.0, 1.0))
	_ganz(k, 6, Vector3.ZERO, 2.2, 0.09, shift)
	k.into(b, 0.012, 1700)
	_mv(b, 6, Vector3.ZERO, 2.2, 0.09, shift)
	_paar(func(s: float) -> void:
		_blick(b, Vector3(s * 0.082, 0.645, -0.08), 0.024, Vector3(s, 0.05, -0.45), Color("#f3e6a0"), body, 0.0, 1.0, Color("#f3e6a0"))
		for i in 5:
			_feder(b, Vector3(s * (0.13 - i * 0.012), 0.3 - i * 0.012, 0.02 + i * 0.022), Vector3(s * -0.1, -1, 0.3), 0.3 + i * 0.03, 0.032, Vector3(s, 0, 0.3), 0.1, tones[2] if i > 1 else tones[1], (tones[2] as Color).darkened(0.3), 6, 0.2, 3)
		for i in 3:
			_rohr(b, [Vector3(s * 0.045, 0.045, -0.02), Vector3(s * (0.03 + i * 0.016), 0.03, -0.055), Vector3(s * (0.028 + i * 0.018), -0.015, -0.06)], [0.012, 0.012, 0.005], Color("#4b4a50"), 6, 0.2, 5, 2))
	for i in 5:
		_feder(b, Vector3((i - 2) * 0.018, 0.09, 0.09), Vector3((i - 2) * 0.05, -1, 0.22), 0.5 - absf(i - 2) * 0.08, 0.03, Vector3(0, 0.2, 1), -0.05, tones[3], tones[2], 6, 0.2, 3)
	# Hakenschnabel
	_rohr(b, [Vector3(0, 0.655, -0.1), Vector3(0, 0.665, -0.17), Vector3(0, 0.62, -0.215), Vector3(0, 0.565, -0.205)], [0.045, 0.043, 0.028, 0.004], [Color("#efe6d2"), Color("#efe6d2"), Color("#b9ac98"), Color("#2a2624")], 0, 0.5, 8, 3)
	_rohr(b, [Vector3(0, 0.6, -0.1), Vector3(0, 0.575, -0.16), Vector3(0, 0.59, -0.185)], [0.032, 0.024, 0.005], Color("#2a2624"), 0, 0.4, 7, 2)
	_bueschel(b, Vector3(0, 0.7, 0.0), Vector3(0, 0.7, 1), 5, 0.1, 0.014, 0.05, body.lightened(0.1), 3)
	b.move(0)
	b.place = before


# --- Wasserfall ---

func m_frosch(b: M) -> void:
	var green := Color("#4a9226")
	var cream := Color("#dfe0a0")
	var warts := _rauschen(6, 7.0)
	# Seerosenblatt mit Kerbe
	var leaf := func(u: float, v: float) -> Vector3:
		var row := roundi(v * 6)
		var r: float = [0.02, 0.6, 0.86, 0.9, 0.86, 0.5, 0.02][row]
		var y: float = [0.012, 0.012, 0.03, 0.065, 0.055, 0.045, 0.045][row]
		var a := TAU * u
		var notch := absf(wrapf(a - 1.1, -PI, PI))
		r *= 1.0 - 0.8 * smoothstep(0.2, 0.0, notch) - 0.02 * absf(sin(a * 6.0))
		return Vector3(cos(a) * r, y, sin(a) * r * 0.985)
	var start := b.points.size()
	b.grid(6, 44, leaf, Color("#3f8a3a"), 3, 0.35, func(u: float, v: float) -> Color:
		return Color("#8fbf58") if roundi(v * 6) == 3 else Color("#3f8a3a").lerp(Color("#79b552"), 0.6 * float(roundi(u * 44) % 4 == 0)))
	_wert(b, start, 5.0)
	# Blüte
	var at := Vector3(0.5, 0.06, 0.42)
	for i in 9:
		var a := TAU * i / 9.0
		_feder(b, at, Vector3(cos(a), 0.42, sin(a)), 0.27, 0.065, Vector3.UP, -0.3, Color("#fbe4ee"), Color("#ee79ab"), 5, 0.2, 4)
	for i in 6:
		var a := TAU * (i + 0.5) / 6.0
		_feder(b, at + Vector3(0, 0.02, 0), Vector3(cos(a), 1.0, sin(a)), 0.24, 0.055, Vector3.UP, -0.15, Color("#fff2f6"), Color("#f49cc2"), 5, 0.2, 4)
	b.blob(at + Vector3(0, 0.07, 0), Vector3(0.055, 0.045, 0.055), Color("#f7c531"), 11, 0.1, 0.0, 0, 0.45)
	var k := Koerper.new(HAUT, 0.55)
	k.ball(Vector3(0, 0.31, 0.12), Vector3(0.27, 0.2, 0.33), green, 0.08, Vector3(0.45, 0, 0))
	k.ball(Vector3(0, 0.45, -0.16), Vector3(0.27, 0.165, 0.23), green, 0.08)
	k.ball(Vector3(0, 0.31, -0.14), Vector3(0.2, 0.14, 0.16), cream, 0.06)
	_paar(func(s: float) -> void:
		k.ball(Vector3(s * 0.155, 0.64, -0.155), Vector3(0.118, 0.118, 0.118), green, 0.04)
		k.cut(Vector3(s * 0.045, 0.52, -0.385), Vector3(0.01, 0.008, 0.02), Color("#28401a"), 0.008)
		k.limb([Vector3(s * 0.16, 0.22, 0.32), Vector3(s * 0.42, 0.3, 0.06), Vector3(s * 0.36, 0.13, 0.36), Vector3(s * 0.42, 0.1, 0.22)], [0.13, 0.1, 0.055, 0.045], green, 0.04)
		k.limb([Vector3(s * 0.2, 0.32, -0.12), Vector3(s * 0.32, 0.22, -0.2), Vector3(s * 0.27, 0.1, -0.32)], [0.075, 0.055, 0.04], green, 0.04)
		for i in 3:
			var hind := Vector3(s * (0.4 + (i - 1) * 0.1), 0.085, -0.02 + absf(i - 1) * 0.04)
			k.limb([Vector3(s * 0.42, 0.095, 0.2), hind], [0.035, 0.02], green, 0.02)
			k.ball(hind, Vector3(0.034, 0.022, 0.034), green.lightened(0.2), 0.015)
			var fore := Vector3(s * (0.26 + (i - 1) * 0.085), 0.085, -0.45 + absf(i - 1) * 0.04)
			k.limb([Vector3(s * 0.27, 0.1, -0.32), fore], [0.03, 0.018], green, 0.02)
			k.ball(fore, Vector3(0.032, 0.022, 0.032), green.lightened(0.2), 0.015))
	# Breites Lächeln
	_mund(k, [Vector3(-0.255, 0.475, -0.17), Vector3(-0.19, 0.43, -0.315), Vector3(-0.08, 0.41, -0.385), Vector3(0.08, 0.41, -0.385), Vector3(0.19, 0.43, -0.315), Vector3(0.255, 0.475, -0.17)], 0.017, Color("#4d2622"))
	k.relief = func(p: Vector3, n: Vector3) -> float: return 0.016 * smoothstep(0.25, 0.5, warts.get_noise_3dv(p)) * smoothstep(0.0, 0.5, n.y)
	k.tint = func(p: Vector3, n: Vector3, c: Color) -> Color:
		if c.r > c.g or c.g < 0.4:   # Maul bleibt matt
			return Color(c, 0.98)
		c = c.lerp(cream, smoothstep(0.05, -0.45, n.y + (0.35 if p.y < 0.2 else 0.0)))
		c = c.lerp(Color("#2f6e22"), smoothstep(0.12, 0.2, warts.get_noise_3dv(p * 0.45 + Vector3(5, 0, 2))) * smoothstep(0.1, 0.5, n.y))
		return c.lerp(Color("#d7d23c"), smoothstep(0.03, 0.015, absf(absf(p.x) - 0.15)) * smoothstep(0.3, 0.8, n.y) * smoothstep(-0.05, 0.05, p.z))
	_ganz(k, 7, Vector3(0, 0.1, 0), 2.8, 0.03)
	k.into(b, 0.0165, 4800)
	b.move(7, Vector3(0, 0.1, 0), 2.8, 0.03)
	_paar(func(s: float) -> void:
		_blick(b, Vector3(s * 0.172, 0.655, -0.19), 0.092, Vector3(s * 0.55, 0.12, -0.85), Color("#e8b52a"), green.darkened(0.05), 0.31, 1.7, Color("#e8b52a")))
	b.move(0)


func m_otter(b: M) -> void:
	var fur := Color("#6e4a30")
	var pale := Color("#d9bd98")
	var hair := _rauschen(9, 7.0)
	var k := Koerper.new(FELL, 0.1)
	k.grain = 0.0
	k.limb([Vector3(0, 0.24, 0.12), Vector3(0, 0.5, 0.06), Vector3(0, 0.78, 0.0), Vector3(0, 0.98, -0.02)], [0.19, 0.185, 0.145, 0.12], fur, 0.07)
	k.limb([Vector3(0, 0.2, 0.18), Vector3(0, 0.12, 0.5), Vector3(0.03, 0.09, 0.78), Vector3(0.09, 0.075, 1.02)], [0.14, 0.085, 0.055, 0.02], fur, 0.08)
	k.ball(Vector3(0, 1.04, -0.05), Vector3(0.165, 0.14, 0.17), fur, 0.05)
	_paar(func(s: float) -> void:
		k.ball(Vector3(s * 0.045, 0.99, -0.21), Vector3(0.062, 0.05, 0.055), pale, 0.03)
		k.ball(Vector3(s * 0.145, 1.12, 0.0), Vector3(0.035, 0.04, 0.022), fur, 0.02, Vector3(0, s * 0.4, 0))
		k.limb([Vector3(s * 0.12, 0.22, 0.05), Vector3(s * 0.19, 0.14, -0.05), Vector3(s * 0.18, 0.09, -0.08)], [0.1, 0.085, 0.05], fur, 0.05)
		k.ball(Vector3(s * 0.2, 0.065, -0.15), Vector3(0.075, 0.025, 0.105), fur.darkened(0.3), 0.03, Vector3(0, s * -0.3, 0))
		for i in 3:
			k.limb([Vector3(s * 0.2, 0.065, -0.17), Vector3(s * (0.215 + (i - 1) * 0.06), 0.06, -0.275 + absf(i - 1) * 0.02)], [0.024, 0.018], fur.darkened(0.3), 0.015)
		k.limb([Vector3(s * 0.12, 0.78, -0.02), Vector3(s * 0.22, 0.61, -0.1), Vector3(s * 0.1, 0.6, -0.27)], [0.065, 0.055, 0.038], fur, 0.04)
		k.ball(Vector3(s * 0.085, 0.605, -0.31), Vector3(0.04, 0.035, 0.045), fur.darkened(0.3), 0.02))
	_mund(k, [Vector3(-0.065, 0.965, -0.235), Vector3(-0.03, 0.947, -0.258), Vector3(0, 0.962, -0.262), Vector3(0.03, 0.947, -0.258), Vector3(0.065, 0.965, -0.235)], 0.008, Color("#5a2a26"))
	k.relief = func(p: Vector3, _n: Vector3) -> float: return 0.012 * hair.get_noise_3d(p.x, p.y * 0.3, p.z * (0.3 if p.y < 0.2 else 1.0))
	k.tint = func(p: Vector3, n: Vector3, c: Color) -> Color:
		var v := hair.get_noise_3d(p.x, p.y * 0.3, p.z)
		var front := smoothstep(0.02, -0.06, p.z + 0.35 * absf(p.x) - 0.02) * smoothstep(-0.05, -0.4, n.z) * smoothstep(0.13, 0.1, absf(p.x)) * smoothstep(0.2, 0.3, p.y) * smoothstep(1.05, 1.0, p.y)
		if p.z < -0.18 and p.y < 0.7:
			front = 0.0
		return c.lerp(pale, front).lerp(c.darkened(0.35), clampf(-v, 0.0, 0.6)).lightened(clampf(v * 0.35, 0.0, 0.2))
	var neck := Vector3(0, 0.88, -0.01)
	k.swing(5, neck, 1.1, 0.3, 0.0, Vector3(0, 0.84, 0), Vector3(0, 0.95, -0.02))
	k.into(b, 0.014, 4700)
	b.move(5, neck, 1.1, 0.3)
	_paar(func(s: float) -> void:
		_blick(b, Vector3(s * 0.082, 1.07, -0.175), 0.032, Vector3(s * 0.55, 0.1, -0.85), Color("#2c1810"), fur.darkened(0.3), 0.2)
		for i in 3:
			_rohr(b, [Vector3(s * 0.07, 0.995 - i * 0.014, -0.25), Vector3(s * 0.15, 0.985 - i * 0.026, -0.27), Vector3(s * 0.21, 0.95 - i * 0.03, -0.25)], [0.003, 0.0025, 0.001], Color("#efe6d4"), 5, 0.1, 3, 2))
	b.blob(Vector3(0, 1.025, -0.26), Vector3(0.034, 0.024, 0.022), Color("#1c1416"), 0, 0.7, 0.0, 0, 0.5)
	b.move(0)
	# Fisch in den Pfoten
	var fish := Koerper.new(HAUT, 0.7)
	var scale_ := Color("#e87a3a")
	fish.ball(Vector3(-0.02, 0.625, -0.355), Vector3(0.155, 0.05, 0.034), scale_, 0.02, Vector3(0, 0, 0.12))
	fish.ball(Vector3(0.17, 0.65, -0.355), Vector3(0.03, 0.05, 0.01), scale_.darkened(0.15), 0.03, Vector3(0, 0, -0.5))
	fish.ball(Vector3(0.17, 0.62, -0.355), Vector3(0.03, 0.045, 0.01), scale_.darkened(0.15), 0.03, Vector3(0, 0, 0.6))
	fish.ball(Vector3(-0.01, 0.675, -0.355), Vector3(0.05, 0.03, 0.009), scale_.darkened(0.2), 0.02)
	fish.tint = func(p: Vector3, _n: Vector3, c: Color) -> Color: return c.lerp(Color("#fbe3c0"), smoothstep(0.62, 0.59, p.y - p.x * 0.12))
	fish.into(b, 0.011, 420)
	b.blob(Vector3(-0.115, 0.625, -0.385), Vector3(0.012, 0.012, 0.008), Color("#101014"), 0, 0.9, 0.0, 0, 0.3)


# --- Geisterschloss, Dächer, Vulkan, Strand, Wüste ---

func m_schwarze_katze(b: M) -> void:
	var fur := Color("#221e2c")
	var sheen := Color("#4a4263")
	var hair := _rauschen(2, 8.0)
	var k := Koerper.new(FELL, 0.25)
	k.grain = 0.0
	k.ball(Vector3(0, 0.23, 0.17), Vector3(0.185, 0.2, 0.22), fur, 0.06)
	k.limb([Vector3(0, 0.28, 0.12), Vector3(0, 0.48, 0.02), Vector3(0, 0.7, -0.05), Vector3(0, 0.82, -0.08)], [0.175, 0.145, 0.1, 0.085], fur, 0.06)
	k.ball(Vector3(0, 0.9, -0.12), Vector3(0.17, 0.14, 0.15), fur, 0.04)
	k.ball(Vector3(0, 0.845, -0.24), Vector3(0.06, 0.04, 0.04), fur.lightened(0.08), 0.03)
	_paar(func(s: float) -> void:
		k.ball(Vector3(s * 0.035, 0.85, -0.255), Vector3(0.036, 0.03, 0.028), fur.lightened(0.1), 0.015)
		k.ball(Vector3(s * 0.12, 0.86, -0.1), Vector3(0.06, 0.05, 0.07), fur, 0.03)
		k.limb([Vector3(s * 0.095, 0.98, -0.09), Vector3(s * 0.135, 1.08, -0.08), Vector3(s * 0.15, 1.17, -0.075)], [0.07, 0.042, 0.008], fur, 0.02)
		k.cut(Vector3(s * 0.128, 1.06, -0.135), Vector3(0.032, 0.065, 0.028), Color("#6d4a60"), 0.012, Vector3(0.1, 0, s * -0.25))
		k.limb([Vector3(s * 0.08, 0.5, -0.05), Vector3(s * 0.075, 0.26, -0.13), Vector3(s * 0.075, 0.07, -0.15)], [0.075, 0.046, 0.042], fur, 0.03)
		k.ball(Vector3(s * 0.075, 0.05, -0.185), Vector3(0.048, 0.032, 0.062), fur, 0.02)
		k.ball(Vector3(s * 0.155, 0.19, 0.12), Vector3(0.075, 0.15, 0.17), fur, 0.04, Vector3(-0.3, 0, 0))
		k.ball(Vector3(s * 0.17, 0.05, -0.05), Vector3(0.05, 0.032, 0.12), fur, 0.025, Vector3(0, s * -0.15, 0)))
	k.relief = func(p: Vector3, _n: Vector3) -> float:
		var toes := -0.007 * pow(absf(sin(p.x * 95.0)), 3.0) if p.y < 0.06 and p.z < -0.16 else 0.0
		return toes + 0.009 * hair.get_noise_3d(p.x, p.y * 0.3, p.z)
	k.tint = func(p: Vector3, n: Vector3, c: Color) -> Color:
		return c.lerp(sheen, clampf(0.15 + hair.get_noise_3d(p.x, p.y * 0.3, p.z) * 1.2 + n.y * 0.25, 0.0, 0.75)) if c.r < 0.35 else c
	k.into(b, 0.0145, 4600)
	_paar(func(s: float) -> void:
		_blick(b, Vector3(s * 0.078, 0.925, -0.225), 0.05, Vector3(s * 0.4, 0.05, -0.9), Color("#d8f04a"), fur, 0.16, 3.4, Color("#d8f04a"), true, 1.1)
		for i in 3:
			_rohr(b, [Vector3(s * 0.045, 0.86 - i * 0.012, -0.275), Vector3(s * 0.15, 0.87 - i * 0.03, -0.29), Vector3(s * 0.225, 0.85 - i * 0.045, -0.27)], [0.0028, 0.002, 0.001], Color("#d8d4e4"), 5, 0.1, 3, 2))
	b.blob(Vector3(0, 0.872, -0.282), Vector3(0.017, 0.012, 0.012), Color("#a8627a"), 0, 0.5, 0.0, 0, 0.35)
	# Halsband mit Glöckchen
	b.ring(Vector3(0, 0.755, -0.07), 0.1, 0.014, Vector3(0, 1, -0.25), Color("#7c2a8c"), 6, 0.4, 18)
	b.blob(Vector3(0, 0.735, -0.19), Vector3.ONE * 0.027, Color("#e7b53a"), 0, 0.9, 0.0, 0, 0.45)
	var tail := Koerper.new(FELL, 0.2)
	tail.grain = 0.0
	tail.limb([Vector3(0, 0.12, 0.28), Vector3(0, 0.08, 0.48), Vector3(0, 0.22, 0.65), Vector3(0, 0.5, 0.68), Vector3(0, 0.78, 0.6), Vector3(0, 0.95, 0.66)], [0.055, 0.05, 0.05, 0.055, 0.056, 0.02], fur, 0.02)
	tail.relief = k.relief
	tail.tint = k.tint
	tail.swing(6, Vector3(0, 0.1, 0.4), 2.0, 0.3, 0.0, Vector3(0, 0.1, 0.5), Vector3(0, 0.75, 0.62))
	tail.into(b, 0.0145, 800)


func m_tauben(b: M) -> void:
	_taube(b, Vector3(0, 0, 0), 0.15, Color("#8f9bb0"), 0.0)
	_taube(b, Vector3(0.58, 0, 0.22), -0.7, Color("#a9a39c"), 2.0)
	_taube(b, Vector3(-0.52, 0, 0.32), 0.6, Color("#7d8798"), 4.0)
	_taube(b, Vector3(0.22, 0, 0.58), -0.2, Color("#e2e0dc"), 6.0)


func _taube(b: M, at: Vector3, yaw: float, tone: Color, shift: float) -> void:
	var before := b.place
	b.place = Transform3D(Basis(Vector3.UP, yaw), at)
	var k := Koerper.new(FELL, 0.2)
	k.ball(Vector3(0, 0.27, 0.0), Vector3(0.1, 0.1, 0.16), tone, 0.04, Vector3(0.35, 0, 0))
	k.ball(Vector3(0, 0.29, -0.08), Vector3(0.085, 0.09, 0.09), tone, 0.04)
	k.limb([Vector3(0, 0.33, -0.1), Vector3(0, 0.41, -0.145), Vector3(0, 0.475, -0.155)], [0.07, 0.046, 0.045], tone, 0.03)
	k.ball(Vector3(0, 0.487, -0.17), Vector3(0.048, 0.048, 0.057), tone, 0.015)
	k.ball(Vector3(0, 0.21, 0.24), Vector3(0.055, 0.018, 0.14), tone.darkened(0.2), 0.04, Vector3(0.28, 0, 0))
	_paar(func(s: float) -> void:
		k.ball(Vector3(s * 0.088, 0.285, 0.05), Vector3(0.026, 0.065, 0.16), tone.lightened(0.08), 0.015, Vector3(0.3, s * -0.12, 0)))
	k.tint = func(p: Vector3, n: Vector3, c: Color) -> Color:
		var neck := smoothstep(0.33, 0.36, p.y) * smoothstep(0.46, 0.44, p.y)
		c = c.lerp(Color("#3f8a6e").lerp(Color("#8a4a94"), smoothstep(0.38, 0.41, p.y + 0.02 * sin(p.x * 60.0))), neck * 0.85)
		if absf(p.x) > 0.075 and p.z > 0.0:   # dunkle Binden auf den Flügeln
			var bar := absf(fposmod(p.z + p.y * 0.5, 0.075) - 0.037)
			c = c.lerp(Color("#343845"), smoothstep(0.014, 0.008, bar) * smoothstep(0.05, 0.07, p.z))
		if p.z > 0.31:
			c = c.lerp(Color("#343845"), 0.8)
		return c.darkened(0.12 * clampf(-n.y, 0.0, 1.0))
	var hip := Vector3(0, 0.2, 0.02)
	_ganz(k, 4, hip, 5.0, 0.25, shift)
	k.into(b, 0.013, 1050)
	_mv(b, 4, hip, 5.0, 0.25, shift)
	_paar(func(s: float) -> void:
		_blick(b, Vector3(s * 0.037, 0.498, -0.187), 0.014, Vector3(s, 0.1, -0.35), Color("#e8742a"), tone, 0.0, 1.0, Color("#e8742a")))
	_rohr(b, [Vector3(0, 0.488, -0.21), Vector3(0, 0.483, -0.245), Vector3(0, 0.468, -0.27)], [0.017, 0.011, 0.003], [Color("#efeae2"), Color("#4a4448"), Color("#2e2a2e")], 0, 0.3, 6, 2)
	b.move(0)
	_paar(func(s: float) -> void:
		_rohr(b, [Vector3(s * 0.045, 0.21, 0.01), Vector3(s * 0.05, 0.1, 0.025), Vector3(s * 0.05, 0.012, 0.0)], [0.022, 0.011, 0.01], Color("#d0626a"), 5, 0.2, 5, 1)
		for i in 3:
			_rohr(b, [Vector3(s * 0.05, 0.012, 0.0), Vector3(s * 0.05 + (i - 1) * 0.035, 0.007, -0.06 + absf(i - 1) * 0.012)], [0.01, 0.005], Color("#d0626a"), 5, 0.2, 4, 1))
	b.place = before


func m_salamander(b: M) -> void:
	var skin := Color("#4a1712")
	var ember := Color("#ff7a18")
	var spots := _rauschen(12, 2.6)
	var k := Koerper.new(HAUT, 0.45)
	k.limb([Vector3(0, 0.26, -0.62), Vector3(0.03, 0.26, -0.3), Vector3(-0.02, 0.27, 0.1), Vector3(-0.04, 0.22, 0.5), Vector3(0.05, 0.14, 0.9), Vector3(0.12, 0.08, 1.3), Vector3(0.05, 0.06, 1.68)],
		[0.13, 0.18, 0.2, 0.15, 0.1, 0.06, 0.012], skin, 0.06)
	k.ball(Vector3(0, 0.3, -0.8), Vector3(0.185, 0.12, 0.2), skin, 0.07)
	k.ball(Vector3(0, 0.27, -0.95), Vector3(0.14, 0.08, 0.14), skin, 0.06)
	_paar(func(s: float) -> void:
		k.ball(Vector3(s * 0.12, 0.39, -0.86), Vector3(0.06, 0.055, 0.065), skin, 0.03)
		k.cut(Vector3(s * 0.05, 0.31, -1.075), Vector3(0.012, 0.01, 0.02), Color("#200806"), 0.01)
		for z: float in [-0.42, 0.42]:
			var fore := z < 0.0
			var foot := Vector3(s * 0.48, 0.045, z + (-0.14 if fore else 0.12))
			k.limb([Vector3(s * 0.1, 0.24, z), Vector3(s * 0.38, 0.27, z + (0.08 if fore else -0.06)), foot], [0.095, 0.062, 0.045], skin, 0.04)
			for i in 4:
				var a := (i - 1.5) * 0.42
				var tip := foot + Vector3(s * sin(0.7 + a * s) * 0.0 + s * cos(a) * 0.09, -0.018, -sin(a) * 0.11 - 0.03)
				k.limb([foot, tip], [0.03, 0.018], skin, 0.015)
				k.ball(tip, Vector3.ONE * 0.026, ember, 0.008))
	k.cut(Vector3(0, 0.255, -0.97), Vector3(0.165, 0.007, 0.15), Color("#ff5a10"), 0.01)
	k.relief = func(p: Vector3, n: Vector3) -> float: return 0.01 * absf(sin(p.z * 24.0)) * smoothstep(-0.6, -0.4, p.z) * smoothstep(0.35, 0.0, absf(n.y)) + 0.012 * spots.get_noise_3dv(p * 4.0)
	k.tint = func(p: Vector3, n: Vector3, c: Color) -> Color:
		if c.r > 0.8:
			return Color(c, 0.0)
		var v := spots.get_noise_3dv(p + Vector3(3, 1, 0)) + 0.12 * n.y
		if v > 0.2:   # glühende Flecken wie beim Feuersalamander
			return Color(ember.lerp(Color("#ffd23c"), smoothstep(0.24, 0.42, v)), 0.0)
		return c.lerp(Color("#8a2a16"), smoothstep(0.02, 0.2, v)).lerp(Color("#a8431c"), 0.5 * smoothstep(-0.2, -0.8, n.y))
	k.swing(5, Vector3(0, 0.2, 0.6), 2.2, 0.16, 0.0, Vector3(0, 0.2, 0.6), Vector3(0.1, 0.1, 1.4))
	k.into(b, 0.019, 5000)
	_paar(func(s: float) -> void:
		_blick(b, Vector3(s * 0.135, 0.405, -0.88), 0.052, Vector3(s * 0.75, 0.15, -0.65), Color("#ffc832"), skin.darkened(0.2), 0.22, 2.6, Color("#ffc832"), true, 1.15))
	# Glühende Zacken auf dem Rücken, flackern
	for i in 9:
		var z := -0.66 + i * 0.17
		var y: float = 0.4 + 0.05 * sin(PI * clampf((z + 0.6) / 0.9, 0.0, 1.0)) - maxf(z - 0.25, 0.0) * 0.16
		var high := 0.27 * sin(PI * (0.25 + 0.6 * i / 8.0))
		var x := 0.03 * sin(z * 5.0 + 1.0)
		b.move(10, Vector3(x, y, z), 7.0 + i % 3, 0.1, i * 1.7)
		_rohr(b, [Vector3(x, y - 0.06, z), Vector3(x, y + high * 0.45, z + 0.02), Vector3(x, y + high, z + 0.12)], [0.062, 0.042, 0.004], [Color("#ff4a10"), Color("#ff8a1c"), Color("#ffe47a")], 0, -1.0, 6, 3)
	b.move(0)


func m_krabbe(b: M) -> void:
	var red := Color("#c02c17")
	var cream := Color("#efc795")
	var warts := _rauschen(8, 6.0)
	var k := Koerper.new(HAUT, 0.6)
	k.ball(Vector3(0, 0.36, 0.06), Vector3(0.4, 0.15, 0.27), red, 0.05)
	k.ball(Vector3(0, 0.42, 0.04), Vector3(0.29, 0.13, 0.2), red, 0.08)
	k.ball(Vector3(0, 0.29, 0.03), Vector3(0.32, 0.12, 0.23), cream, 0.04)
	for i in 9:   # Zähne am Panzerrand
		var a := lerpf(0.35, PI - 0.35, i / 8.0)
		k.limb([Vector3(cos(a) * 0.36, 0.37, 0.06 - sin(a) * 0.245), Vector3(cos(a) * 0.42, 0.38, 0.06 - sin(a) * 0.3)], [0.035, 0.008], red, 0.015)
	_paar(func(s: float) -> void:
		k.limb([Vector3(s * 0.1, 0.44, -0.15), Vector3(s * 0.115, 0.58, -0.19)], [0.035, 0.026], red, 0.02)
		# Schere: Oberarm, Unterarm, Handballen, fester Finger
		k.limb([Vector3(s * 0.32, 0.36, -0.1), Vector3(s * 0.52, 0.42, -0.2), Vector3(s * 0.58, 0.5, -0.27)], [0.065, 0.06, 0.05], red, 0.025)
		k.ball(Vector3(s * 0.62, 0.59, -0.32), Vector3(0.105, 0.125, 0.085), red, 0.025, Vector3(0, 0, s * -0.25))
		k.limb([Vector3(s * 0.67, 0.66, -0.33), Vector3(s * 0.725, 0.74, -0.38), Vector3(s * 0.69, 0.81, -0.43)], [0.062, 0.042, 0.012], [red, red, cream], 0.02))
	_mund(k, [Vector3(-0.1, 0.385, -0.195), Vector3(-0.05, 0.355, -0.215), Vector3(0.05, 0.355, -0.215), Vector3(0.1, 0.385, -0.195)], 0.013, Color("#5a1a16"))
	k.relief = func(p: Vector3, n: Vector3) -> float: return 0.02 * smoothstep(0.15, 0.45, warts.get_noise_3dv(p)) * smoothstep(0.0, 0.4, n.y) - 0.012 * smoothstep(0.03, 0.0, absf(absf(p.x) - 0.14 - p.z * 0.3)) * smoothstep(0.4, 0.7, n.y)
	k.tint = func(p: Vector3, n: Vector3, c: Color) -> Color:
		return c.lerp(Color("#e8742c"), smoothstep(0.1, 0.4, warts.get_noise_3dv(p)) * 0.7 * smoothstep(0.0, 0.5, n.y)).lerp(Color("#8e2018"), 0.45 * smoothstep(0.0, -0.4, warts.get_noise_3dv(p * 0.6)) * smoothstep(0.2, 0.7, n.y))
	k.into(b, 0.0165, 4300)
	_paar(func(s: float) -> void:
		b.move(0)
		_blick(b, Vector3(s * 0.12, 0.635, -0.2), 0.062, Vector3(s * 0.2, 0.05, -1), Color("#2f6f9a"), red, 0.2)
		# Beweglicher Finger schnappt
		b.move(6, Vector3(s * 0.57, 0.66, -0.34), 4.0, 0.22 * s, s)
		_rohr(b, [Vector3(s * 0.575, 0.65, -0.34), Vector3(s * 0.545, 0.75, -0.39), Vector3(s * 0.6, 0.82, -0.44)], [0.05, 0.036, 0.008], [red, red, cream], 5, 0.6, 7, 3)
		for i in 4:
			var z := -0.04 + i * 0.09
			var hip := Vector3(s * 0.33, 0.32, z)
			var knee := Vector3(s * (0.58 - absf(i - 1.0) * 0.03), 0.43 - i * 0.02, z * 1.6 - 0.02)
			b.move(4, hip, 11.0, 0.3, s + i * 1.9)
			_rohr(b, [hip, knee], [0.042, 0.034], red, 5, 0.6, 7, 2)
			_rohr(b, [knee + (hip - knee) * 0.06, knee.lerp(Vector3(s * 0.77, 0.02, z * 2.0), 0.5) + Vector3(s * 0.02, 0.02, 0), Vector3(s * (0.79 - i * 0.02), 0.015, z * 2.1)], [0.036, 0.024, 0.006], [red, Color("#e8693a"), Color("#5a1a16")], 5, 0.6, 7, 2))
	b.move(0)


func m_skarabaeus(b: M) -> void:
	var blue := Color("#0c6b74")
	var gold := Color("#d0921a")
	var k := Koerper.new(0, 0.85)
	k.ball(Vector3(0, 0.33, 0.22), Vector3(0.39, 0.25, 0.41), blue, 0.015)
	k.ball(Vector3(0, 0.33, -0.2), Vector3(0.33, 0.2, 0.19), blue, 0.015)
	k.ball(Vector3(0, 0.26, -0.42), Vector3(0.2, 0.11, 0.15), blue, 0.015)
	k.ball(Vector3(0, 0.22, 0.12), Vector3(0.33, 0.13, 0.42), Color("#1d3a4a"), 0.03)
	for i in 5:   # gezacktes Kopfschild
		var a := (i - 2) * 0.42
		k.limb([Vector3(sin(a) * 0.13, 0.25, -0.44 - cos(a) * 0.08), Vector3(sin(a) * 0.2, 0.235, -0.46 - cos(a) * 0.15)], [0.045, 0.014], gold, 0.015)
	k.relief = func(p: Vector3, n: Vector3) -> float:
		if n.y < 0.05:
			return 0.0
		if p.z > -0.02:   # Rillen der Flügeldecken
			var a := atan2(p.x, p.y - 0.12)
			return -0.012 * pow(absf(cos(a * 8.0)), 6.0) * smoothstep(0.62, 0.45, p.z) - 0.02 * smoothstep(0.018, 0.0, absf(p.x))
		return 0.0
	k.tint = func(p: Vector3, n: Vector3, c: Color) -> Color:
		if n.y < -0.1:
			return c
		if p.z > -0.04 and (absf(p.x) < 0.014 or p.z < -0.005):
			return Color(gold, 0.55)
		if p.z > 0.0:
			c = c.lerp(Color("#1b4fa8"), smoothstep(0.1, 0.6, p.z)).lerp(Color("#3fd0a8"), 0.5 * smoothstep(0.6, 1.0, n.y))
		elif p.z > -0.36 and Vector2(absf(p.x) - 0.13, p.z + 0.2).length() < 0.045:
			return Color(gold, 0.55)
		return c
	k.into(b, 0.0175, 3200)
	_paar(func(s: float) -> void:
		_blick(b, Vector3(s * 0.155, 0.32, -0.46), 0.055, Vector3(s * 0.6, 0.25, -0.75), Color("#20140c"), blue.darkened(0.3), 0.2)
		# Fühler mit Fächer
		_rohr(b, [Vector3(s * 0.08, 0.32, -0.52), Vector3(s * 0.17, 0.4, -0.62), Vector3(s * 0.23, 0.42, -0.68)], [0.013, 0.01, 0.01], gold, 0, 0.7, 5, 2)
		for i in 3:
			_rohr(b, [Vector3(s * 0.23, 0.42, -0.68), Vector3(s * (0.25 + i * 0.03), 0.47 - i * 0.03, -0.73 + i * 0.012)], [0.01, 0.017], gold, 0, 0.7, 5, 1)
		# Vorderbeine heben die Kugel
		_rohr(b, [Vector3(s * 0.26, 0.28, -0.28), Vector3(s * 0.5, 0.42, -0.36), Vector3(s * 0.43, 0.7, -0.22), Vector3(s * 0.34, 0.8, -0.18)], [0.055, 0.052, 0.036, 0.016], [blue.darkened(0.3), blue.darkened(0.3), gold, gold], 0, 0.7, 7, 3)
		for z: float in [0.02, 0.36]:
			var knee := Vector3(s * 0.6, 0.38, z + (-0.06 if z < 0.1 else 0.12))
			var tip := Vector3(s * 0.79, 0.015, z + (-0.12 if z < 0.1 else 0.26))
			_rohr(b, [Vector3(s * 0.27, 0.22, z), knee, knee.lerp(tip, 0.6), tip], [0.055, 0.05, 0.036, 0.012], [blue.darkened(0.3), blue.darkened(0.3), gold, gold.darkened(0.3)], 0, 0.7, 7, 3)
			for i in 3:
				var at := knee.lerp(tip, 0.25 + i * 0.2)
				_rohr(b, [at, at + Vector3(s * 0.07, -0.01, 0.02)], [0.014, 0.003], gold, 0, 0.7, 4, 1))
	# Goldene Sonnenkugel mit geprägten Strahlen, rollt langsam
	var at := Vector3(0, 0.9, -0.1)
	b.move(1, at, 0.7)
	var rows := [-0.5, -0.38, -0.26, -0.14, -0.046, -0.045, 0.045, 0.046, 0.14, 0.26, 0.38, 0.5]
	b.grid(11, 24, func(u: float, v: float) -> Vector3:
		var a := TAU * u
		var row := roundi(v * 11)
		var h: float = PI * rows[row]
		return at + Vector3(sin(h), sin(a) * cos(h), cos(a) * cos(h)) * (0.392 if row in [5, 6] else 0.38), gold, 0, 0.6, func(_u: float, v: float) -> Color:
			return Color("#1d4f9c") if roundi(v * 11) in [5, 6] else gold)
	for i in 6:
		var a := TAU * i / 6.0
		_paar(func(s: float) -> void:
			var dir := Vector3(s * 0.62, sin(a) * 0.785, cos(a) * 0.785)
			b.blob(at + dir * 0.375, Vector3.ONE * 0.034, Color("#0c8a86") if i % 2 else Color("#b3261c"), 0, 0.95, 0.0, 0, 0.25))
	b.move(0)


# --- Pilzwald, Kristallhöhle ---

## Schneckenfuß mit Hals und Fühlern. up = Höhe des Kopfes, long = Länge nach hinten
func _schneckenleib(b: M, skin: Color, rim: Color, front: float, back: float, up: float, wide: float, target: int, eye: Color) -> void:
	var bumps := _rauschen(7, 9.0)
	var k := Koerper.new(HAUT, 0.6)
	k.limb([Vector3(0, 0.02, back), Vector3(0, 0.06, back * 0.6), Vector3(0, 0.1, 0.0), Vector3(0, 0.1, front * 0.55)], [0.02, wide * 0.45, wide * 0.62, wide * 0.55], skin, 0.08)
	k.ball(Vector3(0, -0.03, (front * 0.75 + back) * 0.5), Vector3(wide, 0.065, (back - front * 0.75) * 0.52), rim, 0.05)
	k.limb([Vector3(0, 0.1, front * 0.45), Vector3(0, up * 0.5, front * 0.74), Vector3(0, up, front * 0.82)], [wide * 0.55, wide * 0.5, wide * 0.52], skin, 0.08)
	k.ball(Vector3(0, up + 0.02, front * 0.86), Vector3(wide * 0.62, wide * 0.55, wide * 0.6), skin, 0.05)
	var lip := front * 0.86 - wide * 0.57
	_mund(k, [Vector3(-wide * 0.38, up - 0.01, lip + wide * 0.12), Vector3(-wide * 0.18, up - 0.045, lip), Vector3(wide * 0.18, up - 0.045, lip), Vector3(wide * 0.38, up - 0.01, lip + wide * 0.12)], 0.012, Color("#7a3a44"))
	k.relief = func(p: Vector3, _n: Vector3) -> float: return 0.012 * bumps.get_noise_3dv(p) + 0.012 * absf(sin(p.z * 26.0)) * smoothstep(0.06, 0.0, p.y)
	k.tint = func(p: Vector3, n: Vector3, c: Color) -> Color: return c.lerp(rim, 0.6 * clampf(bumps.get_noise_3dv(p) * 1.5, 0.0, 1.0)).darkened(0.15 * clampf(-n.y, 0.0, 1.0))
	k.into(b, 0.0175, target)
	_paar(func(s: float) -> void:
		var root := Vector3(s * wide * 0.3, up + wide * 0.4, front * 0.86)
		var tip := Vector3(s * wide * 0.62, up + 0.42, front * 0.93)
		b.move(6, root, 1.4, 0.13, s)
		var start := b.points.size()
		_rohr(b, [root - Vector3(0, wide * 0.7, 0), root, root.lerp(tip, 0.5) + Vector3(0, 0.02, 0.03), tip], [0.04, 0.038, 0.027, 0.028], [skin, skin, skin, rim], 5, 0.5, 7, 2)
		_wert(b, start, 14.0)
		_blick(b, tip + Vector3(0, 0.03, 0), 0.062, Vector3(s * 0.25, 0.0, -1), eye, skin, 0.24)
		b.move(6, Vector3(s * wide * 0.3, up - 0.02, front * 0.86 - wide * 0.4), 2.0, 0.2, s)
		_rohr(b, [Vector3(s * wide * 0.3, up - 0.02, front * 0.86 - wide * 0.4), Vector3(s * wide * 0.5, up - 0.09, front * 0.86 - wide * 0.7)], [0.022, 0.014], rim, 5, 0.5, 6, 2)
		b.move(0))


func m_schnecke(b: M) -> void:
	_schneckenleib(b, Color("#cfa566"), Color("#9a6a38"), -1.02, 0.9, 0.5, 0.21, 3000, Color("#4f7a3a"))
	# Gewundenes Haus: ein Rohr rollt sich zur Mitte ein und wird dabei dünner.
	var way := []
	var thick := []
	var turns := 2.6
	for i in 27:
		var t := i / 26.0
		var a := -1.75 + TAU * turns * t
		var r := 0.53 * exp(-2.3 * t)
		way.append(Vector3(0.0, 0.9 + sin(a) * r, 0.2 + cos(a) * r))
		thick.append(0.28 * exp(-1.75 * t) * (1.0 + 0.1 * smoothstep(0.03, 0.0, t)))
	var pink := Color("#dd6c9e")
	var start := b.points.size()
	_rohr(b, way, thick, pink, 5, 0.5, 14, 3, func(u: float, v: float, _c: Color) -> Color:
		var tone := Color("#a02a68").lerp(Color("#e07aa4"), 0.5 + 0.5 * sin(v * 95.0))
		tone = tone.lerp(Color("#f3d3b4"), smoothstep(0.8, 0.95, absf(sin(TAU * u))) * 0.7)
		return tone.lerp(Color("#f3d3b4"), maxf(smoothstep(0.8, 1.0, v), smoothstep(0.025, 0.012, v))))
	_wert(b, start, 5.0)
	b.blob(Vector3(0, 0.9, 0.2), Vector3(0.07, 0.07, 0.07), Color("#f3d3b4"), 5, 0.6, 0.0, 0, 0.5)
	# Mantel quillt aus der Öffnung
	var coat := Koerper.new(HAUT, 0.6)
	coat.ball(Vector3(0, 0.33, 0.1), Vector3(0.225, 0.235, 0.15), Color("#b98a4e"), 0.05)
	coat.limb([Vector3(0, 0.3, 0.05), Vector3(0, 0.2, -0.2), Vector3(0, 0.12, -0.5)], [0.17, 0.13, 0.09], Color("#c69a5c"), 0.08)
	coat.relief = func(p: Vector3, _n: Vector3) -> float: return 0.01 * sin(p.x * 60.0) * smoothstep(0.35, 0.5, p.y)
	coat.into(b, 0.024, 450)


func m_kristallschnecke(b: M) -> void:
	_schneckenleib(b, Color("#a99ae0"), Color("#6f5cc0"), -1.15, 1.05, 0.36, 0.27, 3600, Color("#38c8e8"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var k := Koerper.new(1, 0.2)
	k.ball(Vector3(0, 0.26, 0.12), Vector3(0.31, 0.2, 0.52), Color("#4a3f78"), 0.05)
	k.relief = func(p: Vector3, _n: Vector3) -> float: return 0.035 * sin(p.x * 23.0) * sin(p.z * 17.0 + p.y * 20.0)
	k.into(b, 0.03, 420)
	var tones := [Color("#7a5cf0"), Color("#58b8f8"), Color("#a06cf4"), Color("#8fdcff"), Color("#5a78f0")]
	var start := b.points.size()
	b.spike(Vector3(0, 0.2, 0.12), Vector3(0.02, 1.58, 0.2), 0.2, tones[0], 15, 0.9, 7)
	for i in 17:
		var a := i * 2.39996
		var far := sqrt((i + 1.0) / 17.0)
		var foot := Vector3(cos(a) * 0.23 * far, 0.24, 0.12 + sin(a) * 0.42 * far)
		var tip := foot + Vector3(cos(a) * 0.2 * far, rng.randf_range(0.75, 1.1) * (1.15 - 0.62 * far), sin(a) * 0.45 * far)
		b.spike(foot, tip, rng.randf_range(0.08, 0.13), tones[i % 5], 15, 0.9, 6)
	_wert(b, start, 3.0)
	for i in 5:   # kleine Leuchtsplitter
		var a := i * 1.9
		b.move(13, Vector3.ZERO, 1.6, 0.0, i * 1.3)
		b.spike(Vector3(cos(a) * 0.27, 0.27, 0.12 + sin(a) * 0.42), Vector3(cos(a) * 0.37, 0.5, 0.12 + sin(a) * 0.58), 0.035, Color("#a8f0ff"), 15, -1.0, 5)
	b.move(0)


# --- Bibliothek ---

func m_buecherwurm(b: M) -> void:
	var green := Color("#689e2a")
	var belly := Color("#d3d478")
	var before := b.place
	b.place = Transform3D(Basis(Vector3.UP, 0.12), Vector3(-0.02, 0, 0.18))
	_buch(b, Vector3.ZERO, Vector3(2.0, 0.44, 1.36), Color("#9c2a26"))
	b.place = before
	var way: Array[Vector3] = [Vector3(0.78, 0.74, 0.02), Vector3(0.62, 0.57, 0.28), Vector3(0.22, 0.64, 0.46), Vector3(-0.16, 0.7, 0.3), Vector3(-0.2, 0.98, 0.08), Vector3(-0.08, 1.32, 0.06), Vector3(-0.04, 1.62, -0.06)]
	var k := Koerper.new(HAUT, 0.4)
	k.limb(way, [0.05, 0.14, 0.2, 0.24, 0.235, 0.22, 0.2], green, 0.03, 6)
	k.ball(Vector3(-0.04, 1.82, -0.12), Vector3(0.275, 0.26, 0.25), green, 0.05)
	k.ball(Vector3(-0.04, 1.73, -0.3), Vector3(0.16, 0.1, 0.09), belly, 0.05)
	k.ball(Vector3(-0.04, 1.81, -0.375), Vector3(0.05, 0.042, 0.04), Color("#e79a7a"), 0.02)
	_mund(k, [Vector3(-0.175, 1.745, -0.33), Vector3(-0.11, 1.695, -0.375), Vector3(-0.04, 1.68, -0.39), Vector3(0.03, 1.695, -0.375), Vector3(0.095, 1.745, -0.33)], 0.017, Color("#6e2a28"))
	_paar(func(s: float) -> void:
		k.ball(Vector3(-0.04 + s * 0.19, 1.75, -0.24), Vector3(0.06, 0.05, 0.05), Color("#f0a07c"), 0.04)
		k.limb([Vector3(-0.1 + s * 0.16, 1.3, -0.08), Vector3(-0.08 + s * 0.29, 1.19, -0.2), Vector3(-0.06 + s * 0.16, 1.24, -0.36)], [0.05, 0.042, 0.045], green, 0.03))
	# Lauflänge entlang des Leibs für die Ringe
	var lengths := PackedFloat32Array([0.0])
	for i in way.size() - 1:
		lengths.append(lengths[i] + way[i].distance_to(way[i + 1]))
	var along := func(p: Vector3) -> float:
		var best := 1e9
		var found := 0.0
		for i in way.size() - 1:
			var t := clampf((p - way[i]).dot(way[i + 1] - way[i]) / way[i].distance_squared_to(way[i + 1]), 0.0, 1.0)
			var d := p.distance_squared_to(way[i].lerp(way[i + 1], t))
			if d < best:
				best = d
				found = lerpf(lengths[i], lengths[i + 1], t)
		return found
	k.relief = func(p: Vector3, _n: Vector3) -> float: return 0.0 if p.y > 1.6 or (p.z < -0.2 and p.y > 1.1) else 0.03 * (absf(sin(along.call(p) * 15.0)) - 0.6)
	k.tint = func(p: Vector3, n: Vector3, c: Color) -> Color:
		if c.r > 0.7 or c.g < 0.4:
			return c
		if p.y > 0.85 and p.y < 1.62 and n.z < -0.45 and absf(p.x + 0.1) < 0.16:
			return c.lerp(belly, smoothstep(-0.45, -0.65, n.z))
		if p.y < 1.6:
			c = c.lerp(Color("#3c701c"), 0.8 * pow(1.0 - absf(sin(along.call(p) * 15.0)), 1.5))
		return c.lerp(Color("#94c040"), 0.35 * clampf(n.y, 0.0, 1.0))
	var pivot := Vector3(-0.18, 0.95, 0.1)
	k.swing(6, pivot, 1.3, 0.07, 0.0, Vector3(-0.18, 0.95, 0.1), Vector3(-0.08, 1.4, 0.0))
	k.into(b, 0.021, 4600)
	b.move(6, pivot, 1.3, 0.07)
	_paar(func(s: float) -> void:
		var eye := Vector3(-0.04 + s * 0.125, 1.89, -0.305)
		_blick(b, eye, 0.09, Vector3(s * 0.12, -0.02, -1), Color("#5a3a1c"), green.darkened(0.25), 0.2)
		b.ring(eye + Vector3(s * 0.02, 0, -0.075), 0.115, 0.013, Vector3(s * 0.12, 0, -1), Color("#2a2024"), 0, 0.7, 20)
		_rohr(b, [eye + Vector3(s * 0.135, 0.01, -0.06), Vector3(-0.04 + s * 0.285, 1.92, -0.2), Vector3(-0.04 + s * 0.275, 1.92, 0.0)], [0.011, 0.011, 0.009], Color("#2a2024"), 0, 0.7, 5, 2)
		_rohr(b, [Vector3(-0.04 + s * 0.1, 2.03, -0.1), Vector3(-0.04 + s * 0.13, 2.18, -0.14), Vector3(-0.04 + s * 0.19, 2.29, -0.2)], [0.022, 0.016, 0.014], green.darkened(0.2), 5, 0.3, 6, 3)
		b.blob(Vector3(-0.04 + s * 0.2, 2.31, -0.21), Vector3.ONE * 0.045, Color("#f0c23a"), 0, 0.7, 0.0, 0, 0.45))
	_rohr(b, [Vector3(-0.075, 1.905, -0.395), Vector3(-0.04, 1.925, -0.41), Vector3(-0.005, 1.905, -0.395)], [0.012, 0.012, 0.012], Color("#2a2024"), 0, 0.7, 5, 2)
	b.move(0)


func m_eule(b: M) -> void:
	var brown := Color("#8a5c34")
	var dark := Color("#4e321e")
	var cream := Color("#eed9b2")
	var before := b.place
	b.place = Transform3D(Basis(Vector3.UP, -0.1), Vector3(-0.02, 0, 0.03))
	_buch(b, Vector3.ZERO, Vector3(1.36, 0.33, 0.96), Color("#54307e"))
	b.place = before
	var k := Koerper.new(FELL)
	k.grain = 0.0
	k.limb([Vector3(0, 0.62, 0.05), Vector3(0, 0.88, 0.03), Vector3(0, 1.2, 0.03)], [0.29, 0.37, 0.33], brown, 0.08)
	k.ball(Vector3(0, 1.52, 0.0), Vector3(0.4, 0.31, 0.33), brown, 0.08)
	k.limb([Vector3(0, 0.6, 0.3), Vector3(0, 0.4, 0.46)], [0.16, 0.06], dark, 0.08)
	_paar(func(s: float) -> void:
		k.ball(Vector3(s * 0.165, 1.53, -0.25), Vector3(0.185, 0.19, 0.09), cream, 0.03)
		k.limb([Vector3(s * 0.24, 1.72, -0.12), Vector3(s * 0.36, 1.9, -0.14)], [0.1, 0.012], brown, 0.04)
		k.ball(Vector3(s * 0.15, 0.44, -0.08), Vector3(0.11, 0.12, 0.12), cream, 0.05)
		for i in 3:
			k.limb([Vector3(s * 0.15, 0.38, -0.12), Vector3(s * 0.15 + (i - 1) * 0.075, 0.365, -0.27 + absf(i - 1) * 0.03)], [0.045, 0.03], Color("#e0a13a"), 0.02))
	# Federreihen: versetzte Bögen
	var plume := func(p: Vector3) -> float:
		var row := p.y / 0.105
		var line := floorf(row)
		var u := atan2(p.x, -p.z) * 3.6 + 0.5 * fposmod(line, 2.0)
		var arc := fposmod(u, 1.0) - 0.5
		return fposmod(row - line - 1.6 * arc * arc, 1.0)
	k.relief = func(p: Vector3, _n: Vector3) -> float: return 0.022 * (1.0 - float(plume.call(p))) if p.y > 0.5 and p.y < 1.36 else 0.0
	k.tint = func(p: Vector3, n: Vector3, c: Color) -> Color:
		if c.r > 0.85 and p.y < 0.5:
			return c
		var f: float = plume.call(p)
		if p.y > 0.5 and p.y < 1.36:
			var chest := smoothstep(0.02, -0.12, p.z + 0.25 * absf(p.x)) * smoothstep(0.31, 0.26, absf(p.x))
			c = c.lerp(cream, chest * 0.92)
			return c.lerp(dark, (0.7 if chest > 0.5 else 0.55) * smoothstep(0.2, 0.02, f) * (1.0 if chest < 0.5 else 0.8)).lightened(0.08 * f)
		if p.y > 1.3 and p.z < -0.18:   # Gesichtsschleier
			var d := minf(Vector2(p.x - 0.165, p.y - 1.54).length(), Vector2(p.x + 0.165, p.y - 1.54).length())
			c = c.lerp(dark, smoothstep(0.16, 0.185, d) * smoothstep(0.23, 0.2, d) * 0.85).lerp(Color("#c08a4e"), smoothstep(0.12, 0.09, d) * 0.7)
		return c
	k.into(b, 0.021, 4700)
	_paar(func(s: float) -> void:
		_blick(b, Vector3(s * 0.165, 1.54, -0.305), 0.115, Vector3(s * 0.15, 0, -1), Color("#f0a81e"), dark, 0.2, 1.0, Color("#f0a81e"))
		# Flügel aus Deck- und Schwungfedern
		b.move(6, Vector3(s * 0.33, 1.28, 0.05), 1.6, 0.12 * s)
		b.blob(Vector3(s * 0.385, 1.08, 0.06), Vector3(0.06, 0.25, 0.2), brown, 6, 0.0, 0.0, 0, 0.6)
		for i in 6:
			_feder(b, Vector3(s * 0.43, 1.02 - i * 0.012, -0.09 + i * 0.06), Vector3(s * -0.12, -1, 0.12 + i * 0.05), 0.42 + 0.02 * i, 0.055, Vector3(s, 0, 0), 0.12, brown.darkened(0.12 * (i % 2)), dark, 6, 0.05, 3)
		for i in 5:
			_feder(b, Vector3(s * 0.435, 1.2, -0.07 + i * 0.065), Vector3(s * 0.06, -1, 0.1 + i * 0.04), 0.27, 0.055, Vector3(s, 0, 0), 0.15, brown.lightened(0.1), brown.darkened(0.25), 6, 0.05, 3)
		b.move(0))
	_rohr(b, [Vector3(0, 1.5, -0.32), Vector3(0, 1.46, -0.42), Vector3(0, 1.38, -0.41)], [0.05, 0.04, 0.006], [Color("#e0a13a"), Color("#e0a13a"), Color("#8a5a1c")], 0, 0.4, 8, 3)
	# Doktorhut mit Quaste
	b.place = Transform3D(Basis.from_euler(Vector3(-0.06, 0.0, 0.05)), Vector3(0, 1.75, 0.0))
	b.lathe([Vector2(0.29, 0.0), Vector2(0.27, 0.16), Vector2(0.0, 0.16)], 18, Color("#26243a"), 13)
	var start := b.points.size()
	b.box(Vector3(0, 0.18, 0), Vector3(0.7, 0.035, 0.7), Color("#26243a"), 13, 0.1, Vector3(0, PI / 4.0, 0), 0.3)
	_wert(b, start, 5.0)
	b.blob(Vector3(0, 0.21, 0), Vector3(0.035, 0.02, 0.035), Color("#e2b23c"), 13, 0.3, 0.0, 0, 0.4)
	_rohr(b, [Vector3(0, 0.215, 0), Vector3(0.24, 0.212, -0.12), Vector3(0.375, 0.17, -0.19), Vector3(0.385, 0.03, -0.195)], [0.01, 0.01, 0.01, 0.012], Color("#e2b23c"), 13, 0.3, 5, 2)
	_rohr(b, [Vector3(0.385, 0.05, -0.195), Vector3(0.387, 0.0, -0.195), Vector3(0.39, -0.12, -0.195)], [0.014, 0.024, 0.032], Color("#e2b23c"), 13, 0.3, 7, 1)
	b.place = before


# --- Aschewald ---

func m_phoenix(b: M) -> void:
	var red := Color("#e2401a")
	var orange := Color("#ff8a1e")
	var yellow := Color("#ffd84a")
	# Nest aus Schlacke mit Glut in den Ritzen
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var rock := Koerper.new(1)
	rock.ball(Vector3(0, 0.13, -0.05), Vector3(0.95, 0.29, 0.97), Color(1.0, 0.5, 0.1, 0.0), 0.02)
	rock.ball(Vector3(0, 0.45, -0.02), Vector3(0.4, 0.2, 0.4), Color(1.0, 0.55, 0.12, 0.0), 0.02)
	for i in 30:
		var a := i * 2.39996
		var far := sqrt((i + 0.3) / 30.0)
		var thick := rng.randf_range(0.17, 0.25)
		rock.ball(Vector3(cos(a) * 0.86 * far, 0.52 - 0.5 * far * far + rng.randf() * 0.06, -0.05 + sin(a) * 0.86 * far), Vector3(thick * 1.25, thick * 0.95, thick * 1.1), Color("#2c2730").lightened(rng.randf() * 0.08), 0.012, Vector3(rng.randf() - 0.5, rng.randf() * 3.0, rng.randf() - 0.5))
	var crack := _rauschen(4, 1.6)
	rock.relief = func(p: Vector3, _n: Vector3) -> float: return 0.05 * crack.get_noise_3dv(p * 2.5)
	rock.tint = func(p: Vector3, n: Vector3, c: Color) -> Color:
		if p.y < -0.1 or (c.a < 0.6 and c.a >= 0.25):
			return Color("#3a1c18")
		if c.a < 0.25:
			return Color(orange.lerp(yellow, clampf(0.5 + crack.get_noise_3dv(p * 3.0), 0.0, 1.0)), 0.0)
		return Color(c, 1.0).lightened(0.14 * clampf(n.y, 0.0, 1.0))
	rock.into(b, 0.036, 2300)
	var k := Koerper.new(FELL, 0.2)
	k.grain = 0.0
	k.limb([Vector3(0, 0.95, 0.3), Vector3(0, 1.2, 0.08), Vector3(0, 1.5, -0.1), Vector3(0, 1.8, -0.26), Vector3(0, 2.05, -0.36), Vector3(0, 2.2, -0.42)], [0.1, 0.22, 0.24, 0.13, 0.095, 0.1], [red, red, orange, orange, orange, red], 0.08)
	k.ball(Vector3(0, 2.24, -0.47), Vector3(0.125, 0.12, 0.15), red, 0.04)
	_paar(func(s: float) -> void:
		k.limb([Vector3(s * 0.12, 1.12, 0.06), Vector3(s * 0.15, 0.88, 0.0), Vector3(s * 0.15, 0.72, 0.03)], [0.13, 0.085, 0.035], red, 0.05)
		k.ball(Vector3(s * 0.2, 1.55, -0.04), Vector3(0.11, 0.12, 0.15), red, 0.06))
	k.relief = func(p: Vector3, _n: Vector3) -> float: return 0.012 * absf(sin(p.y * 32.0 + 2.5 * absf(sin(atan2(p.x, p.z) * 5.0))))
	k.tint = func(p: Vector3, n: Vector3, c: Color) -> Color:
		var f := absf(sin(p.y * 32.0 + 2.5 * absf(sin(atan2(p.x, p.z) * 5.0))))
		if p.z < -0.08 - 0.45 * (p.y - 1.2) and p.y < 1.85 and p.y > 1.15 and absf(p.x) < 0.17 and f > 0.55:
			return orange.lerp(yellow, f)
		return c.lerp(Color("#a81f14"), 0.6 * (1.0 - f))
	k.into(b, 0.022, 3000)
	_paar(func(s: float) -> void:
		_blick(b, Vector3(s * 0.093, 2.27, -0.53), 0.04, Vector3(s * 0.8, 0.1, -0.6), Color("#fff0a0"), red.darkened(0.3), 0.2, 1.0, Color("#fff0a0"))
		for i in 4:
			_rohr(b, [Vector3(s * 0.15, 0.76, 0.03), Vector3(s * 0.15 + (i - 1) * 0.06, 0.7, -0.06 if i < 3 else 0.1), Vector3(s * 0.15 + (i - 1) * 0.075, 0.62, -0.11 if i < 3 else 0.16)], [0.03, 0.024, 0.006], Color("#c9882a"), 5, 0.3, 5, 2)
		# Flügel: Arm, Schwungfedern, Deckfedern, alle schlagen gemeinsam
		b.move(8, Vector3(0, 1.5, 0), 2.5, 0.45)
		var arm := [Vector3(s * 0.12, 1.55, -0.02), Vector3(s * 0.48, 1.78, -0.12), Vector3(s * 0.85, 1.78, -0.1), Vector3(s * 1.05, 1.86, -0.04)]
		_rohr(b, arm, [0.1, 0.07, 0.05, 0.02], red, 6, 0.1, 7, 3)
		var start := b.points.size()
		for i in 9:
			var t := i / 8.0
			var root := Vector3(s * lerpf(0.98, 0.2, t), lerpf(1.84, 1.58, t), lerpf(-0.05, 0.02, t))
			var a := lerpf(0.35, 1.75, pow(t, 0.8))
			var dir := Vector3(s * cos(a), -0.72 * sin(a) + 0.1, 0.69 * sin(a))
			_feder(b, root, dir, lerpf(0.4, 0.68, sin(PI * minf(t + 0.25, 1.0))), 0.09, Vector3(0, 0.69, 0.72), 0.1, orange, yellow, 6, -1.0, 4)
		_wert(b, start, 7.0)
		start = b.points.size()
		for i in 8:
			var t := i / 7.0
			var root := Vector3(s * lerpf(0.98, 0.2, t), lerpf(1.88, 1.63, t), lerpf(-0.07, -0.02, t))
			var a := lerpf(0.5, 1.7, t)
			_feder(b, root + Vector3(0, 0.0, -0.035), Vector3(s * cos(a), -0.72 * sin(a) + 0.05, 0.69 * sin(a)), 0.36, 0.085, Vector3(0, 0.69, 0.72), 0.1, red.darkened(0.15), orange, 6, 0.15, 3)
			_feder(b, root + Vector3(0, 0.03, 0.03), Vector3(s * cos(a), -0.72 * sin(a) + 0.05, 0.69 * sin(a)), 0.3, 0.08, Vector3(0, 0.69, 0.72), 0.1, red.darkened(0.15), orange, 6, 0.15, 3)
		_wert(b, start, 0.6)
		b.move(0))
	_rohr(b, [Vector3(0, 2.26, -0.58), Vector3(0, 2.25, -0.7), Vector3(0, 2.17, -0.76)], [0.055, 0.038, 0.005], [Color("#f2c24a"), Color("#f2c24a"), Color("#7a4a18")], 0, 0.5, 8, 3)
	# Federkrone und langer Schweif
	for i in 5:
		var a := (i - 2) * 0.28
		_feder(b, Vector3(0, 2.33, -0.45), Vector3(sin(a) * 0.7, 1.0, 0.55 + 0.1 * i), 0.3 - absf(i - 2) * 0.03, 0.03, Vector3(0, 0.4, -1), 0.3, orange, yellow, 6, -1.0, 4)
	b.move(5, Vector3(0, 1.0, 0.3), 1.6, 0.09)
	var start := b.points.size()
	for i in 7:
		var a := (i - 3) * 0.17
		var long := 1.62 - absf(i - 3) * 0.13
		_feder(b, Vector3((i - 3) * 0.022, 1.02, 0.28), Vector3(sin(a), 0.14 + 0.05 * (i % 2), cos(a)), long, 0.085, Vector3.UP, 0.42, red if i % 2 else orange, yellow, 6, -1.0, 7, 0.75)
	_wert(b, start, 5.0)
	b.move(0)
	for i in 5:   # Funken steigen auf
		b.move(11, Vector3(cos(i * 1.7) * 0.6, 0.55, sin(i * 1.7) * 0.6), 1.1, 1.3, i * 1.26)
		b.blob(Vector3(cos(i * 1.7) * 0.6, 0.55, sin(i * 1.7) * 0.6), Vector3.ONE * 0.028, yellow, 0, -1.0, 0.0, 0, 0.25)
	b.move(0)


# --- Dinotal ---

func m_trex(b: M) -> void:
	var skin := Color("#9e4522")
	var dark := Color("#521e14")
	var cream := Color("#d9b27c")
	var hide := _rauschen(3, 1.3)
	var k := Koerper.new(6, 0.15)
	k.limb([Vector3(0, 4.05, -1.05), Vector3(0, 3.65, -0.5), Vector3(0, 3.25, 0.4), Vector3(0, 3.1, 1.4), Vector3(0, 3.0, 2.6), Vector3(0, 2.95, 4.0), Vector3(0.1, 3.15, 5.55)], [0.62, 0.82, 0.86, 0.58, 0.38, 0.22, 0.05], skin, 0.3)
	k.ball(Vector3(0, 3.2, -0.55), Vector3(0.66, 0.7, 0.8), skin, 0.3)
	k.limb([Vector3(0, 4.0, -1.0), Vector3(0, 4.55, -1.25), Vector3(0, 4.95, -1.5)], [0.6, 0.46, 0.44], skin, 0.25)
	# Schädel, Schnauze, Brauenwülste
	k.ball(Vector3(0, 5.05, -1.75), Vector3(0.48, 0.44, 0.55), skin, 0.15)
	k.limb([Vector3(0, 5.02, -1.9), Vector3(0, 4.96, -2.5), Vector3(0, 4.88, -2.88)], [0.38, 0.3, 0.24], skin, 0.12)
	k.cut(Vector3(0, 4.62, -2.6), Vector3(0.6, 0.085, 0.85), Color("#8a2f2c"), 0.05, Vector3(0.08, 0, 0))
	_paar(func(s: float) -> void:
		k.ball(Vector3(s * 0.3, 5.4, -1.95), Vector3(0.13, 0.1, 0.26), dark, 0.07, Vector3(0.25, s * 0.25, 0))
		k.ball(Vector3(s * 0.34, 4.85, -1.7), Vector3(0.18, 0.28, 0.3), skin, 0.12)
		k.cut(Vector3(s * 0.12, 5.03, -3.08), Vector3(0.045, 0.04, 0.08), Color("#3a1510"), 0.03)
		# Bein: Schenkel, Knie, Ferse, Fuß
		var hip := Vector3(s * 0.68, 3.0, 0.45)
		k.ball(hip + Vector3(s * 0.05, -0.25, -0.05), Vector3(0.5, 0.95, 0.72), skin, 0.25, Vector3(0.25, 0, 0))
		k.limb([Vector3(s * 0.78, 2.3, 0.2), Vector3(s * 0.8, 1.7, -0.12), Vector3(s * 0.8, 0.95, 0.5), Vector3(s * 0.8, 0.3, 0.2)], [0.52, 0.38, 0.2, 0.22], skin, 0.18)
		for i in 3:
			k.limb([Vector3(s * 0.8, 0.26, 0.15), Vector3(s * 0.8 + (i - 1) * 0.24, 0.17, -0.22), Vector3(s * 0.8 + (i - 1) * 0.33, 0.12, -0.5 + absf(i - 1) * 0.12)], [0.19, 0.15, 0.11], skin, 0.08)
		k.limb([Vector3(s * 0.8, 0.45, 0.35), Vector3(s * 0.7, 0.3, 0.6)], [0.1, 0.05], skin, 0.06))
	k.upright = 1.6
	k.relief = func(p: Vector3, n: Vector3) -> float:
		var fold := 0.03 * pow(absf(sin(p.y * 7.0 + p.z * 5.0)), 6.0) * smoothstep(0.5, 0.2, absf(p.z + 1.1)) * smoothstep(3.6, 4.0, p.y)
		return 0.05 * hide.get_noise_3dv(p * 2.5) - fold + 0.05 * maxf(0.0, sin(p.z * 9.0)) * smoothstep(0.85, 0.98, n.y) * smoothstep(2.6, 3.0, p.y)
	k.tint = func(p: Vector3, n: Vector3, c: Color) -> Color:
		if c.b > c.g * 0.85:
			return c
		var under := smoothstep(-0.25, -0.75, n.y) * smoothstep(1.6, 2.4, p.y)
		if p.z < -0.6 and p.y > 2.4:
			under = maxf(under, smoothstep(-0.3, -0.7, n.z) * smoothstep(4.6, 4.3, p.y))
		c = c.lerp(cream, under * 0.85)
		var bars := sin(p.z * 4.2 + hide.get_noise_3dv(p) * 4.0 + p.y * 0.6)
		c = c.lerp(dark, smoothstep(0.35, 0.6, bars) * smoothstep(-0.05, 0.45, n.y + 0.25) * 0.85 * (1.0 - under))
		if p.y < 0.6:
			c = c.lerp(dark, 0.4 * smoothstep(0.6, 0.1, p.y))
		return c.lerp(Color("#d88444"), 0.4 * clampf(hide.get_noise_3dv(p * 3.0) * 1.5, 0.0, 1.0))
	var neck := Vector3(0, 4.1, -0.9)
	k.swing(4, neck, 1.3, 0.08, 0.0, Vector3(0, 4.0, -0.95), Vector3(0, 4.75, -1.45))
	k.swing(5, Vector3(0, 3.1, 1.3), 1.1, 0.12, 0.0, Vector3(0, 3.1, 1.3), Vector3(0, 3.0, 4.2))
	k.into(b, 0.062, 6700)
	# Unterkiefer klappt im Takt mit dem Kopf auf
	var jaw := Koerper.new(6, 0.15)
	jaw.limb([Vector3(0, 4.66, -1.55), Vector3(0, 4.42, -2.1), Vector3(0, 4.4, -2.68)], [0.3, 0.235, 0.17], skin, 0.1)
	jaw.cut(Vector3(0, 4.62, -2.35), Vector3(0.18, 0.13, 0.55), Color("#a8403c"), 0.05, Vector3(-0.06, 0, 0))
	jaw.ball(Vector3(0, 4.5, -2.3), Vector3(0.12, 0.05, 0.4), Color("#d8707a"), 0.03)
	jaw.tint = func(p: Vector3, n: Vector3, c: Color) -> Color: return c.lerp(cream, smoothstep(0.1, -0.5, n.y) * 0.85) if c.b < c.g * 0.85 else c
	_ganz(jaw, 4, Vector3(0, 4.45, -1.2), 1.3, 0.13)
	jaw.into(b, 0.045, 700)
	b.move(4, Vector3(0, 4.45, -1.2), 1.3, 0.13)
	_paar(func(s: float) -> void:
		for i in 5:
			_rohr(b, [Vector3(s * (0.19 - maxf(i - 3.0, 0.0) * 0.05), 4.52, -1.98 - i * 0.165), Vector3(s * (0.2 - maxf(i - 3.0, 0.0) * 0.05), 4.67 + 0.02 * (i % 2), -2.0 - i * 0.165)], [0.035, 0.004], Color("#f4ead0"), 5, 0.5, 5, 1))
	b.move(4, neck, 1.3, 0.08)
	_paar(func(s: float) -> void:
		_blick(b, Vector3(s * 0.4, 5.22, -2.08), 0.15, Vector3(s * 0.85, 0.05, -0.6), Color("#f0b52a"), dark, 0.24, 2.2, Color("#f3dc9a"))
		for i in 7:
			var z := -1.98 - i * 0.165
			_rohr(b, [Vector3(s * (0.27 - 0.02 * i - (0.06 if i == 6 else 0.0)), 4.76, z), Vector3(s * (0.265 - 0.02 * i - (0.06 if i == 6 else 0.0)), 4.53 - 0.04 * float(i % 2 == 0), z - 0.02)], [0.046, 0.005], Color("#f4ead0"), 5, 0.5, 5, 1))
	b.move(0)
	_paar(func(s: float) -> void:
		# Kurze Arme
		var pivot := Vector3(s * 0.55, 3.45, -0.95)
		b.move(4, pivot, 3.0, 0.25, s)
		_rohr(b, [Vector3(s * 0.45, 3.5, -0.9), Vector3(s * 0.74, 3.12, -1.05), Vector3(s * 0.68, 3.0, -1.42), Vector3(s * 0.66, 2.9, -1.52)], [0.19, 0.12, 0.085, 0.07], [skin, skin, skin, dark], 6, 0.15, 8, 3)
		for i in 2:
			_rohr(b, [Vector3(s * (0.62 + i * 0.09), 2.93, -1.48), Vector3(s * (0.6 + i * 0.12), 2.78, -1.63), Vector3(s * (0.6 + i * 0.12), 2.66, -1.62)], [0.045, 0.04, 0.005], [skin, dark, Color("#2a201c")], 6, 0.3, 5, 2)
		b.move(0)
		for i in 3:
			var tip := Vector3(s * 0.8 + (i - 1) * 0.33, 0.12, -0.5 + absf(i - 1) * 0.12)
			_rohr(b, [tip + Vector3(0, 0.03, 0.08), tip + Vector3((i - 1) * 0.04, 0.03, -0.12), tip + Vector3((i - 1) * 0.06, -0.08, -0.24)], [0.1, 0.07, 0.008], Color("#33261f"), 6, 0.5, 7, 2))


func m_langhals(b: M) -> void:
	var skin := Color("#4f7f3a")
	var dark := Color("#234a2a")
	var cream := Color("#c6c280")
	var hide := _rauschen(7, 0.8)
	var k := Koerper.new(6, 0.12)
	k.ball(Vector3(0, 3.6, -0.5), Vector3(1.35, 1.4, 1.5), skin, 0.4)
	k.ball(Vector3(0, 3.45, 0.7), Vector3(1.45, 1.45, 1.8), skin, 0.5)
	k.ball(Vector3(0, 3.6, 1.7), Vector3(1.15, 1.2, 1.2), skin, 0.5)
	k.limb([Vector3(0, 3.7, 1.9), Vector3(0, 3.0, 3.5), Vector3(0.1, 2.1, 5.2), Vector3(0.35, 1.75, 6.5), Vector3(0.7, 1.85, 7.5)], [0.95, 0.55, 0.28, 0.13, 0.04], skin, 0.5)
	k.limb([Vector3(0, 3.95, -1.1), Vector3(0, 5.0, -2.35), Vector3(0, 6.7, -3.2), Vector3(0, 8.3, -3.65), Vector3(0, 9.0, -4.05)], [1.05, 0.72, 0.48, 0.38, 0.36], skin, 0.5)
	k.ball(Vector3(0, 9.12, -4.35), Vector3(0.43, 0.42, 0.55), skin, 0.2)
	k.ball(Vector3(0, 8.98, -4.95), Vector3(0.35, 0.27, 0.5), skin, 0.2)
	k.cut(Vector3(0, 8.88, -5.15), Vector3(0.5, 0.025, 0.42), Color("#5a2a2a"), 0.05, Vector3(0.12, 0, 0))
	_paar(func(s: float) -> void:
		k.ball(Vector3(s * 0.28, 9.38, -4.5), Vector3(0.14, 0.1, 0.22), skin, 0.1)
		k.ball(Vector3(s * 0.13, 9.2, -5.0), Vector3(0.1, 0.09, 0.12), skin, 0.08)
		k.cut(Vector3(s * 0.15, 9.22, -5.14), Vector3(0.045, 0.04, 0.06), Color("#24381e"), 0.03)
		for z: float in [-0.95, 1.65]:
			k.limb([Vector3(s * 0.88, 3.0, z), Vector3(s * 1.05, 1.6, z + (-0.12 if z < 0.0 else 0.12)), Vector3(s * 1.08, 0.7, z), Vector3(s * 1.08, 0.12, z - 0.05)], [0.8, 0.5, 0.42, 0.47], skin, 0.35)
			for i in 4:
				k.ball(Vector3(s * 1.08 + (i - 1.5) * 0.23, -0.06, z - 0.42 + absf(i - 1.5) * 0.1), Vector3(0.13, 0.16, 0.13), Color("#cfc3a0"), 0.03))
	k.upright = 2.2
	k.relief = func(p: Vector3, n: Vector3) -> float:
		return 0.07 * hide.get_noise_3dv(p * 2.2) - 0.05 * pow(absf(sin((p.y - p.z) * 2.6)), 10.0) * smoothstep(4.2, 5.0, p.y) * smoothstep(0.3, -0.3, n.z + 0.2) - 0.03 * pow(absf(sin(p.y * 7.0)), 8.0) * smoothstep(1.9, 1.4, p.y)
	k.tint = func(p: Vector3, n: Vector3, c: Color) -> Color:
		if c.r > 0.7 or c.g < 0.3:
			return c
		var under := smoothstep(-0.2, -0.75, n.y) * smoothstep(1.6, 2.3, p.y)
		if p.y > 4.0:
			under = maxf(under, smoothstep(-0.35, -0.8, n.z) * smoothstep(9.3, 8.9, p.y))
		c = c.lerp(cream, under * 0.85)
		var bars := sin(p.z * 2.3 + p.y * 1.4 + hide.get_noise_3dv(p) * 3.0)
		c = c.lerp(dark, smoothstep(0.3, 0.6, bars) * smoothstep(-0.4, 0.3, n.y + (0.5 if p.y > 4.5 else 0.0)) * (1.0 - under) * 0.8)
		return c.lerp(Color("#93b85c"), 0.45 * clampf(hide.get_noise_3dv(p * 2.5) * 1.6, 0.0, 1.0))
	var neck := Vector3(0, 3.9, -2.0)
	k.swing(4, neck, 0.7, 0.07, 0.0, Vector3(0, 4.1, -1.4), Vector3(0, 7.0, -3.3))
	k.swing(5, Vector3(0, 3.0, 3.2), 0.8, 0.12, 0.0, Vector3(0, 3.0, 3.0), Vector3(0.2, 2.0, 6.0))
	k.into(b, 0.092, 7400)
	b.move(4, neck, 0.7, 0.07)
	_paar(func(s: float) -> void:
		_blick(b, Vector3(s * 0.35, 9.25, -4.62), 0.175, Vector3(s * 0.85, 0.02, -0.55), Color("#c98a2a"), dark, 0.26))
	b.move(0)
	# Rückenzacken laufen bis auf den Schwanz
	for i in 17:
		var t := i / 16.0
		var at := Vector3(0, 4.98, -0.6).bezier_interpolate(Vector3(0, 5.35, 1.2), Vector3(0, 4.6, 2.4), Vector3(0.0, 3.35, 4.0), t)
		var high := 0.34 * sin(PI * (0.2 + 0.7 * t))
		_rohr(b, [at - Vector3(0, 0.12, 0), at + Vector3(0, high * 0.6, 0.05), at + Vector3(0, high, 0.18)], [0.12, 0.075, 0.01], [dark, Color("#a8632c"), Color("#d8a04a")], 6, 0.2, 6, 2)
