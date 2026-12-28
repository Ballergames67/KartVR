class_name ItemVictim
extends Node3D
## Was am getroffenen Kart passiert. Als Kind ans Kart hängen, Ursprung am Boden, dann start(seconds).

const WRAP: Dictionary[int, String] = {Items.SLIME: "opfer_schleim", Items.FROST: "opfer_eis", Items.WHIRL: "opfer_wirbel"}
const BLASTS: Array[int] = [Items.HOMING, Items.DYNAMITE]
## Kleinteile, sonst Sterne
const BITS: Dictionary[int, String] = {Items.SLIME: "tropfen", Items.FROST: "scherbe", Items.WHIRL: "blatt", Items.HOMING: "rauch", Items.DYNAMITE: "rauch", Items.BOWLING: "stern"}
const STARS := 5

## Beim eigenen Kart kleiner und weiter weg, damit die Sicht frei bleibt.
var mine := false
var type := 0
var _age := 99.0
var _length := 1.3
var _wrap: MeshInstance3D
var _flash: MeshInstance3D
var _stars: MultiMeshInstance3D
var _bits: Bits
var _shattered := false
var _wait := 0.0


func _ready() -> void:
	if _stars == null:
		set_process(false)


func start(seconds: float) -> void:
	_age = 0.0
	_length = maxf(seconds, 0.3)
	_shattered = false
	visible = true
	set_process(true)
	if _stars == null:
		_build()
	_wrap.visible = WRAP.has(type)
	if _wrap.visible:
		_wrap.mesh = ItemModels.part(WRAP[type])
	_flash.visible = not _wrap.visible and not mine
	_flash.mesh = ItemModels.part("feuerball" if type in BLASTS else "pow")
	_bits.multimesh.mesh = ItemModels.part("bit_" + BITS.get(type, "stern"))
	_bits.floor_y = global_position.y + 0.05
	var color: Color = Items.color(type) if type == Items.SLIME else (Color("7ed04a") if type == Items.WHIRL else (Color("ffb040") if type in BLASTS else Color.WHITE))
	_bits.puff = type in BLASTS
	_bits.near = 1.4 if mine else 0.0
	_bits.gravity = 9.0
	_bits.cool = Color(0.2, 0.19, 0.2) if type in BLASTS else Color(0, 0, 0, 0)
	if type in BLASTS:   # Rauch statt Splitter, am eigenen Kart nur seitlich und klein
		_bits.gravity = 1.5
		_bits.burst(global_position + Vector3.UP * 0.4, 10, 5.0, 2.5, 1.0 if mine else 1.9, 0.9, [color, color.lightened(0.35)], 1.2)
	elif type != Items.FROST:
		_bits.burst(global_position + Vector3.UP * 0.7, 16, 4.0, 5.5, 1.2, 0.9, [color, color.lightened(0.35)], 0.8)
	_process(0.0)


func _build() -> void:
	_wrap = _add()
	_flash = _add()
	_bits = Bits.make("bit_stern", 30, self)
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = ItemModels.part("bit_stern")
	multi.instance_count = STARS
	_stars = MultiMeshInstance3D.new()
	_stars.multimesh = multi
	_stars.custom_aabb = AABB(Vector3.ONE * -4, Vector3.ONE * 8)
	add_child(_stars)


func _add() -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


func _process(delta: float) -> void:
	_age += delta
	var t := _age / _length
	if t >= 1.0 and not _shattered:
		_end()
	if t >= 1.0:
		_wrap.visible = false
		_flash.visible = false
		_stars.visible = false
		if _age > _length + 1.1:
			visible = false
			set_process(false)
		return
	_flash_step()
	_wrap_step(t, delta)
	_star_step(t)
	if type in BLASTS:
		_smolder(delta)


func _end() -> void:
	_shattered = true
	if type == Items.FROST:   # der Eisblock springt
		_bits.burst(global_position + Vector3.UP * 0.8, 24, 5.0, 5.0, 1.7, 0.9, [Color.WHITE], 1.0)


func _flash_step() -> void:
	if not _flash.visible:
		return
	var t := _age / (0.85 if type in BLASTS else 0.5)
	if t >= 1.0:
		_flash.visible = false
		return
	_flash.position = Vector3(0, 0.9, 0)
	if type in BLASTS:
		_flash.position.y = 0.5
		_flash.scale = Vector3.ONE * 1.9
		_flash.set_instance_shader_parameter("alter", t)
		return
	else:
		var camera := get_viewport().get_camera_3d()
		if camera and camera.global_position.distance_to(global_position) > 2.0:
			_flash.look_at(camera.global_position)
	_flash.scale = Vector3.ONE * maxf(ItemModels.spring(_age, 15.0, 7.0) * 1.35 * (1.0 - smoothstep(0.55, 1.0, t)), 0.001)


func _wrap_step(t: float, delta: float) -> void:
	var leave := 1.0 - smoothstep(0.82, 1.0, t)
	match type:
		Items.SLIME:
			var on := ItemModels.spring(_age, 13.0, 5.0)
			_wrap.scale = Vector3(1, maxf(on * leave, 0.001), 1)
			_drip(delta, Color("c668ff"), 0.12)
		Items.FROST:
			var up := ItemModels.spring(_age, 12.0, 7.0)
			_wrap.scale = Vector3(minf(0.6 + up * 0.4, 1.1), maxf(up, 0.001), minf(0.6 + up * 0.4, 1.1))
			var shake := smoothstep(0.7, 1.0, t) * 0.05
			_wrap.position = Vector3(sin(_age * 71.0) * shake, 0, cos(_age * 63.0) * shake)
		Items.WHIRL:
			_wrap.scale = Vector3.ONE * maxf(ItemModels.spring(_age, 8.0, 6.0) * leave, 0.001)
			_wrap.position = Vector3(sin(_age * 9.0) * 0.12, 0, cos(_age * 7.0) * 0.12)
			_drip(delta, Color("ffb01e"), 0.08)


## Nach der Explosion qualmt es vorn aus der Haube.
func _smolder(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.1
	var side := randf_range(-0.35, 0.35)
	_bits.emit(global_transform * Vector3(side, 0.55, -1.9 if mine else -1.35), Vector3(side * 0.6, 1.5, 0) + global_basis.z * 0.4, 0.7 if mine else 1.3, 0.8, Color(0.42, 0.36, 0.33), 1.5)


func _drip(delta: float, color: Color, every: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = every
	var turn := randf() * TAU
	_bits.emit(global_position + Vector3(cos(turn), 0.5 + randf() * 0.4, sin(turn) * 1.2), Vector3(cos(turn), 1.4, sin(turn)), 0.8, 0.6, color)


func _star_step(t: float) -> void:
	_stars.visible = not type in [Items.FROST, Items.WHIRL] and not mine
	if not _stars.visible:
		return
	var size := smoothstep(0.0, 0.15, t) * (1.0 - smoothstep(0.82, 1.0, t)) * 0.95
	for i in STARS:
		var turn := TAU * i / STARS + _age * 4.2
		var place := Vector3(cos(turn) * 0.62, 1.98 + 0.07 * sin(_age * 6.0 + i * 2.0), 0.25 + sin(turn) * 0.62)
		_stars.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, -turn + PI / 2).scaled(Vector3.ONE * maxf(size, 0.001)), place))
