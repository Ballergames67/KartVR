extends Node
## Helfer für probe.gd: Bilder von Tunneln, Kunststücken und Abkürzungen. was=tunnel,stunt,kurz

func run(probe: Node, race: Race, id: String) -> void:
	var args: Dictionary = probe.args
	var track := race.track
	var cam := Camera3D.new()
	cam.far = 1200.0
	cam.fov = 80
	race.add_child(cam)
	cam.make_current()
	race.kart.show_hud(false)
	race.set_process(false)
	var shots := []
	var what: String = args.get("was", "tunnel,stunt")
	if "tunnel" in what:
		var zone := track.zones("tunnels")[0]
		shots.append(["a", track.frame_at(zone.x - 30.0) * Toon.at(4, 5.5, 0, Vector3(-0.02, 0.1, 0))])
		shots.append(["b", track.frame_at((zone.x + zone.y) / 2.0 - 5.0) * Toon.at(-2, 2.6, 0, Vector3(0.05, 0, 0))])
	if "stunt" in what:
		for stunt in track.stunts:
			var mid := track.frame_at((stunt.from + stunt.to) / 2.0)
			if stunt.kind == Stunt.LOOP:
				shots.append(["s", Transform3D(Basis.IDENTITY, stunt.foot + stunt.right * 38.0 - stunt.ahead * 42.0 + Vector3.UP * 13.0).looking_at(stunt.foot + Vector3.UP * 9.0)])
				shots.append(["i", stunt.loop_frame(lerpf(stunt.from, stunt.to, 0.2)) * Toon.at(0, 2.2, 0)])
			elif stunt.kind == Stunt.BANK:
				shots.append(["k", track.frame_at(stunt.from + (stunt.to - stunt.from) * 0.25) * Toon.at(0, 2.4, 0, Vector3(-0.06, 0, 0))])
			else:
				var high := maxf(stunt.middle.y, stunt.middle.y + stunt.rise)
				var out := (track.frame_at(stunt.from).origin - stunt.middle).normalized() * Vector3(1, 0, 1)
				shots.append(["s", Transform3D(Basis.IDENTITY, Vector3(stunt.middle.x, high + 24.0, stunt.middle.z) + out.rotated(Vector3.UP, 0.9) * 62.0).looking_at(Vector3(stunt.middle.x, high - 6.0, stunt.middle.z))])
				shots.append(["i", track.frame_at(lerpf(stunt.from, stunt.to, 0.3)) * Toon.at(0, 2.4, 0, Vector3(-0.05, 0, 0))])
	if "kurz" in what:
		for cut in track.cuts:
			shots.append(["m", track.frame_at(cut.from - 26.0) * Toon.at(cut.side * 2.0, 1.9, 0)])
			shots.append(["n", cut.frame_at(1.0) * Toon.at(0, 2.2, 0, Vector3(-0.05, 0, 0))])
			var mid := cut.frame_at(cut.length / 2.0)
			shots.append(["o", (mid * Toon.at(26, 17, 34)).looking_at(mid.origin)])
	var tris := 0
	var calls := 0
	for i in shots.size():
		cam.global_transform = shots[i][1]
		for k in 7:
			await probe.get_tree().process_frame
		await RenderingServer.frame_post_draw
		tris = maxi(tris, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		calls = maxi(calls, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		probe.get_viewport().get_texture().get_image().save_png("%s/%s_%d%s.png" % [args.ordner, id, i, shots[i][0]])
	print("STRECKE %s Dreiecke %d Aufrufe %d Bilder %d" % [id, tris, calls, shots.size()])
