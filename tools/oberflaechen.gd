extends SceneTree
## Rechnet die 16 Oberflächen für shaders/flaechen.png: godot --headless --path . --xr-mode off -s tools/oberflaechen.gd
## Je Feld 512 x 512, nahtlos kachelbar. Rot/Grün = Neigung, Blau = Helligkeit (Fugen dunkel), Alpha = Rauheit.
## Reihenfolge: 0 Lack und Metall, 1 Fels, 2 Holz und Rinde, 3 Laub, 4 Sand und Erde, 5 Schnee und Putz, 6 Leder und Fell, 7 Asphalt,
## 8 Gras, 9 Laubteppich, 10 Pflastersteine, 11 Moos, 12 Metallplatten, 13 Stoff, 14 rissiger Boden, 15 Kristall und Eis.

const N := 512
var _noises: Dictionary = {}


func _initialize() -> void:
	var sheet := Image.create(N * 4, N * 4, false, Image.FORMAT_RGBA8)
	var tiles: Array[Image] = []
	tiles.resize(16)
	var job := WorkerThreadPool.add_group_task(func(layer: int) -> void: tiles[layer] = _tile(layer), 16)
	WorkerThreadPool.wait_for_group_task_completion(job)
	for layer in 16:
		sheet.blit_rect(tiles[layer], Rect2i(0, 0, N, N), Vector2i(layer % 4 * N, layer / 4 * N))
	sheet.save_png("res://shaders/flaechen.png")
	print("fertig")
	quit()


## Nahtloses Rauschen 0 bis 1 als Feld.
func _noise(seed_: int, frequency: float, kind := "fbm", octaves := 5) -> PackedFloat32Array:
	if kind in ["zelle", "rand", "wert", "hang"]:
		return _cells(seed_, maxi(2, roundi(N * frequency)), kind)
	var n := FastNoiseLite.new()
	n.seed = seed_
	n.frequency = frequency
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.fractal_octaves = octaves
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	match kind:
		"grat":
			n.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	var data := n.get_seamless_image(N, N, false, false, 0.15, true).get_data()
	var out := PackedFloat32Array()
	out.resize(N * N)
	for i in N * N:
		out[i] = data[i] / 255.0
	return out


## Kachelbare Zellen: Abstand zum Kern, zum Rand, Zufallszahl oder schräge Fläche je Zelle.
func _cells(seed_: int, count: int, kind: String) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var at := PackedVector2Array()
	var own := PackedFloat32Array()
	for i in count * count:
		at.append(Vector2(rng.randf_range(0.08, 0.92), rng.randf_range(0.08, 0.92)))
		own.append(rng.randf())
	var out := PackedFloat32Array()
	out.resize(N * N)
	var scale := float(count) / N
	for y in N:
		for x in N:
			var p := Vector2(x, y) * scale
			var c := Vector2i(p)
			var first := 9.0
			var second := 9.0
			var best := 0
			var to := Vector2.ZERO
			for j in range(-1, 2):
				for i in range(-1, 2):
					var k := posmod(c.y + j, count) * count + posmod(c.x + i, count)
					var d := p - Vector2(c.x + i, c.y + j) - at[k]
					var far := d.length()
					if far < first:
						second = first
						first = far
						best = k
						to = d
					elif far < second:
						second = far
			match kind:
				"zelle": out[y * N + x] = minf(first / 0.9, 1.0)
				"rand": out[y * N + x] = minf(second - first, 1.0)
				"wert": out[y * N + x] = own[best]
				"hang": out[y * N + x] = to.dot(Vector2.from_angle(own[best] * 40.0)) * (0.3 + own[best])
	return out


## Rauschen, das in v langgezogen ist: Maserung.
func _stretch(field: PackedFloat32Array, by: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(N * N)
	for y in N:
		# Zwei Ausschnitte wandern gegenläufig und blenden ineinander, am Rand passen sie genau.
		var t := float(y) / N
		var ya := t * N / by
		var yb := ya - float(N) / by + N
		var w := smoothstep(0.0, 1.0, clampf((t - 0.6) / 0.4, 0.0, 1.0))
		for x in N:
			var a := lerpf(field[int(ya) * N + x], field[(int(ya) + 1) % N * N + x], fposmod(ya, 1.0))
			if w > 0.0:
				var b := lerpf(field[int(yb) % N * N + x], field[(int(yb) + 1) % N * N + x], fposmod(yb, 1.0))
				a = lerpf(a, b, w)
			out[y * N + x] = a
	return out


## Legt viele kleine Formen übereinander, das Höhere gewinnt. shape(u, v) liefert die Höhe oder -1.
## u läuft von -1 bis 1 quer, v von 0 bis 1 längs.
func _strew(count: int, seed_: int, wide: Vector2, long: Vector2, spread: float, shape: Callable, h: PackedFloat32Array, id: PackedFloat32Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	for k in count:
		var root := Vector2(rng.randf() * N, rng.randf() * N)
		var angle := rng.randf_range(-spread, spread)
		var along := Vector2(sin(angle), -cos(angle))
		var across := Vector2(-along.y, along.x)
		var w := rng.randf_range(wide.x, wide.y)
		var l := rng.randf_range(long.x, long.y)
		var bend := rng.randf_range(-0.35, 0.35) * l
		var base := rng.randf() * 0.35
		var own := rng.randf()
		var reach := int(l + w + absf(bend)) + 1
		for y in range(-reach, reach + 1):
			for x in range(-reach, reach + 1):
				var q := Vector2(x, y)
				var v := q.dot(along) / l
				if v < 0.0 or v > 1.0:
					continue
				var u := (q.dot(across) - bend * v * v) / w
				if absf(u) > 1.0:
					continue
				var high: float = shape.call(u, v)
				if high < 0.0:
					continue
				var i := posmod(int(root.y) + y, N) * N + posmod(int(root.x) + x, N)
				if base + high > h[i]:
					h[i] = base + high
					id[i] = own


func _tile(layer: int) -> Image:
	var h := PackedFloat32Array()   # Höhe
	var tone := PackedFloat32Array()
	var rough := PackedFloat32Array()
	h.resize(N * N)
	tone.resize(N * N)
	rough.resize(N * N)
	var strength := 3.0
	match layer:
		0:
			var a := _noise(1, 0.006)
			var scratch := _stretch(_noise(2, 0.09, "grat", 2), 14)
			var fine := _noise(3, 0.12)
			strength = 0.8
			for i in N * N:
				var line := smoothstep(0.86, 0.97, scratch[i])
				h[i] = a[i] * 0.3 - line * 0.25 + fine[i] * 0.12
				tone[i] = 0.93 + (a[i] - 0.5) * 0.18 - line * 0.1
				rough[i] = 0.3 + a[i] * 0.3 + line * 0.2
		1:
			var big := _noise(11, 0.008, "grat", 6)
			var crack := _noise(12, 0.018, "rand")
			var fine := _noise(13, 0.05)
			strength = 7.0
			for i in N * N:
				var gap := 1.0 - smoothstep(0.0, 0.16, crack[i])
				h[i] = big[i] * 0.75 + fine[i] * 0.35 - gap * 0.3
				tone[i] = clampf(0.62 + big[i] * 0.42 + (fine[i] - 0.5) * 0.35 - gap * 0.32, 0.0, 1.0)
				rough[i] = 0.75 + fine[i] * 0.25
		2:
			var bark := _stretch(_noise(21, 0.035, "grat", 4), 7)
			var ring := _stretch(_noise(22, 0.012), 4)
			strength = 5.5
			for i in N * N:
				var groove := smoothstep(0.55, 0.95, bark[i])
				h[i] = 0.7 - groove * 0.65 + ring[i] * 0.25
				tone[i] = clampf(1.02 - groove * 0.5 + (ring[i] - 0.5) * 0.35, 0.0, 1.0)
				rough[i] = 0.7 + groove * 0.3
		3:
			var leaf := _noise(31, 0.03, "zelle")
			var each := _noise(31, 0.03, "wert")
			var small := _noise(33, 0.055, "zelle")
			var big := _noise(34, 0.01)
			strength = 6.0
			for i in N * N:
				var one := 1.0 - smoothstep(0.05, 0.75, leaf[i])
				h[i] = one * 0.7 + each[i] * 0.5 + (1.0 - small[i]) * 0.35
				tone[i] = clampf(0.42 + one * 0.42 + (each[i] - 0.5) * 0.35 + (big[i] - 0.5) * 0.4 + (0.5 - small[i]) * 0.15, 0.0, 1.0)
				rough[i] = 0.55 + leaf[i] * 0.35
		4:
			var dune := _noise(41, 0.009)
			var grain := _noise(42, 0.16, "fbm", 3)
			var stone := _noise(43, 0.045, "zelle")
			var which := _noise(43, 0.045, "wert")
			strength = 4.5
			for i in N * N:
				var pebble := (1.0 - smoothstep(0.1, 0.42, stone[i])) * smoothstep(0.62, 0.7, which[i])
				h[i] = dune[i] * 0.5 + grain[i] * 0.3 + pebble * 0.55
				tone[i] = clampf(0.72 + (dune[i] - 0.5) * 0.35 + (grain[i] - 0.5) * 0.45 + pebble * 0.1, 0.0, 1.0)
				rough[i] = 0.85 + grain[i] * 0.15
		5:
			var soft := _noise(51, 0.008)
			var fine := _noise(52, 0.1, "fbm", 3)
			strength = 2.2
			for i in N * N:
				h[i] = soft[i] * 0.8 + fine[i] * 0.22
				tone[i] = clampf(0.9 + (soft[i] - 0.5) * 0.2 + (fine[i] - 0.5) * 0.14, 0.0, 1.0)
				rough[i] = 0.45 + fine[i] * 0.4
		6:
			var hair := _stretch(_noise(61, 0.12, "fbm", 3), 9)
			var fold := _noise(62, 0.012)
			strength = 2.6
			for i in N * N:
				h[i] = hair[i] * 0.55 + fold[i] * 0.45
				tone[i] = clampf(0.86 + (hair[i] - 0.5) * 0.42 + (fold[i] - 0.5) * 0.16, 0.0, 1.0)
				rough[i] = 0.7 + hair[i] * 0.3
		7:
			var stone := _noise(71, 0.075, "zelle")
			var which := _noise(71, 0.075, "wert")
			var crack := _noise(72, 0.007, "grat", 3)
			var worn := _noise(73, 0.009)
			strength = 3.5
			for i in N * N:
				var line := smoothstep(0.93, 0.985, crack[i])
				var top := 1.0 - smoothstep(0.1, 0.65, stone[i])
				h[i] = top * 0.5 - line * 0.6
				tone[i] = clampf(0.72 + (which[i] - 0.5) * 0.4 * top + (worn[i] - 0.5) * 0.3 - line * 0.45, 0.0, 1.0)
				rough[i] = 0.62 + stone[i] * 0.3 - worn[i] * 0.15
		8:
			_strew(5200, 81, Vector2(2.2, 4.2), Vector2(26, 58), 1.1, func(u: float, v: float) -> float:
				return -1.0 if absf(u) > 1.0 - v * v else 0.15 + v * 0.7 - absf(u) * 0.12, h, tone)
			var big := _noise(82, 0.01)
			strength = 3.0
			for i in N * N:
				rough[i] = 0.75
				tone[i] = clampf(0.2 + h[i] * 0.6 + (tone[i] - 0.5) * 0.28 + (big[i] - 0.5) * 0.25, 0.0, 1.0)
		9:
			_strew(1300, 91, Vector2(13, 21), Vector2(38, 58), PI, func(u: float, v: float) -> float:
				var edge := sin(v * PI) * (0.82 + 0.18 * absf(sin(v * 19.0)))
				return -1.0 if absf(u) > edge else 0.3 + absf(u) * 0.22 + sin(v * PI) * 0.12 - (0.1 if absf(u) < 0.07 else 0.0) - 0.05 * absf(sin((v * 2.0 - absf(u)) * 14.0)), h, tone)
			strength = 5.0
			for i in N * N:
				rough[i] = 0.6 + tone[i] * 0.25
				tone[i] = clampf(0.16 + h[i] * 0.55 + tone[i] * 0.45, 0.0, 1.0)
		10:
			var edge := _noise(101, 0.017, "rand")
			var which := _noise(101, 0.017, "wert")
			var fine := _noise(103, 0.05)
			strength = 6.0
			for i in N * N:
				var top := smoothstep(0.03, 0.3, edge[i])
				h[i] = top * 0.9 + fine[i] * 0.3 + which[i] * 0.15
				tone[i] = clampf(0.3 + top * 0.42 + (which[i] - 0.5) * 0.3 + (fine[i] - 0.5) * 0.3, 0.0, 1.0)
				rough[i] = 0.9 - top * 0.35 + fine[i] * 0.1
		11:
			var tuft := _noise(111, 0.05, "zelle")
			var fine := _noise(112, 0.14, "fbm", 3)
			var big := _noise(113, 0.012)
			strength = 5.0
			for i in N * N:
				var top := 1.0 - tuft[i]
				h[i] = top * 0.55 + fine[i] * 0.4 + big[i] * 0.6
				tone[i] = clampf(0.3 + top * 0.3 + (fine[i] - 0.5) * 0.55 + (big[i] - 0.5) * 0.4 + 0.12, 0.0, 1.0)
				rough[i] = 0.9
		12:
			var wear := _noise(121, 0.012)
			var fine := _noise(122, 0.1)
			strength = 4.0
			for i in N * N:
				var f := Vector2(fposmod(i % N, 256.0), fposmod(i / N, 256.0))
				var from := minf(minf(f.x, 256.0 - f.x), minf(f.y, 256.0 - f.y))
				var seam := 1.0 - smoothstep(2.0, 5.0, from)
				var r := Vector2(fposmod(f.x, 64.0) - 32.0, fposmod(f.y, 64.0) - 32.0).length() if from < 48.0 and from > 8.0 and (minf(f.x, 256.0 - f.x) < 48.0) else 99.0
				var rivet := 1.0 - smoothstep(4.0, 8.0, r)
				var rust := smoothstep(0.55, 0.75, wear[i])
				h[i] = 0.5 - seam * 0.5 + rivet * 0.5 + fine[i] * 0.06
				tone[i] = clampf(0.86 - seam * 0.5 + rivet * 0.12 - rust * 0.25 + (fine[i] - 0.5) * 0.12, 0.0, 1.0)
				rough[i] = 0.35 + rust * 0.4 + fine[i] * 0.1
		13:
			var fold := _noise(131, 0.01)
			var fine := _noise(132, 0.15, "fbm", 2)
			strength = 2.2
			for i in N * N:
				var x := i % N / 8.0
				var y := i / N / 8.0
				var over := (int(x) + int(y)) % 2 == 0
				var thread := absf(sin(x * PI)) if over else absf(sin(y * PI))
				h[i] = thread * 0.4 + fold[i] * 0.4 + fine[i] * 0.15
				tone[i] = clampf(0.6 + thread * 0.2 + (fold[i] - 0.5) * 0.25 + (fine[i] - 0.5) * 0.2, 0.0, 1.0)
				rough[i] = 0.9
		14:
			var edge := _noise(141, 0.012, "rand")
			var small := _noise(142, 0.03, "rand")
			var fine := _noise(143, 0.06)
			strength = 6.0
			for i in N * N:
				var gap := 1.0 - smoothstep(0.01, 0.12, edge[i])
				var hair := (1.0 - smoothstep(0.0, 0.07, small[i])) * 0.4
				h[i] = 0.8 - gap * 0.8 - hair * 0.4 + fine[i] * 0.3 - smoothstep(0.0, 0.5, edge[i]) * 0.12
				tone[i] = clampf(0.8 - gap * 0.6 - hair * 0.3 + (fine[i] - 0.5) * 0.35, 0.0, 1.0)
				rough[i] = 0.85
		15:
			var a := _noise(151, 0.012, "wert")
			var tilt := _noise(151, 0.012, "hang")
			var edge := _noise(151, 0.012, "rand")
			var b := _noise(152, 0.02, "grat", 3)
			var soft := _noise(153, 0.01)
			strength = 3.0
			for i in N * N:
				var slope := tilt[i] * 1.6
				var line := 1.0 - smoothstep(0.0, 0.05, edge[i])
				h[i] = slope + soft[i] * 0.4 - line * 0.1
				tone[i] = clampf(0.74 + (a[i] - 0.5) * 0.22 + line * 0.25 + smoothstep(0.8, 0.95, b[i]) * 0.2 + (soft[i] - 0.5) * 0.3, 0.0, 1.0)
				rough[i] = 0.14 + soft[i] * 0.2 + line * 0.3
	var data := PackedByteArray()
	data.resize(N * N * 4)
	for y in N:
		for x in N:
			var i := y * N + x
			var dx := (h[y * N + (x + 1) % N] - h[y * N + posmod(x - 1, N)]) * strength
			var dy := (h[(y + 1) % N * N + x] - h[posmod(y - 1, N) * N + x]) * strength
			var n := Vector3(-dx, -dy, 1.0).normalized()
			data[i * 4] = int(clampf(n.x * 0.5 + 0.5, 0, 1) * 255.0)
			data[i * 4 + 1] = int(clampf(n.y * 0.5 + 0.5, 0, 1) * 255.0)
			data[i * 4 + 2] = int(clampf(tone[i], 0, 1) * 255.0)
			data[i * 4 + 3] = int(clampf(rough[i], 0.02, 1) * 255.0)
	return Image.create_from_data(N, N, false, Image.FORMAT_RGBA8, data)
