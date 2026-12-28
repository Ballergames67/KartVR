class_name PowerLook
extends Node3D
## Sichtbare Dauerwirkung der Items am Fahrzeug: Regenbogenfarben, Raketenform, GPS-Nadel und Windschatten.
## Hängt am Racer und liest dessen Restzeiten ab.

const STREAKS := 14

static var _rainbow: ShaderMaterial

var racer: Racer
var own := false
var _painted: Array[MeshInstance3D] = []
var _rocket: MeshInstance3D
var _pin: MeshInstance3D
var _bits: Bits
var _wait := 0.0
var _clock := 0.0
var _hidden: Node3D
## Luftstreifen zwischen Vordermann und eigenem Kart
var _wind: MultiMesh
var _wind_node: MultiMeshInstance3D


func setup(p_racer: Racer, p_own: bool) -> void:
	racer = p_racer
	own = p_own
	# Alles vor dem Start bauen, sonst ruckelt es beim ersten Einsatz.
	# Im eigenen sitzt man obenauf: Rumpf tiefer und umgedreht, damit keine Flosse vor den Augen steht.
	_rocket = Toon.instance(Items.mesh(Items.ROCKET), self, Toon.at(0, 0.24 if own else 0.62, 0.1, Vector3(0, 0, PI if own else 0.0), Vector3(2.3, 2.3, 2.9)))
	_pin = Toon.instance(Items.mesh(Items.GPS), self)
	_bits = Bits.make("bit_funke", 30, self)
	_bits.gravity = 2.0
	for node: MeshInstance3D in [_rocket, _pin]:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visible = false
	if _rainbow == null:
		_rainbow = ShaderMaterial.new()
		_rainbow.shader = preload("res://shaders/rainbow.gdshader")
	if own:
		RearView.hide_from_mirror(_rocket)
		_build_wind()


func _build_wind() -> void:
	_wind = MultiMesh.new()
	_wind.transform_format = MultiMesh.TRANSFORM_3D
	_wind.use_colors = true
	_wind.mesh = Toon.tube(0.011, 0.011, 1.0)
	_wind.instance_count = STREAKS
	_wind_node = MultiMeshInstance3D.new()
	_wind_node.multimesh = _wind
	var paint := Toon.glow(Color(1, 1, 1, 0.99))
	paint.vertex_color_use_as_albedo = true
	_wind_node.material_override = paint
	_wind_node.custom_aabb = AABB(Vector3(-4, -1, -18), Vector3(8, 6, 24))
	_wind_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wind_node.visible = false
	add_child(_wind_node)


func _model() -> Node3D:
	return (racer as Kart).body if own else racer.get("_model")


func _process(delta: float) -> void:
	_clock += delta
	_paint_rainbow(racer.rainbow_left > 0.0)
	_show_rocket(racer.rocket_left > 0.0, delta)
	_pin.visible = racer.gps_left > 0.0 and not own
	if _pin.visible:
		_pin.transform = Transform3D(Basis(Vector3.UP, _clock * 3.0).scaled(Vector3.ONE * 0.8), Vector3(0, 2.7 + 0.1 * sin(_clock * 5.0), 0))
	if own:
		_show_wind()


func _paint_rainbow(on: bool) -> void:
	if on == not _painted.is_empty():
		return
	for node in _painted:
		if is_instance_valid(node):
			node.material_overlay = null
	_painted.clear()
	var model := _model()
	if on and model:
		for node: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			if not (node.mesh is QuadMesh) and not node.material_override is ShaderMaterial:
				node.material_overlay = _rainbow
				_painted.append(node)
		_bits.burst(global_position + Vector3.UP * 0.8, 18, 3.5, 4.0, 0.9, 0.8, ItemShapes.RAINBOW, 1.0)


## Das Fahrzeug steckt in der Rakete. Beim eigenen blendet Kart die Karosserie aus, das Lenkrad bleibt als Halt.
func _show_rocket(on: bool, delta: float) -> void:
	if _rocket.visible != on:
		_rocket.visible = on
		_bits.burst(global_position + Vector3.UP * 0.7, 20, 5.0, 4.0, 1.4, 0.7, [Color("ffb040"), Color("ff5a2e"), Color.WHITE], 1.0)
		if not own and _model():
			_model().visible = not on
	if not on:
		return
	_rocket.rotation.z = PI + sin(_clock * 7.0) * 0.015 if own else sin(_clock * 7.0) * 0.12
	_wait -= delta
	if _wait <= 0.0:
		_wait = 0.025
		var side := Vector3(randf() - 0.5, randf() - 0.5, 0)
		_bits.emit(racer.global_transform * (Vector3(0, 0.65, 1.7) + side * 0.6), racer.global_basis * (side * 3.0 + Vector3(0, 0, 4.0)), 1.5, 0.45, [Color("ffd46a"), Color("ff7a1e"), Color(0.8, 0.8, 0.85)].pick_random())


## Je länger der Windschatten hält, desto dichter die Streifen. Sie liegen seitlich, die Mitte bleibt frei.
func _show_wind() -> void:
	var t := racer.draft / Racer.DRAFT_TIME
	_wind_node.visible = t > 0.08
	if not _wind_node.visible:
		return
	var count := int(lerpf(4, STREAKS, t))
	_wind.visible_instance_count = count
	for i in count:
		var side := -1.0 if i % 2 == 0 else 1.0
		var run := fposmod(_clock * (1.1 + 0.13 * (i % 5)) + i * 0.37, 1.0)
		var at := Vector3(side * lerpf(0.75, 1.35 + 0.1 * (i % 4), run), 0.45 + 0.22 * (i % 7) + 0.1 * sin(i * 3.1), lerpf(-8.0, 1.0, run))
		var long := sin(run * PI) * lerpf(0.9, 1.7, t)
		_wind.set_instance_transform(i, Transform3D(Basis(Vector3.RIGHT, PI / 2) * Basis.from_scale(Vector3(1, long + 0.01, 1)), at))
		_wind.set_instance_color(i, Color(lerpf(0.85, 0.35, t), 0.95, 1.0, sin(run * PI) * lerpf(0.35, 0.8, t)))
