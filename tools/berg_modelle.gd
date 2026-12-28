extends SceneTree
## Baut Horizonte (backdrop_*) und Felsen neu:
##   godot --headless --path . --xr-mode off -s tools/berg_modelle.gd -- teil=horizont|felsen [nur=alpen,canyon]
## Horizonte ersetzen ihre Fassung in models/horizont.res, Felsen kommen in models/fels_<strecke>.res.
## Ein Horizont ist ein Höhenfeld im Ring um die Strecke (Halbmesser 1 = Rand der Landschaft). Regentropfen spülen Rinnen
## und Schuttfächer hinein, dann fällt weg, was man von innen nie sieht, und der Rest wird auf das Ziel ausgedünnt.
## UV wie überall (Oberfläche + 1, Verdeckung), UV2 = Dunst der Ferne und Felsanteil, siehe Stil 20 in ground.gdshader.

const M := preload("res://tools/modellbau.gd")
const COLS := 1024
const ROWS := 82
const INNER := 0.84
const OUTER := 1.42
const STEP := (OUTER - INNER) / (ROWS - 1)
## Höhe in Rasterschritten, damit das Abspülen mit Zahlen um 1 rechnet.
const UNIT := 0.0071

var only: PackedStringArray


func _initialize() -> void:
	var args := {teil = "horizont", nur = ""}
	for word in OS.get_cmdline_user_args():
		args[word.get_slice("=", 0)] = word.get_slice("=", 1)
	only = args.nur.split(",", false)
	if args.teil == "horizont":
		_horizons()
	else:
		_rocks()
	quit()


# --- Horizonte ---

class Land:
	var name := ""
	var cols := COLS
	var rows := ROWS
	var unit := UNIT
	var flat := false                    ## Einzelberg: quadratisches Feld von -1 bis 1 statt Ring, von allen Seiten sichtbar
	var height: Callable                 ## (x, z, r, a) -> Höhe
	var tint := Callable()               ## (Land, i, y, up, flow, hollow, n) -> Color, sonst nach den Farben unten
	var drops := 30000
	var budget := 30000
	var rock := [Color("#6f6a68"), Color("#a29a92")]
	var bands: Array = []                ## Farben der Gesteinsschichten
	var band_high := 0.03
	var low := Color("#6fa04a")          ## Talboden
	var wood := Color("#2f5a34")         ## Wald
	var wood_to := -1.0                  ## Waldgrenze
	var alp := Color("#8ea45c")          ## Matten über dem Wald
	var scree := Color("#a8a098")
	var snow := Color("#ffffff")
	var snow_from := 9.0
	var snow_hold := 0.42                ## so steil darf es sein, bis der Schnee abrutscht (Normale nach oben)
	var bare := 0.5                      ## ab hier schaut Fels heraus
	var haze := [0.0, 0.16]              ## Dunst vorn und hinten
	var soft := 11.0                     ## Oberfläche des Bewuchses für den Shader
	var strata := 0.0                    ## 0 Rinnen, 1 waagerechte Schichten
	var glow := Color(1, 0.42, 0.08)
	var noise: Array[FastNoiseLite] = []
	var h := PackedFloat32Array()
	var flow := PackedFloat32Array()
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var corners := PackedInt32Array()
	var extra: M                         ## zusätzliche Körper: Rauch, Kristalle, Bauten
	var extra_haze := 0.05
	var extra_budget := 12000
	var kept_old := false                ## extra enthält Körper der alten Fassung, für den nächsten Lauf aufheben

	func _init(seed_ := 1) -> void:
		for i in 5:
			var n := FastNoiseLite.new()
			n.seed = seed_ * 17 + i
			n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
			n.frequency = [1.6, 2.3, 11.0, 34.0, 5.2][i]
			n.fractal_type = FastNoiseLite.FRACTAL_RIDGED if i == 1 or i == 4 else FastNoiseLite.FRACTAL_FBM
			n.fractal_octaves = [3, 5, 3, 3, 3][i]
			n.fractal_gain = [0.46, 0.4, 0.46, 0.46, 0.46][i]
			noise.append(n)

	## Weit, 0 bis 1
	func wide(x: float, z: float, shift := 0.0) -> float:
		return clampf(noise[0].get_noise_3d(x, shift, z) * 0.9 + 0.5, 0.0, 1.0)

	## Grate, 0 bis 1, verzogen, damit sie nicht gerade laufen
	func ridge(x: float, z: float, size := 1.0, shift := 0.0) -> float:
		var wx := noise[0].get_noise_3d(x * 2.0, 5.0 + shift, z * 2.0) * 0.09
		var wz := noise[0].get_noise_3d(x * 2.0, 9.0 + shift, z * 2.0) * 0.09
		return clampf(noise[1].get_noise_3d((x + wx) * size, shift, (z + wz) * size) * 0.5 + 0.5, 0.0, 1.0)

	func fine(x: float, z: float) -> float:
		return noise[2].get_noise_2d(x, z)

	static func bump(r: float, middle: float, wide_: float) -> float:
		var t := clampf(1.0 - absf(r - middle) / wide_, 0.0, 1.0)
		return t * t * (3.0 - 2.0 * t)

	## Winkelabstand zu einer Stelle am Ring in Metern des Rings
	static func off(a: float, r: float, at: float, at_r: float) -> Vector2:
		return Vector2(wrapf(a - at, -PI, PI) * r, r - at_r)

	func build() -> void:
		h.resize(cols * rows)
		flow.resize(cols * rows)
		for j in rows:
			var r := INNER + j * STEP
			for k in cols:
				var a := TAU * k / cols
				if flat:
					var p := Vector2(k, j) / (cols - 1.0) * 2.0 - Vector2.ONE
					h[j * cols + k] = height.call(p.x, p.y, p.length(), p.angle()) / unit
				else:
					h[j * cols + k] = height.call(cos(a) * r, sin(a) * r, r, a) / unit
		_rain()
		_smooth(0.45)
		_mesh()

	## Tropfen laufen den Hang hinab, nehmen Boden mit und lassen ihn unten liegen.
	func _rain() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		for d in drops:
			var px := rng.randf() * cols
			var pz := rng.randf() * (rows - 4) + 2.0
			var dx := 0.0
			var dz := 0.0
			var speed := 1.0
			var water := 1.0
			var load_ := 0.0
			for s in 34:
				var ix := int(px)
				var iz := int(pz)
				var u := px - ix
				var v := pz - iz
				var a := iz * cols + ix % cols
				var b := iz * cols + (ix + 1) % cols
				var c := a + cols
				var e := b + cols
				var gx := (h[b] - h[a]) * (1.0 - v) + (h[e] - h[c]) * v
				var gz := (h[c] - h[a]) * (1.0 - u) + (h[e] - h[b]) * u
				var here := lerpf(lerpf(h[a], h[b], u), lerpf(h[c], h[e], u), v)
				dx = dx * 0.12 - gx * 0.88
				dz = dz * 0.12 - gz * 0.88
				var long := sqrt(dx * dx + dz * dz)
				if long < 0.0001:
					break
				dx /= long
				dz /= long
				px = fposmod(px + dx, cols)
				pz += dz
				if pz < 1.0 or pz > rows - 2.01:
					break
				var jx := int(px)
				var jz := int(pz)
				var n0 := jz * cols + jx % cols
				var n1 := jz * cols + (jx + 1) % cols
				var next := lerpf(lerpf(h[n0], h[n1], px - jx), lerpf(h[n0 + cols], h[n1 + cols], px - jx), pz - jz)
				var down := here - next
				var room := maxf(down, 0.02) * speed * water * 1.6
				var give := 0.0
				if down < 0.0:
					give = minf(-down, load_)
				elif load_ > room:
					give = (load_ - room) * 0.25
				else:
					give = -minf((room - load_) * 0.22, down * 0.5)
				load_ -= give
				h[a] += give * (1.0 - u) * (1.0 - v)
				h[b] += give * u * (1.0 - v)
				h[c] += give * (1.0 - u) * v
				h[e] += give * u * v
				flow[a] += water
				speed = minf(sqrt(maxf(speed * speed + down * 0.5, 0.05)), 3.0)
				water *= 0.965

	func _smooth(share: float) -> void:
		var old := h.duplicate()
		for j in range(1, rows - 1):
			for k in cols:
				var i := j * cols + k
				var side := j * cols
				h[i] = lerpf(old[i], (old[side + (k + 1) % cols] + old[side + (k + cols - 1) % cols] + old[i + cols] + old[i - cols]) * 0.25, share)
		var f := flow.duplicate()
		for j in range(1, rows - 1):
			for k in cols:
				var i := j * cols + k
				flow[i] = f[i] * 0.4 + (f[j * cols + (k + 1) % cols] + f[j * cols + (k + cols - 1) % cols] + f[i + cols] + f[i - cols]) * 0.15

	func _at(j: int, k: int) -> Vector3:
		if flat:
			k = clampi(k, 0, cols - 1)
			return Vector3(k / (cols - 1.0) * 2.0 - 1.0, h[j * cols + k] * unit, j / (rows - 1.0) * 2.0 - 1.0)
		var a := TAU * k / cols
		var r := INNER + j * STEP
		return Vector3(cos(a) * r, h[j * cols + posmod(k, cols)] * unit, sin(a) * r)

	func _mesh() -> void:
		var strong := 0.0
		for f in flow:
			strong += f
		strong /= flow.size()
		for j in rows:
			for k in cols:
				var i := j * cols + k
				var p := _at(j, k)
				var along := _at(j, k + 1) - _at(j, k - 1)
				var out := _at(mini(j + 1, rows - 1), k) - _at(maxi(j - 1, 0), k)
				var n := along.cross(out).normalized()
				if n.y < 0.0:
					n = -n
				# Mulden dunkler, Kanten heller: Vergleich mit der Umgebung in zwei Weiten.
				var hollow := 0.0
				for reach: int in [2, 6]:
					var mean := 0.0
					for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)]:
						mean += h[clampi(j + d.y * reach, 0, rows - 1) * cols + posmod(k + d.x * reach, cols)] / 8.0
					hollow += (mean - h[i]) / (reach * 1.6)
				hollow = clampf(hollow, -1.0, 1.0)
				var wet := clampf(flow[i] / maxf(strong, 0.01) * 0.25, 0.0, 1.0)
				var spot := noise[3].get_noise_2d(p.x, p.z)
				var share := [0.0]
				var c: Color = tint.call(self, p, n.y, wet, hollow, spot, share) if tint.is_valid() else paint(p, n.y, wet, hollow, spot, share)
				points.append(p)
				normals.append(n)
				if c.a > 0.5:
					var shade := 1.0 - clampf(hollow, -0.35, 1.0) * 0.45
					c = Color(clampf(c.r * shade, 0, 1), clampf(c.g * shade, 0, 1), clampf(c.b * shade, 0, 1), c.a)
				colors.append(c)
				uvs.append(Vector2(2.0 if share[0] > 0.5 else (6.0 if c.get_luminance() > 0.8 else 4.0), clampf(hollow * 0.9, 0.0, 0.7)))
				uv2.append(Vector2(lerpf(haze[0], haze[1], smoothstep(0.97, 1.38, Vector2(p.x, p.z).length())), share[0]))
		for j in rows - 1:
			for k in cols - 1 if flat else cols:
				var a := j * cols + k
				var b := j * cols + (k + 1) % cols
				if flat and Vector2(points[a].x, points[a].z).length() > 1.03:
					continue
				corners.append_array([a, b, a + cols, b, b + cols, a + cols])
		if not flat:
			corners = _seen(points, normals, corners)

	## Nur was von irgendwo auf der Strecke zu sehen ist.
	func _seen(at: PackedVector3Array, out: PackedVector3Array, all: PackedInt32Array) -> PackedInt32Array:
		var kept := PackedInt32Array()
		var eyes: Array[Vector3] = [Vector3(0, 0.3, 0)]
		for i in 8:
			eyes.append(Vector3(cos(TAU * i / 8.0) * 0.62, 0.22, sin(TAU * i / 8.0) * 0.62))
		for t in range(0, all.size(), 3):
			var p := at[all[t]]
			var n := (at[all[t + 1]] - p).cross(at[all[t + 2]] - p)
			if n.dot(out[all[t]] + out[all[t + 1]] + out[all[t + 2]]) < 0.0:
				n = -n
			n = n.normalized()
			if eyes.any(func(e: Vector3) -> bool: return n.dot((e - p).normalized()) > -0.03):
				kept.append_array([all[t], all[t + 1], all[t + 2]])
		return kept

	static func _thin(at: PackedVector3Array, all: PackedInt32Array, most: int) -> PackedInt32Array:
		if all.size() / 3 <= most:
			return all
		var tool := SurfaceTool.new()
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = at
		arrays[Mesh.ARRAY_INDEX] = all
		tool.create_from_arrays(arrays)
		return tool.generate_lod(1.0, most * 3)

	func paint(p: Vector3, up: float, wet: float, hollow: float, spot: float, share: Array) -> Color:
		var y := p.y
		var rough := noise[2].get_noise_2d(p.x, p.z)
		var stone: Color = (rock[0] as Color).lerp(rock[1], clampf(0.5 + spot * 0.9 + rough * 0.5 - hollow * 0.5, 0.0, 1.0))
		if not bands.is_empty():
			var level := (y + rough * 0.006 + noise[0].get_noise_2d(p.x, p.z) * 0.02) / band_high
			var which := floori(level)
			stone = (bands[posmod(which, bands.size())] as Color).lerp(bands[posmod(which + 1, bands.size())], smoothstep(0.75, 1.0, level - which)).lerp(stone, 0.25)
		var bare_ := 1.0 - smoothstep(bare - 0.09, bare + 0.09, up + spot * 0.12)
		var cover := low
		if wood_to > 0.0:
			var edge := wood_to + rough * 0.035 + wide(p.x, p.z, 3.0) * 0.03 - 0.015
			cover = low.lerp(alp, smoothstep(0.02, wood_to, y))
			var trees := (1.0 - smoothstep(edge - 0.02, edge + 0.012, y)) * smoothstep(-0.15, 0.12, spot * 0.6 + rough * 0.6 + 0.12 + y * 1.5)
			var tree := wood.lightened(maxf(spot, 0.0) * 0.22).darkened(maxf(-spot, 0.0) * 0.35)
			cover = cover.lerp(tree, trees)
			bare_ *= 1.0 - trees * 0.55
		cover = Color(cover.r, cover.g, cover.b).lightened(clampf(spot * 0.12, 0.0, 0.2)).darkened(clampf(-spot * 0.15, 0.0, 0.2))
		var c := cover.lerp(stone, bare_)
		# Schutt sammelt sich in den Rinnen und darunter.
		var rubble := smoothstep(0.35, 0.9, wet) * (1.0 - smoothstep(0.55, 0.8, up)) * (0.75 if y > wood_to * 0.6 else 0.25)
		c = c.lerp(scree.darkened(maxf(-spot, 0.0) * 0.2), rubble * 0.65)
		bare_ = maxf(bare_, rubble * 0.7)
		if snow_from < 8.0:
			var line := snow_from + rough * 0.05 + (wide(p.x, p.z, 7.0) - 0.5) * 0.05
			var lies := smoothstep(line - 0.02, line + 0.05, y) * smoothstep(snow_hold - 0.08, snow_hold + 0.05, up + spot * 0.16 + clampf(hollow, 0.0, 0.5) * 0.35)
			c = c.lerp(snow.darkened(clampf(hollow * 0.1, 0.0, 0.1)), lies)
			bare_ *= 1.0 - lies
		share[0] = bare_
		return Color(c.r, c.g, c.b, 1.0)

	## Ausdünnen und mit den zusätzlichen Körpern zu einem Mesh fügen.
	func finish() -> ArrayMesh:
		var before := corners.size() / 3
		var kept := _thin(points, corners, budget)
		var map := {}
		var out := []
		out.resize(Mesh.ARRAY_MAX)
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var c := PackedColorArray()
		var u := PackedVector2Array()
		var w := PackedVector2Array()
		var idx := PackedInt32Array()
		for t in range(0, kept.size(), 3):
			var tri := [kept[t], kept[t + 1], kept[t + 2]]
			var face := (points[tri[2]] - points[tri[0]]).cross(points[tri[1]] - points[tri[0]])
			if face.dot(normals[tri[0]] + normals[tri[1]] + normals[tri[2]]) < 0.0:
				tri = [tri[0], tri[2], tri[1]]
			for i: int in tri:
				if not map.has(i):
					map[i] = v.size()
					v.append(points[i])
					n.append(normals[i])
					c.append(colors[i])
					u.append(uvs[i])
					w.append(uv2[i])
				idx.append(map[i])
		if extra:
			var more := extra.mesh().surface_get_arrays(0)
			var at: PackedVector3Array = more[Mesh.ARRAY_VERTEX]
			map.clear()
			for i: int in _thin(at, _seen(at, more[Mesh.ARRAY_NORMAL], more[Mesh.ARRAY_INDEX]), extra_budget):
				if not map.has(i):
					map[i] = v.size()
					v.append(at[i])
					n.append(more[Mesh.ARRAY_NORMAL][i])
					c.append(more[Mesh.ARRAY_COLOR][i])
					var q: Vector2 = more[Mesh.ARRAY_TEX_UV][i]
					u.append(q)
					w.append(Vector2(extra_haze, 1.0 if q.x > 1.5 and q.x < 2.5 else 0.0))
				idx.append(map[i])
		out[Mesh.ARRAY_VERTEX] = v
		out[Mesh.ARRAY_NORMAL] = n
		out[Mesh.ARRAY_COLOR] = c
		out[Mesh.ARRAY_TEX_UV] = u
		out[Mesh.ARRAY_TEX_UV2] = w
		out[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out, [], {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		for key: String in ["face", "float", "anim"]:
			m.set_meta(key, false)
		m.set_meta("sway", 0.0)
		m.set_meta("ferne", soft)
		m.set_meta("schichten", strata)
		if kept_old:
			m.set_meta("alt", extra.mesh().surface_get_arrays(0))
		print("%s: %d -> %d Dreiecke, Höhe %.2f" % [name, before, idx.size() / 3, m.get_aabb().end.y])
		return m


## Jeder Horizont hat seine eigene Packung, damit die Brille nur den geladenen Ring im Speicher hält.
## Vögel und die übrigen Hintergründe bleiben in horizont.res.
func _horizon_pack(kind: String) -> ModelPack:
	var own := "res://models/fels_horizont_%s.res" % kind
	return ResourceLoader.load(own if FileAccess.file_exists(own) else "res://models/horizont.res", "", ResourceLoader.CACHE_MODE_IGNORE)


func _keep_horizon(kind: String, mesh: ArrayMesh) -> void:
	var own := ModelPack.new()
	mesh.resource_name = "backdrop_" + kind
	own.meshes["backdrop_" + kind] = mesh
	ResourceSaver.save(own, "res://models/fels_horizont_%s.res" % kind, ResourceSaver.FLAG_COMPRESS)


func _horizons() -> void:
	var lands: Array[Land] = []
	for method in get_script().get_script_method_list():
		var name_: String = method.name
		if name_.begins_with("land_") and (only.is_empty() or name_.substr(5) in only):
			var land: Land = call(name_, _horizon_pack(name_.substr(5)))
			land.name = name_.substr(5)
			lands.append(land)
	if not lands.is_empty():
		WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(func(i: int) -> void: lands[i].build(), lands.size()))
	for land in lands:
		_keep_horizon(land.name, land.finish())
	for method in get_script().get_script_method_list():
		var name_: String = method.name
		if name_.begins_with("city_") and (only.is_empty() or name_.substr(5) in only):
			var kind := name_.substr(5)
			var town: ArrayMesh = call(name_)
			var before: Mesh = _horizon_pack(kind).meshes["backdrop_" + kind]
			for key in before.get_meta_list():
				town.set_meta(key, before.get_meta(key))
			_keep_horizon(kind, town)
			print("%s: %d Dreiecke, Kasten %s" % [kind, town.surface_get_array_index_len(0) / 3, town.get_aabb()])


## Stadt am Horizont: vorne Häuserzeilen, dahinter Türme, ganz hinten Umrisse im Dunst. Nur die Seiten zur Mitte hin.
class City:
	var b := M.new()
	var rng := RandomNumberGenerator.new()
	var walls: Array = []                ## Wandfarben
	var glass := Color("#5a7ea8")        ## dunkle Scheiben
	var lights: Array = []               ## Farben heller Fenster
	var lit := 0.3                       ## Anteil heller Fenster
	var shine := 0.0                     ## 0 leuchtet, sonst Glanz der hellen Fenster
	var haze := Color.WHITE
	var trim := Color.TRANSPARENT        ## Leuchtkanten
	var frame := Transform3D.IDENTITY

	func quad(p: Array, n: Vector3, low: Color, top: Color, gloss: float) -> void:
		var i := b.points.size()
		for k in 4:
			var c := low if k < 2 else top
			b.points.append(frame * (p[k] as Vector3))
			b.normals.append(frame.basis * n)
			b.colors.append(Color(c.r, c.g, c.b, gloss))
			b.uvs.append(Vector2(1, 0))
		# Godot zeichnet im Uhrzeigersinn gesehene Dreiecke.
		b.corners.append_array([i, i + 2, i + 1, i, i + 3, i + 2])

	## Seite eines Quaders: side 0 vorn, 1 rechts, 2 links. u quer, v hoch, out Abstand vor der Wand.
	func spot(side: int, x: float, z: float, wide: float, deep: float, u: float, y: float, out: float) -> Vector3:
		if side == 0:
			return Vector3(x + (u - 0.5) * wide, y, z + deep * 0.5 + out)
		if side == 1:
			return Vector3(x + wide * 0.5 + out, y, z - (u - 0.5) * deep)
		return Vector3(x - wide * 0.5 - out, y, z + (u - 0.5) * deep)

	func face(side: int, x: float, z: float, wide: float, deep: float, u0: float, u1: float, y0: float, y1: float, out: float, low: Color, top: Color, gloss: float) -> void:
		quad([spot(side, x, z, wide, deep, u0, y0, out), spot(side, x, z, wide, deep, u1, y0, out), spot(side, x, z, wide, deep, u1, y1, out), spot(side, x, z, wide, deep, u0, y1, out)],
			[Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(-1, 0, 0)][side], low, top, gloss)

	func block(x: float, z: float, wide: float, deep: float, y0: float, y1: float, c: Color) -> void:
		for side in 3:
			var t := c.darkened(0.0 if side == 0 else 0.16)
			face(side, x, z, wide, deep, 0.0, 1.0, y0, y1, 0.0, t.darkened(0.12), t.lightened(0.05), 1.0)
		quad([Vector3(x - wide * 0.5, y1, z + deep * 0.5), Vector3(x + wide * 0.5, y1, z + deep * 0.5), Vector3(x + wide * 0.5, y1, z - deep * 0.5), Vector3(x - wide * 0.5, y1, z - deep * 0.5)], Vector3.UP, c.lightened(0.12), c.lightened(0.12), 1.0)

	## Geschoss mit Fenstern. kind 0 Bänder mit Pfosten, 1 einzelne Fenster, 2 senkrechte Glasbahnen.
	func storey(x: float, z: float, wide: float, deep: float, y0: float, y1: float, c: Color, kind: int, detail: float) -> void:
		block(x, z, wide, deep, y0, y1, c)
		var out := 0.0009
		var floor_ := 0.0105 / detail
		var rows := maxi(2, int((y1 - y0) / floor_))
		var plain := detail < 0.7
		if plain and kind == 1:
			kind = 0
		for side in 3:
			var span := wide if side == 0 else deep
			var cols := maxi(3, int(span / (0.0075 / detail)))
			var share := lit * (0.6 if plain else 0.8) * (1.0 if side == 0 else 0.7)
			var pane := glass.darkened(0.0 if side == 0 else 0.15)
			if kind == 2:
				for k in cols:
					face(side, x, z, wide, deep, (k + 0.18) / cols, (k + 0.82) / cols, y0 + 0.004, y1 - 0.005, out, pane.darkened(0.15), pane.lightened(0.14), 0.45)
			for r in rows:
				var low := y0 + (r + 0.24) * (y1 - y0) / rows
				var high := y0 + (r + 0.8) * (y1 - y0) / rows
				if kind == 0 and (side == 0 or not plain):
					face(side, x, z, wide, deep, 0.05, 0.95, low, high, out, pane.darkened(0.08), pane.lightened(0.08), 0.45)
				for k in cols:
					var bright := rng.randf() < share
					if kind == 1 or bright:
						var tone: Color = lights[rng.randi() % lights.size()] if bright else pane
						var from := 0.05 + 0.9 * (k + 0.17) / cols
						var to := 0.05 + 0.9 * (k + 0.83) / cols
						if kind == 2:
							from = (k + 0.18) / cols
							to = (k + 0.82) / cols
						face(side, x, z, wide, deep, from, to, low, high, out * 1.7, tone.darkened(0.15), tone, shine if bright else 0.45)
			# Pfeiler gliedern die Wand, Simse trennen die Geschosse.
			if kind == 0 and not plain:
				for k in range(0, cols + 1, 2):
					face(side, x, z, wide, deep, 0.05 + 0.9 * k / cols - 0.01, 0.05 + 0.9 * k / cols + 0.01, y0, y1, out * 2.6, c.darkened(0.05), c.lightened(0.1), 1.0)
		block(x, z, wide * 1.05 + 0.003, deep * 1.05 + 0.003, y1 - 0.0025, y1 + 0.002, c.lightened(0.1))
		if trim.a > 0.0 and rng.randf() < 0.55:
			var tube: Color = lights[rng.randi() % lights.size()]
			for u: float in [0.0, 0.975]:
				face(0, x, z, wide, deep, u, u + 0.025, y0, y1, out * 3.0, tube, tube, 0.0)
			face(0, x, z, wide * 1.05, deep * 1.05, 0.0, 1.0, y1 - 0.0018, y1 + 0.0012, out * 3.0, tube, tube, 0.0)

	## Ganzes Haus mit Rücksprüngen und Dachaufbauten.
	func house(at: float, r: float, wide: float, deep: float, high: float, detail: float, mist: float) -> void:
		frame = Transform3D(Basis(Vector3.UP, -at - PI / 2.0 + rng.randf_range(-0.12, 0.12)), Vector3(cos(at) * r, 0.0, sin(at) * r))
		var first := b.colors.size()
		var c: Color = (walls[rng.randi() % walls.size()] as Color).lightened(rng.randf_range(0.0, 0.08))
		var kind := rng.randi() % 3
		var y := 0.0
		var w := wide
		var d := deep
		# Sockel mit Ladenzeile
		block(0, 0, w * 1.08, d * 1.08, 0.0, 0.013, c.darkened(0.2))
		y = 0.013
		var steps := 1 if high < 0.12 else rng.randi_range(2, 4)
		var left := high - y
		var x := 0.0
		for s in steps:
			var part := left if s == steps - 1 else left * rng.randf_range(0.42, 0.66)
			storey(x, 0, w, d, y, y + part, c, kind, detail)
			y += part
			left -= part
			if s < steps - 1:
				var less := rng.randf_range(0.66, 0.86)
				x += (w - w * less) * rng.randf_range(-0.35, 0.35)
				w *= less
				d *= rng.randf_range(0.7, 0.88)
		var top := c.darkened(0.4 if trim.a > 0.0 else 0.08)
		match rng.randi() % 5 if high > 0.12 else 4:
			0: # Pyramidendach
				var peak := Vector3(x, y + w * rng.randf_range(0.5, 1.1), 0)
				for side in 3:
					var p := spot(side, x, 0, w, d, 0.0, y, 0.0)
					var q := spot(side, x, 0, w, d, 1.0, y, 0.0)
					var n: Vector3 = [Vector3(0, 0.5, 1), Vector3(1, 0.5, 0), Vector3(-1, 0.5, 0)][side].normalized()
					quad([p, q, peak, peak], n, top.darkened(0.1), top.lightened(0.15), 1.0)
				mast(peak - Vector3(0, 0.004, 0), 0.03)
			1: # Stufenkrone mit Nadel
				for k in 3:
					block(x, 0, w * (0.72 - 0.2 * k), d * (0.72 - 0.2 * k), y, y + 0.009, top.lightened(0.05 * k))
					y += 0.009
				mast(Vector3(x, y, 0), 0.055)
			2: # Schräges Glasdach
				var h := w * 0.5
				quad([Vector3(x - w / 2, y, d / 2), Vector3(x + w / 2, y, d / 2), Vector3(x + w / 2, y + h, -d / 2), Vector3(x - w / 2, y + 0.3 * h, -d / 2)], Vector3(0, 0.7, 0.7), glass, glass.lightened(0.2), 1.0)
				quad([Vector3(x + w / 2, y, d / 2), Vector3(x + w / 2, y, -d / 2), Vector3(x + w / 2, y + h, -d / 2), Vector3(x + w / 2, y, d / 2)], Vector3.RIGHT, top, top, 1.0)
			3: # Rundes Dach
				var arc := 7
				for k in arc:
					var p := Vector2(-cos(PI * k / arc), sin(PI * k / arc)) * w * 0.5
					var q := Vector2(-cos(PI * (k + 1) / arc), sin(PI * (k + 1) / arc)) * w * 0.5
					var n := Vector3(p.x + q.x, p.y + q.y, 0).normalized()
					quad([Vector3(x + p.x, y + p.y * 0.7, d / 2), Vector3(x + q.x, y + q.y * 0.7, d / 2), Vector3(x + q.x, y + q.y * 0.7, -d / 2), Vector3(x + p.x, y + p.y * 0.7, -d / 2)], n, top, top.lightened(0.15), 1.0)
					quad([Vector3(x + p.x, y, d / 2), Vector3(x + q.x, y, d / 2), Vector3(x + q.x, y + q.y * 0.7, d / 2), Vector3(x + p.x, y + p.y * 0.7, d / 2)], Vector3.BACK, glass, glass.lightened(0.2), 0.45)
				mast(Vector3(x, y + w * 0.34, 0), 0.025)
			_: # Flachdach mit Brüstung, Aufzugshaus, Wassertank und Lüftern
				block(x - w * 0.2, -d * 0.1, w * 0.3, d * 0.3, y, y + 0.012, top)
				block(x + w * 0.12, 0, w * 0.14, d * 0.14, y, y + 0.006, top.lightened(0.15))
				if rng.randf() < 0.6:
					var at_ := Vector3(x + w * 0.28, y, d * 0.1)
					for leg: float in [-1.0, 1.0]:
						block(at_.x + leg * 0.0035, at_.z, 0.0012, 0.0012, y, y + 0.008, top.darkened(0.3))
					for k in 6:
						var a := PI * k / 6.0
						var e := PI * (k + 1) / 6.0
						var n := Vector3(cos((a + e) / 2), 0, sin((a + e) / 2))
						var p := at_ + Vector3(cos(e), 0, sin(e)) * 0.0055
						var q := at_ + Vector3(cos(a), 0, sin(a)) * 0.0055
						quad([p + Vector3(0, 0.007, 0), q + Vector3(0, 0.007, 0), q + Vector3(0, 0.016, 0), p + Vector3(0, 0.016, 0)], n, top.darkened(0.2), top, 1.0)
						quad([p + Vector3(0, 0.016, 0), q + Vector3(0, 0.016, 0), at_ + Vector3(0, 0.021, 0), at_ + Vector3(0, 0.021, 0)], (n + Vector3.UP).normalized(), top.darkened(0.1), top.lightened(0.1), 1.0)
				if high > 0.2:
					mast(Vector3(x - w * 0.2, y + 0.012, 0), 0.04)
		# Unten und hinten liegt Dunst.
		for i in range(first, b.colors.size()):
			var veil := clampf(mist + 0.3 * (1.0 - smoothstep(0.0, 0.1, b.points[i].y)), 0.0, 0.9)
			var tone := b.colors[i]
			var mixed := tone.lerp(haze, veil * (0.5 if tone.a < 0.1 else 1.0))
			b.colors[i] = Color(mixed.r, mixed.g, mixed.b, tone.a)

	func mast(at: Vector3, high: float) -> void:
		var c := Color("#6a6a78")
		for k in 3:
			var w := 0.0022 - 0.0006 * k
			block(at.x, at.z, w, w, at.y + high * k / 3.0, at.y + high * (k + 1) / 3.0, c)
		face(0, at.x, at.z, 0.004, 0.004, 0.0, 1.0, at.y + high, at.y + high + 0.004, 0.0, Color("#ff4a3a"), Color("#ff6a50"), 0.0)

	func row(r: float, from: float, to: float, low: float, high: float, gap: float, detail: float, mist: float) -> void:
		var at := 0.0
		while at < TAU - 0.03:
			var wide := rng.randf_range(from, to)
			var up := lerpf(low, high, pow(rng.randf(), 1.8)) * (0.72 + 0.5 * absf(sin(at * 1.5 + r * 9.0)))
			at += (wide * 0.5 + 0.004) / r
			house(at, r + rng.randf_range(-0.02, 0.02), wide, wide * rng.randf_range(0.7, 1.0), up, detail, mist)
			at += (wide * 0.5 + gap * rng.randf_range(0.2, 1.8)) / r


func _city(seed_: int, walls: Array, glass: Color, lights: Array, lit: float, shine: float, haze: Color, trim: Color) -> ArrayMesh:
	var c := City.new()
	c.rng.seed = seed_
	c.walls = walls
	c.glass = glass
	c.lights = lights
	c.lit = lit
	c.shine = shine
	c.haze = haze
	c.trim = trim
	c.row(0.97, 0.05, 0.1, 0.035, 0.12, 0.05, 0.95, 0.0)
	c.row(1.09, 0.055, 0.1, 0.13, 0.42, 0.09, 0.8, 0.1)
	c.row(1.21, 0.06, 0.11, 0.12, 0.46, 0.03, 0.55, 0.4)
	return c.b.mesh()


func city_skyline_neon() -> ArrayMesh:
	return _city(5, [Color("#1c1a4e"), Color("#2a1f66"), Color("#16285c"), Color("#33206a")], Color("#101238"), [Color("#5ae8ff"), Color("#a87aff"), Color("#ffe45a"), Color("#ff5ac8")], 0.3, 0.0, Color("#3c1a7c"), Color.WHITE)


func city_skyline_abend() -> ArrayMesh:
	return _city(9, [Color("#7a5a92"), Color("#8c6aa0"), Color("#68528c"), Color("#9a7098")], Color("#4a3c70"), [Color("#ffd88a"), Color("#ffb86a"), Color("#ffe6b0")], 0.34, 0.05, Color("#c890b8"), Color.TRANSPARENT)


func city_skyline_tag() -> ArrayMesh:
	return _city(14, [Color("#c8b8a8"), Color("#a8b4c4"), Color("#b88a74"), Color("#d8d4cc"), Color("#8a9cb4")], Color("#5a80a8"), [Color("#cfe6f8"), Color("#a8d0ee"), Color("#ffe8b0")], 0.22, 0.4, Color("#c4d4e8"), Color.TRANSPARENT)


## Hafen: Lagerhäuser, Silos, Portalkräne mit Fachwerk und Schiffe mit Containerstapeln.
func city_hafen() -> ArrayMesh:
	var c := City.new()
	c.rng.seed = 22
	c.walls = [Color("#9ab0c4"), Color("#b8c4cc"), Color("#a89c94"), Color("#8aa0b8")]
	c.glass = Color("#5f82a4")
	c.lights = [Color("#d8ecff"), Color("#ffe8b0")]
	c.lit = 0.2
	c.shine = 0.4
	c.haze = Color("#c8d8e6")
	c.row(1.12, 0.06, 0.13, 0.03, 0.13, 0.09, 0.7, 0.15)
	c.row(1.22, 0.06, 0.1, 0.06, 0.26, 0.12, 0.4, 0.42)
	var paints := [Color("#d85a4a"), Color("#e8b84a"), Color("#4a7ac0")]
	for i in 9:
		var at := TAU * (i + 0.3 + 0.3 * sin(i * 5.0)) / 9.0
		c.frame = Transform3D(Basis(Vector3.UP, -at - PI / 2.0 + 0.5 * sin(i * 3.0)), Vector3(cos(at), 0, sin(at)) * 1.03)
		_crane(c, paints[i % 3])
	for i in 5:
		var at := TAU * (i + 0.85) / 5.0
		c.frame = Transform3D(Basis(Vector3.UP, -at - PI / 2.0 + 0.25 * sin(i * 2.0)), Vector3(cos(at), 0, sin(at)) * 0.95)
		_ship(c, paints[(i + 1) % 3])
	return c.b.mesh()


func _crane(c: City, tone: Color) -> void:
	var high := 0.2
	var from := c.b.points.size()
	for x: float in [-0.045, 0.045]:
		for z: float in [-0.03, 0.03]:
			c.block(x, z, 0.007, 0.007, 0.0, high, tone)
		c.block(x, 0, 0.005, 0.06, high * 0.42, high * 0.42 + 0.006, tone)
		c.block(x, 0, 0.012, 0.075, 0.0, 0.008, tone.darkened(0.4))
	for z: float in [-0.03, 0.03]:
		c.block(0, z, 0.09, 0.005, high * 0.42, high * 0.42 + 0.007, tone)
		_strut(c, Vector3(-0.045, high * 0.45, z), Vector3(0.045, high * 0.97, z), tone)
		_strut(c, Vector3(0.045, high * 0.45, z), Vector3(-0.045, high * 0.97, z), tone)
	# Ausleger als Fachwerk
	for y: float in [high, high + 0.016]:
		c.block(0.05, 0.012, 0.36, 0.003, y, y + 0.004, tone)
		c.block(0.05, -0.012, 0.36, 0.003, y, y + 0.004, tone)
	for k in 14:
		var x := -0.13 + 0.36 * k / 14.0
		_strut(c, Vector3(x, high + (0.002 if k % 2 == 0 else 0.018), 0.012), Vector3(x + 0.36 / 14.0, high + (0.018 if k % 2 == 0 else 0.002), 0.012), tone)
	c.block(0.0, 0, 0.007, 0.02, high, high + 0.075, tone)
	_strut(c, Vector3(0, high + 0.074, 0), Vector3(0.21, high + 0.02, 0), tone.darkened(0.2))
	_strut(c, Vector3(0, high + 0.074, 0), Vector3(0.11, high + 0.02, 0), tone.darkened(0.2))
	_strut(c, Vector3(0, high + 0.074, 0), Vector3(-0.12, high + 0.02, 0), tone.darkened(0.2))
	c.block(-0.09, 0, 0.05, 0.03, high + 0.02, high + 0.045, Color("#e8ecf0"))
	c.block(0.12, 0, 0.018, 0.02, high - 0.014, high, Color("#e8ecf0"))
	c.block(0.125, 0, 0.0015, 0.0015, high - 0.1, high - 0.014, Color("#40485a"))
	c.block(0.125, 0, 0.034, 0.014, high - 0.115, high - 0.1, Color("#4a9a6a"))
	_veil(c, from, 0.12)


func _strut(c: City, p: Vector3, q: Vector3, tone: Color) -> void:
	var n := (q - p).cross(Vector3.BACK).normalized() * 0.0016
	c.quad([p - n, q - n, q + n, p + n], Vector3.BACK, tone, tone, 1.0)
	c.quad([p + n, q + n, q - n, p - n], Vector3.FORWARD, tone, tone, 1.0)


func _ship(c: City, tone: Color) -> void:
	var from := c.b.points.size()
	var length := 0.26
	# Rumpf mit geschwungenem Bug, unten rot abgesetzt
	var steps := 12
	for band: Array in [[0.0, 0.012, 0.86, 0.92, Color("#8a3a34")], [0.012, 0.042, 0.92, 1.0, tone.darkened(0.35)]]:
		for k in steps:
			var spots := []
			for corner: Vector2 in [Vector2(k, 0), Vector2(k + 1, 0), Vector2(k + 1, 1), Vector2(k, 1)]:
				var u := corner.x / steps
				var stretch: float = lerpf(band[2], band[3], corner.y)
				var bulge := 0.022 * (1.0 - pow(maxf(u - 0.7, 0.0) / 0.3, 2.0)) * smoothstep(-0.12, 0.06, u)
				spots.append(Vector3((u - 0.5) * length * stretch, lerpf(band[0], band[1] + (0.012 * pow(maxf(u - 0.75, 0.0) / 0.25, 2.0) if band[0] > 0.0 else 0.0), corner.y), bulge))
			c.quad(spots, Vector3(0.0, 0, 1), band[4], (band[4] as Color).lightened(0.1), 0.6)
	c.block(-0.095, 0, 0.026, 0.034, 0.04, 0.088, Color("#eef2f4"))
	for r in 3:
		c.face(0, -0.095, 0, 0.026, 0.034, 0.1, 0.9, 0.054 + r * 0.011, 0.06 + r * 0.011, 0.001, c.glass, c.glass, 0.4)
	c.block(-0.108, 0, 0.01, 0.014, 0.088, 0.104, tone)
	var boxes := [Color("#c84a3a"), Color("#3a7ab8"), Color("#e0a83a"), Color("#4a9a5a"), Color("#d8d8d8"), Color("#8a5a9a")]
	for k in 8:
		for level in c.rng.randi_range(2, 4):
			c.block(-0.066 + k * 0.0225, 0.004, 0.0205, 0.03, 0.042 + level * 0.0105, 0.052 + level * 0.0105, boxes[c.rng.randi() % 6])
	_veil(c, from, 0.08)


func _veil(c: City, from: int, share: float) -> void:
	for i in range(from, c.b.colors.size()):
		var tone := c.b.colors[i]
		c.b.colors[i] = Color(lerpf(tone.r, c.haze.r, share), lerpf(tone.g, c.haze.g, share), lerpf(tone.b, c.haze.b, share), tone.a)


## Sanfter Anstieg am inneren Rand, damit nichts in die Landschaft ragt.
static func rise(r: float) -> float:
	return smoothstep(0.93, 1.04, r)


## Bergkette: Vorberge, Hauptkamm, Hinterkamm.
static func range_(l: Land, x: float, z: float, r: float, front: float, main: float, back: float) -> float:
	var g := l.ridge(x, z)
	var peak := 0.45 + 0.75 * l.wide(x, z)
	var a := Land.bump(r, 1.05, 0.13) * front * (0.35 + 0.9 * l.wide(x * 1.7, z * 1.7, 4.0)) * (0.75 + 0.4 * g)
	var b := Land.bump(r, 1.2, 0.21) * main * peak * (0.42 + 0.75 * g)
	var c := Land.bump(r, 1.33, 0.18) * back * (0.4 + 0.8 * l.wide(x, z, 12.0)) * (0.45 + 0.7 * l.ridge(x, z, 0.8, 21.0))
	return maxf(maxf(a, b), c) * rise(r) + minf(a, b) * 0.35 + l.fine(x, z) * 0.006 * rise(r) - 0.02 * (1.0 - rise(r))


func land_alpen(_p: ModelPack) -> Land:
	var l := Land.new(3)
	l.height = func(x: float, z: float, r: float, _a: float) -> float: return range_(l, x, z, r, 0.14, 0.4, 0.5)
	l.rock = [Color("#454a58"), Color("#8b8c94")]
	l.low = Color("#7cb050")
	l.wood_to = 0.17
	l.wood = Color("#2c5638")
	l.alp = Color("#93a860")
	l.snow_from = 0.21
	l.snow_hold = 0.33
	l.haze = [0.0, 0.15]
	l.budget = 34000
	return l


func land_berge_schnee(_p: ModelPack) -> Land:
	var l := Land.new(8)
	l.height = func(x: float, z: float, r: float, _a: float) -> float: return range_(l, x, z, r, 0.15, 0.4, 0.5)
	l.rock = [Color("#3f4a66"), Color("#7d8aa4")]
	l.low = Color("#eef4ff")
	l.wood_to = 0.12
	l.wood = Color("#3b5a62")
	l.alp = Color("#f4f8ff")
	l.scree = Color("#c8d4e8")
	l.snow = Color("#fbfdff")
	l.snow_from = 0.02
	l.snow_hold = 0.36
	l.soft = 5.0
	l.haze = [0.0, 0.14]
	l.budget = 34000
	return l


func land_berge_nacht(_p: ModelPack) -> Land:
	var l := Land.new(15)
	l.height = func(x: float, z: float, r: float, _a: float) -> float: return range_(l, x, z, r, 0.15, 0.4, 0.48)
	l.rock = [Color("#2a3a68"), Color("#50659c")]
	l.low = Color("#8aa4e0")
	l.wood_to = 0.11
	l.wood = Color("#1c3252")
	l.alp = Color("#9ab4ec")
	l.scree = Color("#6a84c0")
	l.snow = Color("#c4d8ff")
	l.snow_from = 0.06
	l.snow_hold = 0.36
	l.soft = 5.0
	l.haze = [0.0, 0.14]
	return l


func land_berge_herbst(_p: ModelPack) -> Land:
	var l := Land.new(21)
	l.height = func(x: float, z: float, r: float, _a: float) -> float: return range_(l, x, z, r, 0.17, 0.33, 0.4)
	l.rock = [Color("#6e625e"), Color("#a8968a")]
	l.low = Color("#b88a3c")
	l.alp = Color("#a8904c")
	l.soft = 11.0
	l.tint = func(s: Land, p: Vector3, up: float, wet: float, hollow: float, spot: float, share: Array) -> Color:
		var c := s.paint(p, up, wet, hollow, spot, share)
		# Mischwald in Flecken aus Rot, Orange, Gold und dunklen Tannen.
		var edge := 0.24 + s.fine(p.x, p.z) * 0.05
		var trees: float = (1.0 - smoothstep(edge - 0.03, edge + 0.02, p.y)) * (1.0 - share[0] * 0.8)
		var mix_ := s.noise[3].get_noise_3d(p.x, 3.0, p.z) * 0.9 + s.fine(p.x * 1.4, p.z * 1.4) * 0.5 + 0.5
		var tones := [Color("#8a3018"), Color("#c25a1c"), Color("#d8902c"), Color("#c87420"), Color("#4c5a30"), Color("#a84018")]
		var tone: Color = tones[clampi(int(mix_ * 6.0), 0, 5)]
		return c.lerp(tone, trees * 0.9)
	l.haze = [0.0, 0.16]
	return l


func land_huegel(_p: ModelPack) -> Land:
	var l := Land.new(30)
	l.height = func(x: float, z: float, r: float, _a: float) -> float: return _hills(l, x, z, r, 0.14, 0.24, 0.32)
	l.tint = _fields.bind([Color("#7fb648"), Color("#a8c85a"), Color("#c8bc62"), Color("#6aa840")], Color("#35652f"), 0.2)
	l.rock = [Color("#7a746c"), Color("#aaa294")]
	l.bare = 0.4
	l.drops = 22000
	l.haze = [0.0, 0.17]
	return l


func land_huegel_nacht(_p: ModelPack) -> Land:
	var l := Land.new(31)
	l.height = func(x: float, z: float, r: float, _a: float) -> float: return _hills(l, x, z, r, 0.15, 0.27, 0.35)
	l.tint = _fields.bind([Color("#2f4f72"), Color("#3a5a86"), Color("#41497e"), Color("#2c5670")], Color("#1f2f54"), 0.6)
	l.rock = [Color("#38406a"), Color("#5a6296")]
	l.bare = 0.46
	l.drops = 30000
	l.haze = [0.0, 0.15]
	return l


func land_flachland(_p: ModelPack) -> Land:
	var l := Land.new(33)
	l.height = func(x: float, z: float, r: float, _a: float) -> float: return _hills(l, x, z, r, 0.035, 0.06, 0.12)
	l.tint = _fields.bind([Color("#8abb52"), Color("#d8c860"), Color("#e07a8a"), Color("#a8c860"), Color("#e8b84a"), Color("#b88ad0")], Color("#3c6a34"), 0.12)
	l.bare = 0.2
	l.drops = 6000
	l.budget = 16000
	l.haze = [0.0, 0.17]
	l.kept_old = true
	l.extra = old_parts(_p, "flachland", 0.16)
	return l


static func _hills(l: Land, x: float, z: float, r: float, front: float, main: float, back: float) -> float:
	var g := 1.0 - absf(l.noise[1].get_noise_2d(x * 0.6, z * 0.6))
	var a := Land.bump(r, 1.06, 0.13) * front * (0.35 + l.wide(x * 1.9, z * 1.9, 2.0))
	var b := Land.bump(r, 1.2, 0.17) * main * (0.4 + 0.8 * l.wide(x * 1.4, z * 1.4)) * (0.8 + 0.25 * g)
	var c := Land.bump(r, 1.36, 0.16) * back * (0.55 + 0.6 * l.wide(x, z, 14.0)) * (0.75 + 0.3 * l.ridge(x, z, 0.7))
	return maxf(maxf(a, b), c) * rise(r) + minf(a, b) * 0.4 + l.fine(x, z) * 0.004 * rise(r) - 0.02 * (1.0 - rise(r))


## Hügelland: Felder in Streifen und Flicken, Hecken dazwischen, Wälder auf den Kuppen.
func _fields(s: Land, p: Vector3, up: float, wet: float, hollow: float, spot: float, share: Array, tones: Array, wood: Color, woods: float) -> Color:
	s.low = tones[0]
	var c := s.paint(p, up, wet, hollow, spot, share)
	var a := atan2(p.z, p.x) * 34.0 + s.fine(p.x, p.z) * 0.8
	var b := Vector2(p.x, p.z).length() * 24.0 + s.wide(p.x, p.z) * 3.0
	var cell := Vector2(floorf(a), floorf(b))
	var pick := fposmod(sin(cell.x * 12.9 + cell.y * 78.2) * 437.5, 1.0)
	var edge := minf(minf(a - cell.x, cell.x + 1.0 - a), minf(b - cell.y, cell.y + 1.0 - b))
	var field: Color = tones[int(pick * tones.size()) % tones.size()]
	field = field.lerp(wood, (1.0 - smoothstep(0.05, 0.16, edge)) * 0.8)
	c = c.lerp(field, (1.0 - share[0]) * 0.85)
	var trees := smoothstep(0.48, 0.58, s.wide(p.x * 2.6, p.z * 2.6, 8.0) + woods * 0.5 + spot * 0.12 + p.y * 0.35)
	return c.lerp(wood.lightened(maxf(spot, 0.0) * 0.25).darkened(maxf(-spot, 0.0) * 0.3), trees * (1.0 - share[0] * 0.6))


func land_dschungel(_p: ModelPack) -> Land:
	var l := Land.new(37)
	l.height = func(x: float, z: float, r: float, _a: float) -> float:
		var g := range_(l, x, z, r, 0.15, 0.3, 0.38)
		# Kalkwände: Stufen mit steilen Kanten.
		var step := 0.085
		var k := g / step
		return lerpf(g, (floorf(k) + smoothstep(0.55, 0.95, k - floorf(k))) * step, 0.55 * rise(r))
	l.rock = [Color("#6c6a54"), Color("#a8a184")]
	l.low = Color("#5c9a40")
	l.wood_to = 0.6
	l.wood = Color("#2f6e34")
	l.alp = Color("#6aa84a")
	l.bare = 0.4
	l.strata = 0.6
	l.haze = [0.0, 0.17]
	return l


func land_fuji(_p: ModelPack) -> Land:
	var l := Land.new(41)
	l.height = func(x: float, z: float, r: float, a: float) -> float:
		var g := _hills(l, x, z, r, 0.1, 0.17, 0.17)
		var d := Land.off(a, r, -PI / 2.0, 1.3)
		var away := d.length()
		var cone := 0.5 * pow(clampf(1.0 - away / 0.52, 0.0, 1.0), 1.75) * (1.0 + 0.05 * l.fine(x, z))
		# Der Gipfel ist ein Krater mit ausgefranstem Rand.
		cone = minf(cone, 0.4 + 0.012 * l.fine(x * 2.0, z * 2.0) + maxf(0.0, 0.012 - absf(away - 0.05) * 0.3))
		return maxf(g, cone * rise(r)) + minf(g, cone) * 0.3
	l.rock = [Color("#5c6488"), Color("#8890b0")]
	l.scree = Color("#7a80a4")
	l.low = Color("#8cc070")
	l.wood_to = 0.15
	l.wood = Color("#3a6a4a")
	l.alp = Color("#8a94a8")
	l.snow_from = 0.27
	l.snow_hold = 0.3
	l.bare = 0.62
	l.haze = [0.0, 0.12]
	l.tint = func(s: Land, p: Vector3, up: float, wet: float, hollow: float, spot: float, share: Array) -> Color:
		var c := s.paint(p, up, wet, hollow, spot, share)
		# Blühende Kirschhaine in den Tälern.
		var bloom := smoothstep(0.15, 0.4, s.fine(p.x * 1.7, p.z * 1.7) + spot * 0.4) * (1.0 - smoothstep(0.08, 0.14, p.y))
		return c.lerp(Color("#f0b4cc").darkened(maxf(-spot, 0.0) * 0.3), bloom * 0.85)
	return l


func land_inseln(_p: ModelPack) -> Land:
	var l := Land.new(44)
	var spots: Array[Vector4] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for i in 11:
		spots.append(Vector4(TAU * (i + rng.randf_range(-0.3, 0.3)) / 11.0, rng.randf_range(1.02, 1.3), rng.randf_range(0.07, 0.17), rng.randf_range(0.09, 0.2)))
	l.height = func(x: float, z: float, r: float, a: float) -> float:
		var best := -0.05
		for s in spots:
			var d := Land.off(a, r, s.x, s.y)
			var away := d.length() / s.z + l.fine(x * 0.7, z * 0.7) * 0.45
			if away < 1.4:
				var body := clampf(1.0 - away, -0.4, 1.0)
				# Strand, Klippe, dann Berg
				var top := s.w * (0.22 * smoothstep(0.1, 0.24, body) + 0.85 * pow(maxf(body, 0.0), 1.1) * (0.55 + 0.6 * l.ridge(x, z, 1.8)))
				best = maxf(best, top + body * 0.05 - 0.002)
		return best
	l.rock = [Color("#7d7468"), Color("#b8a890")]
	l.low = Color("#f0dcae")
	l.wood_to = 0.5
	l.wood = Color("#3a7c3c")
	l.alp = Color("#7ab452")
	l.bare = 0.46
	l.drops = 26000
	l.budget = 22000
	l.haze = [0.0, 0.15]
	l.tint = func(s: Land, p: Vector3, up: float, wet: float, hollow: float, spot: float, share: Array) -> Color:
		var c := s.paint(p, up, wet, hollow, spot, share)
		var beach := 1.0 - smoothstep(0.024, 0.032, p.y + spot * 0.006)
		share[0] *= 1.0 - beach * 0.6
		return c.lerp(Color("#f2deb2"), beach * (0.9 if up > 0.6 else 0.3))
	return l


func land_eisberge(_p: ModelPack) -> Land:
	var l := Land.new(47)
	var spots: Array[Vector4] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 16:
		spots.append(Vector4(TAU * (i + rng.randf_range(-0.35, 0.35)) / 16.0, rng.randf_range(1.0, 1.28), rng.randf_range(0.05, 0.13), rng.randf_range(0.08, 0.26)))
	l.height = func(x: float, z: float, r: float, a: float) -> float:
		# Schelfeis mit Abbruchkante im Hintergrund
		var best := lerpf(-0.03, 0.1 + 0.05 * l.wide(x, z), smoothstep(0.0, 0.018, r - 1.3 + l.fine(x * 0.5, z * 0.5) * 0.1))
		for i in spots.size():
			var s := spots[i]
			var d := Land.off(a, r, s.x, s.y).rotated(i * 1.7)
			if d.length() > s.z * 1.8:
				continue
			d.y *= 1.4
			var away := maxf(absf(d.x), maxf(absf(d.x * 0.5 + d.y * 0.86), absf(d.x * 0.5 - d.y * 0.86))) / s.z + l.fine(x, z) * 0.22
			var lean := 0.65 + 0.4 * d.x / s.z + 0.35 * l.ridge(x, z, 2.2, i)
			best = maxf(best, minf(s.w * lean, (1.0 - away) * s.w * 5.0) - 0.004)
		return best
	l.drops = 9000
	l.budget = 24000
	l.soft = 5.0
	l.strata = 0.4
	l.haze = [0.0, 0.12]
	l.tint = func(s: Land, p: Vector3, up: float, _wet: float, hollow: float, spot: float, share: Array) -> Color:
		var wall := 1.0 - smoothstep(0.45, 0.75, up + spot * 0.15)
		share[0] = wall
		var band := 0.5 + 0.5 * sin(p.y * 260.0 + s.fine(p.x, p.z) * 9.0)
		var blue := Color("#4a9cd8").lerp(Color("#bfe6fa"), clampf(p.y * 4.5 + 0.12 + band * 0.18 + spot * 0.5 - hollow * 0.6, 0.0, 1.0))
		var c := Color("#f6fbff").lerp(blue, wall)
		return c.lerp(Color("#2f86b8"), (1.0 - smoothstep(0.004, 0.016, p.y)) * 0.7)
	return l


func land_canyon(_p: ModelPack) -> Land:
	var l := Land.new(52)
	var spots: Array[Vector4] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	for i in 20:
		spots.append(Vector4(TAU * (i + rng.randf_range(-0.35, 0.35)) / 20.0, rng.randf_range(1.03, 1.3), rng.randf_range(0.035, 0.13), rng.randf_range(0.14, 0.31)))
	l.height = func(x: float, z: float, r: float, a: float) -> float:
		var rough := l.fine(x, z) * 0.35 + l.noise[3].get_noise_2d(x, z) * 0.12
		var best := 0.02 * l.wide(x * 2.0, z * 2.0) * rise(r) - 0.02 * (1.0 - rise(r))
		# Hochebene ganz hinten
		best = maxf(best, _mesa((r - 1.33) / 0.09 + rough * 0.8 + (l.wide(x, z) - 0.4) * 0.6, 0.17 + 0.06 * l.wide(x, z, 6.0)))
		for s in spots:
			var away := Land.off(a, r, s.x, s.y).length()
			if away < s.z * 2.6:
				best = maxf(best, _mesa((s.z - away) / 0.075 + rough, s.w))
		return best * lerpf(0.4, 1.0, rise(r))
	l.rock = [Color("#a4532e"), Color("#d88a54")]
	l.bands = [Color("#a8492a"), Color("#c8683a"), Color("#e2a06a"), Color("#b85630"), Color("#8e3d26"), Color("#d98a52"), Color("#eac090")]
	l.band_high = 0.021
	l.low = Color("#d89a62")
	l.scree = Color("#c07848")
	l.bare = 0.66
	l.strata = 1.0
	l.soft = 4.0
	l.drops = 16000
	l.haze = [0.0, 0.16]
	return l


## Tafelberg: Schuttkegel unten, dann senkrechte Stufen. t = 0 am Rand, wächst nach innen.
static func _mesa(t: float, high: float) -> float:
	var skirt := clampf(t + 1.0, 0.0, 1.0)
	return high * (0.4 * skirt * skirt + 0.26 * smoothstep(0.0, 0.12, t) + 0.08 * smoothstep(0.12, 0.42, t) + 0.22 * smoothstep(0.42, 0.52, t) + 0.04 * smoothstep(0.5, 1.2, t))


func land_duenen(_p: ModelPack) -> Land:
	var l := Land.new(57)
	l.height = func(x: float, z: float, r: float, _a: float) -> float: return _dunes(l, x, z, r, 0.15)
	l.drops = 0
	l.budget = 22000
	l.soft = 4.0
	l.haze = [0.0, 0.16]
	l.tint = _sand
	return l


## Dünen: scharfe, geschwungene Kämme mit flacher Luv- und steiler Leeseite.
static func _dunes(l: Land, x: float, z: float, r: float, high: float) -> float:
	var sum := 0.0
	for i in 2:
		var size := [1.0, 2.3][i] as float
		var bend := l.noise[0].get_noise_3d(x * 1.3 * size, i * 7.0, z * 1.3 * size)
		var t := fposmod((x * 3.1 + z * 2.2) * size + bend * 2.6 + (0.4 * sin(atan2(z, x) * 5.0)), 1.0)
		var wave := pow(t / 0.72, 1.35) if t < 0.72 else 1.0 - smoothstep(0.0, 1.0, (t - 0.72) / 0.28)
		sum += wave * [0.62, 0.2][i] * (0.45 + 0.9 * l.wide(x * size, z * size, 3.0 + i))
	return (sum + 0.3 * l.wide(x, z, 9.0)) * high * lerpf(0.55, 1.15, smoothstep(1.0, 1.35, r)) * rise(r) - 0.02 * (1.0 - rise(r))


func _sand(s: Land, p: Vector3, up: float, _wet: float, hollow: float, spot: float, share: Array) -> Color:
	share[0] = 0.0
	var c := Color("#e2a45c").lerp(Color("#f6d296"), clampf(0.45 + p.y * 2.4 + s.fine(p.x, p.z) * 0.4 + spot * 0.25 - hollow * 0.8, 0.0, 1.0))
	return c.lerp(Color("#c88848"), (1.0 - smoothstep(0.7, 0.9, up)) * 0.5)


func land_pyramiden(_p: ModelPack) -> Land:
	var l := Land.new(59)
	l.height = func(x: float, z: float, r: float, _a: float) -> float: return _dunes(l, x, z, r, 0.09)
	l.drops = 0
	l.budget = 16000
	l.soft = 4.0
	l.haze = [0.0, 0.15]
	l.tint = _sand
	l.extra_haze = 0.04
	l.extra = M.new()
	for s: Array in [[0.55, 1.2, 0.33], [0.88, 1.27, 0.24], [2.6, 1.2, 0.2], [2.85, 1.25, 0.27], [4.4, 1.22, 0.3], [4.1, 1.12, 0.1], [4.25, 1.1, 0.075]]:
		_pyramid(l.extra, Vector3(cos(s[0]) * s[1], -0.01, sin(s[0]) * s[1]), s[2], s[0] + 0.5)
	return l


## Pyramide aus Steinlagen, oben mit Resten der glatten Verkleidung, unten Schutt.
func _pyramid(b: M, at: Vector3, high: float, turn: float) -> void:
	var noise := FastNoiseLite.new()
	noise.frequency = 26.0
	var courses := 30
	var half := high * 0.79
	b.place = Transform3D(Basis(Vector3.UP, turn), at)
	var cap := 0.8
	for side in 4:
		var turned := Basis(Vector3.UP, side * PI / 2.0)
		var before := b.place
		b.place = before * Transform3D(turned, Vector3.ZERO)
		var rows := courses * 2 - 1
		b.grid(rows, 16, func(u: float, v: float) -> Vector3:
			var row := roundi(v * rows)
			var course := (row + 1) / 2
			var t := float(course) / courses
			# Setzstufe senkrecht, Trittstufe waagerecht
			var wide := half * (1.0 - float(row / 2) / courses)
			var y := high * float(course) / courses
			if t > cap:
				wide = half * (1.0 - t)
			var x := (u * 2.0 - 1.0) * wide
			var chip := maxf(noise.get_noise_3d(x + side * 3.0, y, at.x), 0.0) * high * 0.03 * (0.0 if t > cap else 1.0) * (1.0 if u > 0.0 and u < 1.0 else 0.4)
			return Vector3(x, y - chip * 0.4, wide - chip), Color.WHITE, M.FELS, 0.0, func(u: float, v: float) -> Color:
			var n := noise.get_noise_3d(u * 0.7 + side, v * 0.9, at.z)
			var c := Color("#d8a868").lerp(Color("#efd09a"), clampf(0.5 + n + 0.25 * sin(v * 130.0), 0.0, 1.0))
			return c.lerp(Color("#f8ecd0"), 0.7) if v > cap + n * 0.1 else c)
		b.place = before
	b.place = Transform3D.IDENTITY


func land_riff(_p: ModelPack) -> Land:
	var l := Land.new(62)
	l.height = func(x: float, z: float, r: float, _a: float) -> float:
		var g := range_(l, x, z, r, 0.14, 0.27, 0.34)
		var k := g / 0.06
		return lerpf(g, (floorf(k) + smoothstep(0.6, 0.9, k - floorf(k))) * 0.06, 0.6 * rise(r))
	l.rock = [Color("#1f4f86"), Color("#4a90c4")]
	l.low = Color("#5fb0d4")
	l.wood_to = 0.3
	l.wood = Color("#2b7a9c")
	l.alp = Color("#5a8ad0")
	l.drops = 24000
	l.budget = 20000
	l.haze = [0.0, 0.1]
	l.tint = func(s: Land, p: Vector3, up: float, wet: float, hollow: float, spot: float, share: Array) -> Color:
		var c := s.paint(p, up, wet, hollow, spot, share)
		var coral: float = smoothstep(0.2, 0.45, s.noise[3].get_noise_3d(p.x * 0.7, 4.0, p.z * 0.7) + 0.1) * (1.0 - share[0])
		var tones := [Color("#d06a9a"), Color("#e08a5a"), Color("#8a6ad0"), Color("#5ac8b0")]
		return c.lerp(tones[int(s.wide(p.x * 3.0, p.z * 3.0, 2.0) * 3.99)], coral * 0.6)
	return l


func land_vulkane(_p: ModelPack) -> Land:
	var l := _volcanoes(66, [[0.75, 1.2, 0.62], [3.3, 1.22, 0.5], [5.2, 1.18, 0.4]])
	l.rock = [Color("#3a2830"), Color("#74505a")]
	l.low = Color("#6a3c40")
	l.scree = Color("#50343c")
	l.alp = Color("#7a4a48")
	l.haze = [0.0, 0.12]
	_plumes(l, [[0.75, 1.2, 0.5], [3.3, 1.22, 0.4], [5.2, 1.18, 0.32]], Color("#5a3a48"), Color("#a86858"))
	return l


func land_vulkane_tag(_p: ModelPack) -> Land:
	var l := _volcanoes(67, [[0.75, 1.2, 0.56], [3.3, 1.22, 0.45], [5.2, 1.18, 0.36]])
	l.rock = [Color("#7a5a4c"), Color("#b08a70")]
	l.low = Color("#9cb25c")
	l.wood_to = 0.12
	l.wood = Color("#4a7a3c")
	l.alp = Color("#a8a064")
	l.scree = Color("#94705c")
	l.haze = [0.0, 0.16]
	_plumes(l, [[0.75, 1.2, 0.45], [3.3, 1.22, 0.36], [5.2, 1.18, 0.29]], Color("#d8c8c0"), Color("#fff4e8"))
	return l


func _volcanoes(seed_: int, cones: Array) -> Land:
	var l := Land.new(seed_)
	l.height = func(x: float, z: float, r: float, a: float) -> float:
		var g := range_(l, x, z, r, 0.1, 0.19, 0.2)
		for s: Array in cones:
			var d := Land.off(a, r, s[0], s[1])
			var away := d.length()
			var wide: float = 0.34
			if away > wide * 1.3:
				continue
			var gully := l.ridge(x, z, 1.5, 3.0)
			var cone: float = s[2] * 1.32 * pow(clampf(1.0 - away / wide, 0.0, 1.0), 1.6) * (0.84 + 0.24 * gully)
			var lip: float = s[2] * (0.8 + 0.05 * l.fine(x * 1.4, z * 1.4)) + clampf((away - 0.03) * 0.5, -0.02, 0.0)
			g = maxf(g, minf(cone, lip) * smoothstep(0.86, 0.98, r)) + minf(g, cone) * 0.25
		return g
	l.drops = 60000
	l.budget = 28000
	l.bare = 0.62
	l.tint = func(s: Land, p: Vector3, up: float, wet: float, hollow: float, spot: float, share: Array) -> Color:
		var c := s.paint(p, up, wet, hollow, spot, share)
		if seed_ == 67:
			return c
		# Lava läuft vom Krater in den Rinnen hinab und kühlt nach unten ab.
		var a := atan2(p.z, p.x)
		for cone: Array in cones:
			var away := Land.off(a, Vector2(p.x, p.z).length(), cone[0], cone[1]).length()
			if away < 0.3:
				var hot: float = p.y / (cone[2] * 0.8)
				var d := Land.off(a, Vector2(p.x, p.z).length(), cone[0], cone[1])
				var stream := _lava(s, d.angle(), away, p.y, [-1.0, -2.2, -1.7, -0.3, 3.0, 1.4])
				if stream > 0.0 and hot > 0.14 or hot > 0.96 and away < 0.05:
					return Color("#ff9a30", 0.0).lerp(Color("#d8380c", 0.0), clampf(1.2 - hot - stream * 0.4, 0.0, 1.0))
				c = c.lerp(Color("#a83c20"), clampf(1.0 + stream * 0.6, 0.0, 0.7) * clampf(hot + 0.2, 0.0, 1.0))
		return c
	return l


## Rauchsäulen aus quellenden Ballen, die schräg abziehen.
func _plumes(l: Land, spots: Array, dark: Color, bright: Color) -> void:
	if l.extra == null:
		l.extra = M.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for s: Array in spots:
		var foot := Vector3(cos(s[0]) * s[1], s[2], sin(s[0]) * s[1])
		var drift := Vector3(-sin(s[0]), 0, cos(s[0]))
		for i in 15:
			var t := i / 14.0
			var size: float = lerpf(0.022, 0.085, pow(t, 0.8)) * (s[2] / 0.5 + 0.35)
			var p: Vector3 = foot + Vector3.UP * (0.36 * t * (s[2] / 0.5)) + drift * 0.2 * t * t
			p += Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.4, 0.4), rng.randf_range(-1, 1)) * size * 0.5
			l.extra.blob(p, Vector3(size, size * 0.85, size), dark.lerp(bright, clampf(t + rng.randf_range(-0.15, 0.15), 0, 1)), M.SCHNEE, 0.0, 0.28, i * 3, 0.8)


func land_schloten(_p: ModelPack) -> Land:
	var l := Land.new(71)
	l.height = func(x: float, z: float, r: float, _a: float) -> float: return range_(l, x, z, r, 0.13, 0.24, 0.3)
	l.rock = [Color("#3c2c32"), Color("#6e5054")]
	l.low = Color("#5c4040")
	l.alp = Color("#6a4644")
	l.scree = Color("#4c363a")
	l.budget = 22000
	l.haze = [0.0, 0.12]
	l.extra = M.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for i in 11:
		var a := TAU * (i + rng.randf_range(-0.3, 0.3)) / 11.0
		var r := rng.randf_range(1.0, 1.14)
		var high := rng.randf_range(0.24, 0.42)
		var w := high * 0.09
		l.extra.place = Transform3D(Basis.IDENTITY, Vector3(cos(a) * r, 0, sin(a) * r))
		var tones := [Color("#8a4a3c"), Color("#6c3a34"), Color("#94584a")]
		l.extra.lathe([Vector2(w * 1.5, -0.02), Vector2(w * 1.45, high * 0.1), Vector2(w * 1.1, high * 0.12), Vector2(w * 0.95, high * 0.5), Vector2(w * 1.05, high * 0.505), Vector2(w * 1.05, high * 0.525), Vector2(w * 0.92, high * 0.53),
			Vector2(w * 0.8, high * 0.93), Vector2(w * 1.0, high * 0.945), Vector2(w * 1.0, high * 0.985), Vector2(w * 0.75, high), Vector2(w * 0.6, high * 0.97)], 18, tones[i % 3], M.PFLASTER, 0.0, 0.0,
			func(u: float, v: float) -> Color: return Color("#ff9a3a", 0.0) if v > 0.97 else (tones[i % 3] as Color).lightened(0.12 * sin(v * 60.0)).darkened(0.5 * smoothstep(0.7, 0.95, v)))
		l.extra.place = Transform3D.IDENTITY
		if i % 2 == 0:
			_plumes(l, [[a, r, high * 1.02]], Color("#4a3036"), Color("#8c5a4c"))
	return l


func land_wolkenmeer(_p: ModelPack) -> Land:
	var l := Land.new(76)
	l.height = func(x: float, z: float, r: float, _a: float) -> float:
		# Quellwolken: umgedrehte Grate ergeben runde Ballen.
		var puff := absf(l.noise[4].get_noise_2d(x * 0.8, z * 0.8))
		var small := absf(l.noise[2].get_noise_2d(x * 1.3, z * 1.3))
		return (0.05 + 0.075 * puff + 0.035 * small) * smoothstep(0.88, 1.05, r) * lerpf(0.75, 1.35, smoothstep(1.0, 1.4, r)) - 0.06 * (1.0 - smoothstep(0.86, 0.98, r))
	l.drops = 0
	l.budget = 15000
	l.soft = 5.0
	l.haze = [0.1, 0.19]
	l.tint = func(s: Land, p: Vector3, _up: float, _wet: float, hollow: float, _spot: float, share: Array) -> Color:
		share[0] = 0.0
		return Color("#ffffff").lerp(Color("#cdbfe4"), clampf(hollow * 1.6 + 0.25 - p.y * 1.5, 0.0, 0.8))
	l.extra = M.new()
	l.extra_haze = 0.04
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	for i in 15:
		var a := TAU * (i + rng.randf_range(-0.35, 0.35)) / 15.0
		var r := rng.randf_range(1.03, 1.33)
		_needle(l.extra, Vector3(cos(a) * r, -0.05, sin(a) * r), rng.randf_range(0.2, 0.42), rng.randf_range(0.032, 0.06), i, [Color("#6c6680"), Color("#a59cae")], Color("#4f8a54"))
	return l


## Felsnadel wie im Karst: gefurchte Wände, Absätze mit Bäumen, bewachsene Kuppe.
func _needle(b: M, at: Vector3, high: float, wide: float, seed_: int, stone: Array, green: Color) -> void:
	var rough := FastNoiseLite.new()
	rough.seed = seed_
	rough.frequency = 9.0
	rough.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	rough.fractal_octaves = 4
	var lean := Vector3(sin(seed_ * 2.0), 0, cos(seed_ * 2.0)) * wide * 0.5
	var shape := func(u: float, v: float) -> Vector3:
		var dir := Vector3(cos(TAU * u), 0, sin(TAU * u))
		var y := high * minf(v / 0.86, 1.0)
		var t := y / high
		var body := lerpf(1.25, 0.72, smoothstep(0.0, 0.5, t)) + 0.16 * sin(t * 9.0 + seed_)
		var furrow := rough.get_noise_3d(dir.x * 0.09 + at.x, y * 0.3, dir.z * 0.09 + at.z) * 0.34
		var ledge := 0.1 * smoothstep(0.7, 1.0, fposmod(t * 5.0 + rough.get_noise_1d(u) * 0.3, 1.0))
		var w := wide * maxf(body + furrow + ledge, 0.25)
		if v > 0.86:
			var k := (v - 0.86) / 0.14
			w *= sqrt(maxf(1.0 - k * k, 0.0))
			y += wide * 0.5 * k * (1.0 + furrow)
		return at + dir * w + Vector3.UP * y + lean * t * t
	b.grid(26, 26, shape, Color.WHITE, M.FELS, 0.0, func(u: float, v: float) -> Color:
		var p: Vector3 = shape.call(u, v)
		var n := rough.get_noise_3d(p.x * 2.0, p.y * 0.8, p.z * 2.0)
		var c: Color = (stone[0] as Color).lerp(stone[1], clampf(0.5 + n * 0.7, 0.0, 1.0))
		var ledge := smoothstep(0.75, 0.95, fposmod(v / 0.86 * 5.0 + rough.get_noise_1d(u) * 0.3, 1.0))
		return c.lerp(green.darkened(maxf(-n, 0.0) * 0.3), clampf(smoothstep(0.83, 0.88, v) + ledge * smoothstep(-0.2, 0.3, n), 0.0, 1.0) * 0.92))
	for i in 7:
		var a := TAU * i / 7.0 + seed_
		var p: Vector3 = shape.call(a / TAU, 0.88 if i % 2 else 0.95)
		b.blob(p + Vector3.UP * wide * 0.14, Vector3(0.2, 0.15, 0.2) * wide * (1.0 + 0.4 * sin(i * 3.0)), green.lightened(0.06 * (i % 3)), M.LAUB, 0.0, 0.5, i, 0.45)


func land_kristalle(_p: ModelPack) -> Land:
	var l := Land.new(81)
	l.height = func(x: float, z: float, r: float, _a: float) -> float: return range_(l, x, z, r, 0.12, 0.27, 0.34)
	l.rock = [Color("#33245c"), Color("#5c4694")]
	l.low = Color("#45327a")
	l.alp = Color("#54409a")
	l.scree = Color("#3c2c70")
	l.budget = 18000
	l.haze = [0.0, 0.1]
	l.extra = M.new()
	l.extra_haze = 0.04
	var rng := RandomNumberGenerator.new()
	rng.seed = 14
	var tones := [Color("#a878ff"), Color("#58c8ff"), Color("#ff78d8"), Color("#7a8cff")]
	for i in 26:
		var a := TAU * (i + rng.randf_range(-0.4, 0.4)) / 26.0
		var r := rng.randf_range(1.0, 1.22)
		var foot := Vector3(cos(a) * r, 0.02 + (r - 1.0) * 0.3, sin(a) * r)
		var high := rng.randf_range(0.08, 0.26)
		var tone: Color = tones[rng.randi() % 4]
		for k in 9:
			var dir := (Vector3.UP + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * (0.12 if k == 0 else 0.6)).normalized()
			var long := high * (1.0 if k == 0 else rng.randf_range(0.25, 0.65))
			l.extra.spike(foot - dir * 0.02, foot + dir * long, long * rng.randf_range(0.09, 0.15), tone.lightened(rng.randf_range(0.0, 0.2)), M.KRISTALL, 0.75, 6)
	return l


func land_zuckerberge(p: ModelPack) -> Land:
	var l := Land.new(86)
	l.height = func(x: float, z: float, r: float, _a: float) -> float:
		var g := _hills(l, x, z, r, 0.14, 0.25, 0.34)
		# Aufgespritzte Sahne: weiche Stufen
		var k := g / 0.05
		return lerpf(g, (floorf(k) + smoothstep(0.1, 0.9, k - floorf(k))) * 0.05, 0.75 * rise(r))
	l.drops = 0
	l.budget = 20000
	l.soft = 5.0
	l.haze = [0.0, 0.14]
	l.tint = func(s: Land, q: Vector3, up: float, _wet: float, hollow: float, spot: float, share: Array) -> Color:
		share[0] = 0.0
		var pick := s.wide(q.x * 1.5, q.z * 1.5, 5.0) * 4.0
		var tones := [Color("#ffb4d4"), Color("#fff0dc"), Color("#b8ecd0"), Color("#d4baf8"), Color("#ffd9a0")]
		var c: Color = (tones[int(pick)] as Color).lerp(tones[mini(int(pick) + 1, 4)], smoothstep(0.35, 0.65, pick - int(pick)))
		# Oben Zuckerguss, der in Zungen herunterläuft, dazu bunte Streusel.
		var ice := smoothstep(0.0, 0.03, q.y - 0.15 - s.noise[3].get_noise_2d(q.x * 0.6, q.z * 0.6) * 0.09)
		c = c.lerp(Color("#fffafc"), ice * 0.9)
		return c.darkened(clampf(hollow, 0.0, 0.5) * 0.2)
	l.kept_old = true
	l.extra = old_parts(p, "zuckerberge", 0.36)
	l.extra_budget = 14000
	return l


func land_mondsicht(p: ModelPack) -> Land:
	var l := Land.new(91)
	var pits: Array[Vector4] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in 46:
		pits.append(Vector4(rng.randf() * TAU, rng.randf_range(0.97, 1.3), rng.randf_range(0.015, 0.075), 0))
	l.height = func(x: float, z: float, r: float, a: float) -> float:
		var g := _hills(l, x, z, r, 0.09, 0.17, 0.26) + 0.05 * (l.ridge(x, z) - 0.4) * rise(r)
		for s in pits:
			var away := Land.off(a, r, s.x, s.y).length() / s.z
			if away < 1.8:
				g += s.z * (0.32 * exp(-pow((away - 1.0) * 4.0, 2.0)) - 0.34 * (1.0 - smoothstep(0.55, 1.0, away))) * rise(r)
		return g
	l.rock = [Color("#77788e"), Color("#a9a9bd")]
	l.low = Color("#b4b4c6")
	l.alp = Color("#b4b4c6")
	l.scree = Color("#9596aa")
	l.bare = 0.55
	l.drops = 7000
	l.budget = 26000
	l.soft = 4.0
	l.haze = [0.0, 0.07]
	l.kept_old = true
	l.extra = old_parts(p, "mondsicht", 0.4, 0.4)
	l.extra_haze = 0.04
	return l


## Einzelne Körper (Häuser, Mühlen, Planeten) aus der bisherigen Fassung, der alte Ring fällt weg.
## Beim zweiten Lauf stehen sie schon im neuen Mesh, deshalb kommen sie aus dem Meta "alt".
func old_parts(pack: ModelPack, kind: String, most: float, above := -1.0) -> M:
	var source: ArrayMesh = pack.meshes["backdrop_" + kind]
	var arrays: Array = source.get_meta("alt") if source.has_meta("alt") else source.surface_get_arrays(0)
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var first := {}
	var owner := PackedInt32Array()
	owner.resize(v.size())
	for i in v.size():
		var key := (v[i] * 20000.0).round()
		if not first.has(key):
			first[key] = i
		owner[i] = first[key]
	var find := func(i: int) -> int:
		while owner[i] != i:
			owner[i] = owner[owner[i]]
			i = owner[i]
		return i
	for t in range(0, idx.size(), 3):
		var a: int = find.call(idx[t])
		for k in [1, 2]:
			owner[find.call(idx[t + k])] = a
			a = find.call(a)
	var boxes := {}
	for i in v.size():
		var o: int = find.call(i)
		boxes[o] = (boxes[o] as AABB).expand(v[i]) if boxes.has(o) else AABB(v[i], Vector3.ZERO)
	var b := M.new()
	for t in range(0, idx.size(), 3):
		var box: AABB = boxes[find.call(idx[t])]
		if maxf(box.size.x, box.size.z) > most or box.position.y < above:
			continue
		for k in 3:
			var i := idx[t + k]
			b.corners.append(b.points.size())
			b._add(v[i], arrays[Mesh.ARRAY_NORMAL][i], arrays[Mesh.ARRAY_COLOR][i], roundi(arrays[Mesh.ARRAY_TEX_UV][i].x) - 1)
	print(kind, ": ", b.corners.size() / 3, " alte Dreiecke übernommen")
	return b


# --- Felsen ---

## Ein Fels aus mehreren gebrochenen Blöcken. Jeder Block ist ein Körper aus Schnittebenen: gerade Bruchflächen, weiche Kanten,
## darüber Schichten mit Fugen und Rauschen. Farbe nach Kante, Spalte, Schicht und Lage, oben Moos oder Schnee.
class Stone:
	static var _balls: Dictionary[int, Array] = {}

	var tones := [Color("#77747e"), Color("#a5a1a6")]
	var bands: Array = []
	var layers := 0.0                     ## wie stark die Schichten vorspringen
	var layer_high := 0.28
	var rough := 0.05
	var cover := Color(0, 0, 0, 0)        ## Bewuchs oder Schnee obenauf, durchsichtig = keiner
	var cover_skin := M.MOOS
	var cover_from := 0.62
	var cover_low := -100.0               ## Bewuchs nur über dieser Höhe
	var skin := M.FELS
	var gloss := 0.0
	var special := ""                     ## gold, glut, krater
	var ground := 0.0                     ## Höhe des Bodens für die Verdeckung
	var deep := 0.45                      ## so weit reicht der Fels in den Boden
	var floats := false
	var rng := RandomNumberGenerator.new()
	var noise := FastNoiseLite.new()
	var ridged := FastNoiseLite.new()
	var cells := FastNoiseLite.new()
	var points := PackedVector3Array()
	var corners := PackedInt32Array()
	var owner := PackedInt32Array()
	var blocks: Array[Dictionary] = []
	var foreign: M                        ## fertige Teile: Schaum, Kristalle, Blumen

	func _init(seed_: int) -> void:
		rng.seed = seed_
		noise.seed = seed_
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		noise.fractal_octaves = 3
		noise.frequency = 0.8
		ridged.seed = seed_ + 3
		ridged.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		ridged.fractal_type = FastNoiseLite.FRACTAL_RIDGED
		ridged.fractal_octaves = 3
		ridged.frequency = 0.7
		cells.seed = seed_ + 5
		cells.noise_type = FastNoiseLite.TYPE_CELLULAR
		cells.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
		cells.fractal_type = FastNoiseLite.FRACTAL_NONE
		cells.frequency = 1.3

	## Kugel aus Dreiecken: [Punkte, Ecken]
	static func ball(level: int) -> Array:
		if _balls.has(level):
			return _balls[level]
		var p := PackedVector3Array()
		var c := PackedInt32Array()
		if level == 0:
			var g := (1.0 + sqrt(5.0)) / 2.0
			for v: Vector3 in [Vector3(-1, g, 0), Vector3(1, g, 0), Vector3(-1, -g, 0), Vector3(1, -g, 0), Vector3(0, -1, g), Vector3(0, 1, g), Vector3(0, -1, -g), Vector3(0, 1, -g), Vector3(g, 0, -1), Vector3(g, 0, 1), Vector3(-g, 0, -1), Vector3(-g, 0, 1)]:
				p.append(v.normalized())
			c = PackedInt32Array([0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11, 1, 5, 9, 5, 11, 4, 11, 10, 2, 10, 7, 6, 7, 1, 8, 3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9, 4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1])
		else:
			var old := ball(level - 1)
			p = old[0].duplicate()
			var mids := {}
			var mid := func(a: int, b: int) -> int:
				var key := Vector2i(mini(a, b), maxi(a, b))
				if not mids.has(key):
					mids[key] = p.size()
					p.append((p[a] + p[b]).normalized())
				return mids[key]
			for t in range(0, old[1].size(), 3):
				var a: int = old[1][t]
				var b: int = old[1][t + 1]
				var d: int = old[1][t + 2]
				var ab: int = mid.call(a, b)
				var bd: int = mid.call(b, d)
				var da: int = mid.call(d, a)
				c.append_array([a, ab, da, b, bd, ab, d, da, bd, ab, bd, da])
		_balls[level] = [p, c]
		return _balls[level]

	func layer(y: float, shift := 0.0) -> float:
		return fposmod(sin(floorf(y / layer_high + shift) * 91.7 + 3.0) * 437.5, 1.0)

	## Block mit Mitte, halben Maßen und Drehung.
	func block(at: Vector3, half: Vector3, turn := Vector3.ZERO, level := 4, cuts := 9, soft := 16.0) -> void:
		var basis := Basis.from_euler(turn)
		var n := PackedVector3Array()
		var d := PackedFloat32Array()
		for axis: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]:
			var dir := (axis + Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 0.16).normalized()
			n.append(dir)
			d.append(absf(axis.dot(half)) * rng.randf_range(0.88, 1.0))
		for i in cuts:
			var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.6, 1), rng.randf_range(-1, 1)).normalized()
			n.append(dir)
			d.append((dir * half).length() * rng.randf_range(0.86, 1.12))
		var big := blocks.size()
		blocks.append({at = at, basis = basis, n = n, d = d, small = level < 3})
		var mesh_ := ball(level)
		var start := points.size()
		var size := (half.x + half.y + half.z) / 3.0
		for u: Vector3 in mesh_[0]:
			var sum := 0.0
			for i in n.size():
				var c := n[i].dot(u)
				if c > 0.02:
					sum += pow(c / d[i], soft)
			var p := at + basis * (u * pow(sum, -1.0 / soft))
			points.append(_carve(p, (basis * u).normalized(), size, big))
			owner.append(big)
		for c: int in mesh_[1]:
			corners.append(start + c)

	## Schichten, Fugen und Bruch auf einen Punkt der Oberfläche.
	func _carve(p: Vector3, out: Vector3, size: float, which: int) -> Vector3:
		var q := p + Vector3(which * 7.3, 0, which * 3.1)
		var flat := Vector3(out.x, 0, out.z)
		if layers > 0.0:
			var y := p.y + noise.get_noise_3dv(q * 0.45) * layer_high * 0.8 + (p.x + p.z * 0.6) * 0.06
			var at := fposmod(y / layer_high, 1.0)
			var step := lerpf(layer(y), layer(y, 1.0), smoothstep(0.86, 1.0, at))
			var joint := smoothstep(0.0, 0.13, at) * (1.0 - smoothstep(0.87, 1.0, at))
			p += flat * size * layers * (step - 0.5 - (1.0 - joint) * 0.35)
		if special == "glut":
			p -= out * size * 0.09 * (1.0 - smoothstep(0.0, 0.1, cells.get_noise_3dv(p) + 1.0))
		var chip := ridged.get_noise_3dv(q / maxf(size, 0.4) * 0.8)
		return p + out * size * rough * (chip * 1.1 + noise.get_noise_3dv(q * 3.0) * 0.8)

	## Röhre entlang eines Wegs, für Bögen.
	func tube(way: Callable, radius: Callable, rows: int, cols: int) -> void:
		var start := points.size()
		blocks.append({})
		for r in rows + 1:
			var t := float(r) / rows
			var here: Vector3 = way.call(t)
			var dir: Vector3 = ((way.call(minf(t + 0.01, 1.0)) as Vector3) - (way.call(maxf(t - 0.01, 0.0)) as Vector3)).normalized()
			var side := dir.cross(Vector3.BACK).normalized()
			for k in cols:
				var a := TAU * k / cols
				# Kantiger Querschnitt statt eines Rohrs
				var ca := signf(cos(a)) * pow(absf(cos(a)), 0.7)
				var sa := signf(sin(a)) * pow(absf(sin(a)), 0.7)
				var out := side * ca + Vector3.BACK * sa * 0.9
				var wide: float = radius.call(t)
				points.append(_carve(here + out * wide * (1.0 + 0.2 * noise.get_noise_3dv((here + out) * 0.35)), out.normalized(), wide, 0))
				owner.append(blocks.size() - 1)
		for r in rows:
			for k in cols:
				var a := start + r * cols + k
				var b := start + r * cols + (k + 1) % cols
				corners.append_array([a, a + cols, b, b, a + cols, b + cols])

	func _inside(p: Vector3, but: int, margin := 0.0) -> bool:
		for i in blocks.size():
			if i == but or blocks[i].is_empty():
				continue
			var q: Vector3 = blocks[i].basis.inverse() * (p - blocks[i].at)
			var in_ := true
			for k in blocks[i].n.size():
				if blocks[i].n[k].dot(q) > blocks[i].d[k] - margin:
					in_ = false
					break
			if in_:
				return true
		return false

	## [fein, grob]
	func build(budget: int, coarse: int) -> Array[ArrayMesh]:
		var normals := PackedVector3Array()
		normals.resize(points.size())
		var sums := PackedVector3Array()
		sums.resize(points.size())
		var near := PackedFloat32Array()
		near.resize(points.size())
		var kept := PackedInt32Array()
		var whole := PackedInt32Array()
		var hidden := PackedByteArray()
		hidden.resize(points.size())
		for i in points.size():
			hidden[i] = 1 if (not floats and points[i].y < ground - deep) or _inside(points[i], owner[i], 0.06) else 0
		for t in range(0, corners.size(), 3):
			var a := corners[t]
			var b := corners[t + 1]
			var c := corners[t + 2]
			var face := (points[b] - points[a]).cross(points[c] - points[a])
			for i in [a, b, c]:
				normals[i] += face
				sums[i] += points[a] + points[b] + points[c] - points[i]
				near[i] += 2.0
			if hidden[a] + hidden[b] + hidden[c] < 3:
				kept.append_array([a, b, c])
			# Die ferne Fassung nimmt die ganzen Blöcke ohne Splitter: geschlossene Körper lassen sich weiter ausdünnen.
			if not blocks[owner[a]].get("small", false):
				whole.append_array([a, b, c])
		# Kugelecken laufen gegen den Uhrzeiger, also zeigen die Normalen nach außen, wenn der Blockmittelpunkt innen liegt.
		var inward := 0.0
		for i in range(0, points.size(), 7):
			if not blocks[owner[i]].is_empty():
				inward += normals[i].dot(points[i] - blocks[owner[i]].at)
		if inward < 0.0:
			for i in points.size():
				normals[i] = -normals[i]
		for i in points.size():
			normals[i] = normals[i].normalized()
		var box := AABB(points[0], Vector3.ZERO)
		for p in points:
			box = box.expand(p)
		var size := (box.size.x + box.size.y + box.size.z) / 3.0
		var rays := PackedVector3Array()
		for i in 14:
			var y := 1.0 - (i + 0.5) / 7.0
			rays.append(Vector3(cos(i * 2.4) * sqrt(1.0 - y * y), y, sin(i * 2.4) * sqrt(1.0 - y * y)))
		var colors := PackedColorArray()
		var uvs := PackedVector2Array()
		for i in points.size():
			var p := points[i]
			var n := normals[i]
			var edge := 0.0 if near[i] == 0.0 else (p - sums[i] / near[i]).dot(n) / (size * 0.012)
			var shut := 0.0
			var all := 0.0
			for ray in rays:
				var face := ray.dot(n)
				if face < 0.15:
					continue
				all += face
				for far: float in [0.05, 0.13, 0.26]:
					var q := p + ray * size * far
					if (q.y < ground and not floats) or _inside(q, owner[i]):
						shut += face * (1.1 - far * 2.5)
						break
			shut = clampf(shut / maxf(all, 0.01) + clampf(-edge * 0.35, 0.0, 0.5), 0.0, 1.0)
			var spot := noise.get_noise_3dv(p * 2.4 / maxf(size * 0.4, 0.5))
			var grain_ := ridged.get_noise_3dv(p * 1.7)
			var c := (tones[0] as Color).lerp(tones[1], clampf(0.45 + spot * 0.9 + grain_ * 0.25, 0.0, 1.0))
			if not bands.is_empty():
				var y := p.y + noise.get_noise_3dv(p * 0.45) * layer_high * 0.8 + (p.x + p.z * 0.6) * 0.06
				c = (bands[posmod(floori(y / layer_high), bands.size())] as Color).lerp(c, 0.3)
			# Abgeriebene Kanten heller, Spalten dunkel.
			c = c.lightened(clampf(edge * 0.16, 0.0, 0.28)).darkened(clampf(-edge * 0.22, 0.0, 0.45))
			var alpha := M.shade(c, gloss).a
			var layer_ := skin
			match special:
				"gold":
					var vein := absf(noise.get_noise_3dv(p * 1.15 + Vector3(4, 9, 2)))
					if vein < 0.045 and p.y > ground + 0.1:
						c = Color("#ffc84a").lerp(Color("#c8882a"), clampf(vein * 20.0 + maxf(-edge, 0.0), 0.0, 1.0))
						alpha = 0.55
						layer_ = M.LACK
				"glut":
					var gap := cells.get_noise_3dv(p) + 1.0
					if gap < 0.05 + 0.03 * spot and p.y < box.end.y * 0.86:
						c = Color("#ffb03a").lerp(Color("#e8480e"), clampf(gap / 0.05, 0.0, 1.0))
						alpha = 0.0
						layer_ = M.LACK
					elif gap < 0.13:
						c = c.lerp(Color("#7a2a18"), 0.55)
				"ring":
					c = c.lerp(Color("#cfe6f2"), smoothstep(0.15, 0.4, spot + grain_ * 0.3) * 0.7)
			if cover.a > 0.0 and alpha > 0.4 and p.y > cover_low:
				var lies := smoothstep(cover_from - 0.12, cover_from + 0.1, n.y + spot * 0.4 - maxf(edge, 0.0) * 0.06 + shut * 0.12)
				if lies > 0.02:
					c = c.lerp(cover.darkened(clampf(-spot * 0.5, 0.0, 0.3)).lightened(clampf(spot * 0.3, 0.0, 0.2)), lies)
					if lies > 0.5:
						layer_ = cover_skin
			# Am Boden Erde und Feuchtigkeit
			if not floats:
				c = c.darkened(0.3 * (1.0 - smoothstep(ground - 0.05, ground + size * 0.12, p.y)))
			colors.append(Color(c.r, c.g, c.b, alpha))
			uvs.append(Vector2(layer_ + 1.0, 0.0 if alpha < 0.1 else shut * 0.75))
		var result: Array[ArrayMesh] = []
		result.append(_pack(normals, colors, uvs, Land._thin(points, kept, budget), false))
		result.append(_pack(normals, colors, uvs, Land._thin(points, whole, coarse), true))
		return result

	func _pack(normals: PackedVector3Array, colors: PackedColorArray, uvs: PackedVector2Array, idx: PackedInt32Array, coarse: bool) -> ArrayMesh:
		var b := M.new()
		var map := {}
		for t in range(0, idx.size(), 3):
			for i: int in [idx[t], idx[t + 1], idx[t + 2]]:
				if not map.has(i):
					map[i] = b.points.size()
					b._add(points[i], normals[i], colors[i], 0)
					b.uvs[-1] = uvs[i]
				b.corners.append(map[i])
		if foreign and not foreign.corners.is_empty() and (foreign._moving or not coarse):
			var start := b.points.size()
			b.points.append_array(foreign.points)
			b.normals.append_array(foreign.normals)
			b.colors.append_array(foreign.colors)
			b.uvs.append_array(foreign.uvs)
			b._moves_a.append_array(foreign._moves_a)
			b._moves_b.append_array(foreign._moves_b)
			b._moving = foreign._moving
			for i in foreign.corners:
				b.corners.append(start + i)
		return b.mesh()


## Baut alle Felsen je Strecke und legt sie in ihre eigene Packung.
func _rocks() -> void:
	var packs := {}
	for method in get_script().get_script_method_list():
		var name_: String = method.name
		if not name_.begins_with("fels_"):
			continue
		var parts := name_.substr(5).split("__")
		if not only.is_empty() and not parts[1] in only and not parts[0] in only:
			continue
		var file := "res://models/fels_%s.res" % parts[0]
		if not packs.has(file):
			packs[file] = ResourceLoader.load(file, "", ResourceLoader.CACHE_MODE_IGNORE) if ResourceLoader.exists(file) else ModelPack.new()
		var from := "strecke_" + parts[0] if FileAccess.file_exists("res://models/strecke_%s.res" % parts[0]) else parts[0]
		if parts[1] in ["bergspitze", "vulkanberg"]:
			from = "marken"
		var before: ModelPack = load("res://models/%s.res" % from)
		var old: ArrayMesh = before.meshes[parts[1]]
		var made: Array[ArrayMesh] = call(name_, old)
		for i in 2:
			var key := parts[1] + ("_lod" if i else "")
			for meta in old.get_meta_list():
				if meta != "anim":
					made[i].set_meta(meta, old.get_meta(meta))
			made[i].resource_name = key # daran erkennt Props das Modell
			packs[file].meshes[key] = made[i]
		var box := made[0].get_aabb()
		var was := old.get_aabb()
		print("%s: %d / %d Dreiecke (alt %d), Kasten %.1v..%.1v (alt %.1v..%.1v)" % [parts[1], made[0].surface_get_array_index_len(0) / 3, made[1].surface_get_array_index_len(0) / 3, old.surface_get_array_index_len(0) / 3, box.position, box.end, was.position, was.end])
	for file: String in packs:
		ResourceSaver.save(packs[file], file, ResourceSaver.FLAG_COMPRESS)


## Einzelberg auf quadratischem Feld, in Metern. finish() liefert den Ring-Shader-Aufbau, hier zählt der normale Modellshader.
func _peak(l: Land, size: float, budget: int, stride: int) -> Array[ArrayMesh]:
	l.cols = 145
	l.rows = 145
	l.unit = 2.0 / 144.0
	l.flat = true
	l.haze = [0.0, 0.0]
	l.build()
	var result: Array[ArrayMesh] = []
	for step: int in [1, stride]:
		var b := M.new()
		var map := {}
		# Die grobe Fassung nimmt jeden stride-ten Punkt des Feldes, das starke Ausdünnen macht sonst einen glatten Kegel daraus.
		var kept := Land._thin(l.points, l.corners, budget) if step == 1 else PackedInt32Array()
		if step > 1:
			for j in range(0, l.rows - 1, step):
				for k in range(0, l.cols - 1, step):
					if Vector2(j + step * 0.5 - 72.0, k + step * 0.5 - 72.0).length() < 73.0:
						var i := j * l.cols + k
						var below := i + step * l.cols
						if absf(l.points[i].y - l.points[below + step].y) < absf(l.points[i + step].y - l.points[below].y):
							kept.append_array([i, i + step, below + step, i, below + step, below])
						else:
							kept.append_array([i, i + step, below, i + step, below + step, below])
		for t in range(0, kept.size(), 3):
			# Am Rand der Lava leuchtet das ganze Dreieck und läuft nach dunkelrot aus, sonst glänzt der Übergang weiß.
			var glows := l.colors[kept[t]].a < 0.1 or l.colors[kept[t + 1]].a < 0.1 or l.colors[kept[t + 2]].a < 0.1
			for i: int in [kept[t], kept[t + 1], kept[t + 2]]:
				var key := Vector2i(i, int(glows))
				if not map.has(key):
					map[key] = b.points.size()
					b._add(l.points[i] * size, l.normals[i], Color("#5a1408", 0.0) if glows and l.colors[i].a > 0.1 else l.colors[i], 0)
					b.uvs[-1] = Vector2(1, 0) if glows else l.uvs[i]
				b.corners.append(map[key])
		if l.extra:
			var at := l.extra.points
			map.clear()
			for i: int in Land._thin(at, l.extra.corners, 4500 if step == 1 else 260):
				if not map.has(i):
					map[i] = b.points.size()
					var k := i * 4
					b.move_a = Color(l.extra._moves_a[k], l.extra._moves_a[k + 1], l.extra._moves_a[k + 2], l.extra._moves_a[k + 3])
					b.move_b = Color(l.extra._moves_b[k], l.extra._moves_b[k + 1], l.extra._moves_b[k + 2], l.extra._moves_b[k + 3])
					b._add(at[i], l.extra.normals[i], l.extra.colors[i], 0)
					b.uvs[-1] = l.extra.uvs[i]
				b.corners.append(map[i])
			b._moving = l.extra._moving
		result.append(b.mesh())
	return result


## Kleiner Vulkan am Streckenrand: Kegel mit Rippen, Lava in Rinnen, Rauch quillt aus dem Krater.
func _small_volcano(seed_: int, size: float, high: float, tones: Array, low: Color, smoke: Color, streams: Array) -> Array[ArrayMesh]:
	var l := Land.new(seed_)
	var top := high / size
	l.height = func(x: float, z: float, r: float, _a: float) -> float:
		var g := l.ridge(x, z, 0.9)
		var cone := top * 1.5 * pow(clampf(1.0 - r / 0.98, 0.0, 1.0), 1.25) * (0.78 + 0.4 * g)
		var lip := top * (0.95 + 0.12 * l.fine(x * 0.7, z * 0.7)) + clampf((r - 0.2) * 1.1, -0.16, 0.0)
		return minf(cone, lip) - 0.09 * smoothstep(0.86, 1.0, r)
	l.rock = tones
	l.scree = (tones[0] as Color).lerp(low, 0.4)
	l.low = low
	l.alp = low.lerp(tones[1], 0.4)
	l.bare = 0.84
	l.drops = 3000
	l.tint = func(s: Land, p: Vector3, up: float, wet: float, hollow: float, spot: float, share: Array) -> Color:
		var c := s.paint(p, up, wet, hollow, spot, share)
		var away := Vector2(p.x, p.z).length()
		var hot := p.y / top
		var stream := _lava(s, atan2(p.z, p.x), away, p.y, streams)
		if away < 0.17 or (stream > 0.0 and hot > 0.03):
			return Color("#ffb040", 0.0).lerp(Color("#e0420e", 0.0), clampf(1.2 - hot - stream * 0.5 + spot, 0.0, 1.0))
		c = c.lerp(low.darkened(0.12 - spot * 0.2), 0.85 * (1.0 - smoothstep(0.14, 0.42, hot + spot * 0.35)))
		return c.lerp(Color("#8a3420"), clampf(1.0 + stream * 0.5, 0.0, 0.6) * clampf(hot + 0.2, 0.0, 1.0)).lerp(tones[0], 0.5 * smoothstep(0.6, 1.0, hot))
	l.extra = M.new()
	for i in 6:
		var at := Vector3(0, high * 0.9, 0)
		l.extra.move(11, at, 0.55, high * 0.62, i * TAU / 6.0)
		l.extra.blob(at, Vector3(1.0, 0.85, 1.0) * size * 0.17, smoke.lightened(0.06 * (i % 3)), M.SCHNEE, 0.0, 0.3, i * 3 + seed_, 0.9)
	return _peak(l, size, 7500, 6)


func fels_vulkanschlund__vulkankegel(_old: ArrayMesh) -> Array[ArrayMesh]:
	return _small_volcano(121, 6.4, 6.2, [Color("#3a3042"), Color("#6e5a68")], Color("#4c3e4c"), Color("#5a5060"), [0.5, 1.6, 2.9, 4.3, 5.4])


func fels_dinotal__ur_vulkan(_old: ArrayMesh) -> Array[ArrayMesh]:
	return _small_volcano(127, 8.5, 6.3, [Color("#5e4a42"), Color("#94786a")], Color("#5a8038"), Color("#9a94a0"), [0.9, 2.2, 3.6, 5.2])


## Basaltsäulen: sechseckig, mit Querfugen, gefasten Kanten und schiefen Bruchflächen, am Rand umgestürzt.
func fels_vulkanschlund__basaltsaeulen(_old: ArrayMesh) -> Array[ArrayMesh]:
	var result: Array[ArrayMesh] = []
	for coarse in [false, true]:
		var rng := RandomNumberGenerator.new()
		rng.seed = 131
		var b := M.new()
		for row in range(-3, 4):
			for col in range(-4, 5):
				var at := Vector3((col + (0.5 if row % 2 != 0 else 0.0)) * 0.56, 0, row * 0.485)
				var far := Vector2(at.x / 1.75, at.z / 1.4).length()
				var tall := 2.6 * (1.0 - 0.72 * pow(far, 1.4)) * rng.randf_range(0.72, 1.0)
				var lean := Vector3(at.z, 0, -at.x) * rng.randf_range(0.0, 0.05)
				var tone := Color("#4d4458").lerp(Color("#6c6076"), rng.randf())
				var tip := Vector3(rng.randf_range(-0.12, 0.12), 0, rng.randf_range(-0.12, 0.12))
				if far < 1.0:
					b.place = Transform3D(Basis.from_euler(lean), at)
					_column(b, 0.3, -0.2, tall, tone, tip, rng, coarse)
		# Umgestürzte Stücke
		for fall: Array in [[Vector3(1.5, 0.2, 0.85), 0.5, 0.9], [Vector3(-1.35, 0.2, 1.0), 2.3, 0.75], [Vector3(0.35, 0.18, 1.35), 1.4, 0.55]]:
			b.place = Transform3D(Basis.from_euler(Vector3(PI / 2.0 + 0.1, fall[1], 0)), fall[0])
			_column(b, 0.25, -fall[2] * 0.5, fall[2] * 0.5, Color("#5a5066"), Vector3(0.1, 0, 0.05), rng, coarse)
		b.place = Transform3D.IDENTITY
		result.append(b.mesh())
	return result


func _column(b: M, radius: float, low: float, top: float, tone: Color, tip: Vector3, rng: RandomNumberGenerator, coarse: bool) -> void:
	# Höhe, Halbmesser, Helligkeit je Ring
	var rings: Array = [[low, 1.0, 0.45]]
	if not coarse:
		rings = [[low, 1.0, 0.45], [low + 0.35, 1.0, 0.8]]
		var y := low + rng.randf_range(0.5, 0.8)
		while y < top - 0.3:
			rings.append_array([[y - 0.025, 1.0, 1.0], [y, 0.93, 0.35], [y + 0.025, 1.0, 1.05]])
			y += rng.randf_range(0.8, 1.3)
	rings.append_array([[top, 1.0, 1.1]] if coarse else [[top - 0.05, 1.0, 1.1], [top, 0.86, 1.55]])
	var sides := 6 if coarse else 12
	var spin := rng.randf_range(-0.1, 0.1)
	var spots: Array[PackedVector3Array] = []
	for ring: Array in rings:
		var line := PackedVector3Array()
		for k in sides:
			# Je Ecke zwei Punkte dicht beieinander: das ist die Fase.
			var a := TAU * k / 6.0 if coarse else TAU * (k / 2) / 6.0 + (0.09 if k % 2 == 1 else -0.09)
			var p := Vector3(cos(a + spin), 0, sin(a + spin)) * radius * float(ring[1])
			p.y = ring[0] + (p.dot(tip) / radius * 1.3 if ring[0] > top - 0.1 else 0.0)
			line.append(p)
		spots.append(line)
	for j in rings.size() - 1:
		for k in sides:
			var n := (k + 1) % sides
			var quad := [spots[j][k], spots[j][n], spots[j + 1][n], spots[j + 1][k]]
			var out: Vector3 = (spots[0][k] + spots[0][n]) * Vector3(1, 0, 1)
			var steep: Vector3 = (quad[1] - quad[0]).cross(quad[3] - quad[0])
			if steep.dot(out) < 0.0:
				steep = -steep
			var start := b.points.size()
			var edge := 1.18 if not coarse and k % 2 == 0 else 1.0
			for i in 4:
				var light: float = rings[j + (1 if i > 1 else 0)][2] * edge
				b._add(quad[i], steep.normalized(), M.shade(Color(tone.r * light, tone.g * light, tone.b * light)), M.FELS)
			b.corners.append_array([start, start + 1, start + 2, start, start + 2, start + 3])
	var last := spots[-1]
	var up := (last[1] - last[0]).cross(last[sides / 2] - last[0]).normalized()
	up *= signf(up.y)
	var middle := b.points.size()
	b._add(Vector3(0, top - (0.0 if coarse else 0.02), 0), up, M.shade(tone.lightened(0.12)), M.FELS)
	for k in sides:
		b._add(last[k], up, M.shade(tone.lightened(0.22)), M.FELS)
	for k in sides:
		b.corners.append_array([middle, middle + 1 + k, middle + 1 + (k + 1) % sides])


func fels_gletscher__eisblock(_old: ArrayMesh) -> Array[ArrayMesh]:
	var s := Stone.new(141)
	_ice(s)
	_group(s, [[Vector3(-0.35, 0.45, 0), Vector3(1.35, 0.85, 1.05), Vector3(0.08, 0.5, 0.12), 5], [Vector3(1.1, 0.3, 0.3), Vector3(0.75, 0.62, 0.75), Vector3(-0.12, 1.2, -0.2), 4], [Vector3(-1.3, 0.2, -0.45), Vector3(0.5, 0.45, 0.5), Vector3(0.2, 2.2, 0.1), 3]], 4, Vector2(1.7, 1.2), 0.16)
	return s.build(3000, 200)


func fels_saturnringe__ringeis(_old: ArrayMesh) -> Array[ArrayMesh]:
	var s := Stone.new(149)
	_ice(s)
	s.floats = true
	s.ground = -50.0
	s.cover_from = 0.5
	_group(s, [[Vector3(-0.2, 0.1, 0), Vector3(1.3, 0.95, 1.0), Vector3(0.3, 0.4, 0.25), 5], [Vector3(1.15, -0.2, 0.25), Vector3(0.8, 0.75, 0.7), Vector3(-0.3, 1.2, -0.24), 4], [Vector3(-1.2, -0.3, -0.35), Vector3(0.7, 0.6, 0.65), Vector3(0.2, 2.2, 0.4), 4], [Vector3(0.2, 0.8, 0.1), Vector3(0.5, 0.6, 0.45), Vector3(0.4, 0.8, 0.2), 3]], 0, Vector2.ONE)
	return s.build(3000, 220)


static func _ice(s: Stone) -> void:
	s.tones = [Color("#4f9fd8"), Color("#a9dcf8")]
	s.skin = M.KRISTALL
	s.gloss = 0.7
	s.layers = 0.12
	s.layer_high = 0.32
	s.rough = 0.03
	s.cover = Color("#f4faff")
	s.cover_skin = M.SCHNEE
	s.cover_from = 0.4


## Abstand von der Mitte in Pyramidenflächen gemessen: größte Neigung über alle Richtungen.
static func _facets(x: float, z: float, turns: Array, steep: Array) -> float:
	var far := -10.0
	for i in turns.size():
		far = maxf(far, (x * cos(turns[i]) + z * sin(turns[i])) * steep[i])
	return far


## Lavaströme: laufen in Schlangenlinien den Kegel hinab, unten breiter und kühler. 0 kein, 1 Mitte des Stroms.
static func _lava(l: Land, a: float, away: float, y: float, turns: Array) -> float:
	var best := 0.0
	for i in turns.size():
		var at: float = turns[i] + 0.35 * l.noise[0].get_noise_2d(y * 3.0, i * 9.0) + 0.1 * sin(y * 24.0 + i)
		var wide := 0.012 + 0.03 * away
		best = maxf(best, 1.0 - absf(wrapf(a - at, -PI, PI)) * away / wide)
	return best


func fels_frostgipfel__bergspitze(_old: ArrayMesh) -> Array[ArrayMesh]:
	var l := Land.new(101)
	l.height = func(x: float, z: float, r: float, _a: float) -> float:
		# Pyramide mit scharfen Graten wie ein Karling, daneben zwei Nebengipfel auf den Schultern.
		var wx := x + 0.07 * l.noise[0].get_noise_2d(x * 2.0, z * 2.0)
		var wz := z + 0.07 * l.noise[0].get_noise_2d(x * 2.0 + 30.0, z * 2.0)
		var top := 1.12 - 1.72 * _facets(wx, wz, [0.3, 1.75, 2.9, 4.3, 5.4], [1.0, 0.86, 1.06, 0.9, 1.0])
		top = maxf(top, 0.62 - 1.75 * _facets(wx - 0.42, wz + 0.3, [0.9, 2.4, 3.9, 5.5], [1.0, 1.1, 0.9, 1.0]))
		top = maxf(top, 0.5 - 1.6 * _facets(wx + 0.46, wz - 0.26, [0.1, 1.9, 3.3, 4.9], [1.0, 0.9, 1.1, 1.0]))
		var g := l.ridge(x, z, 1.5)
		return lerpf(top, -0.55, smoothstep(0.86, 1.0, r)) + (g - 0.45) * 0.25 * clampf(1.3 - top, 0.25, 1.0) + l.fine(x * 0.5, z * 0.5) * 0.03
	l.rock = [Color("#4a5678"), Color("#8795b4")]
	l.scree = Color("#a8b4cc")
	l.low = Color("#eef4ff")
	l.alp = Color("#eef4ff")
	l.snow = Color("#fcfdff")
	l.snow_from = -0.1
	l.snow_hold = 0.5
	l.bare = 0.56
	l.drops = 1400
	return _peak(l, 33.0, 11000, 4)


func fels_vulkanschlund__vulkanberg(_old: ArrayMesh) -> Array[ArrayMesh]:
	var l := Land.new(105)
	l.height = func(x: float, z: float, r: float, _a: float) -> float:
		var g := l.ridge(x, z, 0.8)
		var cone := 1.3 * pow(clampf(1.0 - r / 1.02, 0.0, 1.0), 1.35) * (0.8 + 0.36 * g)
		var lip := 0.86 + 0.05 * l.fine(x * 0.6, z * 0.6) + clampf((r - 0.17) * 0.8, -0.1, 0.0)
		return minf(cone, lip) - 0.4 * smoothstep(0.88, 1.0, r)
	l.rock = [Color("#33262e"), Color("#6c5058")]
	l.scree = Color("#4a363e")
	l.low = Color("#54404a")
	l.alp = Color("#54404a")
	l.bare = 0.86
	l.drops = 3500
	l.tint = func(s: Land, p: Vector3, up: float, wet: float, hollow: float, spot: float, share: Array) -> Color:
		var c := s.paint(p, up, wet, hollow, spot, share)
		var away := Vector2(p.x, p.z).length()
		var hot := p.y / 0.86
		var stream := _lava(s, atan2(p.z, p.x), away, p.y, [0.4, 1.5, 2.7, 4.0, 5.3])
		if away < 0.15 or (stream > 0.0 and hot > 0.06):
			return Color("#ffb040", 0.0).lerp(Color("#d8380c", 0.0), clampf(1.25 - hot - stream * 0.5 + spot, 0.0, 1.0))
		return c.lerp(Color("#a03a20"), clampf(1.0 + stream * 0.5, 0.0, 0.7) * clampf(hot + 0.2, 0.0, 1.0))
	l.extra = M.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 6
	for i in 13:
		var t := i / 12.0
		var size := lerpf(3.2, 8.5, pow(t, 0.8))
		var p := Vector3(7.0 * t * t, 27.0 + 26.0 * t, -3.0 * t) + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * size * 0.4
		l.extra.blob(p, Vector3(size, size * 0.85, size), Color("#7a4038").lerp(Color("#4a3644"), t).lightened(rng.randf_range(0.0, 0.1)), M.SCHNEE, 0.0, 0.26, i * 3, 1.1)
	return _peak(l, 31.0, 9000, 4)


## Felswand unter offenen Kanten: 5 m breit, wiederholt sich nahtlos, Außenseite zeigt nach +X.
func _wall(seed_: int, tones: Array, bands: Array, cover: Color, step_high: float) -> Array[ArrayMesh]:
	var rough := FastNoiseLite.new()
	rough.seed = seed_
	rough.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	rough.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	rough.fractal_octaves = 4
	rough.frequency = 0.16
	# Rauschen auf einem Kreis läuft am Rand in sich zurück.
	var around := func(u: float, y: float, size: float) -> float:
		return rough.get_noise_3d(cos(TAU * u) * 0.8 * size, y * size * 0.55, sin(TAU * u) * 0.8 * size)
	var depth := func(u: float, y: float) -> float:
		var t: float = -y / step_high + 0.25 * around.call(u, y, 0.6)
		var k := t - floorf(t)
		var jut := fposmod(sin(floorf(t) * 57.3 + seed_) * 437.5, 1.0)
		var next := fposmod(sin(floorf(t + 1.0) * 57.3 + seed_) * 437.5, 1.0)
		var bed := lerpf(jut, next, smoothstep(0.8, 1.0, k)) - 0.4 * (1.0 - smoothstep(0.0, 0.12, k))
		return -0.55 + 0.9 * bed + 0.9 * around.call(u, y, 1.0) + 0.35 * around.call(u, y, 3.0) + minf(-y * 0.05, 1.3) - 0.35 * (1.0 - smoothstep(0.0, 0.7, -y))
	var result: Array[ArrayMesh] = []
	for part: Array in [[84, 26], [22, 6]]:
		var b := M.new()
		# Oben dichter, dort schaut man von der Straße hin.
		var level := func(v: float) -> float: return -41.0 * pow(1.0 - v, 1.55)
		b.grid(part[0], part[1], func(u: float, v: float) -> Vector3:
			var y: float = level.call(v)
			if v >= 1.0:
				return Vector3(-0.7, 0.02, (0.5 - u) * 5.02)
			return Vector3(depth.call(u, y - 0.04), y - 0.04, (0.5 - u) * 5.02), Color.WHITE, M.FELS, 0.0, func(u: float, v: float) -> Color:
			var y: float = level.call(v)
			var n: float = around.call(u, y, 1.4)
			var c := (tones[0] as Color).lerp(tones[1], clampf(0.5 + n * 0.6, 0.0, 1.0))
			if not bands.is_empty():
				c = c.lerp(bands[posmod(floori(-y / step_high + 0.25 * around.call(u, y, 0.6)), bands.size())], 0.65)
			var inner: float = depth.call(u, y) - (depth.call(u, y - 0.5) + depth.call(u, y + 0.5)) * 0.5
			c = c.lightened(clampf(inner * 0.4, 0.0, 0.2)).darkened(clampf(-inner * 0.8, 0.0, 0.4) + 0.25 * smoothstep(8.0, 40.0, -y))
			if cover.a > 0.0:
				# Auf Absätzen und an der Kante hängt Bewuchs.
				var lies: float = maxf(1.0 - smoothstep(0.2, 1.1, -y + n), smoothstep(0.12, 0.3, inner + n * 0.12) * (1.0 - smoothstep(10.0, 30.0, -y)))
				c = c.lerp(cover.darkened(clampf(-n * 0.4, 0.0, 0.3)), lies * 0.9)
			return c)
		# Randnormalen angleichen, damit die Stöße unsichtbar bleiben.
		var wide: int = part[1] + 1
		for r: int in part[0] + 1:
			var n := (b.normals[r * wide] + b.normals[r * wide + wide - 1]).normalized()
			b.normals[r * wide] = n
			b.normals[r * wide + wide - 1] = n
		result.append(b.mesh())
	# Die Außenseite muss nach +X zeigen.
	return result


func fels_grund__cliff_fels(_old: ArrayMesh) -> Array[ArrayMesh]:
	return _wall(3, [Color("#6f665e"), Color("#aaa096")], [], Color("#5f9a40"), 2.6)


func fels_grund__cliff_rot(_old: ArrayMesh) -> Array[ArrayMesh]:
	return _wall(8, [Color("#a8502e"), Color("#dc8a54")], [Color("#b4532f"), Color("#d27a48"), Color("#9a4227"), Color("#e6aa78"), Color("#c4643a")], Color(0, 0, 0, 0), 1.9)


## Teile der alten Fassung mit einer bestimmten Oberfläche, samt Bewegung (Schaum am Wasser).
func _keep(old: ArrayMesh, skin: int, bright := 0.0) -> M:
	var a := old.surface_get_arrays(0)
	var b := M.new()
	b._moving = old.get_meta("anim", false)
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for t in range(0, idx.size(), 3):
		if roundi(a[Mesh.ARRAY_TEX_UV][idx[t]].x) != skin + 1 or a[Mesh.ARRAY_COLOR][idx[t]].get_luminance() < bright:
			continue
		for k in 3:
			var i := idx[t + k]
			if b._moving:
				b.move_a = _custom(a[Mesh.ARRAY_CUSTOM0], i)
				b.move_b = _custom(a[Mesh.ARRAY_CUSTOM1], i)
			b.corners.append(b.points.size())
			b._add(a[Mesh.ARRAY_VERTEX][i], a[Mesh.ARRAY_NORMAL][i], a[Mesh.ARRAY_COLOR][i], skin)
			b.uvs[-1] = a[Mesh.ARRAY_TEX_UV][i]
	return b


static func _custom(from: Variant, i: int) -> Color:
	if from is PackedFloat32Array:
		return Color(from[i * 4], from[i * 4 + 1], from[i * 4 + 2], from[i * 4 + 3])
	return Color(from.decode_half(i * 8), from.decode_half(i * 8 + 2), from.decode_half(i * 8 + 4), from.decode_half(i * 8 + 6))


## Gruppe aus einem großen und mehreren kleineren Blöcken plus Splittern am Fuß.
static func _group(s: Stone, big: Array, splinters: int, around: Vector2, size := 0.18) -> void:
	for b: Array in big:
		s.block(b[0], b[1], b[2], b[3] if b.size() > 3 else 4)
	for i in splinters:
		var a := TAU * (i + s.rng.randf_range(-0.4, 0.4)) / splinters
		var half := size * s.rng.randf_range(0.5, 1.25)
		s.block(Vector3(cos(a) * around.x, half * 0.35, sin(a) * around.y) * s.rng.randf_range(0.92, 1.1), Vector3(half, half * 0.7, half * 0.85), Vector3(s.rng.randf_range(-0.3, 0.3), a, 0.2), 2, 6)


func fels_sonnenwiese__rock(_old: ArrayMesh) -> Array[ArrayMesh]:
	var s := Stone.new(11)
	s.layers = 0.1
	s.layer_high = 0.3
	s.cover = Color("#79b04a")
	_group(s, [[Vector3(-0.15, 0.32, 0), Vector3(0.85, 0.62, 0.78), Vector3(0.1, 0.4, 0.14), 5], [Vector3(0.78, 0.2, 0.3), Vector3(0.5, 0.42, 0.55), Vector3(-0.1, 1.1, -0.2)], [Vector3(0.35, 0.1, -0.68), Vector3(0.42, 0.3, 0.36), Vector3(0.2, 2.0, 0.1), 3]], 5, Vector2(1.18, 0.98), 0.14)
	return s.build(4200, 230)


func fels_adlerhorst__almfels(_old: ArrayMesh) -> Array[ArrayMesh]:
	var s := _alp(21)
	s.tones = [Color("#737481"), Color("#a9a7ae")]
	s.cover = Color("#7fb04e")
	return s.build(5200, 260)


func fels_frostgipfel__schneefels(_old: ArrayMesh) -> Array[ArrayMesh]:
	var s := _alp(27)
	s.tones = [Color("#59647f"), Color("#8b96ad")]
	s.cover = Color("#f4f9ff")
	s.cover_skin = M.SCHNEE
	s.cover_from = 0.45
	return s.build(5200, 280)


func _alp(seed_: int) -> Stone:
	var s := Stone.new(seed_)
	s.layers = 0.2
	s.layer_high = 0.24
	_group(s, [[Vector3(-0.35, 0.5, 0.05), Vector3(1.2, 0.92, 0.95), Vector3(0.12, 0.5, 0.2), 5], [Vector3(1.15, 0.28, 0.25), Vector3(0.82, 0.58, 0.75), Vector3(-0.1, 1.3, -0.24), 4], [Vector3(-1.35, 0.18, -0.35), Vector3(0.6, 0.4, 0.6), Vector3(0.2, 2.2, 0.1), 3], [Vector3(0.45, 0.2, -0.95), Vector3(0.55, 0.36, 0.4), Vector3(-0.2, 0.3, 0.3), 3]], 6, Vector2(1.85, 1.2), 0.18)
	return s


func fels_goldmine__goldfels(_old: ArrayMesh) -> Array[ArrayMesh]:
	var s := Stone.new(33)
	s.tones = [Color("#5c4e4c"), Color("#8c7b74")]
	s.layers = 0.08
	s.special = "gold"
	_group(s, [[Vector3(-0.1, 0.55, 0), Vector3(1.0, 0.95, 0.95), Vector3(0.15, 0.3, 0.1), 5], [Vector3(0.95, 0.3, 0.35), Vector3(0.62, 0.55, 0.6), Vector3(-0.2, 1.0, -0.2), 4], [Vector3(-0.8, 0.25, 0.65), Vector3(0.55, 0.45, 0.5), Vector3(0.1, 2.2, 0.2), 4]], 4, Vector2(1.45, 1.3), 0.17)
	# Goldadern treten als Kristalldrusen und Klumpen heraus.
	s.foreign = M.new()
	for spot: Array in [[Vector3(-0.15, 1.35, 0.1), Vector3(0.1, 1, 0.1), 0.42], [Vector3(0.95, 0.75, 0.4), Vector3(0.6, 1, 0.3), 0.32], [Vector3(-0.85, 0.6, 0.8), Vector3(-0.5, 0.8, 0.7), 0.3], [Vector3(0.45, 0.75, -0.75), Vector3(0.4, 0.7, -1), 0.26]]:
		for k in 6:
			var dir: Vector3 = ((spot[1] as Vector3).normalized() + Vector3(s.rng.randf_range(-1, 1), s.rng.randf_range(-1, 1), s.rng.randf_range(-1, 1)) * 0.65).normalized()
			var long: float = spot[2] * s.rng.randf_range(0.5, 1.0)
			s.foreign.spike(spot[0] - dir * 0.12, spot[0] + dir * long * 0.7, long * 0.24, Color("#ffc62e").darkened(s.rng.randf_range(0.0, 0.15)), M.LACK, 0.9, 6)
	return s.build(4200, 300)


func fels_kaktuscanyon__rotfels(_old: ArrayMesh) -> Array[ArrayMesh]:
	var s := Stone.new(45)
	_red(s)
	# Aufeinander liegende Platten, die obere kragt über.
	_group(s, [[Vector3(-0.2, 0.45, 0), Vector3(2.0, 0.75, 1.4), Vector3(0.02, 0.2, 0.05), 5], [Vector3(-0.45, 1.45, 0.05), Vector3(1.35, 0.55, 1.05), Vector3(-0.04, 0.6, -0.05), 4], [Vector3(-0.3, 2.25, 0), Vector3(1.05, 0.5, 0.9), Vector3(0.05, 1.1, 0.07), 4], [Vector3(1.75, 0.3, 0.55), Vector3(0.85, 0.62, 0.8), Vector3(0.1, 0.9, -0.15), 4]], 6, Vector2(2.5, 1.7), 0.24)
	return s.build(6000, 320)


func _red(s: Stone) -> void:
	s.tones = [Color("#a8502e"), Color("#dc8a54")]
	s.bands = [Color("#b4532f"), Color("#d27a48"), Color("#9a4227"), Color("#e6aa78"), Color("#c4643a"), Color("#d98c58")]
	s.layers = 0.2
	s.layer_high = 0.26


func fels_kaktuscanyon__felsbogen(_old: ArrayMesh) -> Array[ArrayMesh]:
	var s := Stone.new(49)
	_red(s)
	s.layer_high = 0.75
	s.deep = 3.4
	s.tube(func(t: float) -> Vector3:
		var a := PI * (1.0 - t)
		return Vector3(cos(a) * 5.0 + 0.2, sin(a) * 11.0 - 3.4 + 0.5 * sin(t * 9.0), 0.5 * sin(t * 5.0)),
		func(t: float) -> float: return lerpf(1.3, 2.6, pow(absf(t * 2.0 - 1.0), 2.2)), 96, 34)
	s.block(Vector3(-5.4, 0.2, 0.3), Vector3(1.7, 3.2, 2.3), Vector3(0, 0.3, 0.06), 4)
	s.block(Vector3(5.9, 0.0, -0.2), Vector3(2.0, 3.0, 2.4), Vector3(0, 0.8, -0.08), 4)
	s.block(Vector3(6.2, 3.3, 0.1), Vector3(1.5, 1.6, 1.6), Vector3(0.1, 0.2, 0.1), 4)
	for i in 6:
		s.block(Vector3([-6.6, -3.6, 3.8, 7.6, -5.8, 5.6][i], 0.1, [1.6, 1.9, -1.8, 1.7, -2.0, 2.2][i]), Vector3(0.6, 0.5, 0.55) * s.rng.randf_range(0.7, 1.3), Vector3(0.2, i, 0.1), 2, 6)
	return s.build(9000, 620)


## Turm aus Säulen und Blöcken mit durchlaufenden Schichten.
func _tower(s: Stone, high: float, wide: Vector2, low: float) -> void:
	s.layers = 0.22
	s.layer_high = 0.85
	s.deep = 6.6
	s.rough = 0.06
	for c: Array in [[0.0, 0.0, 1.0, 0.36], [0.42, 0.2, 0.72, 0.32], [-0.42, 0.12, 0.62, 0.34], [0.12, -0.42, 0.52, 0.32], [-0.2, 0.46, 0.4, 0.32], [0.62, -0.28, 0.3, 0.26], [-0.66, -0.3, 0.24, 0.24]]:
		var top: float = high * c[2]
		var half := (top - low) * 0.5
		s.block(Vector3(c[0] * wide.x, low + half, c[1] * wide.y), Vector3(c[3] * wide.x, half * 1.04, c[3] * wide.y * 1.15), Vector3(s.rng.randf_range(-0.05, 0.05), s.rng.randf_range(-0.5, 0.5), s.rng.randf_range(-0.05, 0.05)), 5 if c[2] > 0.6 else 4, 10, 20.0)


func fels_adlerhorst__felsnadel(_old: ArrayMesh) -> Array[ArrayMesh]:
	var s := Stone.new(61)
	_tower(s, 11.4, Vector2(4.3, 3.4), -4.2)
	s.tones = [Color("#6f6d7b"), Color("#aba8b2")]
	s.cover = Color("#7fa84e")
	s.cover_from = 0.7
	return s.build(8000, 420)


func fels_klippen__brandungsfels(old: ArrayMesh) -> Array[ArrayMesh]:
	var s := Stone.new(67)
	_tower(s, 12.4, Vector2(4.9, 3.8), -6.0)
	s.tones = [Color("#6f6872"), Color("#a69c98")]
	s.cover = Color("#86a85a")
	s.cover_from = 0.72
	s.cover_low = 2.5
	s.foreign = _keep(old, M.LACK)
	return s.build(7600, 620)


func fels_passage__felsnadel_wasser(old: ArrayMesh) -> Array[ArrayMesh]:
	var s := Stone.new(71)
	_tower(s, 10.3, Vector2(4.1, 3.3), -4.4)
	s.tones = [Color("#6c6878"), Color("#a29fae")]
	s.cover = Color("#6f9e4c")
	s.cover_low = 1.5
	s.foreign = _keep(old, M.LACK)
	return s.build(6400, 460)


func fels_mondbasis__mondfels(_old: ArrayMesh) -> Array[ArrayMesh]:
	var s := Stone.new(75)
	s.tones = [Color("#85869a"), Color("#b4b4c4")]
	s.rough = 0.085
	_group(s, [[Vector3(-0.3, 0.38, 0), Vector3(1.05, 0.8, 0.85), Vector3(0.1, 0.4, 0.15), 5], [Vector3(0.95, 0.2, 0.2), Vector3(0.7, 0.5, 0.65), Vector3(-0.1, 1.2, -0.2), 4], [Vector3(-1.1, 0.12, 0.35), Vector3(0.5, 0.34, 0.5), Vector3(0.2, 2.0, 0.1), 3]], 6, Vector2(1.55, 1.05), 0.14)
	# Einschläge: kleine Mulden mit hellem Rand.
	for i in 16:
		var at := s.points[s.rng.randi() % 10242]
		var reach := s.rng.randf_range(0.1, 0.28)
		for k in s.points.size():
			var away := s.points[k].distance_to(at) / reach
			if away < 1.4 and s.owner[k] == 0:
				var out := (s.points[k] - Vector3(-0.3, 0.38, 0)).normalized()
				s.points[k] += out * reach * (0.12 * exp(-pow((away - 1.0) * 5.0, 2.0)) - 0.3 * (1.0 - smoothstep(0.4, 1.0, away)))
	return s.build(4600, 260)


func fels_vulkanschlund__glutfels(_old: ArrayMesh) -> Array[ArrayMesh]:
	var s := Stone.new(81)
	s.tones = [Color("#2e2734"), Color("#564a5c")]
	s.layers = 0.08
	s.special = "glut"
	_group(s, [[Vector3(-0.3, 0.45, 0.05), Vector3(1.2, 0.9, 1.1), Vector3(0.1, 0.4, 0.14), 5], [Vector3(1.15, 0.25, 0.3), Vector3(0.78, 0.55, 0.8), Vector3(-0.1, 1.2, -0.24), 5], [Vector3(-0.9, 0.2, -0.95), Vector3(0.7, 0.45, 0.6), Vector3(0.2, 2.2, 0.1), 4]], 6, Vector2(1.75, 1.5), 0.18)
	return s.build(8400, 330)


func fels_saturnringe__ringfels(_old: ArrayMesh) -> Array[ArrayMesh]:
	var s := Stone.new(85)
	s.tones = [Color("#8e6452"), Color("#d2a484")]
	s.special = "ring"
	s.floats = true
	s.ground = -50.0
	s.layers = 0.12
	s.layer_high = 0.4
	s.rough = 0.08
	_group(s, [[Vector3(-0.2, 0.25, 0), Vector3(1.25, 1.15, 1.05), Vector3(0.3, 0.4, 0.3), 5], [Vector3(0.95, -0.25, 0.3), Vector3(0.75, 0.7, 0.7), Vector3(-0.3, 1.2, -0.24), 4], [Vector3(-0.9, -0.4, -0.45), Vector3(0.6, 0.5, 0.6), Vector3(0.2, 2.2, 0.4), 3]], 0, Vector2.ONE)
	return s.build(3800, 230)


func fels_wasserfall__moosstein(_old: ArrayMesh) -> Array[ArrayMesh]:
	var s := Stone.new(91)
	s.tones = [Color("#5f6d6e"), Color("#93a09c")]
	s.layers = 0.1
	s.layer_high = 0.34
	s.cover = Color("#5f9c40")
	s.cover_from = 0.3
	_group(s, [[Vector3(-0.3, 0.42, 0), Vector3(1.1, 0.86, 0.92), Vector3(0.1, 0.4, 0.14), 5], [Vector3(1.05, 0.22, 0.25), Vector3(0.75, 0.52, 0.72), Vector3(-0.1, 1.2, -0.2), 4], [Vector3(-1.2, 0.15, -0.3), Vector3(0.55, 0.4, 0.55), Vector3(0.2, 2.2, 0.1), 3]], 5, Vector2(1.7, 1.15), 0.16)
	# Kleine Orchideen im Moos
	s.foreign = M.new()
	M.detail = 0.5
	for i in 5:
		var p := Vector3([-0.5, 0.1, 1.0, -0.9, 0.6][i], [1.22, 1.2, 0.72, 0.85, 0.72][i], [0.35, -0.25, 0.3, 0.45, 0.6][i])
		for k in 4:
			var a := TAU * k / 4.0 + i
			s.foreign.blob(p + Vector3(cos(a) * 0.06, 0.05, sin(a) * 0.06), Vector3(0.055, 0.022, 0.055), Color("#ff8a5a"), M.LAUB, 0.0, 0.0, 0, 0.6)
	M.detail = 1.0
	return s.build(4800, 270)
