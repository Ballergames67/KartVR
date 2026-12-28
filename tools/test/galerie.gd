extends Node3D
func _ready() -> void:
	GameSettings.sound = false; GameSettings.music = 0
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color("6f93b8")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color.WHITE; env.environment.ambient_light_energy = 0.5
	add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.8, 0.6, 0); add_child(sun)
	var cam := Camera3D.new(); cam.position = Vector3(0, 0, 6.2); cam.fov = 40; add_child(cam)
	var list: Array = range(13).map(func(i): return Items.mesh(i)); list.append(ItemShapes.mesh("warnung")); list.append(ItemShapes.mesh("blitz"))
	for i in list.size():
		var n := Toon.instance(list[i], self, Transform3D(Basis(Vector3.RIGHT, 0.3) * Basis(Vector3.UP, 2.6 if i < 2 else (0.7 if i != 13 else 0.0)), Vector3((i % 5 - 2) * 1.45, 1.35 - (i / 5) * 1.35, 0)))
		print(i, " ", list[i].get_aabb().size, " tris ", list[i].surface_get_array_index_len(0) / 3)
	for i in 4: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("C:/Users/Playzify/AppData/Local/Temp/claude/s/635039860174/scratchpad/galerie.png"); get_tree().quit()
