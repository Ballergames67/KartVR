class_name ItemModels
extends Node3D
## Aussehen der Items und die Bewegung der geworfenen. Höchstens drei Zeichenaufrufe je Item, die Boxfaust im Flug vier.
## Ablauf: model(type) -> idle() -> throw() -> land() -> burst(). Danach meldet sich finished.

signal finished

## Modelle in der Reihenfolge der Itemnummern. Was nicht in models/items.res steckt, baut ItemShapes.
const KINDS: Array[String] = ["rakete", "homing", "regenbogen", "item_turbo", "dreifach", "item_magnet", "gps", "bowling", "dynamit", "item_blase", "item_faust", "wolke", "oel"]
## Kleinteile beim Fliegen und beim Zerplatzen
const BITS: Dictionary[int, String] = {Items.HOMING: "funke", Items.BOWLING: "platte", Items.DYNAMITE: "funke", Items.GLOVE: "stern"}

static var _whole: ArrayMesh
static var _three: ArrayMesh

var type := 0
var _state := "idle"
var _clock := 0.0
var _since := 0.0
var _body: MeshInstance3D
var _extra: MeshInstance3D
var _spring: MeshInstance3D
var _bits: Bits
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
	mesh.surface_set_material(0, Props.paint_for(mesh))
	return mesh


## Nur das Aussehen, ein Zeichenaufruf: für Halter, Roulette, Warnschild und Bildchen.
static func mesh(kind: int) -> ArrayMesh:
	match kind:
		Items.GLOVE:
			if _whole == null:
				_whole = Toon.combine([[part("item_faust"), Toon.at(0, 0, 0), null], [part("faust_vorn"), Toon.at(0, 0, 0.1), null]])
			return _whole
		Items.TRIPLE:
			if _three == null:
				var one := part("item_turbo")
				_three = Toon.combine([[one, Toon.at(0, 0.12, -0.12, Vector3.ZERO, Vector3.ONE * 0.72), null], [one, Toon.at(-0.27, -0.1, 0.12, Vector3(0, 0, 0.3), Vector3.ONE * 0.66), null],
					[one, Toon.at(0.27, -0.1, 0.12, Vector3(0, 0, -0.3), Vector3.ONE * 0.66), null]])
			return _three
	return part(KINDS[kind]) if KINDS[kind].begins_with("item_") else ItemShapes.mesh(KINDS[kind])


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
	_bits.burst(global_position, 20, 5.5, 6.0, 1.3, 1.0, [_bit_color(), _bit_color().lightened(0.3)], 0.25)
	_body.visible = false
	if _spring:
		_spring.visible = false
	if _extra == null:
		_extra = _add(part("bit_ring"), self)
	_extra.visible = true
	_extra.position = Vector3.ZERO
	_extra.rotation = Vector3.ZERO
	_extra.mesh = part("boom" if explodes() else ("pow" if type == Items.GLOVE else "bit_ring"))


func explodes() -> bool:
	return type in [Items.HOMING, Items.DYNAMITE]


func _bit_color() -> Color:
	return Color("ffb040") if explodes() else Color.WHITE


func _need_bits() -> void:
	if _bits == null:
		_bits = Bits.make("bit_" + BITS.get(type, "funke"), 26, self)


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
			_body.scale *= 1.0 + 0.14 * absf(sin(_since * _since * 10.0 + _since * 6.0)) + _since * 0.1
			_body.rotation.z = sin(_since * 38.0) * 0.07
			_emit_wait -= delta
			if _emit_wait <= 0.0:   # die Lunte sprüht
				_emit_wait = 0.05
				_bits.emit(_body.global_transform * Vector3(0.25, 0.5, 0), Vector3(randf() - 0.5, 1.5, randf() - 0.5) * 2.0, 0.5, 0.4, Color("ffd46a"))
		_:
			_body.rotation.y = _since * 2.0


func _pop() -> void:
	var t := _since / 0.55
	if explodes():
		var grown := spring(_since, 9.0, 6.0)
		_extra.scale = Vector3.ONE * maxf(grown * 2.3 * (1.0 - smoothstep(0.55, 1.0, t)), 0.001)
		_extra.rotation.y = _since * 3.0
	elif type == Items.GLOVE:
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
