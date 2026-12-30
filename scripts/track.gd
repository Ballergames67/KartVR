class_name Track
extends Node3D
## Baut die gewählte Strecke aus TrackList: Straße, Bande, Brücken, Tunnel.
## Die Mitte liegt als Punktkette im Meterabstand vor, alles rechnet mit "Metern seit dem Start".

const STEP := 2.0
const ROAD_SHADER := preload("res://shaders/road.gdshader")

var spec: Dictionary
## Links und rechts vertauscht, siehe TrackList
var mirrored := false
var road := 6.0       ## halbe Straßenbreite
var wall := 10.5      ## Abstand der Bande von der Mitte, dazwischen bremst der Randstreifen
var length := 0.0
var points := PackedVector3Array()
var spacing := 1.0
var rides: Array[Ride] = []
## Plätze der Gefahren und die Lücken, die sie in der Bande brauchen
var hazard_spots: Array[Hazards.Spot] = []
var _gaps: Array[Vector2] = []
## Loopings, Wendeln, Trichter und Steilkurven
var stunts: Array[Stunt] = []
## Abkürzungen
var cuts: Array[Cut] = []
## Je Punkt: Querneigung (positiv = rechts höher), Höhe des Geländes daneben und 1, wo die Straße frei über dem Boden steht
var roll := PackedFloat32Array()
var base := PackedFloat32Array()
var aloft := PackedByteArray()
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
	mirrored = SpeedClass.is_mirrored(SpeedClass.running)
	load_spec(Net.track_index)
	_surface()
	_barrier()
	_start_line()
	for bridge in zones("bridges"):
		_bridge(bridge)
	for pad: Vector2 in spec.pads:
		if ride_at(pad.x * length) == null:
			_boost_pad(pad)
	_cliffs()


func load_spec(index: int, extra := {}) -> void:
	spec = TrackList.spec(index, mirrored).merged(extra, true)
	road = spec.road
	wall = spec.wall
	_build_points()
	_hills()
	_shape_rides()
	_insert_stunts()
	_ease_slopes()
	cuts.clear()
	for wish: Array in spec.get("cuts", []):
		cuts.append(Cut.make(self, wish[0] * length, wish[1] * length, wish[2], wish[3]))
	# Schub vom Feld kurz davor würde den Turbo ersetzen: Solche Felder rücken hinter die Abkürzung.
	spec.pads = spec.pads.map(func(pad: Vector2) -> Vector2:
		for cut in cuts:
			if cut.kind != Cut.LEDGE and cut.from - pad.x * length > -4.0 and cut.from - pad.x * length < 70.0:
				return Vector2(fposmod(cut.to + 34.0, length) / length, pad.y)
		return pad)
	hazard_spots = Hazards.plan(self)
	if mirrored:
		for spot in hazard_spots:
			spot.side = -spot.side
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
## In Steilkurven ist die Achse nach rechts geneigt, im Looping dreht sich alles mit.
func frame_at(offset: float) -> Transform3D:
	var loop := loop_at(offset)
	if loop:
		return loop.loop_frame(fposmod(offset, length))
	var dir := _sample(offset + 1.0) - _sample(offset - 1.0)
	dir.y = 0.0
	var level := Basis.looking_at(dir)
	var lean := roll_at(offset)
	return Transform3D(level if lean == 0.0 else level * Basis(Vector3.BACK, lean), _sample(offset))


## Querneigung in Bogenmaß, positiv heißt rechts höher.
func roll_at(offset: float) -> float:
	if roll.is_empty():
		return 0.0
	var at := fposmod(offset, length) / spacing
	var i := int(at) % points.size()
	return lerpf(roll[i], roll[(i + 1) % points.size()], at - int(at))


## Looping an dieser Stelle, sonst null.
func loop_at(offset: float) -> Stunt:
	for stunt in stunts:
		if stunt.kind == Stunt.LOOP:
			var here := fposmod(offset, length)
			if here > stunt.from and here < stunt.to:
				return stunt
	return null


## Abkürzung, deren Öffnung hier auf dieser Seite liegt. end = auch am Ausgang.
func mouth_at(offset: float, side: float, end := false) -> Cut:
	var here := fposmod(offset, length)
	for cut in cuts:
		if cut.side == signf(side) and (absf(here - cut.from) < cut.mouth.x or end and absf(here - cut.to) < cut.mouth.y):
			return cut
	return null


func stunt_at(offset: float) -> Stunt:
	var here := fposmod(offset, length)
	for stunt in stunts:
		if here > stunt.from and here < stunt.to:
			return stunt
	return null


func height_at(offset: float) -> float:
	return _sample(offset).y


func slope_at(offset: float) -> float:
	if loop_at(offset):
		return 0.0
	return (_sample(offset + 2.0).y - _sample(offset - 2.0).y) / 4.0


## Vorzeichen und Stärke der Kurve bei offset (positiv = links).
func bend_at(offset: float) -> float:
	if not stunts.is_empty() and (loop_at(offset - 6.0) or loop_at(offset + 6.0) or loop_at(offset)):
		return 0.0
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
	var hand := -1.0 if mirrored else 1.0
	var k := 0
	if ride.mode == Ride.JET:
		var at := ride.from + 40.0
		while at < ride.to - 48.0:
			var side := hand if k % 2 == 0 else -hand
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
		var side := hand * sin(k * 1.15 + seed_) * wall_at(along) * 0.6
		var high := sin(k * 0.85 + seed_ * 2.0) * 0.8
		ride.rings.append(Vector3(along, side, high * (room.y if high > 0.0 else room.x)))
		along += 21.0
		k += 1


## Liegt im Umkreis eine Passage? Dort ist kein Platz für Gefahren, Bögen und Ähnliches.
func blocks(offset: float, room: float) -> bool:
	return rides.any(func(ride: Ride) -> bool: return offset > ride.from - FUNNEL - room and offset < ride.to + FUNNEL + room) \
		or cuts.any(func(cut: Cut) -> bool: return absf(offset - cut.from) < 12.0 + room or absf(offset - cut.to) < 12.0 + room) \
		or stunts.any(func(stunt: Stunt) -> bool: return offset > stunt.from - 30.0 - room and offset < stunt.to + 45.0 + room)


## Beginnt oder endet in der Nähe eine Abkürzung?
func near_mouth(offset: float, room: float) -> bool:
	return cuts.any(func(cut: Cut) -> bool: return absf(offset - cut.from) < cut.mouth.x + room or absf(offset - cut.to) < cut.mouth.y + room)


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


# --- Höhen und Kunststücke ---

## Hügel und Senken aus TrackShapes, weich ein- und auslaufend.
func _hills() -> void:
	for hill: Array in spec.get("hills_at", []):
		var middle: float = hill[0] * length
		for i in range(int((middle - hill[1]) / spacing), ceili((middle + hill[1]) / spacing) + 1):
			var k := posmod(i, points.size())
			points[k].y += hill[2] * pow(cos(clampf((i * spacing - middle) / hill[1], -1.0, 1.0) * PI / 2.0), 2.0)


const STEEP := 0.3


## Glättet Stellen, die durch Hügel und Steilkurven zu steil geworden sind. Passagen und Wendeln bleiben, wie sie sind.
func _ease_slopes() -> void:
	var n := points.size()
	for turn in 14:
		var weak := PackedByteArray()
		weak.resize(n)
		var found := false
		for i in n:
			if absf(points[(i + 1) % n].y - points[i - 1].y) > STEEP * 2.0 * spacing and not _fixed(i):
				found = true
				for k in range(-14, 15):
					weak[posmod(i + k, n)] = 1
		if not found:
			return
		for pass_ in 24:
			for i in n:
				if weak[i] and not _fixed(i):
					var y := (points[i - 1].y + points[(i + 1) % n].y) / 2.0
					base[i] += y - points[i].y
					points[i].y = y


func _fixed(i: int) -> bool:
	return _ride_of[i] > 0 or aloft[i] > 0


## Fügt die Elemente aus spec.stunts in die fertige Linie ein, von hinten nach vorn, damit die Lagen stimmen.
func _insert_stunts() -> void:
	stunts.clear()
	var n := points.size()
	roll.resize(n)
	roll.fill(0.0)
	aloft.resize(n)
	aloft.fill(0)
	base.resize(n)
	for i in n:
		base[i] = points[i].y
	var before := length
	## [alte Lage, eingefügte Länge]
	var added: Array[Vector2] = []
	var list: Array = spec.get("stunts", []).duplicate()
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	for wish: Array in list:
		var at := roundi(wish[1] * before / spacing)
		var extras: Dictionary = wish[-1] if wish[-1] is Dictionary else {}
		var stunt := Stunt.new()
		stunt.kind = wish[0]
		stunt.extras = extras
		var count := 0
		match stunt.kind:
			Stunt.BANK:
				_bank(stunt, at, roundi(wish[2] * before / spacing), extras.get("angle", 27.0))
			Stunt.LOOP:
				count = _loop(stunt, at)
			_:
				count = _spiral(stunt, at)
		for other in stunts:
			other.from += count * spacing
			other.to += count * spacing
		stunts.append(stunt)
		if count > 0:
			added.append(Vector2(at * spacing, count * spacing))
			for ride in rides:
				if ride.from > at * spacing:
					ride.from += count * spacing
					ride.to += count * spacing
					for list_: Array in [ride.rings, ride.ramps, ride.pads]:
						for i in list_.size():
							list_[i].x += count * spacing
	if not added.is_empty():
		_remap(added, before)
	# Schubfelder vor dem Looping, damit jeder genug Schwung hat.
	for stunt in stunts:
		if stunt.kind == Stunt.LOOP:
			spec.pads = spec.pads + [Vector2((stunt.from - 9.0) / length, -2.4), Vector2((stunt.from - 9.0) / length, 2.4)]
	var free: Array = spec.get("bridges", []).duplicate()
	for stunt in stunts:
		if stunt.kind == Stunt.HELIX or stunt.kind == Stunt.FUNNEL:
			# Oben steht die Straße frei, unten trägt sie der Boden.
			var top := stunt.rise > 0.0
			free.append([(stunt.from - (14.0 if top else 48.0)) / length, (stunt.to + 48.0 if top else lerpf(stunt.from, stunt.to, 0.8)) / length])
	spec.bridges = free


## Rechnet alle Lagen der Streckenbeschreibung auf die längere Runde um.
func _remap(added: Array[Vector2], before: float) -> void:
	var to_new := func(part: float) -> float:
		var at := part * before
		for piece in added:
			if piece.x <= part * before:
				at += piece.y
		return at / length
	spec.rows = spec.rows.map(to_new)
	spec.pads = spec.pads.map(func(pad: Vector2) -> Vector2: return Vector2(to_new.call(pad.x), pad.y))
	for key: String in ["drops", "bridges", "tunnels"]:
		if spec.has(key):
			spec[key] = spec[key].map(func(zone: Array) -> Array:
				var moved := zone.duplicate()
				if zone[0] is float:
					moved[0] = to_new.call(zone[0])
					moved[1] = to_new.call(zone[1])
				return moved)


## Platz für Rampen vor und hinter einem Element: bis zur nächsten Passage oder dem nächsten Element.
func _space_around(at: int) -> Vector2i:
	var room := Vector2i(150, 150)
	for side in 2:
		var way := 1 if side == 1 else -1
		var k := 1
		while k < 150:
			var i := posmod(at + way * k, points.size())
			if _ride_of[i] > 0 or roll[i] != 0.0 or aloft[i] > 0 or i == 0:
				break
			k += 1
		room[side] = maxi(k - 8, 10)
	return room


## Verteilt einen Höhenunterschied weich auf die Strecke davor und danach.
func _ease_height(at: int, rise: float) -> void:
	var room := _space_around(at)
	var part := float(room.x) / (room.x + room.y)
	var level: float = spec.get("liquid_level", -INF)
	# Nicht ins Wasser graben: was davor nicht geht, muss danach abgebaut werden.
	if rise > 0.0 and points[at].y - rise * part < level + 2.0:
		part = clampf((points[at].y - level - 2.0) / rise, 0.0, part)
	for k in range(-room.x, room.y + 1):
		var i := posmod(at + k, points.size())
		var add := 0.0
		if k <= 0:
			add = -rise * part * (1.0 - smoothstep(0.0, room.x, -k))
		else:
			add = rise * (1.0 - part) * (1.0 - smoothstep(0.0, room.y, k))
		points[i].y += add
		base[i] += add


func _insert(at: int, fresh: PackedVector3Array) -> void:
	var count := fresh.size()
	var half := _half[at]
	for i in count:
		points.insert(at + 1 + i, fresh[i])
		base.insert(at + 1 + i, fresh[i].y)
		roll.insert(at + 1 + i, 0.0)
		aloft.insert(at + 1 + i, 0)
		_ride_of.insert(at + 1 + i, 0)
		_half.insert(at + 1 + i, half)
		_down.insert(at + 1 + i, 0.0)
		_up.insert(at + 1 + i, 0.0)
	length = points.size() * spacing


## Schiebt die Linie um at herum zur Seite: davor laufend auf -before, danach von after zurück auf 0.
func _sidestep(at: int, before: float, after: float, reach: int) -> void:
	var moved := points.duplicate()
	for k in range(-reach, reach + 1):
		var i := posmod(at + k, points.size())
		var dir := points[posmod(i + 1, points.size())] - points[posmod(i - 1, points.size())]
		var side := Vector3(-dir.z, 0, dir.x).normalized()
		moved[i] = points[i] + side * (before if k <= 0 else after) * (1.0 - smoothstep(0.0, reach, absi(k)))
	points = moved


const LOOP_HALF := 5.4


func _loop(stunt: Stunt, at: int) -> int:
	stunt.radius = stunt.extras.get("radius", 10.5)
	var way: float = stunt.extras.get("side", 1.0)
	stunt.shift = (LOOP_HALF * 2.0 + 1.8) * way
	var frame := frame_at(at * spacing)
	# Rund um den Fuß ist die Straße eben.
	var y := points[at].y
	for k in range(-60, 61):
		var i := posmod(at + k, points.size())
		points[i].y = lerpf(y, points[i].y, smoothstep(14.0, 60.0, absf(k)))
		base[i] = points[i].y
	_sidestep(at, -stunt.shift / 2.0, stunt.shift / 2.0, mini(55, mini(_space_around(at).x, _space_around(at).y)))
	stunt.foot = points[at]
	stunt.ahead = -frame.basis.z
	stunt.right = frame.basis.x
	var count := roundi(TAU * stunt.radius / spacing)
	stunt.from = at * spacing
	stunt.to = (at + count) * spacing
	var fresh := PackedVector3Array()
	for i in count:
		fresh.append(stunt.loop_frame(stunt.from + (i + 1) * spacing).origin)
	_insert(at, fresh)
	for k in range(-34, count + 35):
		var i := posmod(at + k, points.size())
		var away := maxf(maxf(-k, k - count), 0.0)
		_half[i] = minf(_half[i], lerpf(LOOP_HALF, wall, smoothstep(4.0, 34.0, away)))
		if k > 0 and k <= count:
			aloft[i] = 1
			base[i] = y
	return count


## Wendel (rise über oder unter 0) und Trichter (wird nach innen enger).
func _spiral(stunt: Stunt, at: int) -> int:
	var funnel := stunt.kind == Stunt.FUNNEL
	var turns: int = stunt.extras.get("turns", 1)
	var outer: float = stunt.extras.get("radius", 37.0 if funnel else 25.0)
	var inner: float = stunt.extras.get("inner", 16.0 if funnel else outer)
	stunt.rise = stunt.extras.get("rise", -15.0 if funnel else (9.5 if turns == 1 else 9.0) * turns)
	var way: float = stunt.extras.get("side", 1.0)
	var room := _space_around(at)
	_ease_height(at, stunt.rise)
	var frame := frame_at(at * spacing)
	var start := points[at]
	var side := frame.basis.x * way
	var ahead := -frame.basis.z
	stunt.middle = start + side * outer
	var fresh := PackedVector3Array()
	var leans := PackedFloat32Array()
	# Erst fein abtasten, dann gleichmäßig verteilen.
	var fine := PackedVector3Array()
	var steps := turns * 720
	for i in steps + 1:
		var t := float(i) / steps
		var a := t * turns * TAU
		var r := lerpf(outer, inner, smoothstep(0.0, 1.0, t))
		fine.append(stunt.middle + (-side * cos(a) + ahead * sin(a)) * r + Vector3.UP * stunt.rise * (t if not funnel else smoothstep(0.0, 1.0, t) * 0.5 + t * 0.5))
	var total := 0.0
	for i in steps:
		total += fine[i].distance_to(fine[i + 1])
	var count := roundi(total / spacing)
	var passed := 0.0
	var k := 0
	for i in range(1, count + 1):
		var goal := total * i / count
		while k < steps - 1 and passed + fine[k].distance_to(fine[k + 1]) < goal:
			passed += fine[k].distance_to(fine[k + 1])
			k += 1
		fresh.append(fine[k].lerp(fine[k + 1], clampf((goal - passed) / maxf(fine[k].distance_to(fine[k + 1]), 0.001), 0.0, 1.0)))
		leans.append(float(i) / count)
	if inner < outer:
		_sidestep(at, 0.0, (outer - inner) * way, mini(80, room.y))
	_insert(at, fresh)
	stunt.from = at * spacing
	stunt.to = (at + count) * spacing
	# Nach innen geneigt: die Außenseite liegt höher.
	var tilt := deg_to_rad(stunt.extras.get("angle", 27.0 if funnel else 9.0)) * -way
	for i in count:
		var p := at + 1 + i
		var ease := smoothstep(0.0, 26.0, i) * (1.0 - smoothstep(count - 26.0, count, i))
		roll[p] = tilt * ease
		aloft[p] = 1
		if funnel:
			_half[p] = minf(_half[p], lerpf(wall, 7.6, ease))
	return count


## Steilkurve: innen bleibt die Straße unten, außen steigt sie an. Man fährt hinauf und wieder hinunter.
func _bank(stunt: Stunt, from: int, to: int, angle: float) -> void:
	from -= 14
	to += 14
	stunt.from = from * spacing
	stunt.to = to * spacing
	var sum := 0.0
	for i in range(from, to, 4):
		sum += bend_at(i * spacing)
	var way := signf(sum)
	stunt.extras = stunt.extras.merged({way = way})
	var ease := minf(34.0, (to - from) * 0.46)
	for i in range(from, to + 1):
		var k := posmod(i, points.size())
		var t := smoothstep(0.0, ease, i - from) * smoothstep(0.0, ease, to - i)
		roll[k] = deg_to_rad(angle) * way * t
		points[k].y += (wall + 0.5) * sin(deg_to_rad(angle) * t)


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
	var under: Color = c[6].lerp(Color("8f8c88"), 0.55) # Unterseite der Brücken und Wendeln, von unten kommt kaum Licht
	for span in road_spans():
		# In Abschnitte geteilt, damit nur Sichtbares gezeichnet wird.
		var parts := ceili((span.y - span.x) / 160.0)
		for i in parts:
			extrude([Vector2(-w, 0), Vector2(w, 0)], m, lerpf(span.x, span.y, float(i) / parts), lerpf(span.x, span.y, float(i + 1) / parts))
		extrude([Vector2(w, 0), Vector2(w, -1.3), Vector2(-w, -1.3), Vector2(-w, 0)], Toon.paint(), span.x, span.y, under, 5)
	# Abbruchkanten an den Portalen schließen.
	for ride in rides:
		for at: float in [ride.from, ride.to]:
			Toon.instance(Toon.combine([[Toon.box(Vector3(w * 2.0, 1.34, 0.5)), Toon.at(0, -0.69, 0), under, 5]]), self, frame_at(at))


## Zieht ein Profil (x = rechts, y = oben) an der Strecke entlang.
## Von links nach rechts gezeichnet zeigt die Fläche nach oben.
func extrude(profile: Array, material: Material, from: float, to: float, color := Color.WHITE, skin := -1) -> void:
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
				uvs.append(Vector2(skin + 1.0, 0.0) if painted else Vector2(v.x, along))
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
			if is_open(length * (i + 0.5) / count, side) or ride_at(length * (i + 0.5) / count) or in_gap(length * (i + 0.5) / count) or mouth_at(length * (i + 0.5) / count, side, true):
				continue
			var a := frame_at(length * i / count) * Vector3(side * (wall_at(length * i / count) + 0.45), 0, 0)
			var b := frame_at(length * (i + 1) / count) * Vector3(side * (wall_at(length * (i + 1) / count) + 0.45), 0, 0)
			var basis_along := Basis.looking_at(b - a, frame_at(length * (i + 0.5) / count).basis.y) * Basis(Vector3.UP, PI if side < 0.0 else 0.0)
			# Außen in Kurven ist die Bande länger als die Mitte: Teile entsprechend strecken.
			places.append(Transform3D(basis_along.scaled_local(Vector3(1, 1, a.distance_to(b) / gap)), (a + b) * 0.5))
			colors.append(palette[(i / 2) % palette.size()])
	var near: ArrayMesh = Props.mesh("barrier_" + spec.barrier)
	# Die Kacheln sind kleiner als die Sichtweite der feinen Teile, sonst stünde direkt neben einem die grobe Fassung.
	# Aufwendige Banden bekommen noch kleinere, damit nur die nächsten Teile fein gezeichnet werden.
	var heavy := near.surface_get_array_index_len(0) / 3.0 * 85.0 / gap > 60000.0
	Toon.scatter(self, near, Props.mesh("barrier_" + spec.barrier, 0.4), places, colors, 34.0 if heavy else 52.0, 42.0 if heavy else 56.0, 280.0)


## Aufgemaltes Schachbrett, drei Reihen tief, mit weißem Strich davor und dahinter
func _start_line() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tiles := roundi(road * 2.0 / 0.8)
	var size := road * 2.0 / tiles
	var lay := func(from: Vector2, to: Vector2, color: Color) -> void:
		for at: Vector2 in [from, Vector2(to.x, from.y), to, from, to, Vector2(from.x, to.y)]:
			tool.set_color(color)
			tool.set_normal(Vector3.UP)
			tool.set_uv(Vector2(8.0, 0.0)) # Asphalt, siehe look.gdshaderinc
			tool.add_vertex(Vector3(at.x, 0.035, at.y))
	for x in tiles:
		for z in 3:
			var from := Vector2(-road + x * size, (z - 1.5) * size)
			lay.call(from, from + Vector2(size, size), Color(0.93, 0.93, 0.95) if (x + z) % 2 == 0 else Color(0.09, 0.09, 0.12))
	for side: float in [-1.0, 1.0]:
		var middle := side * size * 1.85
		lay.call(Vector2(-road, middle - 0.11), Vector2(road, middle + 0.11), Color(0.93, 0.93, 0.95))
	tool.index()
	tool.set_material(Toon.paint())
	Toon.instance(tool.commit(), self, frame_at(0))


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


## Pfeiler je Bande, alle anderen Strecken bekommen welche aus Stein.
const PILLARS := {
	rope = "pillar_rope", neon = "pillar_neon", log = "pillar_log", energie = "pillar_energie", western = "pillar_western", zirkus = "pillar_zirkus",
	ring = "pillar_ring", bausteine = "pillar_bausteine", moos = "pillar_moos",
	mine = "pfeiler_holz", fass = "pfeiler_holz", zaun = "pfeiler_holz", bambus = "pfeiler_holz", pilz = "pfeiler_holz", girlande = "pfeiler_holz", buecher = "pfeiler_holz",
	eisen = "pfeiler_stahl", leitplanke = "pfeiler_stahl", absperrung = "pfeiler_stahl", modul = "pfeiler_stahl", star = "pfeiler_stahl",
	candy = "pfeiler_bunt", keks = "pfeiler_bunt",
}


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
	Toon.scatter(self, Props.mesh(PILLARS.get(spec.barrier, "pfeiler_stein")), null, places)
