extends Node
## Rundenzeiten der Computergegner je Klasse und Stufe, ohne Items und ohne Gummiband.
## godot --headless --path . --xr-mode off --fixed-fps 72 res://tools/test/gegner.tscn -- korallenriff,schmiede klasse stufe

func _ready() -> void:
	await get_tree().process_frame
	GameSettings.sound = false
	GameSettings.music = 0
	var a := OS.get_cmdline_user_args()
	for id in a[0].split(","):
		Net.engine = int(a[1])
		Net.level = int(a[2])
		Net.track_index = TrackList.find(id)
		Net.choice = Net.track_index
		Net.bots = 7
		Net.laps = 5
		Net.autostart = true
		seed(1)
		var race: Race = load("res://scenes/main.tscn").instantiate()
		add_child(race)
		await get_tree().process_frame
		race.countdown = 0.02
		race.kart.set_process(false)
		var rivals := race.racers.filter(func(r: Racer) -> bool: return r is Rival)
		var times := {}
		var time := 0.0
		var falls := 0
		while times.size() < rivals.size() and time < 150.0:
			await get_tree().process_frame
			time += 1 / 72.0
			var sum := 0.0
			for r: Rival in rivals:
				r.item = Items.NONE
				r.item_next = Items.NONE
				sum += r.distance
				falls += int(is_equal_approx(r.fall_left, Racer.FALL_TIME))
				if r.distance >= race.track.length and not times.has(r.id):
					times[r.id] = time
			race.kart.distance = sum / rivals.size()
		var list := times.values()
		print("%-14s %-8s %-7s schnellster %.1f s, letzter %.1f s, Stürze %d" % [id, SpeedClass.title(Net.engine), Rival.LEVELS[Net.level].name, list.min(), list.max(), falls])
		race.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	get_tree().quit()
