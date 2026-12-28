class_name OilTrail
extends Node3D
## Ölspur: Eine Sekunde lang lässt der Fahrer schwarze Lachen fallen. Andere rutschen darin und werden langsamer,
## die Wirkung rechnet jedes Gerät für sein eigenes Fahrzeug aus.

const POUR_TIME := 1.0
const LIFETIME := 18.0
const GAP := 1.3
const RADIUS := 1.35
const MAX_SPOTS := 40

var race: Race
var thrower: Racer
var _age := 0.0
var _last := -INF
## Meter seit dem Start, Meter rechts der Mitte, Höhe über der Linie
var _spots: PackedVector3Array = []
var _places: Array[Transform3D] = []
var _multi: MultiMesh


func start(p_race: Race, p_thrower: Racer) -> void:
	race = p_race
	thrower = p_thrower
	_multi = MultiMesh.new()
	_multi.transform_format = MultiMesh.TRANSFORM_3D
	_multi.mesh = _puddle()
	_multi.instance_count = MAX_SPOTS
	_multi.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = _multi
	node.custom_aabb = AABB(Vector3.ONE * -2000, Vector3.ONE * 4000)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


## Unregelmäßiger flacher Fleck, zwei Meter groß
static func _puddle() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 24:
		for k: int in [-1, i, i + 1]:
			var turn := TAU * (k % 24) / 24.0
			var out := 1.0 + 0.09 * sin(turn * 3.0) + 0.06 * sin(turn * 5.0 + 1.0)
			var at := Vector3.ZERO if k < 0 else Vector3(cos(turn), 0, sin(turn)) * out
			tool.set_normal(Vector3.UP)
			tool.set_uv(Vector2(0.0 if k < 0 else 1.0, 0.0))
			tool.add_vertex(at)
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/oil.gdshader")
	tool.set_material(paint)
	return tool.commit()


func _process(delta: float) -> void:
	_age += delta
	if _age > LIFETIME:
		queue_free()
		return
	if _age < POUR_TIME and is_instance_valid(thrower) and absf(thrower.distance - _last) > GAP and _spots.size() < MAX_SPOTS:
		_drop()
	# Jede Lache breitet sich aus, am Ende trocknet alles ein.
	var fade := 1.0 - smoothstep(LIFETIME - 1.5, LIFETIME, _age)
	if _age < POUR_TIME + 1.0 or fade < 1.0:
		for i in _places.size():
			var grown := ItemModels.spring(maxf(_age - i * POUR_TIME / _places.size(), 0.0), 9.0, 6.0) * fade
			_multi.set_instance_transform(i, _places[i].scaled_local(Vector3.ONE * maxf(RADIUS * grown, 0.001)))


func _drop() -> void:
	var track := race.track
	# Hinter dem Heck, nicht unter dem eigenen Fahrzeug
	var at := thrower.distance - 1.4
	_last = thrower.distance
	var place := track.frame_at(at).translated_local(Vector3(thrower.lateral, thrower.height + 0.05 + 0.002 * (_spots.size() % 5), 0))
	place.basis = place.basis * Basis(Vector3.RIGHT, atan(track.slope_at(at))) * Basis(Vector3.UP, _spots.size() * 1.9)
	_spots.append(Vector3(at, thrower.lateral, thrower.height))
	_places.append(place)
	_multi.visible_instance_count = _places.size()


func _is_foe(racer: Racer) -> bool:
	return racer != thrower and not (is_instance_valid(thrower) and race.same_team(racer, thrower))


func catches(racer: Racer) -> bool:
	if not _is_foe(racer) or _age > LIFETIME - 0.8:
		return false
	for spot in _spots:
		var along := wrapf(racer.distance - spot.x, -race.track.length / 2.0, race.track.length / 2.0)
		if absf(along) < RADIUS + 0.4 and absf(racer.lateral - spot.y) < RADIUS + 0.3 and absf(racer.height - spot.z) < 1.0:
			return true
	return false


## Für Computergegner und GPS: Lachen voraus als Meter rechts der Mitte und nötiger Abstand
func spots_ahead(racer: Racer, reach: float) -> Array[Vector2]:
	var found: Array[Vector2] = []
	if not _is_foe(racer):
		return found
	for i in range(0, _spots.size(), 4):
		if fposmod(_spots[i].x - racer.distance, race.track.length) < reach:
			found.append(Vector2(_spots[i].y, RADIUS + 0.9))
	return found
