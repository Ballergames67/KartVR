class_name KartRig
extends Node3D
## Fahrzeug mit drehenden Rädern, Federung und Fahrer. Liest Tempo, Kurve, Drift, Schub und Sprünge selbst aus seiner Bewegung.
## Hängt es an einem Racer, schaut es dort nach Treffern, Würfen, Platz und Zieleinlauf und lässt den Fahrer darauf reagieren.
## steer und Aktionen lassen sich auch von außen setzen (siehe DriverRig).
## Das eigene Fahrzeug (own) federt absichtlich nur ganz leicht: Alles darüber macht auf der Brille seekrank.

const WHEELS: Array[Vector3] = [Vector3(-0.68, 0.27, -0.68), Vector3(0.68, 0.27, -0.68), Vector3(-0.68, 0.27, 0.68), Vector3(0.68, 0.27, 0.68)]
const BIKE_WHEELS: Array[Vector3] = [Vector3(0, 0.37, -0.86), Vector3(0, 0.37, -0.86), Vector3(0, 0.37, 0.76), Vector3(0, 0.37, 0.76)]
const FORK := Vector3(0, 0.9, -0.5)
const TOP_SPEED := 30.0
## Ab hier ist es schneller als aus eigener Kraft, also Schub.
const BOOST_SPEED := Vector2(23.0, 27.0)
## Voller Driftwinkel
const DRIFT := 0.4
## Bis hier schaut der Fahrer nach anderen und zeigt Freude und Ärger.
const LIVELY := 32.0
const GLANCE := 7.0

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
var _waited := 0.0
var _own := false
## Der Fahrer, zu dem das Fahrzeug gehört, im Menü keiner.
var _racer: Racer
var _accel := 0.0
var _slip := 0.0
var _boost := 0.0
var _fall := 0.0
var _heave := 0.0
var _heave_speed := 0.0
var _watch := randf()
var _glance := 0.0
var _place := 0
var _calm_left := 8.0
var _was_hit := false
var _was_done := false
var _carried := Vector2i(-1, 0)

## Alle Fahrzeuge, damit die Fahrer einander sehen.
static var _all: Array[KartRig] = []


func _enter_tree() -> void:
	_all.append(self)


func _exit_tree() -> void:
	_all.erase(self)


## own: das Fahrzeug, in dem die Kamera sitzt. Mit Spiegelflächen, ohne Lenkrad (das liefert SteeringWheel).
func setup(body: String, color: Color, kind := 0, character := -1, own := false) -> void:
	vehicle = kind
	_own = own
	_racer = get_parent() as Racer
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
	# Auf der kleinen Bühne im Menü steht nur ein Fahrzeug, aber ganz nah: feinste Fassung.
	var stage := not own and DriverRig.is_small(self)
	var near := _skin(Props.tinted(Props.single(body if own or stage else body + "_mid"), color))
	if own:
		_skeleton.set_bone_pose_scale(7, Vector3.ONE * 0.001)
		_add_mirrors(color)
	elif not stage:
		near.visibility_range_end = DriverRig.NEAR
		_skin(Props.tinted(Props.single(body + "_lod"), color)).visibility_range_begin = DriverRig.NEAR
	if character >= 0:
		driver = Characters.driver(character, color, kind, stage)
		add_child(driver)
	if stage:
		DriverRig.calm_surface(_skeleton)
		if driver:
			DriverRig.calm_surface(driver._skeleton)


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
	var away := camera.global_position.distance_to(here.origin) if camera else 0.0
	_skip = (_skip + 1) % (3 if away > DriverRig.FAR else 1)
	_waited += delta
	if _skip != 0:
		return
	delta = _waited
	_waited = 0.0
	var move := here.basis.inverse() * (here.origin - _last.origin)
	var turned := wrapf(here.basis.get_euler().y - _last.basis.get_euler().y, -PI, PI)
	_last = here
	if move.length() > 6.0: # versetzt worden
		return
	var speed := -move.z / delta
	var push := clampf((speed - _speed) / delta, -40.0, 40.0)
	var before := _speed
	_speed = lerpf(_speed, speed, minf(delta * 12.0, 1.0))
	var guess := clampf(-turned / delta / 1.1, -1.0, 1.0)
	var fast := clampf(absf(_speed) / SpeedClass.boosted(TOP_SPEED), 0.0, 1.0)
	_time += delta * (1.0 + absf(_speed) * 0.1)
	var goal: Vector2
	if _own:
		# Karosserie federt: Nicken beim Gasgeben und Bremsen, Neigen in der Kurve
		_turning = lerpf(_turning, steer if not is_nan(steer) else guess, minf(delta * 8.0, 1.0))
		goal = Vector2(clampf(push * 0.0022, -0.06, 0.06), _turning * fast * (0.10 if vehicle == 0 else 0.0))
	else:
		goal = _feel(delta, move / delta, (_speed - before) / delta, guess, fast)
	_tilt_speed += ((goal - _tilt) * 140.0 - _tilt_speed * 11.0) * minf(delta, 0.03)
	_tilt += _tilt_speed * minf(delta, 0.03)
	var bounce := sin(_time * 21.0) * 0.004 * fast + sin(_time * 7.3) * 0.004 * fast
	var body := Transform3D(Basis.from_euler(Vector3(_tilt.x, 0, _tilt.y)), Vector3(0, bounce + _heave, 0))
	if vehicle == 0 and not _own:
		# Beim Neigen hebt sich die Karosserie etwas, sonst stoßen die Räder durch die Kotflügel.
		body.origin.y += absf(_tilt.y) * 0.5 + absf(_tilt.x) * 0.3
	elif not _own:
		# Das Motorrad nickt um die Hinterachse, das Vorderrad hebt sich beim Schub.
		body.origin += BIKE_WHEELS[2] - body.basis * BIKE_WHEELS[2]
	_skeleton.set_bone_pose_position(0, body.origin)
	_skeleton.set_bone_pose_rotation(0, body.basis.get_rotation_quaternion())
	if driver:
		driver.transform = body
		driver.steer(_turning)
		driver.wind(fast)
		if away < LIVELY and not driver.is_tracked():
			_react(delta)
		else:
			_place = 0
	if fold != _folded:
		_folded = fold
		for i in range(1, 5):
			_skeleton.set_bone_pose_scale(i, Vector3.ONE * maxf(1.0 - fold, 0.001))
	_spin = wrapf(_spin - _speed * delta / (0.37 if vehicle == 1 else 0.27), -TAU, TAU)
	var roll := Basis(Vector3.RIGHT, _spin)
	var steered := Basis(Vector3.UP, -_turning * (0.45 if vehicle == 0 else 0.4))
	# Die Räder kippen beim Karosserieneigen etwas mit und tanzen über den Belag.
	var camber := Basis(Vector3.BACK, _tilt.y * 0.35) if vehicle == 0 else Basis()
	for i in range(1, 5):
		var front := i <= 2
		_skeleton.set_bone_pose_rotation(i, ((steered if front else Basis()) * camber * roll).get_rotation_quaternion())
		if vehicle == 0 and away < DriverRig.NEAR:
			_skeleton.set_bone_pose_position(i, WHEELS[i - 1] + Vector3(0, (sin(_time * (8.0 + i * 1.3) + i * 2.1) - 0.6) * 0.006 * fast, 0))
	if vehicle == 1: # Vorderrad schwenkt mit der Gabel
		_skeleton.set_bone_pose_rotation(5, steered.get_rotation_quaternion())
		_skeleton.set_bone_pose_position(1, FORK + steered * (BIKE_WHEELS[0] - FORK + Vector3(0, -_heave * 0.6, 0)))
	else:
		_skeleton.set_bone_pose_rotation(7, (Basis(Vector3.RIGHT, -1.0) * Basis(Vector3.BACK, -_turning * 1.5) * Basis(Vector3.RIGHT, 1.0)).get_rotation_quaternion())
	# Auspuff: tuckert im Stand, flattert unter Schub
	var shake := 0.006 + _boost * 0.005
	_skeleton.set_bone_pose_position(6, Vector3(sin(_time * 27.0) * 0.002 * (1.0 + _boost), sin(_time * 34.0) * shake, 0))
	_skeleton.set_bone_pose_rotation(6, Quaternion(Vector3.RIGHT, sin(_time * 41.0) * 0.004 * (1.0 + _boost * 2.0)))


## Fremde Fahrzeuge: Drift, Schub, Bremsen und Sprünge aus der Bewegung lesen. Ergibt die Neigung der Karosserie.
func _feel(delta: float, velocity: Vector3, accel: float, guess: float, fast: float) -> Vector2:
	var tumbling := _racer != null and (_racer.spin_left > 0.0 or _racer.fall_left > 0.0)
	_accel = lerpf(_accel, clampf(accel, -30.0, 30.0), minf(delta * 9.0, 1.0))
	# Drift: Die Nase zeigt weiter in die Kurve, als das Fahrzeug rollt.
	var slip := 0.0
	if _racer:
		slip = clampf(_racer.drift_angle / DRIFT, -1.0, 1.0)
	elif _speed > 6.0:
		slip = atan2(velocity.x, maxf(-velocity.z, 0.1))
		slip = signf(slip) * smoothstep(0.12, DRIFT, absf(slip))
	_slip = lerpf(_slip, 0.0 if tumbling else slip, minf(delta * 8.0, 1.0))
	var pushed := smoothstep(SpeedClass.boosted(BOOST_SPEED.x), SpeedClass.boosted(BOOST_SPEED.y), _speed)
	if _racer and (_racer.boost_left > 0.0 or _racer.kick_left > 0.0):
		pushed = 1.0
	_boost = lerpf(_boost, 0.0 if tumbling else pushed, minf(delta * (9.0 if pushed > _boost else 3.0), 1.0))
	# Lenkung: im Drift gegenlenken, im Stand spielt der Fahrer am Lenkrad.
	var wheel := steer
	if is_nan(wheel):
		if tumbling:
			wheel = sin(_time * 3.0) * 0.7
		else:
			var idle := clampf(1.0 - absf(_speed), 0.0, 1.0)
			wheel = guess * (1.0 - idle) * (1.0 - absf(_slip) * 0.5) + _slip * 0.55 + sin(_time * 0.9) * maxf(sin(_time * 0.23), 0.0) * 0.7 * idle
	_turning = lerpf(_turning, wheel, minf(delta * 8.0, 1.0))
	# Sprung: erst fällt es, dann plötzlich nicht mehr.
	var up := clampf(velocity.y, -14.0, 14.0)
	if _fall < -3.0 and up > _fall + 2.5 and not tumbling:
		land(clampf(-_fall / 9.0, 0.3, 1.0))
		_fall = 0.0
	else:
		_fall = minf(up, move_toward(_fall, 0.0, 30.0 * delta))
	var step := minf(delta, 0.03)
	_heave_speed += (((0.03 if up < -2.0 else 0.0) - _heave) * 190.0 - _heave_speed * 12.0) * step
	_heave = clampf(_heave + _heave_speed * step, -0.05, 0.05)
	if driver:
		driver.drift(-_slip)
		driver.push(clampf(_accel * (0.02 if _accel > 0.0 else 0.035), -1.0, 0.35) + _boost * 0.75)
	var nose := clampf(_accel * 0.0045, -0.05, 0.045) + _boost * (0.02 if vehicle == 0 else 0.08)
	var idle_shake := sin(_time * 37.0) * 0.0015 * (1.0 - fast)
	return Vector2(nose + idle_shake, clampf(_turning * fast * 0.07 - _slip * 0.10, -0.14, 0.14) if vehicle == 0 else _slip * 0.10)


## Aufkommen nach einem Sprung: Federn und Fahrer stauchen, strength 0 bis 1. Beim eigenen Fahrzeug wirkungslos.
func land(strength: float) -> void:
	if _own:
		return
	_heave_speed -= strength * 1.3
	if driver:
		driver.land(strength)


## Worauf der Fahrer von sich aus reagiert: Treffer, Würfe, Überholen, Zieleinlauf und wer neben ihm fährt.
func _react(delta: float) -> void:
	_calm_left -= delta
	_glance -= delta
	_watch -= delta
	var now := _watch <= 0.0
	if _racer:
		_react_to_race(now)
	if not now:
		return
	_watch = 0.3
	if _glance < -3.0:
		var side := _neighbour()
		if side != 0.0:
			_glance = randf_range(0.6, 1.3)
			driver.look(side)
	elif _glance > 0.0:
		var side := _neighbour()
		if side != 0.0:
			driver.look(side)
	elif _glance > -0.6:
		driver.look(0.0)
		_glance = -0.6 - randf() * 1.6


## look: Nur alle paar Zehntelsekunden nach dem Platz sehen.
func _react_to_race(look: bool) -> void:
	var struck := _racer.spin_left > 0.0 or _racer.fall_left > 0.0
	if struck and not _was_hit:
		driver.hit(_racer.hit_type if _racer.spin_left > 0.0 else Racer.HAZARD, maxf(_racer.spin_left, _racer.fall_left) + 0.2)
	_was_hit = struck
	# Wurf: Das erste Item ist weg oder hat eine Ladung weniger.
	var now := Vector2i(_racer.item, _racer.item_uses)
	if now != _carried:
		if _carried.x > Items.NONE and not struck and (now.x != _carried.x or now.y < _carried.y) and Items.is_throwable(_carried.x):
			driver.throw_item(_racer.id < 0 and _racer.race.place_of(_racer) == 1, true)
		_carried = now
	var done := _racer.finish_place > 0
	if done and not _was_done:
		if _racer.finish_place <= 3:
			driver.win(6.0)
		elif _racer.finish_place * 3 > _racer.race.racers.size() * 2:
			driver.sad()
		else:
			driver.cheer()
	_was_done = done
	if done or struck or not look or absf(_speed) < 8.0:
		return
	# Überholt oder überholt worden? Nur ab und zu, sonst nutzt es sich ab.
	var place := _racer.race.place_of(_racer)
	if _place > 0 and place != _place and _calm_left < 0.0 and not driver.is_busy() and _neighbour() != 0.0:
		_calm_left = randf_range(9.0, 18.0)
		if place < _place:
			driver.cheer()
		else:
			driver.grumble()
	_place = place


## Wer fährt neben oder schräg vor einem? -1 links bis 1 rechts, 0 = niemand.
func _neighbour() -> float:
	var here := global_transform.orthonormalized()
	var best := GLANCE
	var side := 0.0
	for other in _all:
		if other == self or absf(other._speed) < 4.0:
			continue
		var to := (other.global_position - here.origin) * here.basis
		var far := to.length()
		var angle := absf(atan2(to.x, -to.z))
		if far < best and far > 0.5 and angle > 0.3 and angle < 2.3:
			best = far
			side = signf(to.x) * clampf(angle / 1.3, 0.35, 1.0)
	return side
