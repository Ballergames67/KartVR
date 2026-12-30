class_name Kart
extends Racer
## Das Kart des Spielers. Bei Treffern dreht sich nur das Modell, nie die Kamera:
## ungewollte Drehungen machen in VR schnell übel. Aus demselben Grund bleibt der Horizont waagerecht:
## Am Hang neigt sich nur das Fahrzeug um das Lenkrad, nicht die Sicht (außer bei GameSettings.comfort 0).

@export var grass_speed := 9.0
@export var boost_speed := 31.0
@export var reverse_speed := 9.0
@export var braking := 24.0
@export var coasting := 4.0

@onready var steering_wheel: SteeringWheel = $SteeringWheel
@onready var left_hand: XRController3D = $XROrigin3D/LeftHand
@onready var right_hand: XRController3D = $XROrigin3D/RightHand
@onready var hands: ItemHands = $ItemHands
@onready var status: Label3D = $Status
@onready var message: Label3D = $Message
@onready var body: MeshInstance3D = $Body

var number := 0
var yaw := 0.0
var rig: KartRig
var hud: KartHud
var rear: RearView
var _pitch := 0.0
## Höhe und Steigtempo der Sicht, folgen der Straße ohne deren kleine Knicke.
var _ride := 0.0
var _climb := 0.0
var _comfort: ComfortView
var _at_wall := false
var _bank := 0.0
var _lift_tilt := 0.0
## Wie oft der Hinweis zur Steuerung schon kam, je Gestalt
var _told: Array[int] = [0, 0, 0, 0]
var _gas := 0.0
var _engine: AudioStreamPlayer
var _specs: Dictionary = VEHICLES[0]
var _wrong_way := 0.0
## Countdown-Stand, bei dem Gas gegeben wurde (-1 = kein Gas), und ob der Start schon gewertet ist
var _start_press := -1.0
var _start_done := false
## Kurz vor dem Absprung gedrückt zählt auch noch.
var _trick_ask := 0.0
var _trick_held := false
var _curb := 0.0
## Schnellste Drehung in Grad pro Sekunde und Rest des Wackelns bei Treffern, je Komfortstufe
const TURN_LIMIT: Array[float] = [130.0, 72.0, 56.0]
const SHAKE: Array[float] = [1.0, 0.5, 0.15]
## Klang des Motors als Auto, Flugzeug, U-Boot, Jetski
const LOOP_SPEED := 21.0
const PITCH: Array[float] = [1.0, 1.3, 0.62, 1.12]
## So stark legt sich das eigene Fahrzeug in Passagen in die Kurve. Die Sicht bleibt dabei waagerecht.
const BANK: Array[float] = [0.0, 0.1, 0.04, 0.07]
## Wie viele Bilder weit die Straße in Fahrtrichtung weichgezeichnet wird. Verhindert Flimmern bei hohem Tempo.
const ROAD_BLUR: Array[float] = [0.0, 1.3, 2.1]

## So viel vom Driftwinkel dreht die Sicht mit, je Komfortstufe. Den Rest zeigt nur die Karosserie.
const DRIFT_VIEW: Array[float] = [0.6, 0.35, 0.2]
## Wie fest die Reifen greifen: normal, auf Eis, im Öl
const GRIP := 60.0
const ICE_GRIP := 0.8
const START_KICK := 1.2
const OIL_GRIP := 1.6
## Mit Schub greifen die Reifen in Kurven stärker, sonst trüge einen das höhere Tempo aus jeder Wendel.
const KICK_HOLD := 1.35
const TURBO_HOLD := 1.6
## So viel vom Turbotempo bleibt, wenn das Heck weit steht. Sonst wäre eine Wendel nach einem Turbofeld nicht zu driften.
const TURBO_DRIFT := 0.85

var drift := Drift.new()
var danger: DangerWatch
var _drift_level := 0
var _drift_warn := 0.0
var _grip := GRIP
## Wie viel enger die Kurven durch Schub gerade gehen, klingt nach dem Schub kurz nach
var _hold := 1.0
var _skid: AudioStreamPlayer
## Fahrtwind, wird mit dem Tempo und im Windschatten lauter
var _air: AudioStreamPlayer
var _place_wait := 0.0
var _horn_wait := 0.0
var _horn_held := false
## Richtung, in die das Kart rollt. Auf Eis und Öl folgt sie dem Lenken nur träge, beim Driften zeigt sie weiter nach außen.
var _heading := Vector3.FORWARD
var _fade: MeshInstance3D
var _dark := 0.0


func setup(p_race: Race, start_distance: float, start_lateral: float) -> void:
	super(p_race, start_distance, start_lateral)
	# Der Weltmaßstab gilt für die ganze Brille und bliebe sonst nach dem Blitz klein.
	$XROrigin3D.world_scale = 1.0
	status.visible = false
	message.visible = false
	hud = KartHud.new()
	add_child(hud)
	hud.setup(p_race, color)
	for camera: Camera3D in [$XROrigin3D/XRCamera3D, $DesktopCamera]:
		camera.cull_mask &= ~RearView.MIRROR_ONLY
	rear = RearView.new()
	add_child(rear)
	rear.setup()
	danger = DangerWatch.new()
	add_child(danger)
	danger.setup(self)
	use_vehicle(vehicle)
	for hand in [left_hand, right_hand]:
		hand.get_node("Mesh").mesh = KartModel.glove(-1.0 if hand == left_hand else 1.0, color)
	_engine = AudioStreamPlayer.new()
	_engine.stream = Sounds.stream("engine")
	_engine.volume_db = -26.0
	add_child(_engine)
	_air = AudioStreamPlayer.new()
	_air.stream = Sounds.stream("air")
	_air.volume_db = -60.0
	add_child(_air)
	_skid = AudioStreamPlayer.new()
	_skid.stream = Sounds.stream("skid")
	_skid.volume_db = -22.0
	add_child(_skid)
	yaw = global_rotation.y
	_heading = forward()
	_ride = global_position.y
	_comfort = ComfortView.new()
	add_child(_comfort)
	_comfort.setup((race.track.spec.sky[1] as Color).darkened(0.72))
	RearView.hide_from_mirror(_comfort)
	_fade = Toon.instance(Toon.ball(0.5), _hit_camera())
	var black := Toon.glow(Color(0, 0, 0, 0))
	black.cull_mode = BaseMaterial3D.CULL_FRONT
	black.no_depth_test = true
	black.disable_fog = true
	black.render_priority = 120
	_fade.material_override = black
	_fade.visible = false
	hands.setup(self)
	RenderingServer.global_shader_parameter_set("road_blur", 0.0) # Hinter dem Menü steht alles still.


## Anzeige im Rennen, nicht zu sehen, solange das Menü offen ist.
func show_hud(on: bool) -> void:
	hud.visible = on
	danger.visible = on
	var mirror: bool = on and GameSettings.mirror and not race._mirror_off
	rear.active = mirror
	# Rückspiegel und Motorrad stünden sonst vor der Menütafel.
	rig.show_center_mirror(mirror)
	rig.visible = on or vehicle == 0
	steering_wheel.visible = rig.visible


## Kart oder Motorrad, auch noch vor dem Start wechselbar.
func use_vehicle(kind: int) -> void:
	vehicle = kind
	_specs = VEHICLES[kind]
	if rig:
		rig.queue_free()
	body.mesh = null
	rig = KartModel.own_rig(body, color, number, kind)
	morph.attach(body, rig)
	steering_wheel.set_bike(kind == 1, color)
	hud.set_vehicle(kind)
	danger.set_vehicle(kind)
	for part: Node in [rig, hud, steering_wheel, danger]:
		RearView.hide_from_mirror(part)


func _hit_camera() -> Camera3D:
	return $XROrigin3D/XRCamera3D if get_viewport().use_xr else $DesktopCamera


## Brille auf oder ab, im Browser auch mitten im Spiel.
func use_camera() -> void:
	_hit_camera().make_current()
	_fade.reparent(_hit_camera(), false)


func strong_hand() -> XRController3D:
	return right_hand if GameSettings.strong_hand_right else left_hand


func forward() -> Vector3:
	return Basis(Vector3.UP, yaw) * Vector3.FORWARD


func velocity() -> Vector3:
	return _heading * speed


## Kurz schwarz, damit man vom Sturz und vom Zurücksetzen nichts Unangenehmes sieht.
func _darken(delta: float) -> void:
	# Wer die stärkste Hilfe gegen Übelkeit eingestellt hat, sieht den Looping nicht kopfüber.
	var loop := race.track.loop_at(distance) if GameSettings.comfort == 2 else null
	var hide := fall_left > 0.0 and fall_left < FALL_TIME - 0.12 or loop != null and fposmod(distance, race.track.length) < loop.to - 6.0
	_dark = move_toward(_dark, 1.0 if hide else 0.0, delta / 0.28)
	_fade.visible = _dark > 0.0
	(_fade.material_override as StandardMaterial3D).albedo_color.a = _dark


func fall(push: Vector3) -> void:
	super(push)
	drift.reset()
	rumble(0.6, 0.5)
	Sounds.play(self, "fall")


func _back_on_track() -> void:
	super()
	yaw = global_rotation.y
	_pitch = 0.0
	_ride = global_position.y
	_climb = 0.0
	_heading = forward()
	_grip = GRIP
	race.say("ABGESTÜRZT!", 1.4)


## Kopf und Hände relativ zum Kart, damit Mitspieler einen winken sehen.
func limbs() -> Array:
	var all := KartModel.default_limbs(vehicle)
	var to_kart := (global_transform * body_tilt()).affine_inverse()
	if get_viewport().use_xr:
		all[0] = to_kart * $XROrigin3D/XRCamera3D.global_transform
	if left_hand.get_has_tracking_data():
		all[1] = to_kart * steering_wheel.shown_hand(left_hand)
	if right_hand.get_has_tracking_data():
		all[2] = to_kart * steering_wheel.shown_hand(right_hand)
	return all


func _tilt() -> float:
	return _pitch


## Neigung des Fahrzeugs gegenüber der Sicht, gedreht um das Lenkrad, damit die Hände am Griff bleiben.
func body_tilt() -> Transform3D:
	_bank = lerpf(_bank, steering_wheel.get_steering() * BANK[mode], 0.08)
	_lift_tilt = lerpf(_lift_tilt, clampf(rise * 0.012, -0.08, 0.08) if mode != Ride.CAR else 0.0, 0.08)
	var lean := race.track.roll_at(distance) * forward().dot(-race.track.frame_at(distance).basis.z) if not race.track.loop_at(distance) else 0.0
	var turn := Basis(Vector3.UP, drift_angle * 0.6) * Basis(Vector3.BACK, _bank + lean) \
		* Basis(Vector3.RIGHT, _pitch - (global_basis.orthonormalized().get_euler().x if not race.track.loop_at(distance) else 0.0) + _lift_tilt)
	return Transform3D(turn, steering_wheel.position - turn * steering_wheel.position)


func take_hit(type := Items.NONE, from: Racer = null) -> bool:
	var counted := super(type, from)
	if counted:
		drift.reset()
		rumble(1.0, 0.4)
	return counted


func boost(seconds := BOOST_TIME) -> void:
	if boost_left < seconds - 0.3:
		Sounds.play(self, "boost", -12.0)
		rumble(0.5, 0.2)
	super(seconds)


func kick(seconds: float) -> void:
	super(seconds)
	Sounds.play(self, "boost", -17.0)
	rumble(0.35, 0.15)


func start_rocket() -> void:
	super()
	drift.reset()
	Sounds.play(self, "rocket", -8.0)
	rumble(0.8, 0.5)
	race.say("RAKETE!\nfährt von selbst", 1.4)


func start_rainbow() -> void:
	super()
	Sounds.play(self, "rainbow", -10.0)
	rumble(0.4, 0.3)


func start_gps() -> void:
	super()
	drift.reset()
	Sounds.play(self, "ready")
	race.say("GPS!\nfährt von selbst", 1.4)


func _on_cut_landing() -> void:
	Sounds.play(self, "stampf", -12.0)
	rumble(0.6, 0.12)


func _on_draft() -> void:
	race.say("WINDSCHATTEN!", 1.0)


## GPS oder Rakete lenkt.
func is_piloted() -> bool:
	return (gps_left > 0.0 or rocket_left > 0.0) and spin_left <= 0.0 and race.can_drive(self)


func _on_ring(ride: Ride, index: int) -> void:
	super(ride, index)
	Sounds.play(self, "ring", -10.0)


func _on_splash() -> void:
	Sounds.play(self, "splash", -14.0)
	rumble(0.5, 0.12)


## Ein- und Auftauchen, sobald die Augen durch die Wasseroberfläche gehen.
func on_dive(_down: bool) -> void:
	Sounds.play(self, "splash", -12.0)
	rumble(0.4, 0.2)


func _on_change(ride: Ride) -> void:
	_stop_drift() # zahlt die Ladung noch aus
	super(ride)
	Sounds.play(self, "morph" if ride else "morph_back", -9.0)
	rumble(0.7, 0.25)
	if finish_place > 0:
		return
	var hint := Ride.HINTS[mode] if _told[mode] < 2 else ""
	_told[mode] += 1
	if vehicle == 1:
		hint = hint.replace("Lenkrad", "Lenker")
	race.say(Ride.NAMES[mode] + ("\n" + hint if hint != "" else ""), 2.4 if hint != "" else 1.1)


func shield() -> void:
	super()
	Sounds.play(self, "item")


func rumble(strength: float, seconds: float) -> void:
	for hand in [left_hand, right_hand]:
		hand.trigger_haptic_pulse("haptic", 0.0, strength, seconds, 0.0)


func _process(real_delta: float) -> void:
	if race == null:
		return
	var delta := minf(real_delta, 0.05)
	_tick_effects(delta)
	hands.update(delta)
	steering_wheel.keyboard_input = _key(KEY_A, KEY_LEFT) - _key(KEY_D, KEY_RIGHT)
	steering_wheel.update(delta, hands.holding_hand)
	steering_wheel.keyboard_lift = _key(KEY_R, KEY_PAGEUP) - _key(KEY_F, KEY_PAGEDOWN)
	steering_wheel.update_lift(delta, mode == Ride.PLANE or mode == Ride.SUB)
	rig.steer = -steering_wheel.angle / steering_wheel.max_angle
	_darken(delta)
	if fall_left > 0.0:
		_fall_step(delta)
	else:
		_update_speed(delta)
		if race.track.loop_at(distance):
			_loop(delta)
		elif cut:
			_ride_cut(delta)
		else:
			_move(delta)
	# Beim eigenen Kart nur sanftes Wackeln: Kreiseln rund um den Kopf wäre unangenehm.
	var t := spin_left / hit_length
	var whip := sin(_trick_turn()) * 0.3 * SHAKE[GameSettings.comfort]
	var tilt := body_tilt() * Transform3D(Basis(Vector3.BACK, whip), Vector3.ZERO)
	_look.transform = tilt
	_show_shadow()
	_shadow.transform = tilt * Toon.at(0, 0.075, 0, Vector3.ZERO, _shadow_size())
	body.visible = rocket_left <= 0.0
	body.transform = tilt * Transform3D(Basis.from_euler(Vector3(sin(t * 19.0) * 0.05, sin(t * 13.0) * 0.12, sin(t * 23.0) * 0.09) * t * SHAKE[GameSettings.comfort]))
	_watch_trick(delta)
	_watch_horn(delta)
	_feel_curb(delta)
	_show_drift(delta)
	_shrink_view()
	danger.update(delta)
	_comfort.update(self, delta)
	RenderingServer.global_shader_parameter_set("road_blur", absf(speed) / 72.0 * ROAD_BLUR[GameSettings.comfort])
	_check_direction(delta)
	if _engine.playing != GameSettings.sound:
		_engine.playing = GameSettings.sound
	_engine.pitch_scale = (0.7 + absf(speed) * 0.05 + _gas * 0.15) * PITCH[mode]
	_hear_air(delta)


## Fahrtwind: erst ab flottem Tempo hörbar. Im Windschatten steigt der Ton, bis der Schub kommt.
func _hear_air(delta: float) -> void:
	if _air.playing != GameSettings.sound:
		_air.playing = GameSettings.sound
	_place_wait -= delta
	var fast := clampf((absf(speed) - 9.0) / 22.0, 0.0, 1.0)
	var pull := draft / DRAFT_TIME
	_air.volume_db = lerpf(_air.volume_db, linear_to_db(maxf((fast * 0.2 + pull * 0.16) * (0.4 if mode == Ride.SUB else 1.0), 0.0005)), 1.0 - exp(-6.0 * delta))
	_air.pitch_scale = lerpf(_air.pitch_scale, 0.75 + fast * 0.45 + pull * 0.5, 1.0 - exp(-5.0 * delta))


## Einen Platz gutgemacht oder verloren
func on_place(better: bool) -> void:
	if better and _place_wait <= 0.0 and race.race_time > 4.0:
		_place_wait = 2.0
		Sounds.play(self, "ready", -17.0)
		rumble(0.35, 0.07)


func _update_speed(delta: float) -> void:
	# Rechter Trigger: Gas, auch während diese Hand ein Item hält. Linker Trigger: Bremse, dann rückwärts.
	var gas := maxf(_key(KEY_W, KEY_UP), right_hand.get_float("trigger"))
	var brake := maxf(_key(KEY_S, KEY_DOWN), left_hand.get_float("trigger"))
	for hand in [left_hand, right_hand]:
		if hand.is_button_pressed("ax_button"):
			brake = 1.0
	_watch_start(gas)
	if not race.can_drive(self):
		gas = 0.0
		brake = 0.0

	_gas = gas
	_hold = move_toward(_hold, TURBO_HOLD if boost_left > 0.0 else KICK_HOLD if kick_left > 0.0 or rainbow_left > 0.0 else 1.0, 1.5 * delta)
	if spin_left > 0.0:
		# Eis nimmt kaum Tempo weg, der Schlag nur etwas, alles andere bremst bis zum Stand.
		speed = move_toward(speed, 10.0 if hit_type == Items.GLOVE and speed > 10.0 else 0.0, (3.0 if hit_type == Items.FROST else 24.0) * delta)
	elif rocket_left > 0.0 and is_piloted():
		speed = move_toward(speed, minf(rocket_pace(), Autopilot.top_speed(self, _turn_limit())), pull(ROCKET_PULL, speed, rocket_pace()) * delta)
	elif boost_left > 0.0 and (brake < 0.3 or is_piloted()): # Bremsen geht vor, sonst trüge ein Turbofeld einen in die nächste Kurve.
		var rush := SpeedClass.boosted(boost_speed) * minf(pace_factor(), 1.0)
		if drift.side != 0:
			# Die ruhigste Komfortstufe dreht langsamer, dort muss es noch etwas gemächlicher sein.
			var held := minf(rush * TURBO_DRIFT, _turn_limit() * 24.0)
			rush = lerpf(rush, held, smoothstep(0.25, 0.5, absf(drift.angle)))
		if is_piloted(): # Auch mit Schub bleibt das GPS in der Kurve auf der Straße.
			rush = minf(rush, Autopilot.top_speed(self, _turn_limit()))
		speed = move_toward(speed, rush, pull(TURBO_PULL, speed, rush) * delta)
	elif gps_left > 0.0 and is_piloted():
		speed = move_toward(speed, minf(_top(), Autopilot.top_speed(self, _turn_limit())), pull(GPS_PULL, speed, _top()) * delta)
	elif brake > 0.05:
		speed = move_toward(speed, -reverse_speed * (brake if speed <= 0.0 else 1.0), (braking * SpeedClass.pace() if speed > 0.0 else _specs.acceleration) * delta)
	elif kick_left > 0.0 and not (cut and cut.kind == Cut.MUD):
		var goal := SpeedClass.boosted(KICK_SPEED) * minf(pace_factor(), 1.0)
		speed = move_toward(speed, goal, pull(KICK_PULL, speed, goal) * delta)
	else:
		var top := _top()
		var target := top * gas if gas > 0.05 else 0.0
		var rate: float = pull(GAS_PULL * _specs.acceleration * (RAINBOW_PULL if rainbow_left > 0.0 else 1.0), speed, top) if target > speed else coasting
		if speed > top:
			rate = 14.0 if not cut else 3.0 if _cut_rush else 34.0
		speed = move_toward(speed, target, rate * delta)


## Daumenstick drücken: hupen.
func _watch_horn(delta: float) -> void:
	_horn_wait -= delta
	var on := Input.is_physical_key_pressed(KEY_H) or (Web.stick_pressed(left_hand) and not Web.in_vr()) or Web.stick_pressed(right_hand)
	if on and not _horn_held and _horn_wait <= 0.0:
		_horn_wait = 0.45
		rumble(0.3, 0.1)
		Net.honk(id)
	_horn_held = on


## B oder Y im Sprung: Kunststück. Dreht nur das Fahrzeug ein wenig, nie die Sicht.
func _watch_trick(delta: float) -> void:
	var held := _drift_pressed()
	_trick_ask = 0.25 if held and not _trick_held else maxf(0.0, _trick_ask - delta)
	_trick_held = held
	if _trick_ask > 0.0 and in_the_air():
		do_trick()


func do_trick() -> void:
	var before := _tricked
	super()
	if _tricked and not before:
		_trick_ask = 0.0
		Sounds.play(self, "rainbow", -14.0)
		rumble(0.5, 0.3)
		race.say("TRICK!", 0.9)


## Die Randsteine rattern in den Händen, der Streifen daneben brummt.
func _feel_curb(delta: float) -> void:
	_curb -= delta
	if _curb > 0.0 or mode != Ride.CAR or cut or fall_left > 0.0 or absf(speed) < 5.0 or absf(lateral) < race.track.road - 0.6:
		return
	_curb = clampf(0.9 / absf(speed), 0.05, 0.14)
	rumble(0.22 if absf(lateral) < race.track.road + 0.5 else 0.12, 0.03)


## Raketenstart: Wer das Gas erst drückt, wenn die 1 steht, schießt los.
func _watch_start(gas: float) -> void:
	if _start_done or not race.started or race.waiting:
		return
	if race.countdown >= 1.0:
		_start_press = -1.0 if gas < 0.3 else race.countdown if _start_press < 0.0 else _start_press
		return
	_start_done = true
	if gas > 0.3 and _start_press > 0.0 and _start_press < 2.0:
		speed = maxf(speed, 8.0)
		kick(START_KICK)
		race.say("RAKETENSTART!", 1.1)


func _top() -> float:
	var top: float = grass_speed if absf(lateral) > race.track.road + 0.5 else _specs.top
	if cut:
		top = Cut.MUD_SPEED if cut.kind == Cut.MUD else _specs.top
	if mode != Ride.CAR:
		top = Ride.TOP[mode] * _specs.top / VEHICLES[0].top
	return top * SpeedClass.pace() * pace_factor()


## Schnellste Drehung der Sicht, Radiant pro Sekunde
func _turn_limit() -> float:
	return deg_to_rad(TURN_LIMIT[GameSettings.comfort])


## Schnellste Drehung bei diesem Tempo: langsam begrenzt der Wendekreis, schnell der Halt der Reifen.
func _turn_at(rolling: float) -> float:
	return minf(minf(rolling / _specs.radius, _specs.grip * SpeedClass.grip() * _hold / maxf(rolling, 1.0)), _turn_limit())


## Lenken, Driften und Rutschen: dreht das Fahrzeug und legt fest, wohin es rollt.
func _steer(delta: float) -> void:
	if is_piloted():
		var aim := Autopilot.aim(self)
		yaw = rotate_toward(yaw, aim, _turn_limit() * delta)
		_heading = Basis(Vector3.UP, aim) * Vector3.FORWARD
		_grip = 4.0
		drift_angle = 0.0
		return
	# An der Bande mit Gas auch im Stand lenken, sonst steckt man frontal fest.
	var rolling := maxf(absf(speed), 6.0 * _gas) if _at_wall else absf(speed)
	var turn := _turn_at(rolling)
	var steering := steering_wheel.get_steering()
	var view := DRIFT_VIEW[GameSettings.comfort]
	var before := drift.angle
	var ended := drift.update(delta, _drift_pressed(), mode == Ride.CAR and spin_left <= 0.0 and not _at_wall and race.can_drive(self),
		steering, speed, race.track.bend_at(distance))
	if ended != Drift.RUNNING:
		_end_drift(ended == Drift.DONE)
	var change := steering * turn * (-1.0 if speed < 0.0 else 1.0) * (0.45 if oil_left > 0.0 else 1.0) * delta
	if drift.side != 0:
		change = drift.turn(steering) * turn * 1.15 * delta
	# Auch im Drift dreht sich die Sicht nie schneller als erlaubt.
	yaw += clampf(change + (drift.angle - before) * view, -_turn_limit() * delta, _turn_limit() * delta)
	drift_angle = drift.angle * (1.0 - view)

	if spin_left > 0.0 and hit_type == Items.FROST:
		_grip = ICE_GRIP
	elif oil_left > 0.0:
		_grip = OIL_GRIP
	else:
		_grip = move_toward(_grip, GRIP, 25.0 * delta) # greift nach dem Rutschen ohne Ruck
	var goal := Basis(Vector3.UP, -drift.angle * view) * forward()
	_heading = goal if _grip >= GRIP else _heading.slerp(goal, 1.0 - exp(-_grip * delta)).normalized()


## Im Looping, in Portalen und auf Abkürzungen wird nicht gedriftet, gesammelte Ladung zahlt sich vorher noch aus.
func _stop_drift() -> void:
	if drift.side != 0:
		_end_drift(true)
		drift.reset()
	drift_angle = 0.0


func _drift_pressed() -> bool:
	return Input.is_physical_key_pressed(KEY_SHIFT) or left_hand.is_button_pressed("by_button") or right_hand.is_button_pressed("by_button")


func _end_drift(clean: bool) -> void:
	var seconds := drift.reward() if clean else 0.0
	drift.charge = 0.0
	if seconds > 0.0:
		kick(seconds)
	elif not clean and not _at_wall and spin_left <= 0.0:
		# Überdreht: Das kostet Schwung.
		speed *= 0.8
		rumble(0.7, 0.25)


## Reifenquietschen, Funken und ein Ruck in den Händen bei jeder neuen Stufe
func _show_drift(delta: float) -> void:
	var on := drift.side != 0
	if _skid.playing != (on and GameSettings.sound):
		_skid.playing = on and GameSettings.sound
	_skid.pitch_scale = 0.9 + absf(drift.angle) * 0.35
	var level := drift.level() if on else 0
	if level > _drift_level:
		Sounds.play(self, "ring", -20.0 + level * 2.0)
		rumble(0.25 + 0.15 * level, 0.08)
	_drift_level = level
	_drift_warn -= delta
	if on and absf(drift.angle) > Drift.WARN and _drift_warn <= 0.0:
		_drift_warn = 0.1
		rumble(0.45, 0.04)
	if on:
		_look.drift(drift.angle, delta, Drift.COLORS[level])


## Vom Blitz geschrumpft: Das ganze Kart wird klein und mit ihm der Abstand der Augen. Dadurch wirkt die Strecke riesig.
## Der Ursprung der Brille selbst bleibt unskaliert, die Größe übernimmt world_scale.
func _shrink_view() -> void:
	if absf(_size - 1.0) < 0.004:
		_size = 1.0
	global_basis = global_basis.orthonormalized().scaled_local(Vector3.ONE * _size)
	var origin: XROrigin3D = $XROrigin3D
	if is_equal_approx(origin.world_scale, _size):
		return
	origin.scale = Vector3.ONE / _size
	origin.world_scale = _size
	for hand in [left_hand, right_hand]:
		hand.get_node("Mesh").scale = Vector3.ONE * _size


func _move(delta: float) -> void:
	var track := race.track
	_steer(delta)
	var before := track.locate_near(global_position, distance)
	var pos := global_position + velocity() * delta + before.frame.basis.x * _shove_step(delta)
	var spot := track.locate_near(pos, distance)
	var limit := track.wall_at(spot.offset) - 0.8
	_at_wall = absf(spot.lateral) > limit and (is_piloted() or not track.is_open(spot.offset, spot.lateral))
	if _at_wall:
		var side := signf(spot.lateral)
		var way := track.mouth_at(spot.offset, side)
		if way and not is_piloted() and mode == Ride.CAR and speed > 0.0:
			var there := way.locate(pos)
			if there.x > -5.0 and there.x < way.length * 0.5 and absf(there.y) < way.half_at(there.x) + 0.6:
				distance += wrapf(spot.offset - before.offset, -track.length / 2.0, track.length / 2.0)
				enter_cut(way, there.x)
				_ride_cut(0.0)
				return
		if track.mouth_at(spot.offset, side, true):
			# Beim Auffahren aus einer Abkürzung sanft hereingleiten
			limit = maxf(limit, absf(spot.lateral) - 5.0 * delta)
		var into := (velocity().normalized()).dot(spot.frame.basis.x * side)
		pos -= spot.frame.basis.x * (spot.lateral - side * limit)
		if into > 0.0 and mode != Ride.CAR:
			# In Luft und Wasser ist der Rand weich: Man gleitet daran entlang.
			rumble(clampf(into, 0.0, 0.3), 0.04)
		elif into > 0.0:
			# Schräg streift man die Bande, frontal bleibt man stehen.
			speed = move_toward(speed, 0.0, minf(4.0 + 90.0 * into * into, 40.0) * delta)
			rumble(clampf(into + 0.2, 0.0, 1.0), 0.05)
		spot = track.locate_near(pos, distance)

	lateral = spot.lateral
	distance += wrapf(spot.offset - before.offset, -track.length / 2.0, track.length / 2.0)
	var slope := track.slope_at(spot.offset)
	var climb := atan(slope) * forward().dot(-spot.frame.basis.z)
	_pitch = lerpf(_pitch, climb, 1.0 - exp(-6.0 * delta))
	_steer_height(delta, clampf(-height, -1.0, 1.0) if is_piloted() else steering_wheel.lift)
	# In Steilkurven liegt die Straße außen höher.
	var lean := track.roll_at(spot.offset)
	pos.y = _smooth_height(spot.frame.origin.y + lateral * sin(lean) + height, slope * velocity().dot(-spot.frame.basis.z) + rise, delta)
	global_transform = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, _pitch if GameSettings.comfort == 0 else 0.0), pos)
	if _over_edge() and not is_piloted():
		fall(velocity() * 0.7 + spot.frame.basis.x * signf(lateral) * 3.0)


## Abkürzung: eigener schmaler Weg neben der Strecke.
func _ride_cut(delta: float) -> void:
	var track := race.track
	_stop_drift()
	if is_piloted():
		var goal := cut.frame_at(cut_s + 7.0).origin - global_position
		yaw = rotate_toward(yaw, atan2(-goal.x, -goal.z), _turn_limit() * delta)
	else:
		var turn := _turn_at(absf(speed))
		yaw += steering_wheel.get_steering() * turn * (-1.0 if speed < 0.0 else 1.0) * delta
	_heading = forward()
	_at_wall = false
	var pos := global_position + velocity() * delta
	var there := cut.locate(pos)
	cut_s = there.x
	var edge := cut.half_at(cut_s) + 0.3
	# An beiden Enden geht der Weg offen in die Fahrbahn über.
	if cut_s >= cut.length or cut_s < -5.0 or absf(there.y) > edge and (cut_s < 2.5 or cut_s > cut.length - 2.5):
		distance = _cut_lap + (cut.to if cut_s > cut.length * 0.5 else cut.from)
		var spot := track.locate_near(pos, distance)
		distance += wrapf(spot.offset - fposmod(distance, track.length), -track.length / 2.0, track.length / 2.0)
		lateral = spot.lateral
		cut = null
		return
	var frame := cut.frame_at(cut_s)
	if absf(there.y) > edge:
		if cut.kind == Cut.MUD or is_piloted():
			pos -= frame.basis.x * (there.y - signf(there.y) * edge)
			speed = move_toward(speed, 0.0, 14.0 * delta * float(not is_piloted()))
			rumble(0.3, 0.05)
		else:
			fall(velocity() * 0.6 + frame.basis.x * signf(there.y) * 3.0)
			return
	if not _follow_cut():
		fall(velocity() * 0.7)
		return
	var slope := cut.slope_at(cut_s)
	_pitch = lerpf(_pitch, atan(slope) * forward().dot(-frame.basis.z), 1.0 - exp(-6.0 * delta))
	pos.y = _smooth_height(frame.origin.y + _cut_height(), slope * velocity().dot(-frame.basis.z), delta) if delta > 0.0 else global_position.y
	global_transform = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, _pitch if GameSettings.comfort == 0 else 0.0), pos)


## Im Looping klebt das Fahrzeug an der Fahrbahn, gelenkt wird quer dazu. Zum Anhalten reicht der Schwung nicht.
func _loop(delta: float) -> void:
	var track := race.track
	var flat := track.loop_at(distance)
	var ahead := atan2(-flat.ahead.x, -flat.ahead.z)
	speed = maxf(speed, SpeedClass.boosted(LOOP_SPEED))
	_stop_drift()
	if not is_piloted():
		yaw += steering_wheel.get_steering() * _turn_at(speed) * delta
	# Zurück in Fahrtrichtung ziehen, damit niemand quer aus dem Looping kommt.
	var off := clampf(angle_difference(ahead, yaw), -0.6, 0.6) * exp(-1.2 * delta)
	yaw = ahead + off
	distance += speed * cos(off) * delta
	var limit := track.wall_at(distance) - 0.8
	lateral = clampf(lateral - speed * sin(off) * delta + _shove_step(delta), -limit, limit)
	_heading = forward()
	_pitch = lerpf(_pitch, 0.0, 1.0 - exp(-6.0 * delta))
	var frame := track.frame_at(distance).translated_local(Vector3(lateral, 0, 0))
	global_transform = Transform3D(frame.basis * Basis(Vector3.UP, off), frame.origin)
	_ride = global_position.y
	_climb = 0.0


## Gedämpfte Feder, die mit dem Steigtempo der Straße mitläuft: kein Nachhinken am Hang, aber weiche Kuppen.
func _smooth_height(road: float, rise: float, delta: float) -> float:
	var stiff := 14.0
	_climb += ((road - _ride) * stiff * stiff + (rise - _climb) * 2.0 * stiff) * delta
	# An Rampen darf die Sicht weiter nachgeben, das nimmt den Knick heraus.
	var give := 0.3 if mode == Ride.JET else 0.06
	_ride = clampf(_ride + _climb * delta, road - give, road + give)
	return _ride


func _key(a: Key, b: Key) -> float:
	return 1.0 if Input.is_physical_key_pressed(a) or Input.is_physical_key_pressed(b) else 0.0


## Hinweis, wenn man länger entgegen der Strecke fährt.
func _check_direction(delta: float) -> void:
	var along := velocity().dot(-race.track.frame_at(distance).basis.z)
	_wrong_way = _wrong_way + delta if along < -3.0 and speed > 0.0 else 0.0
	if _wrong_way > 1.2:
		race.say("Falsche Richtung!", 0.5)
