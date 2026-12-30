extends SceneTree
## Schreibt web/pakete.json: welche Modellpackungen jede Strecke braucht. Der Browser lädt sie erst mit der Strecke.
## Nach neuen Modellen oder Strecken einmal aufrufen:
##   godot --headless --path . --xr-mode off --fixed-fps 60 -s tools/web_pakete.gd
## Mit -- teil=0/4 nur jede vierte Strecke, das Ergebnis landet dann in web/pakete_0.json.

const SECONDS := 25.0


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	var net: Node = root.get_node("Net")
	var props: GDScript = load("res://scripts/props.gd")
	var all: Array = load("res://scripts/track_list.gd").ALL
	var part := 0
	var parts := 1
	for word in OS.get_cmdline_user_args():
		if word.begins_with("teil="):
			part = int(word.trim_prefix("teil=").get_slice("/", 0))
			parts = int(word.get_slice("/", 1))
	var found := {}
	for i in range(part, all.size(), parts):
		props.asked.clear()
		props._packs.clear()
		props._cache.clear()
		net.track_index = i
		net.bots = 11
		net.level = 2
		net.autostart = true
		change_scene_to_file("res://scenes/main.tscn")
		# Eine Weile fahren lassen, damit auch Items, Treffer und Verwandlungen vorkommen.
		for k in int(SECONDS * 60.0):
			await process_frame
		var names: Array = props.asked.keys()
		names.sort()
		found[all[i].id] = names
		print(all[i].id, " ", names.size())
	var file := FileAccess.open("res://web/pakete.json" if parts == 1 else "res://web/pakete_%d.json" % part, FileAccess.WRITE)
	file.store_string(JSON.stringify(found, "\t", false) + "\n")
	quit()
