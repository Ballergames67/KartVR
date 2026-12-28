extends RefCounted
## Durchgehende Formen aus einem Gitter: Felsbögen und Wolken aus einem Stück statt aus Kugeln.
## UV.x = Oberfläche + 1, UV.y = Verdeckung, siehe look.gdshaderinc.


## make(u, v) liefert [Ort, Farbe, Verdeckung], v läuft einmal rundum. caps schließt nichts, die Enden stecken im Boden.
static func grid(rows: int, around: int, layer: int, make: Callable) -> ArrayMesh:
	var points := PackedVector3Array()
	var colors := PackedColorArray()
	var skins := PackedVector2Array()
	for i in rows + 1:
		for k in around + 1:
			var spot: Array = make.call(float(i) / rows, float(k % around) / around)
			points.append(spot[0])
			colors.append(spot[1])
			skins.append(Vector2(layer + 1.0, spot[2]))
	var normals := PackedVector3Array()
	normals.resize(points.size())
	var indices := PackedInt32Array()
	var wide := around + 1
	for i in rows:
		for k in around:
			var a := i * wide + k
			for t: Array in [[a, a + 1, a + wide], [a + 1, a + wide + 1, a + wide]]:
				var face := (points[t[2]] - points[t[0]]).cross(points[t[1]] - points[t[0]])
				for n: int in t:
					normals[n] += face
					indices.append(n)
	for i in rows + 1: # Naht: erste und letzte Spalte teilen sich die Richtung
		var both := normals[i * wide] + normals[i * wide + around]
		normals[i * wide] = both
		normals[i * wide + around] = both
	for i in normals.size():
		normals[i] = normals[i].normalized() if normals[i].length_squared() > 1e-10 else Vector3.UP
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = points
	out[Mesh.ARRAY_NORMAL] = normals
	out[Mesh.ARRAY_COLOR] = colors
	out[Mesh.ARRAY_TEX_UV] = skins
	out[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	mesh.surface_set_material(0, Toon.paint())
	return mesh


static func _noise(seed_: int, frequency: float, cells := false) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = seed_
	noise.frequency = frequency
	if cells:
		noise.noise_type = FastNoiseLite.TYPE_CELLULAR
		noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
		noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	return noise


## Felsbogen: Halbkreis mit Beinen, unten breiter, mit Schichten, Brocken und Bewuchs obenauf.
static func rock_arch(tones: Array, radius: float, leg: float, detail: float, glows: bool) -> ArrayMesh:
	var floats := leg <= 0.0 # im All enden die Beine frei und laufen spitz zu
	if not floats:
		leg += 8.0
	var total := PI * radius + leg * 2.0
	var lumps := _noise(7, 0.16)
	var chunks := _noise(3, 0.3, true)
	var fine := _noise(11, 0.5)
	var look: Array[Color] = []
	for tone: String in tones:
		look.append(Color(tone))
	return grid(roundi(total / (1.0 if detail > 0.5 else 2.4)), 16 if detail > 0.5 else 8, 1, func(u: float, v: float) -> Array:
		var way := u * total
		var middle: Vector3
		var out_: Vector3
		if way < leg:
			middle = Vector3(-radius - (leg - way) * 0.05, way - leg, 0)
			out_ = Vector3.LEFT
		elif way > total - leg:
			middle = Vector3(radius + (way - total + leg) * 0.05, total - leg - way, 0)
			out_ = Vector3.RIGHT
		else:
			var angle := PI - (way - leg) / radius
			out_ = Vector3(cos(angle), sin(angle), 0)
			middle = out_ * radius
		var turn := v * TAU
		var side := out_ * cos(turn) + Vector3.BACK * sin(turn)
		var rough := middle + side * 1.8
		var foot := clampf(1.0 - minf(way, total - way) / 9.0, 0.0, 1.0)
		var big := lumps.get_noise_3dv(rough)
		var chunk := chunks.get_noise_3dv(rough) # -1 Mitte des Brockens, höher = Fuge
		var width := 1.75 + foot * foot * 1.3 + big * 1.5 - (chunk + 0.55) * 0.75 + fine.get_noise_3dv(rough) * 0.35
		# Nach innen nur wenig, damit die Durchfahrt frei bleibt.
		if side.dot(out_) < 0.0:
			width = lerpf(width, minf(width, 1.7), -side.dot(out_))
		var spot := middle + side * maxf(width, 0.9) * (minf(minf(way, total - way) / 5.0, 1.0) if floats else 1.0)
		var strata := 0.5 + 0.5 * sin(spot.y * 1.5 + big * 5.0)
		var color: Color = look[0].lerp(look[1], strata).lerp(look[2] if not glows else look[0], clampf(fine.get_noise_3dv(spot * 1.3) * 1.2, 0.0, 0.7))
		var hole := clampf((chunk + 0.45) * 1.3, 0.0, 0.85)
		var top := smoothstep(0.35, 0.8, side.y + big * 0.8)
		color = color.lerp(look[3], top * 0.9)
		if glows and hole > 0.42:
			return [spot, Color(look[2], 0.0), 0.0]
		return [spot, color, hole * (1.0 - top * 0.6)])


## Eckiger Querschnitt mit gebrochenen Kanten
const BEAM: Array[Vector2] = [Vector2(1, -0.88), Vector2(1, -0.62), Vector2(1, 0.62), Vector2(1, 0.88), Vector2(0.88, 1), Vector2(0.62, 1), Vector2(-0.62, 1), Vector2(-0.88, 1),
	Vector2(-1, 0.88), Vector2(-1, 0.62), Vector2(-1, -0.62), Vector2(-1, -0.88), Vector2(-0.88, -1), Vector2(-0.62, -1), Vector2(0.62, -1), Vector2(0.88, -1)]


## Bogen aus einem Stück für alles, was nicht Fels ist. form: holz, tempel, gold, neon (Balken) oder
## koralle, bonbon, stern, wolke, pilz (rund).
static func fine_arch(form: String, tones: Array, radius: float, leg: float, detail: float) -> ArrayMesh:
	var floats := leg <= 0.0
	if not floats:
		leg += 6.0
	var total := PI * radius + leg * 2.0
	var near := detail > 0.45
	var beam := form in ["holz", "tempel", "gold", "neon"]
	var block: float = {holz = 5.2, tempel = 2.3, gold = 4.0, neon = 3.4}.get(form, 1.0)
	var blocks := roundi(total / block)
	# Reihen je Balkenstück: Fuge, Anfang, Ende. Gold und Holz tragen am Stoß ein breites Band, das braucht zwei mehr.
	var steps: Array = [0.0, 0.075, 0.08, 0.92, 0.925] if form in ["gold", "holz"] else [0.0, 0.05, 0.95]
	var rows := blocks * steps.size() if beam else roundi(total / (0.5 if form == "wolke" and near else 0.75 if near else 2.0))
	var layer: int = {holz = 2, tempel = 1, neon = 12, koralle = 1, wolke = 5}.get(form, 0)
	var noise := _noise(9, 0.35)
	var bumps := _noise(4, 0.75, true)
	var look: Array[Color] = []
	for tone: String in tones:
		look.append(Color(tone))
	return grid(rows, BEAM.size() if beam else (14 if near else 8), layer, func(u: float, v: float) -> Array:
		var way := u * total
		var number := 0
		var step := 0
		if beam:
			var row := roundi(u * rows)
			number = row / steps.size()
			step = row % steps.size()
			way = (number + float(steps[step])) * total / blocks
		var angle := PI - clampf((way - leg) / radius, 0.0, PI)
		var out_ := Vector3(cos(angle), sin(angle), 0)
		var middle := out_ * radius + Vector3.DOWN * maxf(0.0, maxf(leg - way, way - total + leg))
		var end := minf(way, total - way)
		var slim := minf(end / 5.0, 1.0) if floats else 1.0
		if beam:
			var at := BEAM[roundi(v * BEAM.size()) % BEAM.size()]
			var odd := fposmod(number * 0.618, 1.0)
			var color := look[(number * 7 + number / 3) % look.size()] if form != "holz" else look[number % 2].lerp(look[2], odd * 0.6)
			var joint := step == 0 or (steps.size() == 5 and step in [1, 4])
			var size := Vector2(1.15, 1.3)
			var hide := 0.55 if joint else 0.0
			match form:
				"holz":
					size = Vector2(0.9, 1.1) * (1.09 if joint else 1.0)
					if joint: # Eisenband um den Stoß
						color = Color("#4a4550")
						hide = 0.2
				"tempel":
					size *= 0.86 if joint else 1.0 + (odd - 0.5) * 0.14
					if at.x > 0.8 and odd > 0.45:
						color = color.lerp(look[3], 0.75) # Moos obenauf
				"gold":
					size *= 1.05 if joint else 0.94
					color = Color(look[0].lerp(look[1], odd) if not joint else look[2].lerp(look[0], 0.35), 0.5)
					hide = 0.0 if joint else 0.12
				"neon":
					size *= 0.9 if joint else 1.0
					color = look[0].lightened(0.08 * odd)
					# Leuchtkanten laufen durch und wechseln je Stück die Farbe.
					if absf(at.x) > 0.8 and absf(at.y) > 0.8 and not joint:
						color = Color(look[1 if number % 4 < 2 else 3], 0.0)
						hide = 0.0
			return [middle + out_ * at.x * size.x * slim + Vector3.BACK * at.y * size.y * slim, color, hide]
		var turn := v * TAU
		var side := out_ * cos(turn) + Vector3.BACK * sin(turn)
		var rough := middle + side * 1.4
		var wide := 1.3
		var paint := look[0]
		var dark := 0.0
		match form:
			"koralle":
				var knob := bumps.get_noise_3dv(rough)
				wide = 1.35 + noise.get_noise_3dv(rough) * 0.9 - (knob + 0.5) * 0.9 + clampf(1.0 - end / 8.0, 0.0, 1.0) * 0.9
				var pick := fposmod(way / total * 3.0 + noise.get_noise_3dv(middle * 0.3) * 0.8, 1.0) * look.size()
				paint = look[int(pick) % look.size()].lerp(look[(int(pick) + 1) % look.size()], smoothstep(0.2, 0.8, fposmod(pick, 1.0)))
				paint = paint.lerp(Color("#fff3e2"), clampf(-knob - 0.62, 0.0, 0.3) * 2.6)
				dark = clampf((knob + 0.4) * 1.1, 0.0, 0.6)
			"bonbon", "stern":
				# Gedrehte Zuckerstange: Die Wülste laufen als Spirale um den Bogen.
				var swirl := fposmod(v * 2.0 + way * 0.16, 1.0) * 4.0
				wide = 1.2 + 0.24 * absf(sin(swirl * PI))
				paint = Color(look[int(swirl) % look.size()], 0.5)
				dark = 0.4 * (1.0 - absf(sin(swirl * PI)))
				if form == "stern":
					wide *= 0.62
					paint.a = 0.0 if int(swirl) % 2 == 0 else 0.5
			"pilz":
				# Heller, leicht knorriger Stiel mit Manschetten, die Hüte setzt mushroom_arch() darauf
				var ring := fposmod(way / 5.0, 1.0)
				wide = 0.95 + noise.get_noise_3dv(rough) * 0.4 + 0.35 * smoothstep(0.86, 0.94, ring) * smoothstep(1.0, 0.95, ring) + clampf(1.0 - end / 7.0, 0.0, 1.0) * 0.8
				paint = Color("#f0e4cf").lerp(Color("#c9b39a"), clampf(0.5 + noise.get_noise_3dv(rough * 2.0), 0.0, 1.0))
				dark = 0.45 * smoothstep(0.8, 0.87, ring) * float(ring < 0.9)
			_:
				# Ballen an Ballen, jeder etwas anders dick und verdreht
				var along := way / 3.0 + sin(turn + way * 0.4) * 0.22
				var ball := fposmod(along, 1.0) * 2.0 - 1.0
				wide = 0.95 + sqrt(1.0 - ball * ball * 0.92) * (1.0 + fposmod(floorf(along) * 0.618, 1.0) * 0.6)
				dark = smoothstep(0.7, 1.0, absf(ball)) * 0.35
				paint = look[0].lerp(look[3], clampf(0.5 - side.y * 0.5, 0.0, 1.0))
		return [middle + side * maxf(wide, 0.4) * slim, paint, dark])


## Haufenwolke aus einem Stück: Ballen verschmelzen weich, unten flach und schattig.
static func cloud(balls: Array, detail: float) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	balls = balls.duplicate()
	for i in balls.size(): # kleine Ballen auf den großen
		for k in 5:
			var way := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.1, 1), rng.randf_range(-1, 1)).normalized()
			balls.append([balls[i][0] + way * balls[i][1] * 0.8, balls[i][1] * rng.randf_range(0.32, 0.5)])
	var puff := _noise(5, 0.24, true)
	return grid(26 if detail > 0.5 else 14, 36 if detail > 0.5 else 18, 5, func(u: float, v: float) -> Array:
		var tilt := u * PI
		var way := Vector3(cos(tilt) * 2.2, sin(tilt) * cos(v * TAU), sin(tilt) * sin(v * TAU)).normalized()
		var sum := 0.0
		for ball: Array in balls: # [Mitte, Radius]
			var along: float = way.dot(ball[0])
			var off: float = (ball[0] as Vector3).length_squared() - along * along
			var reach: float = along + sqrt(maxf(ball[1] * ball[1] - off, 0.0)) if off < ball[1] * ball[1] else 0.0
			sum += pow(maxf(reach, 0.0), 18.0)
		var far := maxf(pow(sum, 1.0 / 18.0), 1.0)
		var spot := way * far
		var fold := puff.get_noise_3dv(spot)
		spot *= 1.0 - (fold + 0.6) * 0.2
		if spot.y < -1.6:
			spot.y = -1.6 + (spot.y + 1.6) * 0.25
		var low := clampf(0.55 - spot.y * 0.16, 0.0, 1.0)
		return [spot, Color("#eef2fb").lerp(Color("#b9c8e6"), low * 0.8), clampf((fold + 0.45) * 0.8, 0.0, 0.45)])


## Punkte auf dem Bogen für Aufsätze: [Ort, Richtung nach außen]
static func _along(way: float, radius: float, leg: float) -> Array:
	var angle := PI - clampf((way - leg) / radius, 0.0, PI)
	var out_ := Vector3(cos(angle), sin(angle), 0)
	return [out_ * radius + Vector3.DOWN * maxf(0.0, maxf(leg - way, way - leg - PI * radius)), out_]


## Dreht Y in die gegebene Richtung.
static func _up(way: Vector3, spin: float) -> Basis:
	way = way.normalized()
	var side := way.cross(Vector3.BACK if absf(way.z) < 0.9 else Vector3.RIGHT).normalized()
	return Basis(side, way, side.cross(way)) * Basis(Vector3.UP, spin)


## Fliegenpilz: Stiel, Lamellen, gewölbter Hut mit hellen Tupfen. Steht bei 0, Hut etwa 1 breit.
static func mushroom(tone: Color, seed_: int, detail: float) -> ArrayMesh:
	var near := detail > 0.45
	# Umriss von unten nach oben: [Radius, Höhe]
	var line: Array[Vector2] = [Vector2(0.3, -0.3), Vector2(0.2, 0.25), Vector2(0.17, 0.6), Vector2(0.95, 0.52), Vector2(1.06, 0.62), Vector2(0.98, 0.86), Vector2(0.7, 1.14), Vector2(0.36, 1.27), Vector2(0.0, 1.3)]
	if not near:
		line = [Vector2(0.28, -0.3), Vector2(0.17, 0.6), Vector2(1.04, 0.56), Vector2(0.72, 1.12), Vector2(0.0, 1.3)]
	var rim := 3 if near else 2
	var parts := [[grid(line.size() - 1, 14 if near else 7, 0, func(u: float, v: float) -> Array:
		var row := roundi(u * (line.size() - 1))
		var turn := v * TAU
		var wave := 1.0 + 0.05 * sin(turn * 3.0 + seed_) * float(row >= rim)
		var color := Color("#efe2cc")
		if row == rim:
			color = Color("#d8b79a")
		elif row > rim:
			color = Color(tone.lerp(tone.darkened(0.25), float(row == rim + 1)), 0.5)
		return [Vector3(cos(turn) * line[row].x * wave, line[row].y, sin(turn) * line[row].x * wave), color, 0.5 if row == rim - 1 else 0.0]), Transform3D.IDENTITY, null]]
	if near:
		var before := Toon.detail
		Toon.detail = 0.3
		for i in 6:
			var turn := i * 2.4 + seed_
			var far := 0.18 + 0.72 * sqrt(i / 6.0)
			var high := 1.31 - 0.5 * pow(far, 2.6)
			var way := Vector3(cos(turn) * far, 1.0 - far * 0.45, sin(turn) * far)
			parts.append([Toon.ball(0.15 - 0.05 * fposmod(i * 0.618, 1.0), 0.45), Transform3D(_up(way, 0.0), Vector3(cos(turn) * far * 0.98, high - 0.01, sin(turn) * far * 0.98)), Color("#fff6e6")])
		Toon.detail = before
	return Toon.combine(parts)


## Pilzbogen: ein knorriger Stiel, aus dem außen und seitlich Pilze wachsen.
static func mushroom_arch(tones: Array, radius: float, leg: float, detail: float) -> ArrayMesh:
	var parts := [[fine_arch("pilz", tones, radius, leg, detail), Transform3D.IDENTITY, null]]
	var caps: Array[ArrayMesh] = []
	for i in 3:
		caps.append(mushroom(Color(tones[[0, 2, 3][i]] as String), i, detail))
	var total := PI * radius + maxf(leg, 0.0) * 2.0
	var count := roundi(total / 2.6)
	for i in count:
		var odd := fposmod(i * 0.618, 1.0)
		var spot := _along((i + 0.5) * total / count, radius, maxf(leg, 0.0))
		var lean: float = [-0.95, 0.15, 1.0][i % 3] + (odd - 0.5) * 0.3
		var way: Vector3 = (spot[1] as Vector3) * cos(lean) + Vector3.BACK * sin(lean) + Vector3.UP * 0.35
		var size := 1.15 + odd * 1.35
		parts.append([caps[(i * 2 + i / 3) % 3], Transform3D(_up(way, i * 1.7).scaled_local(Vector3.ONE * size), (spot[0] as Vector3) + way.normalized() * 0.8), null])
	return Toon.combine(parts)


## Einzelner Kristall mit glatten Flächen: sechseckig, oben schräg angespitzt, unten dunkler.
static func crystal(tone: Color, seed_: int, glows: bool) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_ + 20
	var ring: Array = [[], [], []]
	for k in 6:
		var turn := k * TAU / 6.0 + rng.randf_range(-0.14, 0.14)
		var way := Vector3(cos(turn), 0, sin(turn)) * rng.randf_range(0.86, 1.1)
		ring[0].append(way * 0.3 + Vector3.DOWN * 0.15)
		ring[1].append(way * 0.36 + Vector3.UP * rng.randf_range(0.55, 0.8))
	var tip := Vector3(rng.randf_range(-0.1, 0.1), 1.25, rng.randf_range(-0.1, 0.1))
	var low := Color(tone.darkened(0.35), 0.5)
	var mid := Color(tone, 0.4 if glows else 0.5)
	var high := Color(tone.lightened(0.45), 0.15 if glows else 0.5)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var skins := PackedVector2Array()
	var indices := PackedInt32Array()
	for k in 6:
		var n := (k + 1) % 6
		for face: Array in [[ring[0][k], ring[0][n], ring[1][n], low, low, mid], [ring[0][k], ring[1][n], ring[1][k], low, mid, mid], [ring[1][k], ring[1][n], tip, mid, mid, high]]:
			var up: Vector3 = ((face[1] as Vector3) - face[0]).cross((face[2] as Vector3) - face[0]).normalized()
			var outside := up.dot(face[0] + face[1] - Vector3.UP * (face[0].y + face[1].y)) > 0.0
			for c: int in ([0, 2, 1] if outside else [0, 1, 2]):
				indices.append(points.size())
				points.append(face[c])
				normals.append(up if outside else -up)
				# jede Fläche etwas anders hell, wie geschliffen
				colors.append(Color((face[3 + c] as Color).lightened(0.12 * (k % 3)), (face[3 + c] as Color).a))
				skins.append(Vector2(16.0, 0.35 if face[c].y < 0.0 else 0.0))
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = points
	out[Mesh.ARRAY_NORMAL] = normals
	out[Mesh.ARRAY_COLOR] = colors
	out[Mesh.ARRAY_TEX_UV] = skins
	out[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	return mesh


## Kristallbogen: dunkler Fels (oder Eis), aus dem Drusen nach außen wachsen.
static func crystal_arch(tones: Array, radius: float, leg: float, detail: float, glows: bool) -> ArrayMesh:
	var stone: Array = ["#3a3352", "#2a2440", "#4d4470", "#5a4a86"] if glows else ["#a9d4f2", "#86b8e6", "#d9efff", "#f4fbff"]
	var parts := [[rock_arch(stone, radius, leg, detail * 0.9, false), Transform3D.IDENTITY, null]]
	var kinds: Array[ArrayMesh] = []
	for i in tones.size():
		kinds.append(crystal(Color(tones[i] as String), i, glows))
	var total := PI * radius + maxf(leg, 0.0) * 2.0
	var clumps := roundi(total / 4.2)
	for i in clumps:
		var odd := fposmod(i * 0.618, 1.0)
		var spot := _along((i + 0.5) * total / clumps, radius, maxf(leg, 0.0))
		var lean := (odd - 0.5) * 1.9
		for k in 6 if detail > 0.45 else 3:
			var turn := k * 2.4 + i
			var spread := 0.0 if k == 0 else 0.45 + 0.12 * k
			var way: Vector3 = (spot[1] as Vector3) * cos(lean) + Vector3.BACK * sin(lean)
			way = (way + Vector3(cos(turn), sin(turn) * 0.4, sin(turn)) * spread).normalized()
			if way.dot(spot[1]) < 0.12: # die Durchfahrt bleibt frei
				way = (way + (spot[1] as Vector3) * 0.8).normalized()
			var tall := (3.6 + odd * 1.6) * (1.0 - 0.11 * k)
			parts.append([kinds[(i + k / 2) % kinds.size()], Transform3D(_up(way, turn).scaled_local(Vector3(tall * 0.62, tall, tall * 0.62)), (spot[0] as Vector3) + way * 0.9), null])
	return Toon.combine(parts)
