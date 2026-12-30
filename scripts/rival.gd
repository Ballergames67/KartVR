class_name Rival
extends Racer
## Computergegner. Fährt Ideallinie, sammelt Boxen und Turbofelder, weicht aus und wirft gezielt.
## Wie gut er das macht, hängt von der Stufe ab.

## speed: Tempo vom langsamsten zum schnellsten Gegner. catch_up/wait: Gummiband hinter/vor den Spielern.
## corner: Tempoverlust in Kurven. item: Wartezeit bis zum Einsatz. miss: Streuung beim Werfen. dodge: Ausweichen. rings: Anteil der Ringe und Rampen, die einer mitnimmt.
const LEVELS: Array[Dictionary] = [
	{name = "Leicht", speed = Vector2(15.6, 18.0), catch_up = 2.5, wait = 3.5, corner = 70.0, item = Vector2(6, 12), miss = 0.35, dodge = 0.2, pads = false, rings = 0.12, cuts = 0.0},
	{name = "Mittel", speed = Vector2(18.0, 20.2), catch_up = 2.5, wait = 2.5, corner = 55.0, item = Vector2(3, 7), miss = 0.15, dodge = 0.6, pads = true, rings = 0.35, cuts = 0.12},
	{name = "Schwer", speed = Vector2(20.6, 22.4), catch_up = 3.5, wait = 0.8, corner = 40.0, item = Vector2(1.5, 4), miss = 0.05, dodge = 0.95, pads = true, rings = 0.6, cuts = 0.35},
]

var top_speed := 20.0
var skill: Dictionary
## Schneller unterwegs verlieren auch die Gegner in Kurven mehr.
var _corner := 1.0
var _habit := 0.0       ## eigene Vorliebe für eine Fahrbahnseite
var _lane := 0.0
## Ziel über der Linie, in Flugzeug und U-Boot
var _level := 0.0
var _think := 0.0
var _item_wait := 0.0
var _lean := 0.0
var _drift_time := 0.0
var _model: Node3D
var _passed: Cut
var _started := false
var _jumped := false
var _cut_start := Vector3.ZERO
var _horn_ready := 0.0 ## Rennzeit, ab der wieder gehupt wird


## index zählt von 0 (vorne am Start) bis count - 1.
func setup_rival(index: int, count: int, color: Color, number: int) -> void:
	skill = LEVELS[Net.level]
	# Die Langsamen starten vorn, sonst ist das Feld nach einer Kurve weg.
	top_speed = lerpf(skill.speed.x, skill.speed.y, (index + 0.5) / count) * SpeedClass.pace()
	_corner = SpeedClass.pace() ** 2
	_habit = (fmod(index * 0.618, 1.0) - 0.5) * race.track.road
	_lane = lateral
	_think = index * 0.03
	_model = KartModel.create(self, color, number, true, vehicle, character)
	morph.attach(_model, _model)


func _process(real_delta: float) -> void:
	if race == null:
		return
	var delta := minf(real_delta, 0.05)
	_tick_effects(delta)
	if fall_left > 0.0:
		_fall_step(delta)
		_model.rotation.z -= 2.5 * delta
		return
	var track := race.track
	var target := 0.0
	if not _started and race.can_drive(self):
		_started = true
		if randf() < skill.dodge * 0.5:
			kick(randf_range(0.4, 0.9))
	if race.can_drive(self) or finish_place > 0:
		var gap := _rubber_band()
		target = top_speed + clampf(gap * 0.05, -skill.wait, skill.catch_up) * SpeedClass.pace()
		target *= Ride.PACE[mode]
		target -= absf(track.bend_at(distance + 9.0)) * skill.corner * _corner * (1.0 if mode == Ride.CAR else 0.5)
		if finish_place > 0:
			target = 12.0
		elif rocket_left > 0.0:
			target = rocket_pace()
		elif boost_left > 0.0:
			target = SpeedClass.boosted(30.0) * minf(pace_factor(), 1.0)
		elif gps_left > 0.0:
			target = maxf(target, VEHICLES[vehicle].top * SpeedClass.pace())
		elif kick_left > 0.0:
			target = maxf(target, SpeedClass.boosted(KICK_SPEED - 1.0)) * minf(pace_factor(), 1.0)
		else:
			target *= pace_factor()
	var rate := 26.0
	if rocket_left > 0.0:
		rate = pull(ROCKET_PULL, speed, target)
	elif target > speed:
		rate = pull(TURBO_PULL if boost_left > 0.0 else KICK_PULL if kick_left > 0.0 else GAS_PULL * 9.0 * (RAINBOW_PULL if rainbow_left > 0.0 else 1.0), speed, target)
	if spin_left > 0.0:
		rate = 26.0 # Ein Treffer bremst Gegner so hart wie den Spieler.
		target = minf(speed, 10.0) if hit_type == Items.GLOVE else 0.0
		if hit_type == Items.FROST:
			rate = 3.0
	if cut and cut.kind == Cut.MUD and boost_left <= 0.0 and not _cut_rush:
		target = minf(target, Cut.MUD_SPEED * SpeedClass.pace())
	speed = move_toward(speed, target, rate * delta)
	if cut:
		_ride_cut(delta)
		_use_item(delta)
		return
	_look_for_cut()
	if cut:
		return
	# Innen in der Kurve ist der Weg kürzer.
	distance += speed * delta / maxf(0.5, 1.0 + track.bend_at(distance) * lateral)

	_think -= delta
	if _think <= 0.0:
		_think = 0.25
		_lane = _choose_lane()
		_maybe_honk()
	var before := lateral
	if spin_left <= 0.0:
		lateral = move_toward(lateral, _lane, (4.5 if mode == Ride.CAR else 7.0) * (0.35 if oil_left > 0.0 else 1.0) * delta * clampf(speed / 10.0, 0.0, 1.0))
	lateral += _shove_step(delta)
	if _over_edge() and gps_left <= 0.0 and rocket_left <= 0.0:
		fall(velocity() * 0.7 + global_basis.x * signf(lateral) * 4.0)
		return
	if not track.is_open(distance, lateral) or gps_left > 0.0 or rocket_left > 0.0:
		var wide := track.wall_at(distance) - 0.8
		lateral = clampf(lateral, -wide, wide)
	_steer_height(delta, (_level - height) / 1.2)
	_maybe_trick()
	_show_shadow()
	_lean = lerpf(_lean, clampf((lateral - before) / maxf(delta, 0.001) / 14.0, -0.4, 0.4), 1.0 - exp(-8.0 * delta))

	var frame := track.frame_at(distance).translated_local(Vector3(lateral, height, 0))
	frame.basis = frame.basis * Basis(Vector3.RIGHT, atan(track.slope_at(distance)))
	global_transform = frame
	_drift_step(delta)
	_animate(_model, delta, drift_angle - _lean)
	_show_size(_model)
	_look.drift(drift_angle, delta, Drift.COLORS[1])
	_use_item(delta)


## Abstand zu dem Mitspieler, an dem sich dieser Gegner ausrichtet: die einen am Vordersten, die anderen am Nächsten.
## So fährt auch weiter hinten im Feld niemand allein.
func _rubber_band() -> float:
	var gap := race.lead_distance - distance
	if id % 2 == 0:
		for way in race.human_ways:
			if absf(way - distance) < absf(gap):
				gap = way - distance
	return gap


## Gute Gegner kennen die Abkürzungen. Über Lücken und durch tiefen Boden fahren sie nur mit Schub.
func _look_for_cut() -> void:
	if mode != Ride.CAR or spin_left > 0.0 or finish_place > 0 or gps_left > 0.0 or rocket_left > 0.0:
		return
	for way in race.track.cuts:
		var ahead := way.from - fposmod(distance, race.track.length)
		if _passed == way and ahead < -20.0:
			_passed = null # In der nächsten Runde wird neu überlegt.
		if ahead > 0.5 or ahead < -1.5 or _passed == way:
			continue
		_passed = way
		if randf() > skill.cuts or way.kind != Cut.LEDGE and boost_left < 0.5:
			return
		_cut_start = global_position
		enter_cut(way, 0.0)


func _ride_cut(delta: float) -> void:
	_passed = null
	# Wer springt, hält den Schwung bis hinter die Lücke.
	if cut.kind == Cut.LEAP and cut_s < cut.gap_from() + Cut.GAP:
		speed = maxf(speed, SpeedClass.boosted(Cut.LEAP_SPEED + 2.0))
	cut_s += speed * delta
	if cut_s >= cut.length:
		distance = _cut_lap + cut.to
		lateral = cut.side * (race.track.wall_at(cut.to) - 0.9)
		_lane = lateral
		cut = null
		return
	if not _follow_cut():
		fall(velocity() * 0.7)
		return
	_maybe_trick()
	var frame := cut.frame_at(cut_s)
	frame.origin.y += _cut_height()
	frame.basis = frame.basis * Basis(Vector3.RIGHT, atan(cut.slope_at(cut_s)))
	frame.origin = _cut_start.lerp(frame.origin, smoothstep(0.0, 14.0, cut_s))
	global_transform = frame
	_animate(_model, delta)
	_show_size(_model)


## Wem jemand direkt vor der Nase herumfährt, der hupt ab und zu.
func _maybe_honk() -> void:
	if race.race_time < _horn_ready or finish_place > 0 or speed < 8.0 or randf() > 0.12:
		return
	for other in race.racers:
		var gap := other.distance - distance
		if other != self and gap > 2.0 and gap < 7.0 and absf(other.lateral - lateral) < 1.8:
			_horn_ready = race.race_time + randf_range(12.0, 30.0)
			Net.honk(id)
			return


## Einmal je Sprung überlegen: Je besser der Gegner, desto öfter gelingt ein Kunststück.
func _maybe_trick() -> void:
	if not in_the_air():
		_jumped = false
	elif not _jumped:
		_jumped = true
		if randf() < skill.dodge * 0.7:
			do_trick()


## Lange Kurven driften die Gegner auch. Je besser sie sind, desto öfter springt am Ende ein Schub heraus.
func _drift_step(delta: float) -> void:
	var bend := race.track.bend_at(distance + 2.0)
	var on := absf(bend) > 0.022 and speed > 13.0 and mode == Ride.CAR and spin_left <= 0.0 and gps_left <= 0.0 and rocket_left <= 0.0
	drift_angle = lerpf(drift_angle, signf(bend) * 0.38 if on and _drift_time > 0.3 else 0.0, 1.0 - exp(-5.0 * delta))
	if on:
		_drift_time += delta
		return
	if _drift_time > 1.2 and spin_left <= 0.0 and mode == Ride.CAR and randf() < skill.dodge * 0.6:
		kick(clampf(_drift_time * 0.35, 0.4, 1.0))
	_drift_time = 0.0


func _choose_lane() -> float:
	var track := race.track
	var limit := minf(track.road - 1.2, track.wall_at(distance + 5.0) - 1.0)
	# Ideallinie: vor der Kurve nach innen ziehen.
	var lane := _habit - track.bend_at(distance + 14.0) * 70.0
	var here := fposmod(distance, track.length)
	var ride := track.ride_at(distance + 6.0)
	_level = 0.0
	if ride:
		limit = track.wall_at(distance + 5.0) - 1.6
		lane = _choose_flight(ride, here, lane)
	if item_next == Items.NONE:
		for row: float in track.spec.rows:
			var ahead := fposmod(row * track.length - here, track.length)
			if ahead < 32.0:
				var spot := race.nearest_box(row, Vector2(lane, _level))
				lane = spot.x
				_level = spot.y
	if skill.pads:
		for pad: Vector2 in track.spec.pads:
			if ride == null and fposmod(pad.x * track.length - here, track.length) < 26.0:
				lane = pad.y
	# Karts, Öl und Dynamit direkt voraus umfahren.
	for other in race.racers:
		var ahead := other.distance - distance
		if other != self and ahead > 0.5 and ahead < 9.0 and other.speed < speed + 1.0 and absf(other.lateral - lane) < 1.9:
			lane = other.lateral + (2.4 if lane >= other.lateral else -2.4)
	for spot in race.dangers_on_road(self, 24.0):
		if randf() < skill.dodge and absf(spot.x - lane) < spot.y:
			lane = spot.x + (spot.y + 0.4) * (1.0 if lane >= spot.x else -1.0)
	if ride == null:
		lane = race.hazards.free_lane(self, lane, limit, 0.55 + skill.dodge * 0.45)
	return clampf(lane, -limit, limit)


## In Passagen: jeder hält seine eigene Höhe und steuert einen Teil der Ringe, Rampen und Felder an.
func _choose_flight(ride: Ride, here: float, lane: float) -> float:
	var way := sin(distance * 0.021 + id * 2.3)
	var room := race.track.room_at(distance + 10.0)
	_level = way * (room.y if way > 0.0 else room.x) * 0.6
	lane = clampf(lane + sin(distance * 0.027 + id * 1.3) * ride.half * 0.45, -ride.half, ride.half)
	var spots: Array[Vector3] = []
	spots.append_array(ride.rings)
	for pad in ride.pads + ride.ramps:
		spots.append(Vector3(pad.x, pad.y, 0.0))
	for i in spots.size():
		var ahead := spots[i].x - here
		if ahead < 0.5 or ahead > 30.0 or fposmod(id * 0.618 + i * 0.377 + lap() * 0.21, 1.0) > skill.rings:
			continue
		_level = spots[i].z
		return spots[i].y
	return lane


func _use_item(delta: float) -> void:
	if item == Items.NONE:
		_item_wait = randf_range(skill.item.x, skill.item.y)
		return
	_item_wait -= delta
	if _item_wait > 0.0 or spin_left > 0.0 or finish_place > 0 or untouchable() or not race.can_drive(self):
		return
	if item == Items.GLOVE:
		# Zuschlagen lohnt nur, wenn jemand in Reichweite fährt.
		var foe := race.nearest_foe(self, ItemShot.PUNCH_RANGE - 1.5)
		if foe:
			var to := (foe.global_position - global_position) * Vector3(1, 0, 1)
			race.throw_item(self, item, global_position + Vector3.UP, to.normalized().rotated(Vector3.UP, randf_range(-1.0, 1.0) * skill.miss) * 10.0)
			_spent()
		elif _item_wait < -10.0:
			_spent()
		return
	if Items.is_throwable(item):
		if cut:
			return # Von der Abkürzung aus träfe es nur die eigene Wand.
		var back := race.place_of(self) == 1
		var target := race.next_racer(self, back, true)
		var dir := global_basis.z if back else -global_basis.z
		if target:
			var to := target.global_position - global_position
			if to.length() < 45.0:
				dir = Vector3(to.x, 0, to.z).normalized()
			elif skill.miss < 0.3 and _item_wait > -4.0:
				return # Lieber warten, bis jemand in Reichweite ist.
		dir = dir.rotated(Vector3.UP, randf_range(-1.0, 1.0) * skill.miss)
		race.throw_item(self, item, global_position + Vector3.UP, Items.throw_velocity((dir + Vector3.UP * 0.2).normalized(), self, Items.power(item)))
		_spent()
	elif (_is_good_moment() or _item_wait < -8.0) and Items.use(item, self):
		_spent()


func _spent() -> void:
	spend()
	_item_wait = randf_range(skill.item.x, skill.item.y) * 0.6


## Öl lohnt sich nur mit jemandem dahinter, die Wolke nur in der Nähe anderer, die Blase bei Gefahr oder als Vorsorge.
func _is_good_moment() -> bool:
	match item:
		Items.OIL:
			var chaser := race.next_racer(self, true, true)
			return chaser != null and distance - chaser.distance < 25.0
		Items.CLOUD:
			return race.nearest_foe(self, StormCloud.RADIUS * 0.8) != null
		Items.ROCKET, Items.HOMING:
			return race.place_of(self) > 1
		Items.TURBO, Items.TRIPLE:
			return boost_left <= 0.0 and mode == Ride.CAR and absf(race.track.bend_at(distance + 12.0)) < 0.03
		Items.SHIELD:
			return _item_wait < -4.0 or not DangerWatch.dangers(race, self).is_empty()
	return true
