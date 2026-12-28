extends "res://tools/verfeinern.gd"
## Grundlage für die Bauer der Tiere und Figuren (tools/wesen_*.gd). Jede Funktion m_<name>(b) baut ein Modell,
## es ersetzt das gleichnamige in seiner Packung (scripts/model_index.gd), die grobe Fassung entsteht daraus von selbst:
##   godot --headless --path . --xr-mode off -s tools/wesen_wiese.gd -- [nur=kuh,schaf] [probe=<Datei.res>]
## probe legt alles in eine eigene Packung, statt models/ zu ändern. Modelle schauen nach -Z, Boden bei y = 0, Meter.
const M := preload("res://tools/modellbau.gd")
const Koerper := preload("res://tools/koerper.gd")
const Figuren := preload("res://tools/figuren_modelle.gd")
const FELL := 6
const HAUT := 5
## Dreiecke der groben Fassung je Name, sonst 450. 0 = die vorhandene grobe Fassung bleibt
var fern := {}


func _initialize() -> void:
	var args := {}
	for word in OS.get_cmdline_user_args():
		args[word.get_slice("=", 0)] = word.substr(word.find("=") + 1)
	var only := Array(args.get("nur", "").split(",", false))
	for i in 20:
		var y := 1.0 - (i + 0.5) / 10.0
		_rays.append(Vector3(cos(i * 2.39996) * sqrt(1.0 - y * y), y, sin(i * 2.39996) * sqrt(1.0 - y * y)))
	var jobs: Array[Dictionary] = []
	for method in get_script().get_script_method_list():
		var kind: String = method.name.substr(2)
		if method.name.begins_with("m_") and (only.is_empty() or kind in only) and not jobs.any(func(j: Dictionary) -> bool: return j.kind == kind):
			jobs.append({kind = kind})
	var began := Time.get_ticks_msec()
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(func(i: int) -> void: _bauen(jobs[i]), jobs.size()))
	var index: Dictionary = load("res://scripts/model_index.gd").WHERE
	var packs := {}
	for job in jobs:
		var where: String = args.get("probe", "")
		if where == "":
			if not index.has(job.kind):
				print("FEHLER: %s fehlt in model_index.gd" % job.kind)
				continue
			where = "res://models/%s.res" % index[job.kind]
		if not packs.has(where):
			packs[where] = load(where) if ResourceLoader.exists(where) and not args.has("probe") else ModelPack.new()
		var pack: ModelPack = packs[where]
		for part: String in (["", "_lod"] if fern.get(job.kind, 450) > 0 or args.has("probe") else [""]):
			var b: M = job["b" + part]
			var mesh := b.mesh()
			mesh.resource_name = job.kind + part
			var old: ArrayMesh = pack.meshes.get(job.kind + part)
			if old:
				for key in old.get_meta_list():
					if key != "anim":
						mesh.set_meta(key, old.get_meta(key))
			pack.meshes[job.kind + part] = mesh
		var box: AABB = pack.meshes[job.kind].get_aabb()
		print("MODELL %-18s %5d / %4d Dreiecke, von %s Größe %s" % [job.kind, job.b.corners.size() / 3, job.b_lod.corners.size() / 3, box.position.snapped(Vector3.ONE * 0.01), box.size.snapped(Vector3.ONE * 0.01)])
	for where: String in packs:
		if ResourceSaver.save(packs[where], where, ResourceSaver.FLAG_COMPRESS):
			print("FEHLER beim Speichern: ", where)
	print("gebaut: %d in %.0f s" % [jobs.size(), (Time.get_ticks_msec() - began) / 1000.0])
	quit()


func _bauen(job: Dictionary) -> void:
	var b := M.new()
	call("m_" + job.kind, b)
	var box := AABB(b.points[0], Vector3.ZERO)
	for p in b.points:
		box = box.expand(p)
	_shade(b.points, b.normals, b.uvs, b.corners, box, 60.0, box.position.y > -0.5)
	for i in b.colors.size():
		if b.colors[i].a < 0.1:
			b.uvs[i].y = 0.0
	job.b = b
	# Grobe Fassung: dieselbe Haut, stark ausgedünnt.
	var f := Figuren.Form.new()
	f.points = b.points
	f.normals = b.normals
	f.colors = b.colors
	f.uvs = b.uvs
	# Umlauf angleichen, sonst hebt sich beim Ausdünnen alles auf.
	for t in range(0, b.corners.size(), 3):
		var a := b.corners[t]
		var c := b.corners[t + 1]
		var d := b.corners[t + 2]
		var turned := (b.points[d] - b.points[a]).cross(b.points[c] - b.points[a]).dot(b.normals[a] + b.normals[c] + b.normals[d]) < 0.0
		f.corners.append_array(PackedInt32Array([a, d, c] if turned else [a, c, d]))
	var worth := PackedFloat32Array()
	worth.resize(f.points.size())
	worth.fill(1.0)
	var goal: int = fern.get(job.kind, 450)
	var kept := Figuren.simplify(f, f.corners, worth, goal if goal > 0 else 450)
	var g := M.new()
	g._moving = b._moving
	var to: Dictionary[int, int] = {}
	for i in kept:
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


# --- Bausteine ---

## Beide Seiten: build(side) mit side = -1 und 1.
func _paar(build: Callable) -> void:
	for side: float in [-1.0, 1.0]:
		build.call(side)


## Auge aus Augapfel, Iris, Pupille, Glanzpunkt und Lidern. to = Blickrichtung, r = Halbmesser.
func _auge(b: M, at: Vector3, r: float, to: Vector3, iris := Color("#4a2a14"), lid := Color("#3a2a20"), white := Color("#f4efe6"), closed := 0.28) -> void:
	var before := b.place
	var fine := clampf(r / 0.055, 0.55, 1.0)   # winzige Augen brauchen weniger Ecken
	var z := to.normalized()
	var x := Vector3.UP.cross(z).normalized()
	b.place = before * Transform3D(Basis(x, z.cross(x), z), at)
	b.blob(Vector3.ZERO, Vector3.ONE * r, white, 0, 0.9, 0.0, 0, 0.55 * fine)
	b.blob(Vector3(0, 0, r * 0.5), Vector3(0.84, 0.84, 0.56) * r, iris, 0, 0.95, 0.0, 0, 0.5 * fine)
	b.blob(Vector3(0, 0, r * 0.68), Vector3(0.52, 0.52, 0.43) * r, Color("#0c0a0c"), 0, 1.0, 0.0, 0, 0.42 * fine)
	b.blob(Vector3(r * 0.3, r * 0.34, r * 0.99), Vector3.ONE * r * 0.16, Color.WHITE, 0, -1.0, 0.0, 0, 0.3)
	# Lider als Schalen, oben weiter herunter als unten
	for part: Array in [[1.0, closed], [-1.0, closed * 0.45]]:
		b.grid(3, 8, func(u: float, v: float) -> Vector3:
			var a := PI * u
			var h: float = lerpf(PI / 2.0, PI / 2.0 - PI * part[1] * 1.15, v) * part[0]
			return Vector3(-cos(a) * cos(h) , sin(h), sin(a) * cos(h)) * r * 1.09, lid, FELL)
	b.place = before


## Büschel aus gebogenen Haaren oder Federn: count Strähnen um at in Richtung to, Länge long, Breite wide.
func _bueschel(b: M, at: Vector3, to: Vector3, count: int, long: float, wide: float, spread: float, c: Color, seed_ := 1, skin := 6, droop := 0.25) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var up := to.normalized()
	for i in count:
		var side := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).cross(up).normalized()
		var root := at + side * rng.randf() * spread * 0.6
		var way := (up + side * rng.randf_range(0.1, 0.9) * spread / maxf(long, 0.01)).normalized()
		var size := long * rng.randf_range(0.65, 1.1)
		var flat := way.cross(up if absf(way.dot(up)) < 0.98 else side).normalized()
		var tone := c.lightened(rng.randf_range(0.0, 0.16)).darkened(rng.randf_range(0.0, 0.16))
		b.grid(4, 4, func(u: float, v: float) -> Vector3:
			var a := TAU * u
			var w := wide * (1.0 - v * v) * (0.55 + 0.45 * sin(PI * minf(v + 0.35, 1.0)))
			var mid := root + way * size * v + Vector3.DOWN * droop * size * v * v
			return mid + flat * cos(a) * w + flat.cross(way) * sin(a) * w * 0.35, tone, skin, 0.0, func(_u: float, v: float) -> Color: return tone.darkened(0.25 * (1.0 - v)))
