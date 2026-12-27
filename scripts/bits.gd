class_name Bits
extends MultiMeshInstance3D
## Kleinteile für Effekte: Splitter, Tropfen, Funken, Wolken. Ein Zeichenaufruf für alle zusammen.
## Die Teile leben in Weltkoordinaten und bleiben zurück, wenn sich der Auslöser bewegt.

var gravity := 9.0
## Bremst die Teile ab, 0 = gar nicht.
var drag := 0.6
var floor_y := -INF
var _count := 0
var _next := 0
var _alive := 0
var _pos: PackedVector3Array = []
var _vel: PackedVector3Array = []
var _axis: PackedVector3Array = []
var _spin: PackedFloat32Array = []
var _size: PackedFloat32Array = []
var _age: PackedFloat32Array = []
var _life: PackedFloat32Array = []


static func make(kind: String, count: int, parent: Node3D, shape: Mesh = null) -> Bits:
	var bits := Bits.new()
	bits._count = count
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.mesh = shape if shape else ItemModels.part(kind)
	multi.instance_count = count
	bits.multimesh = multi
	bits.top_level = true
	bits.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bits.custom_aabb = AABB(Vector3.ONE * -2000, Vector3.ONE * 4000)
	bits._pos.resize(count)
	bits._vel.resize(count)
	bits._axis.resize(count)
	bits._spin.resize(count)
	bits._size.resize(count)
	bits._age.resize(count)
	bits._life.resize(count)
	for i in count:
		multi.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3.ZERO))
		multi.set_instance_color(i, Color.WHITE)
	parent.add_child(bits)
	bits.global_transform = Transform3D.IDENTITY
	bits.visible = false
	bits.set_process(false)
	return bits


## Ein Teil losschicken.
func emit(from: Vector3, speed: Vector3, size: float, life: float, color := Color.WHITE, spin := 6.0) -> void:
	var i := _next
	_next = (_next + 1) % _count
	_pos[i] = from
	_vel[i] = speed
	_axis[i] = Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5).normalized()
	_spin[i] = spin * randf_range(0.6, 1.4)
	_size[i] = size
	_age[i] = 0.0
	_life[i] = life
	multimesh.set_instance_color(i, color)
	visible = true
	set_process(true)


## Alle auf einmal nach außen.
func burst(from: Vector3, amount: int, speed: float, up: float, size: float, life: float, colors := [Color.WHITE], radius := 0.1) -> void:
	for i in amount:
		var turn := TAU * (i + randf() * 0.7) / amount
		var out := Vector3(cos(turn), 0, sin(turn))
		emit(from + out * radius, out * speed * randf_range(0.45, 1.1) + Vector3.UP * up * randf_range(0.5, 1.2), size * randf_range(0.7, 1.3), life * randf_range(0.7, 1.2), colors[i % colors.size()])


func _process(delta: float) -> void:
	var living := 0
	for i in _count:
		if _age[i] >= _life[i]:
			continue
		_age[i] += delta
		if _age[i] >= _life[i]:
			multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), _pos[i]))
			continue
		living += 1
		_vel[i] = _vel[i] * (1.0 - minf(drag * delta, 0.9)) + Vector3.DOWN * gravity * delta
		_pos[i] += _vel[i] * delta
		if _pos[i].y < floor_y:
			_pos[i].y = floor_y
			_vel[i] = Vector3(_vel[i].x * 0.6, absf(_vel[i].y) * 0.4, _vel[i].z * 0.6)
		var t := _age[i] / _life[i]
		var size := _size[i] * smoothstep(0.0, 0.08, t) * (1.0 - smoothstep(0.55, 1.0, t))
		multimesh.set_instance_transform(i, Transform3D(Basis(_axis[i], _age[i] * _spin[i]).scaled(Vector3.ONE * maxf(size, 0.0001)), _pos[i]))
	if living == 0:
		visible = false
		set_process(false)
