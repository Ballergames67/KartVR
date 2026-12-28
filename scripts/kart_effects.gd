class_name KartEffects
extends Node3D
## Dauerwirkungen am Kart: Schutzhülle, Turboflammen, Driftfunken und Reifenqualm.
## Als Kind ans Kart hängen (Ursprung am Boden) und jeden Schritt show_shield/show_boost/dust aufrufen.

var _shield: MeshInstance3D
var _flame: MeshInstance3D
## Funkenstriche und Reifenqualm
var _bits: Bits
var _smoke: Bits
var _shield_time := -1.0
## Läuft, wenn die Hülle nach einem Treffer zerplatzt
var _burst_time := -1.0
var _boost_time := -1.0
var _clock := 0.0
var _wait := 0.0
var _turn := 0
var _drift_level := 0
## Fahrtwind beim Turbo, nur im eigenen Kart
var _wind: MultiMesh
var _wind_node: MultiMeshInstance3D
var _streaks: Array[Vector3] = []
## Vorbeisausende Striche verstärken das Gefühl von Bewegung und damit Übelkeit.
var _wind_wanted := true

const STREAKS := 18
const BURST_TIME := 0.6


## mine: beim eigenen Kart liegt die Schutzhülle weiter außen, damit sie nicht stört.
func setup(vehicle := 0, mine := false) -> void:
	_shield = MeshInstance3D.new()
	_shield.mesh = ItemModels.part("schild_innen" if mine else "schild")
	_shield.position = Vector3(0, 0.7, 0)
	_shield.set_meta("size", 2.5 if mine else 1.75)
	_shield.visible = false
	add_child(_shield)
	_flame = MeshInstance3D.new()
	_flame.mesh = ItemModels.part("flammen_rad" if vehicle == 1 else "flammen")
	_flame.set_meta("root", 0.9 if vehicle == 1 else 1.1)
	_flame.visible = false
	add_child(_flame)
	_bits = Bits.make("bit_strich", 44, self)
	_bits.gravity = 9.0
	_bits.streak = true
	_smoke = Bits.make("bit_rauch", 16, self)
	_smoke.gravity = -0.9
	_smoke.drag = 2.2
	_smoke.puff = true
	_smoke.near = 2.2
	_bits.near = 1.6
	if mine:
		_build_wind()


## Lange Striche sausen links, rechts und oben vorbei. Der Blick nach vorn bleibt frei.
func _build_wind() -> void:
	_wind = MultiMesh.new()
	_wind.transform_format = MultiMesh.TRANSFORM_3D
	_wind.use_colors = true
	_wind.mesh = ItemModels.part("strich")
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
		_burst_time = -1.0
		_shield.visible = true
		_shield.set_instance_shader_parameter("stand", -1.0)
		_bits.burst(global_position + Vector3.UP * 0.8, 12, 3.0, 3.0, 0.8, 0.6, [Color("7fe9ff")], 1.0)
	elif not on and _shield_time >= 0.0:
		# Vor Ablauf der Zeit weg heißt: Sie hat einen Treffer abgefangen und zerspringt.
		var caught := _shield_time < Racer.SHIELD_TIME - 0.15
		_burst_time = 0.0 if caught else BURST_TIME * 0.55
		_shield_time = -1.0
		_bits.burst(global_position + Vector3.UP * 0.8, 20 if caught else 8, 7.0 if caught else 3.0, 4.0, 1.1, 0.6, [Color("7fe9ff"), Color.WHITE], 1.5)


func show_boost(on: bool) -> void:
	if on and _boost_time < 0.0:
		_boost_time = 0.0
		_flame.visible = true
		_wind_wanted = GameSettings.comfort == 0
		_bits.burst(global_transform * Vector3(0, 0.5, 1.4), 14, 4.5, 2.5, 0.9, 0.5, [Color("ffe27a"), Color("ff7a1e")], 0.2)
	elif not on:
		_boost_time = -1.0
		_flame.visible = false


## Funken und Qualm von den Hinterrädern beim Driften. Die Farbe zeigt die Ladung,
## mit jeder Stufe sprühen sie dichter, höher und länger.
func drift(angle: float, delta: float, color := Drift.COLORS[0]) -> void:
	if absf(angle) <= 0.1:
		_drift_level = 0
		return
	var level := maxi(Drift.COLORS.find(color), 0)
	if level > _drift_level:
		for side: float in [-0.62, 0.62]:
			_bits.burst(global_transform * Vector3(side, 0.15, 0.85), 7, 3.5, 3.5, 0.9, 0.45, [color, Color.WHITE], 0.1)
	_drift_level = level
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.034 - 0.006 * level
	_turn += 1
	var side := -0.62 if _turn % 2 == 0 else 0.62
	# Das Heck schiebt nach außen, dorthin fliegen auch die Funken.
	var out := side * 1.2 - signf(angle) * 1.6
	var wheel := global_transform * Vector3(side, 0.07, 0.88)
	for i in 1 + int(level > 1):
		_bits.emit(wheel, global_basis * Vector3(out + randf_range(-1.0, 1.0), 1.6 + 0.8 * level + randf() * 1.6, 2.5 + randf() * 3.5), 0.42 + 0.13 * level, 0.3 + 0.06 * level, color.lerp(Color.WHITE, 0.55 * randf()))
	if _turn % 3 == 0:
		_smoke.emit(wheel, global_basis * Vector3(out * 0.5, 0.5, 1.6), 1.0 + 0.5 * randf(), 0.55, Color(0.82, 0.83, 0.87), 1.5)


func _process(delta: float) -> void:
	_clock += delta
	if _shield_time >= 0.0:
		_shield_time += delta
		var size: float = _shield.get_meta("size") * ItemModels.spring(_shield_time, 12.0, 6.0)
		_shield.scale = Vector3.ONE * maxf(size, 0.001) * (1.0 + 0.012 * sin(_clock * 6.0))
		_shield.rotation = Vector3(sin(_clock * 0.7) * 0.2, _clock * 0.8, 0)
	elif _burst_time >= 0.0:
		_burst_time += delta
		_shield.set_instance_shader_parameter("stand", minf(_burst_time / BURST_TIME, 1.0))
		if _burst_time >= BURST_TIME:
			_burst_time = -1.0
			_shield.visible = false
	if _wind_node:
		_wind_node.visible = _boost_time >= 0.0 and _wind_wanted
	if _boost_time >= 0.0:
		_boost_time += delta
		var kick := 1.0 + 0.9 * exp(-_boost_time * 5.0)
		# Streckt sich vom Auspuff weg. Das Flackern steckt im Shader.
		_flame.scale = Vector3(1, 1, kick)
		_flame.position.z = _flame.get_meta("root") * (1.0 - kick)
		if _wind_node:
			for i in STREAKS:
				_streaks[i].z += delta * 34.0
				if _streaks[i].z > 3.0:
					_streaks[i] = _new_streak(-16.0)
				# Kurz vor dem Fahrer am längsten
				var long := 1.4 * clampf((_streaks[i].z + 16.0) / 5.0, 0.0, 1.0)
				_wind.set_instance_transform(i, Transform3D(Basis(Vector3.RIGHT, -PI / 2.0) * Basis.from_scale(Vector3(0.022, long + 0.01, 0.022)), _streaks[i]))
