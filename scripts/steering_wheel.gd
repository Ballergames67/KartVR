class_name SteeringWheel
extends Node3D
## Lenkrad (Kart) oder Lenker (Motorrad), gegriffen mit einer oder zwei Händen (Grip-Taste).
## Dieser Node bleibt fest am Fahrzeug, nur "Rotor" dreht sich. Lokales +Z ist die Drehachse.
## Solange man festhält, klebt die gezeigte Hand am Griff, egal wohin die echte Hand wandert.
## Der Kopf spielt keine Rolle: Umsehen beim Lenken ist jederzeit möglich.

@export var left_hand: XRController3D
@export var right_hand: XRController3D
@export var grab_distance := 0.14
@export var return_speed := 260.0

@onready var rotor: Node3D = $Rotor

## Glättung und Kennlinie pro Stufe: ruhig, normal, direkt.
const SMOOTH_TIME: Array[float] = [0.12, 0.07, 0.035]
const CURVE: Array[float] = [1.8, 1.4, 1.1]
const DEAD_ZONE := 0.03
const WHEEL_RADIUS := 0.17
const BAR_RADIUS := 0.27
## So lange bleibt der Griff, wenn die Brille einen Controller kurz aus den Augen verliert.
const LOST_TIME := 0.6
const SNAP_TIME := 0.09

## Hoch und runter in Flugzeug und U-Boot: so weit zieht oder drückt man für volles Steigen (Meter).
const PULL_WAY := 0.1
const PULL_DEAD := 0.014

## -1 = drücken (runter), 1 = ziehen (hoch)
var lift := 0.0
var keyboard_lift := 0.0
## Abstand der Hand entlang der Drehachse, von dem aus gezogen wird
var _pull_from: Dictionary[XRController3D, float] = {}
## Lenkwinkel in Grad, positiv = links.
var angle := 0.0
var keyboard_input := 0.0
var bike := false
var radius := WHEEL_RADIUS
var max_angle := 110.0
var _smooth := 0.0
## Letzter Winkel der echten Hand
var _grabs: Dictionary[XRController3D, float] = {}
## Griffstelle, gemessen am Rotor
var _spots: Dictionary[XRController3D, float] = {}
var _lost: Dictionary[XRController3D, float] = {}
var _held_for: Dictionary[XRController3D, float] = {}
var _snap_from: Dictionary[XRController3D, Transform3D] = {}
var _fists: Dictionary[XRController3D, MeshInstance3D] = {}
var _wheel_place: Transform3D
var _bar: MeshInstance3D
var _rim: MeshInstance3D


func _ready() -> void:
	_wheel_place = transform
	for hand: XRController3D in [left_hand, right_hand]:
		_fists[hand] = Toon.instance(KartModel.fist(-1.0 if hand == left_hand else 1.0), rotor)
		_fists[hand].visible = false


## Lenkrad gegen Motorradlenker tauschen.
func set_bike(on: bool, color := Color.RED) -> void:
	bike = on
	radius = BAR_RADIUS if on else WHEEL_RADIUS
	max_angle = 42.0 if on else 110.0
	# Der Lenker dreht um eine fast senkrechte Achse.
	transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-68)), Vector3(0, 0.9, -0.34)) if on else _wheel_place
	for part: Node3D in [$Rotor/Rim, $Rotor/Spoke, $Rotor/Hub]:
		part.visible = false
	for old: Node3D in [_rim, _bar]:
		if old:
			old.free()
	_rim = null
	_bar = null
	for hand in _fists:
		_fists[hand].mesh = KartModel.fist(-1.0 if hand == left_hand else 1.0, color)
	if on:
		_bar = Toon.instance(KartModel.handlebar(BAR_RADIUS, color), rotor)
	else:
		_rim = Toon.instance(KartModel.steering_wheel(color), rotor)
	_grabs.clear()
	angle = 0.0
	_smooth = 0.0


## busy_hand hält gerade ein Item und darf nicht greifen.
func update(delta: float, busy_hand: XRController3D) -> void:
	var turn := 0.0
	for hand in [left_hand, right_hand]:
		if hand == busy_hand:
			_grabs.erase(hand)
		else:
			turn += _update_hand(hand, delta)

	if not _grabs.is_empty():
		angle += rad_to_deg(turn / _grabs.size())
	else:
		angle = move_toward(angle, keyboard_input * max_angle, return_speed * (max_angle / 110.0) * delta)
	angle = clampf(angle, -max_angle, max_angle)
	rotor.rotation.z = deg_to_rad(angle)
	_place_fists(delta)

	# Handzittern herausfiltern, unabhängig von der Bildrate.
	_smooth = lerpf(_smooth, angle / max_angle, 1.0 - exp(-delta / SMOOTH_TIME[GameSettings.steering]))


## Ziehen und Drücken auswerten. wanted ist nur in Flugzeug und U-Boot true, dort zählt die Lage beim Verwandeln als Mitte.
## Der Daumenstick geht auch.
func update_lift(delta: float, wanted: bool) -> void:
	if not wanted:
		_pull_from.clear()
		lift = move_toward(lift, 0.0, 6.0 * delta)
		rotor.position.z = lift * 0.045
		return
	var pull := 0.0
	var count := 0
	var goal := keyboard_lift
	for hand: XRController3D in [left_hand, right_hand]:
		if not hand.get_has_tracking_data() or not _grabs.has(hand):
			_pull_from.erase(hand)
			continue
		var along := to_local(hand.global_position).z
		if not _pull_from.has(hand):
			# Greift eine Hand mitten im Steigen neu zu, geht es ohne Sprung weiter.
			_pull_from[hand] = along - lift * PULL_WAY
		pull += along - _pull_from[hand]
		count += 1
	if count > 0:
		pull /= count
		goal = signf(pull) * clampf((absf(pull) - PULL_DEAD) / (PULL_WAY - PULL_DEAD), 0.0, 1.0)
	for hand: XRController3D in [left_hand, right_hand]:
		var stick := hand.get_vector2("primary").y
		if absf(stick) > 0.25:
			goal = stick
	lift = lerpf(lift, goal, 1.0 - exp(-delta / 0.07))
	rotor.position.z = lift * 0.045


## -1 (rechts) bis 1 (links): kleine Ausschläge wirken feiner als große.
func get_steering() -> float:
	var strength := maxf(0.0, absf(_smooth) - DEAD_ZONE) / (1.0 - DEAD_ZONE)
	return signf(_smooth) * pow(strength, CURVE[GameSettings.steering])


func is_held_by(hand: XRController3D) -> bool:
	return _grabs.has(hand)


## Wo man die Hand gerade sieht: am Griff oder dort, wo der Controller ist.
func shown_hand(hand: XRController3D) -> Transform3D:
	return _fists[hand].global_transform if is_held_by(hand) else hand.global_transform


## Liefert, wie weit die Hand das Lenkrad seit dem letzten Bild gedreht hat (Radiant).
func _update_hand(hand: XRController3D, delta: float) -> float:
	if not hand.get_has_tracking_data():
		_lost[hand] = _lost.get(hand, 0.0) + delta
		if _lost[hand] > LOST_TIME:
			_grabs.erase(hand)
		return 0.0
	var pos := to_local(hand.global_position)
	var hand_angle := atan2(pos.y, pos.x)
	if _lost.get(hand, 0.0) > 0.0 and _grabs.has(hand):
		_grabs[hand] = hand_angle # Nach einer Lücke nicht springen.
	_lost[hand] = 0.0
	# Loslassen erst deutlich unter der Greifschwelle, sonst flattert der Griff.
	if hand.get_float("grip") < (0.3 if _grabs.has(hand) else 0.6):
		_grabs.erase(hand)
		return 0.0

	if _grabs.has(hand):
		var moved := angle_difference(_grabs[hand], hand_angle)
		_grabs[hand] = hand_angle
		# Nahe der Mitte springt der Winkel, dort nicht lenken.
		return 0.0 if Vector2(pos.x, pos.y).length() < 0.05 else moved

	var spot := hand_angle - rotor.rotation.z
	if bike:
		spot = 0.0 if hand == right_hand else PI
	var at := spot + rotor.rotation.z
	if pos.distance_to(Vector3(cos(at), sin(at), 0.0) * radius) <= grab_distance:
		_grabs[hand] = hand_angle
		_spots[hand] = spot
		_held_for[hand] = 0.0
		_snap_from[hand] = rotor.global_transform.affine_inverse() * hand.global_transform
		hand.trigger_haptic_pulse("haptic", 0.0, 0.5, 0.08, 0.0)
	return 0.0


## Klebt die Fäuste an ihre Griffstellen und blendet dafür die freien Hände aus.
func _place_fists(delta: float) -> void:
	for hand in _fists:
		var held := is_held_by(hand)
		_fists[hand].visible = held
		hand.get_node("Mesh").visible = not held
		if not held:
			continue
		_held_for[hand] += delta
		var out := Vector3(cos(_spots[hand]), sin(_spots[hand]), 0.0)
		var side := -1.0 if hand == left_hand else 1.0
		var turn := Basis(out * side, Vector3.BACK.cross(out) * side, Vector3.BACK)
		if bike:
			turn = Basis((-out).cross(Vector3.DOWN), -out, Vector3.DOWN)
		var goal := Transform3D(turn, out * radius)
		var weight := smoothstep(0.0, 1.0, _held_for[hand] / SNAP_TIME)
		_fists[hand].transform = _snap_from[hand].orthonormalized().interpolate_with(goal, weight) if weight < 1.0 else goal
