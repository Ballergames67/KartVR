class_name ComfortView
extends MeshInstance3D
## Dunkelt bei Kurven, Rucken und Hügeln den Rand des Blickfelds weich ab. Das hilft gegen Übelkeit,
## weil am Rand die meiste Bewegung ankommt. Das eigene Fahrzeug bleibt als ruhiger Halt immer sichtbar:
## Der Ring liegt auf einer Hülle knapp außerhalb des Karts, nicht direkt vor den Augen.

## Halber Blickwinkel in Grad, ab dem abgedunkelt wird: beim ruhigen Fahren und bei starker Bewegung.
const CALM: Array[float] = [70.0, 54.0, 42.0]
const BUSY: Array[float] = [70.0, 40.0, 26.0]
## Halbachsen der Hülle je Gestalt: Auto, Flugzeug, U-Boot, Jetski
const SIZES: Array[Vector3] = [Vector3(1.35, 1.9, 2.1), Vector3(2.9, 1.9, 2.3), Vector3(1.75, 1.95, 2.4), Vector3(1.5, 1.9, 2.4)]
const SOFT := 15.0
const RINGS := 7
const SEGMENTS := 56

## 0 = ruhige Fahrt, 1 = starke Bewegung
var need := 0.0
var _size := SIZES[0]
var _paint: ShaderMaterial
var _last_speed := 0.0
var _last_yaw := 0.0
var _last_height := 0.0


func setup(color: Color) -> void:
	_paint = ShaderMaterial.new()
	_paint.shader = preload("res://shaders/comfort.gdshader")
	_paint.set_shader_parameter("color", color)
	_paint.render_priority = 60
	mesh = _ring()
	material_override = _paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Die Lage rechnet der Shader aus, die Hülle des Netzes stimmt deshalb nicht.
	custom_aabb = AABB(Vector3(-4, -4, -4), Vector3(8, 8, 8))
	visible = false


## UV.x: 0 innen bis 1 außen, UV.y: rund herum.
func _ring() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in RINGS + 1:
		for s in SEGMENTS + 1:
			tool.set_uv(Vector2(float(r) / RINGS, float(s) / SEGMENTS))
			tool.add_vertex(Vector3.ZERO)
	for r in RINGS:
		for s in SEGMENTS:
			var a := r * (SEGMENTS + 1) + s
			for i: int in [a, a + 1, a + SEGMENTS + 1, a + 1, a + SEGMENTS + 2, a + SEGMENTS + 1]:
				tool.add_index(i)
	return tool.commit()


func update(kart: Kart, delta: float) -> void:
	var level := GameSettings.comfort
	var turn := absf(rad_to_deg(angle_difference(_last_yaw, kart.yaw))) / maxf(delta, 0.001)
	var jolt := absf(kart.speed - _last_speed) / maxf(delta, 0.001)
	var lift := absf(kart.global_position.y - _last_height) / maxf(delta, 0.001)
	_last_yaw = kart.yaw
	_last_speed = kart.speed
	_last_height = kart.global_position.y
	visible = level > 0 and kart.race.started and kart.hud.visible
	if not visible:
		need = 0.0
		return
	var goal := smoothstep(8.0, 40.0, turn)
	goal = maxf(goal, clampf(jolt / 24.0, 0.0, 0.8))
	goal = maxf(goal, smoothstep(0.8, 4.0, lift) * 0.7)
	if kart.race.track.loop_at(kart.distance) or kart.spin_left > 0.0 or kart.fall_left > 0.0:
		goal = 1.0
	# Schnell da, langsam wieder weg, damit der Rand nicht pumpt.
	need = lerpf(need, goal, 1.0 - exp(-delta / (0.12 if goal > need else 0.6)))
	var moving := smoothstep(2.0, 9.0, absf(kart.speed))
	var inner := lerpf(CALM[level], BUSY[level], need)
	_paint.set_shader_parameter("inner", deg_to_rad(inner))
	_paint.set_shader_parameter("soft", deg_to_rad(SOFT))
	_paint.set_shader_parameter("strength", maxf(moving, need))
	# Flügel, Rumpf und Blase gehören zum Fahrzeug und bleiben deshalb innerhalb der Hülle.
	_size = _size.lerp(SIZES[kart.mode], 1.0 - exp(-5.0 * delta))
	_paint.set_shader_parameter("size", _size)
