extends Node
## Fahrgefühl in Wendeln und beim Beschleunigen, mit Fahrern, die wie Menschen verzögert und ungenau lenken.
## godot --headless --path . --xr-mode off --fixed-fps 72 res://tools/test/helix.tscn -- goldmine,pilzwald [fahrzeug=1] [komfort=2] [klasse=0 bis 4] [bremse=26, bremst über diesem Tempo]
## Ohne Strecke kommen alle mit Wendel dran, "tempo" misst nur die Beschleunigung.

## Verzögerung in Sekunden, Ungenauigkeit beim Lenken, wie kräftig er korrigiert (0 = achtet nicht auf den Driftwinkel)
const DRIVERS := {
	geuebt = [0.12, 0.08, 3.0],
	mittel = [0.22, 0.2, 1.8],
	achtlos = [0.22, 0.2, 0.0],
	voll = [0.0, 0.0, 0.0],
}
const RUNS := 6
var race: Race
var k: Kart
var args := {}
var _late: Array[Vector2] = []
var _wobble := 0.0


func _key(code: int, on: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = on
	Input.parse_input_event(event)


func _fresh(track: int) -> void:
	if race:
		race.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	Net.track_index = track
	Net.choice = track
	Net.bots = 0
	Net.laps = 5
	Net.autostart = true
	race = load("res://scenes/main.tscn").instantiate()
	add_child(race)
	await get_tree().process_frame
	k = race.kart
	k.use_vehicle(int(args.get("fahrzeug", "0")))
	race.countdown = 0.02
	for i in 10:
		await get_tree().process_frame


func _put(at: float, speed: float) -> void:
	k.distance = at
	k.lateral = 0.0
	k.height = 0.0
	k.cut = null
	k.global_transform = race.track.frame_at(at)
	k.yaw = k.global_rotation.y
	k._heading = k.forward()
	k._ride = k.global_position.y
	k._climb = 0.0
	k.drift = Drift.new()
	k.speed = speed
	k.steering_wheel.angle = 0.0
	k.steering_wheel._smooth = 0.0
	for left in ["spin_left", "boost_left", "kick_left", "rainbow_left", "shrink_left", "oil_left", "fall_left", "draft"]:
		k.set(left, 0.0)
	_late.clear()


## Ein Bild lang lenken. Der Fahrer sieht, was vor seiner Reaktionszeit war.
func _drive(who: Array, slipping: bool) -> void:
	# Er hält sich an die Richtung der Straße ein Stück voraus und zieht sanft zur Mitte.
	var course := atan2(-k._heading.x, -k._heading.z)
	var road := race.track.frame_at(k.distance + k.speed * who[0]).basis.z
	var here := angle_difference(course, atan2(road.x, road.z)) + clampf(k.lateral * 0.05, -0.35, 0.35)
	_late.append(Vector2(here, k.drift.angle))
	while _late.size() > int(who[0] * 72.0) + 1:
		_late.pop_front()
	var seen := _late[0]
	_wobble = lerpf(_wobble, randf_range(-1.0, 1.0) * who[1] * 5.0, 0.04)
	var steer := seen.x * 3.0 + race.track.bend_at(k.distance + 3.0) * k.speed / maxf(k._turn_limit(), 0.1)
	if slipping:
		var s := k.drift.side
		var err := seen.x * s
		if who == DRIVERS.voll:
			steer = s
		elif who[2] > 0.0:
			steer = clampf((clampf(0.4 + err * who[2] * 0.5, 0.2, 0.7) - seen.y * s + err * 0.5) * who[2] - 0.2, -1.0, 1.0) * s
	steer = clampf(steer + _wobble, -1.0, 1.0)
	if args.has("bremse"):
		_key(KEY_S, k.speed > float(args.bremse))
	var wheel := k.steering_wheel
	var c: float = SteeringWheel.CURVE[GameSettings.steering]
	wheel.angle = signf(steer) * (pow(absf(steer), 1.0 / c) * 0.97 + 0.03) * wheel.max_angle + signf(steer) * wheel.return_speed / 72.0
	await get_tree().process_frame
	if args.has("spur") and Engine.get_process_frames() % 12 == 0:
		print("   %.0f m, Seite %.1f, Tempo %.1f, Drift %d, Winkel %.2f, Lenkung %.2f, Kurs %.2f, Schub %.1f" % [k.distance, k.lateral, k.speed, k.drift.side, k.drift.angle, k.steering_wheel.get_steering(), _late[-1].x, k.kick_left])


## Durch die ganze Wendel driften, Taste gehalten.
func _through(stunt: Stunt, who: Array) -> Dictionary:
	_put(stunt.from - 25.0, 22.0)
	var out := {lost = 0, wall = 0, on = 0, all = 0, slip = 0.0, side = 0.0, time = 0.0, best = 0.0}
	var was := 0
	while k.distance < stunt.to - 14.0 and out.time < 20.0:
		k.safe_left = 1.0
		var inside := k.distance > stunt.from + 6.0
		_key(KEY_SHIFT, inside and not k.drift._locked)
		await _drive(who, k.drift.side != 0)
		out.time += 1 / 72.0
		out.wall += int(k._at_wall)
		out.side = maxf(out.side, absf(k.lateral))
		out.lost += int(was != 0 and k.drift.side == 0)
		was = k.drift.side
		if inside:
			out.all += 1
			out.on += int(was != 0)
			out.slip += absf(k.drift.angle)
			out.best = maxf(out.best, k.drift.charge)
	_key(KEY_SHIFT, false)
	return out


## Mitten in der Wendel die volle Ladung (oder einen Turbo) zünden und sauber weiterfahren, mit oder ohne neuen Drift.
func _release(stunt: Stunt, who: Array, again: bool, turbo := false) -> Dictionary:
	_put(stunt.from + 26.0, 22.0)
	# Nach einem Drift ist man meist schon ein Stück nach außen getragen und rutscht weiter dorthin.
	var out_side := signf(race.track.bend_at(k.distance))
	k.lateral = 4.5 * out_side
	k.global_position += race.track.frame_at(k.distance).basis.x * k.lateral
	k.yaw -= 0.15 * out_side
	k._heading = k.forward()
	var out := {wall = 0, side = 0.0, time = 0.0, lost = 0}
	var fired := false
	var was := 0
	while k.distance < stunt.to - 14.0 and out.time < 6.0 and not (fired and k.kick_left + k.boost_left <= 0.0):
		k.safe_left = 1.0
		if not fired and out.time > 0.7:
			fired = true
			if turbo:
				k.boost()
			else:
				k.drift.charge = 9.0
				k._end_drift(true)
				k.drift.side = 0
				was = 0
		_key(KEY_SHIFT, again and out.time > 1.0 and not k.drift._locked or not fired and not turbo)
		await _drive(who, k.drift.side != 0)
		out.time += 1 / 72.0
		out.wall += int(k._at_wall)
		out.side = maxf(out.side, absf(k.lateral))
		out.lost += int(again and out.time > 1.1 and was != 0 and k.drift.side == 0)
		was = k.drift.side
	_key(KEY_SHIFT, false)
	return out


func _track(id: String) -> void:
	await _fresh(TrackList.find(id))
	_key(KEY_W, true)
	for stunt in race.track.stunts:
		if stunt.kind != Stunt.HELIX and stunt.kind != Stunt.FUNNEL:
			continue
		for name: String in DRIVERS:
			var sum := {}
			var clean := 0
			for run in RUNS if name != "voll" else 1:
				seed(run * 7 + 1)
				var got := await _through(stunt, DRIVERS[name])
				clean += int(got.lost == 0 and got.wall == 0)
				for part: String in got:
					sum[part] = sum.get(part, 0.0) + got[part]
			var n := float(RUNS if name != "voll" else 1)
			print("%-15s %-8s Drift %-8s sauber %d/%d, überdreht %.1f, Bande %.0f Bilder, im Drift %.0f %%, Winkel %.2f, Ladung %.1f s, Abstand %.1f m, %.1f s" % [id, stunt.kind, name, clean, n,
				sum.lost / n, sum.wall / n, 100.0 * sum.on / sum.all, sum.slip / maxf(sum.on, 1), sum.best / n, sum.side / n, sum.time / n])
		for how: Array in [["Schub", false, false], ["Schub+Drift", true, false], ["Turbo", false, true]]:
			var text := ""
			for name: String in ["geuebt", "mittel"]:
				var clean := 0
				var side := 0.0
				var wall := 0
				for run in RUNS:
					seed(run * 7 + 1)
					var got := await _release(stunt, DRIVERS[name], how[1], how[2])
					clean += int(got.wall == 0 and got.lost == 0)
					wall += got.wall
					side += got.side / RUNS
				text += " %s sauber %d/%d Bande %d Abstand %.1f m" % [name, clean, RUNS, wall / RUNS, side]
			print("%-15s %-8s %-11s%s" % [id, stunt.kind, how[0], text])
	_key(KEY_W, false)


## Zeit aus dem Stand auf 10, 15 und 20 m/s und Meter nach 3 Sekunden
func _pull(what: String, start: Callable) -> void:
	_put(5.0, 0.0)
	_key(KEY_W, true)
	start.call()
	var marks := {}
	var from := k.distance
	for i in 216:
		k.safe_left = 1.0
		await _drive(DRIVERS.voll, false)
		for goal: float in [10.0, 15.0, 20.0, 25.0, 30.0]:
			if k.speed >= goal and not marks.has(goal):
				marks[goal] = (i + 1) / 72.0
	_key(KEY_W, false)
	var text := ""
	for goal: float in marks:
		text += " %d: %.2f s" % [goal, marks[goal]]
	print("%-10s %-10s%s, nach 3 s %.0f m" % [Racer.VEHICLES[k.vehicle].name, what, text, k.distance - from])


func _ready() -> void:
	await get_tree().process_frame
	GameSettings.sound = false
	GameSettings.music = 0
	GameSettings.steering = 1
	var ids: Array = TrackShapes.ALL.keys().filter(func(id: String) -> bool: return TrackShapes.ALL[id].get("stunts", []).any(func(s: Array) -> bool: return s[0] == Stunt.HELIX))
	for a in OS.get_cmdline_user_args():
		if "=" in a:
			args[a.get_slice("=", 0)] = a.get_slice("=", 1)
		else:
			ids = Array(a.split(","))
	GameSettings.comfort = int(args.get("komfort", "1"))
	Net.engine = int(args.get("klasse", "1"))
	if ids == ["tempo"]:
		await _fresh(TrackList.find("tulpenmuehlen"))
		for kind in 2:
			k.use_vehicle(kind)
			await _pull("Gas", func() -> void: pass)
			await _pull("Turbo", func() -> void: k.boost())
			await _pull("Schub 1,8", func() -> void: k.kick(1.8))
			await _pull("Regenbogen", func() -> void: k.start_rainbow())
			await _pull("Rakete", func() -> void: k.start_rocket())
		ids = []
	for id: String in ids:
		await _track(id)
	get_tree().quit()
