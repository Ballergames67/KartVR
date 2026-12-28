extends SceneTree
## Wendet Teile, die auf links gedreht sind (Flächen und Normalen zeigen nach innen). Solche Rohre und Kugeln
## zeigen im Spiel ihre dunkle Innenseite, zum Beispiel schwarze Henkel an goldenen Pokalen.
##   godot --headless --path . --xr-mode off -s tools/wenden.gd -- strecke_herbstwald ui [nach=C:/…/ordner] [pruefen]
## Gewendet wird nur, was ringsum geschlossen ist. Die Verdeckung (UV.y) dieser Teile wird neu gerechnet, denn sie stammt von innen.

## Hier ist die Innenseite gemeint.
const INSIDE: Array[String] = ["durchlass", "tunnel", "roehre", "kuppel_innen"]

var _rays := PackedVector3Array()


func _initialize() -> void:
	var packs: Array[String] = []
	var to := "res://models"
	var only_look := false
	for word in OS.get_cmdline_user_args():
		if word.begins_with("nach="):
			to = word.trim_prefix("nach=")
		elif word == "pruefen":
			only_look = true
		else:
			packs.append(word)
	for i in 20:
		var y := 1.0 - (i + 0.5) / 10.0
		_rays.append(Vector3(cos(i * 2.39996) * sqrt(1.0 - y * y), y, sin(i * 2.39996) * sqrt(1.0 - y * y)))
	for pack_name in packs:
		var pack: Resource = load("res://models/%s.res" % pack_name)
		var changed := 0
		var parts := 0
		for kind: String in pack.meshes:
			if INSIDE.any(func(word: String) -> bool: return kind.begins_with(word)):
				continue
			var mesh: ArrayMesh = pack.meshes[kind]
			if mesh == null or mesh.get_blend_shape_count() > 0:
				continue
			var out := ArrayMesh.new()
			var turned := 0
			for s in mesh.get_surface_count():
				var arrays := mesh.surface_get_arrays(s)
				if mesh.surface_get_primitive_type(s) == Mesh.PRIMITIVE_TRIANGLES and arrays[Mesh.ARRAY_INDEX] != null and arrays[Mesh.ARRAY_NORMAL] != null:
					turned += _turn(arrays, mesh.get_aabb(), pack_name)
				var keep := (Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT) | (Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT) \
					| (Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM3_SHIFT) | Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES | Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
				out.add_surface_from_arrays(mesh.surface_get_primitive_type(s), arrays, [], {}, mesh.surface_get_format(s) & keep)
				out.surface_set_material(s, mesh.surface_get_material(s))
				out.surface_set_name(s, mesh.surface_get_name(s))
			if turned == 0:
				continue
			assert(out.get_surface_count() == mesh.get_surface_count())
			out.resource_name = kind # daran erkennt Props das Modell beim Einfärben
			for key in mesh.get_meta_list():
				out.set_meta(key, mesh.get_meta(key))
			out.custom_aabb = mesh.custom_aabb
			pack.meshes[kind] = out
			changed += 1
			parts += turned
		var result := "nur geprüft" if only_look else "nichts zu tun" if changed == 0 else error_string(ResourceSaver.save(pack, "%s/%s.res" % [to, pack_name], ResourceSaver.FLAG_COMPRESS))
		print("WENDEN %s: %d Teile in %d Modellen, %s" % [pack_name, parts, changed, result])
	quit()


func _turn(arrays: Array, box: AABB, pack_name: String) -> int:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var same := PackedInt32Array()
	same.resize(points.size())
	var seen := {}
	for i in points.size():
		same[i] = seen.get_or_add((points[i] * 2000.0).round(), i)
	var up := same.duplicate()
	for t in range(0, corners.size(), 3):
		var a := _top(up, corners[t])
		for k in [1, 2]:
			up[_top(up, corners[t + k])] = a
	# Je Teil: Rauminhalt, offene Kanten und die Dreiecke
	var room := {}
	var open := {}
	var faces := {}
	for t in range(0, corners.size(), 3):
		var part := _top(up, corners[t])
		var from := points[part]
		room[part] = room.get(part, 0.0) + (points[corners[t]] - from).dot((points[corners[t + 1]] - from).cross(points[corners[t + 2]] - from)) / 6.0
		if not faces.has(part):
			faces[part] = PackedInt32Array()
			open[part] = {}
		faces[part].append(t)
		var edges: Dictionary = open[part]
		for k in 3:
			var x := same[corners[t + k]]
			var y := same[corners[t + (k + 1) % 3]]
			if x != y and not edges.erase(Vector2i(y, x)):
				edges[Vector2i(x, y)] = true
	var fresh := PackedByteArray()
	fresh.resize(points.size())
	var count := 0
	for part: int in room:
		var list: PackedInt32Array = faces[part]
		# Vorderseiten laufen im Uhrzeigersinn, ein richtiges Teil hat deshalb negativen Inhalt.
		if list.size() < 8 or room[part] <= 0.0 or open[part].size() > list.size() * 0.02 or not _faces_in(points, normals, corners, list):
			continue
		count += 1
		for t in list:
			var swap := corners[t + 1]
			corners[t + 1] = corners[t + 2]
			corners[t + 2] = swap
			for k in 3:
				fresh[corners[t + k]] = 1
	if count == 0:
		return 0
	for i in points.size():
		if fresh[i] == 1:
			normals[i] = -normals[i]
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = corners
	if arrays[Mesh.ARRAY_TEX_UV] != null:
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var small: bool = arrays[Mesh.ARRAY_BONES] != null or pack_name in ["items", "boxes", "ui", "umbau", "hands"]
		_shade(points, normals, uv, corners, box, 60.0 if small else 46.0, not small and box.position.y > -0.6 and box.position.y < 0.3, fresh)
		arrays[Mesh.ARRAY_TEX_UV] = uv
	return count


## Zeigen die Normalen an den äußersten Punkten wirklich nach innen?
func _faces_in(points: PackedVector3Array, normals: PackedVector3Array, corners: PackedInt32Array, list: PackedInt32Array) -> bool:
	var votes := 0
	for way: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]:
		var best := -INF
		var middle := Vector3.ZERO
		for t in list:
			for k in 3:
				var high := points[corners[t + k]].dot(way)
				if high > best + 0.0001:
					best = high
					middle = normals[corners[t + k]]
				elif high > best - 0.0001:
					middle += normals[corners[t + k]]
		votes += 1 if middle.dot(way) < 0.0 else 0
	return votes >= 5


static func _top(up: PackedInt32Array, i: int) -> int:
	while up[i] != i:
		up[i] = up[up[i]]
		i = up[i]
	return i


## Verdeckung: Das Modell füllt ein Würfelraster, von jeder Ecke gehen Strahlen hinaus.
func _shade(points: PackedVector3Array, normals: PackedVector3Array, uv: PackedVector2Array, corners: PackedInt32Array, box: AABB, fine: float, grounded: bool, only: PackedByteArray) -> void:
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
		if used[i] == 0 or only[i] == 0:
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
