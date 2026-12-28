class_name PowerLook
extends Node3D
## Sichtbare Dauerwirkung der Items am Fahrzeug: Regenbogenfarben, Raketenform, GPS-Nadel, Schrumpffunken und Windschatten.
## Hängt am Racer und liest dessen Restzeiten ab.

const STREAKS := 14
## Leuchtende Pfeile auf der Straße, solange das eigene GPS fährt
const ARROWS := 7
const ARROW_GAP := 5.5

static var _rainbow: ShaderMaterial

var racer: Racer
var own := false
var _painted: Array[MeshInstance3D] = []
var _rocket: MeshInstance3D
var _pin: MeshInstance3D
var _bits: Bits
var _smoke: Bits
var _rocket_place: Transform3D
var _rocket_time := 0.0
var _small := false
var _arrows: MultiMeshInstance3D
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
	_rocket_place = Toon.at(0, 0.24 if own else 0.62, 0.1, Vector3(0, 0, PI if own else 0.0), Vector3(2.3, 2.3, 2.9))
	_rocket = Toon.instance(Items.mesh(Items.ROCKET), self, _rocket_place)
	_pin = Toon.instance(Items.mesh(Items.GPS), self)
	_bits = Bits.make("bit_funke", 30, self)
	_bits.gravity = 2.0
	_smoke = Bits.make("bit_rauch", 26, self)
	_smoke.gravity = -0.8
	_smoke.drag = 2.5
	_smoke.puff = true
	_smoke.near = 3.0
	_bits.near = 1.8
	_smoke.cool = Color(0.55, 0.55, 0.6)
	for node: MeshInstance3D in [_rocket, _pin]:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visible = false
	if _rainbow == null:
		_rainbow = ShaderMaterial.new()
		_rainbow.shader = preload("res://shaders/rainbow.gdshader")
	if own:
		RearView.hide_from_mirror(_rocket)
		_build_wind()
		_build_arrows()


func _build_wind() -> void:
	_wind = MultiMesh.new()
	_wind.transform_format = MultiMesh.TRANSFORM_3D
	_wind.use_colors = true
	_wind.mesh = ItemModels.part("strich")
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


func _build_arrows() -> void:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = ItemModels.part("wegpfeil")
	multi.instance_count = ARROWS
	_arrows = MultiMeshInstance3D.new()
	_arrows.multimesh = multi
	_arrows.top_level = true
	_arrows.custom_aabb = AABB(Vector3.ONE * -2000, Vector3.ONE * 4000)
	_arrows.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_arrows.visible = false
	add_child(_arrows)
	_arrows.global_transform = Transform3D.IDENTITY


func _model() -> Node3D:
	return (racer as Kart).body if own else racer.get("_model")


func _process(delta: float) -> void:
	_clock += delta
	_paint_rainbow(racer.rainbow_left > 0.0)
	_show_rocket(racer.rocket_left > 0.0, delta)
	_pin.visible = racer.gps_left > 0.0 and not own
	if _pin.visible:
		_pin.transform = Transform3D(Basis(Vector3.UP, _clock * 3.0).scaled(Vector3.ONE * 0.8), Vector3(0, 2.7 + 0.1 * sin(_clock * 5.0), 0))
	_show_shrink(racer.shrink_left > 0.0)
	if own:
		_show_wind()
		_show_arrows()


func _paint_rainbow(on: bool) -> void:
	if on:   # zieht funkelnde Sterne in allen Farben nach
		_wait -= get_process_delta_time()
		if _wait <= 0.0:
			_wait = 0.035
			var side := Vector3(randf_range(-0.8, 0.8), randf_range(0.2, 1.3), 1.1)
			_bits.emit(racer.global_transform * side, racer.velocity() * 0.25 + Vector3(randf() - 0.5, 1.2, randf() - 0.5), 0.8, 0.7, Color.from_hsv(fposmod(_clock * 0.9, 1.0), 0.75, 1.0))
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
		_rocket_time = 0.0
		_bits.burst(global_position + Vector3.UP * 0.7, 20, 5.0, 4.0, 1.4, 0.7, [Color("ffb040"), Color("ff5a2e"), Color.WHITE], 1.0)
		_smoke.burst(global_position + Vector3.UP * 0.4, 10, 5.0, 1.0, 2.2, 0.8, [Color(0.95, 0.93, 0.9)], 0.9)
		if not own and _model():
			_model().visible = not on
	if not on:
		return
	_rocket_time += delta
	# Schnellt aus dem Fahrzeug heraus und dreht sich dabei einmal, das eigene bleibt ruhig.
	var grown := ItemModels.spring(_rocket_time, 13.0, 8.0) if not own else smoothstep(0.0, 0.25, _rocket_time)
	var roll := sin(_clock * 7.0) * 0.015 if own else sin(_clock * 7.0) * 0.12 + TAU * (1.0 - smoothstep(0.0, 0.55, _rocket_time))
	_rocket.transform = Transform3D(Basis(Vector3.BACK, roll) * _rocket_place.basis.scaled_local(Vector3.ONE * maxf(grown, 0.05)), _rocket_place.origin)
	_wait -= delta
	if _wait <= 0.0:
		_wait = 0.03
		var side := Vector3(randf() - 0.5, randf() - 0.5, 0)
		var nozzle := racer.global_transform * (Vector3(0, 0.65 if not own else 0.3, 2.3) + side * 0.4)
		_smoke.emit(nozzle, racer.global_basis * (side * 1.6 + Vector3(0, 0.3, 3.0)), 2.3, 0.75, Color("ff9a3a"), 2.0)
		_bits.emit(nozzle, racer.global_basis * (side * 6.0 + Vector3(0, 0, 5.0)), 0.8, 0.4, [Color("ffe08a"), Color("ff7a1e")].pick_random())


## Vom Blitz geschrumpft: Es knistert, solange die Wirkung anhält, und beim Wachsen sprüht es noch einmal.
func _show_shrink(on: bool) -> void:
	if on != _small:
		_small = on
		_bits.burst(global_position + Vector3.UP * (0.3 if own else 0.7), 12 if own else 18, 4.5, 2.0 if own else 4.5, 0.6 if own else 0.9, 0.7, [Color("cbbcff"), Color("8f7cff"), Color.WHITE], 1.4 if own else 0.6)
	if not on:
		return
	_wait -= get_process_delta_time()
	if _wait <= 0.0:
		_wait = 0.11
		var turn := randf() * TAU
		var out := Vector3(cos(turn) * 0.55, randf_range(0.1, 0.6), sin(turn) * 0.8 + (0.0 if not own else 0.4))
		_bits.emit(racer.global_transform * out, racer.velocity() * 0.9 + out * 2.0, 0.45, 0.3, [Color("cbbcff"), Color.WHITE].pick_random(), 14.0)


## Das GPS weist den Weg: Pfeile laufen vor dem Kart über die Straße.
func _show_arrows() -> void:
	_arrows.visible = racer.gps_left > 0.0 and racer.cut == null and racer.mode == Ride.CAR and racer.race.track.loop_at(racer.distance) == null
	if not _arrows.visible:
		return
	var track := racer.race.track
	var shown := smoothstep(0.0, 0.4, racer.gps_left)
	var first := ceilf((racer.distance + 5.0) / ARROW_GAP) * ARROW_GAP
	for i in ARROWS:
		var at := first + i * ARROW_GAP
		var gap := at - racer.distance
		var size := shown * smoothstep(5.0, 9.0, gap) * smoothstep(ARROWS * ARROW_GAP + 5.0, ARROWS * ARROW_GAP - 4.0, gap)
		if track.ride_at(at) or track.loop_at(at):
			size = 0.0
		size *= 1.0 + 0.18 * sin(_clock * 9.0 - i * 0.9)
		var place := track.frame_at(at).translated_local(Vector3(racer.lateral * smoothstep(30.0, 5.0, gap), 0.3, 0))
		place.basis = place.basis * Basis(Vector3.RIGHT, atan(track.slope_at(at)) + 0.32)
		_arrows.multimesh.set_instance_transform(i, place.scaled_local(Vector3(0.75, 1.0, 0.9) * maxf(size, 0.001)))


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
		_wind.set_instance_transform(i, Transform3D(Basis(Vector3.RIGHT, -PI / 2) * Basis.from_scale(Vector3(0.016, long + 0.01, 0.016)), at))
		_wind.set_instance_color(i, Color(lerpf(0.85, 0.35, t), 0.95, 1.0, sin(run * PI) * lerpf(0.35, 0.8, t)))
