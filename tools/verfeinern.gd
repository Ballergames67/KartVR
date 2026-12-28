extends SceneTree
## Macht aus den Rohmodellen die feinen Fassungen fürs Spiel:
##   godot --headless --path . --xr-mode off -s tools/verfeinern.gd -- roh=<Ordner mit den Rohmodellen> [nur=strecke_herbstwald,bogen01]
## Die Rohmodelle liegen im Git-Stand d7505aa unter models/. Schon verfeinerte Dateien werden übersprungen, nie doppelt bearbeitet.
## 1. Jedes Teil bekommt eine Oberfläche (Fels, Holz, Fell ...) aus Name, Farbe und Form -> UV.x = Oberfläche + 1, dazu + 0.25 oder 0.5 für Maserung längs x oder z.
## 2. Fels, Rinde und Laubballen werden unterteilt und mit Rauschen aufgeraut, Blattkarten werden zu Büscheln aus spitzen Blättern.
## 3. Verdeckung wird in einem Würfelraster gerechnet und in UV.y abgelegt.

const DONE := "fein"
## Nur Oberfläche und Verdeckung, keine neuen Dreiecke: Figuren, Fahrzeuge, Hände, Items sind schon fein oder haben Knochen.
const KEEP_SHAPE: Array[String] = ["driver_", "kart_", "bike_", "hands", "items", "ui", "umbau", "mirror_", "boxes"]

const FUR := ["driver_", "fist", "schaf", "kuh", "kamel", "=affe", "murmeltier", "steinbock", "robbe", "mammut", "eisbaer", "husky", "hirsch", "otter", "frosch", "eule", "katze", "pinguin", "papagei", "teddy", "trex",
	"langhals", "triceratops", "voegel", "kraniche", "moewen", "fledermaeuse", "=adler", "geier", "=drachen", "flugsaurier", "salamander", "phoenix", "schnecke", "waldgeist", "sternenfuchs", "moench", "clown", "skifahrer", "schmiedezwerg",
	"zwergmusik", "zwergenkoenig", "astronaut", "alien", "gespenst", "schildkroete", "=wal", "sternenwal", "krake", "tentakel", "delfin", "=hai", "rochen", "fische", "seepferdchen", "drache_", "tauben", "krabbe", "buecherwurm", "gummibaer", "glove"]
const VEHICLE := ["kart_", "bike_", "umbau_", "steering", "handlebar", "mirror", "gabelstapler", "feuerwehr", "dampflok", "holzzug", "mondrover", "item_", "schild", "tire"]
const SWEET := ["lolli", "zucker", "eistuete", "cupcake", "bonbon", "marshmallow", "torte", "schoko", "donut", "lebkuchen", "candy", "toast", "spiegelei", "croissant", "eierbecher", "pfannkuchen", "keks", "fruehstueck", "erdbeer", "blaubeer", "kueche", "milch", "streuer", "tasse"]
const CRYSTAL := ["kristall", "eis", "gletscher", "crystal", "frost", "polarlicht", "iglu", "geode", "energie", "ring", "stern", "irrlicht"]
const TECH := ["neon", "container", "modul", "station", "roboter", "frachter", "kran", "turm_", "antenne", "solar", "sauerstoff", "rakete", "satellit", "ufo", "schuerfer", "tankstelle", "klima", "radio", "mondbasis", "saturn", "funkturm", "metall", "eisen", "leitplanke", "hochofen", "hammerwerk", "zahnraed", "foerderturm", "skilift", "seilbahn", "riesenrad", "achterbahn", "uboot", "landefaehre", "kuppel", "adler_station", "flugautos", "absperrung", "standuhr", "globus"]
const ROCK := ["fels", "stein", "rock", "basalt", "berg", "cliff", "canyon", "vulkan", "grab", "pyramide", "tempel", "ruine", "obelisk", "sphinx", "anubis", "saeule", "cliff", "golem", "maya", "gold", "mond", "asteroid", "krater", "aschehaufen", "ziegel", "burg", "schloss", "leuchtturm", "atlantis", "duenen", "alpen", "huegel", "schlucht", "himmelsinsel", "spuk", "drachenhort", "gruft", "steinkopf", "riff", "tropf", "fumarole", "lava", "insel", "goldmine", "=mine", "kante_", "krallen", "knochen", "pharao", "minarett", "vulkane", "schloten", "dinotal", "turm"]
const PLANT := ["ahorn", "oak", "birch", "bush", "busch", "palm", "tanne", "baum", "kiefer", "pappel", "weide", "farn", "gras", "grass", "fans_", "blume", "tulpe", "azalee", "kirsche", "bambus", "ginster", "heide", "schilf", "edelweiss", "enzian", "urwald", "staude", "araukarie", "laub", "saum_", "bogen_herbstwald", "bogen_kirschhain", "bogen_dschungel", "bogen_wasserfall", "bogen_aschewald", "seerosen", "dachgarten", "moos", "dschungel", "stumpf", "dorn", "fleischfresser", "wald", "=log"]
const CORAL := ["koralle", "seetang", "anemone", "schwamm", "qualle", "pilz", "schirmling", "kaktus", "schleim", "muschel", "shell"]
const CLOTH := ["zelt", "banner", "teppich", "flagge", "jolly", "stand_stoff", "parasol", "balloon", "ballon", "gleitschirm", "zeppelin", "sonnenliege", "zirkus", "drachenflieger", "vogelscheuche", "buecher", "buch", "papier", "schriftrolle", "bibliothek", "regale", "fans"]
const TOY := ["klotz", "bausteine", "kreisel", "ente", "buntstift", "murmel", "schaukel", "stapelturm", "spielzeug", "schachfigur", "kinderzimmer", "nussknacker"]
## Welches Wort im Namen entscheidet zuerst.
const ORDER := {figur = FUR, fahrzeug = VEHICLE, suess = SWEET, koralle = CORAL, stoff = CLOTH, pflanze = PLANT, kristall = CRYSTAL, technik = TECH, fels = ROCK, spielzeug = TOY}

var _rays := PackedVector3Array()
var _rough: FastNoiseLite
var _fine: FastNoiseLite
var _count := [0, 0]


func _initialize() -> void:
	var args := {}
	for word in OS.get_cmdline_user_args():
		args[word.get_slice("=", 0)] = word.get_slice("=", 1)
	for i in 20:
		var y := 1.0 - (i + 0.5) / 10.0
		_rays.append(Vector3(cos(i * 2.39996) * sqrt(1.0 - y * y), y, sin(i * 2.39996) * sqrt(1.0 - y * y)))
	_rough = FastNoiseLite.new()
	_rough.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_rough.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_rough.fractal_octaves = 3
	_rough.frequency = 0.35
	_fine = FastNoiseLite.new()
	_fine.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_fine.fractal_octaves = 2
	_fine.frequency = 1.3
	var wanted := Array(args.get("nur", "").split(",", false))
	var jobs: Array[Dictionary] = []
	var packs: Dictionary[String, ModelPack] = {}
	for file in DirAccess.get_files_at(args.roh):
		var pack_name := file.get_basename()
		if not file.ends_with(".res") or (not wanted.is_empty() and not wanted.any(func(w: String) -> bool: return pack_name.begins_with(w))):
			continue
		var pack: ModelPack = ResourceLoader.load(args.roh.path_join(file), "", ResourceLoader.CACHE_MODE_IGNORE)
		if pack.has_meta(DONE):
			print("schon fein: ", file)
			continue
		packs[pack_name] = pack
		for kind in pack.meshes:
			var m := pack.meshes[kind]
			if m.get_surface_count() != 1 or m.get_blend_shape_count() > 0:
				print("ausgelassen: ", kind)
				continue
			jobs.append({pack = pack_name, kind = kind, arrays = m.surface_get_arrays(0), sway = m.get_meta("sway", 0.0), anim = m.get_meta("anim", false), format = m.surface_get_format(0), box = m.get_aabb()})
	jobs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.arrays[0].size() > b.arrays[0].size())
	var began := Time.get_ticks_msec()
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(func(i: int) -> void: _work(jobs[i]), jobs.size()))
	for job in jobs:
		var old := packs[job.pack].meshes[job.kind]
		var fresh := ArrayMesh.new()
		var custom: int = job.format & (Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
		var flags: int = custom | (job.format & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES) | (job.format & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		_count[0] += old.surface_get_array_index_len(0) / 3
		fresh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, job.arrays, [], {}, flags)
		_count[1] += fresh.surface_get_array_index_len(0) / 3
		fresh.resource_name = old.resource_name
		fresh.custom_aabb = old.custom_aabb
		for key in old.get_meta_list():
			fresh.set_meta(key, old.get_meta(key))
		packs[job.pack].meshes[job.kind] = fresh
	for pack_name in packs:
		packs[pack_name].set_meta(DONE, 1)
		var failed := ResourceSaver.save(packs[pack_name], "res://models/%s.res" % pack_name, ResourceSaver.FLAG_COMPRESS)
		if failed:
			print("FEHLER beim Speichern: ", pack_name)
	print("%d Modelle, %d -> %d Dreiecke, %.0f s" % [jobs.size(), _count[0], _count[1], (Time.get_ticks_msec() - began) / 1000.0])
	quit()


static func family(kind: String) -> String:
	var words := kind.split("_")
	kind = kind.replace("geister", "spuk").replace("kreisel", "spielzeug").replace("eisen", "metall")
	for key: String in ORDER:
		for word: String in ORDER[key]:
			# Mit = zählt nur das ganze Wort: "wal" steckt auch in "wald".
			if words.has(word.substr(1)) if word[0] == "=" else kind.contains(word):
				return key
	return ""


## Oberfläche für ein Teil aus Modellfamilie und mittlerer Farbe.
static func surface(family_: String, c: Color, glossy: bool) -> float:
	if glossy:
		return 0.0
	var rich := c.s
	var grey := rich < 0.2
	var green := c.g >= c.r and c.g > c.b and not grey
	var brown := c.r > c.g and c.g > c.b and not grey
	match family_:
		"figur":
			return 6.0
		"fahrzeug":
			return 6.0 if c.v < 0.35 else 0.0
		"suess":
			return 4.0 if brown and c.v < 0.85 else 5.0
		"koralle":
			return 11.0
		"stoff":
			return 2.0 if brown and c.v < 0.6 else (1.0 if grey and c.v < 0.6 else 13.0)
		"pflanze":
			return 2.0 if brown and c.v < 0.62 or grey and c.v < 0.45 else (1.0 if grey and c.v < 0.8 else 3.0)
		"kristall":
			return 2.0 if brown and c.v < 0.6 else (1.0 if grey and c.v < 0.6 else (5.0 if c.v > 0.9 and rich < 0.12 else 15.0))
		"technik":
			return 2.0 if brown and c.v < 0.5 else (3.0 if green and c.v < 0.7 else 12.0)
		"fels":
			return 11.0 if green else (2.0 if brown and c.v < 0.42 and rich > 0.4 else 1.0)
		"spielzeug":
			return 2.0 if brown else 0.0
	if grey:
		return 5.0 if c.v > 0.8 else 1.0
	if green:
		return 11.0
	if brown:
		return 2.0 if c.v < 0.66 else (4.0 if rich < 0.5 else 6.0)
	return 13.0


func _work(job: Dictionary) -> void:
	var arrays: Array = job.arrays
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var kind: String = job.kind
	var bare: String = kind.trim_suffix("_lod").trim_suffix("_mid")
	var kin := family(bare)
	var keep := KEEP_SHAPE.any(func(w: String) -> bool: return job.pack.begins_with(w)) or arrays[Mesh.ARRAY_BONES] != null
	var far := kind.ends_with("_lod") or kind.ends_with("_mid")
	var n := points.size()

	# Gleiche Orte zusammenfassen, zusammenhängende Teile finden.
	var ids: Dictionary[Vector3i, int] = {}
	var weld := PackedInt32Array()
	weld.resize(n)
	for i in n:
		var key := Vector3i((points[i] * 2000.0).round())
		var id: int = ids.get(key, -1)
		if id < 0:
			id = ids.size()
			ids[key] = id
		weld[i] = id
	var root := PackedInt32Array(range(ids.size()))
	for t in range(0, corners.size(), 3):
		var a := _find(root, weld[corners[t]])
		var b := _find(root, weld[corners[t + 1]])
		root[b] = a
		var c := _find(root, weld[corners[t + 2]])
		root[c] = a
	var parts: Dictionary[int, PackedInt32Array] = {}
	for t in range(0, corners.size(), 3):
		var r := _find(root, weld[corners[t]])
		if not parts.has(r):
			parts[r] = PackedInt32Array()
		parts[r].append(t)

	# Selbst gebaute Modelle (tools/modellbau.gd) bringen ihre Oberfläche schon mit.
	var given: Variant = arrays[Mesh.ARRAY_TEX_UV]
	var uv := PackedVector2Array()
	uv.resize(n)
	var source := PackedInt32Array(range(n))  # Eckpunkt, von dem Bewegung und Ähnliches übernommen wird
	var fresh := PackedInt32Array()
	var total := corners.size() / 3
	var budget := 0 if keep or far else (26000 if kind.begins_with("bogen_") or kind.begins_with("riese_") or kind.begins_with("backdrop_") else 14000)
	budget = maxi(budget - total, 0)
	var cards := 0
	for r in parts:
		if parts[r].size() <= 4 and kin == "pflanze":
			cards += 1
	var middle: Vector3 = job.box.get_center()
	for r in parts:
		var tris := parts[r]
		var tone := Color(0, 0, 0, 0)
		var low := Vector3.INF
		var high := -Vector3.INF
		for t in tris:
			for k in 3:
				var i := corners[t + k]
				tone += colors[i]
				low = low.min(points[i])
				high = high.max(points[i])
		tone /= tris.size() * 3.0
		var size := high - low
		var skin := surface(kin, Color(tone, 1.0), tone.a < 0.8)
		if given != null and given[corners[tris[0]]].x > 0.5:
			skin = given[corners[tris[0]]].x - 1.0
		var code := skin + 1.0
		if skin == 2.0 and maxf(size.x, size.z) > size.y * 1.3:
			code += 0.25 if size.x > size.z else 0.5
		for t in tris:
			for k in 3:
				uv[corners[t + k]].x = code
		var count := tris.size()
		if not keep and cards > 40 and count <= 4 and skin == 3.0:
			_leaves(points, normals, colors, uv, source, corners, tris, fresh, 1 if far and cards > 250 else (3 if not far and cards < 700 else 2), middle, code)
			continue
		var natural := skin == 1.0 or skin == 11.0 or skin == 2.0 and kin == "pflanze" or skin == 3.0 or skin == 15.0 and kin == "kristall" and not kind.begins_with("bogen")
		if natural and count >= 20 and budget >= count * 3 and size.length() > 0.5 and size.length() / sqrt(count) > 0.035:
			budget -= count * 3
			_refine(points, normals, colors, uv, source, corners, tris, weld, fresh, skin, size, code)
			continue
		for t in tris:
			fresh.append_array([corners[t], corners[t + 1], corners[t + 2]])

	_shade(points, normals, uv, fresh, job.box, 60.0 if keep else 46.0, not job.pack.begins_with("horizont") and not job.pack in ["ui", "items", "hands", "marken"] and job.box.position.y > -0.6 and job.box.position.y < 0.3)

	var old_tangents: Variant = arrays[Mesh.ARRAY_TANGENT]
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = fresh
	arrays[Mesh.ARRAY_TEX_UV] = uv
	if points.size() > n:
		if old_tangents != null:
			arrays[Mesh.ARRAY_TANGENT] = null
		for slot: int in [Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1]:
			if arrays[slot] != null:
				var data: Variant = arrays[slot]
				var wide: int = data.size() / n
				data.resize(points.size() * wide)
				for i in range(n, points.size()):
					for k in wide:
						data[i * wide + k] = data[source[i] * wide + k]
				arrays[slot] = data
		_compact(arrays)
	elif fresh.size() != corners.size():
		_compact(arrays)


static func _find(root: PackedInt32Array, x: int) -> int:
	while root[x] != x:
		root[x] = root[root[x]]
		x = root[x]
	return x


## Eine Blattkarte wird zu mehreren spitzen Blättern, leicht gegeneinander verdreht.
func _leaves(points: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, uv: PackedVector2Array, source: PackedInt32Array,
		corners: PackedInt32Array, tris: PackedInt32Array, fresh: PackedInt32Array, count: int, middle: Vector3, code: float) -> void:
	var at := Vector3.ZERO
	for t in tris:
		for k in 3:
			at += points[corners[t + k]] / (tris.size() * 3.0)
	var reach := 0.0
	var tip := Vector3.ZERO
	for t in tris:
		for k in 3:
			var to := points[corners[t + k]] - at
			if to.length() > reach:
				reach = to.length()
				tip = to
	var first := corners[tris[0]]
	var up := (points[corners[tris[0] + 2]] - points[first]).cross(points[corners[tris[0] + 1]] - points[first]).normalized()
	if up.length_squared() < 0.5:
		up = Vector3.UP
	var out := (at - middle).normalized()
	if up.dot(out) < 0.0:
		up = -up
	var own := hash(Vector3i(at * 1000.0))
	for j in count:
		own = hash(own + j * 77)
		var a := (own % 1000) / 1000.0
		var b := (own / 1000 % 1000) / 1000.0
		var turn := Basis(up, TAU * (j + a * 0.7) / count) * Basis(up.cross(tip).normalized(), (b - 0.4) * 0.7)
		var along := (turn * tip).normalized()
		var across := up.cross(along).normalized()
		var long := reach * (1.0 + 0.35 * a) * (1.35 if count == 1 else 1.0)
		var wide := long * (0.42 if count == 1 else 0.3)
		var root := at - along * long * 0.12
		# Vier Ecken mit Knick in der Mittelrippe, von beiden Seiten sichtbar.
		var shape: Array[Vector3] = [root, root + along * long * 0.45 + across * wide + up * wide * 0.35, root + along * long, root + along * long * 0.45 - across * wide + up * wide * 0.35]
		var tone := colors[first] * lerpf(0.78, 1.16, b)
		tone.a = colors[first].a
		var light := (up * 0.7 + out * 0.9).normalized()
		for back in 2:
			var start := points.size()
			for k in 4:
				points.append(shape[k])
				normals.append((light + across * ([0.0, 0.35, 0.0, -0.35][k])).normalized())
				colors.append(tone)
				uv.append(Vector2(code, 0))
				source.append(first)
			fresh.append_array([start, start + 1, start + 2, start, start + 2, start + 3] if back == 0 else [start, start + 2, start + 1, start, start + 3, start + 2])


## Jedes Dreieck in vier teilen, Rundungen nachziehen und mit Rauschen aufrauen.
func _refine(points: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, uv: PackedVector2Array, source: PackedInt32Array,
		corners: PackedInt32Array, tris: PackedInt32Array, weld: PackedInt32Array, fresh: PackedInt32Array, skin: float, size: Vector3, code: float) -> void:
	var smooth: Dictionary[int, Vector3] = {}
	for t in tris:
		var p := points[corners[t]]
		var face := (points[corners[t + 2]] - p).cross(points[corners[t + 1]] - p)
		for k in 3:
			var w := weld[corners[t + k]]
			smooth[w] = smooth.get(w, Vector3.ZERO) + face
	for w in smooth:
		smooth[w] = smooth[w].normalized()
	# Neue Orte: alte Ecken und Kantenmitten, je einmal.
	var places := PackedVector3Array()
	var ways := PackedVector3Array()
	var known: Dictionary[int, int] = {}
	var middles: Dictionary[Vector2i, int] = {}
	var faces := PackedInt32Array()
	var from := PackedInt32Array()
	var mixed := PackedColorArray()
	for t in tris:
		var here := PackedInt32Array()
		var tones: Array[Color] = []
		for k in 3:
			var i := corners[t + k]
			var w := weld[i]
			if not known.has(w):
				known[w] = places.size()
				places.append(points[i])
				ways.append(smooth[w])
			here.append(known[w])
			tones.append(colors[i])
		for k in 3:
			var ia := corners[t + k]
			var ib := corners[t + (k + 1) % 3]
			var a := weld[ia]
			var b := weld[ib]
			var key := Vector2i(mini(a, b), maxi(a, b))
			if not middles.has(key):
				var pa := points[ia]
				var pb := points[ib]
				var p := (pa + pb) * 0.5
				var na := smooth[a]
				var nb := smooth[b]
				if na.dot(nb) > 0.4:
					p -= (na * (p - pa).dot(na) + nb * (p - pb).dot(nb)) * 0.35
				middles[key] = places.size()
				places.append(p)
				ways.append((na + nb).normalized())
			here.append(middles[key])
			tones.append(tones[k].lerp(tones[(k + 1) % 3], 0.5))
		for tri: Array in [[0, 3, 5], [3, 1, 4], [5, 4, 2], [3, 4, 5]]:
			for k: int in tri:
				faces.append(here[k])
				from.append(corners[t])
				mixed.append(tones[k])
	var least := minf(size.x, minf(size.y, size.z))
	var deep := clampf(least * 0.05, 0.004, 0.22)
	for i in places.size():
		var p := places[i]
		var bump: float
		if skin == 2.0:
			bump = _rough.get_noise_3d(p.x * 7.0, p.y * 1.2, p.z * 7.0) * 0.8
		elif skin == 3.0:
			bump = _fine.get_noise_3dv(p * 2.2) * 1.6
		else:
			bump = _rough.get_noise_3d(p.x, p.y * 2.2, p.z) + _fine.get_noise_3dv(p) * 0.6
		places[i] = p + ways[i] * bump * deep
	# Weiche Übergänge, harte Kanten ab etwa 45 Grad.
	var flat := PackedVector3Array()
	var around: Dictionary[int, PackedInt32Array] = {}
	for f in faces.size() / 3:
		var a := places[faces[f * 3]]
		flat.append((places[faces[f * 3 + 2]] - a).cross(places[faces[f * 3 + 1]] - a))
		for k in 3:
			var v := faces[f * 3 + k]
			if not around.has(v):
				around[v] = PackedInt32Array()
			around[v].append(f)
	var limit := 0.2 if skin == 3.0 or skin == 2.0 else 0.72
	var made: Dictionary[Array, int] = {}
	for f in flat.size():
		var own := flat[f].normalized()
		for k in 3:
			var v := faces[f * 3 + k]
			var sum := Vector3.ZERO
			for g in around[v]:
				if flat[g].normalized().dot(own) > limit:
					sum += flat[g]
			var normal := sum.normalized() if sum.length_squared() > 1e-16 else ways[v]
			var tone := mixed[f * 3 + k]
			var key := [v, Vector3i((normal * 12.0).round()), tone.to_rgba32()]
			if not made.has(key):
				made[key] = points.size()
				points.append(places[v])
				normals.append(normal)
				colors.append(tone)
				uv.append(Vector2(code, 0))
				source.append(from[f * 3 + k])
			fresh.append(made[key])


## Verdeckung: Das Modell füllt ein Würfelraster, von jeder Ecke gehen Strahlen hinaus.
func _shade(points: PackedVector3Array, normals: PackedVector3Array, uv: PackedVector2Array, corners: PackedInt32Array, box: AABB, fine: float, grounded: bool) -> void:
	var cell := maxf(maxf(box.size.x, maxf(box.size.y, box.size.z)) / fine, 0.004)
	var base := box.position - Vector3.ONE * cell * 2.0
	var dim := Vector3i((box.size / cell).ceil()) + Vector3i.ONE * 5
	var full := PackedByteArray()
	full.resize(dim.x * dim.y * dim.z)
	var row := dim.x
	var sheet := dim.x * dim.y
	var used := PackedByteArray()
	used.resize(points.size())
	for t in range(0, corners.size(), 3):
		var a := (points[corners[t]] - base) / cell
		var b := (points[corners[t + 1]] - base) / cell - a
		var c := (points[corners[t + 2]] - base) / cell - a
		used[corners[t]] = 1
		used[corners[t + 1]] = 1
		used[corners[t + 2]] = 1
		var steps := clampi(ceili(maxf(b.length(), maxf(c.length(), (b - c).length())) * 1.3), 1, 80)
		for i in steps + 1:
			for j in steps + 1 - i:
				var p := Vector3i(a + b * (float(i) / steps) + c * (float(j) / steps))
				if p.x >= 0 and p.y >= 0 and p.z >= 0 and p.x < dim.x and p.y < dim.y and p.z < dim.z:
					full[p.x + p.y * row + p.z * sheet] = 1
	var far: Array[float] = [0.0, 1.5, 3.2, 5.5, 8.5]
	var weight: Array[float] = [1.0, 0.9, 0.7, 0.5, 0.3]
	var floor_ := -base.y / cell
	for i in points.size():
		if used[i] == 0:
			continue
		var normal := normals[i]
		var start := (points[i] - base) / cell + normal * 1.9
		var sum := 0.0
		var hits := 0.0
		for ray in _rays:
			var d := ray.dot(normal)
			if d < 0.12:
				continue
			sum += d
			for k in 5:
				var p := start + ray * far[k]
				if grounded and p.y < floor_:
					hits += d * weight[k] * 0.8
					break
				var x := int(p.x)
				var y := int(p.y)
				var z := int(p.z)
				if x < 0 or y < 0 or z < 0 or x >= dim.x or y >= dim.y or z >= dim.z:
					break
				if full[x + y * row + z * sheet] == 1:
					hits += d * weight[k]
					break
		uv[i].y = clampf(hits / maxf(sum, 0.01) * 1.05, 0.0, 0.92)


## Nicht mehr benutzte Eckpunkte entfernen.
static func _compact(arrays: Array) -> void:
	var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var n: int = arrays[Mesh.ARRAY_VERTEX].size()
	var to := PackedInt32Array()
	to.resize(n)
	to.fill(-1)
	var from := PackedInt32Array()
	for i in corners.size():
		var v := corners[i]
		if to[v] < 0:
			to[v] = from.size()
			from.append(v)
		corners[i] = to[v]
	arrays[Mesh.ARRAY_INDEX] = corners
	for slot in Mesh.ARRAY_INDEX:
		if arrays[slot] == null:
			continue
		var old: Variant = arrays[slot]
		var wide: int = old.size() / n
		var next: Variant = old.duplicate()
		next.resize(from.size() * wide)
		for i in from.size():
			for k in wide:
				next[i * wide + k] = old[from[i] * wide + k]
		arrays[slot] = next
