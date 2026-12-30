class_name Props
## Alle Deko-Modelle, aus runden Grundformen gebaut. Ursprung am Boden, Einheit Meter.
## Neues Modell: Funktion schreiben, fertig. scatter/marks in TrackList rufen sie beim Namen auf.

const Former := preload("res://scripts/former.gd")
const WHITE := Color(1, 1, 1)
const WOOD := Color(0.55, 0.34, 0.2)
const DARK_WOOD := Color(0.4, 0.24, 0.15)
const LEAF := Color(0.26, 0.7, 0.25)
const LEAF_DARK := Color(0.14, 0.5, 0.24)
const STONE := Color(0.58, 0.57, 0.64)
const RED := Color(0.95, 0.2, 0.22)
const YELLOW := Color(1, 0.8, 0.12)
const BLUE := Color(0.18, 0.5, 0.95)
const PINK := Color(1, 0.45, 0.7)
const CYAN := Color(0.2, 0.9, 1)
const BLACK := Color(0.1, 0.09, 0.12)
const RAINBOW: Array[Color] = [RED, YELLOW, BLUE, Color(0.3, 0.82, 0.4), PINK, Color(0.6, 0.35, 0.95)]
const LYING := Vector3(PI / 2, 0, 0)
const SIDEWAYS := Vector3(0, 0, PI / 2)

## Länge eines Bandenteils und seine Farben. Weiß lässt die Farbe des Modells unverändert.
const BARRIER_GAP := {tire = 2.0, bambus = 3.0, zaun = 3.0, weiss = 2.4, rope = 4.0, koralle = 2.6, fass = 2.6, kette = 3.0, basar = 3.0, sandstein = 2.6, western = 3.2, mine = 3.0, snow = 2.4, eis = 2.6, leuchtstein = 3.0, girlande = 3.0, basalt = 2.2, krallen = 2.6, eisen = 3.0, asche = 3.0, seil = 3.2, tempel = 3.0, kristall = 2.6, moos = 2.6, neon = 4.0, leitplanke = 3.6, absperrung = 3.0, zirkus = 3.0, log = 3.0, pilz = 2.6, knochen = 2.8, friedhof = 3.0, candy = 2.6, bausteine = 2.4, keks = 2.6, buecher = 2.6, star = 4.0, modul = 3.6, ring = 4.0, energie = 3.2}
const BARRIER_COLORS := {
	tire = [Color(1, 0.36, 0.34), Color(1, 0.86, 0.3), Color(0.4, 0.66, 1), Color(0.45, 0.9, 0.5)], snow = [WHITE, Color(0.9, 0.95, 1)],
	bambus = [WHITE], zaun = [WHITE], weiss = [WHITE], rope = [WHITE], koralle = [WHITE], fass = [WHITE], kette = [WHITE], basar = [WHITE], sandstein = [WHITE], western = [WHITE], mine = [WHITE], eis = [WHITE], leuchtstein = [WHITE], girlande = [WHITE], basalt = [WHITE], krallen = [WHITE], eisen = [WHITE], asche = [WHITE], seil = [WHITE], tempel = [WHITE], kristall = [WHITE], moos = [WHITE], neon = [WHITE], leitplanke = [WHITE], absperrung = [WHITE], zirkus = [WHITE], log = [WHITE], pilz = [WHITE], knochen = [WHITE], friedhof = [WHITE], candy = [WHITE], bausteine = [WHITE], keks = [WHITE], buecher = [WHITE], star = [WHITE], modul = [WHITE], ring = [WHITE], energie = [WHITE]}
const SWAYING: Array[String] = ["oak", "birch", "palm", "fern", "jungletree", "sunflower", "grass", "bigflower", "bush"]

## Modelle aus sehr vielen kleinen Kugeln kommen mit gröberen Rundungen aus, ohne dass man es sieht.
const COARSE := {palm = 0.6, stand = 0.5, sunflower = 0.6, fern = 0.6, canestick = 0.6, volcano = 0.6, cabin = 0.6, bigflower = 0.7, bush = 0.8, cake = 0.7, birch = 0.85, oak = 0.85, jungletree = 0.85}

## Diese Packungen bleiben beim Streckenwechsel geladen.
const KEPT: Array[String] = ["hands", "items", "ui"]
const CUSTOM_BITS := Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT
static var _cache: Dictionary[String, Mesh] = {}
static var _tinted: Dictionary[String, ArrayMesh] = {}
static var _packs: Dictionary[String, ModelPack] = {}
## Jede Packung, die seit dem Start gebraucht wurde. tools/web_pakete.gd schreibt daraus auf, was der Browser je Strecke lädt.
static var asked: Dictionary[String, bool] = {}


## detail unter 1 liefert die grobe Fassung für die Ferne.
## Zuerst zählen die fertigen Modelle aus models/, sonst baut die Funktion _<name>() eins aus Grundformen.
static func mesh(kind: String, detail := 1.0) -> Mesh:
	var key := "%s %.2f" % [kind, detail]
	if not _cache.has(key):
		var ready := _from_pack(kind, detail)
		if ready == null:
			Toon.detail = maxf(detail * COARSE.get(kind, 1.0), 0.3)
			var parts: Array = Callable(Props, "_" + kind).call()
			ready = Toon.combine(parts, _material(kind))
			Toon.detail = 1.0
		_cache[key] = ready
	return _cache[key]


static func _from_pack(kind: String, detail: float) -> Mesh:
	if not ModelIndex.WHERE.has(kind):
		return null
	var where := ModelIndex.WHERE[kind].split(":")
	var meshes := pack(where[0]).meshes
	var inside := where[-1] if where.size() > 1 else kind
	var found := meshes[inside + "_lod" if detail < 1.0 and meshes.has(inside + "_lod") else inside]
	found.surface_set_material(0, paint_for(found, kind))
	return found


## Gibt es das Modell fertig?
static func packs_have(kind: String) -> bool:
	return ModelIndex.WHERE.has(kind)


## Schaut zur Straße (Schilder, Häuser, Figuren). Steht im Modell.
static func faces(kind: String) -> bool:
	return mesh(kind).get_meta("face", false)


## Schwimmt auf dem Wasser.
static func floats(kind: String) -> bool:
	return mesh(kind).get_meta("float", false)


## Halbmesser der Grundfläche.
static func reach(kind: String) -> float:
	var box := mesh(kind).get_aabb()
	return maxf(maxf(absf(box.position.x), absf(box.end.x)), maxf(absf(box.position.z), absf(box.end.z))) if packs_have(kind) else 1.2


## Einzelstück mit feiner und grober Fassung.
static func single_piece(kind: String) -> Node3D:
	var node := Node3D.new()
	var near := Toon.instance(mesh(kind), node)
	var far := mesh(kind, 0.4)
	if far != mesh(kind):
		var limit := clampf(reach(kind) * 9.0, 45.0, 110.0)
		near.visibility_range_end = limit
		near.layers = RearView.MAIN_ONLY
		Toon.instance(far, node).visibility_range_begin = limit
		var mirrored := Toon.instance(far, node)
		mirrored.visibility_range_end = limit
		mirrored.layers = RearView.MIRROR_ONLY
	return node


## Modell direkt aus einer Packung, ohne Umweg über mesh().
static func packed(pack_name: String, kind: String) -> ArrayMesh:
	return pack(pack_name).meshes[kind]


static func pack(pack_name: String) -> ModelPack:
	if not _packs.has(pack_name):
		asked[pack_name] = true
		_packs[pack_name] = load(Web.file("models/%s.res" % pack_name))
	return _packs[pack_name]


## Modell mit eigener Datei: Figuren und Fahrzeuge werden einzeln geladen.
static func single(kind: String) -> ArrayMesh:
	return packed(kind.trim_suffix("_mid").trim_suffix("_lod"), kind)


## Nur die Dreiecke bestimmter Knochen, als starres Modell und verschoben.
static func only_bones(source: ArrayMesh, bones: Array, offset := Vector3.ZERO, without := false) -> ArrayMesh:
	var arrays := source.surface_get_arrays(0)
	var owners: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var kept := PackedInt32Array()
	for i in range(0, indices.size(), 3):
		var v := indices[i] * 4
		var strongest := v
		for k in 4:
			if weights[v + k] > weights[strongest]:
				strongest = v + k
		if (owners[strongest] in bones) != without:
			kept.append_array([indices[i], indices[i + 1], indices[i + 2]])
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in points.size():
		points[i] += offset
	var clean := []
	clean.resize(Mesh.ARRAY_MAX)
	clean[Mesh.ARRAY_VERTEX] = points
	clean[Mesh.ARRAY_NORMAL] = arrays[Mesh.ARRAY_NORMAL]
	clean[Mesh.ARRAY_COLOR] = arrays[Mesh.ARRAY_COLOR]
	clean[Mesh.ARRAY_TEX_UV] = arrays[Mesh.ARRAY_TEX_UV]
	clean[Mesh.ARRAY_INDEX] = kept
	var tool := SurfaceTool.new()
	tool.create_from_arrays(clean)
	tool.optimize_indices_for_cache()
	var result := tool.commit()
	result.surface_set_material(0, Toon.paint())
	return result


## Setzt die Spielerfarbe in ein Modell ein. Welche Stellen sie annehmen, steht im Modell.
static func tinted(source: Mesh, color: Color) -> ArrayMesh:
	var key := "%s %s" % [source.resource_name if source.resource_name != "" else str(source.get_instance_id()), color.to_html()]
	if _tinted.has(key):
		return _tinted[key]
	var arrays := source.surface_get_arrays(0)
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var amount: PackedByteArray = source.get_meta("tint", PackedByteArray())
	if amount.is_empty():
		return source
	for i in amount.size():
		if amount[i] > 0:
			var alpha := colors[i].a
			colors[i] *= Color.WHITE.lerp(color, amount[i] / 255.0)
			colors[i].a = alpha
	arrays[Mesh.ARRAY_COLOR] = colors
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, source.surface_get_format(0) & CUSTOM_BITS)
	result.custom_aabb = (source as ArrayMesh).custom_aabb
	result.surface_set_material(0, paint_for(source))
	_tinted[key] = result
	return result


## Mehrere Modelle mit gleichem Material zu einem verschmolzen.
static func merged(pieces: Array[Mesh], offsets: Array[Vector3]) -> ArrayMesh:
	var all := pieces[0].surface_get_arrays(0)
	all[Mesh.ARRAY_VERTEX] = Transform3D(Basis.IDENTITY, offsets[0]) * (all[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	for i in range(1, pieces.size()):
		var more := pieces[i].surface_get_arrays(0)
		var base := (all[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		more[Mesh.ARRAY_VERTEX] = Transform3D(Basis.IDENTITY, offsets[i]) * (more[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		var corners: PackedInt32Array = more[Mesh.ARRAY_INDEX]
		for k in corners.size():
			corners[k] += base
		more[Mesh.ARRAY_INDEX] = corners
		for kind in Mesh.ARRAY_MAX:
			if all[kind] != null:
				var joined: Variant = all[kind]
				joined.append_array(more[kind])
				all[kind] = joined
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all, [], {}, pieces[0].surface_get_format(0) & CUSTOM_BITS)
	result.surface_set_material(0, pieces[0].surface_get_material(0))
	return result


## Passendes Material: mit oder ohne bewegte Teile, mit oder ohne Wind.
static func paint_for(m: Mesh, kind := "") -> Material:
	if kind != "" and _material(kind) and not kind in SWAYING:
		return _material(kind)
	var sway: float = m.get_meta("sway", 0.0)
	return Toon.moving(sway) if m.get_meta("anim", false) else Toon.paint(sway)


static func _material(kind: String) -> Material:
	if kind == "tower":
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/building.gdshader")
		return m
	if kind in ["cloud", "cloud2"]:
		var soft: ShaderMaterial = Toon.paint().duplicate()
		soft.set_shader_parameter("rim_strength", 0.0)
		return soft
	return Toon.paint(0.012) if kind in SWAYING else null


## Nur für die gerade geladene Strecke im Speicher halten.
static func forget() -> void:
	_cache.clear()
	for pack_name: String in _packs.keys():
		if not pack_name in KEPT and not pack_name.begins_with("driver_") and not pack_name.begins_with("kart_") and not pack_name.begins_with("bike_"):
			_packs.erase(pack_name)


# --- Kurzformen: Kugel, Rohr, Pille, Ring, Kasten ---

static func _b(r: float, x: float, y: float, z: float, color: Color, size := Vector3.ONE) -> Array:
	return [Toon.ball(r), Toon.at(x, y, z, Vector3.ZERO, size), color]

static func _t(r1: float, r2: float, h: float, x: float, y: float, z: float, color: Color, turn := Vector3.ZERO) -> Array:
	return [Toon.tube(r1, r2, h), Toon.at(x, y, z, turn), color]

static func _p(r: float, h: float, x: float, y: float, z: float, color: Color, turn := Vector3.ZERO) -> Array:
	return [Toon.pill(r, h), Toon.at(x, y, z, turn), color]

static func _r(inner: float, outer: float, x: float, y: float, z: float, color: Color, turn := Vector3.ZERO, size := Vector3.ONE) -> Array:
	return [Toon.ring(inner, outer), Toon.at(x, y, z, turn, size), color]

static func _x(size: Vector3, x: float, y: float, z: float, color: Color, turn := Vector3.ZERO) -> Array:
	return [Toon.box(size), Toon.at(x, y, z, turn), color]

## count Teile im Kreis. make bekommt (Winkel, Nummer) und liefert ein Teil.
static func _circle(count: int, make: Callable) -> Array:
	var parts := []
	for i in count:
		parts.append(make.call(TAU * i / count, i))
	return parts


# --- Banden, Pfeiler, Tunnel ---

static func _barrier_tire() -> Array:
	return [_p(0.45, 2.5, 0, 0.42, 0, WHITE, LYING), _r(0.3, 0.52, 0, 0.42, 0.55, Color(0.85, 0.85, 0.88), LYING), _r(0.3, 0.52, 0, 0.42, -0.55, Color(0.85, 0.85, 0.88), LYING)]

static func _barrier_rope() -> Array:
	return [_t(0.22, 0.18, 1.3, 0, 0.6, 0, WOOD), _b(0.24, 0, 1.3, 0, Color(1, 0.35, 0.25)), _r(0.17, 0.27, 0, 0.85, 0, WHITE),
		_p(0.07, 2.2, 0, 0.72, 1.02, Color(0.98, 0.93, 0.8), Vector3(PI / 2 - 0.14, 0, 0)), _p(0.07, 2.2, 0, 0.72, -1.02, Color(0.98, 0.93, 0.8), Vector3(PI / 2 + 0.14, 0, 0))]

static func _barrier_snow() -> Array:
	return [_b(1.0, 0.25, 0.1, 0, Color(0.95, 0.97, 1), Vector3(0.75, 0.8, 1.5)), _b(0.5, -0.2, 0.25, 0.7, Color(0.82, 0.9, 1), Vector3(1, 0.9, 1.1))]

static func _barrier_basalt() -> Array:
	return [_t(0.55, 0.4, 1.3, 0.2, 0.4, -0.7, Color(0.24, 0.2, 0.25), Vector3(0.1, 0.3, 0)), _t(0.65, 0.5, 0.95, 0.15, 0.3, 0.2, Color(0.31, 0.25, 0.3), Vector3(0, 0.8, 0.12)),
		_t(0.5, 0.3, 1.5, 0.3, 0.45, 0.95, Color(0.2, 0.17, 0.22), Vector3(-0.08, 0, -0.1)), _b(0.42, -0.25, 0.05, -0.2, Toon.lit(Color(1, 0.4, 0.05)), Vector3(0.7, 0.5, 1.4))]

static func _barrier_neon() -> Array:
	return [_x(Vector3(0.35, 0.8, 4.0), 0, 0.4, 0, Color(0.18, 0.17, 0.3)), _p(0.09, 4.1, -0.1, 0.92, 0, Toon.lit(Color(1, 0.15, 0.65)), LYING),
		_p(0.06, 4.1, -0.2, 0.5, 0, Toon.lit(CYAN), LYING), _t(0.16, 0.16, 1.05, 0, 0.5, 2.0, Color(0.3, 0.28, 0.45))]

static func _barrier_log() -> Array:
	return [_p(0.32, 3.2, 0, 0.3, 0, WOOD, LYING), _p(0.26, 3.1, 0.05, 0.82, 0, DARK_WOOD, LYING), _t(0.2, 0.16, 1.4, -0.32, 0.6, 1.3, Color(0.46, 0.3, 0.17)),
		_b(0.3, 0.1, 0.55, -0.6, Color(0.35, 0.6, 0.22), Vector3(1.1, 0.5, 1.6))]

static func _barrier_candy() -> Array:
	var parts := [_b(0.42, 0, 0.28, -1.3, PINK)]
	for i in 5:
		parts.append(_t(0.24, 0.24, 0.5, 0, 0.55, -1.0 + i * 0.5, RED if i % 2 == 0 else WHITE, LYING))
	return parts

static func _barrier_star() -> Array:
	return [_p(0.13, 4.2, 0, 0.75, 0, Toon.lit(WHITE), LYING), _b(0.26, 0, 0.75, 0, Color(1, 1, 1)), _t(0.08, 0.08, 0.75, 0, 0.38, 0, Color(0.8, 0.8, 0.9))]

static func _pillar(color: Color, cap: Color) -> Array:
	return [_t(0.95, 0.75, 34.0, 0, -17, 0, color), _t(0.9, 1.3, 1.0, 0, -0.5, 0, cap), _r(0.75, 1.1, 0, -4, 0, cap)]

static func _pillar_rope() -> Array: return _pillar(WOOD, DARK_WOOD)
static func _pillar_neon() -> Array: return _pillar(Color(0.22, 0.2, 0.36), Toon.lit(Color(0.7, 0.2, 1)))
static func _pillar_log() -> Array: return _pillar(DARK_WOOD, WOOD)

## Tunnel: Einheitsgröße, wird auf die Tunnelbreite gestreckt.
static func _portal_basalt() -> Array:
	var parts := [_r(0.98, 1.28, 0, 0, 0, Color(0.2, 0.15, 0.18), LYING)]
	for i in 11:
		var a := PI * i / 10.0
		parts.append(_t(0.13, 0.03, 0.55, cos(a) * 1.3, sin(a) * 1.3, 0, Color(0.3, 0.21, 0.23), Vector3(0, 0, a - PI / 2)))
	parts.append(_r(0.96, 1.02, 0, 0, 0.12, Toon.lit(Color(1, 0.45, 0.05)), LYING))
	return parts

static func _rib_basalt() -> Array:
	return [_r(0.94, 1.03, 0, 0, 0, Toon.lit(Color(1, 0.36, 0.05)), LYING)]

static func _portal_log() -> Array:
	var parts := [_r(0.98, 1.18, 0, 0, 0, Color(0.55, 0.53, 0.42), LYING), _x(Vector3(0.5, 0.42, 0.3), 0, 1.15, 0, Color(0.62, 0.58, 0.45))]
	for i in 13:
		var a := PI * i / 12.0
		parts.append(_x(Vector3(0.2, 0.24, 0.26), cos(a) * 1.12, sin(a) * 1.12, 0, Color(0.6, 0.57, 0.45) if i % 2 == 0 else Color(0.48, 0.5, 0.37), Vector3(0, 0, a)))
	for s: float in [-1.0, 1.0]:
		parts.append(_b(0.06, s * 0.12, 1.2, 0.14, Toon.lit(Color(1, 0.8, 0.2))))
	return parts

static func _rib_log() -> Array:
	return [_r(0.95, 1.03, 0, 0, 0, Color(0.5, 0.48, 0.38), LYING), _b(0.05, -0.88, 0.32, 0, Toon.lit(Color(1, 0.7, 0.2))), _b(0.05, 0.88, 0.32, 0, Toon.lit(Color(1, 0.7, 0.2)))]


# --- Sonnenwiese ---

static func _oak() -> Array:
	return [_t(0.6, 0.32, 3.2, 0, 1.5, 0, WOOD), _p(0.16, 1.8, 0.6, 2.7, 0, WOOD, Vector3(0, 0, -0.8)), _p(0.14, 1.6, -0.5, 2.9, 0.2, WOOD, Vector3(0.2, 0, 0.8)),
		_b(1.9, 0, 4.6, 0, LEAF), _b(1.35, 1.5, 3.9, 0.4, LEAF_DARK), _b(1.3, -1.4, 4.0, -0.5, Color(0.2, 0.6, 0.24)), _b(1.2, 0.2, 3.8, 1.4, LEAF_DARK),
		_b(1.1, -0.3, 3.9, -1.5, LEAF_DARK), _b(1.0, 0.6, 5.9, -0.3, Color(0.42, 0.82, 0.3)), _b(0.13, 1.2, 4.6, 1.3, RED), _b(0.13, -0.8, 4.9, 1.6, RED), _b(0.13, 1.8, 3.6, -0.7, RED),
		_b(0.9, 0, 0.0, 0, LEAF_DARK, Vector3(1.2, 0.35, 1.2))]

static func _birch() -> Array:
	var parts := [_t(0.28, 0.16, 4.6, 0, 2.2, 0, Color(0.95, 0.93, 0.88)), _b(1.1, 0, 5.2, 0, Color(0.6, 0.85, 0.3)), _b(0.85, 0.6, 4.2, 0.2, Color(0.48, 0.76, 0.26)),
		_b(0.8, -0.6, 4.0, -0.2, Color(0.5, 0.8, 0.26)), _b(0.7, 0.1, 6.2, 0, Color(0.7, 0.9, 0.38))]
	for i in 4:
		parts.append(_r(0.18, 0.27, 0, 0.7 + i * 0.8, 0, BLACK, Vector3(0.1, 0, 0.15), Vector3(1, 0.5, 1)))
	return parts

static func _bush() -> Array:
	return [_b(0.8, 0, 0.35, 0, LEAF_DARK), _b(0.6, 0.65, 0.3, 0.2, LEAF), _b(0.55, -0.6, 0.3, 0.1, LEAF), _b(0.09, 0.2, 0.95, 0.5, PINK), _b(0.09, -0.4, 0.75, 0.5, WHITE),
		_b(0.09, 0.7, 0.75, 0.6, PINK), _b(0.09, 0.0, 1.1, -0.2, WHITE)]

static func _sunflower() -> Array:
	var parts := [_p(0.05, 1.5, 0, 0.7, 0, LEAF_DARK), _b(0.22, 0, 1.5, 0, Color(0.42, 0.24, 0.1), Vector3(1, 1, 0.5)), _b(0.22, 0.22, 0.6, 0, LEAF, Vector3(1, 0.3, 0.6)), _b(0.22, -0.2, 0.8, 0, LEAF, Vector3(1, 0.3, 0.6))]
	parts.append_array(_circle(9, func(a: float, _i: int) -> Array: return [Toon.ball(0.16), Toon.at(cos(a) * 0.32, 1.5 + sin(a) * 0.32, 0, Vector3(0, 0, a), Vector3(1.1, 0.6, 0.35)), YELLOW]))
	return parts

static func _hay() -> Array:
	return [_t(0.9, 0.9, 1.5, 0, 0.85, 0, Color(0.95, 0.78, 0.35), SIDEWAYS), _r(0.55, 0.92, 0.72, 0.85, 0, Color(0.85, 0.65, 0.25), SIDEWAYS), _r(0.55, 0.92, -0.72, 0.85, 0, Color(0.85, 0.65, 0.25), SIDEWAYS), _r(0.86, 0.95, 0, 0.85, 0, Color(0.75, 0.5, 0.2), SIDEWAYS)]

static func _grass() -> Array:
	var parts := []
	for i in 7:
		var a := i * 2.4
		parts.append([Toon.tube(0.07, 0.0, 0.75), Toon.at(cos(a) * 0.05 * i, 0.3, sin(a) * 0.05 * i, Vector3(sin(a) * 0.4, 0, -cos(a) * 0.4)), LEAF if i % 2 else Color(0.45, 0.82, 0.3)])
	return parts

static func _rock() -> Array:
	return [_b(1.2, 0, 0.4, 0, STONE, Vector3(1, 0.75, 0.9)), _b(0.8, 1.0, 0.25, 0.4, Color(0.48, 0.47, 0.56), Vector3(1, 0.8, 1)), _b(0.5, -0.9, 0.15, 0.6, Color(0.66, 0.65, 0.72)), _b(0.7, 0, 1.0, 0, Color(0.4, 0.68, 0.3), Vector3(1.1, 0.4, 1))]

static func _windmill() -> Array:
	var parts := [_t(3.2, 2.0, 10, 0, 5, 0, Color(0.98, 0.95, 0.86)), _t(2.5, 0.2, 2.8, 0, 11.3, 0, RED), _r(2.0, 2.5, 0, 9.9, 0, WOOD), _x(Vector3(1.5, 2.6, 0.5), 0, 1.3, 3.0, DARK_WOOD), _r(3.1, 3.5, 0, 0.3, 0, STONE)]
	for y: float in [4.5, 7.5]:
		parts.append(_b(0.55, 0, y, 2.75 - y * 0.12, Color(0.4, 0.75, 1), Vector3(1, 1, 0.4)))
		parts.append(_r(0.5, 0.7, 0, y, 2.8 - y * 0.12, WOOD, LYING))
	return parts

## Drehende Flügel, siehe Scenery.
static func _windmill_blades() -> Array:
	var parts := [_b(0.5, 0, 0, 0, YELLOW)]
	for i in 4:
		var a := PI / 2 * i
		parts.append(_p(0.12, 6.0, cos(a) * 3, sin(a) * 3, 0, WOOD, Vector3(0, 0, a - PI / 2)))
		parts.append(_x(Vector3(1.4, 4.2, 0.1), cos(a) * 3.8 - sin(a) * 0.7, sin(a) * 3.8 + cos(a) * 0.7, 0, WHITE, Vector3(0, 0, a - PI / 2)))
	return parts

static func _barn() -> Array:
	var parts := [_x(Vector3(8, 5, 10), 0, 2.5, 0, RED), _x(Vector3(3.2, 3.6, 0.3), 0, 1.8, 5.05, WHITE), _x(Vector3(2.7, 3.2, 0.4), 0, 1.6, 5.08, Color(0.75, 0.13, 0.15)), _t(1.6, 1.6, 9, 6.2, 4.5, -2, Color(0.8, 0.85, 0.92)), _b(1.6, 6.2, 9, -2, BLUE)]
	for s: float in [-1.0, 1.0]:
		parts.append(_x(Vector3(5.6, 0.4, 11), s * 2.2, 6.3, 0, Color(0.42, 0.42, 0.52), Vector3(0, 0, -s * 0.62)))
		parts.append(_p(0.2, 4.3, 0, 1.7, 5.2, WHITE, Vector3(0, 0, s * 0.72)))
	parts.append([_wedge(8, 3.0, 9.8), Toon.at(0, 6.5, 0), Color(0.86, 0.17, 0.2)])
	return parts

## Liegendes Dreiecksprisma für Dächer.
static func _wedge(width: float, height: float, depth: float) -> PrismMesh:
	var m := PrismMesh.new()
	m.size = Vector3(width, height, depth)
	return m

static func _balloon() -> Array:
	var parts := [_b(5.0, 0, 0, 0, WHITE, Vector3(1, 1.12, 1)), _t(1.1, 3.6, 3.4, 0, -5.4, 0, RED), _x(Vector3(2, 1.6, 2), 0, -10.2, 0, WOOD), _r(1.0, 1.35, 0, -9.4, 0, DARK_WOOD)]
	parts.append_array(_circle(8, func(a: float, i: int) -> Array: return [Toon.ball(2.6), Toon.at(cos(a) * 2.75, 0, sin(a) * 2.75, Vector3(0, -a, 0), Vector3(1, 2.0, 0.8)), RAINBOW[i % 4]]))
	parts.append_array(_circle(4, func(a: float, _i: int) -> Array: return _p(0.05, 3.0, cos(a + 0.8) * 1.1, -8.2, sin(a + 0.8) * 1.1, DARK_WOOD)))
	return parts

## Tribüne mit Publikum, 40 m lang, Blick nach +Z.
static func _stand() -> Array:
	var parts := []
	for i in 4:
		parts.append(_x(Vector3(36, 1.2 * (i + 1), 2.0), 0, 0.6 * (i + 1) - 0.8, -i * 2.0, WHITE if i % 2 == 0 else Color(0.4, 0.6, 1)))
		for k in 15:
			var x := -16.8 + k * 2.4 + fmod(k * 1.7 + i * 2.3, 1.0)
			var y := 1.2 * (i + 1) - 0.8
			var color := RAINBOW[(k * 5 + i * 3) % 6]
			parts.append([Toon.pill(0.36, 1.2), Toon.at(x, y + 0.5, -i * 2.0), color])
			parts.append([Toon.ball(0.3), Toon.at(x, y + 1.3, -i * 2.0), color.lightened(0.55)])
			if (k + i) % 3 == 0:
				parts.append(_p(0.09, 0.9, x + 0.4, y + 1.3, -i * 2.0, color, Vector3(0, 0, -0.4)))
	for k in 5:
		parts.append(_p(0.15, 8, -17 + k * 8.5, 4, -7.4, Color(0.8, 0.82, 0.9)))
	parts.append(_x(Vector3(37, 0.3, 9), 0, 8, -4, RED, Vector3(0.12, 0, 0)))
	return parts


# --- Palmenbucht ---

static func _palm() -> Array:
	var parts := []
	for i in 7:
		var bend := i * i * 0.035
		parts.append(_t(0.36 - i * 0.025, 0.3 - i * 0.025, 1.0, bend, 0.45 + i * 0.92, 0, WOOD.lightened(0.12 if i % 2 else 0.24), Vector3(0, 0, -i * 0.05)))
	for i in 9:
		var a := TAU * i / 9.0
		for k in 3:
			var out := 0.6 + k * 0.95
			parts.append([Toon.ball(0.68), Toon.at(1.5 + cos(a) * out, 6.9 - k * k * 0.32, sin(a) * out, Vector3(0, -a, -0.25 - k * 0.32), Vector3(1.1, 0.13, 0.5 - k * 0.09)), LEAF if (i + k) % 2 else Color(0.36, 0.8, 0.3)])
	for i in 3:
		parts.append(_b(0.24, 1.5 + cos(i * 2.1) * 0.35, 6.4, sin(i * 2.1) * 0.35, DARK_WOOD))
	return parts

static func _parasol() -> Array:
	var parts := [_p(0.06, 3.0, 0, 1.4, 0, WHITE), _b(0.12, 0, 2.95, 0, WHITE), _x(Vector3(0.9, 0.06, 2.0), 1.5, 0.12, 0.3, BLUE), _x(Vector3(0.9, 0.07, 0.4), 1.5, 0.13, 0.9, WHITE), _b(0.32, -1.3, 0.35, 0.8, RED), _r(0.24, 0.35, -1.3, 0.35, 0.8, WHITE)]
	parts.append_array(_circle(8, func(a: float, i: int) -> Array: return [Toon.ball(0.75), Toon.at(cos(a) * 0.75, 2.5, sin(a) * 0.75, Vector3(0, -a, -0.35), Vector3(1.15, 0.35, 0.78)), RED if i % 2 == 0 else WHITE]))
	return parts

static func _shell() -> Array:
	var parts := [_b(0.16, 0, 0.1, 0, Color(1, 0.55, 0.4), Vector3(1, 0.6, 1))]
	parts.append_array(_circle(5, func(a: float, _i: int) -> Array: return [Toon.pill(0.11, 0.55), Toon.at(cos(a) * 0.25, 0.08, sin(a) * 0.25, Vector3(0, -a, PI / 2)), Color(1, 0.55, 0.4)]))
	return parts

static func _castle() -> Array:
	var sand := Color(0.93, 0.76, 0.46)
	var parts := [_t(1.3, 1.1, 0.8, 0, 0.3, 0, sand), _t(0.5, 0.45, 1.3, 0, 1.2, 0, sand), _t(0.55, 0.0, 0.6, 0, 2.1, 0, Color(0.85, 0.64, 0.36)), _p(0.03, 0.8, 0, 2.6, 0, WHITE), _x(Vector3(0.4, 0.25, 0.03), 0.2, 2.8, 0, RED)]
	parts.append_array(_circle(4, func(a: float, _i: int) -> Array: return _t(0.35, 0.3, 1.2, cos(a) * 1.1, 0.6, sin(a) * 1.1, sand.darkened(0.06))))
	return parts

static func _lighthouse() -> Array:
	var parts := [_b(5, 0, -1, 0, STONE, Vector3(1.2, 0.5, 1.1)), _b(3, 3.5, -0.3, 2, Color(0.48, 0.47, 0.56), Vector3(1, 0.7, 1))]
	for i in 5:
		parts.append(_t(2.3 - i * 0.22, 2.08 - i * 0.22, 2.6, 0, 2.6 + i * 2.6, 0, WHITE if i % 2 else RED))
	parts.append_array([_t(1.9, 1.9, 0.3, 0, 14.4, 0, BLACK), _t(1.0, 1.0, 1.8, 0, 15.4, 0, Toon.lit(Color(1, 0.92, 0.5))), _t(1.5, 0.1, 1.4, 0, 17, 0, RED), _b(0.25, 0, 17.8, 0, YELLOW), _r(1.75, 1.9, 0, 15.2, 0, BLACK)])
	return parts

static func _hut() -> Array:
	var parts := [_x(Vector3(6, 0.3, 5), 0, 0.5, 0, WOOD), _x(Vector3(5, 2.6, 3.4), 0, 1.9, -0.5, Color(0.95, 0.75, 0.45)), _x(Vector3(2.8, 1.2, 0.2), 0, 2.2, 1.25, DARK_WOOD), _x(Vector3(3.2, 0.2, 0.8), 0, 1.55, 1.5, WOOD)]
	for i in 3:
		parts.append([Toon.tube(4.4 - i * 1.2, 2.6 - i * 1.1, 1.0), Toon.at(0, 3.6 + i * 0.8, -0.2, Vector3.ZERO, Vector3(1, 1, 0.85)), Color(0.86, 0.68, 0.35).darkened(i % 2 * 0.12)])
	for x: float in [-2.7, 2.7]:
		parts.append(_p(0.14, 3.2, x, 1.7, 2.2, WOOD))
		parts.append(_b(0.2, x, 2.9, 2.3, Toon.lit(Color(1, 0.6, 0.3))))
	for i in 3:
		parts.append(_p(0.3, 2.4, 3.6 + i * 0.6, 1.5, 1.8, RAINBOW[i], Vector3(0, 0, 0.12)))
	return parts

static func _boat() -> Array:
	return [_b(2.0, 0, 0.6, 0, WHITE, Vector3(0.75, 0.55, 2.0)), _b(2.05, 0, 0.35, 0, RED, Vector3(0.74, 0.45, 2.0)), _x(Vector3(2.2, 0.2, 5.6), 0, 1.45, 0, WOOD), _p(0.12, 9, 0, 5.5, 0, WOOD),
		[_sail(4.0, 7.0), Toon.at(0, 5.6, 2.0, Vector3(0, PI / 2, 0)), Color(1, 0.98, 0.92)], [_sail(3.0, 5.0), Toon.at(0, 4.8, -1.7, Vector3(0, -PI / 2, 0)), Color(1, 0.6, 0.25)], _x(Vector3(0.05, 0.5, 1.0), 0, 9.9, 0.5, BLUE)]

static func _sail(width: float, height: float) -> PrismMesh:
	var m := PrismMesh.new()
	m.left_to_right = 1.0
	m.size = Vector3(width, height, 0.12)
	return m


# --- Frostgipfel ---

static func _snowpine() -> Array:
	var parts := [_t(0.4, 0.3, 1.8, 0, 0.8, 0, DARK_WOOD), _b(1.2, 0, 0, 0, Color(0.88, 0.93, 1), Vector3(1.2, 0.3, 1.2))]
	for i in 4:
		var w := 2.1 - i * 0.45
		parts.append(_t(w, w * 0.25, 1.9, 0, 2.2 + i * 1.25, 0, Color(0.1, 0.42, 0.4).lightened(i * 0.06)))
		parts.append(_t(w * 0.82, w * 0.2, 1.4, 0, 2.55 + i * 1.25, 0, Color(0.95, 0.98, 1)))
	parts.append(_b(0.3, 0, 7.6, 0, WHITE))
	return parts

static func _snowman() -> Array:
	return [_b(0.8, 0, 0.6, 0, WHITE), _b(0.58, 0, 1.65, 0, WHITE), _b(0.42, 0, 2.45, 0, WHITE), _t(0.09, 0.0, 0.5, 0, 2.45, 0.6, Color(1, 0.5, 0.1), LYING), _b(0.06, -0.15, 2.58, 0.38, BLACK), _b(0.06, 0.15, 2.58, 0.38, BLACK),
		_t(0.45, 0.45, 0.06, 0, 2.8, 0, BLACK), _t(0.3, 0.3, 0.5, 0, 3.05, 0, BLACK), _r(0.32, 0.55, 0, 2.08, 0, RED), _p(0.05, 1.1, 0.85, 1.9, 0, WOOD, Vector3(0, 0, -1.0)), _p(0.05, 1.1, -0.85, 1.9, 0, WOOD, Vector3(0, 0, 1.0)), _b(0.07, 0, 1.75, 0.56, BLACK), _b(0.07, 0, 1.5, 0.56, BLACK)]

static func _shards(colors: Array) -> Array:
	var parts := []
	for i in 6:
		var a := i * 1.9
		var h := 4.6 - i * 0.55
		var tilt := 0.0 if i == 0 else 0.35
		var m := Toon.tube(0.5 - i * 0.04, 0.3 - i * 0.02, h)
		m.radial_segments = 6
		var tip := Toon.tube(0.3 - i * 0.02, 0.0, 0.7)
		tip.radial_segments = 6
		var place := Toon.at(cos(a) * 0.5 * signf(i), 0, sin(a) * 0.5 * signf(i), Vector3(sin(a) * tilt, 0, -cos(a) * tilt))
		parts.append([m, place * Toon.at(0, h / 2 - 0.3, 0), colors[i % colors.size()]])
		parts.append([tip, place * Toon.at(0, h + 0.05, 0), colors[(i + 1) % colors.size()]])
	return parts

static func _icicle() -> Array:
	return _shards([Color(0.45, 0.8, 1), Color(0.75, 0.93, 1), Color(0.35, 0.65, 0.98)])

static func _snowrock() -> Array:
	return [_b(1.2, 0, 0.4, 0, Color(0.5, 0.53, 0.65), Vector3(1, 0.8, 0.9)), _b(0.8, 1.0, 0.2, 0.4, Color(0.42, 0.45, 0.58)), _b(1.0, 0, 0.85, 0, WHITE, Vector3(1.05, 0.5, 0.95)), _b(0.6, 1.0, 0.6, 0.4, WHITE, Vector3(1.1, 0.5, 1.1))]

static func _drift() -> Array:
	return [_b(1.3, 0, 0, 0, Color(0.97, 0.98, 1), Vector3(1.4, 0.4, 1)), _b(0.8, 1.2, 0, 0.5, Color(0.86, 0.92, 1), Vector3(1.2, 0.45, 1))]

static func _cabin() -> Array:
	var parts := []
	for i in 6:
		for z: float in [-2.6, 2.6]:
			parts.append(_p(0.28, 7.0, 0, 0.3 + i * 0.5, z, WOOD.lightened(i % 2 * 0.08), SIDEWAYS))
		for x: float in [-3.0, 3.0]:
			parts.append(_p(0.28, 6.0, x, 0.55 + i * 0.5, 0, WOOD, LYING))
	parts.append_array([_x(Vector3(1.2, 2.2, 0.3), -1.2, 1.2, 2.85, DARK_WOOD), _x(Vector3(1.3, 1.1, 0.3), 1.3, 1.8, 2.85, Toon.lit(Color(1, 0.75, 0.3))), _x(Vector3(1.5, 0.12, 0.35), 1.3, 1.8, 2.9, DARK_WOOD), _x(Vector3(0.12, 1.2, 0.35), 1.3, 1.8, 2.9, DARK_WOOD),
		[_wedge(6.2, 2.4, 5.4), Toon.at(0, 4.4, 0), WOOD], _x(Vector3(0.9, 2.6, 0.9), 1.8, 5.2, -1, STONE), _b(0.5, 1.8, 6.5, -1, WHITE, Vector3(1.1, 0.5, 1.1))])
	for s: float in [-1.0, 1.0]:
		parts.append(_x(Vector3(4.6, 0.55, 7.0), s * 1.9, 4.6, 0, WHITE, Vector3(0, 0, -s * 0.66)))
	return parts

static func _igloo() -> Array:
	var parts := [_b(3.0, 0, 0, 0, Color(0.93, 0.97, 1)), _t(1.3, 1.3, 1.8, 0, 0.4, 3.0, Color(0.85, 0.93, 1), LYING), _t(0.95, 0.95, 1.9, 0, 0.35, 3.05, Color(0.2, 0.3, 0.5), LYING)]
	for i in 3:
		var y := 0.7 + i * 0.75
		var r := sqrt(9.0 - y * y)
		parts.append(_r(r - 0.03, r + 0.06, 0, y, 0, Color(0.7, 0.85, 1)))
	return parts

static func _peak() -> Array:
	return [_t(24, 2, 34, 0, 12, 0, Color(0.5, 0.56, 0.75)), _t(12.5, 1.5, 17, 0, 20.8, 0, WHITE), _t(17, 1, 24, 15, 7, 6, Color(0.56, 0.62, 0.8)), _t(8.3, 0.8, 11.5, 15, 13.6, 6, WHITE), _t(18, 1, 22, -16, 6, 4, Color(0.45, 0.51, 0.7)), _t(8.5, 0.8, 10, -16, 12.3, 4, WHITE)]


# --- Vulkanschlund ---

static func _spike() -> Array:
	var parts := []
	for i in 4:
		var a := i * 1.8
		var h := 5.0 - i * 1.0
		var m := Toon.tube(0.95 - i * 0.12, 0.08, h)
		m.radial_segments = 7
		parts.append([m, Toon.at(cos(a) * 0.9 * signf(i), h / 2 - 0.3, sin(a) * 0.9 * signf(i), Vector3(sin(a) * 0.2, 0, -cos(a) * 0.2)), Color(0.24, 0.18, 0.22).lightened(i * 0.05)])
	parts.append(_b(1.0, 0, 0, 0, Toon.lit(Color(0.9, 0.25, 0.03)), Vector3(1.4, 0.12, 1.4)))
	return parts

static func _lavarock() -> Array:
	return [_b(1.1, 0, 0.4, 0, Color(0.25, 0.19, 0.22), Vector3(1, 0.8, 0.9)), _b(0.75, 0.9, 0.2, 0.5, Color(0.32, 0.23, 0.26)), _r(0.9, 1.08, 0, 0.45, 0, Toon.lit(Color(1, 0.42, 0.05)), Vector3(0.5, 0, 0.3), Vector3(1, 1, 0.9)), _b(0.5, -0.9, 0.1, 0.4, Color(0.2, 0.16, 0.19))]

static func _deadtree() -> Array:
	var bark := Color(0.2, 0.14, 0.16)
	var parts := [_t(0.4, 0.18, 3.6, 0, 1.6, 0, bark), _b(0.55, 0, 0, 0, bark, Vector3(1.3, 0.5, 1.3))]
	for i in 6:
		var a := i * 2.2
		var out := Vector3(sin(a) * 0.9, 0, -cos(a) * 0.9)
		parts.append(_p(0.1, 1.9, cos(a) * 0.65, 2.3 + i * 0.28, sin(a) * 0.65, bark, out))
		parts.append(_b(0.12, cos(a) * 1.35, 2.85 + i * 0.28, sin(a) * 1.35, Toon.lit(Color(1, 0.4, 0.08))))
	return parts

static func _bones() -> Array:
	var bone := Color(0.95, 0.9, 0.78)
	var parts := [_p(0.16, 3.6, 0, 1.3, 0, bone, LYING)]
	for i in 5:
		for s: float in [-1.0, 1.0]:
			parts.append(_p(0.09, 1.7, s * 0.55, 0.75, -1.3 + i * 0.65, bone, Vector3(0, 0, s * 0.45)))
	return parts

static func _ember() -> Array:
	return [_b(0.5, 0, 0, 0, Toon.lit(Color(1, 0.35, 0.03)), Vector3(1.4, 0.25, 1.2)), _r(0.55, 0.85, 0, 0.02, 0, Color(0.2, 0.15, 0.18)), _b(0.13, 0.2, 0.25, 0.1, Toon.lit(Color(1, 0.8, 0.2)))]

static func _volcano() -> Array:
	var rock := Color(0.28, 0.2, 0.23)
	var parts := [_t(27, 7, 34, 0, 13, 0, rock), _r(5.5, 8.6, 0, 30, 0, rock.lightened(0.08)), _t(6.6, 6.6, 0.4, 0, 30.4, 0, Toon.lit(Color(1, 0.5, 0.05)))]
	for i in 6:
		var a := i * 1.13
		var lava := Toon.lit(Color(1, 0.36, 0.04))
		for k in 3 + i % 3:
			var y := 28.0 - k * 5.2
			var r := lerpf(7.2, 27.0, (30.0 - y) / 34.0) - 0.25
			parts.append([Toon.pill(1.05 - k * 0.1, 7.0), Toon.at(cos(a + sin(k * 1.4) * 0.09) * r, y, sin(a + sin(k * 1.4) * 0.09) * r, Vector3(0, -a, 0.53)), lava])
		parts.append(_t(6, 1, 10, cos(a + 0.5) * 23, 2, sin(a + 0.5) * 23, rock.darkened(0.12)))
	return parts

static func _skull() -> Array:
	var bone := Color(0.93, 0.88, 0.76)
	var parts := [_b(2.4, 0, 3.0, 0, bone, Vector3(1, 0.95, 1.1)), _x(Vector3(2.4, 1.4, 1.8), 0, 1.0, 1.4, bone.darkened(0.05))]
	for s: float in [-1.0, 1.0]:
		parts.append_array([_b(0.72, s * 0.95, 3.0, 2.1, BLACK), _b(0.28, s * 0.95, 3.0, 2.65, Toon.lit(Color(1, 0.4, 0.05))), _t(0.55, 0.0, 3.6, s * 2.5, 5.0, 0, bone.darkened(0.12), Vector3(0, 0, -s * 0.75)), _b(0.22, s * 0.3, 2.0, 2.5, BLACK)])
	for i in 5:
		parts.append(_t(0.22, 0.06, 0.8, -0.9 + i * 0.45, 0.2, 2.2, WHITE, Vector3(PI, 0, 0)))
	return parts


# --- Neonstadt ---

static func _tower() -> Array:
	return [_x(Vector3(9, 26, 9), 0, 13, 0, Color(0.2, 0.2, 0.36)), _x(Vector3(6.6, 7, 6.6), 0, 29, 0, Color(0.27, 0.22, 0.45)), _x(Vector3(10, 1.0, 10), 0, 0.5, 0, Color(0.3, 0.28, 0.46)), _x(Vector3(9.5, 0.6, 9.5), 0, 26, 0, Color(0.42, 0.32, 0.65)), _p(0.15, 6, 0, 35, 0, Color(0.5, 0.45, 0.7))]

static func _lamp() -> Array:
	return [_t(0.18, 0.1, 6, 0, 3, 0, Color(0.32, 0.3, 0.5)), _p(0.08, 1.8, 0, 6, 0.7, Color(0.32, 0.3, 0.5), LYING), _b(0.32, 0, 5.85, 1.5, Toon.lit(Color(1, 0.85, 0.55)), Vector3(1, 0.6, 1.4)), _r(0.17, 0.26, 0, 1.0, 0, Toon.lit(CYAN))]

static func _sign() -> Array:
	return [_t(0.2, 0.2, 7, 0, 3.5, 0, Color(0.3, 0.28, 0.45)), _x(Vector3(4.2, 2.2, 0.3), 0, 6.2, 0, Color(0.1, 0.08, 0.2)), _p(0.09, 4.4, 0, 7.35, 0.1, Toon.lit(PINK), SIDEWAYS), _p(0.09, 4.4, 0, 5.05, 0.1, Toon.lit(PINK), SIDEWAYS), _p(0.09, 2.4, -2.15, 6.2, 0.1, Toon.lit(CYAN)), _p(0.09, 2.4, 2.15, 6.2, 0.1, Toon.lit(CYAN)),
		_r(0.45, 0.62, -1.1, 6.2, 0.2, Toon.lit(YELLOW), LYING), _p(0.09, 1.4, 0.3, 6.5, 0.2, Toon.lit(WHITE), SIDEWAYS), _p(0.09, 1.9, 0.55, 6.0, 0.2, Toon.lit(CYAN), SIDEWAYS)]

static func _planter() -> Array:
	return [_t(0.7, 0.85, 0.8, 0, 0.4, 0, Color(0.32, 0.3, 0.5)), _r(0.75, 0.92, 0, 0.8, 0, Toon.lit(Color(0.6, 0.25, 1))), _t(0.12, 0.09, 1.6, 0, 1.5, 0, DARK_WOOD), _b(0.85, 0, 2.7, 0, Color(0.95, 0.4, 0.75)), _b(0.6, 0.5, 2.3, 0.2, Color(0.8, 0.28, 0.65)), _b(0.55, -0.5, 2.4, -0.1, Color(1, 0.55, 0.85))]

static func _spire() -> Array:
	var parts := [_t(6, 1.6, 44, 0, 22, 0, Color(0.22, 0.2, 0.4)), _t(0.8, 0.0, 16, 0, 52, 0, Toon.lit(PINK)), _b(3.4, 0, 40, 0, Color(0.35, 0.3, 0.6), Vector3(1, 0.5, 1))]
	for i in 7:
		var y := 5.0 + i * 5.5
		var r := lerpf(6.0, 1.6, y / 44.0)
		parts.append(_r(r - 0.1, r + 0.35, 0, y, 0, Toon.lit(CYAN if i % 2 else PINK)))
	return parts

static func _wheel() -> Array:
	return [_p(0.5, 21, -4.5, 9, 0, Color(0.4, 0.35, 0.65), Vector3(0, 0, -0.45)), _p(0.5, 21, 4.5, 9, 0, Color(0.4, 0.35, 0.65), Vector3(0, 0, 0.45)), _x(Vector3(14, 0.8, 5), 0, 0.2, 0, Color(0.25, 0.22, 0.4))]

static func _wheel_blades() -> Array:
	var parts := [_r(13.6, 14.2, 0, 0, 0, Toon.lit(PINK), LYING), _r(9.8, 10.2, 0, 0, 0, Toon.lit(CYAN), LYING), _b(1.2, 0, 0, 0, YELLOW)]
	for i in 12:
		var a := TAU * i / 12.0
		parts.append(_p(0.14, 13.5, cos(a) * 7, sin(a) * 7, 0, Color(0.6, 0.55, 0.9), Vector3(0, 0, a - PI / 2)))
		parts.append(_b(1.15, cos(a) * 14, sin(a) * 14, 0, RAINBOW[i % 6]))
	return parts

static func _blimp() -> Array:
	var parts := [_b(5, 0, 0, 0, Color(0.45, 0.4, 0.8), Vector3(2.4, 1, 1)), _x(Vector3(6, 1.6, 2), 0, -5.2, 0, Color(0.25, 0.22, 0.42)), _r(4.6, 5.0, 0, 0, 0, Toon.lit(CYAN), SIDEWAYS), _r(3.9, 4.25, 6.5, 0, 0, Toon.lit(PINK), SIDEWAYS), _r(3.9, 4.25, -6.5, 0, 0, Toon.lit(PINK), SIDEWAYS)]
	for a: float in [0.0, PI / 2, PI, 3 * PI / 2]:
		parts.append([Toon.box(Vector3(3, 3.4, 0.3)), Toon.at(-10.8, cos(a) * 2.4, sin(a) * 2.4, Vector3(a, 0, 0)), Color(0.95, 0.3, 0.6)])
	return parts


# --- Dschungeltempel ---

static func _jungletree() -> Array:
	var parts := [_t(0.75, 0.4, 7.5, 0, 3.6, 0, Color(0.45, 0.3, 0.2))]
	parts.append_array(_circle(5, func(a: float, _i: int) -> Array: return [Toon.tube(0.3, 0.05, 2.2), Toon.at(cos(a) * 0.8, 0.5, sin(a) * 0.8, Vector3(-sin(a) * 0.7, 0, cos(a) * 0.7)), Color(0.4, 0.26, 0.17)]))
	parts.append_array(_circle(6, func(a: float, i: int) -> Array: return _b(1.7, cos(a) * 2.0, 7.3 + i % 2 * 0.7, sin(a) * 2.0, [LEAF_DARK, Color(0.2, 0.58, 0.22)][i % 2], Vector3(1.1, 0.6, 1.1))))
	parts.append(_b(2.2, 0, 8.8, 0, Color(0.3, 0.7, 0.25), Vector3(1.1, 0.6, 1.1)))
	for i in 4:
		parts.append(_p(0.06, 3.0 + i % 2, cos(i * 1.7) * 2.2, 5.6, sin(i * 1.7) * 2.2, Color(0.3, 0.6, 0.2)))
	return parts

static func _fern() -> Array:
	return _circle(8, func(a: float, i: int) -> Array: return [Toon.ball(0.6), Toon.at(cos(a) * 0.55, 0.5, sin(a) * 0.55, Vector3(0, -a, 0.7 if i % 2 else 0.35), Vector3(1.3, 0.12, 0.38)), LEAF if i % 2 else LEAF_DARK])

static func _bigflower() -> Array:
	var parts := [_p(0.09, 1.7, 0, 0.8, 0, LEAF_DARK), _b(0.32, 0, 1.75, 0, YELLOW), _b(0.4, 0.4, 0.3, 0, LEAF, Vector3(1.3, 0.2, 0.7)), _b(0.4, -0.4, 0.3, 0.1, LEAF, Vector3(1.3, 0.2, 0.7))]
	parts.append_array(_circle(6, func(a: float, _i: int) -> Array: return [Toon.ball(0.45), Toon.at(cos(a) * 0.55, 1.7, sin(a) * 0.55, Vector3(0, -a, 0.4), Vector3(1.2, 0.25, 0.75)), Color(1, 0.3, 0.45)]))
	return parts

static func _ruin() -> Array:
	var s := Color(0.62, 0.6, 0.48)
	return [_x(Vector3(1.9, 0.5, 1.9), 0, 0.2, 0, s), _t(0.65, 0.6, 1.4, 0, 1.1, 0, s.lightened(0.08)), _t(0.62, 0.58, 1.4, 0.06, 2.5, 0, s), _t(0.85, 0.85, 0.3, 0.05, 3.3, 0, s.darkened(0.1)), _t(0.62, 0.6, 1.5, 1.9, 0.55, 0.8, s.darkened(0.06), Vector3(PI / 2, 0.6, 0)), _b(0.6, 0.2, 3.5, 0, Color(0.32, 0.6, 0.24), Vector3(1.2, 0.35, 1.2)), _r(0.55, 0.75, 0, 1.8, 0, Color(0.3, 0.6, 0.22), Vector3(0.3, 0, 0.2))]

static func _mossrock() -> Array:
	return [_b(1.2, 0, 0.4, 0, Color(0.45, 0.48, 0.42), Vector3(1, 0.8, 0.9)), _b(0.8, 1.0, 0.2, 0.4, Color(0.38, 0.42, 0.37)), _b(1.0, 0, 0.8, 0, Color(0.32, 0.62, 0.24), Vector3(1.05, 0.5, 0.95))]

static func _mushroom() -> Array:
	var parts := [_t(0.28, 0.2, 1.2, 0, 0.5, 0, Color(0.98, 0.93, 0.82)), _b(0.85, 0, 1.2, 0, Color(0.95, 0.3, 0.2), Vector3(1, 0.6, 1)), _t(0.15, 0.1, 0.6, 0.7, 0.25, 0.3, Color(0.98, 0.93, 0.82)), _b(0.38, 0.7, 0.6, 0.3, Color(0.3, 0.6, 1), Vector3(1, 0.65, 1))]
	parts.append_array(_circle(5, func(a: float, _i: int) -> Array: return _b(0.13, cos(a) * 0.55, 1.55, sin(a) * 0.55, WHITE, Vector3(1, 0.7, 1))))
	return parts

static func _temple() -> Array:
	var s := Color(0.66, 0.62, 0.48)
	var parts := []
	for i in 6:
		var w := 22.0 - i * 3.2
		parts.append(_x(Vector3(w, 2.4, w), 0, 1.0 + i * 2.4, 0, s.darkened(i % 2 * 0.08)))
		parts.append(_x(Vector3(w + 0.5, 0.4, w + 0.5), 0, 2.1 + i * 2.4, 0, Color(0.4, 0.58, 0.3)))
	for i in 14:
		parts.append(_x(Vector3(4.2, 0.9, 1.4), 0, 0.4 + i * 1.0, 12.0 - i * 0.68, s.lightened(0.1)))
	parts.append_array([_x(Vector3(5, 4, 5), 0, 16.4, 0, s), _x(Vector3(2, 3, 0.4), 0, 15.9, 2.5, BLACK), _x(Vector3(6.4, 0.8, 6.4), 0, 18.6, 0, s.darkened(0.12)), _b(1.1, 0, 20, 0, Toon.lit(Color(1, 0.8, 0.2)))])
	for x: float in [-3.0, 3.0]:
		parts.append(_b(0.5, x, 15.4, 4.2, Toon.lit(Color(1, 0.55, 0.12)), Vector3(1, 1.6, 1)))
	return parts

static func _totem() -> Array:
	var parts := []
	var colors := [Color(0.9, 0.35, 0.2), Color(0.2, 0.65, 0.6), Color(0.95, 0.7, 0.2)]
	for i in 3:
		var y := 1.3 + i * 2.4
		parts.append(_t(1.15, 1.05, 2.3, 0, y, 0, colors[i]))
		parts.append(_r(0.95, 1.3, 0, y + 1.15, 0, DARK_WOOD))
		for s: float in [-1.0, 1.0]:
			parts.append(_b(0.33, s * 0.42, y + 0.35, 0.95, WHITE))
			parts.append(_b(0.16, s * 0.42, y + 0.35, 1.24, BLACK))
		parts.append(_p(0.16, 1.1, 0, y - 0.45, 1.05, BLACK, SIDEWAYS))
	for s: float in [-1.0, 1.0]:
		parts.append(_x(Vector3(2.4, 0.9, 0.3), s * 2.0, 6.6, 0, Color(0.9, 0.35, 0.2), Vector3(0, 0, s * 0.3)))
	parts.append(_t(0.9, 0.0, 1.4, 0, 8.3, 0, Color(0.2, 0.65, 0.6)))
	return parts


# --- Bonbontal ---

static func _lollipop() -> Array:
	var parts := [_p(0.13, 4.2, 0, 2, 0, WHITE), _t(1.35, 1.35, 0.42, 0, 4.7, 0, PINK, LYING)]
	for i in 3:
		parts.append(_r(0.2 + i * 0.42, 0.42 + i * 0.42, 0, 4.7, 0, WHITE if i % 2 == 0 else Color(0.5, 0.85, 1), LYING, Vector3(1, 2.4, 1)))
	parts.append(_x(Vector3(0.9, 0.3, 0.12), 0, 3.35, 0.1, YELLOW, Vector3(0, 0, 0.3)))
	return parts

static func _canestick() -> Array:
	var parts := []
	for i in 8:
		parts.append(_t(0.24, 0.24, 0.5, 0, 0.25 + i * 0.5, 0, RED if i % 2 == 0 else WHITE))
	for i in 7:
		var a := PI * i / 6.0
		parts.append(_p(0.24, 0.72, 0.8 - cos(a) * 0.8, 4.1 + sin(a) * 0.8, 0, RED if i % 2 == 0 else WHITE, Vector3(0, 0, -a)))
	return parts

static func _gumdrop() -> Array:
	return [_b(0.8, 0, 0.3, 0, WHITE, Vector3(1, 1.15, 1)), _b(0.45, 1.0, 0.15, 0.3, Color(0.85, 0.92, 1)), _r(0.62, 0.92, 0, 0.12, 0, Color(0.88, 0.88, 0.95))]

static func _cupcake() -> Array:
	var parts := [_t(0.95, 1.35, 1.5, 0, 0.7, 0, Color(0.55, 0.85, 1)), _b(1.45, 0, 1.6, 0, PINK, Vector3(1, 0.6, 1)), _b(1.1, 0, 2.2, 0, Color(1, 0.65, 0.82), Vector3(1, 0.6, 1)), _b(0.7, 0, 2.75, 0, Color(1, 0.8, 0.9), Vector3(1, 0.7, 1)), _b(0.3, 0, 3.3, 0, RED)]
	parts.append_array(_circle(14, func(a: float, i: int) -> Array: return [Toon.pill(0.06, 0.32), Toon.at(cos(a) * (1.25 - i % 3 * 0.25), 2.05 + i % 3 * 0.35, sin(a) * (1.25 - i % 3 * 0.25), Vector3(a, 0, 1.0)), RAINBOW[i % 6]]))
	return parts

static func _icecream() -> Array:
	return [_t(0.1, 1.1, 3.2, 0, 1.5, 0, Color(0.9, 0.65, 0.35)), _r(0.85, 1.25, 0, 3.0, 0, Color(0.8, 0.52, 0.28)), _b(1.2, 0, 3.7, 0, PINK), _b(1.05, 0, 5.0, 0, Color(0.7, 0.95, 0.75)), _b(0.85, 0, 6.1, 0, Color(1, 0.95, 0.8)), _b(0.28, 0, 7.0, 0, RED), _t(0.14, 0.14, 2.0, 0.8, 6.3, 0, Color(0.6, 0.35, 0.2), Vector3(0, 0, -0.5))]

static func _donut() -> Array:
	var parts := [_r(0.6, 1.9, 0, 1.7, 0, Color(0.9, 0.62, 0.32), LYING), [Toon.ring(0.65, 1.85), Toon.at(0, 1.7, 0.16, LYING, Vector3(1, 1.0, 1)), PINK]]
	parts.append_array(_circle(14, func(a: float, i: int) -> Array: return [Toon.pill(0.06, 0.34), Toon.at(cos(a) * (1.1 + i % 3 * 0.18), 1.7 + sin(a) * (1.1 + i % 3 * 0.18), 0.8, Vector3(0, 0, a * 3.0)), RAINBOW[i % 6]]))
	return parts

static func _cake() -> Array:
	var parts := []
	for i in 3:
		var r := 6.0 - i * 1.6
		var y := 1.6 + i * 3.2
		parts.append(_t(r, r, 3.0, 0, y, 0, [Color(1, 0.75, 0.85), Color(0.75, 0.9, 1), Color(1, 0.95, 0.75)][i]))
		parts.append(_r(r - 0.7, r + 0.3, 0, y + 1.5, 0, WHITE))
		parts.append_array(_circle(12, func(a: float, k: int) -> Array: return _b(0.5, cos(a) * r, y + 1.0 - k % 2 * 0.5, sin(a) * r, WHITE, Vector3(1, 1.4, 1))))
	parts.append_array(_circle(5, func(a: float, i: int) -> Array: return _p(0.16, 1.8, cos(a) * 1.6, 10.6, sin(a) * 1.6, RAINBOW[i])))
	parts.append_array(_circle(5, func(a: float, _i: int) -> Array: return _b(0.24, cos(a) * 1.6, 11.8, sin(a) * 1.6, Toon.lit(Color(1, 0.75, 0.2)), Vector3(1, 1.6, 1))))
	return parts


# --- Sternenbahn ---

static func _asteroid() -> Array:
	var s := Color(0.5, 0.44, 0.62)
	return [_b(1.2, 0, 0, 0, s, Vector3(1.2, 0.9, 1)), _b(0.8, 0.9, 0.4, 0.3, s.lightened(0.08)), _b(0.7, -0.8, -0.3, 0.4, s.darkened(0.12)), _r(0.2, 0.42, 0.1, 0.95, 0.3, s.darkened(0.2), Vector3(0.3, 0, 0)), _r(0.15, 0.32, -0.5, 0.2, 1.0, s.darkened(0.2), LYING)]

static func _spacecrystal() -> Array:
	return _shards([Toon.lit(Color(0.6, 0.35, 1)), Toon.lit(Color(0.3, 0.8, 1)), Toon.lit(Color(1, 0.45, 0.85))])

static func _starlet() -> Array:
	var gold := Toon.lit(Color(1, 0.85, 0.3))
	var parts := [_b(0.42, 0, 0, 0, gold, Vector3(1, 1, 0.55))]
	parts.append_array(_circle(5, func(a: float, _i: int) -> Array: return [Toon.tube(0.36, 0.0, 0.95), Toon.at(sin(a) * 0.6, cos(a) * 0.6, 0, Vector3(0, 0, -a), Vector3(1, 1, 0.6)), gold]))
	return parts

static func _planet() -> Array:
	return [_b(10, 0, 0, 0, Color(0.95, 0.5, 0.35)), _r(8.6, 10.12, 0, 1.5, 0, Color(1, 0.72, 0.45), Vector3(0.15, 0, 0.1)), _r(6.6, 8.6, 0, -5.4, 0, Color(0.8, 0.32, 0.32), Vector3(0.1, 0, 0)), _b(2.2, 14, 6, 0, Color(0.85, 0.85, 0.95))]

static func _planet2() -> Array:
	return [_b(10, 0, 0, 0, Color(0.25, 0.6, 1)), _b(4.6, 3, 7, 1.5, Color(0.35, 0.8, 0.45), Vector3(1.2, 0.7, 1)), _b(4, -6.2, 5, 1, Color(0.35, 0.8, 0.45)), _b(3.6, 1.5, 6, -6, Color(0.4, 0.85, 0.5)), _b(2.5, 5, 9, -4, WHITE, Vector3(1.6, 0.4, 1)), _b(2.2, -4, 9.6, 3, WHITE, Vector3(1.6, 0.4, 1))]

static func _ringplanet() -> Array:
	return [_b(8, 0, 0, 0, Color(0.7, 0.45, 1)), _r(6.6, 8.15, 0, 1, 0, Color(0.85, 0.62, 1)), _r(10, 13, 0, 0, 0, Color(1, 0.8, 0.45), Vector3(0.35, 0, 0.2), Vector3(1, 0.08, 1)), _r(13.6, 15, 0, 0, 0, Color(1, 0.6, 0.7), Vector3(0.35, 0, 0.2), Vector3(1, 0.08, 1))]

static func _rocket() -> Array:
	var parts := [_p(1.3, 7, 0, 4.5, 0, WHITE), _t(1.25, 0.05, 2.4, 0, 8.6, 0, RED), _b(0.6, 0, 5.6, 1.05, CYAN, Vector3(1, 1, 0.5)), _r(0.55, 0.8, 0, 5.6, 1.15, RED, LYING), _t(1.0, 0.6, 0.8, 0, 0.8, 0, STONE), _t(0.0, 0.75, 2.6, 0, -0.8, 0, Toon.lit(Color(1, 0.6, 0.1)))]
	parts.append_array(_circle(3, func(a: float, _i: int) -> Array: return [Toon.ball(1.0), Toon.at(cos(a) * 1.5, 1.8, sin(a) * 1.5, Vector3(0, -a, 0), Vector3(0.9, 1.6, 0.2)), RED]))
	return parts

static func _station() -> Array:
	var parts := [_b(3, 0, 0, 0, Color(0.85, 0.87, 0.95)), _r(8, 9.4, 0, 0, 0, Color(0.7, 0.73, 0.88)), _r(8.5, 8.9, 0, 0.75, 0, Toon.lit(CYAN)), _p(0.4, 9, 0, 4, 0, STONE), _b(0.6, 0, 8.6, 0, Toon.lit(RED))]
	parts.append_array(_circle(4, func(a: float, _i: int) -> Array: return [Toon.pill(0.6, 8), Toon.at(cos(a) * 5, 0, sin(a) * 5, Vector3(0, -a, PI / 2)), Color(0.78, 0.8, 0.92)]))
	for s: float in [-1.0, 1.0]:
		parts.append(_x(Vector3(10, 0.2, 4), s * 15, 0, 0, Color(0.2, 0.35, 0.85)))
	return parts


# --- Allgemeines ---

static func _cloud() -> Array:
	return [[Former.cloud([[Vector3(0, 0.6, 0), 5.6], [Vector3(6.2, -0.4, 0.8), 4.2], [Vector3(-6.4, -0.4, -0.8), 4.0], [Vector3(2.8, 2.6, -0.6), 4.0], [Vector3(-2.8, 1.8, 1.6), 3.8], [Vector3(10.0, -1.0, 0), 2.4], [Vector3(-10.4, -1.0, 0.4), 2.2]], Toon.detail), Transform3D(Basis.from_scale(Vector3.ONE * 0.62), Vector3.ZERO), null]]

static func _cloud2() -> Array:
	return [[Former.cloud([[Vector3(0, 1.2, 0), 5.0], [Vector3(4.2, -0.2, 1.2), 3.8], [Vector3(-4.4, 0.0, -1.0), 3.6], [Vector3(-0.8, 3.8, 0.2), 3.6], [Vector3(6.8, -1.0, 0), 2.2]], Toon.detail), Transform3D(Basis.from_scale(Vector3.ONE * 0.62), Vector3.ZERO), null]]

## Ein Torpfosten, 9 m hoch. Der Querbalken entsteht in Scenery.
static func _post_tire() -> Array:
	var parts := []
	for i in 9:
		parts.append(_r(0.45, 1.25, 0, 0.45 + i * 0.95, 0, RAINBOW[i % 4]))
	parts.append(_b(1.3, 0, 9.4, 0, YELLOW))
	return parts

static func _post_surf() -> Array:
	return [_t(0.6, 0.45, 9, 0, 4.5, 0, WOOD), [Toon.ball(1.0), Toon.at(0, 4.2, 0.6, Vector3(0, 0, 0.08), Vector3(0.95, 3.8, 0.18)), Color(0.15, 0.75, 0.9)], [Toon.ball(1.0), Toon.at(0, 4.2, 0.68, Vector3(0, 0, 0.08), Vector3(0.2, 3.6, 0.18)), WHITE], _b(1.1, 0, 9.2, 0, Color(1, 0.6, 0.2))]

static func _post_ice() -> Array:
	return [[Toon.tube(1.3, 0.7, 9), Toon.at(0, 4.5, 0), Color(0.6, 0.86, 1)], _b(1.6, 0, 0.2, 0, WHITE, Vector3(1.2, 0.6, 1.2)), _t(0.8, 0.0, 3, 0, 10.4, 0, Color(0.4, 0.7, 1)), _b(1.0, 0, 9, 0, WHITE, Vector3(1.2, 0.5, 1.2))]

static func _post_bone() -> Array:
	var bone := Color(0.95, 0.9, 0.78)
	return [_t(0.75, 0.6, 9, 0, 4.5, 0, bone), _b(1.0, 0.6, 9, 0, bone), _b(1.0, -0.6, 9, 0, bone), _r(0.6, 1.1, 0, 3, 0, Color(0.5, 0.15, 0.1)), _b(0.6, 0, 10.2, 0, Toon.lit(Color(1, 0.5, 0.08)), Vector3(1, 1.7, 1))]

static func _post_neon() -> Array:
	return [_x(Vector3(1.4, 9, 1.4), 0, 4.5, 0, Color(0.16, 0.14, 0.3)), _p(0.12, 9, -0.7, 4.5, 0.7, Toon.lit(CYAN)), _p(0.12, 9, 0.7, 4.5, 0.7, Toon.lit(PINK)), _b(0.9, 0, 9.5, 0, Toon.lit(Color(0.7, 0.3, 1)))]

static func _post_totem() -> Array: return _totem()

static func _post_cane() -> Array:
	var parts := []
	for i in 12:
		parts.append(_t(0.65, 0.65, 0.76, 0, 0.38 + i * 0.75, 0, RED if i % 2 == 0 else WHITE))
	parts.append(_b(1.3, 0, 9.6, 0, PINK))
	return parts

static func _post_star() -> Array:
	return [_t(0.3, 0.7, 9, 0, 4.5, 0, Color(0.4, 0.3, 0.85)), _r(0.6, 0.9, 0, 3, 0, Toon.lit(CYAN)), _r(0.6, 0.95, 0, 6, 0, Toon.lit(PINK)), _b(1.1, 0, 9.4, 0, Toon.lit(YELLOW))]


static func _arrows(way: float) -> Array:
	var parts := [_x(Vector3(4.4, 1.8, 0.2), 0, 2.2, 0, YELLOW), _x(Vector3(4.7, 2.1, 0.14), 0, 2.2, -0.05, Color(0.16, 0.14, 0.24)),
		_t(0.12, 0.12, 2.4, -1.5, 0.7, -0.15, STONE), _t(0.12, 0.12, 2.4, 1.5, 0.7, -0.15, STONE)]
	for i in 3:
		for s: float in [-1.0, 1.0]:
			parts.append(_x(Vector3(0.95, 0.26, 0.1), (i - 1) * 1.3, 2.2 + s * 0.3, 0.1, RED, Vector3(0, 0, s * way * 0.75)))
	return parts

static func _arrows_left() -> Array: return _arrows(1.0)
static func _arrows_right() -> Array: return _arrows(-1.0)
