class_name Toon
## Hilfen für Modelle aus Grundformen und das gemeinsame Material (Oberflächen siehe look.gdshaderinc).
## Farben stecken in den Eckpunkten, damit ein ganzes Modell nur einen Draw Call braucht.

const PAINT := preload("res://shaders/toon.gdshader")
const MOVING := preload("res://shaders/toon_anim.gdshader")

## 1 = volle Rundungen für nahe Objekte, kleiner = grobe Fassung für die Ferne.
static var detail := 1.0
static var _paints: Dictionary[float, ShaderMaterial] = {}
static var _movers: Dictionary[float, ShaderMaterial] = {}
static var _styled: Dictionary[String, Shader] = {}


## Gemeinsames Material. sway lässt Pflanzen im Wind schwanken.
static func paint(sway := 0.0) -> ShaderMaterial:
	if not _paints.has(sway):
		var m := ShaderMaterial.new()
		m.shader = PAINT
		m.set_shader_parameter("sway", sway)
		_paints[sway] = m
	return _paints[sway]


## Wie paint, für Modelle mit eingebauter Bewegung (drehende Flügel, Fische, Fahnen ...).
static func moving(sway := 0.0) -> ShaderMaterial:
	if not _movers.has(sway):
		var m := ShaderMaterial.new()
		m.shader = MOVING
		m.set_shader_parameter("sway", sway)
		_movers[sway] = m
	return _movers[sway]


## Shader, der nur noch das eine gewählte Muster enthält. Der Grafikchip
## muss dann nicht bei jedem Bildpunkt zwischen allen Mustern wählen.
static func styled(shader: Shader, style: int) -> Shader:
	var key := "%s %d" % [shader.resource_path, style]
	if not _styled.has(key):
		var fixed := Shader.new()
		fixed.code = shader.code.replace("uniform int style = 0;", "const int style = %d;" % style)
		_styled[key] = fixed
	return _styled[key]


## Farbe, die von selbst leuchtet (für combine).
static func lit(color: Color) -> Color:
	return Color(color, 2.0)


static func glow(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


static func ball(radius: float, squash := 1.0) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0 * squash
	m.radial_segments = _segments(24 if radius > 0.2 else 12)
	m.rings = _segments(12 if radius > 0.2 else 6, 3)
	return m


static func tube(bottom: float, top: float, height: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.bottom_radius = bottom
	m.top_radius = top
	m.height = height
	m.radial_segments = _segments(20 if bottom > 0.15 else 10)
	m.rings = 0
	m.cap_top = top > 0.0
	return m


static func pill(radius: float, height: float) -> CapsuleMesh:
	var m := CapsuleMesh.new()
	m.radius = radius
	m.height = maxf(height, radius * 2.0)
	m.radial_segments = _segments(20 if radius > 0.2 else 8)
	m.rings = _segments(6 if radius > 0.2 else 2, 1)
	return m


static func ring(inner: float, outer: float) -> TorusMesh:
	var m := TorusMesh.new()
	m.inner_radius = inner
	m.outer_radius = outer
	m.rings = _segments(28, 8)
	m.ring_segments = _segments(10, 4)
	return m


static func box(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m


static func _segments(full: int, least := 5) -> int:
	return maxi(least, roundi(full * detail))


## Fasst Teile [Mesh, Transform3D, Color] zu einem Mesh zusammen: ein Draw Call für alles
## Deckende, einer je durchsichtiger Farbe. Color null behält die Farben eines fertigen Modells.
static func combine(parts: Array, material: Material = null) -> ArrayMesh:
	var solid := []
	var clear: Dictionary[Color, Array] = {}
	for part: Array in parts:
		if part[2] != null and part[2].a < 1.0:
			if not clear.has(part[2]):
				clear[part[2]] = []
			clear[part[2]].append(part)
		else:
			solid.append(part)
	var mesh := ArrayMesh.new()
	if not solid.is_empty():
		_add_surface(mesh, solid, material if material else paint())
	for color in clear:
		_add_surface(mesh, clear[color], glow(color))
	return mesh


static func _add_surface(mesh: ArrayMesh, parts: Array, material: Material) -> void:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var skins := PackedVector2Array()  # Oberfläche und Verdeckung, siehe look.gdshaderinc
	var indices := PackedInt32Array()
	for part: Array in parts:
		var arrays: Array = part[0].surface_get_arrays(0)
		var place: Transform3D = part[1]
		var start := points.size()
		points.append_array(place * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array))
		normals.append_array(Transform3D(place.basis.inverse().transposed()) * (arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array))
		if part[2] == null:
			colors.append_array(arrays[Mesh.ARRAY_COLOR])
			if arrays[Mesh.ARRAY_TEX_UV] != null:
				skins.append_array(arrays[Mesh.ARRAY_TEX_UV])
		else:
			var fill := PackedColorArray()
			fill.resize(arrays[Mesh.ARRAY_VERTEX].size())
			fill.fill(Color(part[2], 0.0 if part[2].a > 1.0 else 1.0))
			colors.append_array(fill)
			if part.size() > 3: # Oberfläche als viertes, sonst rät der Shader sie aus der Farbe
				var skin := PackedVector2Array()
				skin.resize(fill.size())
				skin.fill(Vector2(part[3] + 1.0, 0.0))
				skins.append_array(skin)
		skins.resize(points.size())
		for i: int in arrays[Mesh.ARRAY_INDEX]:
			indices.append(start + i)
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = points
	out[Mesh.ARRAY_NORMAL] = normals
	out[Mesh.ARRAY_COLOR] = colors
	out[Mesh.ARRAY_TEX_UV] = skins
	out[Mesh.ARRAY_INDEX] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	mesh.surface_set_material(mesh.get_surface_count() - 1, material)


static func at(x: float, y: float, z: float, rotation := Vector3.ZERO, scale := Vector3.ONE) -> Transform3D:
	return Transform3D(Basis.from_euler(rotation).scaled_local(scale), Vector3(x, y, z))


static func instance(mesh: Mesh, parent: Node, transform := Transform3D.IDENTITY) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.transform = transform
	parent.add_child(node)
	return node


## Viele Kopien, in Kacheln aufgeteilt. So zeichnet die Brille nur, was im Blick ist,
## und nimmt für entfernte Kacheln die grobe Fassung. Der Rückspiegel zeigt immer die grobe,
## Kleinkram gar nicht: im winzigen Bild sieht man den Unterschied nicht, er kostete aber fast die Hälfte.
static func scatter(parent: Node, near: Mesh, far: Mesh, places: Array[Transform3D],
		colors: Array[Color] = [], cell := 60.0, near_end := 75.0, far_end := 420.0) -> void:
	var cells: Dictionary[Vector2i, Array] = {}
	for i in places.size():
		var key := Vector2i(floori(places[i].origin.x / cell), floori(places[i].origin.z / cell))
		if not cells.has(key):
			cells[key] = []
		cells[key].append(i)
	for key in cells:
		var middle := Vector3.ZERO
		for i: int in cells[key]:
			middle += places[i].origin / cells[key].size()
		var close := _multi_node(parent, _multi(near, cells[key], places, colors, middle), middle)
		close.visibility_range_end = near_end if far else far_end
		if far:
			close.layers = RearView.MAIN_ONLY
			var coarse := _multi(far, cells[key], places, colors, middle)
			var distant := _multi_node(parent, coarse, middle)
			distant.visibility_range_begin = near_end
			distant.visibility_range_end = far_end
			if far_end <= 180.0:
				distant.layers = RearView.MAIN_ONLY
				continue
			var mirrored := _multi_node(parent, coarse, middle)
			mirrored.visibility_range_end = near_end
			mirrored.layers = RearView.MIRROR_ONLY


static func _multi(mesh: Mesh, chosen: Array, places: Array[Transform3D], colors: Array[Color], middle: Vector3) -> MultiMesh:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = not colors.is_empty()
	multi.mesh = mesh
	multi.instance_count = chosen.size()
	for k in chosen.size():
		var place := places[chosen[k]]
		place.origin -= middle
		multi.set_instance_transform(k, place)
		if multi.use_colors:
			multi.set_instance_color(k, colors[chosen[k]])
	return multi


static func _multi_node(parent: Node, multi: MultiMesh, middle: Vector3) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.multimesh = multi
	node.position = middle
	parent.add_child(node)
	return node
