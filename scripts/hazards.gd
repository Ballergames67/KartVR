class_name Hazards
extends Node3D
## Gefahren der Umgebung: Rollendes, Pendel, Stampfer, Fontänen, Tiere, Flammen, Wind.
## Jede Lage folgt allein aus der Rennzeit, deshalb steht alles auf jedem Gerät gleich, ohne dass etwas übertragen wird.
## Getroffen wird jeder Fahrer auf dem Gerät, das ihn steuert.

## Art, dazu was sie braucht. Die Plätze sucht plan() selbst, at verschiebt sie auf der Runde, count ist ihre Zahl.
## roll: rollt quer über die Straße. walk: läuft quer und zurück. swing: Pendel am Gerüst. stomp: Stampfer am Gerüst.
## vent: Fontänen aus Schloten. rise: Zacken aus dem Boden. drop: fällt von oben. jet: Flamme von der Seite.
## laser: Strahlen, abwechselnd links und rechts. spin: Drehkreuz. gust: Seitenwind. pull: zieht zu sich hin.
const ALL: Dictionary[String, Array] = {
	sonnenwiese = [{kind = "roll", model = "heurolle", size = 1.35, gate = "holz", at = 0.08, count = 3}],
	kirschhain = [{kind = "swing", model = "balken", frame = "tempel", at = 0.05, count = 3}],
	herbstwald = [{kind = "roll", model = "baumstamm", size = 0.95, gate = "holz", at = 0.02, count = 3, turned = true}],
	tulpenmuehlen = [{kind = "walk", model = "kuh", size = 1.15, speed = 2.6, herd = 3, at = 0.1, count = 3}],
	palmenbucht = [{kind = "drop", model = "kokosnuss", size = 1.0, at = 0.03, count = 2, bits = "platte", tone = "#7a5230"}, {kind = "walk", model = "krabbe", size = 2.2, speed = 3.4, herd = 2, sideways = true, at = 0.3, count = 2}],
	korallenriff = [{kind = "walk", model = "hai", size = 0.85, speed = 6.5, herd = 1, lift = -0.4, swim = true, at = 0.1, count = 3}],
	piratenbucht = [{kind = "swing", model = "anker", frame = "holz", at = 0.12, count = 3}],
	klippen = [{kind = "walk", model = "schaf", size = 1.3, speed = 2.4, herd = 4, at = 0.2, count = 2}, {kind = "gust", at = 0.45, count = 2}],
	oasenbasar = [{kind = "walk", model = "kamel", size = 1.15, speed = 2.8, herd = 2, at = 0.05, count = 3}],
	pharaonengrab = [{kind = "roll", model = "felskugel", size = 1.7, gate = "stein", at = 0.05, count = 3, speed = 6.0}],
	kaktuscanyon = [{kind = "roll", model = "rollbusch", size = 2.0, centre = 0.55, gate = "", hop = 0.9, speed = 9.0, at = 0.03, count = 3}],
	goldmine = [{kind = "walk", model = "lore", size = 1.15, speed = 9.5, herd = 2, gate = "holz", rails = true, at = 0.02, count = 3}],
	frostgipfel = [{kind = "roll", model = "schneeball", size = 1.6, gate = "eis", at = 0.05, count = 3}],
	gletscher = [{kind = "drop", model = "eiszapfen", size = 1.1, at = 0.05, count = 2, bits = "scherbe", tone = "#d8f2ff"}, {kind = "rise", model = "stachel_eis", at = 0.35, count = 2}],
	polarlicht = [{kind = "walk", model = "eisbaer", size = 1.35, speed = 3.0, herd = 2, at = 0.02, count = 3}],
	winterdorf = [{kind = "walk", model = "schlitten", size = 0.72, speed = 9.0, herd = 1, at = 0.05, count = 3}],
	vulkanschlund = [{kind = "vent", model = "lava", at = 0.05, count = 3}],
	drachenhort = [{kind = "jet", model = "drachenschaedel", size = 0.5, at = 0.03, count = 3}],
	schmiede = [{kind = "stomp", model = "hammer", frame = "stahl", at = 0.04, count = 3}],
	aschewald = [{kind = "walk", model = "feuerwirbel", size = 0.85, speed = 3.6, herd = 1, drift = true, at = 0.03, count = 3}],
	adlerhorst = [{kind = "gust", at = 0.06, count = 3}],
	wolkenkloster = [{kind = "swing", model = "glocke", frame = "tempel", at = 0.13, count = 3}],
	kristallhoehle = [{kind = "rise", model = "stachel_kristall", at = 0.04, count = 3}],
	wasserfall = [{kind = "walk", model = "frosch", size = 1.8, speed = 4.4, herd = 2, hop = 2.2, at = 0.02, count = 2}, {kind = "vent", model = "wasser", at = 0.4, count = 2}],
	neonstadt = [{kind = "laser", at = 0.06, count = 3}],
	containerhafen = [{kind = "swing", model = "container", frame = "stahl", at = 0.04, count = 3}],
	hochhausdaecher = [{kind = "swing", model = "birne", frame = "stahl", at = 0.07, count = 3}],
	rummelplatz = [{kind = "spin", at = 0.04, count = 3}],
	dschungeltempel = [{kind = "stomp", model = "steinfaust", frame = "stein", at = 0.12, count = 2}, {kind = "roll", model = "felskugel", size = 1.5, gate = "stein", at = 0.45, count = 1}],
	pilzwald = [{kind = "vent", model = "spore", at = 0.03, count = 3}],
	dinotal = [{kind = "walk", model = "triceratops", size = 1.05, speed = 5.2, herd = 1, at = 0.03, count = 3}],
	geisterschloss = [{kind = "swing", model = "axt", frame = "tempel", at = 0.2, count = 2}, {kind = "walk", model = "gespenst", size = 1.2, speed = 4.0, herd = 2, lift = 0.4, swim = true, at = 0.5, count = 2}],
	bonbontal = [{kind = "roll", model = "donutrolle", size = 1.5, gate = "bunt", at = 0.05, count = 2}, {kind = "vent", model = "schoko", at = 0.4, count = 2}],
	spielzeugkiste = [{kind = "walk", model = "kreisel", size = 1.25, speed = 4.2, herd = 2, drift = true, whirl = 9.0, at = 0.03, count = 2}, {kind = "walk", model = "aufziehroboter", size = 1.2, speed = 2.6, herd = 2, at = 0.4, count = 1}],
	fruehstueck = [{kind = "rise", model = "toast_riese", base = "toaster", at = 0.03, count = 3}],
	bibliothek = [{kind = "drop", model = "buch_riese", size = 1.1, at = 0.05, count = 3, bits = "platte", tone = "#e9dcba"}],
	sternenbahn = [{kind = "drop", model = "stern_fallend", size = 1.2, at = 0.05, count = 3, bits = "stern", tone = "#ffe27a"}],
	mondbasis = [{kind = "drop", model = "meteor", size = 1.2, at = 0.05, count = 2, bits = "kern", tone = "#ff9a3a"}, {kind = "walk", model = "mondrover", size = 0.95, speed = 4.5, herd = 1, at = 0.4, count = 2}],
	saturnringe = [{kind = "roll", model = "ringfels", size = 0.95, centre = 0.4, gate = "", hop = 0.5, speed = 6.5, at = 0.12, count = 3}],
	galaxie = [{kind = "pull", model = "schwarzes_loch", size = 0.34, at = 0.15, count = 3}],
}

const SIGHT := 190.0
## Halbmesser eines Karts beim Anstoßen
const KART := Vector2(0.75, 1.1)
const WIND := 6.5


class Spot:
	var offset := 0.0
	var wish: Dictionary
	var shift := 0.0        ## Versatz in Sekunden
	var side := 1.0
	var half := 10.0        ## Platz bis zur Bande
	var frame: Transform3D
	var tilt := Basis.IDENTITY
	var nodes: Array[Node3D] = []
	var root: Node3D
	var last := -1
	var sounded := -1


## Was gerade gefährlich ist: Mitte und Halbmesser, je quer und längs, dazu die Höhe.
class Body:
	var at: Vector2
	var half: Vector2
	var top := 9.0

	func _init(p_at: Vector2, p_half: Vector2, p_top := 9.0) -> void:
		at = p_at
		half = p_half
		top = p_top


var race: Race
var track: Track
var spots: Array[Spot] = []
var _clock := 0.0
var _bits: Bits
var _dust: Bits
var _dust_wait := 0.0


# --- Plätze ---

## Sucht für jede Gefahr der Strecke freie, möglichst gerade Stellen. Läuft vor dem Bau der Bande, damit dort Lücken bleiben.
static func plan(on: Track) -> Array[Spot]:
	var found: Array[Spot] = []
	for wish: Dictionary in ALL.get(on.spec.id, []):
		var room := 40.0 if wish.kind == "gust" else 16.0
		for i: int in wish.count:
			var goal := fposmod(float(wish.at) + float(i) / wish.count, 1.0) * on.length
			var best := INF
			var at := -1.0
			var step := 0.0
			while step < on.length * 0.5 / wish.count + 60.0:
				for way: float in [1.0, -1.0]:
					var here := fposmod(goal + step * way, on.length)
					var cost := _cost(on, here, room, wish, found)
					if cost + step * 0.2 < best:
						best = cost + step * 0.2
						at = here
				if best < step * 0.2:
					break
				step += 4.0
			if at < 0.0 or best >= 1000.0:
				continue
			var spot := Spot.new()
			spot.offset = at
			spot.wish = wish
			spot.shift = i * 1.9 + found.size() * 0.7
			spot.side = 1.0 if i % 2 == 0 else -1.0
			spot.half = on.wall_at(at)
			spot.frame = on.frame_at(at)
			spot.tilt = Basis(Vector3.RIGHT, atan(on.slope_at(at)))
			found.append(spot)
	return found


## Wie schlecht passt es hier? Ab 1000 gar nicht.
static func _cost(on: Track, at: float, room: float, wish: Dictionary, others: Array[Spot]) -> float:
	if at < 55.0 or at > on.length - 45.0:
		return 1000.0
	if on.blocks(at, room):
		return 1000.0
	for other in others:
		if absf(wrapf(at - other.offset, -on.length / 2.0, on.length / 2.0)) < 60.0:
			return 1000.0
	for row: float in on.spec.rows:
		if absf(at - row * on.length) < room * 0.5 + 6.0:
			return 1000.0
	for pad: Vector2 in on.spec.pads:
		if absf(at - pad.x * on.length) < 12.0:
			return 1000.0
	var high: bool = wish.kind in ["swing", "stomp", "drop"]
	var wide: bool = wish.kind in ["roll", "walk", "swing", "stomp", "jet", "laser"]
	if wide and (on.is_open(at, 1.0) or on.is_open(at, -1.0) or on.wall_at(at) < on.wall - 0.1):
		return 1000.0
	if on.in_zone(at, on.zones("tunnels")) or on.in_zone(at + 8.0, on.zones("tunnels")) or on.in_zone(at - 8.0, on.zones("tunnels")):
		return 1000.0
	if wide and on.in_zone(at, on.zones("bridges")):
		return 1000.0
	# Andere Teile der Strecke darüber, darunter oder dicht daneben
	if wide or high:
		var here := on.frame_at(at).origin
		var away := 40.0
		while away < on.length - 40.0:
			var p := on.frame_at(at + away).origin
			if Vector2(p.x - here.x, p.z - here.z).length() < on.wall * 2.0 + 7.0:
				return 1000.0
			away += 7.0
	return absf(on.bend_at(at)) * 1500.0 + absf(on.slope_at(at)) * 120.0


## Lücken in der Bande, durch die etwas hereinkommt: Mitte und halbe Breite in Metern.
static func gaps(list: Array[Spot]) -> Array[Vector2]:
	var found: Array[Vector2] = []
	for spot in list:
		if spot.wish.kind == "roll" or (spot.wish.kind == "walk" and not spot.wish.get("swim", false)):
			found.append(Vector2(spot.offset, 3.0 if spot.wish.get("gate", "") != "" else maxf(2.6, spot.wish.get("herd", 1) * 1.5)))
	return found


# --- Aufbau ---

func build(p_race: Race, scenery: Scenery) -> void:
	race = p_race
	track = race.track
	spots = track.hazard_spots
	for spot in spots:
		spot.root = Node3D.new()
		add_child(spot.root)
		spot.root.transform = Transform3D(spot.frame.basis * spot.tilt, spot.frame.origin)
		call("_build_" + spot.wish.kind, spot)
	_bits = Bits.make("bit_wolke", 60, self)


## Hält die Seiten frei, damit keine Deko in Toren und Gerüsten steht.
static func reserve(on: Track, scenery: Scenery) -> void:
	for spot in on.hazard_spots:
		for side: float in [-1.0, 1.0]:
			scenery.reserve(spot.frame * Vector3(side * (spot.half + 4.0), 0, 0), 4.5)


func _add(spot: Spot, kind: String, at := Transform3D.IDENTITY, moving := true) -> Node3D:
	var node := Props.single_piece(kind)
	spot.root.add_child(node)
	node.transform = at
	if moving:
		spot.nodes.append(node)
	return node


func _gates(spot: Spot) -> void:
	var gate: String = spot.wish.get("gate", "")
	if gate == "":
		return
	for side: float in [-1.0, 1.0]:
		_add(spot, "durchlass_" + gate, Toon.at(side * (spot.half + 1.1), -0.25, 0, Vector3(0, 0.0 if side > 0.0 else PI, 0)), false)


func _build_roll(spot: Spot) -> void:
	_gates(spot)
	_add(spot, spot.wish.model)


func _build_walk(spot: Spot) -> void:
	_gates(spot)
	for i: int in spot.wish.herd:
		var node := _add(spot, spot.wish.model)
		# Tiere haben eine zweite Fassung mit laufenden Beinen, beim Warten zeigt sich die stehende.
		if ModelIndex.WHERE.has(spot.wish.model + "_lauf"):
			var body := Node3D.new()
			spot.root.add_child(body)
			node.reparent(body, false)
			body.add_child(Props.single_piece(spot.wish.model + "_lauf"))
			spot.nodes[-1] = body
	if spot.wish.get("rails", false):
		var parts := []
		var w := spot.half + 2.0
		for i in int(w * 2.0 / 0.9):
			parts.append([Toon.box(Vector3(0.24, 0.07, 1.9)), Toon.at(-w + (i + 0.5) * 0.9, 0.03, 0), Props.DARK_WOOD])
		for z: float in [-0.62, 0.62]:
			parts.append([Toon.box(Vector3(w * 2.0, 0.09, 0.1)), Toon.at(0, 0.08, z), Color(0.5, 0.5, 0.54, 0.5)])
		Toon.instance(Toon.combine(parts), spot.root)


## Höhe des Drehpunkts und Länge des Pendels
const PIVOT := 8.75
const ARM := 8.3


func _frame(spot: Spot) -> void:
	_add(spot, "geruest_" + spot.wish.frame, Transform3D(Basis.from_scale(Vector3(spot.half + 1.7, 1, 1)), Vector3(0, -0.25, 0)), false)


func _build_swing(spot: Spot) -> void:
	_frame(spot)
	_add(spot, "pendel_" + spot.wish.model)


func _build_stomp(spot: Spot) -> void:
	_frame(spot)
	for i in 2:
		_add(spot, spot.wish.model)
	for i in 2:
		_add(spot, "warnring")


func _build_vent(spot: Spot) -> void:
	for i in 3:
		_add(spot, "schlot_" + spot.wish.model, Transform3D(Basis.from_scale(Vector3.ONE * 0.85), _vent_at(i)), false)
		_add(spot, "saeule_" + spot.wish.model)


func _vent_at(i: int) -> Vector3:
	return Vector3((i - 1) * track.road * 0.66, 0.0, (i % 2) * -5.0)


func _build_rise(spot: Spot) -> void:
	for i in 3:
		_add(spot, spot.wish.get("base", "riss"), Transform3D(Basis.IDENTITY, _vent_at(i) * Vector3(1, 1, 0.4)), false)
		_add(spot, spot.wish.model)


func _build_drop(spot: Spot) -> void:
	_add(spot, spot.wish.model)
	_add(spot, "warnring")


func _build_jet(spot: Spot) -> void:
	for side: float in [-1.0, 1.0]:
		_add(spot, spot.wish.model, Toon.at(side * (spot.half + 3.0), -0.6, side * 4.5, Vector3(0, PI / 2 * side, 0), Vector3.ONE * spot.wish.size), false)
	for i in 2:
		_add(spot, "flammenstoss")


func _build_laser(spot: Spot) -> void:
	for x: float in [-1.0, 0.0, 1.0]:
		_add(spot, "laserpfosten", Toon.at(x * (spot.half - 0.3), 0, 0, Vector3.ZERO, Vector3.ONE * (0.8 if x == 0.0 else 1.0)), false)
	for i in 2:
		_add(spot, "laserstrahl")


func _build_spin(spot: Spot) -> void:
	_add(spot, "drehkreuz")
	for i in 3:
		_add(spot, "gondelarm")


func _build_gust(spot: Spot) -> void:
	for z: float in [-18.0, 0.0, 18.0]:
		for side: float in [-1.0, 1.0]:
			var frame := track.frame_at(spot.offset - z)
			var node := _add(spot, "windsack")
			node.top_level = true
			node.global_transform = frame * Toon.at(side * (track.wall_at(spot.offset - z) + 0.9), 0, 0)
	_dust = Bits.make("", 70, self, Toon.combine([[Toon.box(Vector3(1.5, 0.03, 0.05)), Toon.at(0, 0, 0), Color(1, 1, 1, 0.0)]]))
	_dust.gravity = 0.0
	_dust.drag = 0.0


func _build_pull(spot: Spot) -> void:
	_add(spot, spot.wish.model)


# --- Bewegung: Bodies für die Berechnung, _show_ für die Modelle ---

## Zeit für alle Geräte gleich: Rennzeit, davor eine eigene Uhr.
func clock() -> float:
	return race.race_time if race.race_time > 0.0 else _clock


## Alles Gefährliche an diesem Ort zur Zeit t. x = Meter rechts, y = Meter voraus.
func bodies(spot: Spot, t: float) -> Array[Body]:
	return call("_bodies_" + spot.wish.kind, spot, t + spot.shift)


## Lage eines Rollenden: x, und wie weit es gerollt ist.
func _roll_at(spot: Spot, t: float) -> Vector3:
	var edge := spot.half + 3.2
	var speed: float = spot.wish.get("speed", 6.5)
	var span := edge * 2.0 / speed
	var cycle := span + 1.6
	var number := floori(t / cycle)
	var way := spot.side * (1.0 if number % 2 == 0 else -1.0)
	var u := minf(fposmod(t, cycle) / span, 1.0)
	return Vector3(lerpf(edge, -edge, u) * way, -way, u)


func _bodies_roll(spot: Spot, t: float) -> Array[Body]:
	var at := _roll_at(spot, t)
	if at.z >= 1.0:
		return []
	var r: float = spot.wish.size * (0.6 if spot.wish.model == "rollbusch" else 0.92)
	return [Body.new(Vector2(at.x, 0), Vector2(r * 0.85, 2.2 if spot.wish.get("turned", false) else r))]


func _show_roll(spot: Spot, t: float) -> void:
	var at := _roll_at(spot, t)
	var size: float = spot.wish.size
	var centre: float = spot.wish.get("centre", 0.0)
	var r := size * (centre if centre > 0.0 else 1.0)
	var node := spot.nodes[0]
	node.visible = at.z < 1.0
	var hop: float = absf(sin(at.z * 14.0)) * spot.wish.get("hop", 0.0)
	# Modelle mit Achse längs der Straße; -at.x / r ist der abgerollte Winkel.
	var turn := Basis(Vector3.BACK, -at.x / r) * Basis(Vector3.UP, PI / 2.0)
	node.transform = Transform3D(turn.scaled(Vector3.ONE * size), Vector3(at.x, r + hop - 0.03, 0)) * Transform3D(Basis.IDENTITY, Vector3(0, -centre, 0))
	if at.z < 1.0 and absf(at.x) < spot.half:
		_trail(spot, Vector3(at.x, 0.1, 0), Color(0.75, 0.7, 0.62))


## Lage eines Laufenden: hin, kurz warten, zurück. z = Richtung (0 beim Warten)
func _walk_at(spot: Spot, i: int, t: float) -> Vector3:
	var edge := spot.half + (3.4 if spot.wish.get("gate", "") != "" else 2.0)
	var speed: float = spot.wish.speed
	var herd: int = spot.wish.herd
	var span := edge * 2.0 / speed
	var cycle := (span + 1.4) * 2.0
	var own := fposmod(t - i * (1.1 if herd > 2 else 1.9) * minf(3.0 / speed, 1.0), cycle)
	var z := (i - (herd - 1) / 2.0) * 2.5
	if spot.wish.get("drift", false):
		z += sin(t * 0.9 + i * 2.0) * 3.0
	if own < span:
		return Vector3(lerpf(edge, -edge, own / span) * spot.side, z, -spot.side)
	if own < span + 1.4:
		return Vector3(-edge * spot.side, z, 0)
	if own < span * 2.0 + 1.4:
		return Vector3(lerpf(-edge, edge, (own - span - 1.4) / span) * spot.side, z, spot.side)
	return Vector3(edge * spot.side, z, 0)


func _bodies_walk(spot: Spot, t: float) -> Array[Body]:
	var found: Array[Body] = []
	var size: float = spot.wish.size
	var reach := WALKERS.get(spot.wish.model, Vector2(1.0, 0.6)) as Vector2 * size
	for i: int in spot.wish.herd:
		var at := _walk_at(spot, i, t)
		if spot.wish.has("hop") and _hop(spot, i, t) > 1.5:
			continue
		found.append(Body.new(Vector2(at.x, at.y), reach))
	return found


## Halbe Länge (quer zur Straße, Laufrichtung) und halbe Breite
const WALKERS: Dictionary[String, Vector2] = {kuh = Vector2(1.3, 0.45), krabbe = Vector2(0.75, 0.4), hai = Vector2(2.3, 0.9), schaf = Vector2(0.8, 0.45), kamel = Vector2(1.3, 0.5), lore = Vector2(1.15, 0.7),
	eisbaer = Vector2(1.25, 0.55), schlitten = Vector2(3.2, 0.8), feuerwirbel = Vector2(1.1, 1.1), frosch = Vector2(0.85, 0.85), triceratops = Vector2(1.8, 0.95), gespenst = Vector2(0.6, 0.8),
	kreisel = Vector2(0.9, 0.9), aufziehroboter = Vector2(0.45, 0.65), mondrover = Vector2(1.2, 1.0)}


func _hop(spot: Spot, i: int, t: float) -> float:
	return pow(absf(sin(t * 2.3 + i * 1.1)), 0.7) * spot.wish.get("hop", 0.0)


func _show_walk(spot: Spot, t: float) -> void:
	for i in spot.nodes.size():
		var at := _walk_at(spot, i, t)
		var soon := _walk_at(spot, i, t + 0.25)
		var node := spot.nodes[i]
		var pace: float = spot.wish.speed
		var y: float = spot.wish.get("lift", 0.0) + _hop(spot, i, t)
		if node.get_child_count() == 2 and node.get_child(0) is not MeshInstance3D:
			node.get_child(0).visible = at.z == 0.0
			node.get_child(1).visible = at.z != 0.0
		var way := at.z if at.z != 0.0 else soon.z
		if way == 0.0:
			way = -signf(at.x)
		var goal := -PI / 2.0 * way
		if spot.wish.get("sideways", false):
			goal = 0.0
		var yaw := goal
		if spot.wish.has("whirl"):
			yaw = t * spot.wish.whirl
		elif node.has_meta("yaw"):
			yaw = lerp_angle(node.get_meta("yaw"), goal, 0.08)
		node.set_meta("yaw", yaw)
		var stride := sin(t * pace * 2.4 + i * 2.0)
		var lean := Vector3.ZERO
		if spot.wish.get("swim", false):
			y += 0.25 * sin(t * 1.7 + i)
			lean.y = 0.18 * sin(t * 3.0 + i)
		elif not spot.wish.get("rails", false) and not spot.wish.has("hop") and not spot.wish.has("whirl") and at.z != 0.0:
			y += absf(stride) * 0.09
			lean = Vector3(0.03 * cos(t * pace * 4.8), 0.05 * stride, 0.06 * stride)
		node.transform = Transform3D((Basis(Vector3.UP, yaw) * Basis.from_euler(lean)).scaled(Vector3.ONE * spot.wish.size), Vector3(at.x, y, -at.y))


func _angle(spot: Spot, t: float) -> float:
	return asin(minf(track.road / ARM, 0.85)) * sin(t * 1.55)


func _bodies_swing(spot: Spot, t: float) -> Array[Body]:
	var a := _angle(spot, t)
	var low := PIVOT - cos(a) * ARM
	if low > 1.9:
		return []
	return [Body.new(Vector2(sin(a) * (ARM - 0.7), 0), Vector2(1.5 if spot.wish.model != "axt" else 1.7, 2.4 if spot.wish.model == "container" else (1.0 if spot.wish.model != "axt" else 0.5)))]


func _show_swing(spot: Spot, t: float) -> void:
	var a := _angle(spot, t)
	spot.nodes[0].transform = Transform3D(Basis(Vector3.BACK, a).scaled(Vector3.ONE * ARM / 7.0), Vector3(0, PIVOT, 0))
	var beat := floori((t * 1.55) / PI)
	_sound(spot, beat, "throw", -14.0)


const STOMP := 3.6


## Höhe des Stampfers i: warten, fallen, liegen, steigen.
func _stomp_y(i: int, t: float) -> float:
	var u := fposmod(t + i * STOMP / 2.0, STOMP)
	if u < 1.7:
		return 4.4 + 0.04 * sin(u * 60.0) * smoothstep(0.9, 1.7, u)
	if u < 1.9:
		return 4.4 * (1.0 - pow((u - 1.7) / 0.2, 2.0))
	if u < 2.5:
		return 0.0
	return 4.4 * smoothstep(2.5, STOMP, u)


func _bodies_stomp(spot: Spot, t: float) -> Array[Body]:
	var found: Array[Body] = []
	for i in 2:
		if _stomp_y(i, t) < 1.7:
			found.append(Body.new(Vector2((i * 2 - 1) * track.road * 0.52, 0), Vector2(1.65, 1.15)))
	return found


func _show_stomp(spot: Spot, t: float) -> void:
	for i in 2:
		var x := (i * 2 - 1) * track.road * 0.52
		spot.nodes[i].transform = Transform3D(Basis.from_scale(Vector3(1.05, 1, 1.05)), Vector3(x, _stomp_y(i, t), 0))
		var u := fposmod(t + i * STOMP / 2.0, STOMP)
		var ring := spot.nodes[2 + i]
		ring.visible = u > 0.6 and u < 1.9
		ring.transform = Transform3D(Basis(Vector3.UP, t * 2.0).scaled(Vector3.ONE * (1.9 + 0.12 * sin(t * 14.0))), Vector3(x, 0, 0))
		if u > 1.9 and u < 2.2:
			var beat := floori((t + i * STOMP / 2.0) / STOMP) * 2 + i
			if spot.last != beat:
				spot.last = beat
				_puff(spot, Vector3(x, 0.1, 0), 12, Color(0.8, 0.76, 0.7))
				_sound(spot, beat, "stampf", -5.0)


const ERUPT := 4.8


## 0 aus, bis 1 voll. Davor brodelt es kurz als Warnung (negativ).
func _power(i: int, t: float) -> float:
	var u := fposmod(t - i * ERUPT / 3.0, ERUPT)
	if u < 1.0:
		return -u
	if u < 2.7:
		return smoothstep(1.0, 1.15, u) * (1.0 - smoothstep(2.35, 2.7, u))
	return 0.0


func _bodies_vent(spot: Spot, t: float) -> Array[Body]:
	var found: Array[Body] = []
	for i in 3:
		if _power(i, t) > 0.25:
			var at := _vent_at(i)
			found.append(Body.new(Vector2(at.x, -at.z), Vector2(1.0, 1.0)))
	return found


func _show_vent(spot: Spot, t: float) -> void:
	for i in 3:
		var power := _power(i, t)
		var node := spot.nodes[i]
		node.visible = power != 0.0
		var high := power if power > 0.0 else 0.06 - power * 0.1 + 0.03 * sin(t * 30.0)
		var wide := 0.85 + 0.12 * sin(t * 17.0 + i)
		node.transform = Transform3D(Basis(Vector3.UP, t * 1.5).scaled(Vector3(wide, maxf(high, 0.01), wide)), _vent_at(i) + Vector3.UP * 0.1)
		if power > 0.0:
			_sound(spot, floori((t - i * ERUPT / 3.0) / ERUPT) * 3 + i, "zisch", -8.0)


func _bodies_rise(spot: Spot, t: float) -> Array[Body]:
	var found: Array[Body] = []
	for i in 3:
		if _spikes(i, t) > 0.35:
			var at := _vent_at(i) * Vector3(1, 1, 0.4)
			found.append(Body.new(Vector2(at.x, -at.z), Vector2(1.25, 0.9)))
	return found


## Zwei von dreien stehen, eine Bahn ist frei. Vor dem Aufstoßen zittern sie.
func _spikes(i: int, t: float) -> float:
	var u := fposmod(t, 3.4)
	var free := posmod(floori(t / 3.4) * 2 + floori(t / 10.2), 3)
	if i == free:
		return 0.0
	if u < 0.9:
		return 0.1 + 0.03 * sin(t * 50.0)
	return smoothstep(0.9, 1.05, u) * (1.0 - smoothstep(2.7, 3.2, u))


func _show_rise(spot: Spot, t: float) -> void:
	var pops: bool = spot.wish.has("base")
	for i in 3:
		var out := _spikes(i, t)
		var node := spot.nodes[i]
		node.visible = out > 0.01
		var y := (out - 1.0) * 2.9
		if pops:
			y = (out - 1.0) * 2.3 + 1.1 * sin(clampf((fposmod(t, 3.4) - 0.9) / 0.6, 0.0, 1.0) * PI)
		node.transform = Transform3D(Basis(Vector3.UP, 0.0 if pops else i * 1.3), _vent_at(i) * Vector3(1, 1, 0.4) + Vector3(0, y, 0))
		if out > 0.5:
			_sound(spot, floori(t / 3.4), "kling", -8.0)


const DROP := 2.6


func _drop_x(spot: Spot, number: int) -> float:
	var lane := posmod(number * 2 + posmod(number, 4) / 2 + int(spot.offset), 3) - 1
	return lane * track.road * 0.62


func _bodies_drop(spot: Spot, t: float) -> Array[Body]:
	var u := fposmod(t, DROP)
	if u < 1.35 or u > 2.2:
		return []
	return [Body.new(Vector2(_drop_x(spot, floori(t / DROP)), 0), Vector2.ONE * 1.25 * spot.wish.size)]


func _show_drop(spot: Spot, t: float) -> void:
	var u := fposmod(t, DROP)
	var number := floori(t / DROP)
	var x := _drop_x(spot, number)
	var size: float = spot.wish.size
	var fall := clampf((u - 0.8) / 0.65, 0.0, 1.0)
	var node := spot.nodes[0]
	node.visible = u > 0.25 and u < 2.2
	var y := lerpf(17.0, 0.7 * size, fall * fall)
	var turn := Basis(Vector3.UP, number * 1.3)
	if spot.wish.model == "buch_riese":
		turn = turn * Basis(Vector3.RIGHT, (1.0 - fall) * 2.4)
	node.transform = Transform3D(turn.scaled(Vector3.ONE * size * smoothstep(0.25, 0.5, u)), Vector3(x, y, 0))
	var ring := spot.nodes[1]
	ring.visible = u < 1.45
	ring.transform = Transform3D(Basis(Vector3.UP, t * 2.5).scaled(Vector3.ONE * lerpf(2.6, 1.35, minf(u / 1.45, 1.0)) * size), Vector3(x, 0, 0))
	if u >= 1.45 and spot.last != number:
		spot.last = number
		_puff(spot, Vector3(x, 0.2, 0), 14, Color(spot.wish.tone))
		_sound(spot, number, "stampf", -7.0)


func _fire(i: int, t: float) -> float:
	var u := fposmod(t + i * 2.1, 4.2)
	return smoothstep(0.9, 1.15, u) * (1.0 - smoothstep(2.3, 2.6, u)) if u > 0.9 else 0.06 * u


func _bodies_jet(spot: Spot, t: float) -> Array[Body]:
	var found: Array[Body] = []
	for i in 2:
		var power := _fire(i, t)
		if power > 0.4:
			var side := i * 2.0 - 1.0
			var long := spot.half * 1.12 * power
			found.append(Body.new(Vector2(side * (spot.half - long / 2.0), side * -4.5), Vector2(long / 2.0, 0.9)))
	return found


func _show_jet(spot: Spot, t: float) -> void:
	for i in 2:
		var side := i * 2.0 - 1.0
		var power := _fire(i, t)
		var node := spot.nodes[i]
		node.visible = power > 0.01
		var thick := 0.35 + 0.65 * power
		node.transform = Transform3D(Basis(Vector3.UP, PI if side > 0.0 else 0.0).scaled(Vector3(maxf((spot.half * 1.12 + 1.5) * power, 0.01), thick, thick)), Vector3(side * (spot.half + 1.5), 1.15, side * 4.5))
		if power > 0.4:
			_sound(spot, floori((t + i * 2.1) / 4.2) * 2 + i, "zisch", -6.0)


const BEAM := 2.4


func _bodies_laser(spot: Spot, t: float) -> Array[Body]:
	var side := 1.0 if floori(t / BEAM) % 2 == 0 else -1.0
	var found: Array[Body] = [Body.new(Vector2.ZERO, Vector2(0.4, 0.4))]
	if fposmod(t, BEAM) > 0.75:
		found.append(Body.new(Vector2(side * spot.half * 0.5, 0), Vector2(spot.half * 0.5 - 0.5, 0.25)))
	return found


func _show_laser(spot: Spot, t: float) -> void:
	var u := fposmod(t, BEAM)
	for i in 2:
		var side := 1.0 - i * 2.0
		var on := floori(t / BEAM) % 2 == i
		var node := spot.nodes[i]
		node.visible = on and (u > 0.75 or fposmod(u, 0.16) < 0.07)
		var thick := 1.0 if u > 0.75 else 0.35
		node.transform = Transform3D(Basis(Vector3.UP, 0.0 if side > 0.0 else PI).scaled(Vector3(spot.half - 0.5, 1, thick)), Vector3(side * 0.2, 0, 0))
	_sound(spot, floori((t - 0.75) / BEAM), "laser", -12.0)


func _spin_reach() -> float:
	return minf(track.road / 6.0, 1.15)


func _bodies_spin(spot: Spot, t: float) -> Array[Body]:
	var found: Array[Body] = [Body.new(Vector2.ZERO, Vector2.ONE * 0.9)]
	for i in 3:
		var a := t * 0.95 * spot.side + TAU * i / 3.0
		found.append(Body.new(Vector2(cos(a), sin(a)) * 4.6 * _spin_reach(), Vector2.ONE * 0.85))
	return found


func _show_spin(spot: Spot, t: float) -> void:
	for i in 4:
		var a := t * 0.95 * spot.side + TAU * (i - 1) / 3.0
		var reach := _spin_reach()
		spot.nodes[i].transform = Transform3D(Basis(Vector3.UP, a).scaled(Vector3(reach, 1, 1) if i > 0 else Vector3.ONE), Vector3(0, 0.05 + 0.12 * sin(t * 2.0 + i) if i > 0 else 0.0, 0))


## Stärke des Seitenwinds: Böen mit Pausen, die Richtung wechselt.
func gust(spot: Spot, t: float) -> float:
	var u := fposmod(t + spot.shift, 5.2)
	var way := spot.side * (1.0 if floori((t + spot.shift) / 5.2) % 2 == 0 else -1.0)
	return way * smoothstep(0.8, 1.6, u) * (1.0 - smoothstep(3.6, 4.4, u))


func _bodies_gust(_spot: Spot, _t: float) -> Array[Body]:
	return []


func _show_gust(spot: Spot, t: float) -> void:
	var wind := gust(spot, t - spot.shift)
	for i in spot.nodes.size():
		var node := spot.nodes[i]
		var goal := wind * (1.0 + 0.08 * sin(t * 11.0 + i))
		var sack: Node3D = node.get_child(0)
		sack.rotation.y = lerp_angle(sack.rotation.y, 0.0 if goal >= 0.0 else PI, 0.06)
		for part in node.get_children():
			part.rotation.y = sack.rotation.y
			part.scale = Vector3(0.45 + 0.65 * absf(goal), 1, 1)
	if absf(wind) > 0.3 and _dust_wait <= 0.0:
		_dust_wait = 0.03
		var frame := track.frame_at(spot.offset + randf_range(-24.0, 24.0))
		var from := frame * Vector3(-signf(wind) * (track.wall + 3.0), randf_range(0.3, 4.5), 0)
		_dust.emit(from, frame.basis.x * wind * 17.0, 1.0, 1.5, Color.WHITE, 0.0)
	if absf(wind) > 0.3:
		_sound(spot, floori(t / 5.2), "wind", -7.0)


func _pull_x(spot: Spot, t: float) -> float:
	return sin(t * 0.55) * track.road * 0.62


func _bodies_pull(spot: Spot, t: float) -> Array[Body]:
	return [Body.new(Vector2(_pull_x(spot, t), 0), Vector2.ONE * 0.95)]


func _show_pull(spot: Spot, t: float) -> void:
	var node := spot.nodes[0]
	node.transform = Transform3D((Basis(Vector3.RIGHT, 0.35) * Basis(Vector3.UP, t * 1.4)).scaled(Vector3.ONE * spot.wish.size), Vector3(_pull_x(spot, t), 1.1 + 0.15 * sin(t * 1.3), 0))


# --- Effekte ---

func _near_ear(spot: Spot) -> float:
	return spot.frame.origin.distance_to(race.kart.global_position)


func _sound(spot: Spot, beat: int, kind: String, volume: float) -> void:
	if spot.sounded == beat:
		return
	var first := spot.sounded == -1
	spot.sounded = beat
	var gap := _near_ear(spot)
	if gap < 45.0 and not first and race.started:
		Sounds.play(self, kind, volume - gap * 0.45)


func _puff(spot: Spot, at: Vector3, amount: int, color: Color) -> void:
	if _near_ear(spot) > 90.0:
		return
	var kind: String = spot.wish.get("bits", "wolke")
	_bits.multimesh.mesh = ItemModels.part("bit_" + kind)
	var where := spot.root.global_transform * at
	_bits.floor_y = where.y
	_bits.burst(where, amount, 4.5, 4.0, 1.3, 0.9, [color, color.lightened(0.25)], 0.8)


func _trail(spot: Spot, at: Vector3, color: Color) -> void:
	if _dust_wait > 0.0 or _near_ear(spot) > 60.0:
		return
	_dust_wait = 0.09
	_bits.emit(spot.root.global_transform * at, Vector3(randf_range(-0.6, 0.6), 1.3, randf_range(-0.6, 0.6)), 1.1, 0.7, color)


# --- Ablauf ---

func _process(delta: float) -> void:
	_clock += delta
	_dust_wait -= delta
	var t := clock()
	var eye := get_viewport().get_camera_3d()
	for spot in spots:
		var seen := eye == null or eye.global_position.distance_to(spot.frame.origin) < SIGHT
		spot.root.visible = seen
		if seen:
			call("_show_" + spot.wish.kind, spot, t + spot.shift)
	for racer in race.racers:
		if not racer is RemoteRacer:
			_touch(racer, t)


func _touch(racer: Racer, t: float) -> void:
	racer.wind = 0.0
	if racer.mode != Ride.CAR or racer.cut or racer.fall_left > 0.0 or racer.finish_place > 0 or not race.can_drive(racer):
		return
	for spot in spots:
		var ahead := wrapf(spot.offset - racer.distance, -track.length / 2.0, track.length / 2.0)
		if spot.wish.kind == "gust":
			if absf(ahead) < 27.0:
				racer.wind += gust(spot, t) * WIND * smoothstep(27.0, 20.0, absf(ahead))
			continue
		if absf(ahead) > 14.0:
			continue
		if spot.wish.kind == "pull":
			var to := _pull_x(spot, t + spot.shift) - racer.lateral
			racer.wind += clampf(to, -1.0, 1.0) * 5.0 * smoothstep(14.0, 4.0, absf(ahead)) * smoothstep(9.0, 3.0, absf(to))
		for body in bodies(spot, t):
			if absf(body.at.x - racer.lateral) < body.half.x + KART.x and absf(ahead + body.at.y) < body.half.y + KART.y and racer.height < body.top:
				if racer.take_hit(Racer.HAZARD) and racer == race.kart:
					race.say("AUTSCH!", 1.0)
					Sounds.play(self, "hit")
				break


## Für Computergegner: Bahn, die beim Eintreffen frei ist. lane bleibt, wenn nichts im Weg steht.
func free_lane(racer: Racer, lane: float, limit: float, skill: float) -> float:
	for i in spots.size():
		var spot := spots[i]
		var ahead := fposmod(spot.offset - racer.distance, track.length)
		if ahead > 34.0 or fposmod(racer.id * 0.618 + i * 0.37 + racer.lap() * 0.29, 1.0) > skill:
			continue
		var t := clock() + ahead / maxf(racer.speed, 8.0)
		if spot.wish.kind == "gust":
			lane -= gust(spot, t) * 1.5
			continue
		var blocked: Array[Vector2] = []
		for body in bodies(spot, t):
			blocked.append(Vector2(body.at.x, body.half.x + KART.x + 0.45))
		var best := INF
		var found := lane
		for k in 13:
			var way := lerpf(-limit, limit, k / 12.0)
			var cost := absf(way - lane) * 0.3 + absf(way - racer.lateral) * 0.4
			for b in blocked:
				cost += maxf(0.0, b.y - absf(way - b.x)) * 20.0
			if cost < best:
				best = cost
				found = way
		if blocked.any(func(b: Vector2) -> bool: return absf(lane - b.x) < b.y):
			lane = found
	return lane
