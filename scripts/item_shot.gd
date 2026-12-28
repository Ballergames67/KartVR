class_name ItemShot
extends Node3D
## Ein geworfenes Item in der Welt.

const LIFETIME: Dictionary[int, float] = {Items.BOWLING: 30.0, Items.DYNAMITE: 9.0, Items.HOMING: 45.0, Items.GLOVE: 0.5}
const BALL_SPEED := 34.0
const BOUNCES := 9
const FUSE := 1.5
const BLAST_RADIUS := 6.5
## Homing-Rocket: Tempo, Flughöhe und ab welchem Abstand sie sich den Ersten greift
const HOMING_SPEED := 52.0
const HOMING_HEIGHT := 3.4
const LOCK_RANGE := 16.0
const PUNCH_RANGE := 11.0
const TRAIL := 8

var race: Race
var thrower: Racer
var thrower_id := 0
var shot_id := ""
var type := Items.BOWLING
var velocity := Vector3.ZERO
var backwards := false
var landed := false
## Meter seit dem Start und Meter rechts der Mitte
var offset := 0.0
var lateral := 0.0
var _age := 0.0
var _fuse := FUSE
## Wen die Homing-Rocket ins Visier genommen hat, erst kurz vor dem Einschlag
var target: Racer
var _model: ItemModels
var _trail: MultiMeshInstance3D
var _trail_wait := 0.0
## Wen der Boxhandschuh schon getroffen hat
var _touched: Dictionary[int, float] = {}
var _bounces := 0
## Hand und Schlagrichtung relativ zum Kart (Boxhandschuh)
var _anchor := Transform3D.IDENTITY
## Über die offene Kante gerollt
var _lost := false
## Höhe über der Linie, auf der das Item in Passagen weiterfliegt. Auf der Straße ohne Wirkung.
var air := 0.0


func launch(p_race: Race, p_thrower: Racer, p_type: int, from: Vector3, p_velocity: Vector3) -> void:
	race = p_race
	thrower = p_thrower
	thrower_id = thrower.id
	type = p_type
	velocity = p_velocity
	offset = thrower.distance
	lateral = thrower.lateral
	air = thrower.height
	backwards = velocity.dot(-thrower.global_basis.z) < 0.0
	global_position = from
	_model = ItemModels.model(type)
	add_child(_model)
	_model.scale = Vector3.ONE * 1.25
	if velocity.length() > 0.5:
		_model.look_at(global_position + Vector3(velocity.x, 0, velocity.z))
	_model.throw()
	if type == Items.GLOVE:
		var dir := velocity * Vector3(1, 0, 1)
		_anchor = thrower.global_transform.affine_inverse() * Transform3D(Basis.looking_at(dir if dir.length() > 0.1 else -thrower.global_basis.z), from)
		_anchor.origin.y = clampf(_anchor.origin.y, 0.6, 1.1)
		_model.transform = Transform3D(Basis.from_scale(Vector3.ONE * 1.25), Vector3.ZERO)
		_punch()
	else:
		_make_trail()


## Eine Portion Flug mit Abprallen an der unsichtbaren Wand über der Bande.
## Der Zielbogen benutzt dieselbe Rechnung und zeigt deshalb genau, wo es landet.
static func fly(track: Track, from: Vector3, speed: Vector3, hint: float, delta: float) -> Array:
	speed.y -= Items.GRAVITY * delta
	return keep_inside(track, from + speed * delta, speed, hint)


## Boden für Geworfenes. In der Luft und unter Wasser bleibt es auf der Höhe, aus der es kam.
static func floor_at(track: Track, spot: Track.Spot, height: float) -> float:
	var room := track.room_at(spot.offset)
	return spot.frame.origin.y + spot.lateral * sin(track.roll_at(spot.offset)) + clampf(height, -room.x, room.y)


static func keep_inside(track: Track, pos: Vector3, speed: Vector3, hint: float) -> Array:
	var spot := track.locate_near(pos, hint, 5)
	var limit := track.wall_at(spot.offset) - 0.4
	if absf(spot.lateral) > limit and not track.is_open(spot.offset, spot.lateral):
		var normal := -spot.frame.basis.x * signf(spot.lateral)
		pos += normal * (absf(spot.lateral) - limit)
		spot.lateral = signf(spot.lateral) * limit
		if speed.dot(normal) < 0.0:
			speed = speed.bounce(normal)
	return [pos, speed, spot]


func _process(real_delta: float) -> void:
	var delta := minf(real_delta, 0.05)
	_age += delta
	if _age > LIFETIME[type]:
		queue_free()
		return
	if type == Items.GLOVE:
		_punch()
		return
	if _lost:
		velocity.y -= Items.GRAVITY * delta
		global_position += velocity * delta
		return
	if type == Items.HOMING:
		_home(delta)
		return
	if race.track.loop_at(offset):
		_through_loop(delta)
		return
	var state: Array
	var before := velocity
	if not landed:
		state = fly(race.track, global_position, velocity, offset, delta)
	else:
		if type == Items.DYNAMITE:
			_fuse -= delta
			if _fuse <= 0.0:
				if Net.is_host():
					_explode()
				return
		state = keep_inside(race.track, global_position + velocity * delta, velocity, offset)
	global_position = state[0]
	velocity = state[1]
	if type == Items.BOWLING and Vector2(velocity.x - before.x, velocity.z - before.z).length() > 1.0:
		_on_bounce()
	var spot: Track.Spot = state[2]
	offset = spot.offset
	lateral = spot.lateral
	_seek_height(delta)
	var ground := floor_at(race.track, spot, air) + 0.5
	if global_position.y <= ground and absf(lateral) > race.track.wall + 0.5 and race.track.is_open(offset, lateral):
		_lost = true
		_age = LIFETIME[type] - 1.0
		return
	if landed:
		global_position.y = ground
	elif global_position.y <= ground:
		global_position.y = ground
		landed = true
		_on_landed(spot)
	_update_trail(delta)
	_check_hits()


## Im Looping folgt alles Geworfene der Fahrbahn. Liegengebliebenes rollt nach unten hinaus.
func _through_loop(delta: float) -> void:
	var loop := race.track.loop_at(offset)
	var way := -1.0 if velocity.dot(loop.ahead) < 0.0 else 1.0
	var pace := maxf(Vector2(velocity.x, velocity.z).length(), 6.0)
	if landed and type == Items.DYNAMITE:
		_fuse -= delta
		pace = 0.0
		if _fuse <= 0.0:
			if Net.is_host():
				_explode()
			return
	velocity = loop.ahead * way * pace
	offset += way * pace * delta
	global_transform = Transform3D(global_basis, race.track.frame_at(offset) * Vector3(lateral, 0.5, 0))
	_update_trail(delta)
	_check_hits()


## In Passagen gleitet ein Geschoss auf die Höhe des Nächsten vor ihm.
func _seek_height(delta: float) -> void:
	if not landed or race.track.ride_at(offset) == null:
		return
	var nearest: Racer
	var gap := 30.0
	for racer in race.racers:
		var away := racer.global_position.distance_to(global_position)
		if racer.id != thrower_id and away < gap:
			gap = away
			nearest = racer
	if nearest:
		air = move_toward(air, nearest.height, 7.0 * delta)


func _on_landed(spot: Track.Spot) -> void:
	velocity.y = 0.0
	_model.land()
	if type == Items.BOWLING:
		var dir := velocity.normalized()
		if dir.length() < 0.5:
			dir = spot.frame.basis.z * (1.0 if backwards else -1.0)
		velocity = dir * BALL_SPEED
	else:
		velocity = Vector3.ZERO


## Einfallswinkel gleich Ausfallswinkel, das rechnet keep_inside. Hier wird nur gezählt.
func _on_bounce() -> void:
	_bounces += 1
	_model.bounce()
	if global_position.distance_to(race.kart.global_position) < 35.0:
		Sounds.play(race, "clack", -10.0 - global_position.distance_to(race.kart.global_position) * 0.3)
	if _bounces >= BOUNCES and Net.is_host():
		Net.end_shot(shot_id, global_position, false)


## Meter bis zum Fahrer entlang der Strecke. Liegt er knapp dahinter, kehrt die Rakete um.
func gap_to(racer: Racer) -> float:
	var gap := fposmod(racer.distance - offset, race.track.length)
	return gap - race.track.length if gap > race.track.length - 80.0 else gap


## Homing-Rocket: über der Strecke bis zum Ersten. Wer das ist, entscheidet sich erst kurz vor dem Einschlag.
func _home(delta: float) -> void:
	_update_trail(delta)
	if target and not is_instance_valid(target):
		target = null
	if target:
		var goal := target.global_position + Vector3.UP * 0.6
		_face(goal)
		global_position = global_position.move_toward(goal, HOMING_SPEED * delta)
		offset = target.distance
		if global_position.distance_to(goal) < 1.2 and Net.is_host():
			_explode()
		return
	var first := race.first_racer()
	if first == null:
		pop(global_position)
		return
	var gap := gap_to(first)
	var rising := smoothstep(0.0, 0.8, _age)
	# Zündet der Erste selbst, steigt sie vor ihm auf und kommt dann zurück.
	var own := first.id == thrower_id and _age < 1.6
	if absf(gap) < LOCK_RANGE and not own:
		target = first
		return
	offset += clampf(gap + (12.0 if own else 0.0), -HOMING_SPEED * delta, HOMING_SPEED * delta)
	lateral = move_toward(lateral, 0.0, 5.0 * delta)
	var room := race.track.room_at(offset)
	air = move_toward(air, clampf(first.height, -room.x, room.y) if absf(gap) < 60.0 else 0.0, 7.0 * delta)
	var goal := race.track.frame_at(offset) * Vector3(lateral, 1.4 + (HOMING_HEIGHT - 1.4) * rising * (1.6 if own else 1.0) + air, 0)
	_face(goal)
	global_position = global_position.lerp(goal, 1.0 - exp(-delta * lerpf(6.0, 30.0, rising)))


func _face(goal: Vector3) -> void:
	var way := goal - global_position
	if way.length() > 0.05 and absf(way.normalized().y) < 0.98:
		look_at(goal)


## Boxhandschuh: schnellt an der Feder heraus und zurück und bleibt dabei am Kart.
func _punch() -> void:
	if not is_instance_valid(thrower):
		queue_free()
		return
	global_transform = thrower.global_transform * _anchor
	var reach := PUNCH_RANGE * sin(PI * minf(_age / LIFETIME[type], 1.0))
	_model.punch(reach / _model.scale.z)
	if not Net.is_host() or not _touched.is_empty():
		return
	var fist := global_transform * Vector3(0, 0, -reach)
	for racer in race.racers:
		if racer.id == thrower_id or race.same_team(racer, thrower):
			continue
		var middle := racer.global_position + Vector3.UP * 0.7
		if Geometry3D.get_closest_point_to_segment(middle, global_position, fist).distance_to(middle) < 1.5:
			_touched[racer.id] = _age
			Net.hit(racer.id, thrower_id, type)
			return


## Zerplatzen lassen. Das Modell bleibt kurz zurück, das Geschoss selbst ist sofort weg.
func pop(where: Vector3) -> void:
	_model.reparent(race)
	_model.finished.connect(_model.queue_free)
	_model.burst(where)
	queue_free()


## Nur der Host entscheidet über Treffer, sonst sähe jeder ein anderes Rennen.
func _check_hits() -> void:
	if not Net.is_host():
		return
	for racer in race.racers:
		# Direkt nach dem Wurf trifft man sich nicht selbst.
		if racer.id == thrower_id and _age < 0.8:
			continue
		if racer.id != thrower_id and is_instance_valid(thrower) and race.same_team(racer, thrower):
			continue
		if racer.global_position.distance_to(global_position) > 1.7:
			continue
		if type == Items.DYNAMITE:
			_explode()
		else:
			Net.hit(racer.id, thrower_id, type)
			Net.end_shot(shot_id, global_position, false)
		return


func _explode() -> void:
	for racer in race.racers:
		var friend := racer.id != thrower_id and is_instance_valid(thrower) and race.same_team(racer, thrower)
		if not friend and racer.global_position.distance_to(global_position) < BLAST_RADIUS:
			Net.hit(racer.id, thrower_id, type)
	Net.end_shot(shot_id, global_position, true)


## Leuchtspur aus Kugeln, damit man dem Wurf mit den Augen folgen kann.
func _make_trail() -> void:
	var dot := Toon.ball(0.16)
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = dot
	multi.instance_count = TRAIL
	for i in TRAIL:
		multi.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), global_position))
	_trail = MultiMeshInstance3D.new()
	_trail.multimesh = multi
	_trail.top_level = true
	_trail.material_override = Toon.glow(Items.color(type))
	_trail.custom_aabb = AABB(Vector3.ONE * -1000, Vector3.ONE * 2000)
	add_child(_trail)
	_trail.global_transform = Transform3D.IDENTITY


func _update_trail(delta: float) -> void:
	_trail.visible = not (landed and type == Items.DYNAMITE)
	_trail_wait -= delta
	if _trail_wait > 0.0:
		return
	_trail_wait = 0.03
	for i in range(TRAIL - 1, 0, -1):
		var place := _trail.multimesh.get_instance_transform(i - 1)
		_trail.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * (1.0 - float(i) / TRAIL)), place.origin))
	_trail.multimesh.set_instance_transform(0, Transform3D(Basis.IDENTITY, global_position))
