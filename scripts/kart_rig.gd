class_name KartRig
extends Node3D
## Fahrzeug mit drehenden Rädern, Federung und Fahrer. Liest Tempo und Kurve selbst aus seiner Bewegung.
## steer, wind und Aktionen lassen sich auch von außen setzen (siehe DriverRig).

const WHEELS: Array[Vector3] = [Vector3(-0.68, 0.27, -0.68), Vector3(0.68, 0.27, -0.68), Vector3(-0.68, 0.27, 0.68), Vector3(0.68, 0.27, 0.68)]
const BIKE_WHEELS: Array[Vector3] = [Vector3(0, 0.37, -0.86), Vector3(0, 0.37, -0.86), Vector3(0, 0.37, 0.76), Vector3(0, 0.37, 0.76)]
const FORK := Vector3(0, 0.9, -0.5)
const TOP_SPEED := 30.0

## Spiegelflächen: Mitte, Drehung, Breite, Höhe. Die Fläche zeigt zum Fahrer.
const MIRRORS := {
	0: {mirror_left = [Vector3(-0.47, 0.80, -0.52), Vector3(0, -0.34, 0), 0.212, 0.117], mirror_right = [Vector3(0.47, 0.80, -0.52), Vector3(0, 0.34, 0), 0.212, 0.117],
		mirror_center = [Vector3(0, 1.5, -0.6), Vector3(0.16, 0, 0), 0.305, 0.07]},
	1: {mirror_left = [Vector3(-0.37, 1.2, -0.4), Vector3(0, -0.3, 0), 0.158, 0.109], mirror_right = [Vector3(0.37, 1.2, -0.4), Vector3(0, 0.3, 0), 0.158, 0.109],
		mirror_center = [Vector3(0, 1.28, -0.57), Vector3(0.1, 0, 0), 0.208, 0.048]},
}

## 0 = Räder da, 1 = eingefahren (Flugzeug, U-Boot, Jetski)
var fold := 0.0
var _folded := 0.0
## Lenkung von außen, sonst aus der Fahrt geschätzt.
var steer := NAN
var driver: DriverRig
var vehicle := 0
var _skeleton := Skeleton3D.new()
var _center: Node3D
var _hinge: BoneAttachment3D
var _last := Transform3D()
var _ready_to_measure := false
var _spin := 0.0
var _speed := 0.0
var _turning := 0.0
var _tilt := Vector2.ZERO
var _tilt_speed := Vector2.ZERO
var _time := randf() * 10.0
var _skip := 0


## own: das Fahrzeug, in dem die Kamera sitzt. Mit Spiegelflächen, ohne Lenkrad (das liefert SteeringWheel).
func setup(body: String, color: Color, kind := 0, character := -1, own := false) -> void:
	vehicle = kind
	add_child(_skeleton)
	var wheels := BIKE_WHEELS if kind == 1 else WHEELS
	var points: Array[Vector3] = [Vector3.ZERO, wheels[0], wheels[1], wheels[2], wheels[3], FORK, Vector3.ZERO, FORK if kind == 1 else Vector3(0, 0.76, -0.13)]
	for i in points.size():
		_skeleton.add_bone("b%d" % i)
		if i == 5 or i > 5 or (kind == 1 and i in [1, 2]):
			_skeleton.set_bone_parent(i, 5 if kind == 1 and i in [7] else 0)
			_skeleton.set_bone_rest(i, Transform3D(Basis(), points[i] - (FORK if kind == 1 and i == 7 else Vector3.ZERO)))
		else:
			_skeleton.set_bone_rest(i, Transform3D(Basis(), points[i]))
	_skeleton.reset_bone_poses()
	var near := _skin(Props.tinted(Props.single(body if own else body + "_mid"), color))
	if own:
		_skeleton.set_bone_pose_scale(7, Vector3.ONE * 0.001)
		_add_mirrors(color)
	else:
		near.visibility_range_end = DriverRig.NEAR
		_skin(Props.tinted(Props.single(body + "_lod"), color)).visibility_range_begin = DriverRig.NEAR
	if character >= 0:
		driver = Characters.driver(character, color, kind)
		add_child(driver)


func _skin(mesh: ArrayMesh) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-1.1, -0.2, -1.6), Vector3(2.2, 2.2, 3.2))
	_skeleton.add_child(node)
	node.skeleton = NodePath("..")
	return node


## Flächen heißen mirror_left, mirror_right und mirror_center. Material: Mirror.glass().
func _add_mirrors(color: Color) -> void:
	_center = Node3D.new()
	_center.name = "CenterMirror"
	# Die Spiegel sitzen an der Karosserie, beim Motorrad am Lenker.
	_hinge = BoneAttachment3D.new()
	_skeleton.add_child(_hinge)
	_hinge.bone_idx = 5 if vehicle == 1 else 0
	var holder: Node3D = _hinge
	var shift := -FORK if vehicle == 1 else Vector3.ZERO
	holder.add_child(_center)
	_center.position = shift
	var housing := "mirror_center_bike" if vehicle == 1 else "mirror_center"
	Toon.instance(Props.tinted(Props.single(housing), color), _center)
	for part: String in MIRRORS[vehicle]:
		var spec: Array = MIRRORS[vehicle][part]
		var surface := MeshInstance3D.new()
		surface.name = part
		surface.mesh = Mirror.surface(spec[2], spec[3], 0.0 if vehicle == 1 and part != "mirror_center" else spec[3] * 0.26)
		surface.material_override = Mirror.glass(part)
		surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var place := Transform3D(Basis.from_euler(spec[1]), spec[0]) * Transform3D(Basis(), Vector3(0, 0, 0.024))
		if part == "mirror_center":
			_center.add_child(surface)
			surface.transform = place
		else:
			holder.add_child(surface)
			surface.transform = Transform3D(Basis(), shift) * place


## Rückspiegel in der Mitte an- oder abbauen.
func show_center_mirror(on: bool) -> void:
	if _center:
		_center.visible = on


func _process(delta: float) -> void:
	if delta <= 0.0:
		return
	var here := global_transform
	if not _ready_to_measure:
		_last = here
		_ready_to_measure = true
	var camera := get_viewport().get_camera_3d()
	_skip = (_skip + 1) % (3 if camera and camera.global_position.distance_to(here.origin) > DriverRig.FAR else 1)
	if _skip != 0:
		return
	var move := here.basis.inverse() * (here.origin - _last.origin)
	var turned := wrapf(here.basis.get_euler().y - _last.basis.get_euler().y, -PI, PI)
	_last = here
	if move.length() > 6.0: # versetzt worden
		return
	var speed := -move.z / delta
	var push := clampf((speed - _speed) / delta, -40.0, 40.0)
	_speed = lerpf(_speed, speed, minf(delta * 12.0, 1.0))
	var guess := clampf(-turned / delta / 1.1, -1.0, 1.0)
	_turning = lerpf(_turning, steer if not is_nan(steer) else guess, minf(delta * 8.0, 1.0))
	_time += delta * (1.0 + absf(_speed) * 0.1)
	var fast := clampf(absf(_speed) / TOP_SPEED, 0.0, 1.0)
	# Karosserie federt: Nicken beim Gasgeben und Bremsen, Neigen in der Kurve
	var goal := Vector2(clampf(push * 0.0022, -0.06, 0.06), _turning * fast * (0.10 if vehicle == 0 else 0.0))
	_tilt_speed += ((goal - _tilt) * 140.0 - _tilt_speed * 11.0) * minf(delta, 0.03)
	_tilt += _tilt_speed * minf(delta, 0.03)
	var bounce := sin(_time * 21.0) * 0.004 * fast + sin(_time * 7.3) * 0.004 * fast
	var body := Transform3D(Basis.from_euler(Vector3(_tilt.x, 0, _tilt.y)), Vector3(0, bounce, 0))
	_skeleton.set_bone_pose_position(0, body.origin)
	_skeleton.set_bone_pose_rotation(0, body.basis.get_rotation_quaternion())
	if driver:
		driver.transform = body
		driver.steer(_turning)
		driver.wind(fast)
	if fold != _folded:
		_folded = fold
		for i in range(1, 5):
			_skeleton.set_bone_pose_scale(i, Vector3.ONE * maxf(1.0 - fold, 0.001))
	_spin = wrapf(_spin - _speed * delta / (0.37 if vehicle == 1 else 0.27), -TAU, TAU)
	var roll := Basis(Vector3.RIGHT, _spin)
	var steered := Basis(Vector3.UP, -_turning * (0.45 if vehicle == 0 else 0.4))
	for i in range(1, 5):
		var front := i <= 2
		_skeleton.set_bone_pose_rotation(i, ((steered if front else Basis()) * roll).get_rotation_quaternion())
	if vehicle == 1: # Vorderrad schwenkt mit der Gabel
		_skeleton.set_bone_pose_rotation(5, steered.get_rotation_quaternion())
		_skeleton.set_bone_pose_position(1, FORK + steered * (BIKE_WHEELS[0] - FORK))
	else:
		_skeleton.set_bone_pose_rotation(7, (Basis(Vector3.RIGHT, -1.0) * Basis(Vector3.BACK, -_turning * 1.5) * Basis(Vector3.RIGHT, 1.0)).get_rotation_quaternion())
	_skeleton.set_bone_pose_position(6, Vector3(0, sin(_time * 34.0) * 0.006, 0))
