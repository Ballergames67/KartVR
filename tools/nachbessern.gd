extends SceneTree
## Zweiter Durchgang über die feinen Modelle, nach tools/verfeinern.gd:
##   godot --headless --path . --xr-mode off -s tools/nachbessern.gd -- strecke_herbstwald gefahren
## 1. Rauchballen, die wie gestapelte Steine aussahen, werden zu weichen Schwaden.
## 2. Falsch geratene Oberflächen (Stoff aus Fels, Reifen mit Fell) werden berichtigt, zu dunkle Farben aufgehellt.
## Schon bearbeitete Packungen werden übersprungen.

## Hier qualmt Asche, kein Kaminrauch.
const SOOT: Array[String] = ["strecke_vulkanschlund", "strecke_dinotal", "strecke_aschewald", "bogen05"]
const DONE := "nachgebessert"
## Wort im Namen: [Oberfläche vorher, nachher (beides Nummer aus look.gdshaderinc, -1 = jede), Helligkeit, nur dunkle (-1), alle (0), nur helle (1)]
const FIXES: Dictionary[String, Array] = {
	losbude = [[1, 13, 1.0, -1], [1, 12, 1.0, 1]], stand = [[1, 0, 1.0, 1]], kaesestand = [[1, 0, 1.0, 1]], zuckerstange = [[1, 0, 1.0, 0], [5, 0, 1.0, 0]],
	klotzturm = [[1, 2, 1.0, 0]], post_bausteine = [[1, 2, 1.0, 0]], planwagen = [[1, 13, 1.0, 1]], boat = [[1, 13, 1.0, 0]],
	barrier_tire = [[6, 7, 0.8, -1], [6, 0, 1.0, 1]], post_tire = [[6, 7, 0.8, -1], [6, 0, 1.0, 0]],
	riesentulpe = [[11, 0, 1.3, 0], [3, 0, 1.3, 0]], antenne = [[1, 12, 1.0, 0]], barn = [[1, 12, 1.0, 1]], windmill = [[1, 5, 1.0, 1]],
	# Unter blauem Licht wirkt sattes Rot und Lila sonst schwarz.
	koralle_rot = [[-1, -1, 1.7, -1]], koralle_lila = [[-1, -1, 1.6, -1]], faecherkoralle = [[-1, -1, 1.5, -1]], post_korallen = [[-1, -1, 1.7, -1]], barrier_koralle = [[-1, -1, 1.8, -1]],
	tor_jet = [[1, 5, 1.5, 0], [13, 0, 1.0, 0]],
	riesenpilz = [[11, 5, 1.4, 0]], pilzgruppe = [[11, 5, 1.4, 0]], barrier_pilz = [[11, 5, 1.4, 0]], post_pilz = [[11, 5, 1.4, 0]], pilzturm = [[11, 5, 1.4, 0]],
}


func _initialize() -> void:
	for pack_name in OS.get_cmdline_user_args():
		var path := "res://models/%s.res" % pack_name
		var pack: Resource = load(path)
		if pack.has_meta(DONE):
			print(pack_name, " schon fertig")
			continue
		var changed := 0
		for kind: String in pack.meshes:
			var mesh: ArrayMesh = pack.meshes[kind]
			var smoke := 0
			var fixed := 0
			var out := ArrayMesh.new()
			for s in mesh.get_surface_count():
				var arrays := mesh.surface_get_arrays(s)
				if arrays[Mesh.ARRAY_TEX_UV] != null and arrays[Mesh.ARRAY_COLOR] != null:
					if mesh.get_meta("anim", false):
						smoke += _soften(arrays, SOOT.has(pack_name))
					for word: String in FIXES:
						if kind.trim_suffix("_lod").begins_with(word):
							fixed += _fix(arrays, FIXES[word])
				out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, mesh.surface_get_format(s) & (0xFFF << Mesh.ARRAY_FORMAT_CUSTOM_BASE))
				out.surface_set_material(s, mesh.surface_get_material(s))
			if smoke + fixed == 0:
				continue
			assert(out.get_surface_count() == mesh.get_surface_count())
			out.resource_name = kind # daran erkennt Props das Modell beim Einfärben
			for key in mesh.get_meta_list():
				out.set_meta(key, mesh.get_meta(key))
			pack.meshes[kind] = out
			changed += 1
			print("  %s:%s Rauchballen %d, Punkte %d" % [pack_name, kind, smoke, fixed])
		if changed > 0:
			pack.set_meta(DONE, true)
			print(pack_name, " gespeichert: ", ResourceSaver.save(pack, path, ResourceSaver.FLAG_COMPRESS))
	quit()


func _fix(arrays: Array, rules: Array) -> int:
	var skins: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var count := 0
	for i in skins.size():
		var layer := _layer(skins[i])
		var bright := maxf(colors[i].r, maxf(colors[i].g, colors[i].b)) > 0.6 and minf(colors[i].r, minf(colors[i].g, colors[i].b)) > 0.4
		for rule: Array in rules:
			if colors[i].a < 0.4 or (rule[0] >= 0 and rule[0] != layer) or (rule[3] < 0 and bright) or (rule[3] > 0 and not bright):
				continue
			if rule[1] >= 0:
				skins[i].x = rule[1] + 1.0
			var alpha := colors[i].a
			colors[i] = (colors[i] * rule[2]).clamp()
			if rule[2] > 2.0: # Unter blauem Licht wird sattes Rot sonst schwarz.
				colors[i] = colors[i].lerp(Color.WHITE, 0.16)
				skins[i].y *= 0.5
			colors[i].a = alpha
			count += 1
			break
	arrays[Mesh.ARRAY_TEX_UV] = skins
	arrays[Mesh.ARRAY_COLOR] = colors
	return count


## Sucht Ballen aus Fels, die zu mehreren am selben Fleck starten: das ist aufsteigender Rauch.
func _soften(arrays: Array, sooty: bool) -> int:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var skins: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var balls := []
	for part: PackedInt32Array in _parts(points, arrays[Mesh.ARRAY_INDEX]):
		if part.size() < 20:
			continue
		var c := colors[part[0]]
		var high := maxf(c.r, maxf(c.g, c.b))
		if c.a < 0.8 or not _layer(skins[part[0]]) in [-1, 1, 5, 6] or (high - minf(c.r, minf(c.g, c.b))) / maxf(high, 0.01) > 0.32:
			continue
		var box := AABB(points[part[0]], Vector3.ZERO)
		for i in part:
			box = box.expand(points[i])
		var least := minf(box.size.x, minf(box.size.y, box.size.z))
		if least > 0.05 and maxf(box.size.x, maxf(box.size.y, box.size.z)) / least < 2.0:
			balls.append([box, part])
	var count := 0
	for ball: Array in balls:
		var box: AABB = ball[0]
		var near := balls.filter(func(other: Array) -> bool:
			return (other[0] as AABB).get_center().distance_to(box.get_center()) < box.size.x * 0.45 and absf(other[0].size.x / box.size.x - 1.0) < 0.5)
		if near.size() < 3:
			continue
		count += 1
		var middle := box.get_center()
		var wide := (box.size.x + box.size.z) * 0.5
		var size := Vector3(wide * 1.06, lerpf(box.size.y, wide, 0.8), wide * 0.94)
		for i: int in ball[1]:
			var way := ((points[i] - middle) / box.size).normalized()
			var lump := 0.86 + 0.14 * sin(way.x * 5.0 + count) * sin(way.y * 6.0 + count * 2.0) * sin(way.z * 5.0 + 1.0) + 0.05 * sin(way.x * 11.0 + way.y * 9.0)
			points[i] = middle + way * size * 0.5 * lump
			normals[i] = (way / size).normalized()
			var tone := Color("#6f646a" if sooty else "#d9d7de").lerp(colors[i], 0.35)
			colors[i] = Color(tone.darkened(0.22 * (0.5 - way.y * 0.5)), 1.0)
			skins[i] = Vector2(6.0, 0.12 * (0.5 - way.y * 0.5))
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = skins
	arrays[Mesh.ARRAY_COLOR] = colors
	return count


## Wie in look.gdshaderinc: Die gespeicherte Zahl liegt manchmal knapp unter der ganzen.
static func _layer(skin: Vector2) -> int:
	return floori(skin.x - 0.95) if skin.x > 0.5 else -1


## Zusammenhängende Teile als Punktlisten
func _parts(points: PackedVector3Array, indices: PackedInt32Array) -> Array:
	var up := PackedInt32Array()
	up.resize(points.size())
	var seen := {}
	for i in points.size():
		var key := (points[i] * 500.0).round()
		up[i] = seen.get_or_add(key, i)
	for t in range(0, indices.size(), 3):
		var a := _top(up, indices[t])
		for k in [1, 2]:
			up[_top(up, indices[t + k])] = a
	var found := {}
	for i in points.size():
		var r := _top(up, i)
		if not found.has(r):
			found[r] = PackedInt32Array()
		found[r].append(i)
	return found.values()


static func _top(up: PackedInt32Array, i: int) -> int:
	while up[i] != i:
		i = up[i]
	return i
