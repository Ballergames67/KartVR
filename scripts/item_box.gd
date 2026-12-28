class_name ItemBox
extends Node3D
## Schwebende Itembox. Zerspringt beim Einsammeln in Splitter ihrer eigenen Farben und ploppt kurz darauf wieder auf.

const RESPAWN := 2.0

var race: Race
var index := 0
var _wait := 0.0
var _cube: Node3D
## Zeit seit dem Wiederauftauchen
var _back := 9.0
## Splitter und Funken für alle Boxen gemeinsam, sie gehören der ersten.
var _shards: Bits
var _sparks: Bits
var _paint: PackedColorArray
static var _tints: Dictionary[Mesh, PackedColorArray] = {}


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
	if race.boxes.is_empty() or race.boxes[0] == self:
		_shards = Bits.make("bit_splitter", 48, race)
		_shards.gravity = 11.0
		_shards.near = 3.2
		_sparks = Bits.make("bit_strich", 32, race)
		_sparks.streak = true
		_sparks.near = 3.2
		_sparks.gravity = 5.0
	else:
		_shards = race.boxes[0]._shards
		_sparks = race.boxes[0]._sparks
	if not _tints.has(mesh):
		_tints[mesh] = _colors_of(mesh)
	_paint = _tints[mesh]
	var far := _far_mesh(mesh)
	Toon.instance(mesh, _cube).visibility_range_end = 18.0 if far else 110.0
	if far:
		var distant := Toon.instance(far, _cube)
		distant.visibility_range_begin = 18.0
		distant.visibility_range_end = 130.0


static func _far_mesh(mesh: Mesh) -> ArrayMesh:
	for file: String in ["boxes", "items"]:
		var pack: ModelPack = Props.pack(file)
		if pack.meshes.has(mesh.resource_name + "_lod"):
			var found: ArrayMesh = pack.meshes[mesh.resource_name + "_lod"]
			found.surface_set_material(0, Props.paint_for(found))
			return found
	return null


## Ein paar Farben aus dem Modell, für die Splitter
static func _colors_of(mesh: Mesh) -> PackedColorArray:
	var all: PackedColorArray = mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var found := PackedColorArray()
	for i in 60:
		found.append(Color(all[(i * 7919 + 131) % all.size()], 1.0))
	# Die kräftigsten Farben zuerst, Grau und Schwarz machen keine Freude.
	var order := Array(found)
	order.sort_custom(func(a: Color, b: Color) -> bool: return (a.s + 0.15) * a.v > (b.s + 0.15) * b.v)
	return PackedColorArray(order.slice(0, 24))


func take() -> void:
	_wait = RESPAWN
	visible = false
	if global_position.distance_to(race.kart.global_position) < 70.0:
		_shatter()


## Die Splitter fliegen im Ring auseinander und nehmen den Schwung des Fahrers mit, vor seinen Augen bleibt es frei.
func _shatter() -> void:
	var speed := Vector3.ZERO
	var near := 6.0
	for racer in race.racers:
		var gap := racer.global_position.distance_to(global_position)
		if gap < near:
			near = gap
			speed = racer.velocity()
	var ahead := speed.normalized() if speed.length() > 1.0 else -global_basis.z
	var side := ahead.cross(Vector3.UP).normalized()
	var up := side.cross(ahead)
	var middle := global_position + Vector3.UP * 1.1
	_shards.floor_y = global_position.y + 0.05
	for i in 14:
		var out := side * cos(TAU * i / 14.0) + up * sin(TAU * i / 14.0)
		_shards.emit(middle + out * randf_range(0.5, 0.75), speed * randf_range(0.55, 0.95) + out * randf_range(3.0, 6.0) + Vector3.UP * 1.5, randf_range(0.7, 1.4), randf_range(0.6, 0.95), _paint[randi() % _paint.size()], 9.0)
	for i in 12:
		var out := side * cos(TAU * i / 12.0) + up * sin(TAU * i / 12.0)
		_sparks.emit(middle + out * 0.7, speed * 0.6 + out * randf_range(6.0, 9.0), 0.8, randf_range(0.3, 0.5), [Color("ffe9a0"), Color("ffd24a"), Color.WHITE].pick_random())


func _process(delta: float) -> void:
	if _wait > 0.0:
		_wait -= delta
		visible = _wait <= 0.0
		_back = 0.0
		return
	_cube.rotation += Vector3(0.6, 1.4, 0.3) * delta
	if _back < 1.2:   # ploppt federnd wieder auf
		_back += delta
		_cube.scale = Vector3.ONE * maxf(ItemModels.spring(_back, 13.0, 6.5) if _back < 1.2 else 1.0, 0.01)
		_cube.rotation.y += delta * 9.0 * exp(-_back * 4.0)
	if not Net.is_host():
		return
	for racer in race.racers:
		if racer.global_position.distance_to(global_position) < 1.7:
			Net.box_taken(index)
			race.give_item(racer)
			return
