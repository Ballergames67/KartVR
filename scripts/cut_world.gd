class_name CutWorld
extends Node3D
## Baut die Abkürzungen: schmale Wege, die kaum auffallen. Farbe und Oberfläche nehmen sie von der Umgebung an.

var track: Track
var scenery: Scenery
var _noise := FastNoiseLite.new()


func build(p_track: Track, p_scenery: Scenery) -> void:
	track = p_track
	scenery = p_scenery
	_noise.frequency = 0.3
	for cut in track.cuts:
		_path(cut)
		_hide(cut)
		for s in range(0, int(cut.length), 4):
			var p := cut.frame_at(s).origin
			scenery.reserve(Vector3(p.x, 0, p.z), cut.half_at(s) + 1.0)


func _path(cut: Cut) -> void:
	var theme: Dictionary = Tunnels.THEMES[track.spec.get("tunnel", "stollen")]
	var mud := cut.kind == Cut.MUD
	var ground: Color = track.spec.ground[0] if track.spec.has("ground") else (track.spec.colors[5] as Color)
	var base: Color = ground.darkened(0.42) if mud else ground.lerp(theme.walls[0], 0.55)
	var skin: int = 11 if mud else theme.skin
	var thick := 0.5
	var spans := [Vector2(-1.2, cut.length + 1.2)]
	if cut.kind == Cut.LEAP:
		spans = [Vector2(-1.2, cut.gap_from()), Vector2(cut.gap_from() + Cut.GAP, cut.length + 1.2)]
	for span: Vector2 in spans:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var count := maxi(2, roundi((span.y - span.x) / 1.4))
		var half := 1.0
		var profile := [Vector2(half, -thick * 3.0), Vector2(half, -0.12), Vector2(half - 0.06, 0.0), Vector2(half * 0.4, 0.03), Vector2(-half * 0.4, 0.03), Vector2(-half + 0.06, 0.0), Vector2(-half, -0.12), Vector2(-half, -thick * 3.0)]
		for i in count + 1:
			var s := lerpf(span.x, span.y, float(i) / count)
			var frame := cut.frame_at(s)
			# Über die Enden hinaus gerade weiter, damit der Weg an die Fahrbahn anschließt.
			frame.origin += -frame.basis.z * (minf(s, 0.0) + maxf(s - cut.length, 0.0))
			frame.origin.y += cut.leap_height(s) * (1.0 if s < cut.gap_from() else 0.0) if cut.kind == Cut.LEAP else 0.0
			var wide := cut.half_at(clampf(s, 0.0, cut.length)) + (0.5 if mud else 0.0)
			var ragged := _noise.get_noise_1d(s * 4.0) * 0.3
			for k in profile.size():
				var p: Vector2 = profile[k]
				p.x *= wide
				if absf(p.x) > wide * 0.5:
					p.x += ragged * signf(p.x) * 0.5 + absf(_noise.get_noise_2d(s * 6.0, k)) * 0.25 * signf(p.x)
				var at := frame * Vector3(p.x, p.y - (0.06 if s < 0.4 or s > cut.length - 0.4 else 0.0), 0)
				tool.set_color(base.lightened(clampf(_noise.get_noise_3dv(at * 1.4) * 0.35, 0.0, 0.3)).darkened(0.25 if k in [0, 7] else 0.0))
				tool.set_uv(Vector2(skin + 1.0, 0.0))
				tool.add_vertex(at)
		var row := profile.size()
		for i in count:
			for k in row - 1:
				var a := i * row + k
				for v: int in [a, a + 1, a + row, a + 1, a + row + 1, a + row]:
					tool.add_index(v)
		tool.generate_normals()
		var node := Toon.instance(tool.commit(), self)
		node.material_override = Toon.paint()
		node.visibility_range_end = 260.0
	if mud or track.spec.get("space", false):
		return
	# Schlichte Stützen
	var posts := []
	var s := 8.0
	while s < cut.length - 6.0:
		if not cut.in_gap(s - 1.5) and not cut.in_gap(s + 1.5):
			var p := cut.frame_at(s).origin
			var low := scenery.ground_height(p.x, p.z)
			if p.y - low > 1.5:
				posts.append(StuntWorld._rod(Vector3(p.x, low - 0.5, p.z), p + Vector3.DOWN * 0.5, 0.32, base.darkened(0.3)))
		s += 11.0
	if not posts.is_empty():
		Toon.instance(Toon.combine(posts), self).visibility_range_end = 200.0


## Zwei gewöhnliche Dinge aus der Umgebung verdecken die Öffnung halb.
func _hide(cut: Cut) -> void:
	var best := ""
	var size := 1.0
	for wish: Array in track.spec.scatter:
		var kind: String = wish[0]
		if not Props.packs_have(kind) or Props.floats(kind):
			continue
		var tall: float = Props.mesh(kind).get_aabb().size.y * wish[5]
		var wide: float = Props.reach(kind) * wish[5]
		if tall > 0.8 and tall < 4.5 and wide < 2.4:
			best = kind
			size = wish[5]
			break
	if best == "":
		return
	var room := Props.reach(best) * size
	for side: float in [-1.0, 1.0]:
		var spot := cut.frame_at(4.5) * Vector3(side * (cut.half_at(4.5) + room + 0.5), 0, 0)
		if absf(track.locate_near(spot, cut.from).lateral) < track.wall + room + 0.3:
			continue
		if not track.spec.get("space", false):
			spot.y = maxf(scenery.ground_height(spot.x, spot.z), track.spec.get("liquid_level", -1000.0))
			if spot.y < cut.points[0].y - 2.0:
				continue
		Toon.instance(Props.mesh(best), self, Toon.at(spot.x, spot.y, spot.z, Vector3(0, side * 1.3, 0), Vector3.ONE * size))
