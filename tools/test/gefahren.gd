extends Node
## Helfer für probe.gd: Bilder jeder Gefahr und, mit runde=1, eine Runde der Computergegner im Zeitraffer.

func run(probe: Node, race: Race, id: String) -> void:
	var args: Dictionary = probe.args
	var hz := race.hazards
	var cost := []
	for spot in hz.spots:
		cost.append("%s@%.3f" % [spot.wish.get("model", spot.wish.kind), spot.offset / race.track.length])
	var wanted := 0
	for wish: Dictionary in Hazards.ALL[id]:
		wanted += wish.count
	print("GEFAHREN %s %d/%d %s" % [id, hz.spots.size(), wanted, " ".join(cost)])
	if args.has("ordner"):
		var cam := Camera3D.new()
		cam.far = 900.0
		cam.fov = 80
		race.add_child(cam)
		cam.make_current()
		race.kart.show_hud(false)
		race.set_process(false)
		var seen := []
		for spot in hz.spots:
			if spot.wish in seen:
				continue
			seen.append(spot.wish)
			var times: Array = [2.0, 3.6] if args.get("zeiten", "2") == "2" else [1.0, 1.8, 2.6, 3.4]
			for t: float in times:
				race.race_time = 20.0 + t - spot.shift + ceilf(spot.shift)
				var back := race.track.frame_at(spot.offset - float(args.get("weg", "13")))
				cam.global_transform = back * Toon.at(float(args.get("seite", "-2")), 3.2, 0, Vector3(-0.12, -0.12, 0))
				for k in 6:
					await probe.get_tree().process_frame
				await RenderingServer.frame_post_draw
				probe.get_viewport().get_texture().get_image().save_png("%s/%s_%d_%d.png" % [args.ordner, id, seen.size(), roundi(t * 10)])
		race.set_process(true)
	if args.has("runde"):
		var hits := {}
		var was := {}
		var stuck := 0
		race.countdown = 0.5
		race.race_time = 0.0
		Engine.time_scale = 3.0
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 1000.0 * float(args.runde):
			await probe.get_tree().process_frame
			for r in race.racers:
				var hit := r.spin_left > 0.0 and r.hit_type == Racer.HAZARD
				if hit and not was.get(r.id, false):
					hits[r.id] = hits.get(r.id, 0) + 1
				was[r.id] = hit
		Engine.time_scale = 1.0
		var laps := race.racers.map(func(r: Racer) -> String: return "%.1f" % (r.distance / race.track.length))
		print("RUNDE %s Zeit %.0f Treffer %s Runden %s" % [id, race.race_time, str(hits.values()), " ".join(laps)])
