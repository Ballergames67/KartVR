extends "res://tools/wesen_modelle.gd"
## Banden, die von Nahem zu einfach waren. Weißes färbt die Strecke je Teil ein (Props.BARRIER_COLORS).


func _init() -> void:
	fern = {barrier_tire = 0, barrier_snow = 0, barrier_zirkus = 0, barrier_seil = 0, barrier_kette = 0}


## Reifen, liegt flach um die y-Achse: glatter Körper, darauf Laufflächenblöcke, oben und unten versetzt.
func _reifen(b: M, at: Vector3, c: Color, turn: float) -> void:
	var form: Array[Vector2] = [Vector2(0.25, 0.09), Vector2(0.33, 0.16), Vector2(0.43, 0.158), Vector2(0.468, 0.12), Vector2(0.468, -0.12), Vector2(0.43, -0.158), Vector2(0.33, -0.16)]
	b.inside = true
	b.grid(form.size() - 1, 22, func(u: float, v: float) -> Vector3:
		var p := form[roundi(v * (form.size() - 1))]
		var a := TAU * u + turn
		return at + Vector3(cos(a) * p.x, p.y, sin(a) * p.x), c, 0, 0.12, func(_u: float, v: float) -> Color:
			var row := roundi(v * (form.size() - 1))
			return c.darkened(0.55) if row == 0 or row == 3 or row == 4 else (c.lightened(0.07) if row == 1 or row == 6 else c))
	b.inside = false
	var count := 15
	for row in 2:
		for i in count:
			var a := TAU * (i + 0.5 * row) / count + turn
			var out := Vector3(cos(a), 0, sin(a))
			var side := Vector3(-sin(a), 0, cos(a))
			var y := 0.066 - 0.132 * row
			var spots: Array[Vector3] = []
			for r: float in [0.452, 0.497]:
				for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
					var small := 1.0 if r < 0.47 else 0.86
					# Schräge Blöcke, außen fallen sie zur Flanke ab
					var shoulder := -0.02 if r > 0.47 and (q.y > 0.0) == (row == 0) else 0.0
					spots.append(at + out * (r + shoulder) + side * (q.x * 0.082 * small + q.y * 0.018 * (1 if row else -1)) + Vector3.UP * (y + q.y * 0.057 * small))
			for f: Array in [[4, 5, 6, 7], [1, 2, 6, 5], [3, 0, 4, 7], [2, 3, 7, 6] if row == 0 else [0, 1, 5, 4]]:
				var n := (spots[f[1]] - spots[f[0]]).cross(spots[f[2]] - spots[f[0]]).normalized()
				var mid: Vector3 = (spots[f[0]] + spots[f[2]]) * 0.5 - (at + out * 0.46 + Vector3.UP * y)
				if n.dot(mid) < 0.0:
					n = -n
				var start := b.points.size()
				for k in 4:
					b._add(spots[f[k]], n, M.shade(c.lightened(0.05) if f[0] == 4 else c.darkened(0.25), 0.12), 0)
				b.corners.append_array(PackedInt32Array([start, start + 1, start + 2, start, start + 2, start + 3]))


func m_barrier_tire(b: M) -> void:
	for i in 3:
		for z: float in [-0.5, 0.5]:
			_reifen(b, Vector3(0.012 * sin(i * 5.0 + z * 3.0), 0.165 + i * 0.328, z), Color("#f1efea") if i == 1 else Color("#29282c"), i * 1.3 + z)


func m_barrier_snow(b: M) -> void:
	var snow := Color("#f2f6fc")
	var rough := FastNoiseLite.new()
	rough.frequency = 2.6
	rough.seed = 5
	var k := Koerper.new(5)
	k.grain = 0.0
	var way := []
	var thick := []
	for i in 9:
		way.append(Vector3(0.04 * sin(i * 2.1), 0.12 + 0.05 * sin(i * 1.7), -1.6 + i * 0.4))
		thick.append(0.36 + 0.045 * sin(i * 2.6 + 0.5))
	k.limb(way, thick, snow, 0.1, 3)
	for i in 6:
		k.ball(Vector3(0.22 * (1 if i % 2 else -1), 0.02, -1.4 + i * 0.56), Vector3(0.24, 0.2 + 0.05 * (i % 3), 0.3), snow, 0.1)
	k.relief = func(p: Vector3, _n: Vector3) -> float: return 0.05 * rough.get_noise_3dv(p)
	k.tint = func(p: Vector3, n: Vector3, c: Color) -> Color: return c.lerp(Color("#a9c4e6"), 0.55 * smoothstep(0.35, -0.5, n.y) + 0.35 * clampf(-rough.get_noise_3dv(p) * 1.5, 0.0, 1.0))
	k.into(b, 0.045, 1100)
	# Schneestange
	for i in 5:
		b.rod(Vector3(0.02, 0.4 + i * 0.2, 0.0), Vector3(0.022, 0.6 + i * 0.2, 0.0), 0.04, 0.04, Color("#c8242e") if i % 2 == 0 else Color("#f3f3f3"), 2, 0.3, 9)
	b.blob(Vector3(0.022, 1.4, 0), Vector3(0.055, 0.05, 0.055), Color("#ffcf4a"), 0, -1.0, 0.0, 0, 0.4)
	b.blob(Vector3(0.022, 1.445, 0), Vector3(0.05, 0.022, 0.05), snow, 5, 0.0, 0.1, 1, 0.4)


func m_barrier_zirkus(b: M) -> void:
	var red := Color("#b3202c")
	var white := Color("#f3eee2")
	var gold := Color("#dda83a")
	# Gewölbte Polster in Rot und Weiß mit goldenen Knöpfen
	for i in 6:
		var z := -1.25 + i * 0.5
		b.box(Vector3(0, 0.42, z), Vector3(0.36, 0.7, 0.492), red if i % 2 == 0 else white, 13, 0.0, Vector3.ZERO, 0.28)
	for s: float in [-1.0, 1.0]:
		b.box(Vector3(s * 0.02, 0.05, 0), Vector3(0.42, 0.1, 3.0), gold.darkened(0.12), 0, 0.6, Vector3.ZERO, 0.25)
		for i in 3:
			var z := -1.25 + i * 1.0
			for r in 5:   # Stern
				var a := TAU * r / 5.0
				b.spike(Vector3(s * 0.18, 0.44, z), Vector3(s * 0.186, 0.44 + cos(a) * 0.15, z + sin(a) * 0.15), 0.04, gold, 0, 0.8, 4)
			b.blob(Vector3(s * 0.185, 0.44, z + 0.5), Vector3(0.02, 0.035, 0.035), gold, 0, 0.8, 0.0, 0, 0.35)
	b.rod(Vector3(0, 0.82, -1.5), Vector3(0, 0.82, 1.5), 0.075, 0.075, gold, 0, 0.75, 10)
	for i in 6:
		var z := -1.25 + i * 0.5
		b.move(13, Vector3.ZERO, 4.0, 0.0, i * 2.1)
		b.blob(Vector3(0, 0.925, z), Vector3.ONE * 0.05, [Color("#ffe08a"), Color("#ff8ad0"), Color("#8af0ff")][i % 3], 0, -1.0, 0.0, 0, 0.45)
		b.move(0)
		b.rod(Vector3(0, 0.87, z), Vector3(0, 0.9, z), 0.045, 0.035, gold.darkened(0.3), 0, 0.5, 7)


func m_barrier_seil(b: M) -> void:
	var wood := Color("#6d4a30")
	var flags: Array[Color] = [Color("#2f6fd0"), Color("#f4f1ea"), Color("#cf2f36"), Color("#2f9a4e"), Color("#efc030")]
	for z: float in [-1.0, 1.0]:
		b.rod(Vector3(0, -0.07, z), Vector3(0.012, 1.08, z), 0.09, 0.072, wood, 2, 0.0, 9, 0.05)
		b.ring(Vector3(0.01, 0.92, z), 0.085, 0.022, Vector3.UP, Color("#c0a272"), 13, 0.0, 10)
		b.ring(Vector3(0.01, 0.88, z), 0.085, 0.022, Vector3(0.1, 1, 0), Color("#c0a272"), 13, 0.0, 10)
		b.blob(Vector3(0.012, 1.09, z), Vector3(0.09, 0.04, 0.09), wood.darkened(0.2), 2, 0.0, 0.1, 1, 0.4)
		b.blob(Vector3(0.02, -0.02, z), Vector3(0.17, 0.09, 0.17), Color("#76787e"), 1, 0.0, 0.25, int(z) + 3, 0.45)
	for rope: Array in [[0.92, 0.13, Color("#b3262e")], [0.5, 0.1, Color("#d9d2c4")]]:
		var last := Vector3.ZERO
		for i in 13:
			var z := -2.0 + i / 3.0
			var sag: float = rope[1] * (1.0 - pow(absf(fposmod(z, 2.0) - 1.0), 2.0)) if absf(z) < 1.0 else rope[1] * (1.0 - pow(2.0 - absf(z), 0.0)) + rope[1] * 0.5 * (absf(z) - 1.0)
			if absf(z) < 1.0:
				sag = rope[1] * (1.0 - z * z)
			var p := Vector3(0.0, rope[0] - sag, z)
			if i > 0:
				b.rod(last, p, 0.02, 0.02, rope[2], 13, 0.0, 6)
			last = p
	# Gebetsfahnen mit Fransen, flattern an der oberen Leine
	for i in 5:
		var z := -0.72 + i * 0.36
		var top := 0.92 - 0.13 * (1.0 - z * z) - 0.015
		b.move(6, Vector3(0, top, z), 2.6, 0.32, i * 1.1)
		for side in 2:
			b.inside = side == 1
			b.grid(4, 4, func(u: float, v: float) -> Vector3: return Vector3(0.018 * sin(v * 5.0 + i) * v, top - v * 0.24 - 0.018 * (roundi(u * 4) % 2) * floorf(v), z + lerpf(-0.13, 0.13, u)), flags[i], 13, 0.0,
				func(u: float, v: float) -> Color: return flags[i].darkened(0.28) if absf(u - 0.5) < 0.2 and absf(v - 0.5) < 0.2 else flags[i])
		b.inside = false
		b.move(0)


func m_barrier_kette(b: M) -> void:
	var lime := Color("#ece7da")
	b.lathe([Vector2(0.27, 0.0), Vector2(0.27, 0.06), Vector2(0.235, 0.1), Vector2(0.2, 0.42), Vector2(0.176, 0.66), Vector2(0.2, 0.7), Vector2(0.2, 0.76), Vector2(0.17, 0.79), Vector2(0.2, 0.86), Vector2(0.185, 0.94), Vector2(0.1, 0.995), Vector2(0.0, 1.0)], 16, lime, 5, 0.05, 0.03,
		func(_u: float, v: float) -> Color: return Color("#b8272f") if v > 0.4 and v < 0.56 else lime.darkened(0.25 * smoothstep(0.12, 0.0, v)))
	b.ring(Vector3(0, 0.73, 0), 0.2, 0.024, Vector3.UP, Color("#4b4f57"), 12, 0.4, 14)
	for s: float in [-1.0, 1.0]:
		b.ring(Vector3(0, 0.71, s * 0.235), 0.045, 0.015, Vector3.RIGHT, Color("#4b4f57"), 12, 0.4, 8)
		b.chain(Vector3(0, 0.7, s * 0.26), Vector3(0, 0.49, s * 0.72), 0.062, Color("#565b64"))
		b.chain(Vector3(0, 0.49, s * 0.72), Vector3(0, 0.42, s * 1.2), 0.062, Color("#565b64"))
		b.chain(Vector3(0, 0.42, s * 1.2), Vector3(0, 0.42, s * 1.5), 0.062, Color("#565b64"))
	b.blob(Vector3(0.12, 0.03, 0.16), Vector3(0.13, 0.05, 0.1), Color("#6e9440"), 11, 0.0, 0.3, 2, 0.4)
	b.blob(Vector3(-0.17, 0.03, -0.1), Vector3(0.1, 0.05, 0.13), Color("#6e9440"), 11, 0.0, 0.3, 3, 0.4)
