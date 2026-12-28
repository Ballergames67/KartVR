extends SceneTree
## Zeigt alle Modelle einer Packung in einem Raster: godot --path . --xr-mode off -s tools/test/schau.gd -- pack=gefahren bild=C:/…/x.png [spalten=8] [muster=pendel,schlot]

func _initialize() -> void:
	var args := {pack = "gefahren", bild = "user://schau.png", spalten = "8", muster = ""}
	for word in OS.get_cmdline_user_args():
		args[word.get_slice("=", 0)] = word.get_slice("=", 1)
	var meshes: Dictionary = load("res://models/%s.res" % args.pack).meshes
	var names: Array = meshes.keys().filter(func(n: String) -> bool:
		return not n.ends_with("_lod") and (args.muster == "" or Array(args.muster.split(",")).any(func(m: String) -> bool: return m in n)))
	var cols := int(args.spalten)
	var rows := ceili(names.size() / float(cols))
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.45, 0.55, 0.66)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.7, 0.8, 1.0)
	env.environment.ambient_light_energy = 0.6
	env.environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.environment.tonemap_white = 5.0
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 35, 0)
	sun.light_energy = 1.5
	world.add_child(sun)
	RenderingServer.global_shader_parameter_set("sonne", sun.basis.z)
	for i in names.size():
		var node := MeshInstance3D.new()
		node.mesh = meshes[names[i]]
		node.material_override = load("res://scripts/props.gd").paint_for(node.mesh)
		var box := node.mesh.get_aabb()
		var size := 2.3 / box.size.length()
		var at := Vector3((i % cols - (cols - 1) / 2.0) * 2.2, ((rows - 1) / 2.0 - i / cols) * 2.2, 0)
		var turn := Basis(Vector3.RIGHT, 0.35) * Basis(Vector3.UP, 0.6)
		node.transform = Transform3D(turn.scaled(Vector3.ONE * size), at - turn * box.get_center() * size)
		world.add_child(node)
		var label := Label3D.new()
		label.text = "%s %dk" % [names[i], node.mesh.surface_get_array_index_len(0) / 3000]
		label.pixel_size = 0.006
		label.position = at + Vector3(0, -1.0, 1.4)
		world.add_child(label)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = rows * 2.2
	camera.position.z = 20
	world.add_child(camera)
	root.size = Vector2i(cols * 240, rows * 240)
	for i in 8:
		await process_frame
	root.get_texture().get_image().save_png(args.bild)
	quit()
