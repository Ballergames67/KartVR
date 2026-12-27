class_name Mirror
## Spiegelglas für Außen- und Rückspiegel. Ohne Kamerabild zeigt es einen ruhigen Himmel.
## Bild einsetzen: Mirror.show_view(viewport.get_texture()). Alle drei Flächen teilen sich ein breites Bild
## einer Kamera, die nach hinten schaut: links und rechts je ein Teil, die Mitte alles (seitenverkehrt wie ein echter Spiegel).

const PARTS := {mirror_left = Vector2(0.58, 1.0), mirror_right = Vector2(0.0, 0.42), mirror_center = Vector2(0.1, 0.9)}
static var _glasses: Dictionary[String, ShaderMaterial] = {}


static func glass(part: String) -> ShaderMaterial:
	if not _glasses.has(part):
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/mirror.gdshader")
		m.set_shader_parameter("part", PARTS[part])
		_glasses[part] = m
	return _glasses[part]


## Kamerabild einsetzen, null schaltet zurück auf den Himmel.
static func show_view(view: Texture2D) -> void:
	for part: String in PARTS:
		glass(part).set_shader_parameter("view", view)
		glass(part).set_shader_parameter("live", view != null)


## Abgerundete Fläche mit UV 0..1, zeigt nach +Z. corner 0 ergibt ein Oval.
static func surface(width: float, height: float, corner: float) -> ArrayMesh:
	var points := PackedVector3Array([Vector3.ZERO])
	var uvs := PackedVector2Array([Vector2(0.5, 0.5)])
	var normals := PackedVector3Array([Vector3.BACK])
	for q in 4:
		var middle := Vector2((width / 2 - corner) * (1 if q in [0, 3] else -1), (height / 2 - corner) * (1 if q < 2 else -1))
		for i in 7:
			var a := PI / 2 * (q + i / 6.0)
			var p := middle + Vector2(cos(a), sin(a)) * corner if corner > 0.0 else Vector2(cos(a) * width, sin(a) * height) / 2
			points.append(Vector3(p.x, p.y, 0))
			uvs.append(Vector2(p.x / width + 0.5, 0.5 - p.y / height))
			normals.append(Vector3.BACK)
	var indices := PackedInt32Array()
	for i in 28:
		indices.append_array([0, 1 + (i + 1) % 28, 1 + i])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
