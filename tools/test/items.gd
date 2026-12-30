extends Node
# Einzeltests der Items im echten Rennen. Aufruf: scene lab/unit.tscn
var race
var fails := 0
func ok(c: bool, what: String) -> void:
	print("  ok   " if c else "  FAIL ", what)
	if not c: fails += 1
func secs(t: float) -> void:
	for i in int(t * 72): await get_tree().process_frame
func fresh(track := 0, bots := 5) -> void:
	if race:
		race.queue_free(); await get_tree().process_frame; await get_tree().process_frame
	Net.track_index = track; Net.choice = track; Net.bots = bots; Net.level = 1; Net.laps = 5; Net.autostart = true
	race = load("res://scenes/main.tscn").instantiate()
	add_child(race)
	await get_tree().process_frame
	race.countdown = 0.5
	await secs(0.1)
func park() -> void: # alle Bots weit weg, ohne Items
	for r in race.racers:
		if r is Rival:
			r.set_process(false); r.item = -1; r.item_next = -1; r.speed = 0.0
func put(r, dist: float, lat := 0.0) -> void:
	r.distance = dist; r.lateral = lat; r.height = 0.0
	r.global_transform = race.track.frame_at(dist).translated_local(Vector3(lat, 0, 0))
	if r is Kart:
		r.yaw = r.global_rotation.y; r._heading = r.forward(); r._ride = r.global_position.y; r._climb = 0.0
	for k in ["spin_left","safe_left","shield_left","boost_left","kick_left","rocket_left","rainbow_left","gps_left","shrink_left","oil_left","draft"]: r.set(k, 0.0)
func _ready() -> void:
	await get_tree().process_frame
	GameSettings.sound = false; GameSettings.music = 0
	Net.engine = int(OS.get_cmdline_user_args()[0]) if not OS.get_cmdline_user_args().is_empty() else 1
	await fresh()
	var k = race.kart
	var b = race.racers.filter(func(r): return r is Rival)
	park()
	for i in b.size(): put(b[i], -200.0 - i * 20)
	var L: float = race.track.length
	print("Strecke ", race.track.spec.name, " ", L)
	# Slots
	put(k, 20)
	ok(k.hands.receive(Items.TRIPLE), "Item 1"); ok(k.hands.receive(Items.SHIELD), "Item 2"); ok(not k.hands.receive(Items.OIL), "drittes Item abgelehnt")
	ok(k.hands.ready_item() == -1, "Roulette läuft"); await secs(1.6)
	ok(k.hands.ready_item() == Items.TRIPLE and k.item_uses == 3, "Dreifach bereit")
	for i in 3:
		await secs(0.05); ok(k.hands._icon.mesh == Items.mesh(Items.TRIPLE, 3 - i), "Halter zeigt %d Raketen" % (3 - i))
		k.hands._use(); ok(k.boost_left > 0, "Schub %d" % (i + 1)); k.boost_left = 0
	ok(k.item == Items.SHIELD and k.item_next == -1 and k.item_uses == 1, "zweites rückt nach")
	k.hands._use(); ok(k.shield_left > 4.9 and k.item == -1, "Schild 5 s")
	Net.hit(k.id, b[0].id, Items.BOWLING); ok(k.shield_left == 0.0 and k.spin_left == 0.0, "Schild fängt Treffer")
	await secs(0.7); Net.hit(k.id, b[0].id, Items.BOWLING); ok(k.spin_left > 0.0, "nächster Treffer zählt")
	# Geklauter Dreifach-Turbo mit zwei Nutzungen im hinteren Platz behält sie beim Aufrücken
	k.item = -1; k.item_next = -1; k.hands.receive(Items.OIL, 1); k.hands.receive(Items.TRIPLE, 2); k.spend()
	ok(k.item == Items.TRIPLE and k.item_uses == 2, "geklaute Nutzungen bleiben"); k.drop_item()
	# Rakete als Letzter
	for i in b.size(): put(b[i], 60.0 + i * 25)
	put(k, 20); k.hands.receive(Items.ROCKET); await secs(1.5)
	var from: float = k.distance; k.hands._use(); ok(k.rocket_left > 4.0, "Rakete hinten %.1f s, %.0f m/s" % [k.rocket_left, k.rocket_speed])
	var hits := {}
	var top := 0.0; var wide := 0.0
	for i in 72 * 5:
		await get_tree().process_frame
		top = maxf(top, k.speed); wide = maxf(wide, absf(k.lateral) if k.rocket_left > 0.0 else 0.0)
		for r in b: if r.spin_left > 0: hits[r.id] = true
	print("  Rakete: %.0f m, Spitze %.1f m/s, max. seitlich %.1f, überfahren %d, Platz %d" % [k.distance - from, top, wide, hits.size(), race.place_of(k)])
	ok(k.distance - from > 110 and wide < race.track.road, "Rakete holt auf und bleibt auf der Straße")
	# Homing
	for i in b.size(): put(b[i], 100.0 + i * 60)
	put(k, 20); Items.use(Items.HOMING, k)
	var leader = b[-1]; put(b[0], leader.distance + 0.0 - 3.0, 2.0)
	var t := 0.0
	while leader.spin_left <= 0.0 and t < 15.0: await get_tree().process_frame; t += 1 / 72.0
	leader._count_down_effects(0.0)
	ok(leader.spin_left > 1.4, "Homing trifft den Ersten nach %.1f s" % t); ok(b[0].spin_left > 0.0, "Nachbar im Radius auch"); ok(b[1].spin_left <= 0.0, "Unbeteiligter nicht")
	# Führungswechsel im Flug
	for i in b.size(): put(b[i], 100.0 + i * 60)
	Items.use(Items.HOMING, k); await secs(2.0)
	put(b[1], 420.0); t = 0
	while b[1].spin_left <= 0.0 and t < 15.0: await get_tree().process_frame; t += 1 / 72.0
	ok(b[1].spin_left > 1.0 and b[-1].spin_left <= 0.0, "Führungswechsel: trifft den neuen Ersten")
	# Erster zündet selbst
	for i in b.size(): put(b[i], -200.0 - i * 20)
	put(k, 20); Items.use(Items.HOMING, k); t = 0
	while k.spin_left <= 0.0 and t < 6.0: await get_tree().process_frame; t += 1 / 72.0
	ok(k.spin_left > 0.0, "Erster trifft sich selbst nach %.1f s" % t)
	# Regenbogen
	put(k, 20); put(b[0], 23, 0.5); Items.use(Items.RAINBOW, k)
	ok(k.rainbow_left > 6.9, "Regenbogen 7 s"); Net.hit(k.id, b[1].id, Items.DYNAMITE); ok(k.spin_left == 0, "unverwundbar")
	put(b[0], k.distance + 1.0, 0.5); b[0].safe_left = 0; await secs(0.05); ok(b[0].spin_left > 0.8 and b[0].spin_left <= 1.0, "Berührung lähmt 1 s")
	# Magnet
	put(k, 20); put(b[0], 60); b[0].give(Items.CLOUD); k.item = -1; k.item_next = -1
	k.hands.receive(Items.MAGNET); await secs(1.5); k.hands.receive(Items.OIL); await secs(1.5)
	k.hands._use(); await secs(0.1)
	ok(k.item == Items.OIL and k.item_next == Items.CLOUD and b[0].item == -1, "Magnet klaut in den freien Platz")
	k.item = Items.MAGNET; k.item_uses = 1; k.item_next = -1; k.hands._use(); ok(k.item == Items.MAGNET, "Magnet bleibt, wenn niemand etwas hat")
	# Wolke
	put(k, 20); put(b[0], 30); put(b[1], 28, 2); put(b[2], 80); put(b[3], -300); put(b[4], -330); Items.use(Items.CLOUD, k); await secs(1.8)
	ok(b[0].shrink_left == 0, "Wolke wartet 2 s"); await secs(0.4); ok(b[0].shrink_left > 4 and b[1].shrink_left > 4 and b[2].shrink_left == 0 and k.shrink_left == 0, "Blitz trifft nur Nahe, nicht den Nutzer")
	put(k, 20); Net.hit(k.id, b[0].id, Items.CLOUD); await secs(1.0)
	ok(absf(k._size - 0.5) < 0.01 and absf(XRServer.world_scale - 0.5) < 0.01, "Spieler halb so groß, world_scale %.2f" % XRServer.world_scale)
	ok(k.get_node("XROrigin3D").global_basis.get_scale().is_equal_approx(Vector3.ONE), "Brillenursprung unskaliert")
	ok(k._top() < 11.1 * SpeedClass.pace(), "halbes Tempo %.1f" % k._top()); await secs(5.0); ok(k._size == 1.0 and XRServer.world_scale == 1.0, "wieder normal")
	# Öl
	put(k, 20); k.speed = 20.0; Items.use(Items.OIL, k); await secs(1.2)
	put(b[0], 26, 0); ok(race.is_oily(b[0]), "Öl wirkt auf andere"); ok(not race.is_oily(k), "nicht auf den Nutzer")
	put(b[0], 26, 4.5); ok(not race.is_oily(b[0]), "neben der Spur nicht"); print("  Lachen: ", race.oils[0]._spots.size())
	put(b[0], 5)
	ok(not race.dangers_on_road(b[0], 30.0).is_empty(), "Bots sehen Öl")
	# Bowling: 9 Abpraller
	for i in b.size(): put(b[i], -200.0 - i * 20)
	put(k, 20); race.throw_item(k, Items.BOWLING, k.global_position + Vector3.UP, Items.throw_velocity((k.forward() + k.global_basis.x * 0.9).normalized(), k))
	put(k, -150)
	var shot = race.shots.values()[0]; var n := 0; t = 0
	while is_instance_valid(shot) and not shot.is_queued_for_deletion() and t < 31: n = shot._bounces; await get_tree().process_frame; t += 1 / 72.0
	ok(n >= 8, "Kugel nach %d Abprallern weg, %.1f s" % [n + 1, t])
	# Dynamit
	put(k, 20); k.speed = 0; race.throw_item(k, Items.DYNAMITE, k.global_position + Vector3.UP, Items.throw_velocity((k.forward() + Vector3.UP * 0.6).normalized(), k, Items.power(Items.DYNAMITE)))
	shot = race.shots.values()[0]; t = 0; var land := 0.0; var where := 0.0
	while is_instance_valid(shot) and not shot.is_queued_for_deletion() and t < 9: 
		if shot.landed and land == 0: land = t; where = shot.offset; put(b[0], where + 4)
		await get_tree().process_frame; t += 1 / 72.0
	ok(absf(t - land - 1.5) < 0.1, "Dynamit explodiert %.2f s nach Aufprall, Wurfweite %.0f m" % [t - land, where - 20]); ok(b[0].spin_left > 1.3, "Radius lähmt")
	# GPS
	put(k, 20); Items.use(Items.GPS, k); from = k.distance; await secs(5.0); ok(k.distance - from > 80, "GPS fährt %.0f m, seitlich %.1f" % [k.distance - from, k.lateral])
	# Windschatten
	put(k, 20); k.speed = 18; put(b[0], 27, 0.3); t = 0
	while k.kick_left <= 0 and t < 6: b[0].distance = k.distance + 6; b[0].speed = 18; b[0].lateral = k.lateral + 0.5; k.speed = 18; await get_tree().process_frame; t += 1 / 72.0
	ok(absf(t - 4.0) < 0.1 and absf(k.kick_left - 2.0) < 0.1, "Windschatten nach %.2f s, Schub %.1f s" % [t, k.kick_left])
	# Warnungen
	put(k, 100); put(b[0], 60); b[0].rocket_left = 2; b[0].speed = 40; k.speed = 10; await secs(0.05)
	ok(k.danger._sign.visible and k.danger._shown == Items.ROCKET, "Warnung Rakete: " + k.danger._text.text)
	b[0].rocket_left = 0; put(b[0], 20); put(k, 200); Items.use(Items.HOMING, b[0]); await secs(1.2); ok(k.danger._shown == Items.HOMING, "Warnung Homing: " + k.danger._text.text)
	print("FEHLER: ", fails)
	get_tree().quit()
