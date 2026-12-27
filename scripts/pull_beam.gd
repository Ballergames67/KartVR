class_name PullBeam
extends Node3D
## Magnet auf der Haube und ein leuchtender Strahl zum Vordermann, solange der Magnet zieht.

const NOSE := Vector3(0, 0.85, -1.25)

var _magnet: MeshInstance3D
var _beam: MeshInstance3D
var _rings: MeshInstance3D
var _clock := 0.0


func _ready() -> void:
	_magnet = Toon.instance(Items.mesh(Items.MAGNET), self, Transform3D(Basis.from_scale(Vector3.ONE * 0.7), NOSE))
	_beam = Toon.instance(Toon.tube(0.05, 0.05, 1.0), self)
	_beam.material_override = Toon.glow(Color(0.5, 0.9, 1.0, 0.55))
	_beam.top_level = true
	_rings = Toon.instance(ItemModels.part("opfer_magnet"), self)
	_rings.top_level = true


func point_to(target: Racer) -> void:
	visible = target != null
	if target == null:
		return
	_clock += get_process_delta_time()
	var from := global_transform * NOSE
	var to := target.global_position + Vector3.UP * 0.6
	var way := to - from
	if way.length() < 0.5:
		return
	var turn := Basis.looking_at(way)
	_magnet.global_basis = turn * Basis(Vector3.RIGHT, -PI / 2) * Basis.from_scale(Vector3.ONE * (0.7 + 0.05 * sin(_clock * 20.0)))
	_beam.global_transform = Transform3D(turn * Basis(Vector3.RIGHT, PI / 2) * Basis.from_scale(Vector3(1.0 + 0.5 * sin(_clock * 30.0), way.length(), 1.0)), from + way / 2)
	_rings.global_transform = Transform3D(Basis(Vector3.UP, _clock * 5.0), target.global_position)
