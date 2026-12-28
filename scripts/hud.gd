class_name KartHud
extends Node3D
## Anzeige im Rennen: Tafel am Armaturenbrett (Platz, Minikarte, Runde, Zeit) und die Meldungen vor dem Fahrer
## als 3D-Schriftzug oder Band. Alles sind feste Modelle aus ui.res plus wenige Label3D, die sich nur bei neuen Werten ändern.

const MAP_RADIUS := 0.054
## Ort der Tafel im Kart und auf dem Motorrad
const PLACE: Array[Transform3D] = [
	Transform3D(Basis(Vector3(1.3, 0, 0), Vector3(0, 1.178, -0.55), Vector3(0, 0.55, 1.178)), Vector3(0, 0.86, -0.78)),
	Transform3D(Basis(Vector3(0.8, 0, 0), Vector3(0, 0.725, -0.338), Vector3(0, 0.338, 0.725)), Vector3(0, 1.105, -0.5))]
## Meldungen: Anfang des Textes -> [Modell, Größe, Höhe]
const SHOWS: Dictionary[String, Array] = {
	"3": ["start_3", 0.75], "2": ["start_2", 0.75], "1": ["start_1", 0.75], "LOS!": ["start_los", 0.95], "ZIEL!": ["ziel", 0.8],
	"GETROFFEN!": ["band_rot", 0.8], "Treffer!": ["band_gruen", 0.8], "Abgewehrt!": ["band_blau", 0.8],
	"LETZTE RUNDE!": ["band_gold", 0.95], "Falsche Richtung!": ["umkehren", 0.7],
	"WINDSCHATTEN!": ["band_gruen", 0.7], "TRICK!": ["band_gold", 0.7], "RAKETENSTART!": ["band_gold", 0.85], "REKORD!": ["band_gold", 0.85], "GEKLAUT!": ["band_gruen", 0.8], "BEKLAUT!": ["band_rot", 0.8]}

var race: Race
var _board: Node3D
var _digits: Array[MeshInstance3D] = []
var _place := -1
var _count: Label3D
var _lap: Label3D
var _time: Label3D
var _extra: Label3D
var _dots: MultiMesh
var _map := Transform3D.IDENTITY
var _stage: Node3D
var _shape: MeshInstance3D
var _line: Label3D
var _small: Label3D
var _shown := ""
## Ort der Meldungen: im Kart unter dem Rückspiegel, auf dem Motorrad darüber
var _home := Vector3(0, 1.72, -3.0)
var _clock := 0.0
var _party := 0.0
var _bits: Bits


func setup(p_race: Race, color: Color) -> void:
	race = p_race
	_board = Node3D.new()
	add_child(_board)
	Toon.instance(Props.tinted(Props.mesh("anzeige"), color), _board).material_override = Toon.paint()
	for i in 2:
		_digits.append(Toon.instance(null, _board))
	_count = _text(_board, Vector3(-0.118, -0.022, 0.012), 0.024, Color(0.75, 0.78, 1.0))
	_lap = _text(_board, Vector3(0.155, 0.015, 0.012), 0.032, UiKit.YELLOW)
	_time = _text(_board, Vector3(0.155, -0.019, 0.012), 0.024, Color.WHITE)
	_extra = _text(_board, Vector3(0, 0.092, 0.0), 0.026, Color.WHITE)
	_extra.outline_size = 22
	_build_map()
	_stage = Node3D.new()
	add_child(_stage)
	_shape = Toon.instance(null, _stage)
	_line = _text(_stage, Vector3(0, 0, 0.1), 0.2, Color.WHITE, true)
	_line.outline_size = 26
	_small = _text(_stage, Vector3(0, -0.27, 0.1), 0.19, Color.WHITE)
	_small.outline_size = 26
	_stage.visible = false


## Kart oder Motorrad
func set_vehicle(kind: int) -> void:
	_board.transform = PLACE[kind]
	_home.y = 2.2 if kind == 1 else 1.72


func _text(parent: Node3D, at: Vector3, high: float, color: Color, big := false) -> Label3D:
	var label := Label3D.new()
	label.font = UiKit.title_font() if big else UiKit.text_font()
	label.font_size = 96
	label.pixel_size = high / 96.0
	label.modulate = color
	label.outline_modulate = UiKit.INK
	label.outline_size = 0
	label.position = at
	label.double_sided = false
	parent.add_child(label)
	return label


# --- Tafel ---

## Alle 0,1 Sekunden von der Rennleitung.
func update(place: int, count: int, lap: int, laps: int, seconds: float, extra := "") -> void:
	if place != _place:
		_show_place(place)
	_write(_count, "von %d" % count)
	_write(_lap, "Runde %d/%d" % [lap, laps])
	var tenths := int(maxf(seconds, 0.0) * 10.0)
	_write(_time, "%d:%02d.%d" % [tenths / 600, tenths / 10 % 60, tenths % 10])
	_write(_extra, extra)
	_place_dots()


func _write(label: Label3D, text: String) -> void:
	if label.text != text:
		label.text = text


func _show_place(place: int) -> void:
	var better := place < _place
	_place = place
	var text := str(place)
	for i in 2:
		_digits[i].mesh = Props.mesh("zahl_" + text[i]) if i < text.length() else null
		if _digits[i].mesh == null:
			continue
		var middle := _digits[i].mesh.get_aabb().get_center() * _digit_size()
		_digits[i].position = Vector3(-0.188 + (0.0 if text.length() == 1 else (i - 0.5) * 0.036) - middle.x, -middle.y, 0.008)
		# Überholt: die Zahl springt heraus, sonst kippt sie nur um.
		_digits[i].scale = Vector3.ONE * (0.1 if better else 0.03)
		_digits[i].rotation = Vector3(0 if better else -1.4, 0, 0)
		var tween := create_tween().set_parallel()
		tween.tween_property(_digits[i], "scale", Vector3.ONE * _digit_size(), 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(_digits[i], "rotation", Vector3.ZERO, 0.3)


func _digit_size() -> float:
	return 0.058 / _digits[0].mesh.get_aabb().size.y


## Streckenverlauf als flaches Band, Norden oben.
func _build_map() -> void:
	var points: Array[Vector2] = []
	var bounds := Rect2()
	var steps := 96
	for i in steps:
		var at := race.track.frame_at(race.track.length * i / steps).origin
		var point := Vector2(at.x, -at.z)
		bounds = Rect2(point, Vector2.ZERO) if i == 0 else bounds.expand(point)
		points.append(point)
	var zoom := MAP_RADIUS * 1.72 / bounds.size.length()
	var middle := bounds.get_center()
	# Welt (x, z) auf die Tafel (x, y)
	_map = Transform3D(Basis(Vector3(zoom, 0, 0), Vector3(0, 0, 0.0001), Vector3(0, -zoom, 0)), Vector3(-middle.x * zoom, -middle.y * zoom, 0.011))
	var corners := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for layer in 2:
		for i in steps:
			var way := (points[(i + 1) % steps] - points[i - 1]).normalized().orthogonal() * (0.0052 if layer == 0 else 0.0031)
			var here := (points[i] - middle) * zoom
			for side: float in [-1.0, 1.0]:
				corners.append(Vector3(here.x + way.x * side, here.y + way.y * side, 0.0095 + layer * 0.0006))
				normals.append(Vector3.BACK)
				colors.append(UiKit.INK if layer == 0 else (UiKit.YELLOW if i < 2 else Color.WHITE))
			var a := (layer * steps + i) * 2
			var b := (layer * steps + (i + 1) % steps) * 2
			indices.append_array([a, a + 1, b, b, a + 1, b + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = corners
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.vertex_color_use_as_albedo = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, paint)
	Toon.instance(mesh, _board)
	_dots = MultiMesh.new()
	_dots.transform_format = MultiMesh.TRANSFORM_3D
	_dots.use_colors = true
	_dots.mesh = Props.mesh("punkt")
	_dots.instance_count = Net.MAX_PLAYERS
	var node := MultiMeshInstance3D.new()
	node.multimesh = _dots
	node.custom_aabb = AABB(Vector3(-0.1, -0.1, -0.1), Vector3(0.2, 0.2, 0.2))
	_board.add_child(node)


func _place_dots() -> void:
	var count := mini(race.racers.size(), Net.MAX_PLAYERS)
	_dots.visible_instance_count = count
	for i in count:
		var racer := race.racers[i]
		var mine := racer == race.kart
		var at := _map * racer.global_position
		at.z = 0.0145 if mine else 0.0125
		_dots.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * (0.0078 if mine else 0.0052)), at))
		_dots.set_instance_color(i, racer.color.lightened(0.15))


# --- Meldungen ---

## Zeigt text groß vor dem Fahrer. Erste Zeile entscheidet, welches Modell erscheint, die zweite steht klein darunter.
func say(text: String) -> void:
	var lines := text.replace("ZIEL!  ", "ZIEL!\n").split("\n")
	var key := lines[0]
	_small.text = "\n".join(lines.slice(1))
	if key == _shown:
		return
	var similar := not SHOWS.has(key) and _shown != "" and not SHOWS.has(_shown) and key.left(5) == _shown.left(5)
	_shown = key
	if similar:
		_line.text = key
		return
	var show: Array = SHOWS.get(key, ["band_blau", 0.8])
	var kind: String = show[0]
	_shape.mesh = Props.mesh(kind)
	var middle := _shape.mesh.get_aabb().get_center()
	_shape.position = Vector3(-middle.x, -middle.y, 0)
	_line.text = key if kind.begins_with("band") else ""
	if _line.text != "":
		# Lange Texte passen aufs Band.
		_line.pixel_size = 0.2 / 96.0 * minf(1.0, 1.7 / maxf(_line.font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 96).x * 0.2 / 96.0, 0.1))
	_stage.visible = true
	_clock = 0.0
	_small.position.y = -0.36 if kind.begins_with("band") else -0.52
	_enter(kind, show[1])
	if key == "ZIEL!":
		_party = 6.0
	elif key == "LETZTE RUNDE!":
		_burst(18)
	elif key in ["TRICK!", "REKORD!", "RAKETENSTART!"]:
		_burst(8)


func clear() -> void:
	if _shown == "":
		return
	_shown = ""
	_small.text = ""
	# Klappt nach oben weg.
	var tween := _move()
	tween.tween_property(_stage, "scale", Vector3(1.15, 0.01, 1), 0.14)
	tween.tween_callback(func() -> void: _stage.visible = false)


func _move() -> Tween:
	if has_meta("tween") and is_instance_valid(get_meta("tween")):
		(get_meta("tween") as Tween).kill()
	var tween := create_tween()
	set_meta("tween", tween)
	return tween


func _enter(kind: String, size: float) -> void:
	var goal := Vector3.ONE * size
	_stage.rotation = Vector3.ZERO
	_stage.position = _home
	var tween := _move().set_parallel()
	if kind in ["start_3", "start_2", "start_1"]:
		# Fällt von oben herein und dreht sich dabei.
		_stage.scale = goal * 2.2
		_stage.rotation = Vector3(0, -1.6, 0)
		tween.tween_property(_stage, "scale", goal, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(_stage, "rotation", Vector3.ZERO, 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.chain().tween_interval(0.42)
		tween.chain().tween_property(_stage, "scale", goal * 0.05, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	elif kind == "start_los":
		_stage.scale = goal * 0.1
		tween.tween_property(_stage, "scale", goal, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		tween.chain().tween_interval(0.25)
		tween.chain().tween_property(_stage, "position", Vector3(0, 4.5, -5.0), 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	elif kind == "band_rot":
		_stage.scale = goal * 1.7
		_stage.rotation = Vector3(0, 0, 0.35)
		tween.tween_property(_stage, "scale", goal, 0.25).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		tween.tween_property(_stage, "rotation", Vector3(0, 0, -0.06), 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		_stage.scale = Vector3(0.05, size, size)
		tween.tween_property(_stage, "scale", goal, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _burst(count: int) -> void:
	if _bits == null:
		_bits = Bits.make("bit_stern", 70, self)
		_bits.gravity = 3.0
	var colors := [Color("ffd22e"), Color("ff5a7a"), Color("4ac8ff"), Color("6ee84a"), Color("b47aff")]
	colors.shuffle()
	for side: float in [-1.0, 1.0]:
		_bits.burst(to_global(Vector3(side * 1.1, 1.8, -3.0)), count / 2, 1.2, 2.2, 0.09, 1.6, colors, 0.1)


func _process(delta: float) -> void:
	if not _stage.visible:
		return
	_clock += delta
	if _shown == "Falsche Richtung!":
		_stage.rotation.z = sin(_clock * 9.0) * 0.16
	if _party > 0.0:
		var before := floori(_party * 2.5)
		_party -= delta
		if floori(_party * 2.5) != before:
			_burst(10)
