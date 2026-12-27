class_name ItemShot
extends Node3D
## Ein geworfenes Item in der Welt.

const LIFETIME: Array[float] = [9.0, 10.0, 40.0, 8.0, 0.0, 0.0, 14.0, 10.0, 0.0, 0.5]
## Halbmesser der Eisfläche und des Wirbelwinds
const ICE_RADIUS := 3.2
const WHIRL_RADIUS := 2.3
const PUNCH_RANGE := 11.0
const TRAIL := 8

var race: Race
var thrower: Racer
var thrower_id := 0
var shot_id := ""
var type := Items.ROLLER
var velocity := Vector3.ZERO
var backwards := false
var landed := false
## Meter seit dem Start und Meter rechts der Mitte
var offset := 0.0
var lateral := 0.0
var _age := 0.0
var _fuse := 0.9
var _target: Racer
var _model: ItemModels
var _trail: MultiMeshInstance3D
var _trail_wait := 0.0
## Wann zuletzt wer getroffen wurde, für Items, die nach einem Treffer bleiben.
var _touched: Dictionary[int, float] = {}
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
	return spot.frame.origin.y + clampf(height, -room.x, room.y)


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
	if landed and type == Items.SLIME:
		_check_hits()
		return
	if landed and type == Items.FROST:
		_touch(ICE_RADIUS)
		return
	if landed and type == Items.WHIRL:
		_wander(delta)
		return
	var state: Array
	if not landed:
		state = fly(race.track, global_position, velocity, offset, delta)
	else:
		if type == Items.SEEKER:
			_seek(delta)
		elif type == Items.BOMB:
			_fuse -= delta
			if _fuse <= 0.0:
				if Net.is_host():
					_explode()
				return
		state = keep_inside(race.track, global_position + (velocity * delta if type == Items.ROLLER else Vector3.ZERO), velocity, offset)
	global_position = state[0]
	velocity = state[1]
	var spot: Track.Spot = state[2]
	offset = spot.offset
	lateral = spot.lateral
	_seek_height(delta)
	var ground := floor_at(race.track, spot, air) + (0.15 if type == Items.SLIME else 0.5)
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


## In Passagen gleitet ein Geschoss auf die Höhe des Nächsten vor ihm.
func _seek_height(delta: float) -> void:
	if not landed or type in [Items.SLIME, Items.FROST] or race.track.ride_at(offset) == null:
		return
	var nearest: Racer = _target if is_instance_valid(_target) else null
	var gap := 30.0
	if nearest == null:
		for racer in race.racers:
			var away := racer.global_position.distance_to(global_position)
			if racer.id != thrower_id and away < gap:
				gap = away
				nearest = racer
	if nearest:
		air = move_toward(air, nearest.height, 7.0 * delta)


func _on_landed(spot: Track.Spot) -> void:
	velocity.y = 0.0
	if type in [Items.SLIME, Items.FROST]:
		# Flach auf die Straße legen, auch am Hang.
		_model.rotation = Vector3.ZERO
		if type == Items.FROST:
			_model.scale = Vector3(ICE_RADIUS / 1.4, 1.3, ICE_RADIUS / 1.4)
			_model.position.y = 0.09
		global_basis = spot.frame.basis * Basis(Vector3.RIGHT, atan(race.track.slope_at(offset)))
	_model.land()
	if type == Items.ROLLER:
		var dir := velocity.normalized()
		if dir.length() < 0.5:
			dir = spot.frame.basis.z * (1.0 if backwards else -1.0)
		velocity = dir * 34.0
	elif type == Items.SEEKER:
		if is_instance_valid(thrower):
			_target = race.next_racer(thrower, backwards, true)
	else:
		velocity = Vector3.ZERO


func _seek(delta: float) -> void:
	var step := 36.0 * delta
	var goal: Vector3
	if is_instance_valid(_target) and global_position.distance_to(_target.global_position) < 16.0:
		goal = _target.global_position
	else:
		# Der Strecke folgen, bis das Ziel nah genug ist, dabei schon auf seine Spur wechseln.
		var side: float = _target.lateral if is_instance_valid(_target) else 0.0
		var ahead := offset + (-7.0 if backwards else 7.0)
		var wide := maxf(race.track.wall_at(ahead) - 1.2, 1.0)
		goal = race.track.frame_at(ahead) * Vector3(clampf(side, -wide, wide), 0, 0)
	goal.y = global_position.y
	if global_position.distance_to(goal) > 0.1:
		look_at(goal)
	global_position = global_position.move_toward(goal, step)


## Wirbelwind: in Schlangenlinien die Strecke entlang.
func _wander(delta: float) -> void:
	offset += (-15.0 if backwards else 27.0) * delta
	lateral = move_toward(lateral, sin(_age * 1.9) * race.track.road * 0.7, 6.0 * delta)
	_seek_height(delta)
	var room := race.track.room_at(offset)
	lateral = clampf(lateral, 1.0 - race.track.wall_at(offset), race.track.wall_at(offset) - 1.0)
	global_position = race.track.frame_at(offset) * Vector3(lateral, 0.5 + clampf(air, -room.x, room.y), 0)
	_update_trail(delta)
	_touch(WHIRL_RADIUS)


## Eis und Wirbelwind bleiben nach einem Treffer. Jeder wird höchstens alle drei Sekunden erwischt.
func _touch(radius: float) -> void:
	if not Net.is_host():
		return
	for racer in race.racers:
		var own := racer.id == thrower_id
		if (own and (type == Items.WHIRL or _age < 1.5)) or (not own and is_instance_valid(thrower) and race.same_team(racer, thrower)):
			continue
		if racer.global_position.distance_to(global_position) > radius or _age - _touched.get(racer.id, -9.0) < 3.0:
			continue
		_touched[racer.id] = _age
		Net.hit(racer.id, thrower_id, type)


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
		# Direkt nach dem Wurf trifft man sich nicht selbst, mit der Drohne nie.
		if racer.id == thrower_id and (_age < 0.8 or type == Items.SEEKER):
			continue
		if racer.id != thrower_id and is_instance_valid(thrower) and race.same_team(racer, thrower):
			continue
		if racer.global_position.distance_to(global_position) > 1.7:
			continue
		if type == Items.BOMB:
			_explode()
		else:
			Net.hit(racer.id, thrower_id, type)
			Net.end_shot(shot_id, global_position, false)
		return


func _explode() -> void:
	for racer in race.racers:
		var friend := racer.id != thrower_id and is_instance_valid(thrower) and race.same_team(racer, thrower)
		if not friend and racer.global_position.distance_to(global_position) < 6.0:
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
	_trail.material_override = Toon.glow(Items.COLORS[type])
	_trail.custom_aabb = AABB(Vector3.ONE * -1000, Vector3.ONE * 2000)
	add_child(_trail)
	_trail.global_transform = Transform3D.IDENTITY


func _update_trail(delta: float) -> void:
	_trail.visible = not (landed and type in [Items.SLIME, Items.BOMB])
	_trail_wait -= delta
	if _trail_wait > 0.0:
		return
	_trail_wait = 0.03
	for i in range(TRAIL - 1, 0, -1):
		var place := _trail.multimesh.get_instance_transform(i - 1)
		_trail.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * (1.0 - float(i) / TRAIL)), place.origin))
	_trail.multimesh.set_instance_transform(0, Transform3D(Basis.IDENTITY, global_position))
