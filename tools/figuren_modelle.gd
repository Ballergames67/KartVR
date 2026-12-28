extends SceneTree
## Macht aus der Ausgangsfassung der Fahrer, Fahrzeuge und Hände die Fassung fürs Spiel:
##   godot --headless --path . --xr-mode off -s tools/figuren_modelle.gd -- roh=<Ordner mit der Ausgangsfassung> [nach=<Zielordner>] [nur=driver_fuchs,kart_]
## Die Ausgangsfassung liegt im Git-Stand von 0.7 unter models/. Fertige Dateien werden als Eingabe abgelehnt, nie doppelt bearbeitet.
## 1. Jedes Teil bekommt die passende Oberfläche: Stoff, Leder, Haut, Fell, Lack, Gummi. Augen, Auspuff und Lack werden nachgemalt.
## 2. Fellbüschel, Schuppen und Nieten kommen dazu.
## 3. Mittlere und ferne Fassung entstehen neu aus der feinen: Kanten werden dort zusammengelegt, wo man es am wenigsten sieht.
## Skelett, Knochengewichte, Maße und Metadaten bleiben.

const DONE := "figuren"
enum { HIPS, CHEST, HEAD, LIDS, MOUTH, EAR_L, EAR_R, ARM_L, FORE_L, HAND_L, ARM_R, FORE_R, HAND_R, LEG_L, SHIN_L, LEG_R, SHIN_R, TAIL }
const LACK := 0.0
const GUMMI := 4.0
## Feine Narbung: Haut ist matt bis feucht, Leder dunkler und glänzender.
const HAUT := 5.0
const FELL := 6.0
const STOFF := 13.0
## Die Flächen sind verschieden hell, das wird hier ausgeglichen.
const TONE := {LACK: 1.0, GUMMI: 1.12, HAUT: 0.96, FELL: 1.0, STOFF: 1.09}

## Woraus der Kopf ist. Was fehlt, hat Fell.
const COVER := {lola = "haut", olaf = "haut", kosmo = "haut", roboter = "blech", alien = "nass", geist = "haut", mumie = "stoff", kuerbis = "haut",
	krokodil = "schuppen", frosch = "nass", hai = "nass", drache = "schuppen", trixi = "schuppen", krake = "nass", pinguin = "feder", eule = "feder", huhn = "feder"}
## Dreiecke: fein, mittel, fern.
const LIMITS := {driver = [40000, 15600, 2450], kart = [56000, 16000, 2900], bike = [42000, 12500, 2300]}

## Tiefe der Stofffalten und Weg von der Schulter bis zum Ellbogen (wie ARM in driver_rig.gd), in Metern.
const FOLD := 0.006
const ELBOW := 0.29

var _jobs: Array[Dictionary] = []


class Form:
	## Ein Modell als offene Listen.
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var tint := PackedByteArray()
	var corners := PackedInt32Array()

	func copy_from(other: Form, i: int) -> int:
		points.append(other.points[i])
		normals.append(other.normals[i])
		colors.append(other.colors[i])
		uvs.append(other.uvs[i])
		if not other.bones.is_empty():
			for k in 4:
				bones.append(other.bones[i * 4 + k])
				weights.append(other.weights[i * 4 + k])
		if not other.tint.is_empty():
			tint.append(other.tint[i])
		return points.size() - 1

	func copy() -> Form:
		var f := Form.new()
		for part: String in ["points", "normals", "colors", "uvs", "bones", "weights", "tint", "corners"]:
			f.set(part, get(part).duplicate())
		return f


func _initialize() -> void:
	var args := {nach = "res://models", nur = ""}
	for word in OS.get_cmdline_user_args():
		args[word.get_slice("=", 0)] = word.get_slice("=", 1)
	var began := Time.get_ticks_msec()
	var wanted := Array(args.nur.split(",", false))
	var packs: Dictionary[String, ModelPack] = {}
	for file in DirAccess.get_files_at(args.roh):
		var pack_name := file.get_basename()
		if not file.ends_with(".res") or not (wanted.is_empty() or wanted.any(func(w: String) -> bool: return pack_name.begins_with(w))):
			continue
		var pack: ModelPack = ResourceLoader.load(args.roh.path_join(file), "", ResourceLoader.CACHE_MODE_IGNORE)
		if pack.has_meta(DONE):
			print("schon bearbeitet, das ist keine Ausgangsfassung: ", file)
			continue
		packs[pack_name] = pack
		for kind in pack.meshes:
			if not (kind.ends_with("_mid") or kind.ends_with("_lod")):
				_jobs.append({pack = pack_name, kind = kind, form = _read(pack.meshes[kind]), out = []})
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(func(i: int) -> void: _work(_jobs[i]), _jobs.size()))
	for job in _jobs:
		var pack := packs[job.pack]
		var words := ""
		for level in job.out.size():
			var kind: String = job.kind + ["", "_mid", "_lod"][level]
			var old := pack.meshes[kind]
			var fresh := _write(job.out[level], old)
			words += "  %d -> %d" % [old.surface_get_array_index_len(0) / 3, fresh.surface_get_array_index_len(0) / 3]
			pack.meshes[kind] = fresh
		print("TEIL ", job.kind, words)
	for pack_name in packs:
		packs[pack_name].set_meta(DONE, 1)
		if ResourceSaver.save(packs[pack_name], "%s/%s.res" % [args.nach, pack_name], ResourceSaver.FLAG_COMPRESS):
			print("FEHLER beim Speichern: ", pack_name)
	print("FERTIG %d Modelle, %.0f s" % [_jobs.size(), (Time.get_ticks_msec() - began) / 1000.0])
	quit()


func _read(mesh: ArrayMesh) -> Form:
	var arrays := mesh.surface_get_arrays(0)
	var f := Form.new()
	f.points = arrays[Mesh.ARRAY_VERTEX]
	f.normals = arrays[Mesh.ARRAY_NORMAL]
	f.colors = arrays[Mesh.ARRAY_COLOR]
	f.uvs = arrays[Mesh.ARRAY_TEX_UV]
	f.corners = arrays[Mesh.ARRAY_INDEX]
	if arrays[Mesh.ARRAY_BONES] != null:
		f.bones = PackedInt32Array(arrays[Mesh.ARRAY_BONES])
		f.weights = PackedFloat32Array(arrays[Mesh.ARRAY_WEIGHTS])
	f.tint = mesh.get_meta("tint", PackedByteArray())
	return f


func _write(f: Form, old: ArrayMesh) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = f.points
	arrays[Mesh.ARRAY_NORMAL] = f.normals
	arrays[Mesh.ARRAY_COLOR] = f.colors
	arrays[Mesh.ARRAY_TEX_UV] = f.uvs
	arrays[Mesh.ARRAY_INDEX] = f.corners
	if not f.bones.is_empty():
		arrays[Mesh.ARRAY_BONES] = f.bones
		arrays[Mesh.ARRAY_WEIGHTS] = f.weights
	var fresh := ArrayMesh.new()
	fresh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, old.surface_get_format(0) & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	fresh.resource_name = old.resource_name
	fresh.custom_aabb = old.custom_aabb
	for key in old.get_meta_list():
		fresh.set_meta(key, f.tint if key == "tint" and not f.tint.is_empty() else old.get_meta(key))
	return fresh


func _work(job: Dictionary) -> void:
	var f: Form = job.form
	var kind: String = job.kind
	var family := kind.get_slice("_", 0)
	var parts := _parts(f)
	var worth := PackedFloat32Array()  # Wie genau eine Ecke stimmen muss
	worth.resize(f.points.size())
	worth.fill(1.0)
	match family:
		"driver":
			_dress(f, parts, kind.trim_prefix("driver_"), worth)
			_folds(f, parts)
		"kart", "bike":
			_paint_vehicle(f, parts, kind, worth)
		_:
			_paint_hands(f, parts, kind)
			job.out = [_packed(f, f.corners)]
			return
	var limits: Array = LIMITS[family]
	var extras := [_extras(f, parts, kind, 0), _extras(f, parts, kind, 1), _extras(f, parts, kind, 2)]
	var corners := f.corners
	for level in 3:
		var extra: Form = extras[level]
		corners = _without_small(f, corners, parts, [0.0, 0.009, 0.034][level])
		if level == 1:
			for p in parts:
				if p.has("cockpit"):
					for i: int in p.points:
						worth[i] = 1.0
		if level == 2:
			for i in worth.size():
				worth[i] = 11.0 if worth[i] > 500.0 else minf(worth[i], 4.0)
		_lift(f, parts, [0.0, 0.0012, 0.005][level])
		corners = simplify(f, corners, worth, limits[level] - extra.corners.size() / 3)
		var done := _packed(f, corners)
		_append(done, extra)
		job.out.append(done)


static func _append(f: Form, more: Form) -> void:
	var start := f.points.size()
	f.points.append_array(more.points)
	f.normals.append_array(more.normals)
	f.colors.append_array(more.colors)
	f.uvs.append_array(more.uvs)
	f.bones.append_array(more.bones)
	f.weights.append_array(more.weights)
	f.tint.append_array(more.tint)
	for i in more.corners:
		f.corners.append(start + i)


## Nur die benutzten Ecken, neu gezählt.
static func _packed(f: Form, corners: PackedInt32Array) -> Form:
	var out := Form.new()
	var to := PackedInt32Array()
	to.resize(f.points.size())
	to.fill(-1)
	for i in corners:
		if to[i] < 0:
			to[i] = out.copy_from(f, i)
		out.corners.append(to[i])
	return out


# --- Teile finden ---

static func _weld(f: Form) -> PackedInt32Array:
	var ids: Dictionary[Vector3i, int] = {}
	var weld := PackedInt32Array()
	weld.resize(f.points.size())
	for i in f.points.size():
		var key := Vector3i((f.points[i] * 5000.0).round())
		var id: int = ids.get(key, -1)
		if id < 0:
			id = ids.size()
			ids[key] = id
		weld[i] = id
	return weld


static func _find(root: PackedInt32Array, x: int) -> int:
	while root[x] != x:
		root[x] = root[root[x]]
		x = root[x]
	return x


## Zusammenhängende Teile mit Mitte, Größe, mittlerer Farbe, Knochen und Anteil Spielerfarbe.
func _parts(f: Form) -> Array[Dictionary]:
	var weld := _weld(f)
	var root := PackedInt32Array(range(weld.size()))
	for t in range(0, f.corners.size(), 3):
		var a := _find(root, weld[f.corners[t]])
		root[_find(root, weld[f.corners[t + 1]])] = a
		root[_find(root, weld[f.corners[t + 2]])] = _find(root, a)
	var known: Dictionary[int, Dictionary] = {}
	var parts: Array[Dictionary] = []
	for t in range(0, f.corners.size(), 3):
		var r := _find(root, weld[f.corners[t]])
		if not known.has(r):
			known[r] = {tris = [], low = Vector3.INF, high = -Vector3.INF, tone = Color(0, 0, 0, 0), votes = {}, tint = 0.0, area = 0.0}
			parts.append(known[r])
		var p := known[r]
		p.tris.append(t)
		p.area += (f.points[f.corners[t + 1]] - f.points[f.corners[t]]).cross(f.points[f.corners[t + 2]] - f.points[f.corners[t]]).length() * 0.5
		for k in 3:
			var i := f.corners[t + k]
			p.low = p.low.min(f.points[i])
			p.high = p.high.max(f.points[i])
			p.tone += f.colors[i]
			if not f.tint.is_empty():
				p.tint += f.tint[i] / 255.0
			if not f.bones.is_empty():
				var strongest := i * 4
				for j in 4:
					if f.weights[i * 4 + j] > f.weights[strongest]:
						strongest = i * 4 + j
				p.votes[f.bones[strongest]] = p.votes.get(f.bones[strongest], 0) + 1
	for p in parts:
		var count: float = p.tris.size() * 3.0
		p.tone /= count
		p.tint /= count
		p.middle = (p.low + p.high) * 0.5
		p.size = p.high - p.low
		# Wie voll ein Teil seinen Kasten füllt: Riemen, Nähte und Drähte liegen unter 0.1.
		p.fill = p.area / maxf(2.0 * (p.size.x * p.size.y + p.size.y * p.size.z + p.size.z * p.size.x), 1e-6)
		p.bone = 0
		for b: int in p.votes:
			if p.votes[b] > p.votes.get(p.bone, 0):
				p.bone = b
		var used: Dictionary[int, bool] = {}
		for t: int in p.tris:
			for k in 3:
				used[f.corners[t + k]] = true
		p.points = PackedInt32Array(used.keys())
	return parts


## Iris, Pupille, Glanzpunkt: kleine glänzende Teile vorn am Kopf.
static func _is_iris(p: Dictionary) -> bool:
	return p.bone == HEAD and p.get("eye", "") != "ball" and p.tone.a < 0.8 and p.size.length() < 0.16 and p.middle.z < -0.1


## Aufgesetzte flache Teile (Iris, Naht, Aufkleber, Spiegelglas) etwas anheben: die gröbere Form darunter würde sie sonst verdecken.
static func _lift(f: Form, parts: Array[Dictionary], high: float) -> void:
	if high <= 0.0:
		return
	for p in parts:
		var iris := _is_iris(p)
		var thin: float = minf(p.size.x, minf(p.size.y, p.size.z))
		if not iris and (thin > 0.02 or p.size.length() < 0.03 or p.size.length() > 0.45):
			continue
		# Pupille über Iris, Glanzpunkt über Pupille: je kleiner, desto weiter vorn.
		if iris:
			if high > 0.002:
				var ahead := Vector3.ZERO
				for i: int in p.points:
					ahead += f.normals[i]
				ahead = ahead.normalized() * high * (1.0 + clampf((0.13 - p.size.length()) * 10.0, 0.0, 1.0))
				for i: int in p.points:
					f.points[i] += ahead
			continue
		for i: int in p.points:
			f.points[i] += f.normals[i] * high


## Teile unter der Größe least weglassen (in der Ferne kleiner als ein Bildpunkt).
static func _without_small(f: Form, corners: PackedInt32Array, parts: Array[Dictionary], least: float) -> PackedInt32Array:
	var gone := PackedByteArray()
	gone.resize(f.points.size())
	for p in parts:
		var small: bool = p.size.length() < least and p.get("eye", "") == ""
		if small or p.has("gone") or least > 0.0 and p.get("seam", false) or least > 0.02 and p.get("tread", false):
			for i: int in p.points:
				gone[i] = 1
	var out := PackedInt32Array()
	for t in range(0, corners.size(), 3):
		if gone[corners[t]] == 0:
			out.append_array([corners[t], corners[t + 1], corners[t + 2]])
	return out


static func _skin(f: Form, p: Dictionary, layer: float, gloss := -1.0) -> void:
	p.layer = layer
	var tone: float = TONE.get(layer, 1.0)
	for i: int in p.points:
		f.uvs[i].x = layer + 1.0
		var c := f.colors[i]
		f.colors[i] = Color(minf(c.r * tone, 1.0), minf(c.g * tone, 1.0), minf(c.b * tone, 1.0), c.a if gloss < 0.0 else 1.0 - gloss * 0.5)


static func _near(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()


# --- Fahrer ---

func _dress(f: Form, parts: Array[Dictionary], id: String, worth: PackedFloat32Array) -> void:
	var cover: String = COVER.get(id, "fell")
	var main: Dictionary = {}
	for p in parts:
		if p.bone == HEAD and p.tone.a > 0.8 and (main.is_empty() or p.tris.size() > main.tris.size()):
			main = p
	for p in parts:
		var matt: bool = p.tone.a > 0.8
		var tone: Color = p.tone
		var bone: int = p.bone
		var small: float = p.size.length()
		if bone in [HEAD, LIDS, MOUTH, EAR_L, EAR_R]:
			for i: int in p.points:
				worth[i] = 5.0 if small < 0.26 and not matt else 1.5
		if p.fill < 0.13 and small < 0.35 and p.tris.size() < 170:
			p.seam = bone > MOUTH
			for i: int in p.points:
				worth[i] = 4.0
		if not matt:
			_skin(f, p, LACK)
			_eye(f, p)
			if _is_iris(p):
				for i: int in p.points:
					worth[i] = 1000.0
			continue
		if cover == "blech":
			_skin(f, p, LACK, 0.25)
			continue
		match bone:
			HEAD, LIDS, MOUTH, EAR_L, EAR_R, TAIL:
				if p.tint > 0.4 and bone == HEAD and (p != main or id == "geist") or p != main and (id == "kuerbis" and tone.b > tone.r or id == "krake" and tone.v < 0.3):
					_skin(f, p, STOFF)
				elif p != main and bone == HEAD and p.fill < 0.17 and p.tris.size() < 420 and small > 0.35 and tone.v < 0.42 and tone.r > tone.b * 1.2:  # Riemen
					_skin(f, p, HAUT, 0.4)
				elif cover == "stoff":
					_skin(f, p, STOFF)
				elif tone.r > 0.6 and tone.s > 0.3 and tone.b > tone.g * 0.95 and tone.r > tone.b:  # Zunge, Lippen, Innenohr
					_skin(f, p, HAUT, 0.35)
				elif cover == "haut" and id in ["lola", "olaf"]:
					var hair: bool = p != main and _near(tone, main.tone) > 0.28 and tone.v < 0.62
					_skin(f, p, FELL if hair else HAUT, -1.0 if hair else 0.12)
				elif cover == "haut" or cover == "schuppen":
					_skin(f, p, HAUT, 0.16)
				elif cover == "nass":
					_skin(f, p, HAUT, 0.42)
				else:
					_skin(f, p, FELL)
			HAND_L, HAND_R:
				var bare: bool = p.tint < 0.3 and tone.s > 0.22
				_skin(f, p, (FELL if cover == "fell" or cover == "feder" else HAUT) if bare else STOFF)
			_:
				if p.middle.y > 0.93 and p.votes.has(HEAD):  # Hals
					_skin(f, p, {fell = FELL, feder = FELL, stoff = STOFF}.get(cover, HAUT))
				elif p.middle.y < 0.05 and bone in [SHIN_L, SHIN_R]:
					_skin(f, p, HAUT)
				elif not main.is_empty() and p.tint < 0.3 and small > 0.3 and _near(tone, main.tone) < 0.2 and tone.s > 0.2 and p.middle.y > 0.42:  # nackte Arme und Brust
					match cover:
						"fell", "feder":
							_skin(f, p, FELL)
						"nass":
							_skin(f, p, HAUT, 0.42)
						_:
							_skin(f, p, HAUT, 0.12)
				elif cover in ["schuppen", "nass"] and small > 0.3 and p.tint < 0.2 and tone.s > 0.3 and p.middle.z > 0.1 and p.middle.y > 0.5:  # Flügel
					_skin(f, p, HAUT, 0.12)
				elif tone.v < 0.45 and tone.r > tone.b * 1.15 and p.tint < 0.3 and (p.middle.y < 0.25 or p.size.y < 0.12 or p.fill < 0.1):  # Gürtel, Stiefel, Taschen
					_skin(f, p, HAUT, 0.38)
				elif small < 0.05:
					_skin(f, p, LACK, 0.4)
				else:
					_skin(f, p, STOFF, 0.22 if p.tint > 0.4 else 0.0)
	if not main.is_empty():
		main.main = true
	# Verdeckung war für die Figuren doppelt gerechnet (auch in der Farbe), das wirkte schmutzig.
	for i in f.uvs.size():
		f.uvs[i].y *= 0.72


## Stauchfalten in Ärmeln und Jacke. Aufgesetzte Nähte, Flicken und Knöpfe gehen mit, weil die Höhe nur vom Ort abhängt.
func _folds(f: Form, parts: Array[Dictionary]) -> void:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 5.0
	for p in parts:
		var bone: int = p.bone
		if not bone in [HIPS, CHEST, ARM_L, FORE_L, ARM_R, FORE_R] or p.layer == FELL or p.has("eye"):
			continue
		if p.layer != STOFF and p.size.length() > 0.12:  # Gürtel, Taschen, nackte Arme
			continue
		for i: int in p.points:
			var at := f.points[i]
			var n := f.normals[i]
			var high := _fold(at, bone, noise)
			var way := Vector3.ZERO
			for axis in 3:
				var step := Vector3.ZERO
				step[axis] = 0.002
				way[axis] = (_fold(at + step, bone, noise) - _fold(at - step, bone, noise)) / 0.004
			f.points[i] = at + n * high
			f.normals[i] = (n - (way - n * way.dot(n))).normalized()
			var deep := clampf(-high / FOLD, 0.0, 1.0)
			f.uvs[i].y = minf(f.uvs[i].y + deep * 0.22, 1.0)


## Höhe der Falten an einem Ort der Ruhehaltung, in Metern.
static func _fold(at: Vector3, bone: int, noise: FastNoiseLite) -> float:
	if bone in [HIPS, CHEST]:
		# Der Bauch staucht sich im Sitzen, an der Seite stärker als vorn.
		var strong := smoothstep(0.52, 0.56, at.y) * smoothstep(0.70, 0.60, at.y) * smoothstep(0.02, 0.13, absf(at.x))
		return sin(at.y * 150.0 + noise.get_noise_3dv(at) * 5.0 + absf(at.x) * 14.0) * FOLD * 0.55 * strong
	var side := signf(at.x)
	var way := Vector3(side, -1.0, 0.0).normalized()
	var along := (at - Vector3(side * 0.195, 0.80, 0.0)).dot(way)
	var elbow := along - ELBOW
	# Innen am Ellbogen und unter der Achsel liegen die Falten am dichtesten.
	var strong := exp(-pow(elbow / 0.055, 2.0)) + 0.6 * exp(-pow((along - 0.05) / 0.035, 2.0)) + 0.18 * smoothstep(0.0, 0.05, along)
	var slant := noise.get_noise_3dv(at * 0.8) * 6.0 + at.z * 22.0
	return sin(along * 165.0 + slant) * FOLD * minf(strong, 1.0)


## Augapfel oben vom Lid beschattet, Iris mit dunklem Rand und Strahlen.
func _eye(f: Form, p: Dictionary) -> void:
	if p.bone != HEAD or p.size.y < 0.045 or p.size.y > 0.24 or absf(p.middle.x) < 0.03:
		return
	var white: bool = p.tone.a > 0.62 and p.tone.a < 0.76 and p.tone.s < 0.12 and p.tone.v > 0.7
	var iris: bool = p.tone.a > 0.55 and p.tone.a < 0.65 and p.size.z < p.size.y * 0.6
	if white:
		p.eye = "ball"
		for i: int in p.points:
			var high: float = (f.points[i].y - p.middle.y) / (p.size.y * 0.5)
			var side: float = absf(f.points[i].x - p.middle.x) / (p.size.x * 0.5)
			var shade := lerpf(1.0, 0.62, smoothstep(0.25, 0.95, high)) * lerpf(1.0, 0.86, smoothstep(0.4, 1.0, -high))
			var c := f.colors[i]
			var red := smoothstep(0.6, 1.0, side) * 0.16
			f.colors[i] = Color(c.r * shade, c.g * shade * (1.0 - red), c.b * shade * (1.0 - red * 0.9), c.a)
	elif iris:
		p.eye = "iris"
		var reach: float = p.size.y * 0.5
		for i: int in p.points:
			var to := Vector2(f.points[i].x - p.middle.x, f.points[i].y - p.middle.y)
			var r := to.length() / reach
			var a := to.angle()
			var ray := 0.5 + 0.5 * sin(a * 23.0 + sin(a * 7.0) * 2.0)
			var bright := lerpf(0.72, 1.28, ray) if r < 0.93 else 0.85
			bright *= lerpf(1.25, 0.78, clampf(0.5 + to.y / reach * 0.6, 0.0, 1.0))  # unten hell, oben im Schatten
			var c := f.colors[i]
			f.colors[i] = Color(minf(c.r * bright, 1.0), minf(c.g * bright, 1.0), minf(c.b * bright, 1.0), c.a)


# --- Fahrzeuge ---

func _paint_vehicle(f: Form, parts: Array[Dictionary], kind: String, worth: PackedFloat32Array) -> void:
	var bike := kind.begins_with("bike")
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 3.5
	noise.fractal_octaves = 3
	for p in parts:
		var tone: Color = p.tone
		var wheel: bool = p.bone >= 1 and p.bone <= 4 and not (bike and p.bone == 0)
		var mirror: bool = absf(p.middle.x) > 0.25 and p.middle.y > (1.05 if bike else 0.68) and p.middle.z < -0.25 and p.size.length() < 0.36
		# Was der Spieler im Sitz vor Augen hat: Armaturen, Pedale, Boden. Nur für die feine Fassung, danach zählt es normal.
		if not wheel and absf(p.middle.x) < 0.45 and p.middle.z > -0.75 and p.middle.z < 0.15 and p.size.length() < 0.7:
			p.cockpit = true
			for i: int in p.points:
				worth[i] = 4.0
		if mirror or p.size.length() < 0.16 and tone.a > 0.02 and tone.a < 0.35:
			for i: int in p.points:
				worth[i] = 3.0
		if tone.a < 0.8:
			_skin(f, p, LACK)
		elif wheel and tone.v < 0.35:
			_skin(f, p, GUMMI)
			for i: int in p.points:
				worth[i] = 0.8 if p.size.length() < 0.4 else 1.5
		elif tone.v < 0.35:
			# Gewebe nur am Sitz. Armaturenbrett, Polster und Griffe sind glattes Leder.
			_skin(f, p, STOFF if not bike and p.size.length() > 0.45 and p.middle.y > 0.35 and p.middle.z > 0.1 else HAUT, 0.1)
		elif tone.r > tone.g and tone.g > tone.b and tone.v < 0.65 and tone.s > 0.25:
			_skin(f, p, HAUT, 0.55)
		elif p.tint > 0.3 or tone.s > 0.2:
			_skin(f, p, LACK, 0.7)
		else:
			_skin(f, p, HAUT, 0.25)
		# Glühende Scheibe im Auspuff: innen dunkel, nur in der Mitte ein Rest Glut.
		if p.size.length() < 0.2 and p.middle.z > 0.5 and tone.r > 0.8 and tone.g > 0.35 and tone.g < 0.52 and tone.b < 0.3 and tone.a < 0.2 and not wheel:
			p.pipe = true
			for i: int in p.points:
				var r: float = Vector2(f.points[i].x - p.middle.x, f.points[i].y - p.middle.y).length() / maxf(p.size.x * 0.5, 0.001)
				f.colors[i] = Color(0.05, 0.04, 0.045, 1.0).lerp(Color(0.62, 0.17, 0.05, 0.25), 1.0 - smoothstep(0.0, 0.75, r))
	# Gebrauchsspuren: Kanten blank gerieben, unten Straßenstaub.
	var rough := _edges(f)
	var low := INF
	for p in parts:
		if p.tint > 0.3:
			low = minf(low, p.low.y)
	for p in parts:
		if p.bone >= 1 and p.bone <= 4 and p.layer == GUMMI:  # Reifen: staubige Flanken
			for i: int in p.points:
				var dust := (noise.get_noise_3dv(f.points[i] * 2.5) * 0.5 + 0.5) * 0.3
				f.colors[i] = Color(f.colors[i].lerp(Color(0.42, 0.37, 0.31), dust), f.colors[i].a)
			p.tread = p.size.length() < 0.4
			if p.fill < 0.09 and p.size.y > 0.4:  # Drahtring, der neben der Flanke schwebte
				p.gone = true
		if p.bone >= 1 and p.bone <= 4 or p.has("pipe"):
			continue
		var painted: bool = p.tint > 0.3 and p.size.length() > 0.12
		for i: int in p.points:
			var at := f.points[i]
			var grain := noise.get_noise_3dv(at * 2.0) * 0.5 + 0.5
			var c := f.colors[i]
			if painted:
				var rub := smoothstep(0.07, 0.24, rough[i]) * smoothstep(0.40, 0.66, grain) * 0.85
				c = c.lerp(Color(0.80, 0.78, 0.76, c.a), rub)
				f.tint[i] = int(f.tint[i] * (1.0 - rub * 0.8))
			if p.tone.a > 0.2 and f.normals[i].x * at.x > -0.02:  # innen bleibt es sauber
				var dust := smoothstep(0.34, 0.0, at.y - low) * smoothstep(0.25, 0.7, grain) * 0.8 * clampf(0.75 - f.normals[i].y * 0.4, 0.2, 1.0)
				c = Color(c.lerp(Color(0.46, 0.38, 0.29), dust), lerpf(c.a, 1.0, dust * 0.8))
				if not f.tint.is_empty():
					f.tint[i] = int(f.tint[i] * (1.0 - dust * 0.7))
			f.colors[i] = c
	for i in f.uvs.size():
		f.uvs[i].y *= 0.8


## Wie scharf eine Ecke nach außen steht, 0 flach bis 1 Kante.
static func _edges(f: Form) -> PackedFloat32Array:
	var weld := _weld(f)
	var sums := PackedVector3Array()
	sums.resize(f.points.size())
	var counts := PackedInt32Array()
	counts.resize(f.points.size())
	var facing := PackedVector3Array()
	facing.resize(f.points.size())
	for t in range(0, f.corners.size(), 3):
		for k in 3:
			var a := f.corners[t + k]
			var to := (f.points[f.corners[t + (k + 1) % 3]] - f.points[a]).normalized() + (f.points[f.corners[t + (k + 2) % 3]] - f.points[a]).normalized()
			sums[weld[a]] += to
			counts[weld[a]] += 2
			facing[weld[a]] += f.normals[a]
	var out := PackedFloat32Array()
	out.resize(f.points.size())
	for i in out.size():
		var w := weld[i]
		if counts[w] > 0:
			out[i] = maxf(0.0, -(sums[w] / counts[w]).dot(facing[w].normalized()))
	return out


# --- Hände, Lenkrad, Lenker ---

func _paint_hands(f: Form, parts: Array[Dictionary], kind: String) -> void:
	for p in parts:
		var tone: Color = p.tone
		if tone.a < 0.8:
			_skin(f, p, LACK)
		elif kind.begins_with("glove") or kind.begins_with("fist"):
			_skin(f, p, HAUT if tone.v < 0.45 else STOFF, 0.35 if tone.v < 0.45 else 0.1)
		elif tone.v < 0.4:
			_skin(f, p, HAUT, 0.4)
		else:
			_skin(f, p, HAUT, 0.45)
	for i in f.uvs.size():
		f.uvs[i].y *= 0.75


# --- Zusätze ---

func _extras(f: Form, parts: Array[Dictionary], kind: String, level: int) -> Form:
	var out := Form.new()
	if kind.begins_with("driver_"):
		var id := kind.trim_prefix("driver_")
		var cover: String = COVER.get(id, "fell")
		if level < 2 and cover in ["fell", "feder", "schuppen"]:
			for p in parts:
				var head: bool = p.get("main", false)
				if cover == "schuppen":
					if head or p.bone == TAIL and p.size.length() > 0.3:
						_fur(f, p, parts, out, [560, 200][level] if head else [240, 90][level], 2, 0.03 if level == 0 else 0.04)
					continue
				if p.get("layer", 0.0) != FELL:
					continue
				if head:
					_fur(f, p, parts, out, [760, 260][level], int(cover == "feder"), 0.062 if level == 0 else 0.078)
				elif p.bone == TAIL and p.size.length() > 0.2:
					_fur(f, p, parts, out, [200, 70][level], int(cover == "feder"), 0.06 if level == 0 else 0.075)
				elif p.bone in [EAR_L, EAR_R] and p.size.length() > 0.15 and p.tris.size() > 500:
					_fur(f, p, parts, out, [36, 12][level], int(cover == "feder"), 0.036)
	elif not kind.begins_with("hands"):
		if level < 2:
			for p in parts:
				if p.tint > 0.3 and p.bone == 0 and p.tris.size() > 900 and p.size.z > 0.5:
					_rivets(f, p, out, 11 if level == 0 else 8, 7 if level == 0 else 5)
	return out


## Fellbüschel: gebogene Locken, die mit dem Strich liegen und an der Spitze abstehen. kind 0 Fell, 1 Federn, 2 Schuppen.
func _fur(f: Form, p: Dictionary, _shared: Array[Dictionary], out: Form, count: int, kind: int, long: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(p.tris.size()) + count
	var sums := PackedFloat32Array()
	var total := 0.0
	for t: int in p.tris:
		var a := f.points[f.corners[t]]
		total += (f.points[f.corners[t + 1]] - a).cross(f.points[f.corners[t + 2]] - a).length()
		sums.append(total)
	var head: bool = p.bone == HEAD
	var ear: bool = p.bone == EAR_L or p.bone == EAR_R
	var nose := Vector3(0, p.middle.y + 0.02, p.low.z)
	var eyes := Vector3(0.10, 1.25, -0.2)
	# Was auf dem Fell liegt: helle Wangen geben ihre Farbe weiter, an Brille, Band und Mütze wächst nichts durch.
	var above: Dictionary[Vector3i, PackedInt32Array] = {}
	if head:
		for other in _shared:
			if other.bone == HEAD and not other.has("main") and other.size.length() > 0.05:
				for i: int in other.points:
					var cell := Vector3i((f.points[i] / 0.03).floor())
					if not above.has(cell):
						above[cell] = PackedInt32Array()
					above[cell].append(i)
	var tip: Vector3 = p.high
	if not head and not ear:  # Schweif: das Ende, das am weitesten von der Wurzel liegt
		var far := 0.0
		for i: int in p.points:
			var d := f.points[i].distance_to(Vector3(0, 0.52, 0.16))
			if d > far:
				far = d
				tip = f.points[i]
	for n in count:
		var t: int = p.tris[clampi(sums.bsearch(rng.randf() * total), 0, sums.size() - 1)]
		var i := f.corners[t]
		var u := rng.randf()
		var v := rng.randf() * (1.0 - u)
		var at := f.points[i] * (1.0 - u - v) + f.points[f.corners[t + 1]] * u + f.points[f.corners[t + 2]] * v
		var normal := (f.normals[i] * (1.0 - u - v) + f.normals[f.corners[t + 1]] * u + f.normals[f.corners[t + 2]] * v).normalized()
		if f.uvs[i].y > 0.3 and head:  # unter Mütze, Brille oder Kinn
			continue
		if not above.is_empty():
			var least := 0.03
			var over := -1
			var cell := Vector3i((at / 0.03).floor())
			for k in 27:
				for j in above.get(cell + Vector3i(k % 3 - 1, k / 3 % 3 - 1, k / 9 - 1), PackedInt32Array()):
					var to := f.points[j] - at
					if to.length() < least and to.dot(normal) > -0.004:
						least = to.length()
						over = j
			if over >= 0:
				if kind == 2 or f.uvs[over].x != FELL + 1.0 or least > 0.024:
					continue
				at += normal * maxf(0.0, (f.points[over] - at).dot(normal))
				i = over
		var flow: Vector3
		var size := long * rng.randf_range(0.75, 1.25)
		if head:
			var close := Vector3(absf(at.x), at.y, at.z).distance_to(eyes)
			if close < 0.12 or at.z < p.low.z + p.size.z * 0.3:
				continue
			size *= smoothstep(0.08, 0.3, close) * 0.75 + 0.25
			flow = (at - nose) * Vector3(1.0, 0.35, 1.0) + Vector3(0, -0.22, 0.1)
		elif ear:
			flow = Vector3(signf(p.middle.x) * 0.3, 1.0, 0.1)
		else:
			flow = tip - at
			if flow.length() < 0.03:
				flow = normal
		flow = (flow - normal * flow.dot(normal))
		if flow.length() < 0.01:
			continue
		flow = flow.normalized().rotated(normal, rng.randf_range(-0.3, 0.3))
		var across := normal.cross(flow).normalized()
		var wide: float = size * [0.15, 0.32, 0.46][kind]
		var lift: float = [0.3, 0.16, 0.12][kind]
		var root := at - normal * 0.004
		# links, Grat, rechts an Wurzel und Mitte, dann die Spitze
		var shape: Array[Vector3] = [root - across * wide * 0.8, root + normal * wide * 0.32, root + across * wide * 0.8,
			root + flow * size * 0.5 - across * wide + normal * size * lift * 0.35, root + flow * size * 0.5 + normal * (size * lift * 0.5 + wide * 0.45), root + flow * size * 0.5 + across * wide + normal * size * lift * 0.35,
			root + flow * size + normal * size * lift]
		var faces: Array[Vector3] = [normal - across * 0.15, normal, normal + across * 0.15, normal - across * 0.5, normal, normal + across * 0.5, normal + flow * 0.4]
		var light := rng.randf_range(0.9, 1.1)
		var start := out.points.size()
		for k in 7:
			var w := out.copy_from(f, i)
			out.points[w] = shape[k]
			out.normals[w] = faces[k].normalized()
			var c := f.colors[i]
			var tone: float = light * [0.94, 0.98, 0.94, 0.97, 1.06, 0.97, 1.12][k]
			out.colors[w] = Color(minf(c.r * tone, 1.0), minf(c.g * tone, 1.0), minf(c.b * tone, 1.0), c.a)
			out.uvs[w] = Vector2(f.uvs[i].x, f.uvs[i].y * (1.0 if k < 3 else 0.4) + (0.12 if k < 3 else 0.0))
		for tri: Array in [[0, 3, 1], [1, 3, 4], [1, 4, 2], [2, 4, 5], [3, 6, 4], [4, 6, 5]]:
			_face(out, start + tri[0], start + tri[1], start + tri[2], normal)


## Dreieck so herum, dass seine Vorderseite nach out_ zeigt (Godot: im Uhrzeigersinn).
static func _face(f: Form, a: int, b: int, c: int, out_: Vector3) -> void:
	var n := (f.points[c] - f.points[a]).cross(f.points[b] - f.points[a])
	f.corners.append_array([a, b, c] if n.dot(out_) > 0.0 else [a, c, b])


## Eine Reihe Schrauben mit Schlitz an beiden Flanken eines Karosserieteils.
func _rivets(f: Form, p: Dictionary, out: Form, count: int, sides: int) -> void:
	for s: float in [-1.0, 1.0]:
		if p.middle.x * s < -0.05:
			continue
		var last := Vector3.INF
		for n in count:
			var z: float = lerpf(p.low.z + 0.06, p.high.z - 0.06, n / (count - 1.0))
			var best := -1
			var least := 0.05
			for i: int in p.points:
				var at := f.points[i]
				if absf(at.z - z) > 0.04 or f.normals[i].x * s < 0.72 or f.uvs[i].y > 0.45:
					continue
				var miss: float = absf(at.z - z) + absf(at.y - (p.middle.y + p.size.y * 0.12)) * 0.5
				if miss < least:
					least = miss
					best = i
			if best < 0 or f.points[best].distance_to(last) < 0.07:
				continue
			last = f.points[best]
			var normal := f.normals[best]
			var u := normal.cross(Vector3.UP).normalized()
			var v := normal.cross(u)
			var start := out.points.size()
			var rings: Array = [[0.0115, -0.001, 0.45], [0.0105, 0.0035, 0.95], [0.005, 0.005, 1.0]]
			for ring: Array in rings:
				for k in sides:
					var a := TAU * k / sides
					var dir := u * cos(a) + v * sin(a)
					var w := out.copy_from(f, best)
					out.points[w] = last + dir * ring[0] + normal * ring[1]
					out.normals[w] = (normal + dir * (1.0 if ring[1] < 0.002 else 0.35)).normalized()
					out.colors[w] = Color(0.80 * ring[2], 0.81 * ring[2], 0.85 * ring[2], 0.6)
					out.uvs[w] = Vector2(1.0, 0.1 if ring[2] > 0.5 else 0.5)
					out.tint[w] = 0
			var middle := out.copy_from(f, best)
			out.points[middle] = last + normal * 0.0035
			out.colors[middle] = Color(0.2, 0.2, 0.23, 0.8)
			out.uvs[middle] = Vector2(1.0, 0.3)
			out.tint[middle] = 0
			for k in sides:
				var l := (k + 1) % sides
				for ring in 2:
					_face(out, start + ring * sides + k, start + ring * sides + l, start + (ring + 1) * sides + k, normal)
					_face(out, start + ring * sides + l, start + (ring + 1) * sides + l, start + (ring + 1) * sides + k, normal)
				_face(out, start + 2 * sides + k, start + 2 * sides + l, middle, normal)


# --- Vereinfachen ---

## Legt Kanten zusammen, bis target Dreiecke übrig sind: zuerst dort, wo Form, Farbe und Glanz sich am wenigsten ändern.
## Ecken wandern nicht, sie fallen nur weg. So bleiben Farben und Knochengewichte genau.
static func simplify(f: Form, corners: PackedInt32Array, worth: PackedFloat32Array, target: int) -> PackedInt32Array:
	if corners.size() / 3 <= target:
		return corners
	var weld := _weld(f)
	var places := 0
	for w in weld:
		places = maxi(places, w + 1)
	var spot := PackedVector3Array()
	spot.resize(places)
	for i in weld.size():
		spot[weld[i]] = f.points[i]
	# Fehlerflächen je Ort: zehn Werte und das Gewicht
	var q := PackedFloat64Array()
	q.resize(places * 11)
	var borders: Dictionary[Vector2i, Vector3] = {}
	for t in range(0, corners.size(), 3):
		var w: Array[int] = [weld[corners[t]], weld[corners[t + 1]], weld[corners[t + 2]]]
		var n := (spot[w[2]] - spot[w[0]]).cross(spot[w[1]] - spot[w[0]])
		var area := n.length()
		if area < 1e-12:
			continue
		n /= area
		var must := worth[corners[t]]
		_plane(q, w, n, -n.dot(spot[w[0]]), area, must * must)
		for k in 3:
			var key := Vector2i(w[k], w[(k + 1) % 3])
			var other := Vector2i(key.y, key.x)
			if borders.has(other):
				borders.erase(other)
			else:
				borders[key] = n
	# Offene Ränder bekommen eine Wand, damit sie nicht schrumpfen.
	for key in borders:
		var along := spot[key.y] - spot[key.x]
		var wall := along.cross(borders[key]).normalized()
		_plane(q, [key.x, key.y], wall, -wall.dot(spot[key.x]), along.length_squared() * 2.0, 1.0)
	borders.clear()

	var tris := corners.duplicate()
	for step in 60:
		var count := tris.size() / 3
		if count <= target:
			break
		# Dreiecke je Ort, Ecken (mit eigener Farbe und Normale) je Ort
		var first := PackedInt32Array()
		first.resize(places + 1)
		for i in tris:
			first[weld[i] + 1] += 1
		for i in places:
			first[i + 1] += first[i]
		var fill := first.duplicate()
		var around := PackedInt32Array()
		around.resize(tris.size())
		for i in tris.size():
			var w := weld[tris[i]]
			around[fill[w]] = i
			fill[w] += 1
		# Jede Kante einmal bewerten
		var order := PackedInt64Array()
		var from := PackedInt32Array()
		var to := PackedInt32Array()
		for t in range(0, tris.size(), 3):
			for k in 3:
				var ia := tris[t + k]
				var ib := tris[t + (k + 1) % 3]
				var a := weld[ia]
				var b := weld[ib]
				if a > b:
					# Nur wenn die Gegenrichtung fehlt (offener Rand)
					var found := false
					for j in range(first[a], first[a + 1]):
						var c := around[j]
						var next := c - c % 3 + (c % 3 + 2) % 3
						if weld[tris[next]] == b:
							found = true
							break
					if found:
						continue
				var pa := spot[a]
				var pb := spot[b]
				var gap := pa.distance_squared_to(pb)
				var ca := f.colors[ia]
				var cb := f.colors[ib]
				var dc := (ca.r - cb.r) * (ca.r - cb.r) + (ca.g - cb.g) * (ca.g - cb.g) + (ca.b - cb.b) * (ca.b - cb.b) + (ca.a - cb.a) * (ca.a - cb.a) * 0.5
				var must := maxf(worth[ia], worth[ib])
				var look := gap * must * must * (dc * 0.22 + (1.0 - f.normals[ia].dot(f.normals[ib])) * 0.004 + 0.00004)
				var ab := _error(q, a, b, pb) + look
				var ba := _error(q, b, a, pa) + look
				var cost := minf(ab, ba)
				order.append((int(minf(cost * 1e12, 2e9)) << 32) | from.size())
				from.append(a if ab <= ba else b)
				to.append(b if ab <= ba else a)
		order.sort()
		var busy := PackedByteArray()
		busy.resize(places)
		var remove := 0
		var goal := mini((count - target), maxi(count / 5, 40))
		var limit := order.size() * 0.6
		var tried := 0
		for code in order:
			tried += 1
			if remove >= goal or tried > limit and remove > 0:
				break
			var e := code & 0xffffffff
			var a := from[e]
			var b := to[e]
			if busy[a] or busy[b]:
				continue
			var ok := true
			var lost := 0
			var pb := spot[b]
			for j in range(first[a], first[a + 1]):
				var c := around[j]
				var base := c - c % 3
				var i1 := weld[tris[base + (c + 1) % 3]]
				var i2 := weld[tris[base + (c + 2) % 3]]
				if i1 == b or i2 == b:
					lost += 1
					continue
				if i1 == a or i2 == a or i1 == i2:
					continue
				var p1 := spot[i1]
				var p2 := spot[i2]
				var old := (p2 - spot[a]).cross(p1 - spot[a])
				var fresh := (p2 - pb).cross(p1 - pb)
				if old.dot(fresh) < 0.35 * old.length() * fresh.length() or fresh.length_squared() < 1e-14:
					ok = false
					break
			if not ok or lost == 0:
				continue
			# Ecken von a durch die ähnlichste Ecke von b ersetzen
			for j in range(first[a], first[a + 1]):
				var c := around[j]
				var own := tris[c]
				var na := f.normals[own]
				var ca := f.colors[own]
				var best := -1
				var least := INF
				for l in range(first[b], first[b + 1]):
					var other := tris[around[l]]
					if weld[other] != b or other == best:
						continue
					var cb := f.colors[other]
					var miss := 1.0 - na.dot(f.normals[other]) + absf(ca.r - cb.r) + absf(ca.g - cb.g) + absf(ca.b - cb.b)
					if miss < least:
						least = miss
						best = other
				tris[c] = best
			for k in 11:
				q[b * 11 + k] += q[a * 11 + k]
			busy[a] = 1
			busy[b] = 1
			# Nachbarn von a bleiben in dieser Runde stehen, sonst passen die Listen nicht mehr.
			for j in range(first[a], first[a + 1]):
				var c := around[j]
				var base := c - c % 3
				for k in 3:
					busy[weld[tris[base + k]]] = 1
			remove += lost
		var kept := PackedInt32Array()
		for t in range(0, tris.size(), 3):
			var a := weld[tris[t]]
			var b := weld[tris[t + 1]]
			var c := weld[tris[t + 2]]
			if a != b and b != c and a != c:
				kept.append(tris[t])
				kept.append(tris[t + 1])
				kept.append(tris[t + 2])
		if kept.size() == tris.size():
			break
		tris = kept
	return tris


static func _plane(q: PackedFloat64Array, places: Array[int], n: Vector3, d: float, area: float, must: float) -> void:
	var w := area * must
	for place in places:
		var o := place * 11
		q[o] += n.x * n.x * w
		q[o + 1] += n.x * n.y * w
		q[o + 2] += n.x * n.z * w
		q[o + 3] += n.x * d * w
		q[o + 4] += n.y * n.y * w
		q[o + 5] += n.y * n.z * w
		q[o + 6] += n.y * d * w
		q[o + 7] += n.z * n.z * w
		q[o + 8] += n.z * d * w
		q[o + 9] += d * d * w
		q[o + 10] += area


## Mittlerer Abstand im Quadrat, wenn die Flächen von a und b nun durch p gehen.
static func _error(q: PackedFloat64Array, a: int, b: int, p: Vector3) -> float:
	var sum := 0.0
	var weight := 1e-12
	for place: int in [a, b]:
		var o := place * 11
		sum += p.x * p.x * q[o] + p.y * p.y * q[o + 4] + p.z * p.z * q[o + 7] + q[o + 9] \
			+ 2.0 * (p.x * p.y * q[o + 1] + p.x * p.z * q[o + 2] + p.x * q[o + 3] + p.y * p.z * q[o + 5] + p.y * q[o + 6] + p.z * q[o + 8])
		weight += q[o + 10]
	return maxf(sum, 0.0) / weight
