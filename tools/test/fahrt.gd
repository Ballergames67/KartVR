extends Node
## Helfer für probe.gd: Das eigene Kart fährt mit dem GPS eine Runde im Zeitraffer. Meldet Stürze, Wandkontakt und Sprünge.
## dauer=<Sekunden Echtzeit> tempo=<Zeitraffer, sonst 4>
## Unabhängig von der Last des Rechners mit --fixed-fps 72 und tempo=1. Im Zeitraffer werden die Schritte grob, dann streift das Kart ab und zu die Wand.

func run(probe: Node, race: Race, id: String) -> void:
	var kart := race.kart
	race.countdown = 0.3
	race.race_time = 0.0
	Engine.time_scale = float(probe.args.get("tempo", "4"))
	Engine.max_fps = 0
	var t0 := Time.get_ticks_msec()
	var walls := 0
	var falls := 0
	var hits := 0
	var jumps := 0
	var falling := false
	var worst := 0.0
	var why := ""
	var slow := {}
	var last := kart.global_position
	var last_time := 0.0
	while Time.get_ticks_msec() - t0 < 1000.0 * float(probe.args.get("dauer", "24")) and kart.distance < race.track.length * 1.05:
		kart.gps_left = 1.0
		await probe.get_tree().process_frame
		var step := race.race_time - last_time
		last_time = race.race_time
		if kart._at_wall:
			walls += 1
			if walls == 1:
				why = "Tempo %.0f Schub %.1f Dreher %.1f Treffer %s Stoß %.1f gelenkt %s" % [kart.speed, kart.boost_left, kart.spin_left, kart.hit_type, kart._shove, kart.is_piloted()]
			slow[snappedf(fposmod(kart.distance, race.track.length) / race.track.length, 0.01)] = 1
		if kart.fall_left > 0.0 and not falling:
			falls += 1
		falling = kart.fall_left > 0.0
		if not falling and step > 0.0 and kart.global_position.distance_to(last) > 45.0 * minf(step, 0.05) + 0.5:
			jumps += 1
			worst = maxf(worst, kart.global_position.distance_to(last))
		last = kart.global_position
	Engine.time_scale = 1.0
	print("FAHRT %s Runde %.2f in %.0f s, Wand %d, Stürze %d, Sprünge %d (%.1f m) %s %s" % [id, kart.distance / race.track.length, race.race_time, walls, falls, jumps, worst, " ".join(slow.keys()), why])
