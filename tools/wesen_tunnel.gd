extends "res://tools/wesen_modelle.gd"
## Rippe des Basarzelts mit gemusterten Teppichen, ersetzt die schlichte aus tools/tunnel_modelle.gd.


func _init() -> void:
	fern = {rippe_basar = 900}


func _at(t: float, out := 0.0, z := 0.0) -> Vector3:
	var p := Tunnels.outline("zelt", t) + Tunnels.outward("zelt", t) * out
	return Vector3(p.x, p.y, z)


func m_rippe_basar(b: M) -> void:
	var wood := Color("#7a5230")
	var iron := Color("#8a6a34")
	# Stangen folgen dem Dach, an den Stößen mit Seil umwickelt
	var last := _at(0.0, 0.05)
	for i in range(1, 17):
		var next := _at(i / 16.0, 0.05)
		b.rod(last, next, 0.17, 0.17, wood.lightened(0.05 * sin(i * 2.7)), 2, 0.05, 7)
		if i % 4 == 0 and i < 16:
			b.rod(next + (last - next).normalized() * 0.14, next - (last - next).normalized() * 0.14, 0.215, 0.215, Color("#c3a470"), 13, 0.0, 10)
		last = next
	# Laternen aus Messing und buntem Glas
	for i in 5:
		var p := _at(0.3 + i * 0.1, -0.1, sin(i * 4.0))
		var tone: Color = [Color("#ffb040"), Color("#40d0d8"), Color("#ff6a5a"), Color("#b070ff")][i % 4]
		b.move(6, p, 1.3, 0.1, p.x)
		b.rod(p, p + Vector3.DOWN * 0.85, 0.03, 0.03, iron, 0, 0.6, 5)
		var q := p + Vector3.DOWN * 1.33
		b.blob(q, Vector3(0.27, 0.38, 0.27), tone, 0, -1.0, 0.0, 0, 0.45)
		b.lathe_at(q + Vector3.UP * 0.32, [Vector2(0.4, 0), Vector2(0.36, 0.06), Vector2(0.15, 0.24), Vector2(0.17, 0.3), Vector2(0.05, 0.42), Vector2(0, 0.5)], 12, iron, 0, 0.7)
		b.lathe_at(q - Vector3.UP * 0.52, [Vector2(0.0, -0.18), Vector2(0.05, -0.08), Vector2(0.3, 0.02), Vector2(0.33, 0.14)], 12, iron, 0, 0.7)
		for k in 5:
			var a := TAU * k / 5.0
			var d := Vector3(cos(a), 0, sin(a))
			b.rod(q + d * 0.3 - Vector3.UP * 0.38, q + d * 0.32, 0.02, 0.02, iron, 0, 0.6, 4)
			b.rod(q + d * 0.32, q + d * 0.34 + Vector3.UP * 0.34, 0.02, 0.02, iron, 0, 0.6, 4)
	b.move(0)
	_teppich(b, 0.08, Color("#9c2a2c"), Color("#234a86"), Color("#e2bd66"))
	_teppich(b, 0.92, Color("#1f5f66"), Color("#a83a2a"), Color("#ecd08a"))


## Teppich an der Wand: Kante, Zackenborte, Raute in der Mitte, unten Fransen.
func _teppich(b: M, t: float, ground: Color, second: Color, gold: Color) -> void:
	var foot := _at(t, -0.34)
	var side := signf(foot.x)
	b.move(6, foot + Vector3.UP * 2.9, 0.8, 0.02)
	b.rod(foot + Vector3(0, 2.95, -1.55), foot + Vector3(0, 2.95, 1.55), 0.05, 0.05, Color("#5a3a22"), 2, 0.0, 9)
	for z: float in [-1.55, 1.55]:
		b.blob(foot + Vector3(0, 2.95, z), Vector3.ONE * 0.09, gold, 0, 0.7, 0.0, 0, 0.5)
	var rows := 44
	var cols := 34
	b.inside = side < 0.0
	b.grid(rows, cols, func(u: float, v: float) -> Vector3:
		return foot + Vector3(-side * 0.05 * sin(u * 9.0) * v, lerpf(2.95, -0.45, v), lerpf(-1.3, 1.3, u)), ground, 13, 0.0, func(u: float, v: float) -> Color:
			var x := absf(roundf(u * cols) - cols / 2.0)      # Maschen von der Mitte
			var y := absf(roundf(v * rows) - rows / 2.0)
			var edge := minf(cols / 2.0 - x, rows / 2.0 - y)
			if edge < 1.5: return gold
			if edge < 4.5: return second if int(x + y) % 4 < 2 else gold
			if edge < 5.5: return gold
			var d := x + y * 0.75
			if d < 3.0: return gold
			if d < 7.0: return second
			if d < 8.2: return gold
			if d < 11.0: return ground.lightened(0.14)
			if d < 12.0: return gold
			# Kleine Rauten in den Ecken
			var c := absf(x - 8.0) + absf(y - 12.5) * 0.8
			return gold if c < 1.2 else (second if c < 3.4 else ground))
	b.inside = false
	for i in 17:
		var z := -1.27 + i * 0.1588
		b.rod(foot + Vector3(-side * 0.05 * sin((z + 1.3) / 2.6 * 9.0), -0.44, z), foot + Vector3(-side * 0.05 * sin((z + 1.3) / 2.6 * 9.0) - side * 0.02, -0.68, z), 0.03, 0.014, Color("#efe2c0"), 13, 0.0, 3)
	b.move(0)
