class_name DriverRig
extends Node3D
## Ein Fahrer mit Skelett. Bewegt sich von selbst: lenkt mit, federt, blinzelt, Ohren und Schweif schwingen nach.
## Von außen: steer(), look(), throw_item(), hit(), cheer(), sad(), win(), oder track() für echte VR-Spieler.

enum Bone { HIPS, CHEST, HEAD, LIDS, MOUTH, EAR_L, EAR_R, ARM_L, FORE_L, HAND_L, ARM_R, FORE_R, HAND_R, LEG_L, SHIN_L, LEG_R, SHIN_R, TAIL }

const PARENT: Array[int] = [-1, 0, 1, 2, 2, 2, 2, 1, 7, 8, 1, 10, 11, 0, 13, 0, 15, 0]
const ARM := 0.29
const LOWER := 0.285
const SLOPE := 0.70710678
const NEAR := 16.0
const FAR := 55.0

## Haltung je Fahrzeug: Hüfte, Neigung der Brust, Kopf, Oberschenkel, Unterschenkel, Spreizung, Beinmaß.
const SEATS := {
	0: {hips = Vector3(0, 0.47, 0.40), lean = 0.14, head = -0.12, thigh = 1.42, shin = -0.55, spread = 0.06, legs = 1.0},
	1: {hips = Vector3(0, 0.83, 0.34), lean = -0.30, head = 0.22, thigh = 0.95, shin = -1.15, spread = 0.42, legs = 1.25},
	-1: {hips = Vector3(0, 0.50, 0), lean = 0.0, head = 0.0, thigh = 0.0, shin = 0.0, spread = 0.04, legs = 1.0},
}

static var _points: Array[Vector3] = []

var vehicle := 0
var _skeleton := Skeleton3D.new()
var _seat: Dictionary
var _time := randf() * 20.0
var _steer := 0.0
var _steer_goal := 0.0
var _look := 0.0
var _look_goal := 0.0
var _blink := 1.0
var _action := ""
var _clock := 0.0
var _length := 1.0
var _backward := false
var _kind := 0
var _ears := Vector2.ZERO
var _ear_speed := Vector2.ZERO
var _wind := 0.0
var _tracked: Array[Transform3D] = []
var _skip := 0
var _jaw := 0.4


## Köpfe sind in der Vorlage kleiner und höher gebaut, siehe finish() in characters.py.
static func _big(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y - 1.15, z) * 1.17 + Vector3(0, 1.005, 0)


static func rest_points() -> Array[Vector3]:
	if _points.is_empty():
		_points.assign([Vector3(0, 0.5, 0), Vector3(0, 0.62, 0), Vector3(0, 0.95, 0), _big(0, 1.345, -0.08), _big(0, 1.20, -0.02),
			_big(-0.16, 1.47, 0.03), _big(0.16, 1.47, 0.03)])
		for s: float in [-1.0, 1.0]:
			var shoulder := Vector3(s * 0.195, 0.80, 0)
			var way := Vector3(s * SLOPE, -SLOPE, 0)
			_points.append_array([shoulder, shoulder + way * ARM, shoulder + way * (ARM + LOWER)])
		_points.append_array([Vector3(-0.1, 0.5, 0), Vector3(-0.12, 0.29, 0), Vector3(0.1, 0.5, 0), Vector3(0.12, 0.29, 0), Vector3(0, 0.52, 0.16)])
	return _points


func setup(index: int, color: Color, seat := 0, big := false) -> void:
	vehicle = seat
	_seat = SEATS[seat]
	_jaw = Characters.ALL[posmod(index, Characters.ALL.size())].jaw
	for child in _skeleton.get_children():
		child.free()
	if _skeleton.get_parent() == null:
		add_child(_skeleton)
		var points := rest_points()
		for i in PARENT.size():
			_skeleton.add_bone(Bone.keys()[i])
			if PARENT[i] >= 0:
				_skeleton.set_bone_parent(i, PARENT[i])
			_skeleton.set_bone_rest(i, Transform3D(Basis(), points[i] - (points[PARENT[i]] if PARENT[i] >= 0 else Vector3.ZERO)))
		_skeleton.reset_bone_poses()
	var near := _skin(Characters.mesh(index, color, "" if big else "_mid"))
	if not big:
		near.visibility_range_end = NEAR
		_skin(Characters.mesh(index, color, "_lod")).visibility_range_begin = NEAR
	_pose(0.0)


func _skin(mesh: ArrayMesh) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-0.9, -0.1, -0.9), Vector3(1.8, 2.5, 1.8))
	_skeleton.add_child(node)
	node.skeleton = NodePath("..")
	return node


# --- Anweisungen von außen ---

## Lenkeinschlag -1 (links) bis 1 (rechts).
func steer(amount: float) -> void:
	_steer_goal = clampf(amount, -1.0, 1.0)


## Blick zur Seite, -1 links bis 1 rechts.
func look(amount: float) -> void:
	_look_goal = clampf(amount, -1.0, 1.0)


## Fahrtwind für Ohren und Schweif, 0 bis 1.
func wind(amount: float) -> void:
	_wind = amount


func throw_item(back := false) -> void:
	_backward = back
	_play("throw", 0.75)


## Getroffen. type ist die Item-Nummer, seconds die Dauer.
func hit(type := 0, seconds := 1.4) -> void:
	_kind = type
	_play("hit", seconds)


func cheer() -> void:
	_play("cheer", 1.6)


func sad() -> void:
	_play("sad", 2.4)


## Jubelt, bis calm() kommt.
func win() -> void:
	_play("win", INF)


## Winkt einmal, zum Beispiel in der Charakterauswahl.
func wave() -> void:
	_play("wave", 1.8)


func calm() -> void:
	_action = ""


## Echter VR-Spieler: Kopf und Hände folgen diesen Lagen im Raum des Fahrzeugs.
func track(head: Transform3D, left: Transform3D, right: Transform3D) -> void:
	_tracked = [head, left, right]


func _play(what: String, seconds: float) -> void:
	_action = what
	_clock = 0.0
	_length = seconds


# --- Bewegung ---

func _process(delta: float) -> void:
	# Weit weg reicht ein Bruchteil der Bilder.
	var camera := get_viewport().get_camera_3d()
	if camera and vehicle >= 0:
		var away := camera.global_position.distance_to(global_position)
		_skip = (_skip + 1) % (1 if away < NEAR else 3 if away < FAR else 12)
		if _skip != 0:
			_time += delta
			_clock += delta
			return
	_pose(delta)


func _pose(delta: float) -> void:
	_time += delta
	_clock += delta
	if _action != "" and _clock > _length:
		_action = ""
	_steer = lerpf(_steer, _steer_goal, 1.0 - exp(-9.0 * delta))
	_look = lerpf(_look, _look_goal, 1.0 - exp(-7.0 * delta))
	var standing := vehicle < 0
	var hips := Transform3D(Basis(), _seat.hips)
	var chest_turn := Vector3(_seat.lean, 0, 0)
	var head_turn := Vector3(_seat.head, 0, 0)
	var mouth := 0.0
	var lids := 0.0
	var ear_push := Vector2(_wind * 0.45, -_steer * 0.25)
	var grips := _grips()
	var left: Transform3D = grips[0]
	var right: Transform3D = grips[1]
	if standing:
		var breath := sin(_time * 2.2)
		hips.origin += Vector3(sin(_time * 1.1) * 0.012, breath * 0.004, 0)
		chest_turn += Vector3(breath * 0.02, sin(_time * 0.7) * 0.06, sin(_time * 1.1) * 0.03)
		head_turn += Vector3(sin(_time * 1.3) * 0.03, sin(_time * 0.7 + 0.6) * 0.18 - _look * 0.7, -sin(_time * 1.1) * 0.05)
	else:
		hips.origin.y += sin(_time * 23.0) * 0.004 * _wind
		chest_turn += Vector3(-0.05 * absf(_steer), -_steer * 0.12, -_steer * 0.20)
		head_turn += Vector3(sin(_time * 1.7) * 0.02, -_steer * 0.38 - _look * 0.9, _steer * 0.05)
	# Blinzeln
	_blink -= delta
	if _blink < 0.0:
		_blink = randf_range(1.6, 4.5)
	if _blink < 0.13:
		lids = sin(_blink / 0.13 * PI)

	var part := _clock / _length
	match _action:
		"throw":
			var wind_up := smoothstep(0.0, 0.28, part) * (1.0 - smoothstep(0.30, 0.46, part))
			var swing := smoothstep(0.30, 0.46, part) * (1.0 - smoothstep(0.62, 1.0, part))
			var back := Vector3(0.42, 0.62, 0.26)
			var front := Vector3(0.16, 0.5, -0.62)
			if _backward:
				back = Vector3(0.2, 0.55, -0.55)
				front = Vector3(0.5, 0.66, 0.42)
				head_turn.y -= 1.0 * maxf(wind_up, swing)
			var base: Vector3 = _seat.hips
			right = right.interpolate_with(_hand(1.0, base + back, Vector3(0, 0.9, 0.4), Vector3(-1, 0, 0)), wind_up)
			right = right.interpolate_with(_hand(1.0, base + front, (front - back).normalized(), Vector3(-1, 0.2, 0)), swing)
			chest_turn.y += (-0.35 * wind_up + 0.4 * swing) * (-1.0 if _backward else 1.0)
			chest_turn.x += 0.08 * wind_up - 0.14 * swing
			mouth = 0.8 * swing
			lids = maxf(lids, 0.25 * wind_up)
		"hit":
			var fade := 1.0 - smoothstep(0.75, 1.0, part)
			if _kind == Items.FROST: # eingefroren: starr und bibbernd
				var shiver := sin(_time * 70.0) * 0.02 * fade
				chest_turn.z += shiver
				head_turn += Vector3(0.12, 0, -shiver * 2.0)
				mouth = 0.35 * fade
				ear_push = Vector2.ZERO
			else:
				var flail := sin(_time * 19.0)
				var up: Vector3 = _seat.hips + Vector3(0, 0.62, -0.12)
				left = left.interpolate_with(_hand(-1.0, up + Vector3(-0.42, 0.1 * flail, 0), Vector3(-0.4, 1, 0), Vector3(0, 0, -1)), fade)
				right = right.interpolate_with(_hand(1.0, up + Vector3(0.42, -0.1 * flail, 0), Vector3(0.4, 1, 0), Vector3(0, 0, -1)), fade)
				chest_turn += Vector3(0.12, sin(_time * 11.0) * 0.25, sin(_time * 13.0) * 0.16) * fade
				head_turn += Vector3(-0.15, sin(_time * 14.0) * 0.4, sin(_time * 9.0) * 0.25) * fade
				mouth = fade
				hips.origin.y += absf(sin(_clock * 9.0)) * 0.05 * fade
		"cheer":
			var on := smoothstep(0.0, 0.12, part) * (1.0 - smoothstep(0.8, 1.0, part))
			var pump := absf(sin(_clock * 9.0))
			var fist: Vector3 = _seat.hips + Vector3(0.34, 0.72 + pump * 0.16, -0.08)
			right = right.interpolate_with(_hand(1.0, fist, Vector3(0.1, 1, 0), Vector3(-1, 0, 0)), on)
			hips.origin.y += pump * 0.035 * on
			head_turn += Vector3(0.12, 0, sin(_clock * 9.0) * 0.1) * on
			mouth = on
		"win":
			var pump := absf(sin(_clock * 6.5))
			var up: Vector3 = _seat.hips + Vector3(0, 0.74 + pump * 0.14, -0.06)
			left = left.interpolate_with(_hand(-1.0, up + Vector3(-0.36, 0, 0), Vector3(-0.15, 1, 0), Vector3(1, 0, 0)), minf(_clock * 5.0, 1.0))
			right = right.interpolate_with(_hand(1.0, up + Vector3(0.36, 0, 0), Vector3(0.15, 1, 0), Vector3(-1, 0, 0)), minf(_clock * 5.0, 1.0))
			hips.origin.y += pump * (0.13 if standing else 0.04)
			chest_turn.z += sin(_clock * 6.5) * 0.1
			head_turn += Vector3(0.14, sin(_clock * 3.2) * 0.25, 0)
			mouth = 1.0
			ear_push.x -= (pump - 0.5) * 0.6
		"wave":
			var on := smoothstep(0.0, 0.15, part) * (1.0 - smoothstep(0.82, 1.0, part))
			var goal: Vector3 = _seat.hips + Vector3(0.44 + sin(_clock * 12.0) * 0.09, 0.62, -0.12)
			right = right.interpolate_with(_hand(1.0, goal, Vector3(sin(_clock * 12.0) * 0.5, 1, 0), Vector3(-1, 0, 0)), on)
			head_turn.z += 0.14 * on
			mouth = on * 0.8
		"sad":
			var on := smoothstep(0.0, 0.2, part) * (1.0 - smoothstep(0.85, 1.0, part))
			head_turn += Vector3(-0.42, sin(_clock * 4.0) * 0.22, 0) * on
			chest_turn.x -= 0.14 * on
			lids = maxf(lids, 0.45 * on)
			ear_push.x += 0.5 * on

	# Echte Spieler: Kopf und Hände aus der Brille
	if not _tracked.is_empty():
		var seen := _tracked[0]
		var turn := seen.basis.get_euler()
		head_turn = Vector3(turn.x - chest_turn.x, turn.y, turn.z)
		var neck := seen.origin - Vector3(0, 0.28, -0.12)
		chest_turn = Vector3(clampf((neck.z - hips.origin.z) * 1.6, -0.7, 0.5), turn.y * 0.25, clampf(-(neck.x - hips.origin.x) * 1.6, -0.5, 0.5))
		head_turn.x = turn.x - chest_turn.x
		left = _tracked[1]
		right = _tracked[2]

	var points := rest_points()
	_skeleton.set_bone_pose_position(Bone.HIPS, hips.origin)
	var chest := hips * Transform3D(Basis.from_euler(chest_turn), points[1] - points[0])
	_turn(Bone.CHEST, chest_turn)
	_turn(Bone.HEAD, head_turn)
	_skeleton.set_bone_pose_scale(Bone.LIDS, Vector3.ONE * maxf(lids, 0.001) if lids < 0.95 else Vector3.ONE)
	_turn(Bone.MOUTH, Vector3(-mouth * _jaw, 0, 0))
	_arm(Bone.ARM_L, -1.0, chest, left)
	_arm(Bone.ARM_R, 1.0, chest, right)
	for s: float in [-1.0, 1.0]:
		var leg: int = Bone.LEG_L if s < 0 else Bone.LEG_R
		_turn(leg, Vector3(_seat.thigh, 0, s * _seat.spread))
		_turn(leg + 1, Vector3(_seat.shin, 0, -s * _seat.spread * 0.8))
		_skeleton.set_bone_pose_scale(leg, Vector3.ONE * _seat.legs)
	# Ohren und Schweif schwingen nach
	ear_push += Vector2(sin(_time * 17.0) * 0.05 * _wind, sin(_time * 13.0) * 0.04 * _wind)
	_ear_speed += ((ear_push - _ears) * 160.0 - _ear_speed * 9.0) * minf(delta, 0.03)
	_ears += _ear_speed * minf(delta, 0.03)
	var twitch := maxf(0.0, sin(_time * 0.9) - 0.96) * 6.0 * sin(_time * 30.0)
	_turn(Bone.EAR_L, Vector3(_ears.x, 0, _ears.y + twitch * 0.3))
	_turn(Bone.EAR_R, Vector3(_ears.x, 0, _ears.y))
	_turn(Bone.TAIL, Vector3(-0.1 + _wind * 0.1 + sin(_time * 1.9) * 0.05, sin(_time * (2.4 if _action == "" else 8.0)) * 0.28, 0))


func _turn(bone: int, angles: Vector3) -> void:
	_skeleton.set_bone_pose_rotation(bone, Quaternion.from_euler(angles))


## Wo die Hände ohne Aktion liegen: am Lenkrad, am Lenker oder locker an der Seite.
func _grips() -> Array[Transform3D]:
	var result: Array[Transform3D] = []
	for s: float in [-1.0, 1.0]:
		match vehicle:
			0:
				var rim := Transform3D(Basis(Vector3.RIGHT, -1.0), Vector3(0, 0.76, -0.13)) * Transform3D(Basis(Vector3.BACK, -_steer * 1.5), Vector3.ZERO)
				result.append(_hand(s, rim * Vector3(s * 0.175, 0.03, 0.03), Vector3(-s * 0.25, -0.1, -1), rim.basis * Vector3(-s * 0.4, 1, 0)))
			1:
				var bar := Transform3D(Basis(Vector3.UP, -_steer * 0.4), Vector3(0, 0.9, -0.48))
				result.append(_hand(s, bar * Vector3(s * 0.29, 0.03, 0.155), bar.basis * Vector3(-s * 0.15, -0.25, -1), Vector3(-s, 0.35, 0)))
			_:
				result.append(_hand(s, _seat.hips + Vector3(s * 0.34 + sin(_time * 1.1) * 0.01, 0.0 + sin(_time * 2.2) * 0.008, -0.05), Vector3(s * 0.25, -1, -0.15), Vector3(-s * 0.2, 0, -1)))
	return result


## Lage einer Hand: Handgelenk, Richtung der Finger, Richtung des Daumens.
func _hand(side: float, wrist: Vector3, fingers: Vector3, thumb: Vector3) -> Transform3D:
	var a := fingers.normalized()
	var b := (thumb - a * thumb.dot(a)).normalized()
	var rest_a := Vector3(side * SLOPE, -SLOPE, 0)
	var rest_b := Vector3(0, 0, -1)
	return Transform3D(Basis(a, b, a.cross(b)) * Basis(rest_a, rest_b, rest_a.cross(rest_b)).transposed(), wrist)


## Zwei Knochen bis zum Handgelenk, Ellbogen nach außen unten.
func _arm(bone: int, side: float, chest: Transform3D, hand: Transform3D) -> void:
	var points := rest_points()
	var shoulder := chest * (points[bone] - points[1])
	var way := hand.origin - shoulder
	var reach := clampf(way.length(), 0.08, ARM + LOWER - 0.004)
	var ahead := way.normalized()
	var bend := acos(clampf((ARM * ARM + reach * reach - LOWER * LOWER) / (2.0 * ARM * reach), -1.0, 1.0))
	var pole := Vector3(side * 0.8, -1.0, 0.35)
	pole = (pole - ahead * pole.dot(ahead)).normalized()
	var upper := ahead * cos(bend) + pole * sin(bend)
	var lower := (shoulder + ahead * reach - shoulder - upper * ARM).normalized()
	var rest := Vector3(side * SLOPE, -SLOPE, 0)
	var upper_basis := Basis(_between(rest, upper))
	var lower_basis := Basis(_between(rest, lower))
	_skeleton.set_bone_pose_rotation(bone, (chest.basis.inverse() * upper_basis).get_rotation_quaternion())
	_skeleton.set_bone_pose_rotation(bone + 1, (upper_basis.inverse() * lower_basis).get_rotation_quaternion())
	_skeleton.set_bone_pose_rotation(bone + 2, (lower_basis.inverse() * hand.basis).get_rotation_quaternion())


func _between(from: Vector3, to: Vector3) -> Quaternion:
	return Quaternion(from, to) if from.dot(to) > -0.999 else Quaternion(Vector3.BACK, PI)
