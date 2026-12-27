class_name ItemBox
extends Node3D
## Schwebende Itembox. Taucht kurz nach dem Einsammeln wieder auf.

const RESPAWN := 2.0

var race: Race
var index := 0
var _wait := 0.0
var _cube: Node3D


## Modell der Itembox. kind kommt aus dem Aussehen der Strecke (Schlüssel box).
static func shared_mesh(kind := "standard") -> ArrayMesh:
	var file := "items" if kind == "standard" else "boxes"
	var mesh := Props.packed(file, "box_" + kind)
	mesh.surface_set_material(0, Props.paint_for(mesh))
	return mesh


func setup(p_race: Race, mesh: Mesh) -> void:
	race = p_race
	# Nah die feine, fern die grobe Fassung. Das Fragezeichen steckt im Modell.
	_cube = Node3D.new()
	_cube.position.y = 1.1
	add_child(_cube)
	var far := _far_mesh(mesh)
	Toon.instance(mesh, _cube).visibility_range_end = 26.0 if far else 110.0
	if far:
		var distant := Toon.instance(far, _cube)
		distant.visibility_range_begin = 26.0
		distant.visibility_range_end = 130.0


static func _far_mesh(mesh: Mesh) -> ArrayMesh:
	for file: String in ["boxes", "items"]:
		var pack: ModelPack = Props.pack(file)
		if pack.meshes.has(mesh.resource_name + "_lod"):
			var found: ArrayMesh = pack.meshes[mesh.resource_name + "_lod"]
			found.surface_set_material(0, Props.paint_for(found))
			return found
	return null


func take() -> void:
	_wait = RESPAWN
	visible = false


func _process(delta: float) -> void:
	if _wait > 0.0:
		_wait -= delta
		visible = _wait <= 0.0
		return
	_cube.rotation += Vector3(0.6, 1.4, 0.3) * delta
	if not Net.is_host():
		return
	for racer in race.racers:
		if racer.global_position.distance_to(global_position) < 1.7:
			Net.box_taken(index)
			race.give_item(racer)
			return
