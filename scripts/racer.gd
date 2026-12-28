class_name Racer
extends Node3D
## Gemeinsames von Spieler und Gegnern: Fortschritt, Treffer, Turbo, Schild, Item.

## Treffer durch eine Gefahr der Strecke, siehe Hazards. Steht hinter allen Items.
const HAZARD := 20
const HIT_TIME := 1.3
const BOOST_TIME := 1.6
const SHIELD_TIME := 6.0
## So lange ist man nach einem Treffer sicher.
const SAFE_TIME := 1.5
## Manche Items wirken anders oder kürzer als das übliche Kreiseln.
const HIT_TIMES := {Items.FROST: 1.9, Items.WHIRL: 1.5, Items.GLOVE: 0.8, HAZARD: 1.0}
## Boxhandschuh: seitliches Tempo, das in einer halben Sekunde abklingt. Vor einer offenen Kante stärker.
const SHOVE := 22.0
const PULL_TIME := 3.0
const PULL_SPEED := 28.5
## Sturz über eine offene Kante, danach geht es in der Streckenmitte weiter.
const FALL_TIME := 1.1
const FALL_SAFE := 2.5
## Sprünge mit dem Jetski: Schwerkraft, und ab welchem Falltempo es beim Landen einen Schub gibt
const FALL_RATE := 15.0
const SPLASH_RATE := 3.0
const RING_BOOST := 1.15
const STATE_SIZE := 13
## Motorräder sind wendig und spritzig, Karts schneller und stabiler.
const VEHICLES: Array[Dictionary] = [
	{name = "Kart", info = "Höchstes Tempo, liegt ruhig", top = 22.0, acceleration = 9.0, radius = 5.0, grip = 24.0},
	{name = "Motorrad", info = "Wendig und spritzig, etwas langsamer", top = 21.4, acceleration = 12.5, radius = 4.0, grip = 28.0},
]

var race: Race
## Spieler: Netzwerk-ID, Bots: negativ.
var id := 1
var speed := 0.0
var lateral := 0.0
## Gefahrene Meter ab der Startlinie, zählt über Runden weiter.
var distance := 0.0
## In Passagen: Meter über der Linie der Strecke und Steigtempo. Auf der Straße 0.
var height := 0.0
var rise := 0.0
var mode := Ride.CAR
var morph: Morph
var _boosted_by := -1
var spin_left := 0.0
var boost_left := 0.0
var shield_left := 0.0
var safe_left := 0.0
var pull_left := 0.0
var fall_left := 0.0
var item := Items.NONE
var finish_place := 0
var title := ""
var vehicle := 0
## Figur (Characters.ALL)
var character := 0
var color := Color(0.95, 0.15, 0.2)
## -1 = kein Team, 0 = Rot, 1 = Blau
var team := -1
var hit_type := Items.NONE
var hit_length := HIT_TIME
var _shove := 0.0
## Schub zur Seite in Metern pro Sekunde, von Böen und Sog
var wind := 0.0
var _fall_push := Vector3.ZERO
## Abkürzung, auf der man gerade fährt, Meter seit ihrem Anfang und die Runde dazu in Metern
var cut: Cut
var cut_s := 0.0
var _cut_lap := 0.0
var _cut_air := false
## Mit Schub in den tiefen Boden gefahren: Der Schwung trägt weiter.
var _cut_rush := false
var _pull: PullBeam
var _effect: HitEffect
var _was_spinning := false
var _roll := 0.0
var _nose := 0.0
var _last_yaw := 0.0
var _look: KartEffects
var _shadow: MeshInstance3D


func setup(p_race: Race, start_distance: float, start_lateral: float) -> void:
	race = p_race
	distance = start_distance
	lateral = start_lateral
	global_transform = race.track.frame_at(distance).translated_local(Vector3(lateral, 0, 0))
	_shadow = Toon.instance(Toon.tube(1.0, 1.0, 0.01), self, Toon.at(0, 0.075, 0, Vector3.ZERO, Vector3(0.95, 1, 1.3)))
	_shadow.material_override = Toon.glow(Color(0, 0, 0, 0.35))
	_look = KartEffects.new()
	add_child(_look)
	_look.setup(vehicle, _hit_camera() != null)
	_last_yaw = global_rotation.y
	morph = Morph.new()
	add_child(morph)
	morph.setup(self, _hit_camera() != null)
	_effect = HitEffect.new()
	add_child(_effect)
	_effect.setup(_hit_camera())


## Nur das eigene Kart zeigt Treffer auch im Blickfeld.
func _hit_camera() -> Camera3D:
	return null


func lap() -> int:
	return maxi(0, floori(distance / race.track.length)) + 1


## true, wenn der Treffer zählt.
func take_hit(type := Items.NONE, from: Racer = null) -> bool:
	if shield_left > 0.0 or spin_left > 0.0 or safe_left > 0.0 or fall_left > 0.0:
		return false
	hit_type = type
	hit_length = HIT_TIMES.get(type, HIT_TIME)
	spin_left = hit_length
	safe_left = hit_length + SAFE_TIME
	boost_left = 0.0
	pull_left = 0.0
	if type == Items.GLOVE:
		var gap := lateral - from.lateral if from else 0.0
		var side := signf(gap) if absf(gap) > 0.3 else (1.0 if id % 2 == 0 else -1.0)
		_shove = side * SHOVE * (1.5 if race.track.is_open(distance, side) else 1.0)
	return true


func boost(seconds := BOOST_TIME) -> void:
	boost_left = maxf(boost_left, seconds)


func shield() -> void:
	shield_left = SHIELD_TIME


## Magnet: zieht zum Vordermann. Ist keiner da, gibt es wenigstens einen Schub.
func pull() -> void:
	if race.next_racer(self, false):
		pull_left = PULL_TIME
	else:
		boost()


func velocity() -> Vector3:
	return -global_basis.z * speed


# --- Abkürzungen ---

func enter_cut(which: Cut, s: float) -> void:
	cut = which
	cut_s = s
	_cut_lap = distance - fposmod(distance, race.track.length)
	_cut_air = false
	_cut_rush = false


## Fortschritt auf der Abkürzung. Über der Lücke fliegt nur, wer schnell genug ist. false = abgestürzt.
func _follow_cut() -> bool:
	distance = _cut_lap + cut.offset_at(cut_s)
	lateral = cut.side * (race.track.wall + 4.0)
	height = 0.0
	if boost_left > 0.0:
		_cut_rush = true
	if cut.in_gap(cut_s):
		if not _cut_air and speed < Cut.LEAP_SPEED:
			return false
		_cut_air = true
	else:
		_cut_air = false
	return true


## Höhe über dem Weg: Rampe und Sprung.
func _cut_height() -> float:
	return cut.leap_height(cut_s) if cut.kind == Cut.LEAP and (speed >= Cut.LEAP_SPEED or cut_s < cut.gap_from()) else 0.0


# --- Abgrund ---

## Weiter außen als die Straße reicht und dort steht keine Bande?
func _over_edge() -> bool:
	return absf(lateral) > race.track.wall + 0.4 and race.track.is_open(distance, lateral)


func fall(push: Vector3) -> void:
	fall_left = FALL_TIME
	_fall_push = push
	for left in ["spin_left", "boost_left", "pull_left", "_shove", "speed"]:
		set(left, 0.0)


func _fall_step(delta: float) -> void:
	fall_left = maxf(0.0, fall_left - delta)
	_fall_push *= exp(-1.5 * delta)
	global_position += (_fall_push + Vector3.DOWN * 16.0 * (FALL_TIME - fall_left)) * delta
	if fall_left <= 0.0:
		_back_on_track()


func _back_on_track() -> void:
	if cut:
		distance = _cut_lap + cut.from - 5.0
		cut = null
	lateral = 0.0
	speed = 0.0
	height = 0.0
	rise = 0.0
	safe_left = FALL_SAFE
	var frame := race.track.frame_at(distance)
	frame.basis = frame.basis * Basis(Vector3.RIGHT, atan(race.track.slope_at(distance)))
	global_transform = frame


## Weg zur Seite in diesem Bild, nach einem Schlag mit dem Boxhandschuh.
func _shove_step(delta: float) -> float:
	var step := (_shove + wind) * delta
	_shove = move_toward(_shove, 0.0, SHOVE * 2.0 * delta)
	return step


## Zustand für Mitspieler, Gegenstück ist RemoteRacer.receive().
func make_state() -> PackedFloat32Array:
	var turn := global_basis.get_euler()
	var pos := global_position
	var state := PackedFloat32Array([pos.x, pos.y, pos.z, _tilt(), turn.y, speed, distance, lateral, spin_left, boost_left, shield_left, hit_type, pull_left])
	for limb: Transform3D in limbs():
		var angles := limb.basis.get_euler()
		state.append_array([limb.origin.x, limb.origin.y, limb.origin.z, angles.x, angles.y, angles.z])
	return state


func limbs() -> Array:
	return []


## Neigung des Fahrzeugs am Hang
func _tilt() -> float:
	return global_basis.get_euler().x


func _tick_effects(delta: float) -> void:
	_count_down_effects(delta)
	if race.on_boost_pad(self):
		boost()
	_take_ring()


# --- Passagen ---

## Ringe und schwimmende Turbofelder
func _take_ring() -> void:
	var ride := race.track.ride_at(distance)
	var found := ride.boost_at(fposmod(distance, race.track.length), lateral, height) if ride else -1
	if found >= 0 and found != _boosted_by:
		boost(RING_BOOST)
		_on_ring(ride, found)
	_boosted_by = found


func _on_ring(ride: Ride, index: int) -> void:
	race.world.pulse(ride, index)


## Wechselt am Portal die Gestalt und führt die Höhe. lift: -1 (runter) bis 1 (hoch), zählt nur im Flugzeug und U-Boot.
func _steer_height(delta: float, lift: float) -> void:
	var ride := race.track.ride_at(distance)
	var now := ride.mode if ride else Ride.CAR
	if now != mode:
		mode = now
		_on_change(ride)
	if ride == null:
		height = move_toward(height, 0.0, 6.0 * delta)
		rise = 0.0
	elif ride.steers_height():
		var room := race.track.room_at(distance)
		var goal := clampf(lift, -1.0, 1.0) * Ride.CLIMB[mode]
		# Kurz vor der Grenze sanft auslaufen.
		goal = clampf(goal, minf(0.0, (-room.x - height) * 2.5), maxf(0.0, (room.y - height) * 2.5))
		rise = lerpf(rise, goal, 1.0 - exp(-delta / 0.2))
		var before := height
		height = clampf(height + rise * delta, -room.x, room.y)
		if height != before + rise * delta:
			rise = (height - before) / maxf(delta, 0.001)
	else:
		_jump(delta, ride)


## Jetski: über die Rampe hoch, dann im Bogen durch die Luft.
func _jump(delta: float, ride: Ride) -> void:
	var ground := ride.ramp_height(fposmod(distance, race.track.length), lateral)
	rise -= FALL_RATE * delta
	height += rise * delta
	if height > ground:
		return
	if rise < -SPLASH_RATE and ground <= 0.0:
		boost(0.8)
		morph.splash(1.0)
		_on_splash()
	# Wer seitlich auffährt, wird zügig angehoben statt hochgerissen.
	height = move_toward(height, ground, maxf(8.0, 0.28 * absf(speed)) * delta) if ground > 0.0 else 0.0
	# Oben an der Kante bleibt der Schwung der Rampe erhalten.
	rise = Ride.RAMP.y / Ride.RAMP.x * absf(speed) if ground > 0.0 else 0.0


func _on_change(_ride: Ride) -> void:
	morph.change(mode)


func _on_splash() -> void:
	pass


## Schatten nur, wo es dicht darunter einen Boden gibt.
func _show_shadow() -> void:
	_shadow.visible = mode == Ride.CAR or (mode == Ride.JET and height < 0.3)


func _count_down_effects(delta: float) -> void:
	if spin_left > 0.0 and not _was_spinning:
		_effect.start(hit_type, hit_length)
	_was_spinning = spin_left > 0.0
	spin_left = maxf(0.0, spin_left - delta)
	boost_left = maxf(0.0, boost_left - delta)
	shield_left = maxf(0.0, shield_left - delta)
	safe_left = maxf(0.0, safe_left - delta)
	pull_left = maxf(0.0, pull_left - delta)
	if pull_left > 0.0 or _pull:
		_show_pull()
	_look.show_boost(boost_left > 0.0 or pull_left > 0.0)
	_look.show_shield(shield_left > 0.0)


func _show_pull() -> void:
	if _pull == null:
		_pull = PullBeam.new()
		add_child(_pull)
	var ahead := race.next_racer(self, false) if pull_left > 0.0 else null
	# Angekommen: Magnet aus, sonst klebt man am Vordermann.
	if ahead == null or ahead.distance - distance < 3.5:
		pull_left = 0.0
		ahead = null
	_pull.point_to(ahead)


## Fremde Fahrzeuge: in Kurven neigen, bei Treffern je nach Item kreiseln, rutschen, fliegen oder kippen.
func _animate(model: Node3D, delta: float, extra_yaw := 0.0) -> void:
	var rate := angle_difference(_last_yaw, global_rotation.y) / maxf(delta, 0.001)
	_last_yaw = global_rotation.y
	# Motorräder legen sich in die Kurve, Karts wanken leicht nach außen.
	var goal := clampf(rate * 0.45, -0.6, 0.6) if vehicle == 1 else clampf(rate * -0.06, -0.08, 0.08)
	if mode != Ride.CAR:
		goal = clampf(rate * 0.55, -0.75, 0.75) if mode == Ride.PLANE else clampf(rate * 0.3, -0.4, 0.4)
	_nose = lerpf(_nose, clampf(rise * 0.055, -0.45, 0.45) if mode != Ride.CAR else 0.0, 1.0 - exp(-7.0 * delta))
	var sway := sin(Time.get_ticks_msec() * 0.0045 + id * 1.7) if mode != Ride.CAR else 0.0
	_roll = lerpf(_roll, goal, 1.0 - exp(-7.0 * delta))
	var t := spin_left / hit_length
	model.position.y = 0.0
	model.scale = Vector3.ONE
	match hit_type if t > 0.0 else -2:
		Items.FROST:
			model.rotation = Vector3(0, sin(t * PI * 3.0) * 0.5 + extra_yaw, 0)
			return
		Items.WHIRL:
			model.rotation = Vector3(sin(t * 17.0) * 0.2, TAU * 3.0 * t, sin(t * 13.0) * 0.25)
			model.position.y = sin(t * PI) * 1.9
			return
		Items.GLOVE:
			model.rotation = Vector3(0, extra_yaw, -signf(_shove) * sin(t * PI) * 0.5)
			model.position.y = sin(t * PI) * 0.35
			return
	model.rotation = Vector3(_nose, TAU * 2.0 * t * t + extra_yaw, _roll + sin(t * 26.0) * 0.16 * t + sway * 0.05)
	model.position.y = absf(sin(t * PI * 2.5)) * 0.55 * t + (sway * 0.1 if mode != Ride.JET else maxf(sway, 0.0) * 0.08)
	var squash := sin(t * PI * 5.0) * 0.14 * t
	model.scale = Vector3(1.0 - squash * 0.5, 1.0 + squash, 1.0 - squash * 0.5)
