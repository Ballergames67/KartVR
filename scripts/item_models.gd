class_name ItemModels
extends Node3D
## Aussehen der Items und die Bewegung der geworfenen. Höchstens drei Zeichenaufrufe je Item, die Boxfaust im Flug vier, eine Explosion fünf.
## Ablauf: model(type) -> idle() -> throw() -> land() -> burst(). Danach meldet sich finished.

signal finished

## Modelle in der Reihenfolge der Itemnummern, gebaut von tools/item_modelle.gd. Was nicht in models/items.res steckt, baut ItemShapes.
const KINDS: Array[String] = ["rakete", "homing", "regenbogen", "item_turbo", "dreifach", "item_magnet", "gps", "bowling", "dynamit", "item_blase", "item_faust", "wolke", "oel"]
## Kleinteile beim Fliegen und beim Zerplatzen
const BITS: Dictionary[int, String] = {Items.HOMING: "strich", Items.BOWLING: "strich", Items.DYNAMITE: "strich", Items.GLOVE: "stern"}
## Dauer von Feuerball und Druckwelle, Halbmesser des Feuerballs in Metern
const BLAST_TIME := 1.25
const WAVE_TIME := 0.5
const BLAST_SIZE := 3.4

static var _whole: ArrayMesh
static var _paints: Dictionary[String, ShaderMaterial] = {}

var type := 0
var _state := "idle"
var _clock := 0.0
var _since := 0.0
var _body: MeshInstance3D
var _extra: MeshInstance3D
var _spring: MeshInstance3D
var _bits: Bits
## Nur bei Explosionen: Druckwelle und Trümmer
var _wave: MeshInstance3D
var _chunks: Bits
var _emit_wait := 0.0
var _last := Vector3.ZERO
var _speed := Vector3.ZERO


static func model(kind: int) -> ItemModels:
	var node := ItemModels.new()
	node.type = kind
	return node


## Trefferwirkung am Kart, mit start(seconds).
static func victim_effect(kind: int) -> ItemVictim:
	var node := ItemVictim.new()
	node.type = kind
	return node


## Ein Modell aus dem Itempaket.
static func part(kind: String) -> ArrayMesh:
	var mesh := Props.packed("items", kind)
	if kind in ["feuerball", "druckwelle"]:
		mesh.surface_set_material(0, paint(kind))
	elif kind in ["bit_rauch", "bit_qualm"]:
		mesh.surface_set_material(0, paint("rauch"))
	elif mesh.get_meta("item", false) and mesh.get_meta("anim", false):
		mesh.surface_set_material(0, paint("item"))
	else:
		mesh.surface_set_material(0, Props.paint_for(mesh))
	return mesh


## Gemeinsames Material zu shaders/<name>.gdshader
static func paint(shader: String) -> ShaderMaterial:
	if not _paints.has(shader):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/%s.gdshader" % shader)
		_paints[shader] = m
	return _paints[shader]


## Nur das Aussehen, ein Zeichenaufruf: für Halter, Roulette, Warnschild und Bildchen.
## uses = übrige Nutzungen beim Dreifach-Turbo, 0 = voll.
static func mesh(kind: int, uses := 0) -> ArrayMesh:
	match kind:
		Items.GLOVE:
			if _whole == null:
				_whole = Toon.combine([[part("item_faust"), Toon.at(0, 0, 0), null], [part("faust_vorn"), Toon.at(0, 0, 0.1), null]])
			return _whole
		Items.TRIPLE:
			return part("dreifach%d" % (clampi(uses, 1, Items.TRIPLE_USES) if uses > 0 else Items.TRIPLE_USES))
	return part(KINDS[kind]) if Props.pack("items").meshes.has(KINDS[kind]) else ItemShapes.mesh(KINDS[kind])


func _ready() -> void:
	_body = _add(part("item_faust") if type == Items.GLOVE else mesh(type), self)
	if type == Items.GLOVE:
		_extra = _add(part("faust_vorn"), self)
		_extra.position.z = 0.1
		_spring = _add(part("feder"), self)
		_spring.position.z = 0.25
		_spring.scale.z = 0.2
	idle()


func _add(shape: ArrayMesh, parent: Node3D) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = shape
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


func _go(state: String) -> void:
	_state = state
	_since = 0.0


## Schwebt und atmet.
func idle() -> void:
	_go("idle")


## Losgeworfen: streckt sich, wirbelt und zieht eine Spur.
func throw() -> void:
	_go("throw")
	_last = global_position
	_need_bits()
	_bits.gravity = 3.0
	_bits.burst(global_position, 6, 2.0, 1.5, 0.5, 0.45, [Items.color(type)])


## Gelandet: federt ein, danach die Bewegung am Boden.
func land() -> void:
	if _state == "land":
		return
	_go("land")
	_need_bits()
	_bits.gravity = 9.0
	_bits.floor_y = global_position.y - 0.45
	_bits.burst(global_position + Vector3.DOWN * 0.3, 10, 3.2, 2.6, 0.8, 0.6, [_bit_color()])
	_body.rotation = Vector3.ZERO


## Die Kugel ist an der Bande abgeprallt.
func bounce() -> void:
	_need_bits()
	_bits.burst(global_position, 8, 3.5, 2.5, 0.7, 0.5, [Color.WHITE, Items.color(type)], 0.4)


## Zerplatzt. where = Ort in der Welt, sonst dort, wo es gerade ist.
func burst(where := Vector3.INF) -> void:
	if _state == "burst":
		return
	_go("burst")
	if where.is_finite():
		global_position = where
	_need_bits()
	_bits.gravity = 10.0
	_bits.floor_y = global_position.y - 0.5
	_body.visible = false
	if _spring:
		_spring.visible = false
	if explodes():
		_blast()
		return
	_bits.burst(global_position, 20, 5.5, 6.0, 1.3, 1.0, [_bit_color(), _bit_color().lightened(0.3), Items.color(type)], 0.25)
	if _extra == null:
		_extra = _add(part("bit_ring"), self)
	_extra.visible = true
	_extra.position = Vector3.ZERO
	_extra.rotation = Vector3.ZERO
	_extra.mesh = part("pow" if type == Items.GLOVE else "bit_ring")


## Feuerball, der zu Rauch wird, Druckwelle über den Boden, Funkenstriche und Trümmer
func _blast() -> void:
	rotation = Vector3.ZERO
	scale = Vector3.ONE
	_extra = _add(part("feuerball"), self)
	_extra.scale = Vector3.ONE * BLAST_SIZE
	_extra.position.y = -0.3
	_extra.custom_aabb = AABB(Vector3.ONE * -2.0, Vector3.ONE * 4.0)
	_wave = _add(part("druckwelle"), self)
	_wave.scale = Vector3(6.5, 1, 6.5)   # so weit reicht der Schlag
	_wave.position.y = -0.3
	for i in 24:
		var out := Vector3(randf() - 0.5, randf_range(0.05, 0.6), randf() - 0.5).normalized()
		_bits.emit(global_position + out * 0.6, out * randf_range(9.0, 17.0), randf_range(0.8, 1.5), randf_range(0.45, 0.95), [Color("ffe9a0"), Color("ffb040"), Color("ff7a22")].pick_random())
	_chunks = Bits.make("bit_brocken", 12, self)
	_chunks.floor_y = global_position.y - 0.4
	_chunks.gravity = 13.0
	_chunks.near = 2.6
	for i in 12:
		var turn := TAU * (i + randf()) / 12.0
		_chunks.emit(global_position, Vector3(cos(turn) * 5.0, randf_range(5.0, 9.5), sin(turn) * 5.0) * randf_range(0.7, 1.2), randf_range(0.8, 1.7), randf_range(0.9, 1.3), [Color("3a3532"), Color("5a4a3c"), Color("8a4a2a")].pick_random(), 11.0)


func explodes() -> bool:
	return type in [Items.HOMING, Items.DYNAMITE]


func _bit_color() -> Color:
	return Color("ffb040") if explodes() else Color.WHITE


func _need_bits() -> void:
	if _bits == null:
		_bits = Bits.make("bit_" + BITS.get(type, "funke"), 26, self)
		_bits.streak = BITS.get(type, "funke") == "strich"
		_bits.near = 2.6


func _process(delta: float) -> void:
	_clock += delta
	_since += delta
	if delta > 0.0:
		_speed = _speed.lerp((global_position - _last) / delta, 0.4)
		_last = global_position
	match _state:
		"idle":
			_idle()
		"throw":
			_fly(delta)
		"land":
			_ground(delta)
		"burst":
			_pop()


## Federnder Übergang von 0 auf 1.
static func spring(t: float, wobble := 14.0, calm := 6.0) -> float:
	return 1.0 - cos(t * wobble) * exp(-t * calm)


func _idle() -> void:
	var breath := sin(_clock * 3.0)
	_body.position = Vector3(0, breath * 0.04, 0)
	_body.scale = Vector3(1.0 - breath * 0.02, 1.0 + breath * 0.03, 1.0 - breath * 0.02)
	if type == Items.GLOVE:
		_extra.position = Vector3(0, _body.position.y, 0.1 - 0.05 * absf(breath))


func _fly(delta: float) -> void:
	var stretch := 1.0 + 0.35 * exp(-_since * 9.0) * cos(_since * 20.0)
	_body.scale = Vector3(1.0 / sqrt(stretch), 1.0 / sqrt(stretch), stretch)
	_body.position = Vector3.ZERO
	match type:
		Items.BOWLING:
			_body.rotation.x = -_since * 14.0
		Items.DYNAMITE:
			_body.rotation = Vector3(-_since * 9.0, 0, _since * 4.0)
		Items.HOMING:   # dreht sich um die Längsachse
			_body.rotation.z = _since * 5.0
		Items.GLOVE:   # Kiste fliegt, die Faust schnellt an der Feder heraus
			_punch(_since * 1.4)
	_trail(delta, 0.02 if type == Items.HOMING else 0.035)


## Boxhandschuh so weit ausgefahren (im eigenen Maßstab), nach -Z.
func punch(reach: float) -> void:
	_state = "punch"
	_body.scale = Vector3.ONE * 0.4
	_body.position = Vector3.ZERO
	_extra.position = Vector3(0, 0, 0.1 - reach)
	_extra.scale = Vector3.ONE * 1.5
	_spring.scale.z = 0.2 + reach


func _punch(t: float) -> void:
	var out := spring(clampf(t, 0.0, 2.0), 11.0, 3.2)
	_extra.position = Vector3(0, 0, 0.1 - out * 0.55)
	_spring.scale.z = 0.2 + out * 0.55
	_extra.scale = Vector3(1, 1, 1.0 + 0.25 * sin(minf(t * 9.0, PI)))
	_body.scale = Vector3.ONE


func _trail(delta: float, every: float) -> void:
	if _speed.length() < 2.0:
		return
	_emit_wait -= delta
	if _emit_wait > 0.0:
		return
	_emit_wait = every
	var side := Vector3(randf() - 0.5, randf() - 0.2, randf() - 0.5)
	_bits.emit(global_position + side * 0.35, _speed * 0.12 + side * 1.5, 0.62, 0.5, _bit_color() if randf() < 0.6 else Items.color(type))


func _ground(delta: float) -> void:
	var squash := exp(-_since * 7.0) * cos(_since * 19.0)
	_body.scale = Vector3(1.0 + squash * 0.35, 1.0 - squash * 0.45, 1.0 + squash * 0.35)
	match type:
		Items.BOWLING:   # rollt weiter, Richtung aus der eigenen Bewegung
			_body.scale = Vector3.ONE
			var flat := Vector3(_speed.x, 0, _speed.z)
			if flat.length() > 0.5:
				_body.global_rotate(Vector3.UP.cross(flat.normalized()), flat.length() * delta * 2.2)
			_trail(delta, 0.05)
		Items.DYNAMITE:   # hüpft und bläht sich auf, immer schneller
			_body.position.y = absf(sin(_since * 9.0)) * 0.3 * exp(-_since * 4.0)
			var burnt := clampf(_since / ItemShot.FUSE, 0.0, 1.0)
			_body.set_instance_shader_parameter("stand", burnt)
			_body.scale *= 1.0 + 0.14 * absf(sin(_since * _since * 10.0 + _since * 6.0)) + _since * 0.1
			_body.rotation.z = sin(_since * 38.0) * 0.07
			_emit_wait -= delta
			if _emit_wait <= 0.0:   # die Lunte sprüht
				_emit_wait = 0.035
				_bits.emit(_body.global_transform * ItemShapes.lunte(1.0 - 0.96 * burnt), Vector3(randf() - 0.5, 1.2, randf() - 0.5) * 3.4, 0.55, 0.35, [Color("ffe08a"), Color("ff9a3a")].pick_random())
		_:
			_body.rotation.y = _since * 2.0


func _pop() -> void:
	if explodes():
		var burnt := _since / BLAST_TIME
		_extra.visible = burnt < 1.0
		_extra.set_instance_shader_parameter("alter", minf(burnt, 1.0))
		_wave.visible = _since < WAVE_TIME
		_wave.set_instance_shader_parameter("alter", minf(_since / WAVE_TIME, 1.0))
		if _since > BLAST_TIME + 0.15:
			_go("done")
			finished.emit()
		return
	var t := _since / 0.55
	if type == Items.GLOVE:
		var camera := get_viewport().get_camera_3d()
		if camera and camera.global_position.distance_to(global_position) > 0.2:
			_extra.look_at(camera.global_position)
		_extra.scale = Vector3.ONE * maxf(spring(_since, 16.0, 8.0) * 1.3 * (1.0 - smoothstep(0.6, 1.0, t)), 0.001)
	else:
		_extra.position.y = -0.3
		_extra.scale = Vector3(1, 1.0 - minf(t, 0.95), 1) * maxf(minf(t, 1.0) * 2.4, 0.001)
	if t >= 1.0:
		_extra.visible = false
	if _since > 1.3:
		_go("done")
		finished.emit()
