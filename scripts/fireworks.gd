extends Node3D
## Feuerwerk über der Strecke, wenn man selbst ins Ziel kommt. Auf dem Treppchen mehr davon.
## Raketen steigen vor dem Spieler auf und platzen in Kugeln, Ringen oder Palmen. Drei Zeichenaufrufe.

const TONES: Array[Color] = [Color("#ffd23c"), Color("#ff5a7a"), Color("#5ae8ff"), Color("#8aff7a"), Color("#c78aff"), Color("#ff9a3c")]

var race: Race
var shots := 4
var _wait := 0.35
var _rockets: Array[Dictionary] = []
var _sparks: Bits
var _trail: Bits
var _flash: Bits


func _ready() -> void:
	var needle: ArrayMesh = Toon.combine([[Toon.ball(0.5, 1.0), Transform3D(Basis.from_scale(Vector3(0.3, 1, 0.3))), Toon.lit(Color.WHITE)]])
	_sparks = Bits.make("", 280, self, needle)
	_sparks.streak = true
	_sparks.gravity = 3.4
	_sparks.drag = 1.5
	_trail = Bits.make("", 48, self, needle)
	_trail.gravity = 2.0
	_trail.drag = 1.0
	_trail.cool = Color("#5a2a10")
	_flash = Bits.make("", 4, self, Toon.combine([[Toon.ball(0.5), Transform3D.IDENTITY, Toon.lit(Color.WHITE)]]))
	_flash.gravity = 0.0


func _process(delta: float) -> void:
	_wait -= delta
	if shots > 0 and _wait <= 0.0:
		_wait = randf_range(0.4, 0.85)
		shots -= 1
		_launch()
	for rocket in _rockets.duplicate():
		rocket.age += delta
		var t: float = rocket.age / 0.75
		var at: Vector3 = rocket.from.lerp(rocket.to, 1.0 - (1.0 - minf(t, 1.0)) * (1.0 - minf(t, 1.0)))
		_trail.emit(at, Vector3(randf_range(-0.6, 0.6), -2.0, randf_range(-0.6, 0.6)), randf_range(0.6, 0.9), 0.6, Color("#ffcf7a"))
		if t >= 1.0:
			_rockets.erase(rocket)
			_burst(at)
	if shots <= 0 and _rockets.is_empty() and _wait < -4.0:
		queue_free()


func _launch() -> void:
	var track := race.track
	var frame := track.frame_at(fposmod(race.kart.distance + randf_range(42.0, 62.0), track.length))
	var side := randf_range(9.0, 26.0) * (1.0 if shots % 2 == 0 else -1.0)
	var from := frame.origin + frame.basis.x * side
	_rockets.append({from = from, to = from + Vector3(randf_range(-3.0, 3.0), randf_range(24.0, 36.0), randf_range(-3.0, 3.0)), age = 0.0})
	Sounds.play(race, "throw", -20.0)


func _burst(at: Vector3) -> void:
	var tone := TONES[randi() % TONES.size()]
	var second := TONES[randi() % TONES.size()]
	var kind := randi() % 3
	var turn := Basis.from_euler(Vector3(randf_range(-0.7, 0.7), randf() * TAU, randf_range(-0.7, 0.7)))
	for i in 56:
		var a := i * 2.39996
		var y := 1.0 - (i + 0.5) / 28.0
		var way := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
		var fast := 19.0
		if kind == 1 and i < 26:   # Ring mit Kern
			way = turn * Vector3(cos(TAU * i / 26.0), 0, sin(TAU * i / 26.0))
			fast = 24.0
		elif kind == 1:
			fast = 10.0
		elif kind == 2:   # Palme: wenige Arme, die weit fallen
			way = (Vector3(cos(TAU * (i % 9) / 9.0), 0.75, sin(TAU * (i % 9) / 9.0))).normalized()
			fast = 10.0 + 2.4 * (i / 9)
		_sparks.emit(at, way * fast * randf_range(0.94, 1.06), randf_range(1.5, 2.1), randf_range(1.6, 2.2), tone if i % 3 else second)
	_flash.emit(at, Vector3.ZERO, 9.0, 0.18, tone.lightened(0.6))
	Sounds.play(race, "boom", -15.0)
