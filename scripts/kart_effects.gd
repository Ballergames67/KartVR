class_name KartEffects
extends Node3D
## Dauerwirkungen am Kart: Schutzschild, Turboflammen, Drift- und Bodenfunken, Staub.
## Als Kind ans Kart hängen (Ursprung am Boden) und jeden Schritt show_shield/show_boost/dust aufrufen.

var _shield: MeshInstance3D
var _flame: MeshInstance3D
var _bits: Bits
var _shield_time := -1.0
var _boost_time := -1.0
var _clock := 0.0
var _wait := 0.0
## Fahrtwind beim Turbo, nur im eigenen Kart
var _wind: MultiMesh
var _wind_node: MultiMeshInstance3D
var _streaks: Array[Vector3] = []
## Vorbeisausende Striche verstärken das Gefühl von Bewegung und damit Übelkeit.
var _wind_wanted := true

const STREAKS := 18


## mine: beim eigenen Kart liegt die Schutzhülle weiter außen, damit sie nicht stört.
func setup(vehicle := 0, mine := false) -> void:
	_shield = MeshInstance3D.new()
	_shield.mesh = ItemModels.part("schild")
	_shield.position = Vector3(0, 0.7, 0)
	_shield.set_meta("size", 2.5 if mine else 1.75)
	_shield.visible = false
	add_child(_shield)
	_flame = MeshInstance3D.new()
	_flame.mesh = ItemModels.part("flammen_rad" if vehicle == 1 else "flammen")
	_flame.visible = false
	add_child(_flame)
	_bits = Bits.make("bit_funke", 28, self)
	_bits.gravity = 6.0
	if mine:
		_build_wind()


## Lange Striche sausen links, rechts und oben vorbei. Der Blick nach vorn bleibt frei.
func _build_wind() -> void:
	_wind = MultiMesh.new()
	_wind.transform_format = MultiMesh.TRANSFORM_3D
	_wind.use_colors = true
	var streak := Toon.tube(0.02, 0.02, 1.0)
	_wind.mesh = streak
	_wind.instance_count = STREAKS
	_wind_node = MultiMeshInstance3D.new()
	_wind_node.multimesh = _wind
	var paint := Toon.glow(Color.WHITE)
	paint.vertex_color_use_as_albedo = true
	paint.disable_fog = true
	_wind_node.material_override = paint
	_wind_node.custom_aabb = AABB(Vector3(-5, -1, -20), Vector3(10, 6, 26))
	_wind_node.visible = false
	add_child(_wind_node)
	for i in STREAKS:
		_streaks.append(_new_streak(randf_range(-16.0, 2.0)))
		_wind.set_instance_color(i, [Color.WHITE, Color("ffe27a"), Color("ffb04a")][i % 3])


func _new_streak(z: float) -> Vector3:
	var turn := randf_range(-0.35, PI + 0.35)
	return Vector3(cos(turn) * randf_range(2.1, 3.6), 1.1 + sin(turn) * randf_range(1.5, 2.6), z)


func show_shield(on: bool) -> void:
	if on and _shield_time < 0.0:
		_shield_time = 0.0
		_shield.visible = true
		_bits.burst(global_position + Vector3.UP * 0.8, 12, 3.0, 3.0, 0.8, 0.6, [Color("7fe9ff")], 1.0)
	elif not on and _shield_time >= 0.0:
		_shield_time = -1.0
		_shield.visible = false
		_bits.burst(global_position + Vector3.UP * 0.8, 16, 4.5, 3.0, 1.0, 0.6, [Color("7fe9ff"), Color.WHITE], 1.5)


func show_boost(on: bool) -> void:
	if on and _boost_time < 0.0:
		_boost_time = 0.0
		_flame.visible = true
		_wind_wanted = GameSettings.comfort == 0
		_bits.burst(global_transform * Vector3(0, 0.4, 1.3), 14, 3.0, 2.5, 0.9, 0.5, [Color("ffc83a"), Color("ff7a1e")], 0.2)
	elif not on:
		_boost_time = -1.0
		_flame.visible = false


## Funken oder Staub von den Hinterrädern. strength 0..1, color passend zum Untergrund.
func dust(strength: float, color := Color("ffd46a")) -> void:
	_wait -= get_process_delta_time() * strength
	if strength <= 0.05 or _wait > 0.0:
		return
	_wait = 0.03
	var side := -0.62 if randf() < 0.5 else 0.62
	_bits.emit(global_transform * Vector3(side, 0.08, 0.85), global_basis * Vector3(side * 1.5, 1.2 + randf(), 2.0 + randf() * 2.0), 0.45, 0.4, color)


## Funken vom Hinterrad beim Driften, die Farbe zeigt die Ladung.
func drift(angle: float, _delta: float, color := Drift.COLORS[0]) -> void:
	if absf(angle) > 0.1:
		dust(1.0, color)


func _process(delta: float) -> void:
	_clock += delta
	if _shield_time >= 0.0:
		_shield_time += delta
		var size: float = _shield.get_meta("size") * ItemModels.spring(_shield_time, 12.0, 6.0)
		_shield.scale = Vector3.ONE * maxf(size, 0.001) * (1.0 + 0.012 * sin(_clock * 6.0))
		_shield.rotation = Vector3(sin(_clock * 0.7) * 0.2, _clock * 0.8, 0)
	if _wind_node:
		_wind_node.visible = _boost_time >= 0.0 and _wind_wanted
	if _boost_time >= 0.0:
		_boost_time += delta
		var kick := 1.0 + 0.9 * exp(-_boost_time * 5.0)
		_flame.scale = Vector3(1, 1, kick * (1.0 + 0.16 * sin(_clock * 47.0) + 0.1 * sin(_clock * 83.0)))
		if _wind_node:
			for i in STREAKS:
				_streaks[i].z += delta * 34.0
				if _streaks[i].z > 3.0:
					_streaks[i] = _new_streak(-16.0)
				# Kurz vor dem Fahrer am längsten
				var long := 1.4 * clampf((_streaks[i].z + 16.0) / 5.0, 0.0, 1.0)
				_wind.set_instance_transform(i, Transform3D(Basis(Vector3.RIGHT, PI / 2.0) * Basis.from_scale(Vector3(1, long + 0.01, 1)), _streaks[i]))
