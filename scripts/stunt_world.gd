class_name StuntWorld
extends Node3D
## Alles rund um Loopings, Wendeln, Trichter und Steilkurven: Träger, Stützen, Lichter und das Herzstück in der Mitte.

## Herzstück in der Mitte von Wendel und Trichter: Modell und gewünschte Höhe (0 = nach der Breite)
const HEARTS: Dictionary[String, Array] = {
	hochhausdaecher = ["turm_glas", 34.0], goldmine = ["foerderturm", 26.0], drachenhort = ["burgruine", 0.0], adlerhorst = ["felsnadel", 34.0],
	wolkenkloster = ["pagode", 30.0], pilzwald = ["riesenpilz_rot", 34.0], geisterschloss = ["spukschloss", 30.0], bibliothek = ["buchstapel", 26.0],
	galaxie = ["schwarzes_loch", 0.0], saturnringe = ["planet_ringe", 0.0], bonbontal = ["schokobrunnen", 13.0], fruehstueck = ["kaffeetasse", 9.0],
	vulkanschlund = ["vulkankegel", 13.0], korallenriff = ["riesenmuschel", 8.0],
}

var track: Track
var scenery: Scenery
var _main := Color.WHITE
var _light := Color.WHITE


func build(p_track: Track, p_scenery: Scenery) -> void:
	track = p_track
	scenery = p_scenery
	var colors: Array = track.spec.colors
	_main = colors[3]
	_light = (colors[4] as Color).lightened(0.2)
	for stunt in track.stunts:
		match stunt.kind:
			Stunt.LOOP:
				_loop(stunt)
			Stunt.HELIX, Stunt.FUNNEL:
				_heart(stunt)
				_girder(stunt)
			Stunt.BANK:
				_wall(stunt)


## Kastenträger unter der Fahrbahn und Lichterketten an den Kanten.
func _girder(stunt: Stunt) -> void:
	var steel := _main.lerp(Color("#59616c"), 0.45)
	# Der Träger läuft weiter, solange die Fahrbahn in der Luft ist, sonst endet er mitten über den Köpfen.
	var from := stunt.from
	var to := stunt.to
	while stunt.from - from < 90.0 and _in_the_air(from - 5.0):
		from -= 5.0
	while to - stunt.to < 90.0 and _in_the_air(to + 5.0):
		to += 5.0
	track.extrude([Vector2(1.5, -1.25), Vector2(1.1, -2.7), Vector2(-1.1, -2.7), Vector2(-1.5, -1.25)], Toon.paint(), from, to, steel, 12)
	var cap := Toon.combine([[Toon.box(Vector3(2.9, 1.5, 0.3)), Toon.at(0, -1.98, 0), steel, 12]])
	for end: float in [from, to]:
		Toon.instance(cap, self, track.frame_at(end)).visibility_range_end = 260.0
	var beams: Array[Transform3D] = []
	var lamps: Array[Transform3D] = []
	var count := int((to - from) / 5.0)
	for i in count + 1:
		var at := lerpf(from, to - 0.01, float(i) / count)
		var frame := track.frame_at(at)
		var half := track.wall_at(at) + 0.9
		beams.append((frame * Toon.at(0, -1.55, 0)).scaled_local(Vector3(half, 1, 1)))
		for side: float in [-1.0, 1.0]:
			lamps.append(frame * Toon.at(side * half, -0.7, 0))
	var beam := Toon.combine([[Toon.box(Vector3(2.0, 0.5, 0.5)), Toon.at(0, 0, 0), steel.darkened(0.15), 12]])
	Toon.scatter(self, beam, null, beams, [], 120.0, 110.0, 260.0)
	var lamp := Toon.combine([[Toon.ball(0.26), Toon.at(0, 0, 0), Toon.lit(_light)]])
	Toon.scatter(self, lamp, null, lamps, [], 120.0, 110.0, 320.0)


func _loop(stunt: Stunt) -> void:
	_girder(stunt)
	var steel := _main.lerp(Color("#59616c"), 0.45)
	var parts := []
	# Fachwerkstützen: vom Boden zu den Seiten und zum Scheitel.
	for part: Array in [[0.25, 1.0, 3.0], [0.75, 1.0, -3.0], [0.5, 0.0, 9.0], [0.5, 0.0, -9.0]]:
		var frame := stunt.loop_frame(lerpf(stunt.from, stunt.to, part[0]))
		for side: float in [-1.0, 1.0]:
			var top := frame * Vector3(side * (Track.LOOP_HALF + 0.9), -1.8, 0)
			var foot: Vector3 = top + stunt.right * side * (2.0 + 0.14 * (top.y - stunt.foot.y)) + stunt.ahead * part[2]
			foot.y = _floor(foot)
			# Nicht auf die Fahrbahn stellen
			var near := track.locate_near(foot, stunt.from - 12.0 if part[2] < 0.0 else stunt.to + 12.0, 60)
			if absf(near.lateral) < track.wall_at(near.offset) + 1.6:
				foot += near.frame.basis.x * ((track.wall_at(near.offset) + 2.4) * side - near.lateral)
				foot.y = _floor(foot)
			parts.append(_rod(foot, top, 0.42, steel))
			parts.append([Toon.box(Vector3(2.2, 1.0, 2.2)), Transform3D(Basis.IDENTITY, foot), Color("#8a8d92"), 5])
			if part[1] > 0.0:
				var mid: Vector3 = foot.lerp(top, 0.55)
				var high := stunt.loop_frame(lerpf(stunt.from, stunt.to, 0.36 if part[0] < 0.5 else 0.64)) * Vector3(side * (Track.LOOP_HALF + 0.9), -1.8, 0)
				parts.append(_rod(mid, high, 0.3, steel))
	if not track.spec.get("space", false):
		Toon.instance(Toon.combine(parts), self)
	for k in 4:
		scenery.reserve(stunt.foot + stunt.ahead * (k - 1.5) * 9.0, 17.0)


func _in_the_air(at: float) -> bool:
	var frame := track.frame_at(at)
	return track.ride_at(at) == null and not track.in_gap(at) and track.stunts.all(func(s: Stunt) -> bool: return at < s.from or at > s.to) and frame.origin.y - _floor(frame.origin) > 5.0


func _floor(at: Vector3) -> float:
	return scenery.ground_height(at.x, at.z) if not track.spec.get("space", false) else track.points[0].y - 14.0


static func _rod(a: Vector3, b: Vector3, thick: float, color: Color) -> Array:
	var up := (b - a).normalized()
	var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD).normalized()
	return [Toon.tube(thick, thick, a.distance_to(b)), Transform3D(Basis(side, up, side.cross(up)), (a + b) / 2.0), color, 0]


func _heart(stunt: Stunt) -> void:
	if not HEARTS.has(track.spec.id):
		return
	var wish: Array = HEARTS[track.spec.id]
	var mesh := Props.mesh(wish[0])
	var size := mesh.get_aabb().size
	var room: float = (stunt.extras.get("inner", 16.0) if stunt.kind == Stunt.FUNNEL else stunt.extras.get("radius", 25.0)) - track.wall - 2.5
	if stunt.kind == Stunt.FUNNEL:
		room = 16.0 - 7.6 - 1.5
	var scale_ := room * 2.0 / maxf(size.x, size.z)
	if wish[1] > 0.0:
		scale_ = minf(scale_, wish[1] / size.y)
	var low := minf(stunt.middle.y, stunt.middle.y + stunt.rise) - 1.0
	if track.spec.get("space", false):
		low = stunt.middle.y + stunt.rise / 2.0 - mesh.get_aabb().get_center().y * scale_
	else:
		low = maxf(low, scenery.ground_height(stunt.middle.x, stunt.middle.z) - 0.4)
	var node := Toon.instance(mesh, self, Toon.at(stunt.middle.x, low, stunt.middle.z, Vector3.ZERO, Vector3.ONE * scale_))
	node.visibility_range_end = 420.0
	scenery.reserve(Vector3(stunt.middle.x, 0, stunt.middle.z), room + 2.0)


## Stützmauer unter der hohen Seite einer Steilkurve.
func _wall(stunt: Stunt) -> void:
	var way: float = stunt.extras.get("way", 1.0)
	var w := track.wall + 0.5
	var stone := (track.spec.get("rock", Color(0.5, 0.47, 0.44)) as Color).lerp(_main, 0.15)
	var profile := [Vector2(w, -0.6), Vector2(w + 0.7, -1.0), Vector2(w + 0.9, -12.0)] if way > 0.0 else [Vector2(-w - 0.9, -12.0), Vector2(-w - 0.7, -1.0), Vector2(-w, -0.6)]
	track.extrude(profile, Toon.paint(), stunt.from, stunt.to, stone)
