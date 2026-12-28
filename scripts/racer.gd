class_name Racer
extends Node3D
## Gemeinsames von Spieler und Gegnern: Fortschritt, Treffer, Items und ihre Wirkung, Windschatten.

## Treffer durch eine Gefahr der Strecke, siehe Hazards. Steht hinter allen Items.
const HAZARD := 30
const HIT_TIME := 1.3
const BOOST_TIME := 1.6
const SHIELD_TIME := 5.0
## So lange ist man nach einem Treffer sicher.
const SAFE_TIME := 1.5
## Manche Items wirken anders oder kürzer als das übliche Kreiseln.
const HIT_TIMES := {Items.FROST: 1.9, Items.WHIRL: 1.5, Items.GLOVE: 0.8, Items.HOMING: 1.5, Items.DYNAMITE: 1.5, Items.RAINBOW: 1.0, Items.ROCKET: 1.0, HAZARD: 1.0}
## Boxhandschuh: seitliches Tempo, das in einer halben Sekunde abklingt. Vor einer offenen Kante stärker.
const SHOVE := 22.0
## Kleiner Schub nach Drift und Windschatten
const KICK_SPEED := 26.0
## Rakete: Dauer und Tempo, wenn man als Zweiter oder als Letzter zündet
const ROCKET_TIME := Vector2(1.6, 4.5)
const ROCKET_SPEED := Vector2(32.0, 46.0)
const RAINBOW_TIME := 7.0
const RAINBOW_PACE := 1.25
const GPS_TIME := 5.0
## Vom Blitz getroffen: halb so groß und halb so schnell
const SHRINK_TIME := 5.0
const SHRINK := 0.5
## Ölspur: so lange wirkt sie nach dem Verlassen nach, und so viel Tempo bleibt
const OIL_TIME := 0.4
const OIL_PACE := 0.6
## Windschatten: Sekunden bis zum Schub, seine Dauer, Abstand zum Vordermann und erlaubter Versatz
const DRAFT_TIME := 4.0
const DRAFT_KICK := 2.0
const DRAFT_REACH := Vector2(1.8, 13.0)
const DRAFT_WIDTH := 1.3
const DRAFT_SPEED := 12.0
## Sturz über eine offene Kante, danach geht es in der Streckenmitte weiter.
const FALL_TIME := 1.1
const FALL_SAFE := 2.5
## Sprünge mit dem Jetski: Schwerkraft, und ab welchem Falltempo es beim Landen einen Schub gibt
const FALL_RATE := 15.0
const SPLASH_RATE := 3.0
const RING_BOOST := 1.15
const STATE_SIZE := 21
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
var kick_left := 0.0
var rocket_left := 0.0
var rocket_speed := 0.0
var rainbow_left := 0.0
var gps_left := 0.0
var shrink_left := 0.0
var oil_left := 0.0
var fall_left := 0.0
## Zwei Plätze: benutzen lässt sich nur der erste, der zweite rückt nach.
var item := Items.NONE
var item_next := Items.NONE
## Wie oft sich das erste Item noch benutzen lässt
var item_uses := 0
## Fährt gerade im Windschatten von ... und wie lange schon
var draft_of: Racer
var draft := 0.0
## Driftwinkel, positiv = nach links gedreht
var drift_angle := 0.0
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
var _effect: HitEffect
var _was_spinning := false
var _roll := 0.0
var _nose := 0.0
var _last_yaw := 0.0
var _look: KartEffects
var _power: PowerLook
var _size := 1.0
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
	_power = PowerLook.new()
	add_child(_power)
	_power.setup(self, _hit_camera() != null)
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
	if untouchable() or fall_left > 0.0:
		return false
	if shield_left > 0.0:
		# Die Blase fängt genau einen Treffer ab.
		shield_left = 0.0
		safe_left = maxf(safe_left, 0.6)
		return false
	if type == Items.CLOUD:
		shrink_left = SHRINK_TIME
		boost_left = 0.0
		kick_left = 0.0
		return true
	if spin_left > 0.0 or safe_left > 0.0:
		return false
	hit_type = type
	hit_length = HIT_TIMES.get(type, HIT_TIME)
	spin_left = hit_length
	safe_left = hit_length + SAFE_TIME
	boost_left = 0.0
	kick_left = 0.0
	gps_left = 0.0
	if type == Items.GLOVE:
		var gap := lateral - from.lateral if from else 0.0
		var side := signf(gap) if absf(gap) > 0.3 else (1.0 if id % 2 == 0 else -1.0)
		_shove = side * SHOVE * (1.5 if race.track.is_open(distance, side) else 1.0)
	return true


func boost(seconds := BOOST_TIME) -> void:
	boost_left = maxf(boost_left, seconds)


func shield() -> void:
	shield_left = SHIELD_TIME


## Kleiner Schub, schwächer als ein Turbo.
func kick(seconds: float) -> void:
	kick_left = maxf(kick_left, seconds)


## Je weiter hinten, desto länger und schneller fliegt die Rakete.
func start_rocket() -> void:
	var behind := clampf(float(race.place_of(self) - 2) / maxf(race.racers.size() - 2, 1.0), 0.0, 1.0)
	rocket_left = lerpf(ROCKET_TIME.x, ROCKET_TIME.y, behind)
	rocket_speed = lerpf(ROCKET_SPEED.x, ROCKET_SPEED.y, behind)
	gps_left = 0.0
	shrink_left = 0.0


func start_rainbow() -> void:
	rainbow_left = RAINBOW_TIME
	shrink_left = 0.0


func start_gps() -> void:
	gps_left = GPS_TIME


## Als Rakete und mit Regenbogen kann einem nichts passieren, und wer einen berührt, bleibt stehen.
func untouchable() -> bool:
	return rocket_left > 0.0 or rainbow_left > 0.0


## Tempo der Rakete, 0 wenn keine läuft. Am Ende läuft sie sanft aus.
func rocket_pace() -> float:
	return lerpf(KICK_SPEED, rocket_speed, smoothstep(0.0, 0.6, rocket_left)) if rocket_left > 0.0 else 0.0


## Bremst oder beschleunigt das normale Höchsttempo.
func pace_factor() -> float:
	return (RAINBOW_PACE if rainbow_left > 0.0 else 1.0) * (SHRINK if shrink_left > 0.0 else 1.0) * (OIL_PACE if oil_left > 0.0 else 1.0)


# --- Items ---

## false, wenn beide Plätze belegt sind.
func give(type: int, uses := 0) -> bool:
	if type == Items.NONE or item_next != Items.NONE:
		return false
	if item == Items.NONE:
		item = type
		item_uses = uses if uses > 0 else Items.uses_of(type)
	else:
		item_next = type
	return true


## Einmal benutzt. Ist das Item verbraucht, rückt das zweite nach.
func spend() -> void:
	item_uses -= 1
	if item_uses <= 0:
		drop_item()


func drop_item() -> void:
	item = item_next
	item_next = Items.NONE
	item_uses = Items.uses_of(item)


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
		if not _cut_air and not _can_leap():
			return false
		_cut_air = true
	else:
		_cut_air = false
	return true


## Tempo für den Sprung. GPS und Rakete, noch auf dem Weg gezündet, bringen einen sicher hinüber.
func _can_leap() -> bool:
	return speed >= Cut.LEAP_SPEED or _cut_air or gps_left > 0.0 or rocket_left > 0.0


## Höhe über dem Weg: Rampe und Sprung.
func _cut_height() -> float:
	return cut.leap_height(cut_s) if cut.kind == Cut.LEAP and (_can_leap() or cut_s < cut.gap_from()) else 0.0


# --- Abgrund ---

## Weiter außen als die Straße reicht und dort steht keine Bande?
func _over_edge() -> bool:
	return absf(lateral) > race.track.wall + 0.4 and race.track.is_open(distance, lateral)


func fall(push: Vector3) -> void:
	fall_left = FALL_TIME
	_fall_push = push
	for left in ["spin_left", "boost_left", "kick_left", "rocket_left", "gps_left", "draft", "_shove", "speed"]:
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
	var turn := global_basis.orthonormalized().get_euler()
	var pos := global_position
	var state := PackedFloat32Array([pos.x, pos.y, pos.z, _tilt(), turn.y, speed, distance, lateral, spin_left, boost_left, shield_left, hit_type,
		kick_left, rocket_left, rainbow_left, gps_left, shrink_left, oil_left, item, item_next, drift_angle])
	for limb: Transform3D in limbs():
		var angles := limb.basis.orthonormalized().get_euler()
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
	# Oben angekommen: Eine Rakete soll aufholen, nicht davonfliegen.
	if rocket_left > 0.7 and race.place_of(self) == 1:
		rocket_left = 0.7
	if shield_left <= 0.0 and not untouchable() and race.is_oily(self):
		oil_left = OIL_TIME
	_draft_step(delta)


# --- Windschatten ---

func _draft_step(delta: float) -> void:
	draft_of = _draft_leader()
	if draft_of == null:
		# Ein kurzer Schlenker kostet etwas, nicht gleich alles.
		draft = maxf(0.0, draft - 2.5 * delta)
		return
	draft += delta
	if draft >= DRAFT_TIME:
		draft = 0.0
		kick(DRAFT_KICK)
		_on_draft()


func _draft_leader() -> Racer:
	if speed < DRAFT_SPEED or spin_left > 0.0 or boost_left > 0.0 or kick_left > 0.0 or rocket_left > 0.0 or not race.can_drive(self):
		return null
	for other in race.racers:
		# Auch wer überrundet ist, gibt Windschatten.
		var gap := wrapf(other.distance - distance, -race.track.length / 2.0, race.track.length / 2.0)
		if other != self and gap > DRAFT_REACH.x and gap < DRAFT_REACH.y and absf(other.lateral - lateral) < DRAFT_WIDTH \
				and other.speed > DRAFT_SPEED and absf(other.height - height) < 1.5 and other.fall_left <= 0.0:
			return other
	return null


func _on_draft() -> void:
	pass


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
	kick_left = maxf(0.0, kick_left - delta)
	rocket_left = maxf(0.0, rocket_left - delta)
	rainbow_left = maxf(0.0, rainbow_left - delta)
	gps_left = maxf(0.0, gps_left - delta)
	shrink_left = maxf(0.0, shrink_left - delta)
	oil_left = maxf(0.0, oil_left - delta)
	_size = lerpf(_size, SHRINK if shrink_left > 0.0 else 1.0, 1.0 - exp(-9.0 * delta))
	_look.show_boost(boost_left > 0.0 or kick_left > 0.0)
	_look.show_shield(shield_left > 0.0)


## Fremde Fahrzeuge nach einem Blitz: Nur das Aussehen schrumpft, die Lage bleibt.
func _show_size(model: Node3D) -> void:
	model.scale *= _size
	_look.scale = Vector3.ONE * _size
	_shadow.scale = Vector3(0.95, 1, 1.3) * _size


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
