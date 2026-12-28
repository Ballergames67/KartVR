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
## Spritzer, solange es herausläuft
var _drops: Bits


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
	_drops = Bits.make("bit_tropfen", 20, self)


## Unregelmäßiger flacher Fleck, zwei Meter groß, dazu ein paar Spritzer. UV.x läuft zum Rand, UV2 zeigt nach außen.
static func _puddle() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blot := func(middle: Vector3, size: float, edges: int, wild: float) -> void:
		var corner := func(i: int, part: float) -> void:
			var turn := TAU * (i % edges) / edges
			var out := Vector3(cos(turn), 0, sin(turn))
			tool.set_normal(Vector3.UP)
			tool.set_uv(Vector2(part, 0.0))
			tool.set_uv2(Vector2(out.x, out.z))
			tool.add_vertex(middle + out * part * size * (1.0 + wild * (0.09 * sin(turn * 3.0) + 0.06 * sin(turn * 5.0 + 1.0) + 0.05 * sin(turn * 8.0 + 2.0))))
		for i in edges:
			for ring: Array in [[0.0, 0.6], [0.6, 1.0]]:
				corner.call(i, ring[0])
				corner.call(i, ring[1])
				corner.call(i + 1, ring[1])
				if ring[0] > 0.0:
					corner.call(i, ring[0])
					corner.call(i + 1, ring[1])
					corner.call(i + 1, ring[0])
	blot.call(Vector3.ZERO, 1.0, 40, 1.0)
	for i in 5:
		blot.call(Vector3(cos(i * 2.2), 0, sin(i * 2.2)) * (1.12 + 0.05 * (i % 3)), 0.07 + 0.025 * (i % 3), 10, 0.0)
	tool.index()
	tool.set_material(ItemModels.paint("oil"))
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
	place.basis = place.basis * Basis(Vector3.RIGHT, atan(track.slope_at(at)))
	if absf(thrower.lateral) > track.wall_at(at) + 2.0: # auf einer Abkürzung: dort, wo das Fahrzeug wirklich ist
		place = thrower.global_transform.orthonormalized().translated_local(Vector3(0, 0.05 + 0.002 * (_spots.size() % 5), 1.4))
	place.basis = place.basis * Basis(Vector3.UP, _spots.size() * 1.9)
	_spots.append(Vector3(at, thrower.lateral, thrower.height))
	_places.append(place)
	_drops.floor_y = place.origin.y
	for i in 5:
		var turn := randf() * TAU
		_drops.emit(place.origin + Vector3.UP * 0.35, thrower.velocity() * 0.35 + Vector3(cos(turn) * 2.2, 2.0 + randf() * 1.5, sin(turn) * 2.2), 0.5 + 0.4 * randf(), 0.5, Color(0.05, 0.045, 0.07), 3.0)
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
