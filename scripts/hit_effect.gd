class_name HitEffect
extends Node3D
## Zeigt einen Treffer: Wirkung am Kart je nach Item, beim eigenen Kart dazu ein farbiger Rand
## und Spritzer im Blick. Die Kamera selbst bleibt ruhig, sonst würde einem in VR übel.

const SPLATS := 7
const EDGE := 8

var _camera: Camera3D
var _victim: ItemVictim
var _rim: MeshInstance3D
var _edge: MultiMeshInstance3D
var _age := 99.0
var _length := 1.3
var _type := -1


## camera nur beim eigenen Kart angeben.
func setup(camera: Camera3D = null) -> void:
	_camera = camera
	_victim = ItemModels.victim_effect(0)
	_victim.mine = camera != null
	add_child(_victim)
	_victim.visible = false
	set_process(false)
	if camera == null:
		return
	var shader := ShaderMaterial.new()
	shader.shader = preload("res://shaders/rim.gdshader")
	shader.render_priority = 100
	_rim = Toon.instance(Toon.ball(0.6), camera)
	_rim.material_override = shader
	_rim.visible = false
	RearView.hide_from_mirror(_rim)
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.instance_count = EDGE
	_edge = MultiMeshInstance3D.new()
	_edge.multimesh = multi
	_edge.visible = false
	RearView.hide_from_mirror(_edge)
	camera.add_child(_edge)


func start(type: int, length: float) -> void:
	_age = 0.0
	_type = type
	_length = length
	_victim.type = type
	_victim.start(length)
	if _camera == null:
		return
	set_process(true)
	_rim.visible = true
	(_rim.material_override as ShaderMaterial).set_shader_parameter("color", Items.color(type))
	# Dinge am Rand des Blickfelds, die Mitte bleibt frei.
	_edge.visible = type >= 0
	if type >= 0:
		var kind: String = {Items.SLIME: "tropfen", Items.DYNAMITE: "qualm", Items.HOMING: "qualm", Items.FROST: "scherbe", Items.WHIRL: "blatt"}.get(type, "stern")
		_edge.multimesh.mesh = ItemModels.part("bit_" + kind)
		for i in EDGE:
			_edge.multimesh.set_instance_color(i, Color("a13ce8") if type == Items.SLIME else (Color(0.25, 0.22, 0.24) if kind == "qualm" else Color.WHITE))


func _process(delta: float) -> void:
	_age += delta
	var t := _age / _length
	if t >= 1.0:
		_rim.visible = false
		_edge.visible = false
		set_process(false)
		return
	(_rim.material_override as ShaderMaterial).set_shader_parameter("strength", smoothstep(0.0, 0.08, t) * (1.0 - smoothstep(0.35, 1.0, t)))
	if not _edge.visible:
		return
	var size := smoothstep(0.0, 0.1, t) * (1.0 - smoothstep(0.6, 1.0, t))
	for i in EDGE:
		var turn := TAU * i / EDGE + 0.4 + (_age * 1.6 if _type == Items.WHIRL else 0.0)
		var place := Vector3(cos(turn) * 0.72, sin(turn) * 0.5, -0.95)
		var shape := Basis(Vector3.BACK, turn - PI / 2)
		var big := 0.55 + 0.25 * sin(i * 2.4)
		match _type:
			Items.SLIME:   # läuft langsam herunter
				place.y -= _age * 0.12 * (1.0 + (i % 3))
				shape = Basis.from_scale(Vector3(1.0, 1.0 + _age * 1.3, 0.35))
				big *= 1.5
			Items.FROST:   # Eiskristalle wachsen vom Rand herein
				shape = Basis(Vector3.BACK, turn + PI / 2)
				big *= 1.6
			Items.DYNAMITE, Items.HOMING:
				# Schwaden ziehen nach außen weg, quellen auf und zerreißen, jede etwas anders.
				var own := absf(sin(i * 5.7))
				place *= 1.0 + t * (0.45 + 0.5 * own)
				place.z += 0.1 * own
				shape = Basis(Vector3.BACK, turn + PI / 2 + (own - 0.5) * 1.2 + t * (own - 0.5) * 2.0)
				big *= (0.75 + 0.45 * own) * (0.8 + 0.9 * t)
				_edge.multimesh.set_instance_color(i, Color(0.62, 0.55, 0.52).lerp(Color(0.36, 0.33, 0.35), own) * Color(1, 1, 1, clampf(0.5 - 0.12 * own - t * 0.55, 0.0, 1.0)))
			_:
				shape = shape * Basis(Vector3.BACK, _age * 4.0)
		_edge.multimesh.set_instance_transform(i, Transform3D(shape.scaled(Vector3.ONE * maxf(size * big, 0.001)), place))
