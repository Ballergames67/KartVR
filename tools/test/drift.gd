extends Node
var race
func key(code: int, on: bool) -> void:
	var e := InputEventKey.new(); e.physical_keycode = code; e.pressed = on; Input.parse_input_event(e)
func fresh(track: int) -> void:
	if race: race.queue_free(); await get_tree().process_frame; await get_tree().process_frame
	Net.track_index = track; Net.choice = track; Net.bots = 0; Net.laps = 5; Net.autostart = true
	race = load("res://scenes/main.tscn").instantiate(); add_child(race)
	await get_tree().process_frame
	race.countdown = 0.5
func lap(track: int, how: String) -> String:
	seed(1); await fresh(track)
	var k = race.kart; var L: float = race.track.length
	key(KEY_W, true); key(KEY_SHIFT, false)
	var time := 0.0; var drifts := 0; var lost := 0; var kicks := 0.0; var was := 0; var had := 0.0; var walls := 0; var grass := 0; var turn := 0.0; var yaw: float = k.yaw
	var hold := false
	while k.distance < L and time < 150:
		var w = k.steering_wheel
		var course: float = atan2(-k._heading.x, -k._heading.z)
		var err: float = angle_difference(course, Autopilot.aim(k))
		var bend: float = race.track.bend_at(k.distance + 6)
		var steer := clampf(err * 4.0, -1, 1)
		if how != "normal":
			if k.drift.side == 0:
				hold = absf(bend) > 0.016 and signf(bend) == signf(steer) and k.mode == 0 and not k.drift._locked
			else:
				var s: int = k.drift.side
				var slip: float = k.drift.angle * s
				if how == "gegenlenken":
					steer = clampf((clampf(0.38 + err * s * 2.0, 0.2, 0.7) - slip) * 3.0 - 0.2 + err * s * 1.5, -1, 1) * s
				else: steer = s * 1.0
				if bend * s < 0.008: hold = false
			key(KEY_SHIFT, hold)
		w.angle = signf(steer) * pow(absf(steer), 1 / 1.4) * w.max_angle * 0.97 + signf(steer) * 0.03 * w.max_angle
		await get_tree().process_frame
		time += 1 / 72.0
		if k.drift.side != 0 and was == 0: drifts += 1
		was = k.drift.side
		if k.kick_left > had + 0.1: kicks += k.kick_left; 
		had = k.kick_left
		walls += int(k._at_wall); grass += int(absf(k.lateral) > race.track.road + 0.5 and k.mode == 0)
		turn = maxf(turn, absf(angle_difference(yaw, k.yaw)) * 72); yaw = k.yaw
	return "%s %.1fs Drifts %d Schub %.1fs Bande %d Rand %d dreh %.0f°" % [how, time, drifts, kicks, walls, grass, rad_to_deg(turn)]
func _ready() -> void:
	await get_tree().process_frame
	GameSettings.sound = false; GameSettings.music = 0
	var a := OS.get_cmdline_user_args()
	Net.engine = int(a[1]) if a.size() > 1 else 1
	for t in range(int(a[0]), 40, 13):
		var line := ""
		for how in ["normal", "gegenlenken", "nur einschlagen"]: line += await lap(t, how) + " | "
		print("%-16s %s" % [race.track.spec.name, line])
	get_tree().quit()
