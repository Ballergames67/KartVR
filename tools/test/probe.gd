extends Node
## Prüfstand: lädt Strecken, fährt mit Computergegnern und legt Bilder ab.
## godot --path . --xr-mode off res://tools/test/probe.tscn -- strecke=sonnenwiese bilder=6 sekunden=0 ordner=C:/...
var args := {}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		args[a.get_slice("=", 0)] = a.get_slice("=", 1)
	if get_tree().current_scene != self:
		_run.call_deferred()
		return
	# Der Szenenwechsel räumt diese Szene weg, deshalb arbeitet eine Kopie direkt unter der Wurzel.
	var worker: Node = get_script().new()
	get_tree().root.add_child.call_deferred(worker)


func _run() -> void:
	var ids: Array = [args.strecke] if args.get("strecke", "alle") != "alle" else TrackList.ALL.map(func(t: Dictionary) -> String: return t.id)
	if "," in args.get("strecke", ""):
		ids = Array(args.strecke.split(","))
	for id: String in ids:
		await _one(id)
	get_tree().quit()


func _one(id: String) -> void:
	Net.track_index = TrackList.find(id)
	Net.bots = int(args.get("bots", "7"))
	Net.level = 2
	Net.engine = int(args.get("klasse", "1"))
	Net.laps = 3
	Net.autostart = true
	var t0 := Time.get_ticks_msec()
	get_tree().change_scene_to_file("res://scenes/main.tscn")
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	var race: Race = Net.race
	var load_ms := Time.get_ticks_msec() - t0
	if args.has("skript"):
		var helper: Node = load(args.skript).new()
		add_child(helper)
		await helper.run(self, race, id)
		helper.queue_free()
		return
	var count := int(args.get("bilder", "4"))
	var cam := Camera3D.new()
	cam.far = 900.0
	cam.fov = 85
	cam.cull_mask &= ~RearView.MIRROR_ONLY # sonst stehen die groben Fassungen für den Spiegel mit im Bild
	race.add_child(cam)
	cam.make_current()
	race.kart.show_hud(false)
	var tris := 0
	var calls := 0
	var spots: Array = Array(args.stellen.split(",")).map(func(s: String) -> float: return float(s)) if args.has("stellen") else range(count).map(func(i: int) -> float: return (i + 0.06) / count)
	for s: float in spots:
		var frame := race.track.frame_at(s * race.track.length)
		cam.global_transform = frame * Toon.at(float(args.get("seite", "0")), float(args.get("hoch", "2.2")), 6.0, Vector3(float(args.get("neigung", "-0.12")), 0, 0))
		for k in 8:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		tris = maxi(tris, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		calls = maxi(calls, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		if args.has("ordner"):
			get_viewport().get_texture().get_image().save_png("%s/%s_%03d.png" % [args.ordner, id, roundi(s * 1000)])
	print("STRECKE %s laden %d ms, Dreiecke %d, Aufrufe %d, Länge %d" % [id, load_ms, tris, calls, race.track.length])
