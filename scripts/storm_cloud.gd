class_name StormCloud
extends Node3D
## Gewitterwolke: schwebt zwei Sekunden über ihrem Besitzer, ein Kreis am Boden zeigt die Reichweite.
## Dann schlägt der Blitz in alle anderen im Umkreis ein.

const DELAY := 2.0
const RADIUS := 16.0
const HEIGHT := 3.3

var race: Race
var thrower: Racer
var _age := 0.0
var _struck := false
var _cloud: MeshInstance3D
var _ring: MeshInstance3D
var _rain: Bits
var _wait := 0.0


func start(p_race: Race, p_thrower: Racer) -> void:
	race = p_race
	thrower = p_thrower
	_cloud = Toon.instance(Items.mesh(Items.CLOUD), self)
	_cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring = Toon.instance(Toon.ring(RADIUS - 0.35, RADIUS), self)
	_ring.material_override = Toon.glow(Color(Items.color(Items.CLOUD), 0.55))
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rain = Bits.make("bit_tropfen", 24, self)
	_process(0.0)


func _process(delta: float) -> void:
	_age += delta
	if not is_instance_valid(thrower) or _age > DELAY + 0.7:
		queue_free()
		return
	global_position = thrower.global_position
	var grown := ItemModels.spring(_age, 8.0, 5.0) * (1.0 - smoothstep(DELAY + 0.3, DELAY + 0.7, _age))
	# Kurz vor dem Einschlag bläht sie sich auf und zittert.
	var tense := smoothstep(DELAY - 0.7, DELAY, _age) * float(_age < DELAY + 0.1)
	_cloud.position = Vector3(sin(_age * 61.0) * 0.05 * tense, HEIGHT + sin(_age * 3.0) * 0.08, 0)
	_cloud.scale = Vector3.ONE * maxf(grown * (1.7 + 0.5 * tense), 0.001)
	_ring.visible = _age < DELAY
	_ring.position.y = 0.25
	_ring.scale = Vector3(1, 0.4, 1) * maxf(smoothstep(0.0, 0.5, _age), 0.01)
	_wait -= delta
	if _wait <= 0.0:
		_wait = 0.05
		_rain.emit(_cloud.global_position + Vector3(randf_range(-0.7, 0.7), -0.3, randf_range(-0.4, 0.4)), Vector3.DOWN * 3.0, 0.35, 0.5, Color("8fb8ff"))
	if _age >= DELAY and not _struck:
		_struck = true
		if Net.is_host():
			_hit_all()


func _hit_all() -> void:
	for racer in race.racers:
		if racer != thrower and not race.same_team(racer, thrower) and racer.finish_place == 0 and racer.global_position.distance_to(global_position) < RADIUS:
			Net.hit(racer.id, thrower.id, Items.CLOUD)


## Der Blitz selbst, auf jedem Gerät für jeden Getroffenen.
static func strike(p_race: Race, victim: Racer) -> void:
	var bolt := Toon.instance(ItemShapes.mesh("blitz"), victim, Transform3D(Basis.from_scale(Vector3(3.0, 7.0, 3.0)), Vector3.ZERO))
	bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Beim eigenen Kart schlägt er in die Haube ein, nicht in die Augen.
	if victim == p_race.kart:
		bolt.position.z = -2.2
	var tween := bolt.create_tween()
	tween.tween_property(bolt, "scale", Vector3(0.05, 7.0, 0.05), 0.35).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_callback(bolt.queue_free)
