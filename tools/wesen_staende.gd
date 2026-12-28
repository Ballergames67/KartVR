extends "res://tools/wesen_figuren.gd"
## Marktstände, Losbude und Hexenkessel mit ihren Leuten. Vorn ist -Z, der Verkäufer steht hinter dem Tresen.
## Immer mit nur= aufrufen, sonst baut der Lauf alle Figuren aus wesen_figuren.gd mit:
##   … -s tools/wesen_staende.gd -- nur=stand_obst,stand_krug,stand_stoff,kaesestand,losbude,hexenkessel


func _init() -> void:
	super()
	fern.merge({stand_obst = 1100, stand_krug = 1000, stand_stoff = 950, kaesestand = 1000, losbude = 1100, hexenkessel = 1000})


## Tuchdach mit Streifen, das zwischen den Balken durchhängt, vorn mit Bogenkante.
func _dach(b: M, half: float, front: Vector2, back: Vector2, stripes: int, one: Color, two: Color) -> void:
	var cols := stripes * 4
	var at := func(u: float, v: float) -> Vector3:
		var sag := 0.05 * sin(PI * v) + 0.02 * absf(sin(PI * u * stripes)) * sin(PI * v)
		return Vector3(lerpf(-half, half, u), lerpf(front.x, back.x, v) - sag, lerpf(front.y, back.y, v))
	var tone := func(u: float, _v: float) -> Color: return one if int(minf(u, 0.999) * stripes) % 2 == 0 else two
	for side in 2:
		b.inside = side == 0
		b.grid(8, cols, func(u: float, v: float) -> Vector3: return at.call(u, v) - Vector3.UP * 0.012 * side, one, STOFF, 0.0, func(u: float, v: float) -> Color: return (tone.call(u, v) as Color).darkened(0.3 * side))
		b.move(6, Vector3(0, front.x, front.y), 1.9, 0.12)
		b.grid(3, cols, func(u: float, v: float) -> Vector3:
			var bow := 0.13 + 0.13 * absf(sin(PI * u * stripes))
			return Vector3(lerpf(-half, half, u), front.x - bow * v, front.y - 0.015 * sin(v * 3.0) + 0.006 * side), one, STOFF, 0.0, func(u: float, v: float) -> Color: return (tone.call(u, v) as Color).darkened(0.12 * v + 0.25 * side))
		b.move(0)
	b.inside = false


## Laterne am Haken, pendelt leicht.
func _laterne(b: M, at: Vector3, glow: Color) -> void:
	b.move(6, at, 1.6, 0.1, at.x)
	var brass := Color("#a87a2c")
	b.rod(at, at - Vector3(0, 0.1, 0), 0.008, 0.008, brass, 0, 0.6, 5)
	b.lathe_at(at - Vector3(0, 0.36, 0), [Vector2(0, 0), Vector2(0.075, 0.0), Vector2(0.085, 0.02), Vector2(0.06, 0.035)], 10, brass, 0, 0.7)
	b.lathe_at(at - Vector3(0, 0.33, 0), [Vector2(0.05, 0), Vector2(0.075, 0.07), Vector2(0.05, 0.16)], 8, glow, 0, -1.0)
	b.lathe_at(at - Vector3(0, 0.18, 0), [Vector2(0.085, 0), Vector2(0.06, 0.03), Vector2(0.03, 0.07), Vector2(0, 0.085)], 10, brass, 0, 0.7)
	for i in 4:
		var a := TAU * (i + 0.5) / 4.0
		var d := Vector3(cos(a), 0, sin(a))
		b.rod(at - Vector3(0, 0.33, 0) + d * 0.07, at - Vector3(0, 0.17, 0) + d * 0.07, 0.007, 0.007, brass, 0, 0.6, 4)
	b.move(0)


## Verkäufer hinter dem Tresen: eine Hand winkt, die andere liegt auf der Theke.
func _haendler(b: M, x: float, z: float, o: Dictionary) -> void:
	var before := b.place
	b.place = before * Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 1.07), Vector3(x, 0, z))
	var s: float = o.get("winkt", 1.0)
	var elbow := Vector3(s * 0.33, 1.2, -0.06)
	var wave := [6, b.place * elbow, 5.2, 0.3, x * 3.0]
	var down := Vector3(-s * 0.23, 0.95, -0.27)
	var arms := [{dir = Vector3(0, 0, -1), innen = Vector3.DOWN, daumen = Vector3(s, 0, 0), griff = 0.15}, {}]
	arms[1] = {dir = Vector3(s * 0.1, 1, 0), innen = Vector3.FORWARD, daumen = Vector3(-s, 0, 0), griff = 0.12, fan = 0.24}
	for a: Dictionary in arms:
		a.jacke = o.hemd
	var high := Vector3(s * 0.36, 1.45, -0.12)
	var right := s > 0.0
	_mensch(b, {jacke = o.hemd, hose = o.hose, haut = o.haut, kragen = (o.hemd as Color).lightened(0.35), dick = o.get("dick", 1.12), ziel = 1100,
		ellbogen = [Vector3(-0.31, 1.03, -0.02) if right else elbow, elbow if right else Vector3(0.31, 1.03, -0.02)],
		hand = [down if right else high, high if right else down], arme = [arms[0] if right else arms[1], arms[1] if right else arms[0]], seed = roundi(x * 10.0) + 4})
	# Schürze: gewölbt um den Bauch, mit Band
	if o.has("schuerze"):
		b.inside = true
		b.grid(8, 12, func(u: float, v: float) -> Vector3:
			var a := lerpf(-1.05, 1.05, u) * (1.0 - 0.45 * smoothstep(0.6, 1.0, v))
			var r := 0.2 + 0.012 * sin(u * 22.0) * (1.0 - v)
			return Vector3(sin(a) * r * 1.02, lerpf(0.5, 1.22, v), -cos(a) * r * lerpf(0.86, 0.78, v)), o.schuerze, STOFF, 0.0)
		b.inside = false
	_kopf(b, Vector3(0, 1.485, -0.015), 1.12, {haut = o.haut, iris = Color("#4a2f1c"), haar = o.haar, braue = o.haar, frisur = o.get("frisur", "kurz"), offen = 0.9, nase = o.get("nase", 1.15), turn = Vector3(0.02, s * -0.15, 0)})
	var top := Transform3D(Basis.from_euler(Vector3(0.02, s * -0.15, 0)).scaled(Vector3.ONE * 1.12), Vector3(0, 1.485, -0.015))
	var here := b.place
	b.place = here * top
	if o.has("bart"):
		_paar(func(q: float) -> void: _rohr(b, [Vector3(q * 0.004, -0.054, -0.135), Vector3(q * 0.04, -0.062, -0.128), Vector3(q * 0.075, -0.05, -0.108), Vector3(q * 0.092, -0.026, -0.1)], [0.013, 0.017, 0.01, 0.003], o.bart, FELL, 0.1, 7, 3))
	match o.get("hut", ""):
		"stroh":
			b.lathe([Vector2(0.245, 0.062), Vector2(0.25, 0.07), Vector2(0.14, 0.078), Vector2(0.133, 0.16), Vector2(0.11, 0.185), Vector2(0, 0.192)], 28, Color("#e2c476"), STRICK, 0.0, 0.05)
			b.inside = true
			b.lathe([Vector2(0.245, 0.062), Vector2(0.125, 0.07)], 28, Color("#b7974f"), STRICK)
			b.inside = false
			_ring(b, Vector3(0, 0.093, 0), 0.139, 0.017, Vector3.UP, o.band, STOFF, 0.0, 22, Vector3.ONE)
		"turban":
			for i in 5:
				_ring(b, Vector3(0, 0.085 + i * 0.027, 0.012), 0.122 - 0.012 * i * i * 0.35, 0.034, Vector3(0.18 * sin(i * 2.2), 1, 0.2 * cos(i * 1.7)), (o.band as Color).lightened(0.06 * (i % 2)), STOFF, 0.0, 22, Vector3.ONE)
			_perle(b, Vector3(0, 0.215, 0.01), 0.055, o.band, STOFF, 0.0)
			_perle(b, Vector3(0, 0.12, -0.15), 0.02, Color("#2fb08c"), 15, 0.9)
		"weiss":
			b.lathe([Vector2(0.128, 0.06), Vector2(0.133, 0.07), Vector2(0.133, 0.12), Vector2(0.16, 0.15), Vector2(0.165, 0.2), Vector2(0.12, 0.235), Vector2(0, 0.24)], 24, Color("#f6f3ec"), STOFF, 0.0, 0.0, func(u: float, v: float) -> Color: return Color("#f6f3ec").darkened(0.16 * (0.5 + 0.5 * sin(u * TAU * 12.0)) * smoothstep(0.3, 0.6, v)))
		"kreissaege":
			b.lathe([Vector2(0.128, 0.068), Vector2(0.215, 0.07), Vector2(0.217, 0.08), Vector2(0.135, 0.085), Vector2(0.132, 0.155), Vector2(0.0, 0.16)], 28, Color("#efe0ae"), STRICK, 0.1)
			_ring(b, Vector3(0, 0.107, 0), 0.134, 0.02, Vector3.UP, o.band, STOFF, 0.0, 22, Vector3.ONE)
	b.place = before


## Holzstand: Pfosten, Tresen aus Brettern, Querbalken.
func _holz(b: M, tone: Color, half := 1.34, front := -0.84, rear := 0.84) -> void:
	for x: float in [-half, half]:
		b.rod(Vector3(x, 0, front), Vector3(x, 2.1, front), 0.05, 0.043, tone.darkened(0.2), HOLZ, 0.0, 9, 0.04)
		b.rod(Vector3(x, 0, rear), Vector3(x, 2.72, rear), 0.05, 0.043, tone.darkened(0.2), HOLZ, 0.0, 9, 0.04)
		b.rod(Vector3(x, 2.05, front - 0.36), Vector3(x, 2.76, rear + 0.18), 0.034, 0.034, tone.darkened(0.1), HOLZ, 0.0, 7)
		b.rod(Vector3(x, 1.62, front), Vector3(x * 0.78, 2.1, front), 0.026, 0.026, tone, HOLZ, 0.0, 6)
	b.rod(Vector3(-half - 0.08, 2.1, front), Vector3(half + 0.08, 2.1, front), 0.04, 0.04, tone.darkened(0.1), HOLZ, 0.0, 8)
	for i in 9:
		var x := -half + 0.15 + i * (2.0 * half - 0.3) / 8.0
		b.box(Vector3(x, 0.44 + 0.012 * sin(i * 2.3), front + 0.03), Vector3((2.0 * half - 0.3) / 8.0 - 0.012, 0.84, 0.035), tone.lightened(0.05 * sin(i * 3.7)), HOLZ, 0.0, Vector3(0, 0, 0.008 * sin(i * 5.1)), 0.2)
	for i in 3:
		b.box(Vector3(0, 0.905, front - 0.03 + 0.14 + i * 0.27), Vector3(half * 2.0 + 0.12, 0.045, 0.262), tone.lightened(0.12 + 0.04 * (i % 2)), HOLZ, 0.1, Vector3.ZERO, 0.3)


## Korb aus Flechtwerk, darin rund gestapelte Früchte.
func _korb(b: M, at: Vector3, r: float, fruit: Color, long: float, leaf: bool) -> void:
	var weave := Color("#9a6a38")
	b.lathe_at(at, [Vector2(0, 0.0), Vector2(r * 0.72, 0.0), Vector2(r * 0.9, 0.05), Vector2(r, 0.12)], 20, weave, STRICK)
	_ring(b, at + Vector3(0, 0.12, 0), r, 0.02, Vector3.UP, weave.lightened(0.15), STRICK, 0.0, 20, Vector3.ONE)
	var n := 0
	for layer: Array in [[7, r * 0.68, 0.125], [4, r * 0.36, 0.185], [1, 0.0, 0.235]]:
		for i: int in layer[0]:
			var a: float = TAU * i / layer[0] + layer[2] * 9.0
			var p := at + Vector3(cos(a) * layer[1], layer[2], sin(a) * layer[1])
			n += 1
			var tone := fruit.lerp(fruit.darkened(0.3) if n % 3 == 0 else fruit.lightened(0.18), 0.5)
			_perle(b, p, 0.066, tone, 0, 0.75, 7, 11, Vector3(1.0, 0.94, long))
			if leaf and n % 2 == 0:
				_rohr(b, [p + Vector3(0, 0.055, 0), p + Vector3(0.01, 0.085, 0.004)], [0.005], Color("#5a3d22"), HOLZ, 0.0, 4, 1)
				_perle(b, p + Vector3(0.03, 0.075, 0), 0.026, Color("#4c8f34"), 3, 0.2, 3, 5, Vector3(1.0, 0.25, 0.5))


func m_stand_obst(b: M) -> void:
	_holz(b, Color("#8a5a34"))
	_dach(b, 1.4, Vector2(2.14, -1.24), Vector2(2.8, 1.03), 8, Color("#f3ead6"), Color("#cf3a30"))
	_laterne(b, Vector3(-0.84, 2.06, -0.98), Color("#ffb84a"))
	_laterne(b, Vector3(0.84, 2.06, -0.98), Color("#ffd884"))
	for f: Array in [[-0.95, Color("#f28a1e"), 1.0, true], [-0.32, Color("#d2322c"), 1.0, true], [0.3, Color("#86b93a"), 1.05, true], [0.93, Color("#f2c728"), 1.35, false]]:
		_korb(b, Vector3(f[0], 0.93, -0.55), 0.225, f[1], f[2], f[3])
	# Kisten mit Trauben und Melonen vor dem Stand
	for i in 2:
		var at := Vector3(-0.8 + i * 1.55, 0.0, -1.06)
		for k in 3:
			b.box(at + Vector3(0, 0.05 + k * 0.095, -0.16), Vector3(0.56, 0.07, 0.022), Color("#b98a54"), HOLZ, 0.0, Vector3.ZERO, 0.2)
			b.box(at + Vector3(0, 0.05 + k * 0.095, 0.16), Vector3(0.56, 0.07, 0.022), Color("#b98a54"), HOLZ, 0.0, Vector3.ZERO, 0.2)
			for x: float in [-0.28, 0.28]:
				b.box(at + Vector3(x, 0.05 + k * 0.095, 0), Vector3(0.022, 0.07, 0.34), Color("#a87a48"), HOLZ, 0.0, Vector3.ZERO, 0.2)
		if i == 0:
			for k in 5:
				b.blob(at + Vector3(-0.17 + (k % 3) * 0.17, 0.24 + 0.1 * (k / 3), -0.04 + 0.08 * (k % 2)), Vector3(0.115, 0.1, 0.1), Color("#4f8a3a"), 0, 0.45, 0.0, 0, 0.7, func(u: float, _v: float) -> Color: return Color("#2f6428") if fposmod(u * 9.0, 1.0) < 0.42 else Color("#86b658"))
		else:
			for k in 34:
				var a := k * 2.4
				_perle(b, at + Vector3(cos(a) * 0.036 * sqrt(k), 0.36 - 0.0042 * k, sin(a) * 0.02 * sqrt(k)), 0.034, Color("#5c2a72").lightened(0.08 * (k % 3)), 0, 0.7, 4, 6)
	_haendler(b, 0.02, 0.4, {hemd = Color("#efe8d8"), hose = Color("#5a4630"), haut = Color("#b97a4e"), haar = Color("#2c1b12"), bart = Color("#2c1b12"), hut = "stroh", band = Color("#cf3a30"), schuerze = Color("#3f7a4a")})


## Krug aus dem Profil, glasiert, mit Bändern und zwei Henkeln.
func _krug(b: M, at: Vector3, size: float, clay: Color, bands: Color, handles := true) -> void:
	var before := b.place
	b.place = before * Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), at)
	var form: Array[Vector2] = [Vector2(0, 0), Vector2(0.2, 0), Vector2(0.23, 0.03), Vector2(0.36, 0.22), Vector2(0.42, 0.42), Vector2(0.4, 0.58), Vector2(0.27, 0.76), Vector2(0.17, 0.86), Vector2(0.16, 0.93), Vector2(0.22, 1.0), Vector2(0.215, 1.02), Vector2(0.14, 0.96), Vector2(0.12, 0.8)]
	# Bauch fein unterteilt, damit das Muster scharf wird: je Zeile [Radius, Höhe, Farbe: 0 Ton, 1 Band, 2 Zacken, 3 innen]
	var rows: Array[Vector3] = []
	for i in form.size() - 1:
		var parts := 5 if i >= 3 and i <= 5 else 1
		for k in parts:
			var p := form[i].lerp(form[i + 1], float(k) / parts)
			var kind := 3 if i >= 10 else (2 if p.y > 0.4 and p.y < 0.6 else (1 if absf(p.y - 0.36) < 0.03 or absf(p.y - 0.65) < 0.025 else 0))
			rows.append(Vector3(p.x, p.y, kind))
	rows.append(Vector3(form[-1].x, form[-1].y, 3))
	b.grid(rows.size() - 1, 32, func(u: float, v: float) -> Vector3:
		var p := rows[roundi(v * (rows.size() - 1))]
		return Vector3(cos(TAU * u) * p.x, p.y, sin(TAU * u) * p.x), clay, 0, 0.5, func(u: float, v: float) -> Color:
			var p := rows[roundi(v * (rows.size() - 1))]
			match int(p.z):
				1: return bands.lightened(0.12)
				2: return bands if absf(fposmod(u * 8.0, 1.0) - 0.5) * 2.0 > (p.y - 0.4) / 0.2 else clay.lightened(0.28)
				3: return clay.darkened(0.55)
			return clay.darkened(0.12 * smoothstep(0.25, 0.0, p.y)))
	if handles:
		_paar(func(x: float) -> void: _rohr(b, [Vector3(x * 0.17, 0.9, 0), Vector3(x * 0.34, 0.92, 0), Vector3(x * 0.42, 0.76, 0), Vector3(x * 0.34, 0.63, 0)], [0.036, 0.034, 0.03, 0.036], clay.darkened(0.1), 4, 0.45, 8, 4))
	b.place = before


func m_stand_krug(b: M) -> void:
	_holz(b, Color("#80563a"))
	_dach(b, 1.4, Vector2(2.14, -1.24), Vector2(2.8, 1.03), 8, Color("#f3ead6"), Color("#2a8a9c"))
	_laterne(b, Vector3(-0.84, 2.06, -0.98), Color("#ffb84a"))
	_laterne(b, Vector3(0.84, 2.06, -0.98), Color("#8fe6ff"))
	_krug(b, Vector3(-1.05, 0.93, -0.5), 0.46, Color("#c06a3c"), Color("#2c6f9c"))
	_krug(b, Vector3(-0.56, 0.93, -0.55), 0.55, Color("#2c6f9c"), Color("#e6bd4c"))
	_krug(b, Vector3(0.36, 0.93, -0.58), 0.4, Color("#ece2cc"), Color("#b8322c"), false)
	_krug(b, Vector3(0.82, 0.93, -0.48), 0.6, Color("#b5452f"), Color("#f0dfae"))
	_krug(b, Vector3(1.18, 0.93, -0.6), 0.34, Color("#4a8f6c"), Color("#f0dfae"), false)
	_krug(b, Vector3(1.72, 0.0, -0.32), 1.02, Color("#c57a48"), Color("#2c7f9c"))
	_krug(b, Vector3(-1.02, 0.0, -1.06), 0.46, Color("#8d4a2c"), Color("#e6bd4c"))
	_haendler(b, -0.08, 0.4, {hemd = Color("#2f7c94"), hose = Color("#d9cba8"), haut = Color("#8d5834"), haar = Color("#1c1210"), bart = Color("#d8d2c8"), hut = "turban", band = Color("#e8dcc0"), winkt = -1.0})


func m_stand_stoff(b: M) -> void:
	_holz(b, Color("#74482c"))
	_dach(b, 1.4, Vector2(2.14, -1.24), Vector2(2.8, 1.03), 8, Color("#f0c548"), Color("#8c3a9a"))
	_laterne(b, Vector3(-0.84, 2.06, -0.98), Color("#ffb84a"))
	_laterne(b, Vector3(0.84, 2.06, -0.98), Color("#ffa0e0"))
	# Stoffballen: gewickelte Rollen mit losem Ende über die Tischkante
	var tones: Array[Color] = [Color("#c8322e"), Color("#2a5cb8"), Color("#d79a2c"), Color("#7a3aa4"), Color("#2c8a66"), Color("#d2618e")]
	for i in 6:
		var x := -1.0 + i * 0.4
		var c := tones[i]
		b.rod(Vector3(x, 1.03, -0.83), Vector3(x, 1.03, -0.18), 0.105, 0.105, c, STOFF, 0.05, 18)
		b.rod(Vector3(x, 1.03, -0.86), Vector3(x, 1.03, -0.14), 0.03, 0.03, Color("#d8b98a"), HOLZ, 0.0, 8)
		for r: float in [0.085, 0.062, 0.043]:
			_ring(b, Vector3(x, 1.03, -0.832), r, 0.005, Vector3.FORWARD, c.lightened(0.3), STOFF, 0.0, 14, Vector3.ONE)
		if i % 2 == 0:
			for side in 2:
				b.inside = side == 1
				b.grid(6, 6, func(u: float, v: float) -> Vector3:
					return Vector3(x + lerpf(-0.16, 0.16, u) * (1.0 + v * 0.08), lerpf(0.935, 0.5, v) , -0.905 - 0.018 * sin(u * 11.0 + i) * v - 0.004 * side), c, STOFF, 0.0,
						func(u: float, v: float) -> Color: return c.lightened(0.4) if absf(v - 0.86) < 0.05 or absf(v - 0.7) < 0.02 else c)
			b.inside = false
			for k in 9:
				var q := x - 0.17 + k * 0.0425
				_stock(b, Vector3(q, 0.5, -0.91), Vector3(q, 0.44, -0.912), 0.006, Color("#efe2c0"), STOFF)
	# Teppich an der Seite, mit Mustern und Fransen
	for side in 2:
		b.inside = side == 0
		b.grid(38, 28, func(u: float, v: float) -> Vector3:
			return Vector3(1.41 + 0.02 * sin(v * 5.0) + 0.008 * side, lerpf(0.42, 2.02, v), lerpf(-0.62, 0.62, u)), Color("#a82a2e"), STRICK, 0.0, func(u: float, v: float) -> Color:
				var p := Vector2(absf(u - 0.5) * 2.0, absf(v - 0.5) * 2.0)
				var edge := maxf(p.x, 0.12 + p.y * 0.88)
				if edge > 0.9: return Color("#e6c67c")
				if edge > 0.76: return Color("#243f7a") if int(u * 16.0 + v * 22.0) % 2 == 0 else Color("#e6c67c")
				var d := p.x * 0.9 + p.y
				if absf(d - 0.62) < 0.08: return Color("#e6c67c")
				return Color("#2c5a94") if d < 0.36 else (Color("#e6c67c") if d < 0.45 else Color("#a82a2e")))
	b.inside = false
	for k in 18:
		var z := -0.6 + k * 0.0706
		_stock(b, Vector3(1.415, 0.42, z), Vector3(1.425, 0.33, z), 0.008, Color("#efe2c0"), STOFF)
	b.rod(Vector3(1.415, 2.05, -0.72), Vector3(1.415, 2.05, 0.8), 0.022, 0.022, Color("#5a3a22"), HOLZ, 0.0, 8)
	_haendler(b, -0.02, 0.4, {hemd = Color("#a63a76"), hose = Color("#35304a"), haut = Color("#a86c42"), haar = Color("#1e1410"), frisur = "lang", hut = "turban", band = Color("#e0a63a"), nase = 0.95, dick = 1.02})


func m_kaesestand(b: M) -> void:
	var white := Color("#f2f0ea")
	var blue := Color("#2b57a4")
	var cheese := Color("#f0b52e")
	_holz(b, Color("#e9e6de"), 1.34, -0.7, 0.72)
	_dach(b, 1.4, Vector2(2.1, -1.06), Vector2(2.74, 0.84), 8, white, cheese)
	# Delfter Kacheln am Tresen
	for i in 5:
		for k in 2:
			var at := Vector3(-0.98 + i * 0.49, 0.25 + k * 0.38, -0.715)
			b.box(at, Vector3(0.44, 0.34, 0.03), white, 0, 0.7, Vector3.ZERO, 0.12)
			for r in 6:
				var a := TAU * r / 6.0 + 0.3 * k
				_perle(b, at + Vector3(cos(a) * 0.075, sin(a) * 0.075, -0.016), 0.034, blue.lightened(0.15 * (i % 2)), 0, 0.6, 3, 6, Vector3(1, 1, 0.2))
			_perle(b, at + Vector3(0, 0, -0.018), 0.032, Color("#e8b43a"), 0, 0.6, 3, 6, Vector3(1, 1, 0.25))
			for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				_perle(b, at + Vector3(q.x * 0.185, q.y * 0.135, -0.014), 0.024, blue, 0, 0.6, 3, 5, Vector3(1, 1, 0.2))
	# Käselaibe, einer angeschnitten, Löcher sichtbar
	for c: Array in [[Vector3(-0.98, 1.0, -0.42), 0.21, cheese], [Vector3(-0.98, 1.125, -0.42), 0.19, Color("#c9302c")], [Vector3(-0.48, 1.0, -0.4), 0.22, Color("#e6a024")], [Vector3(0.98, 1.0, -0.42), 0.21, cheese], [Vector3(0.98, 1.125, -0.42), 0.2, Color("#e6a024")], [Vector3(0.98, 1.24, -0.42), 0.17, Color("#c9302c")]]:
		b.lathe_at(c[0] - Vector3(0, 0.065, 0), [Vector2(0, 0), Vector2(c[1] - 0.03, 0), Vector2(c[1], 0.03), Vector2(c[1] + 0.006, 0.065), Vector2(c[1], 0.1), Vector2(c[1] - 0.03, 0.125), Vector2(0, 0.128)], 26, c[2], 5, 0.5)
	var cutout := Vector3(0.42, 0.935, -0.42)
	var start := 0.6
	var pale := Color("#f8dc7c")
	b.grid(4, 22, func(u: float, v: float) -> Vector3:
		var a := lerpf(start, start + TAU - 1.1, u)
		var r: float = [0.0, 0.225, 0.235, 0.225, 0.0][roundi(v * 4)]
		return cutout + Vector3(cos(a) * r, [0.0, 0.0, 0.08, 0.16, 0.16][roundi(v * 4)], sin(a) * r), cheese, 5, 0.4)
	for side in 2:
		var a := start if side == 0 else start + TAU - 1.1
		var d := Vector3(cos(a), 0, sin(a))
		b.inside = side == 1
		b.grid(2, 4, func(u: float, v: float) -> Vector3: return cutout + d * 0.23 * u + Vector3.UP * 0.16 * v, pale, 5, 0.3)
		for k in 5:
			var n := d.cross(Vector3.UP) * (-1.0 if side == 1 else 1.0)
			_perle(b, cutout + d * (0.04 + 0.042 * k) + Vector3.UP * (0.05 + 0.055 * (k * 2 % 3)) + n * 0.001, 0.017, pale.darkened(0.35), 5, 0.2, 3, 6, Vector3.ONE)
	b.inside = false
	b.box(cutout + Vector3(0.12, 0.035, -0.18), Vector3(0.2, 0.07, 0.1), pale, 5, 0.3, Vector3(0, 0.6, 0), 0.1)
	# Käseräder als Aushang, drehen sich leicht im Wind
	for i in 5:
		var x := -1.0 + i * 0.5
		b.move(6, Vector3(x, 2.0, -0.92), 1.7, 0.1, i * 1.3)
		_stock(b, Vector3(x, 2.08, -0.92), Vector3(x, 1.92, -0.92), 0.006, Color("#8a6a40"), STRICK)
		b.rod(Vector3(x, 1.82, -0.955), Vector3(x, 1.82, -0.885), 0.1, 0.1, [cheese, Color("#c9302c")][i % 2], 5, 0.5, 18)
	b.move(0)
	_haendler(b, 0.02, 0.36, {hemd = blue.lightened(0.1), hose = Color("#39424f"), haut = Color("#e6aa86"), haar = Color("#c98a3c"), bart = Color("#c98a3c"), hut = "weiss", band = white, schuerze = white, dick = 1.2, nase = 1.3})


## Plüschbär für die Losbude, hängt am Haken und pendelt.
func _pluesch(b: M, at: Vector3, s: float, c: Color, shift: float) -> void:
	var before := b.place
	var hook := before * (at + Vector3(0, 0.36 * s, 0))
	b.place = before * Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * s), at)
	var m := [6, hook, 2.1, 0.13, shift]
	var k := Koerper.new(FELL)
	k.grain = 0.0
	k.ball(Vector3(0, -0.12, 0), Vector3(0.15, 0.17, 0.12), c, 0.03)
	k.ball(Vector3(0, -0.12, -0.075), Vector3(0.09, 0.11, 0.06), c.lightened(0.45), 0.02)
	k.ball(Vector3(0, 0.13, 0), Vector3(0.145, 0.13, 0.125), c, 0.03)
	k.ball(Vector3(0, 0.095, -0.11), Vector3(0.062, 0.05, 0.045), c.lightened(0.45), 0.02)
	_paar(func(x: float) -> void:
		k.ball(Vector3(x * 0.11, 0.24, 0.0), Vector3(0.055, 0.055, 0.035), c, 0.02)
		k.limb([Vector3(x * 0.13, -0.02, -0.02), Vector3(x * 0.21, -0.11, -0.05)], [0.052, 0.055], c, 0.03, 2)
		k.limb([Vector3(x * 0.08, -0.25, -0.02), Vector3(x * 0.12, -0.33, -0.08)], [0.062, 0.066], c, 0.03, 2))
	_haut(b, k, m, 0.02, 520)
	_los(b, m)
	_paar(func(x: float) -> void: _perle(b, Vector3(x * 0.052, 0.155, -0.118), 0.018, Color("#16110f"), 0, 1.0, 4, 7))
	_perle(b, Vector3(0, 0.115, -0.155), 0.021, Color("#2a1714"), 0, 0.8, 4, 7, Vector3(1.2, 0.8, 0.8))
	_ring(b, Vector3(0, 0.02, 0), 0.105, 0.02, Vector3.UP, Color("#d8332e"), STOFF, 0.0, 14, Vector3.ONE)
	_stock(b, Vector3(0, 0.24, 0), Vector3(0, 0.36, 0), 0.008, Color("#e8e0d0"), STRICK)
	b.move(0)
	b.place = before


func m_losbude(b: M) -> void:
	var red := Color("#c02a30")
	var white := Color("#f4efe4")
	var blue := Color("#2347a8")
	var gold := Color("#e0ac38")
	for i in 8:   # Front aus gewölbten Feldern
		var x := -1.4 + i * 0.4
		b.box(Vector3(x, 0.5, -0.99), Vector3(0.392, 0.9, 0.09), blue if i % 2 == 0 else white, STOFF, 0.05, Vector3.ZERO, 0.25)
		if i % 2 == 0:
			for r in 5:
				var a := TAU * r / 5.0
				b.spike(Vector3(x, 0.52, -1.03), Vector3(x + sin(a) * 0.12, 0.52 + cos(a) * 0.12, -1.045), 0.03, gold, 0, 0.8, 4)
	for x: float in [-1.6, 1.6]:
		b.box(Vector3(x, 0.5, 0), Vector3(0.07, 0.96, 2.0), blue, STOFF, 0.05, Vector3.ZERO, 0.2)
		b.rod(Vector3(x * 0.97, 0, -1.0), Vector3(x * 0.97, 2.6, -1.0), 0.05, 0.05, white, 0, 0.6, 12)
		b.rod(Vector3(x * 0.97, 0, 1.0), Vector3(x * 0.97, 2.9, 1.0), 0.05, 0.05, white, 0, 0.6, 12)
		b.blob(Vector3(x * 0.97, 2.66, -1.0), Vector3.ONE * 0.075, gold, 0, 0.8, 0.0, 0, 0.6)
	b.box(Vector3(0, 0.05, 0), Vector3(3.3, 0.1, 2.1), gold.darkened(0.2), 0, 0.5, Vector3.ZERO, 0.2)
	b.box(Vector3(0, 1.0, -0.92), Vector3(3.4, 0.08, 0.5), gold, 0, 0.6, Vector3.ZERO, 0.35)
	b.box(Vector3(0, 1.72, 0.98), Vector3(3.1, 1.75, 0.06), Color("#33296a"), STOFF, 0.0, Vector3.ZERO, 0.08)
	for i in 14:
		_perle(b, Vector3(-1.4 + fposmod(i * 0.618, 1.0) * 2.8, 1.15 + fposmod(i * 0.37, 1.0) * 1.25, 0.945), 0.022, Color("#ffe6a0"), 0, -1.0, 3, 5)
	_dach(b, 1.68, Vector2(2.6, -1.34), Vector2(2.95, 1.22), 8, white, red)
	for i in 12:
		b.move(13, Vector3.ZERO, 4.0, 0.0, i * 2.1)
		_perle(b, Vector3(-1.54 + i * 0.28, 2.63, -1.35), 0.045, Color("#fff0a8"), 0, -1.0, 5, 8)
	b.move(0)
	# Preise: Bären in zwei Reihen, unten ein Ringwurfspiel
	var fur: Array[Color] = [Color("#e2862e"), Color("#4f9ae0"), Color("#9a5ad0"), Color("#ef7ab4"), Color("#59b264"), Color("#e8c43c")]
	for i in 4:
		_pluesch(b, Vector3(0.32 + (i % 2) * 0.72, 2.14 - (i / 2) * 0.76, 0.72), 0.95, fur[i], i * 1.4)
	_pluesch(b, Vector3(-1.2, 2.14, 0.72), 0.95, fur[4], 4.0)
	for i in 5:
		var at := Vector3(0.05 + i * 0.32, 1.04, -0.84 - 0.08 * (i % 2))
		b.lathe_at(at, [Vector2(0, 0), Vector2(0.045, 0), Vector2(0.05, 0.02), Vector2(0.05, 0.14), Vector2(0.02, 0.2), Vector2(0.018, 0.27), Vector2(0.024, 0.28), Vector2(0, 0.285)], 12, [Color("#2f8a54"), Color("#7a4a26"), Color("#2c6cb0")][i % 3], 0, 0.95)
		_ring(b, at + Vector3(0.005, 0.05 if i % 2 else 0.2, 0), 0.062, 0.012, Vector3(0.15, 1, 0.1), red if i % 2 else gold, 0, 0.6, 16, Vector3.ONE)
	b.lathe_at(Vector3(-1.18, 1.04, -0.88), [Vector2(0, 0), Vector2(0.13, 0), Vector2(0.16, 0.2), Vector2(0.15, 0.2), Vector2(0.12, 0.03)], 18, red, 0, 0.6)
	for i in 14:
		b.rod(Vector3(-1.18 + 0.09 * cos(i * 2.4), 1.2 + 0.012 * (i % 4), -0.88 + 0.09 * sin(i * 2.4)), Vector3(-1.18 + 0.12 * cos(i * 2.4 + 0.5), 1.25 + 0.012 * (i % 4), -0.88 + 0.12 * sin(i * 2.4 + 0.5)), 0.013, 0.013, [white, gold, Color("#ef7ab4"), Color("#4f9ae0")][i % 4], STOFF, 0.0, 6)
	_haendler(b, -0.52, 0.1, {hemd = red, hose = Color("#23345e"), haut = TEINT, haar = Color("#3a2114"), bart = Color("#3a2114"), hut = "kreissaege", band = red, winkt = -1.0, nase = 1.25})


func m_hexenkessel(b: M) -> void:
	var iron := Color("#3a3946")
	var brew := Color("#86f04a")
	# Kessel: dickwandig, mit Nieten, Henkelringen und überlaufendem Sud
	b.lathe_at(Vector3(0, 0.5, 0), [Vector2(0, 0), Vector2(0.5, 0.03), Vector2(0.92, 0.2), Vector2(1.16, 0.5), Vector2(1.2, 0.82), Vector2(1.1, 1.14), Vector2(1.02, 1.32), Vector2(1.08, 1.4), Vector2(1.24, 1.46), Vector2(1.27, 1.52), Vector2(1.22, 1.57), Vector2(1.06, 1.55), Vector2(1.0, 1.44), Vector2(1.0, 1.36)], 40, iron, BLECH, 0.35)
	for i in 18:
		var a := TAU * i / 18.0
		_perle(b, Vector3(cos(a) * 1.075, 1.73, sin(a) * 1.075), 0.04, iron.lightened(0.18), 0, 0.6, 4, 7)
	_paar(func(x: float) -> void:
		b.ring(Vector3(x * 1.2, 1.5, 0), 0.17, 0.035, Vector3(0.25 * x, 0, 1), iron.lightened(0.12), 0, 0.5, 18)
		_perle(b, Vector3(x * 1.13, 1.66, 0), 0.08, iron.lightened(0.1), 0, 0.5, 5, 9))
	for i in 3:
		var a := TAU * i / 3.0 + 0.5
		b.rod(Vector3(cos(a) * 0.74, 0.72, sin(a) * 0.74), Vector3(cos(a) * 0.94, 0.0, sin(a) * 0.94), 0.1, 0.07, iron, BLECH, 0.3, 10)
	b.grid(5, 30, func(u: float, v: float) -> Vector3:
		var a := TAU * u
		return Vector3(-cos(a) * 1.02 * v, 1.9 + 0.035 * sin(a * 5.0 + v * 8.0) * v + 0.04 * (1.0 - v), sin(a) * 1.02 * v), brew, 0, -1.0, func(u: float, v: float) -> Color: return brew.lerp(Color("#2f9a3c"), 0.5 + 0.5 * sin(u * TAU * 3.0 + v * 11.0)))
	for i in 6:   # Rinnsale über den Rand
		var a := i * 1.13 + 0.4
		var d := Vector3(cos(a), 0, sin(a))
		_rohr(b, [d * 0.98 + Vector3.UP * 1.92, d * 1.18 + Vector3.UP * 2.09, d * 1.29 + Vector3.UP * 2.0, d * 1.1 + Vector3.UP * 1.72, d * (1.19 - 0.02 * i) + Vector3.UP * (1.55 - 0.09 * i)], [0.06, 0.055, 0.05, 0.04, 0.055], brew.darkened(0.1), 0, -1.0, 7, 3)
	for i in 9:   # Blasen auf dem Sud, steigen auf und ab
		var a := i * 2.4
		b.move(7, Vector3.ZERO, 1.6 + 0.3 * (i % 3), 0.07, i * 1.7)
		b.blob(Vector3(cos(a) * 0.26 * sqrt(i), 1.95, sin(a) * 0.26 * sqrt(i)), Vector3.ONE * (0.09 + 0.05 * (i % 3)), brew.lightened(0.25), 0, -1.0, 0.0, 0, 0.7)
	b.move(0)
	# Feuerstelle: Scheite, Glut, Flammen
	for i in 7:
		var a := TAU * i / 7.0 + 0.2
		b.rod(Vector3(cos(a) * 0.86, 0.09, sin(a) * 0.86), Vector3(-cos(a) * 0.12, 0.26, -sin(a) * 0.12), 0.085, 0.07, Color("#4c3222"), HOLZ, 0.0, 9, 0.08)
		b.spike(Vector3(cos(a + 0.4) * 0.34, 0.12, sin(a + 0.4) * 0.34), Vector3(cos(a + 0.4) * 0.3, 0.5 + 0.1 * (i % 3), sin(a + 0.4) * 0.3), 0.12, Color("#ff7a1e") if i % 2 else Color("#ffc23a"), 0, -1.0, 7)
	for i in 10:
		var a := i * 2.4
		b.blob(Vector3(cos(a) * 0.17 * sqrt(i), 0.05, sin(a) * 0.17 * sqrt(i)), Vector3(0.11, 0.07, 0.1), Color("#ff5a1a") if i % 3 == 0 else Color("#2c2426"), 1, -1.0 if i % 3 == 0 else 0.0, 0.3, i, 0.4)
	for i in 9:
		var a := TAU * i / 9.0
		b.blob(Vector3(cos(a) * 1.12, 0.06, sin(a) * 1.12), Vector3(0.2, 0.13, 0.17), Color("#6a6a74"), FELS, 0.0, 0.3, i, 0.6)
	_hexe(b)


func _hexe(b: M) -> void:
	var before := b.place
	var robe := Color("#4a2c72")
	var skin := Color("#86b85c")
	b.place = before * Transform3D(Basis(Vector3.UP, 1.95).scaled(Vector3.ONE * 1.3), Vector3(1.86, 0, 0.42))
	var k := Koerper.new(STOFF)
	k.grain = 0.0
	k.limb([Vector3(0, 0.04, 0.04), Vector3(0, 0.5, 0.05), Vector3(0, 0.92, 0.0)], [0.33, 0.24, 0.155], robe, 0.05)
	k.ball(Vector3(0, 1.08, -0.03), Vector3(0.17, 0.17, 0.13), robe, 0.06)
	k.limb([Vector3(0, 1.2, -0.05), Vector3(0, 1.28, -0.08)], [0.1, 0.07], robe, 0.05, 2)
	k.relief = func(p: Vector3, _n: Vector3) -> float: return 0.016 * sin(atan2(p.x, p.z) * 11.0) * smoothstep(0.9, 0.2, p.y) - maxf(0.0, -p.y)
	k.tint = func(p: Vector3, _n: Vector3, c: Color) -> Color: return c.darkened(0.45) if p.y < 0.09 else c
	k.into(b, 0.021, 1500)
	_ring(b, Vector3(0, 0.88, 0.0), 0.165, 0.022, Vector3(0, 1, 0.08), Color("#c9962e"), LEDER, 0.3, 20, Vector3.ONE)
	# Beide Hände am langen Kochlöffel, der im Sud rührt
	var stir := [12, before * Vector3(0.75, 2.1, 0.2), 1.6, 0.1, 0.0]
	for i in 2:
		var x := i * 2.0 - 1.0
		_arm(b, Vector3(x * 0.16, 1.2, -0.05), Vector3(x * 0.25, 1.12, -0.24), Vector3(x * 0.05, 1.27 + x * 0.05, -0.43), {jacke = robe, haut = skin, buendchen = Color("#c9962e"), dir = Vector3(-x * 0.7, 0.1, -0.7), innen = Vector3(-x, 0, -0.6), daumen = Vector3.UP, griff = 1.0, hand = 1.15})
	b.rod(Vector3(0.0, 1.4, -0.42), Vector3(0.02, 1.62, -0.36), 0.02, 0.026, Color("#7a5230"), HOLZ, 0.0, 8)
	b.rod(Vector3(0.0, 1.42, -0.42), Vector3(-0.02, 1.3, -0.95), 0.022, 0.024, Color("#7a5230"), HOLZ, 0.0, 8)
	_kopf(b, Vector3(0, 1.45, -0.11), 1.12, {haut = skin, lippe = Color("#5c2f52"), iris = Color("#d8b020"), haar = Color("#c8662a"), braue = Color("#8a4420"), frisur = "lang", nase = 2.1, offen = 1.0, ohr = 1.3, turn = Vector3(-0.12, 0, 0)})
	_perle(b, Vector3(0.012, 1.43, -0.3), 0.012, Color("#5a8238"), 1, 0.0, 3, 6)
	for i in 10:   # strähniges Haar unter dem Hut
		var a := lerpf(0.5, TAU - 0.5, i / 9.0) + PI
		var d := Vector3(sin(a), 0, cos(a))
		d.z = -d.z
		_rohr(b, [Vector3(0, 1.5, -0.09) + d * 0.13, Vector3(0, 1.36, -0.08) + d * 0.18, Vector3(0, 1.16 - 0.04 * (i % 3), -0.06) + d * 0.2], [0.026, 0.024, 0.006], Color("#c8662a").darkened(0.12 * (i % 2)), FELL, 0.1, 6, 3)
	# Hut mit breiter Krempe und geknickter Spitze
	var here := b.place
	b.place = here * Transform3D(Basis.from_euler(Vector3(0.1, 0, 0.06)), Vector3(0, 1.54, -0.09))
	for side in 2:
		b.inside = side == 1
		b.lathe([Vector2(0.14, 0.01 - 0.008 * side), Vector2(0.22, 0.0 - 0.008 * side), Vector2(0.35, 0.03 - 0.008 * side)] if side else [Vector2(0.35, 0.03), Vector2(0.22, 0.012), Vector2(0.14, 0.02)], 26, Color("#2f1d4c"), STOFF, 0.0, 0.07)
	b.inside = false
	_rohr(b, [Vector3(0, 0.0, 0), Vector3(0, 0.12, 0.0), Vector3(0.01, 0.28, 0.02), Vector3(0.03, 0.42, 0.07), Vector3(0.05, 0.47, 0.17), Vector3(0.06, 0.42, 0.25)], [0.147, 0.132, 0.088, 0.055, 0.032, 0.006], Color("#2f1d4c"), STOFF, 0.0, 20, 4)
	_ring(b, Vector3(0, 0.045, 0), 0.146, 0.024, Vector3.UP, Color("#c9962e"), LEDER, 0.3, 24, Vector3.ONE)
	_kasten(b, Vector3(0, 0.045, -0.166), Vector3(0.075, 0.075, 0.024), Color("#f0c850"), 0, 0.9, 0.4, 6, 12)
	b.place = before
