class_name PullBeam
extends Node3D
## Magnet beim Klauen: Er erscheint auf der Haube des Diebs, ein Strahl zeigt zum Opfer und das Item fliegt herüber.

const NOSE := Vector3(0, 0.85, -1.25)
const TIME := 0.9

var _thief: Racer
var _victim: Racer
var _magnet: MeshInstance3D
var _beam: MeshInstance3D
var _loot: MeshInstance3D
var _age := 0.0


func start(thief: Racer, victim: Racer, type: int) -> void:
	_thief = thief
	_victim = victim
	_magnet = Toon.instance(Items.mesh(Items.MAGNET), self)
	_beam = Toon.instance(Toon.tube(0.05, 0.05, 1.0), self)
	_beam.material_override = Toon.glow(Color(0.5, 0.9, 1.0, 0.55))
	_loot = Toon.instance(Items.mesh(type), self)
	_process(0.0)


func _process(delta: float) -> void:
	_age += delta
	if _age > TIME or not is_instance_valid(_thief) or not is_instance_valid(_victim):
		queue_free()
		return
	var from := _thief.global_transform * NOSE
	var to := _victim.global_position + Vector3.UP * 0.8
	var way := to - from
	if way.length() < 0.5 or absf(way.normalized().y) > 0.98:
		return
	var turn := Basis.looking_at(way)
	var size := minf(1.0, minf(_age, TIME - _age) * 8.0)
	_magnet.global_transform = Transform3D(turn * Basis(Vector3.RIGHT, -PI / 2) * Basis.from_scale(Vector3.ONE * (0.7 + 0.05 * sin(_age * 20.0)) * maxf(size, 0.01)), from)
	_beam.global_transform = Transform3D(turn * Basis(Vector3.RIGHT, PI / 2) * Basis.from_scale(Vector3((1.0 + 0.5 * sin(_age * 30.0)) * maxf(size, 0.01), way.length(), 1.0)), from + way / 2)
	var t := smoothstep(0.1, 0.95, _age / TIME)
	_loot.global_transform = Transform3D(Basis(Vector3.UP, _age * 9.0).scaled(Vector3.ONE * lerpf(0.9, 0.3, t)), to.lerp(from, t) + Vector3.UP * sin(t * PI) * 1.2)
