class_name RemoteRacer
extends Racer
## Ein Fahrer, der auf einem anderen Gerät gesteuert wird (Mitspieler oder Bot des Hosts).
## Bei Mitspielern bewegen sich Kopf und Hände mit.

const SMOOTH := 14.0
## So lange fährt er ohne neue Nachricht im selben Tempo weiter, danach rollt er aus.
const PATIENCE := 0.35

var is_player := false
var _label: Label3D
var _to_position := Vector3.ZERO
var _to_rotation := Quaternion.IDENTITY
var _model: Node3D
## Kopf, linke Hand, rechte Hand
var _limbs: Array[Transform3D] = []
var _limb_goals: Array = []
## Zeit seit der letzten Nachricht, und die Strecke, die sie gemeldet hat
var _quiet := 0.0
var _told := 0.0


func setup_model(color: Color, number: int, p_is_player: bool) -> void:
	is_player = p_is_player
	_to_position = global_position
	_to_rotation = global_basis.get_rotation_quaternion()
	_model = KartModel.create(self, color, number, true, vehicle, character)
	morph.attach(_model, _model)
	if not is_player:
		return
	_limbs.assign(KartModel.default_limbs(vehicle))
	_limb_goals = KartModel.default_limbs(vehicle)
	var label := Label3D.new()
	label.text = title
	label.font = UiKit.text_font()
	label.font_size = 64
	label.outline_size = 18
	label.pixel_size = 0.005
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position.y = 2.2
	add_child(label)
	_label = label


## Gegenstück zu Racer.make_state().
func receive(s: PackedFloat32Array) -> void:
	if s.size() != STATE_SIZE and s.size() != STATE_SIZE + 18:
		return
	for value in s:
		if not is_finite(value):
			return
	_to_position = Vector3(s[0], s[1], s[2])
	_to_rotation = Quaternion.from_euler(Vector3(s[3], s[4], race.track.roll_at(s[6])))
	speed = clampf(s[5], -40.0, 60.0)
	distance = s[6]
	_told = distance
	_quiet = 0.0
	lateral = s[7]
	spin_left = s[8]
	boost_left = s[9]
	shield_left = s[10]
	if s[11] == Items.NONE or int(s[11]) == HAZARD or Items.is_known(int(s[11])):
		hit_type = int(s[11])
		hit_length = HIT_TIMES.get(hit_type, HIT_TIME)
	kick_left = s[12]
	rocket_left = s[13]
	rainbow_left = s[14]
	gps_left = s[15]
	shrink_left = s[16]
	oil_left = s[17]
	item = int(s[18]) if s[18] < Items.NAMES.size() else Items.NONE
	item_next = int(s[19]) if s[19] < Items.NAMES.size() else Items.NONE
	drift_angle = clampf(s[20], -1.2, 1.2)
	trick_left = clampf(s[21], 0.0, TRICK_TIME)
	if is_player and s.size() > STATE_SIZE:
		for i in 3:
			var k := STATE_SIZE + i * 6
			_limb_goals[i] = Transform3D(Basis.from_euler(Vector3(s[k + 3], s[k + 4], s[k + 5])), Vector3(s[k], s[k + 1], s[k + 2]).limit_length(4.0))


func velocity() -> Vector3:
	return Basis(_to_rotation) * Vector3.FORWARD * speed


func _process(delta: float) -> void:
	# Zwischen zwei Nachrichten mit der letzten Geschwindigkeit weiterrechnen. Bleiben sie aus, etwa bei
	# abgesetzter Brille, hält er an, statt durch die Landschaft ins Ziel zu fahren.
	_quiet += delta
	if _quiet > PATIENCE:
		speed = move_toward(speed, 0.0, 70.0 * delta)
	_to_position += velocity() * delta
	distance += speed * delta
	var weight := 1.0 - exp(-SMOOTH * delta)
	var now := global_position.lerp(_to_position + velocity() / SMOOTH, weight)
	if now.distance_to(_to_position) > 8.0:
		now = _to_position
	global_transform = Transform3D(Basis(global_basis.get_rotation_quaternion().slerp(_to_rotation, weight)), now)
	var loop := race.track.loop_at(distance)
	if loop:
		global_transform = race.track.frame_at(distance).translated_local(Vector3(lateral, 0, 0))
	_count_down_effects(delta)
	_follow_ride(delta)
	if _model:
		_animate(_model, delta, drift_angle)
		_show_size(_model)
		_look.drift(drift_angle, delta)
	for i in _limbs.size():
		_limbs[i] = _limbs[i].interpolate_with(_limb_goals[i], weight)
	if _label and Net.voice:
		# Wer spricht, dessen Name leuchtet.
		var talks := id in Voice.talking
		_label.modulate = Color(0.45, 1, 0.4) if talks else Color.WHITE
		_label.text = "((  %s  ))" % title if talks else title
	if not _limbs.is_empty():
		# Kopf und Hände der ganzen Figur folgen dem echten Spieler.
		_model.driver.track(_limbs[0], _limbs[1], _limbs[2])


## Gestalt und Höhe folgen aus der Lage auf der Strecke, dafür muss nichts übertragen werden.
func _follow_ride(delta: float) -> void:
	var ride := race.track.ride_at(distance)
	var now := ride.mode if ride else Ride.CAR
	if now != mode:
		mode = now
		_on_change(ride)
	var before := height
	height = global_position.y - race.track.frame_at(distance).origin.y if ride else 0.0
	rise = lerpf(rise, clampf((height - before) / maxf(delta, 0.001), -8.0, 8.0), 1.0 - exp(-8.0 * delta))
	_show_shadow()
	_take_ring()


## Ins Ziel kommt er erst, wenn sein Gerät es gemeldet hat.
func known_distance() -> float:
	return _told


## Items verwaltet nur das Gerät des Fahrers, was er trägt, steht in receive().
func give(_type: int, _uses := 0) -> bool:
	return false


## Den Schub meldet das Gerät des Fahrers selbst, hier leuchtet nur der Ring.
func boost(_seconds := BOOST_TIME) -> void:
	pass
