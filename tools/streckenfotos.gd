extends Node
## Macht das Foto einer Strecke fürs Menü (ui/strecke_<Nummer>.webp), mit drei Gegnern im Bild:
##   godot --path . --xr-mode off res://tools/test/probe.tscn -- strecke=alle bots=5 skript=res://tools/streckenfotos.gd [nach=C:/…/ordner] [stellen=0.1,0.5]
## Mit stellen= entsteht je Stelle eine Datei strecke_<Nummer>_<Stelle>.webp zum Aussuchen, sonst gilt PLACES.
## Danach einmal: godot --headless --path . --import

const SIZE := Vector2i(800, 500)
const PLACES: Dictionary[String, float] = {
	sonnenwiese = 0.02, kirschhain = 0.485, herbstwald = 0.02, tulpenmuehlen = 0.62,
	palmenbucht = 0.02, korallenriff = 0.75, piratenbucht = 0.02, klippen = 0.50,
	oasenbasar = 0.88, pharaonengrab = 0.25, kaktuscanyon = 0.88, goldmine = 0.38,
	frostgipfel = 0.12, gletscher = 0.12, polarlicht = 0.75, winterdorf = 0.62,
	vulkanschlund = 0.02, drachenhort = 0.02, schmiede = 0.38, aschewald = 0.02,
	adlerhorst = 0.38, wolkenkloster = 0.88, kristallhoehle = 0.75, wasserfall = 0.88,
	neonstadt = 0.62, containerhafen = 0.02, hochhausdaecher = 0.02, rummelplatz = 0.38,
	dschungeltempel = 0.75, pilzwald = 0.02, dinotal = 0.02, geisterschloss = 0.62,
	bonbontal = 0.62, spielzeugkiste = 0.02, fruehstueck = 0.38, bibliothek = 0.02,
	sternenbahn = 0.75, mondbasis = 0.50, saturnringe = 0.25, galaxie = 0.62,
}


func run(probe: Node, race: Race, id: String) -> void:
	var to: String = probe.args.get("nach", "res://ui")
	var track := race.track
	while race.countdown > 0.0:
		await get_tree().process_frame
	race.kart.show_hud(false)
	var camera := Camera3D.new()
	camera.far = 900.0
	camera.fov = 62.0
	camera.cull_mask &= ~RearView.MIRROR_ONLY
	race.add_child(camera)
	camera.make_current()
	var rivals: Array = race.racers.filter(func(racer: Racer) -> bool: return racer is Rival)
	var spots: Array = [PLACES.get(id, 0.02)]
	if probe.args.has("stellen"):
		spots = Array(probe.args.stellen.split(",")).map(func(word: String) -> float: return float(word))
	for spot: float in spots:
		var at := spot * track.length
		race.kart.distance = at - 60.0
		for i in rivals.size():
			rivals[i].distance = at + [7.0, 11.0, 17.5, 24.0, 31.0][i % 5]
			rivals[i].lateral = [-2.6, 1.6, -0.6, 3.2, -3.4][i % 5]
			rivals[i].speed = 18.0
		for i in 10:
			await get_tree().process_frame
		var frame := track.frame_at(rivals[0].distance - 7.0)
		camera.global_transform = frame * Transform3D(Basis(Vector3.RIGHT, -0.13), Vector3(0.6, 2.5, 0.0))
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var picture := get_viewport().get_texture().get_image()
		var high := mini(picture.get_height(), picture.get_width() * SIZE.y / SIZE.x)
		var wide := high * SIZE.x / SIZE.y
		picture = picture.get_region(Rect2i((picture.get_width() - wide) / 2, (picture.get_height() - high) / 2, wide, high))
		picture.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_LANCZOS)
		var name_ := "strecke_%d%s" % [TrackList.find(id), "_%03d" % roundi(spot * 1000.0) if probe.args.has("stellen") else ""]
		print("FOTO ", name_, " ", id, " ", error_string(picture.save_webp("%s/%s.webp" % [to, name_], true, 0.88)))
