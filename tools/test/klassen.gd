extends Node
## Prüft Spiegelstrecken und das Freispielen der Klassen.
## godot --headless --path . --xr-mode off res://tools/test/klassen.tscn
## Schreibt Goldpokale in die Bestzeiten und stellt sie danach zurück.

var bad := 0


func check(ok: bool, text: String) -> void:
	if not ok:
		bad += 1
		print("FEHLER ", text)


func _ready() -> void:
	await get_tree().process_frame
	for i in TrackList.ALL.size():
		_mirror(i)
	_unlock()
	print("KLASSEN geprüft, FEHLER: %d" % bad)
	get_tree().quit()


func _load(index: int, mirrored: bool) -> Track:
	var track := Track.new()
	track.mirrored = mirrored
	track.load_spec(index)
	return track


## Jeder Punkt, jede Neigung, jede offene Kante und alles auf der Straße muss genau seitenverkehrt sein.
func _mirror(index: int) -> void:
	var a := _load(index, false)
	var b := _load(index, true)
	var id: String = a.spec.id
	check(a.points.size() == b.points.size(), id + " Länge")
	var off := 0.0
	var lean := 0.0
	var edges := 0
	for i in mini(a.points.size(), b.points.size()):
		off = maxf(off, (a.points[i] * Vector3(-1, 1, 1)).distance_to(b.points[i]))
		lean = maxf(lean, absf(a.roll[i] + b.roll[i]))
		for side: float in [-1.0, 1.0]:
			edges += int(a.is_open(i * a.spacing, side) != b.is_open(i * b.spacing, -side))
			edges += int(absf(a.wall_at(i * a.spacing) - b.wall_at(i * b.spacing)) > 0.01)
	check(off < 0.05, "%s Verlauf weicht %.2f m ab" % [id, off])
	check(lean < 0.01, "%s Neigung weicht %.2f ab" % [id, lean])
	check(edges == 0, "%s Kanten %d" % [id, edges])
	check(a.cuts.size() == b.cuts.size(), id + " Abkürzungen")
	for i in mini(a.cuts.size(), b.cuts.size()):
		check((a.cuts[i].points[20] * Vector3(-1, 1, 1)).distance_to(b.cuts[i].points[20]) < 0.1 and a.cuts[i].side == -b.cuts[i].side, "%s Abkürzung %d" % [id, i])
	for i in a.rides.size():
		for k in a.rides[i].rings.size():
			check(absf(a.rides[i].rings[k].y + b.rides[i].rings[k].y) < 0.01, "%s Ring" % id)
		for k in a.rides[i].ramps.size():
			check(absf(a.rides[i].ramps[k].y + b.rides[i].ramps[k].y) < 0.01, "%s Rampe" % id)
	# Am Looping liegt je ein Feld links und rechts, da zählt nur, dass beide da sind.
	var fields := func(track: Track, hand: float) -> Array:
		var list: Array = track.spec.pads.map(func(pad: Vector2) -> String: return "%.3f %.2f" % [pad.x, pad.y * hand])
		list.sort()
		return list
	check(fields.call(a, 1.0) == fields.call(b, -1.0), id + " Turbofelder")
	check(a.hazard_spots.size() == b.hazard_spots.size(), "%s Gefahren %d/%d" % [id, a.hazard_spots.size(), b.hazard_spots.size()])
	for zone: String in ["bridges", "tunnels"]:
		check(str(a.zones(zone)) == str(b.zones(zone)), id + " " + zone)
	a.free()
	b.free()


func _unlock() -> void:
	var file: ConfigFile = Race.Records._open()
	var before := file.encode_to_text()
	var all := GameSettings.all_classes
	GameSettings.all_classes = false
	for part in file.get_sections():
		file.erase_section(part)
	var open := func() -> Array: return range(SpeedClass.ALL.size()).filter(SpeedClass.is_open)
	check(open.call() == [0, 1, 2], "am Anfang frei: %s" % [open.call()])
	check(SpeedClass.allowed(4) == SpeedClass.STANDARD, "gesperrt gewählt")
	check(SpeedClass.step(2, 1) == 0 and SpeedClass.step(0, -1) == 2, "Weiterschalten")
	for cup in 10:
		Race.Records.add_medal(cup, 1, "150")
	check(open.call() == [0, 1, 2, 3], "nach 150 Gold frei: %s" % [open.call()])
	for cup in 10:
		Race.Records.add_medal(cup, 1, "50")
		Race.Records.add_medal(cup, 1 if cup < 9 else 2)
	check(open.call() == [0, 1, 2, 3], "ein Silber zu viel: %s" % [open.call()])
	check(SpeedClass.gold(4) == 29, "Gold gezählt: %d" % SpeedClass.gold(4))
	print(SpeedClass.hint(3), " / ", SpeedClass.hint(4))
	Race.Records.add_medal(9, 1)
	check(open.call() == [0, 1, 2, 3, 4], "alles Gold: %s" % [open.call()])
	check(int(file.get_value("pokale", "9", 0)) == 1, "100 ccm steht am alten Platz")
	GameSettings.all_classes = all
	file.clear()
	file.parse(before)
	file.save(Race.Records.PATH)
