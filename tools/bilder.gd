extends Node
## Rechnet die Bilder fürs Menü neu (ui/*.webp), nach Änderungen an Figuren, Fahrzeugen oder Pokalen:
##   godot --path . --xr-mode off res://tools/bilder.tscn -- [nur=fahrer_,pokal_] [nach=C:/…/ordner]
## Danach einmal: godot --headless --path . --import
## Die Streckenfotos (strecke_*.webp) macht tools/test/probe.tscn mit skript=res://tools/streckenfotos.gd.

const RED := Color("e0303a")
const BLUE := Color("2f7ff0")
const SUITS: Array[Color] = [Color("e0303a"), Color("2f7ff0"), Color("ff8a1e"), Color("16a8a0"), Color("ffc928"), Color("e0303a"), Color("3a6cf0")]

var _view: SubViewport
var _camera: Camera3D
var _stage: Node3D
var _only: Array = []
var _to := "res://ui"


func _ready() -> void:
	for word in OS.get_cmdline_user_args():
		if word.begins_with("nur="):
			_only = Array(word.trim_prefix("nur=").split(","))
		elif word.begins_with("nach="):
			_to = word.trim_prefix("nach=")
	_make_studio()
	for i in Characters.ALL.size():
		await _shoot("fahrer_%d" % i, Vector2i(384, 384), func() -> void: _portrait(i))
	for i in KartModel.body_count():
		await _shoot("fahrzeug_%d" % i, Vector2i(600, 400), func() -> void:
			_vehicle(i, -1, [RED, Color("ff8a1e"), Color("16a8a0"), Color("2f7ff0"), Color("8a4be8"), Color("ffc928")][i % 6], Vector3.ZERO, 0.0)
			_aim(Vector3(1.9, 1.35, -2.5), Vector3(0.0, 0.42, 0.0), 40.0))
	for i in 11:
		await _shoot("pokal_%d" % i, Vector2i(400, 400), func() -> void: _cup(i))
	await _shoot("zufall", Vector2i(400, 400), func() -> void: _cup(10))
	await _shoot("solo", Vector2i(900, 538), func() -> void:
		_vehicle(0, 0, RED, Vector3.ZERO, 0.0)
		_aim(Vector3(2.4, 1.35, -3.3), Vector3(0, 0.62, 0), 38.0))
	await _shoot("koop", Vector2i(900, 538), func() -> void:
		_vehicle(3, 13, BLUE, Vector3(0.95, 0, 0.1), 0.1)
		_vehicle(1, 1, Color("ff8a1e"), Vector3(-0.95, 0, -0.1), -0.1)
		_aim(Vector3(1.2, 1.7, -5.2), Vector3(0, 0.5, 0), 38.0))
	await _shoot("team", Vector2i(900, 538), func() -> void:
		_vehicle(4, 4, BLUE, Vector3(-1.05, 0, 0), -0.35)
		_vehicle(2, 9, RED, Vector3(1.05, 0, 0), 0.35)
		_aim(Vector3(0, 1.8, -5.4), Vector3(0, 0.5, 0), 38.0))
	await _shoot("rennen", Vector2i(900, 538), func() -> void:
		_vehicle(5, 3, Color("28a745"), Vector3(0.0, 0, -0.9), 0.0)
		_vehicle(1, 6, Color("ffc928"), Vector3(1.6, 0, 0.9), 0.0)
		_vehicle(7, 16, Color("8a4be8"), Vector3(-1.45, 0, 0.8), 0.0)
		_aim(Vector3(1.0, 1.9, -6.0), Vector3(0, 0.55, 0), 38.0))
	await _shoot("pokal", Vector2i(900, 538), _podium)
	get_tree().quit()


func _make_studio() -> void:
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_8X
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_view)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_CLEAR_COLOR
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color("cfdcff")
	world.environment.ambient_light_energy = 0.42
	world.environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	world.environment.tonemap_white = 5.0
	_view.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 150, 0)
	sun.light_energy = 1.35
	sun.light_color = Color("fff1dc")
	_view.add_child(sun)
	_camera = Camera3D.new()
	_view.add_child(_camera)
	RenderingServer.global_shader_parameter_set("himmel_oben", Color("6fb0ff"))
	RenderingServer.global_shader_parameter_set("himmel_rand", Color("eaf4ff"))
	RenderingServer.global_shader_parameter_set("himmel_boden", Color("8f8fa8"))
	RenderingServer.global_shader_parameter_set("sonne", sun.basis.z)


func _shoot(file: String, size: Vector2i, build: Callable) -> void:
	if not _only.is_empty() and not _only.any(func(word: String) -> bool: return file.begins_with(word)):
		return
	if _stage:
		_stage.free()
	_stage = Node3D.new()
	_view.add_child(_stage)
	_view.size = size * 3
	build.call()
	# Die Figuren brauchen kurz, bis sie sitzen und die Augen offen sind.
	for i in 90 if file == "pokal_3" else 24: # die Schneeflocke dreht sich erst nach vorn
		await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var picture := _view.get_texture().get_image()
	picture.convert(Image.FORMAT_RGBA8)
	picture.fix_alpha_edges()
	if not file.begins_with("fahrer_"):
		picture = _fitted(picture, size)
	picture.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
	print(file, " ", error_string(picture.save_webp("%s/%s.webp" % [_to, file], true, 0.92)))


## Schneidet so zu, dass das Motiv das Bild füllt.
func _fitted(picture: Image, size: Vector2i) -> Image:
	var used := picture.get_used_rect()
	var wide := maxi(used.size.x, ceili(float(used.size.y) * size.x / size.y)) * 1.04
	var frame := Vector2i(int(wide), int(wide * size.y / size.x))
	var out := Image.create(frame.x, frame.y, false, Image.FORMAT_RGBA8)
	out.blit_rect(picture, used, (frame - used.size) / 2)
	return out


func _aim(from: Vector3, to: Vector3, fov: float) -> void:
	_camera.fov = fov
	_camera.look_at_from_position(from, to)


func _portrait(index: int) -> void:
	var driver := Characters.driver(index, SUITS[(index + index / 7 * 3) % 7], -1, true)
	_stage.add_child(driver)
	_aim(Vector3(0.7, 1.4, -2.0), Vector3(0.0, 1.24, 0.0), 29.0)


func _vehicle(body: int, character: int, color: Color, at: Vector3, turn: float) -> void:
	var rig := KartRig.new()
	_stage.add_child(rig)
	rig.setup(KartModel.body_name(body).id, color, int(KartModel.is_bike(body)), character, false)
	rig.position = at
	rig.rotation.y = turn


func _cup(index: int) -> void:
	var mesh := Props.mesh("pokal_%d" % index)
	Toon.instance(mesh, _stage)
	var box := mesh.get_aabb()
	var middle := box.get_center()
	_aim(middle + Vector3(0.3, 0.32, 1.0).normalized() * box.size.length() * 2.2, middle, 28.0)


func _podium() -> void:
	Toon.instance(Props.mesh("treppchen"), _stage)
	for i in 3:
		var driver := Characters.driver([1, 2, 11][i], [Color("ffc928"), Color("ff5a9a"), Color("28a745")][i], -1, true)
		_stage.add_child(driver)
		driver.position = [Vector3(0, 1.03, 0), Vector3(-1.25, 0.71, 0), Vector3(1.25, 0.49, 0)][i]
		driver.rotation.y = PI
		if i == 0:
			driver.win()
		else:
			driver.cheer()
	_aim(Vector3(0.4, 2.0, 7.2), Vector3(0, 1.35, 0), 38.0)
