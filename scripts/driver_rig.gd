class_name DriverRig
extends Node3D
## Ein Fahrer mit Skelett. Bewegt sich von selbst: lenkt mit, federt, blinzelt, Ohren und Schweif schwingen nach.
## Im Stand vertreibt er sich die Zeit, jede Figur auf ihre Art. Zwischen zwei Aktionen blendet die Haltung weich über.
## Von außen: steer(), drift(), push(), land(), look(), throw_item(), hit(), cheer(), grumble(), sad(), win(), oder track() für echte VR-Spieler.

enum Bone { HIPS, CHEST, HEAD, LIDS, MOUTH, EAR_L, EAR_R, ARM_L, FORE_L, HAND_L, ARM_R, FORE_R, HAND_R, LEG_L, SHIN_L, LEG_R, SHIN_R, TAIL }

const PARENT: Array[int] = [-1, 0, 1, 2, 2, 2, 2, 1, 7, 8, 1, 10, 11, 0, 13, 0, 15, 0]
const ARM := 0.29
const LOWER := 0.285
const SLOPE := 0.70710678
const NEAR := 16.0
const FAR := 55.0
## So lange blendet die Haltung von einer Aktion in die nächste.
const BLEND := 0.28
## Zeitvertreib im Stand, im Fahrzeug und zu Fuß. Bricht ab, sobald es losgeht.
const PASTIMES := {
	0: ["around", "salute", "beat", "stretch", "wave", "beat", "around"],
	1: ["around", "salute", "stretch", "around", "wave", "beat"],
	-1: ["around", "dance", "salute", "stretch", "hop", "wave", "dance"],
}

## Hörner, Antennen und Ohren unter dem Kopfhörer hängen auch an den Ohren, sind aber steif.
const STIFF := {drache = 0.03, stier = 0.05, trixi = 0.03, affe = 0.3, roboter = 0.4, kosmo = 0.4}

## Haltung je Fahrzeug: Hüfte, Neigung der Brust, Kopf, Oberschenkel, Unterschenkel, Spreizung, Beinmaß.
const SEATS := {
	0: {hips = Vector3(0, 0.47, 0.40), lean = 0.14, head = -0.12, thigh = 1.42, shin = -0.55, spread = 0.06, legs = 1.0},
	1: {hips = Vector3(0, 0.83, 0.34), lean = -0.30, head = 0.22, thigh = 0.95, shin = -1.15, spread = 0.42, legs = 1.25},
	-1: {hips = Vector3(0, 0.50, 0), lean = 0.0, head = 0.0, thigh = 0.0, shin = 0.0, spread = 0.04, legs = 1.0},
}

static var _points: Array[Vector3] = []
static var _calm: ShaderMaterial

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
var _waited := 0.0
var _jaw := 0.4
## Eigenheit der Figur: 0 gemütlich bis 1 zappelig
var _temper := 0.5
var _index := 0
var _floppy := 1.0
var _next_pastime := 3.0
var _pastimes := 0
## Drift, Druck in den Sitz (Schub) oder in die Gurte (Bremsen), Stauchen nach der Landung
var _slide := 0.0
var _slide_goal := 0.0
var _press := 0.0
var _press_goal := 0.0
var _bob := 0.0
var _bob_speed := 0.0
var _tail := Vector2.ZERO
var _tail_speed := Vector2.ZERO
var _wag := 0.0
## Letzte Haltung und ihr Abstand zur neuen: linke Hand, rechte Hand / Hüfte, Brust, Kopf, (Mund, 0, 0)
var _switched := false
var _blend := 0.0
var _hands: Array[Transform3D] = [Transform3D(), Transform3D()]
var _hands_off: Array[Transform3D] = [Transform3D(), Transform3D()]
var _posture: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var _posture_off: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]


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
	_index = posmod(index, Characters.ALL.size())
	_jaw = Characters.ALL[_index].jaw
	_temper = fmod(_index * 0.618, 1.0)
	_floppy = STIFF.get(Characters.ALL[_index].id, 1.0)
	_next_pastime = randf_range(2.0, 5.0)
	_pastimes = _index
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
	if is_small(self):
		calm_surface(_skeleton)
	_pose(0.0)


## Steht verkleinert auf der Bühne im Menü.
static func is_small(node: Node3D) -> bool:
	return node.is_inside_tree() and node.global_basis.get_scale().y < 0.6


## Die Oberflächen rechnen in Metern: an einer kleinen Figur wäre das Gewebe riesig. Dort nur schwach zeigen.
static func calm_surface(skeleton: Skeleton3D) -> void:
	if _calm == null:
		_calm = Toon.paint().duplicate()
		_calm.set_shader_parameter("detail_strength", 0.3)
	for node in skeleton.get_children():
		if node is MeshInstance3D:
			node.material_override = _calm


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


## Driften, -1 in einer Linkskurve bis 1 in einer Rechtskurve: hineinlehnen, Außenarm gestreckt, Blick in die Kurve.
func drift(amount: float) -> void:
	_slide_goal = clampf(amount, -1.0, 1.0)


## 1 = der Schub drückt in den Sitz, -1 = eine Vollbremsung wirft in die Gurte.
func push(amount: float) -> void:
	_press_goal = clampf(amount, -1.0, 1.0)


## Aufkommen nach einem Sprung, strength 0 bis 1.
func land(strength: float) -> void:
	_bob_speed -= clampf(strength, 0.0, 1.0) * 1.9


## Echter Spieler, dessen Kopf und Hände von der Brille kommen?
func is_tracked() -> bool:
	return not _tracked.is_empty()


## Beschäftigt mit einer Aktion, die man nicht unterbrechen sollte?
func is_busy() -> bool:
	return _action != "" and not _action in PASTIMES[vehicle]


## quick: Das Item ist schon unterwegs, der Arm schwingt sofort nach vorn.
func throw_item(back := false, quick := false) -> void:
	_backward = back
	_play("throw", 0.75)
	if quick:
		_clock = 0.27 * _length


## Getroffen. type ist die Item-Nummer, seconds die Dauer.
func hit(type := 0, seconds := 1.4) -> void:
	_kind = type
	_play("hit", seconds)


func cheer() -> void:
	_play("cheer", 1.6)


func sad() -> void:
	_play("sad", 2.4)


## Schimpft und schüttelt die Faust, zum Beispiel beim Überholtwerden.
func grumble() -> void:
	_play("grumble", 1.5)


## Jubelt, bis calm() kommt oder die Zeit um ist.
func win(seconds := INF) -> void:
	_play("win", seconds)


## Winkt einmal, zum Beispiel in der Charakterauswahl.
func wave() -> void:
	_play("wave", 1.8)


func calm() -> void:
	_action = ""
	_switched = true


## Echter VR-Spieler: Kopf und Hände folgen diesen Lagen im Raum des Fahrzeugs.
func track(head: Transform3D, left: Transform3D, right: Transform3D) -> void:
	_tracked = [head, left, right]


func _play(what: String, seconds: float) -> void:
	_action = what
	_clock = 0.0
	_length = seconds
	_switched = true
	_next_pastime = randf_range(2.5, 6.0) * (1.4 - _temper * 0.7)


# --- Bewegung ---

func _process(delta: float) -> void:
	# Weit weg reicht ein Bruchteil der Bilder.
	var camera := get_viewport().get_camera_3d()
	if camera and vehicle >= 0:
		var away := camera.global_position.distance_to(global_position)
		_skip = (_skip + 1) % (1 if away < NEAR else 3 if away < FAR else 12)
		_waited += delta
		if _skip != 0:
			return
		delta = _waited
		_waited = 0.0
	_pose(delta)


func _pose(delta: float) -> void:
	_time += delta
	_clock += delta
	if _action != "" and _clock > _length:
		calm()
	var tracked := not _tracked.is_empty()
	if not tracked:
		_pass_time(delta)
	_steer = lerpf(_steer, _steer_goal, 1.0 - exp(-9.0 * delta))
	_look = lerpf(_look, _look_goal, 1.0 - exp(-7.0 * delta))
	_slide = lerpf(_slide, _slide_goal, 1.0 - exp(-6.0 * delta))
	_press = lerpf(_press, _press_goal, 1.0 - exp((-10.0 if absf(_press_goal) > absf(_press) else -4.0) * delta))
	var step := minf(delta, 0.03)
	_bob_speed += (-_bob * 260.0 - _bob_speed * 15.0) * step
	_bob = clampf(_bob + _bob_speed * step, -0.085, 0.05)
	var standing := vehicle < 0
	var hips := Transform3D(Basis(), _seat.hips)
	var chest_turn := Vector3(_seat.lean, 0, 0)
	var head_turn := Vector3(_seat.head, 0, 0)
	var mouth := 0.0
	var lids := 0.0
	var ear_push := Vector2(_wind * 0.45 + maxf(_press, 0.0) * 0.42 + _bob * 7.0, -_steer * 0.25 - _slide * 0.3)
	var grips := _grips()
	var left: Transform3D = grips[0]
	var right: Transform3D = grips[1]
	if standing:
		var pace := 0.8 + _temper * 0.5
		var breath := sin(_time * 2.2 * pace)
		hips.origin += Vector3(sin(_time * 1.1 * pace) * (0.010 + _temper * 0.012), breath * 0.004, 0)
		chest_turn += Vector3(breath * 0.02, sin(_time * 0.7 * pace) * 0.06, sin(_time * 1.1 * pace) * 0.03)
		head_turn += Vector3(sin(_time * 1.3) * 0.03, sin(_time * 0.7 * pace + 0.6) * 0.18 - _look * 0.7, -sin(_time * 1.1 * pace) * 0.05)
	else:
		# Im Drift zählt die Kurve, nicht das Gegenlenken.
		var curve := lerpf(_steer, _slide, absf(_slide))
		var calm_ := 1.0 - clampf(_wind * 3.0, 0.0, 1.0)
		var breath := sin(_time * (1.8 + _temper)) * calm_
		hips.origin.y += sin(_time * 23.0) * 0.004 * _wind
		if not tracked:
			hips.origin += Vector3(_slide * 0.05, _bob * 0.8, _press * 0.022)
		chest_turn += Vector3(-0.05 * absf(curve) + _press * (0.13 if _press > 0.0 else 0.24) + _bob * 2.6 + breath * 0.015, -curve * 0.12 - _slide * 0.1, -curve * 0.20 - _slide * 0.20)
		head_turn += Vector3(sin(_time * 1.7) * 0.02 - minf(_press, 0.0) * 0.12 + maxf(_press, 0.0) * 0.05 - _bob * 1.6, -curve * 0.38 - _slide * 0.3 - _look * 0.9 + sin(_time * 0.8) * 0.08 * calm_,
				curve * 0.05 + _slide * 0.22)
		if not tracked:
			mouth = clampf(_press * 0.7 - 0.25, 0.0, 0.45)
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
		"grumble":
			var on := smoothstep(0.0, 0.12, part) * (1.0 - smoothstep(0.8, 1.0, part))
			var shake := sin(_clock * 21.0)
			right = right.interpolate_with(_hand(1.0, _seat.hips + Vector3(0.3, 0.60 + shake * 0.045, -0.30), Vector3(-0.2, 1, -0.25 + shake * 0.2), Vector3(-1, 0, 0)), on)
			head_turn += Vector3(-0.08, sin(_clock * 13.0) * 0.16, 0.06) * on
			chest_turn.x -= 0.10 * on
			mouth = (0.35 + 0.35 * absf(sin(_clock * 11.0))) * on
			ear_push.x += 0.35 * on
		"around":
			var on := smoothstep(0.0, 0.15, part) * (1.0 - smoothstep(0.85, 1.0, part))
			var way := sin(part * TAU) * (1.0 if _pastimes % 2 == 0 else -1.0)
			head_turn += Vector3(0.05 * absf(way), -way * 0.85, -way * 0.08) * on
			chest_turn.y -= way * 0.22 * on
			ear_push.y += way * 0.2 * on
		"salute":
			var on := smoothstep(0.0, 0.22, part) * (1.0 - smoothstep(0.62, 0.95, part))
			right = right.interpolate_with(_hand(1.0, _seat.hips + Vector3(0.41, 0.66, -0.20), Vector3(-0.55, 0.8, 0.05), Vector3(0, -0.2, 1)), on)
			chest_turn += Vector3(0.05, -0.05, 0) * on
			head_turn += Vector3(0.10, 0.12, -0.05) * on
			mouth = 0.25 * on
		"stretch":
			var on := smoothstep(0.0, 0.3, part) * (1.0 - smoothstep(0.7, 1.0, part))
			var quiver := sin(_time * 31.0) * 0.006 * on
			var up: Vector3 = _seat.hips + Vector3(0, 0.80 + quiver, 0.02)
			left = left.interpolate_with(_hand(-1.0, up + Vector3(-0.42, 0, 0), Vector3(-0.35, 1, 0.1), Vector3(1, 0, -0.4)), on)
			right = right.interpolate_with(_hand(1.0, up + Vector3(0.42, 0, 0), Vector3(0.35, 1, 0.1), Vector3(-1, 0, -0.4)), on)
			chest_turn.x += 0.13 * on
			head_turn += Vector3(0.20, 0, 0.08) * on
			hips.origin.y += 0.02 * on
			mouth = smoothstep(0.15, 0.45, part) * (1.0 - smoothstep(0.55, 0.75, part))
			lids = maxf(lids, mouth)
			ear_push.x += 0.4 * on
		"beat": # Kopfnicken zur Musik, die Finger trommeln am Lenker
			var on := smoothstep(0.0, 0.15, part) * (1.0 - smoothstep(0.85, 1.0, part))
			var beat := absf(sin(_clock * (5.5 + _temper * 2.0)))
			var other := absf(sin(_clock * (5.5 + _temper * 2.0) + PI / 2.0))
			head_turn += Vector3(-0.16 * beat, 0, sin(_clock * (5.5 + _temper * 2.0)) * 0.07) * on
			hips.origin.y += 0.012 * beat * on
			chest_turn.z += sin(_clock * (5.5 + _temper * 2.0)) * 0.05 * on
			left.origin.y += 0.03 * beat * on
			right.origin.y += 0.03 * other * on
			mouth = 0.2 * on
		"dance":
			var on := smoothstep(0.0, 0.15, part) * (1.0 - smoothstep(0.85, 1.0, part))
			var swing := sin(_clock * (5.0 + _temper * 1.5))
			var base: Vector3 = _seat.hips + Vector3(swing * 0.03, 0.34, -0.26)
			left = left.interpolate_with(_hand(-1.0, base + Vector3(-0.26, 0.10 * swing, 0), Vector3(-0.1, 1, -0.6), Vector3(1, 0.3, 0)), on)
			right = right.interpolate_with(_hand(1.0, base + Vector3(0.26, -0.10 * swing, 0), Vector3(0.1, 1, -0.6), Vector3(-1, 0.3, 0)), on)
			hips.origin += Vector3(swing * 0.045, absf(swing) * 0.018, 0) * on
			chest_turn += Vector3(0, swing * 0.16, swing * 0.10) * on
			head_turn += Vector3(0.05, 0, -swing * 0.14) * on
			mouth = 0.45 * on
		"hop":
			var on := smoothstep(0.0, 0.12, part) * (1.0 - smoothstep(0.85, 1.0, part))
			var jump := absf(sin(_clock * 7.0))
			left = left.interpolate_with(_hand(-1.0, _seat.hips + Vector3(-0.40, 0.18 + jump * 0.22, -0.08), Vector3(-0.8, 0.4, -0.2), Vector3(0, 0.3, -1)), on)
			right = right.interpolate_with(_hand(1.0, _seat.hips + Vector3(0.40, 0.18 + jump * 0.22, -0.08), Vector3(0.8, 0.4, -0.2), Vector3(0, 0.3, -1)), on)
			hips.origin.y += jump * 0.10 * on
			head_turn.x += 0.10 * on
			mouth = 0.7 * on
			ear_push.x -= (jump - 0.5) * 0.5 * on

	# Neue Aktion: Der Abstand zur letzten Haltung klingt ab, statt dass die Figur springt.
	if not tracked:
		if _switched or _blend > 0.0:
			var posture: Array[Vector3] = [hips.origin, chest_turn, head_turn, Vector3(mouth, 0, 0)]
			var hands: Array[Transform3D] = [left, right]
			if _switched and delta > 0.0:
				_switched = false
				_blend = 1.0
				for i in 4:
					_posture_off[i] = _posture[i] - posture[i]
				for i in 2:
					_hands_off[i] = Transform3D(_hands[i].basis * hands[i].basis.inverse(), _hands[i].origin - hands[i].origin)
			var rest := smoothstep(0.0, 1.0, _blend)
			hips.origin += _posture_off[0] * rest
			chest_turn += _posture_off[1] * rest
			head_turn += _posture_off[2] * rest
			mouth += _posture_off[3].x * rest
			left = _faded(left, _hands_off[0], rest)
			right = _faded(right, _hands_off[1], rest)
			_blend = maxf(_blend - delta / BLEND, 0.0)
		_posture[0] = hips.origin
		_posture[1] = chest_turn
		_posture[2] = head_turn
		_posture[3].x = mouth
		_hands[0] = left
		_hands[1] = right

	# Echte Spieler: Kopf und Hände aus der Brille
	if tracked:
		hips.origin = _seat.hips + Vector3(0, sin(_time * 23.0) * 0.004 * _wind, 0)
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
		# Auf dem Motorrad streckt sich im Drift das innere Bein zum Boden.
		var out := clampf(_slide * s, 0.0, 1.0) if vehicle == 1 and not tracked else 0.0
		# Zu Fuß bleiben die Sohlen stehen, wenn die Hüfte schwingt.
		var stay: float = (_seat.hips.x - hips.origin.x) / 0.45 if standing else 0.0
		_turn(leg, Vector3(_seat.thigh - out * 0.35, 0, s * (_seat.spread + out * 0.42) + stay))
		_turn(leg + 1, Vector3(_seat.shin + out * 0.65, 0, -s * _seat.spread * 0.8))
		_skeleton.set_bone_pose_scale(leg, Vector3.ONE * _seat.legs)
	# Ohren und Schweif schwingen nach
	ear_push += Vector2(sin(_time * 17.0) * 0.05 * _wind, sin(_time * 13.0) * 0.04 * _wind)
	_ear_speed += ((ear_push - _ears) * 160.0 - _ear_speed * 9.0) * step
	_ears += _ear_speed * step
	var twitch := maxf(0.0, sin(_time * 0.9) - 0.96) * 6.0 * sin(_time * 30.0)
	_turn(Bone.EAR_L, Vector3(_ears.x, 0, _ears.y + twitch * 0.3) * _floppy)
	_turn(Bone.EAR_R, Vector3(_ears.x, 0, _ears.y) * _floppy)
	var drag := Vector2(_wind * 0.1 + maxf(_press, 0.0) * 0.38 + _bob * 3.0, _steer * 0.18 + _slide * 0.35)
	_tail_speed += ((drag - _tail) * 70.0 - _tail_speed * 7.0) * step
	_tail += _tail_speed * step
	_wag = wrapf(_wag + delta * (8.0 if _action in ["cheer", "win", "wave", "dance", "hop"] else 1.8 + _temper * 1.2 + _wind * 1.5), 0.0, TAU)
	_turn(Bone.TAIL, Vector3(-0.1 + _tail.x + sin(_time * 1.9) * 0.05, _tail.y + sin(_wag) * 0.28 * (1.0 - _wind * 0.4), 0))


## Steht das Fahrzeug, fällt der Figur alle paar Sekunden etwas ein. Die Reihenfolge ist bei jeder anders.
func _pass_time(delta: float) -> void:
	var still := _wind < 0.06
	if _action in PASTIMES[vehicle] and _action != "wave" and not still:
		calm()
	if _action != "" or not still or delta <= 0.0:
		return
	_next_pastime -= delta
	if _next_pastime > 0.0:
		return
	var choice: Array = PASTIMES[vehicle]
	_pastimes += 1 + _index % 3
	var what: String = choice[_pastimes % choice.size()]
	_play(what, {around = 3.2, salute = 1.7, stretch = 2.6, beat = 4.0, wave = 1.8, dance = 3.6, hop = 1.4}[what])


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


## Hand mit einem Rest des Abstands zur vorigen Haltung.
func _faded(hand: Transform3D, off: Transform3D, rest: float) -> Transform3D:
	return Transform3D(Basis(Quaternion.IDENTITY.slerp(off.basis.get_rotation_quaternion(), rest)) * hand.basis, hand.origin + off.origin * rest)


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
