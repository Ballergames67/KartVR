class_name Track
extends Node3D
## Baut die gewählte Strecke aus TrackList: Straße, Bande, Brücken, Tunnel.
## Die Mitte liegt als Punktkette im Meterabstand vor, alles rechnet mit "Metern seit dem Start".

const STEP := 2.0
const ROAD_SHADER := preload("res://shaders/road.gdshader")

var spec: Dictionary
var road := 6.0       ## halbe Straßenbreite
var wall := 10.5      ## Abstand der Bande von der Mitte, dazwischen bremst der Randstreifen
var length := 0.0
var points := PackedVector3Array()
var spacing := 1.0
var rides: Array[Ride] = []
## Plätze der Gefahren und die Lücken, die sie in der Bande brauchen
var hazard_spots: Array[Hazards.Spot] = []
var _gaps: Array[Vector2] = []
## Je Punkt: Nummer der Passage + 1, Platz bis zur Bande, Spielraum nach unten und oben
var _ride_of := PackedByteArray()
var _half := PackedFloat32Array()
var _down := PackedFloat32Array()
var _up := PackedFloat32Array()

## Halbe Breite, auf die sich die Strecke am Portal verengt, und wie früh das beginnt
const PORTAL := 4.9
const FUNNEL := 32.0


## Position eines Objekts relativ zur Strecke.
class Spot:
	var offset: float   ## Meter seit der Startlinie
	var lateral: float  ## Meter rechts der Mitte
	var frame: Transform3D


func _ready() -> void:
	load_spec(Net.track_index)
	_surface()
	_barrier()
	_start_line()
	for bridge in zones("bridges"):
		_bridge(bridge)
	for tunnel in zones("tunnels"):
		_tunnel(tunnel)
	for pad: Vector2 in spec.pads:
		if ride_at(pad.x * length) == null:
			_boost_pad(pad)
	_cliffs()


func load_spec(index: int) -> void:
	spec = TrackList.spec(index)
	road = spec.road
	wall = spec.wall
	_build_points()
	_shape_rides()
	hazard_spots = Hazards.plan(self)
	_gaps = Hazards.gaps(hazard_spots)


## Sucht nur in der Nähe von hint (Meter). So bleibt man auf der Brücke oder darunter,
## auch wenn sich die Strecke selbst kreuzt.
func locate_near(world: Vector3, hint: float, reach := 12) -> Spot:
	return _nearest(world, roundi(fposmod(hint, length) / spacing), reach, 0.0)


## Sucht auf der ganzen Strecke, deutlich langsamer.
func locate(world: Vector3) -> Spot:
	return _nearest(world, 0, points.size() / 2, 4.0)


func _nearest(world: Vector3, center: int, reach: int, height_weight: float) -> Spot:
	var n := points.size()
	var flat := Vector2(world.x, world.z)
	var best := 0
	var best_gap := INF
	for i in range(center - reach, center + reach + 1):
		var p := points[posmod(i, n)]
		var gap := flat.distance_squared_to(Vector2(p.x, p.z)) + height_weight * (world.y - p.y) * (world.y - p.y)
		if gap < best_gap:
			best_gap = gap
			best = i
	var offset := 0.0
	best_gap = INF
	for i: int in [best - 1, best]:
		var a := points[posmod(i, n)]
		var b := points[posmod(i + 1, n)]
		var from := Vector2(a.x, a.z)
		var along := Vector2(b.x, b.z) - from
		var t := clampf((flat - from).dot(along) / along.length_squared(), 0.0, 1.0)
		var gap := flat.distance_squared_to(from + along * t)
		if gap < best_gap:
			best_gap = gap
			offset = (i + t) * spacing
	var spot := Spot.new()
	spot.offset = fposmod(offset, length)
	spot.frame = frame_at(spot.offset)
	spot.lateral = (world - spot.frame.origin).dot(spot.frame.basis.x)
	return spot


## Punkt auf der Strecke. -Z zeigt waagerecht in Fahrtrichtung.
func frame_at(offset: float) -> Transform3D:
	var dir := _sample(offset + 1.0) - _sample(offset - 1.0)
	dir.y = 0.0
	return Transform3D(Basis.looking_at(dir), _sample(offset))


func height_at(offset: float) -> float:
	return _sample(offset).y


func slope_at(offset: float) -> float:
	return (_sample(offset + 2.0).y - _sample(offset - 2.0).y) / 4.0


## Vorzeichen und Stärke der Kurve bei offset (positiv = links).
func bend_at(offset: float) -> float:
	var a := _sample(offset + 1.0 - 5.0) - _sample(offset - 1.0 - 5.0)
	var b := _sample(offset + 1.0 + 5.0) - _sample(offset - 1.0 + 5.0)
	return Vector2(b.x, b.z).angle_to(Vector2(a.x, a.z)) / 10.0


func _sample(offset: float) -> Vector3:
	var at := fposmod(offset, length) / spacing
	var i := int(at)
	var n := points.size()
	return points[i % n].lerp(points[(i + 1) % n], at - i)


# --- Passagen ---

func _index(offset: float) -> int:
	return int(fposmod(offset, length) / spacing) % points.size()


## Passage an dieser Stelle, auf der Straße null.
func ride_at(offset: float) -> Ride:
	var number := _ride_of[_index(offset)]
	return rides[number - 1] if number > 0 else null


func mode_at(offset: float) -> int:
	var number := _ride_of[_index(offset)]
	return rides[number - 1].mode if number > 0 else Ride.CAR


## Abstand der Bande von der Mitte. Vor und hinter einem Portal wird es eng.
func wall_at(offset: float) -> float:
	var at := fposmod(offset, length) / spacing
	var i := int(at) % points.size()
	return lerpf(_half[i], _half[(i + 1) % points.size()], at - int(at))


## Wie weit es an dieser Stelle nach unten (x) und oben (y) geht.
func room_at(offset: float) -> Vector2:
	var at := fposmod(offset, length) / spacing
	var i := int(at) % points.size()
	var k := (i + 1) % points.size()
	return Vector2(lerpf(_down[i], _down[k], at - int(at)), lerpf(_up[i], _up[k], at - int(at)))


## Teile der Runde mit fester Straße.
func road_spans() -> Array[Vector2]:
	var spans: Array[Vector2] = []
	var start := 0.0
	for ride in rides:
		spans.append(Vector2(start, ride.from))
		start = ride.to
	spans.append(Vector2(start, length))
	return spans


## Liest die Passagen aus spec.rides: [Art, von, bis, {Extras}] und formt die Höhe der Linie passend.
func _shape_rides() -> void:
	rides.clear()
	var ends: Array[PackedVector3Array] = []
	for wish: Array in spec.get("rides", []):
		var ride := Ride.new()
		ride.mode = wish[0]
		ride.from = wish[1] * length
		ride.to = wish[2] * length
		ride.half = Ride.HALF[ride.mode]
		var extras: Dictionary = wish[3] if wish.size() > 3 else {}
		for key: String in extras:
			ride.set(key, extras[key])
		_shape_ride(ride)
		rides.append(ride)
		ends.append(PackedVector3Array([points[_index(ride.from)], points[_index(ride.to)]]))
	if not rides.is_empty():
		points = _smooth(points, 5, Vector3(0, 1, 0))
		var before := length
		_resample(points.duplicate())
		for i in rides.size():
			rides[i].from = _offset_near(ends[i][0], rides[i].from * length / before)
			rides[i].to = _offset_near(ends[i][1], rides[i].to * length / before)
	_measure_room()
	for ride in rides:
		_place_boosts(ride)


func _offset_near(spot: Vector3, guess: float) -> float:
	var best := INF
	var found := guess
	for i in range(roundi(guess / spacing) - 60, roundi(guess / spacing) + 61):
		var p := points[posmod(i, points.size())]
		var gap := Vector2(p.x - spot.x, p.z - spot.z).length_squared()
		if gap < best:
			best = gap
			found = posmod(i, points.size()) * spacing
	return found


func _shape_ride(ride: Ride) -> void:
	var first := _index(ride.from)
	var last := _index(ride.to)
	var a := points[first].y
	var b := points[last].y
	var space: bool = spec.get("space", false)
	if ride.sea:
		ride.level = spec.liquid_level
	else:
		ride.level = minf(a, b) - (1.0 if ride.mode == Ride.SUB else 0.6)
	if ride.mode == Ride.JET and space:
		return # Im All fließt der Sternenstaub auch bergab.
	for i in range(first, last + 1):
		var s := (i - first) * spacing
		var e := (last - i) * spacing
		var t := float(i - first) / (last - first)
		if ride.mode == Ride.PLANE or ride.open:
			var lift := 1.5 if space or ride.open else 5.0
			points[i].y = lerpf(a, b, smoothstep(0.0, 1.0, t)) + lift * smoothstep(0.0, 55.0, s) * smoothstep(0.0, 55.0, e)
		elif ride.mode == Ride.SUB:
			var deep := ride.level - 6.8
			var most := ride.length() * 0.45
			points[i].y = deep + (a - deep) * (1.0 - smoothstep(0.0, clampf((a - deep) / 0.2, 38.0, most), s)) \
				+ (b - deep) * (1.0 - smoothstep(0.0, clampf((b - deep) / 0.2, 38.0, most), e))
		else:
			points[i].y = ride.level + 0.1
	if ride.mode == Ride.JET:
		_ramp_down(first, -1, a, ride.level + 0.1)
		_ramp_down(last, 1, b, ride.level + 0.1)


## Führt die Straße vor und hinter dem Wasser sanft auf dessen Höhe.
func _ramp_down(at: int, way: int, height: float, goal: float) -> void:
	var reach := clampf(absf(height - goal) / 0.15, 24.0, 90.0)
	for i in int(reach / spacing):
		var k := posmod(at + way * (i + 1), points.size())
		points[k].y = lerpf(goal, points[k].y, smoothstep(0.0, reach, (i + 1) * spacing))


## Trägt je Punkt ein, wie viel Platz dort ist.
func _measure_room() -> void:
	var n := points.size()
	_ride_of.resize(n)
	_ride_of.fill(0)
	_half.resize(n)
	_down.resize(n)
	_up.resize(n)
	_half.fill(wall)
	_down.fill(0.0)
	_up.fill(0.0)
	for number in rides.size():
		var ride := rides[number]
		for i in range(int((ride.from - FUNNEL) / spacing), ceili((ride.to + FUNNEL) / spacing) + 1):
			var k := posmod(i, n)
			var s := i * spacing - ride.from
			var e := ride.to - i * spacing
			if s < 0.0 or e < 0.0:
				_half[k] = minf(_half[k], lerpf(PORTAL, wall, smoothstep(3.0, FUNNEL, maxf(-s, -e))))
				continue
			_ride_of[k] = number + 1
			_half[k] = lerpf(PORTAL, ride.half, minf(smoothstep(4.0, 32.0, s), smoothstep(8.0, 46.0, e)))
			# Erst wenn man richtig im Wasser oder in der Luft ist, geht es hoch und runter.
			if ride.mode == Ride.SUB and not ride.open:
				_down[k] = Ride.DOWN[ride.mode] * minf(smoothstep(8.0, 36.0, s), smoothstep(12.0, 46.0, e))
				_up[k] = clampf(ride.level - points[k].y - 3.2, 0.0, Ride.UP[ride.mode])
				continue
			_down[k] = Ride.DOWN[ride.mode] * minf(smoothstep(6.0, 42.0, s), smoothstep(10.0, 50.0, e))
			_up[k] = Ride.UP[ride.mode] * minf(smoothstep(4.0, 30.0, s), smoothstep(10.0, 50.0, e))


## Ringe, Rampen und Turbofelder: aus der Lage berechnet, damit sie auf jedem Gerät gleich stehen.
func _place_boosts(ride: Ride) -> void:
	var seed_ := float(rides.find(ride)) * 1.7 + float(hash(spec.id) % 100) * 0.1
	var k := 0
	if ride.mode == Ride.JET:
		var at := ride.from + 40.0
		while at < ride.to - 48.0:
			var side := 1.0 if k % 2 == 0 else -1.0
			var wide := minf(wall_at(at), ride.half) * 0.42
			if k % 3 == 2:
				ride.pads.append(Vector2(at, side * wide * 0.6))
			else:
				ride.ramps.append(Vector2(at, side * wide))
			at += 27.0
			k += 1
		return
	var along := ride.from + 30.0
	while along < ride.to - 30.0:
		var room := room_at(along)
		var side := sin(k * 1.15 + seed_) * wall_at(along) * 0.6
		var high := sin(k * 0.85 + seed_ * 2.0) * 0.8
		ride.rings.append(Vector3(along, side, high * (room.y if high > 0.0 else room.x)))
		along += 21.0
		k += 1


## Liegt im Umkreis eine Passage? Dort ist kein Platz für Gefahren, Bögen und Ähnliches.
func blocks(offset: float, room: float) -> bool:
	return rides.any(func(ride: Ride) -> bool: return offset > ride.from - FUNNEL - room and offset < ride.to + FUNNEL + room)


func in_gap(offset: float) -> bool:
	return _gaps.any(func(gap: Vector2) -> bool: return absf(offset - gap.x) < gap.y)


# --- Verlauf ---

func _build_points() -> void:
	var corners: Array = spec.points
	var n := corners.size()
	var raw := PackedVector3Array()
	for i in n:
		var p := _corner(corners[i])
		if corners[i].w <= 0.0:
			raw.append(p)
			continue
		var before := _corner(corners[(i - 1 + n) % n])
		var after := _corner(corners[(i + 1) % n])
		var a := Vector2(before.x - p.x, before.z - p.z)
		var b := Vector2(after.x - p.x, after.z - p.z)
		var half := (PI - absf(a.angle_to(b))) / 2.0
		# Berührpunkte des Kurvenbogens, höchstens bis zur Mitte der Geraden.
		var cut := minf(corners[i].w * tan(half), 0.5 * minf(a.length(), b.length()))
		var from := p.lerp(before, cut / a.length())
		var to := p.lerp(after, cut / b.length())
		var flat := Vector2(p.x, p.z)
		var center := flat + (a.normalized() + b.normalized()).normalized() * (cut / sin(half))
		var arm := Vector2(from.x, from.z) - center
		var sweep := arm.angle_to(Vector2(to.x, to.z) - center)
		var steps := maxi(2, ceili(absf(sweep) * arm.length()))
		for k in steps + 1:
			var t := float(k) / steps
			var on := center + arm.rotated(sweep * t)
			raw.append(Vector3(on.x, lerpf(lerpf(from.y, p.y, t), lerpf(p.y, to.y, t), t), on.y))
	_resample(raw)
	for i in 2:
		points = _smooth(points, 4, Vector3(1, 0, 1))
		points = _smooth(points, 14, Vector3(0, 1, 0))
	var waves: Array = spec.get("waves", [0.0, 0])
	if waves[0] > 0.0:
		for i in points.size():
			var t := float(i) / points.size()
			# An Start und Ziel flach auslaufen lassen.
			points[i].y += waves[0] * sin(t * TAU * waves[1]) * smoothstep(0.0, 0.06, minf(t, 1.0 - t) - 0.05)
	_resample(points.duplicate())


func _corner(c: Vector4) -> Vector3:
	return Vector3(c.x, c.y, c.z)


## Verteilt die Punkte gleichmäßig, etwa einen Meter auseinander.
func _resample(raw: PackedVector3Array) -> void:
	raw.append(raw[0])
	var total := 0.0
	for i in raw.size() - 1:
		total += raw[i].distance_to(raw[i + 1])
	var count := roundi(total)
	length = total
	spacing = total / count
	points = PackedVector3Array()
	var i := 0
	var passed := 0.0
	for k in count:
		var goal := k * spacing
		while i < raw.size() - 2 and passed + raw[i].distance_to(raw[i + 1]) < goal:
			passed += raw[i].distance_to(raw[i + 1])
			i += 1
		points.append(raw[i].lerp(raw[i + 1], clampf((goal - passed) / maxf(raw[i].distance_to(raw[i + 1]), 0.0001), 0.0, 1.0)))


func _smooth(raw: PackedVector3Array, radius: int, axes: Vector3) -> PackedVector3Array:
	var out := raw.duplicate()
	var n := raw.size()
	var sum := Vector3.ZERO
	for i in range(-radius, radius + 1):
		sum += raw[posmod(i, n)]
	for i in n:
		out[i] = raw[i] * (Vector3.ONE - axes) + sum / (radius * 2 + 1) * axes
		sum += raw[(i + radius + 1) % n] - raw[posmod(i - radius, n)]
	return out


## Abschnitte (von, bis in Metern), die in den Rechtecken von spec[key] liegen.
func zones(key: String) -> Array[Vector2]:
	var found: Array[Vector2] = []
	for zone: Array in spec.get(key, []):
		if zone[0] is float: # Anteile der Runde
			found.append(Vector2(zone[0], zone[1]) * length)
			continue
		var start := -1
		for i in points.size() + 1:
			var inside: bool = i < points.size() and zone[0].has_point(Vector2(points[i].x, points[i].z)) and points[i].y >= zone[1]
			if inside and start < 0:
				start = i
			elif not inside and start >= 0:
				if i - start > 12:
					found.append(Vector2(start, i - 1) * spacing)
				start = -1
	return found


## Ist die Kante auf dieser Seite offen? side: -1 links, 1 rechts.
func is_open(offset: float, side: float) -> bool:
	if _ride_of[_index(offset)] > 0:
		return false
	var at := fposmod(offset, length) / length
	for drop: Array in spec.get("drops", []):
		# Ein Abschnitt darf über die Startlinie reichen, dann ist der Anfang größer als das Ende.
		var inside: bool = at >= drop[0] and at <= drop[1] if drop[0] <= drop[1] else at >= drop[0] or at <= drop[1]
		if inside and (drop[2] == 0 or signf(drop[2]) == signf(side)):
			return true
	return false


func in_zone(offset: float, list: Array[Vector2]) -> bool:
	return list.any(func(zone: Vector2) -> bool: return offset >= zone.x and offset <= zone.y)


# --- Bauteile ---

func _surface() -> void:
	var c: Array = spec.colors
	var m := ShaderMaterial.new()
	m.shader = Toon.styled(ROAD_SHADER, spec.style)
	m.set_shader_parameter("half_road", road)
	var names := ["road_a", "road_b", "line", "curb_a", "curb_b", "verge_a", "verge_b"]
	for i in names.size():
		m.set_shader_parameter(names[i], c[i])
	m.set_shader_parameter("glow", 0.7 if spec.style in [4, 7, 16, 20] else 0.0)
	var w := wall + 0.5
	var under: Color = c[6].darkened(0.35)
	for span in road_spans():
		# In Abschnitte geteilt, damit nur Sichtbares gezeichnet wird.
		var parts := ceili((span.y - span.x) / 160.0)
		for i in parts:
			extrude([Vector2(-w, 0), Vector2(w, 0)], m, lerpf(span.x, span.y, float(i) / parts), lerpf(span.x, span.y, float(i + 1) / parts))
		extrude([Vector2(w, 0), Vector2(w, -1.3), Vector2(-w, -1.3), Vector2(-w, 0)], Toon.paint(), span.x, span.y, under)
	# Abbruchkanten an den Portalen schließen.
	for ride in rides:
		for at: float in [ride.from, ride.to]:
			Toon.instance(Toon.combine([[Toon.box(Vector3(w * 2.0, 1.34, 0.5)), Toon.at(0, -0.69, 0), under]]), self, frame_at(at))


## Zieht ein Profil (x = rechts, y = oben) an der Strecke entlang.
## Von links nach rechts gezeichnet zeigt die Fläche nach oben.
func extrude(profile: Array, material: Material, from: float, to: float, color := Color.WHITE) -> void:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var tangents := PackedFloat32Array()
	var indices := PackedInt32Array()
	var count := maxi(1, roundi((to - from) / STEP))
	# Modell-Shader lesen in UV etwas anderes, siehe look.gdshaderinc.
	var painted := material == Toon.paint()
	for i in count + 1:
		var along := lerpf(from, to, float(i) / count)
		var frame := frame_at(along)
		for k in profile.size() - 1:
			var a: Vector2 = profile[k]
			var b: Vector2 = profile[k + 1]
			var normal := frame.basis * Vector3(a.y - b.y, b.x - a.x, 0).normalized()
			for v: Vector2 in [a, b]:
				verts.append(frame * Vector3(v.x, v.y, 0))
				normals.append(normal)
				uvs.append(Vector2.ZERO if painted else Vector2(v.x, along))
				tangents.append_array([frame.basis.x.x, frame.basis.x.y, frame.basis.x.z, 1.0])
				colors.append(color)
	var row := (profile.size() - 1) * 2
	for i in count:
		for k in range(0, row, 2):
			var a := i * row + k
			for v: int in [a, a + row, a + 1, a + 1, a + row, a + row + 1]:
				indices.append(v)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	arrays[Mesh.ARRAY_TANGENT] = tangents
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	Toon.instance(mesh, self).material_override = material


func _barrier() -> void:
	var gap: float = Props.BARRIER_GAP[spec.barrier]
	var count := roundi(length / gap)
	var places: Array[Transform3D] = []
	var colors: Array[Color] = []
	var palette: Array = Props.BARRIER_COLORS[spec.barrier]
	for side: float in [-1.0, 1.0]:
		for i in count:
			if is_open(length * (i + 0.5) / count, side) or ride_at(length * (i + 0.5) / count) or in_gap(length * (i + 0.5) / count):
				continue
			var a := frame_at(length * i / count) * Vector3(side * (wall_at(length * i / count) + 0.45), 0, 0)
			var b := frame_at(length * (i + 1) / count) * Vector3(side * (wall_at(length * (i + 1) / count) + 0.45), 0, 0)
			var basis_along := Basis.looking_at(b - a) * Basis(Vector3.UP, PI if side < 0.0 else 0.0)
			# Außen in Kurven ist die Bande länger als die Mitte: Teile entsprechend strecken.
			places.append(Transform3D(basis_along.scaled_local(Vector3(1, 1, a.distance_to(b) / gap)), (a + b) * 0.5))
			colors.append(palette[(i / 2) % palette.size()])
	var near: ArrayMesh = Props.mesh("barrier_" + spec.barrier)
	# Aufwendige Banden bekommen kleinere Kacheln, damit nur die nächsten Teile fein gezeichnet werden.
	var heavy := near.surface_get_array_index_len(0) / 3.0 * 85.0 / gap > 60000.0
	Toon.scatter(self, near, Props.mesh("barrier_" + spec.barrier, 0.4), places, colors, 50.0 if heavy else 85.0, 36.0 if heavy else 48.0, 280.0)


func _start_line() -> void:
	var line := []
	var tiles := int(road)
	for x in range(-tiles, tiles):
		for z in 2:
			line.append([Toon.box(Vector3(1, 0.02, 1)), Toon.at(x + 0.5, 0.03, z - 0.5),
				Color.WHITE if (x + z) % 2 == 0 else Color(0.08, 0.08, 0.1)])
	Toon.instance(Toon.combine(line), self, frame_at(0))


func _boost_pad(pad: Vector2) -> void:
	var frame := frame_at(pad.x * length).translated_local(Vector3(pad.y, 0, 0))
	frame.basis = frame.basis * Basis(Vector3.RIGHT, atan(slope_at(pad.x * length)))
	Toon.instance(Props.mesh("pad_" + spec.get("pad", "standard")), self, frame)


## Offene Kanten: Felswand darunter und leuchtende Steine am Rand, damit man die Kante sieht.
func _cliffs() -> void:
	var kind: String = spec.get("cliff", "fels")
	var walls: Array[Transform3D] = []
	var marks: Array[Transform3D] = []
	var gap := 5.0
	var count := roundi(length / gap)
	for side: float in [-1.0, 1.0]:
		for i in count:
			var at := length * (i + 0.5) / count
			if not is_open(at, side):
				continue
			var a := frame_at(at - gap / 2.0) * Vector3(side * wall, 0, 0)
			var b := frame_at(at + gap / 2.0) * Vector3(side * wall, 0, 0)
			var along := Basis.looking_at((b - a) * Vector3(1, 0, 1)) * Basis(Vector3.UP, PI if side < 0.0 else 0.0)
			walls.append(Transform3D(along.scaled_local(Vector3(1, 1, a.distance_to(b) / gap)), (a + b) * 0.5))
			marks.append(Transform3D(along, (a + b) * 0.5))
	if kind != "":
		Toon.scatter(self, Props.mesh("cliff_" + kind), Props.mesh("cliff_" + kind, 0.4), walls, [], 70.0, 70.0, 500.0)
	Toon.scatter(self, Props.mesh("kante_" + spec.get("edge", "stein")), null, marks, [], 70.0, 70.0, 260.0)


## Pfeiler unter der Brücke, außer wo unten die Strecke verläuft.
func _bridge(zone: Vector2) -> void:
	var places: Array[Transform3D] = []
	var along := zone.x + 4.0
	while along < zone.y:
		if ride_at(along):
			along += 14.0
			continue
		var frame := frame_at(along)
		for side: float in [-1.0, 1.0]:
			var top := frame * Vector3(side * (wall - 0.6), -1.2, 0)
			var free := true
			for i in range(0, points.size(), 2):
				var p := points[i]
				if p.y < top.y - 3.0 and Vector2(p.x - top.x, p.z - top.z).length() < wall + 2.0:
					free = false
			if free:
				places.append(Transform3D(frame.basis, top))
		along += 14.0
	Toon.scatter(self, Props.mesh("pillar_" + spec.barrier), null, places)


func _tunnel(zone: Vector2) -> void:
	var inner := []
	var outer := []
	var w := wall + 1.0
	for i in 13:
		var angle := PI * i / 12.0
		inner.append(Vector2(cos(angle) * w, sin(angle) * w * 0.8 - 0.3))
		outer.append(Vector2(-cos(angle) * (w + 1.4), sin(angle) * (w + 1.4) * 0.8 - 0.3))
	var stone: Color = spec.ground[0]
	extrude(inner, Toon.paint(), zone.x, zone.y, stone.darkened(0.15))
	extrude(outer, Toon.paint(), zone.x, zone.y, stone.lightened(0.05))
	var arches: Array[Transform3D] = []
	var lamps: Array[Transform3D] = []
	var count := roundi((zone.y - zone.x) / 9.0)
	for i in count + 1:
		var frame := frame_at(lerpf(zone.x, zone.y, float(i) / count))
		(arches if i in [0, count] else lamps).append(frame.scaled_local(Vector3(w, w * 0.8, w)))
	Toon.scatter(self, Props.mesh("portal_" + spec.barrier), null, arches)
	Toon.scatter(self, Props.mesh("rib_" + spec.barrier), null, lamps)
