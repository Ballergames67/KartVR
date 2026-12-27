class_name Morph
extends Node3D
## Verwandelt ein Fahrzeug in Flugzeug, U-Boot oder Jetski: Bauteile klappen aus, die Räder verschwinden.
## Hängt am Racer und schaut selbst nach, in welcher Passage er gerade steckt.

## Gelenk der Flügel, Nabe des Propellers und der Schraube: beim Kart und beim Motorrad
const WING: Array[Vector3] = [Vector3(0.55, 0.5, 0.05), Vector3(0.3, 0.62, 0.05)]
const NOSE: Array[Vector3] = [Vector3(0, 0.5, -1.45), Vector3(0, 0.72, -1.45)]
const SCREW := Vector3(0, 0.47, 1.95)
const NEAR := 38.0
## Ab hier genügt bei anderen Fahrern die grobe Fassung der Bauteile.
const FINE := 11.0

var racer: Racer
var own := false
var mode := Ride.CAR
var _body: Node3D
var _rig: KartRig
var _holders: Array[Node3D] = [null, null, null, null]
var _grown: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _clock := 0.0
var _since := 0.0
var _spinners: Array[Node3D] = []
var _bits: Bits
var _wait := 0.0
var _bubble: MeshInstance3D
static var _drop: Mesh


func setup(p_racer: Racer, p_own: bool) -> void:
	racer = p_racer
	own = p_own
	# Nur bauen, was auf dieser Strecke vorkommt, und zwar vor dem Start.
	for ride in racer.race.track.rides:
		if _holders[ride.mode] == null:
			_build(ride.mode)
	if racer.race.track.rides.is_empty():
		set_process(false)
		return
	if _drop == null:
		_drop = Toon.combine([[Toon.ball(0.5), Toon.at(0, 0, 0), Color.WHITE]])
	_bits = Bits.make("", 30 if own else 18, self, _drop)
	_bits.gravity = 9.0


## Das Fahrzeugmodell, an dem die Teile hängen. Beim Fahrzeugwechsel neu aufrufen.
func attach(body: Node3D, rig: KartRig) -> void:
	_body = body
	_rig = rig
	for i in _holders.size():
		if _holders[i]:
			_holders[i].reparent(body, false)
			_place(i)


func _exit_tree() -> void:
	_drop = null


## Ein Bauteil. Bei anderen Fahrern gibt es dazu eine grobe Fassung für die Ferne.
func _part(kind: String, parent: Node3D, offset := Vector3.ZERO) -> Node3D:
	return _piece(RideModels.mesh(kind, racer.color), RideModels.mesh(kind, racer.color, 0.4), parent, offset)


func _piece(fine: Mesh, coarse: Mesh, parent: Node3D, offset := Vector3.ZERO) -> Node3D:
	var node := Node3D.new()
	parent.add_child(node)
	var near := Toon.instance(fine, node, Transform3D(Basis.IDENTITY, offset))
	near.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if own:
		RearView.hide_from_mirror(near)
	else:
		near.visibility_range_end = FINE
		var far := Toon.instance(coarse, node)
		far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		far.visibility_range_begin = FINE
		far.visibility_range_end = 160.0
	return node


func _build(kind: int) -> void:
	var holder := Node3D.new()
	add_child(holder)
	holder.visible = false
	_holders[kind] = holder
	match kind:
		Ride.PLANE:
			if own:
				# Die Flügel drehen sich beim Ausklappen um ihr Gelenk, der Ursprung der Modelle liegt aber in der Mitte des Karts.
				_part("umbau_flug_l", holder, WING[0] * Vector3(1, -1, -1))
				_part("umbau_flug_r", holder, -WING[0])
				_part("umbau_flug_heck", holder)
			_spinners.append(_part("umbau_flug_propeller", holder))
		Ride.SUB:
			_part("umbau_boot", holder)
			_spinners.append(_part("umbau_boot_schraube", holder))
			_bubble = Toon.instance(Toon.ball(1.0), holder)
			var paint := ShaderMaterial.new()
			paint.shader = preload("res://shaders/bubble.gdshader")
			paint.set_shader_parameter("inside", 1.0 if own else 0.0)
			paint.render_priority = 40
			_bubble.material_override = paint
			_bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_bubble.visibility_range_end = 0.0 if own else 70.0
			if own:
				RearView.hide_from_mirror(_bubble)
		Ride.JET:
			_part("umbau_jet", holder)
	_place(kind)


func _place(kind: int) -> void:
	var holder := _holders[kind]
	var bike := racer.vehicle
	if kind == Ride.PLANE:
		if own:
			(holder.get_child(0) as Node3D).position = WING[bike] * Vector3(-1, 1, 1)
			(holder.get_child(1) as Node3D).position = WING[bike]
		else:
			if holder.get_child_count() > 1:
				holder.get_child(0).free()
			var kit := _piece(RideModels.plane_kit(racer.color, bike), RideModels.plane_kit(racer.color, bike, 0.4), holder)
			holder.move_child(kit, 0)
		(holder.get_child(-1) as Node3D).position = NOSE[bike]
	elif kind == Ride.SUB:
		(holder.get_child(1) as Node3D).position = SCREW
		_bubble.position = Vector3(0, 1.05, 0.05)


func change(to: int) -> void:
	if to == mode:
		return
	mode = to
	_since = 0.0
	if _body == null or not _close():
		return
	var tint := Ride.COLORS[mode]
	_bits.gravity = 5.0
	_bits.burst(racer.global_position + Vector3.UP * 0.8, 12 if own else 9, 5.5 if own else 4.5, 3.0, 0.13 if own else 0.3, 0.7, [tint, Color.WHITE, tint.lightened(0.4)], 1.9 if own else 1.4)


## Landung auf dem Wasser oder Eintauchen
func splash(strength: float) -> void:
	if _bits and _close():
		_bits.gravity = 10.0
		_bits.burst(racer.global_position + Vector3.UP * 0.15, 10, 3.5 * strength, 4.5 * strength, 0.12 if own else 0.28, 0.6, [Color.WHITE, _spray_color()], 1.0)


func _close() -> bool:
	var camera := get_viewport().get_camera_3d()
	return own or (camera != null and camera.global_position.distance_to(racer.global_position) < NEAR)


func _spray_color() -> Color:
	var ride := racer.race.track.ride_at(racer.distance)
	return RideWorld.water_of(racer.race.track, ride)[2] if ride else Color.WHITE


func _process(delta: float) -> void:
	if _body == null:
		return
	_clock += delta
	_since += delta
	for i in range(1, 4):
		var holder := _holders[i]
		if holder == null:
			continue
		var goal := 1.0 if i == mode else 0.0
		_grown[i] = move_toward(_grown[i], goal, delta / (0.55 if goal > 0.0 else 0.22))
		holder.visible = _grown[i] > 0.0
		if not holder.visible:
			continue
		# Beim Ausklappen federt es über, beim Einklappen nicht.
		var size := maxf(0.01, ItemModels.spring(_grown[i] * 0.7, 9.0, 6.5) if goal > 0.0 else _grown[i])
		if i == Ride.PLANE and own:
			for k in 2:
				# Die Flügel klappen von oben herunter.
				var wing: Node3D = holder.get_child(k)
				wing.transform.basis = Basis(Vector3.BACK, (1.0 - _grown[i]) * 1.3 * (-1.0 if k == 0 else 1.0)) * Basis.from_scale(Vector3.ONE * size)
			(holder.get_child(-2) as Node3D).scale = Vector3.ONE * size
			(holder.get_child(-1) as Node3D).scale = Vector3.ONE * size
		else:
			holder.scale = Vector3.ONE * size
			if i == Ride.SUB:
				_bubble.scale = Vector3(1.7, 1.65, 2.05) * (1.0 if own else 0.95)
				(_bubble.material_override as ShaderMaterial).set_shader_parameter("strength", clampf(_grown[i] * 2.0 - 1.0, 0.0, 1.0))
	for spinner in _spinners:
		if spinner.is_visible_in_tree():
			spinner.rotate_object_local(Vector3.BACK, (6.0 + absf(racer.speed) * 0.7) * delta)
	if _rig:
		_rig.fold = move_toward(_rig.fold, 0.0 if mode == Ride.CAR else 1.0, delta / 0.3)
	_trail(delta)


## Gischt hinter dem Jetski, Blasen hinter dem U-Boot, Wölkchen hinter dem Flugzeug.
func _trail(delta: float) -> void:
	_wait -= delta
	if mode == Ride.CAR or _wait > 0.0 or absf(racer.speed) < 4.0 or not _close():
		return
	_wait = 0.07 if own else 0.11
	var side := -1.0 if randf() < 0.5 else 1.0
	var place := racer.global_transform
	match mode:
		Ride.JET:
			if racer.height < 0.25:
				_bits.gravity = 9.0
				_bits.emit(place * Vector3(side * 0.9, 0.1, 1.2), place.basis * Vector3(side * 2.2, 2.4 + randf() * 1.4, 1.0), 0.26, 0.55, Color.WHITE if randf() < 0.6 else _spray_color())
		Ride.SUB:
			_bits.gravity = -1.6
			_bits.emit(place * Vector3(side * 0.5, 0.4, 2.0), Vector3(randf() - 0.5, 0.6, randf() - 0.5), 0.1 + randf() * 0.16, 1.2, Color("#d8f8ff"))
		Ride.PLANE:
			_bits.gravity = 0.0
			_bits.emit(place * Vector3(side * (WING[racer.vehicle].x + 1.68), WING[racer.vehicle].y + 0.2, 0.4), Vector3.ZERO, 0.16, 0.8, Color.WHITE)
