class_name Tunnels
extends Node3D
## Baut die Tunnel einer Strecke. Jede Bauart hat eine eigene Form, eigene Wände, Portale und Rippen
## (Modelle tor_* und rippe_* aus tools/tunnel_modelle.gd). Über Tunneln im Gelände wölbt sich ein Berg.

## shape: Querschnitt, siehe outline. walls: zwei Farben, glow: Farbe leuchtender Adern oder null.
## skin: Oberfläche aus look.gdshaderinc. rough: Tiefe der Unebenheiten in Metern. gap: Abstand der Rippen.
## cover: berg = Gelände wölbt sich darüber, huelle = eigenes Bauwerk, glas = durchsichtig, offen = nur Rippen.
const THEMES: Dictionary[String, Dictionary] = {
	baum = {shape = "rund", walls = [Color("#6d4a2e"), Color("#8f6b42")], skin = 2, rough = 0.7, gap = 11.0, cover = "huelle", bark = Color("#4e3826"), out = 2},
	hecke = {shape = "bogen", walls = [Color("#3f7a34"), Color("#69a544")], skin = 3, rough = 0.0, gap = 7.0, cover = "offen"},
	grotte = {shape = "bogen", walls = [Color("#6a6f6c"), Color("#94907f")], skin = 1, rough = 1.5, gap = 15.0, cover = "berg", glow = Color("#46e0d0")},
	wrack = {shape = "schiff", walls = [Color("#5b3d26"), Color("#7a5636")], skin = 2, rough = 0.12, gap = 6.5, cover = "huelle", bark = Color("#4a3524"), out = 2},
	zelt = {shape = "zelt", walls = [Color("#c8382e"), Color("#f2e6cc")], skin = 13, rough = 0.25, gap = 9.0, cover = "huelle", stripes = 3.0, out = 13},
	basar = {shape = "zelt", walls = [Color("#b0522c"), Color("#2f7f86")], skin = 13, rough = 0.35, gap = 9.0, cover = "huelle", stripes = 4.0, out = 13},
	tempel = {shape = "krag", walls = [Color("#a98a5c"), Color("#c6a873")], skin = 10, rough = 0.0, gap = 10.0, cover = "berg"},
	stollen = {shape = "bogen", walls = [Color("#6b5340"), Color("#8b7053")], skin = 1, rough = 1.1, gap = 7.5, cover = "berg", glow = Color("#d89a2e"), veins = 0.03, shine = 0.55},
	eis = {shape = "bogen", walls = [Color("#7fc2ea"), Color("#d6f1ff")], skin = 15, rough = 0.9, gap = 12.0, cover = "berg", gloss = 0.7},
	lava = {shape = "rund", walls = [Color("#2e2628"), Color("#4a3a38")], skin = 1, rough = 1.3, gap = 13.0, cover = "berg", glow = Color("#ff6a1c"), veins = 0.11},
	knochen = {shape = "gotik", walls = [Color("#cdbf9c"), Color("#e6dcc0")], skin = 5, rough = 0.0, gap = 5.0, cover = "offen"},
	rohr = {shape = "sechs", walls = [Color("#39404c"), Color("#565e6c")], skin = 12, rough = 0.0, gap = 8.0, cover = "huelle", bark = Color("#4a525f"), out = 12, gloss = 0.3},
	neon = {shape = "sechs", walls = [Color("#191528"), Color("#2a2144")], skin = 12, rough = 0.0, gap = 6.0, cover = "huelle", bark = Color("#241d38"), out = 12, gloss = 0.6},
	burg = {shape = "gotik", walls = [Color("#5d5a66"), Color("#7a7682")], skin = 10, rough = 0.0, gap = 9.0, cover = "berg"},
	kristall = {shape = "bogen", walls = [Color("#4a3a78"), Color("#7a5cc0")], skin = 15, rough = 1.4, gap = 9.0, cover = "berg", glow = Color("#c48cff"), veins = 0.05, gloss = 0.5},
	container = {shape = "kasten", walls = [Color("#a8442c"), Color("#2c6c94")], skin = 12, rough = 0.0, gap = 12.0, cover = "huelle", stripes = 12.0, waves = 0.16, out = 12},
	zucker = {shape = "bogen", walls = [Color("#f7a8c8"), Color("#fff2f6")], skin = 0, rough = 0.0, gap = 9.0, cover = "huelle", stripes = 2.5, gloss = 0.8, out = 0},
	klotz = {shape = "stufen", walls = [Color("#d8b074"), Color("#c89858")], skin = 0, rough = 0.0, gap = 10.0, cover = "huelle", stripes = 5.0, out = 0, gloss = 0.6, paints = [Color("#d8392e"), Color("#2f77c8"), Color("#f0be2c"), Color("#3f9c4a")]},
	brot = {shape = "rund", walls = [Color("#f0d9a4"), Color("#e2bf7e")], skin = 4, rough = 0.5, gap = 12.0, cover = "huelle", bark = Color("#b9702c"), out = 4},
	buch = {shape = "kasten", walls = [Color("#6a3d24"), Color("#7d4b2c")], skin = 2, rough = 0.0, gap = 7.0, cover = "huelle", bark = Color("#5a3420"), out = 2},
	glas = {shape = "bogen", walls = [Color("#8fd8ff"), Color("#c8f0ff")], skin = 0, rough = 0.0, gap = 7.0, cover = "glas"},
}

## So breit sind die Modelle gebaut: halbe Breite des Querschnitts am Boden.
const WIDE := 11.0

var track: Track
var scenery: Scenery
var _noise := FastNoiseLite.new()


## Querschnitt für halbe Breite 11 m: t läuft von rechts unten (0) über den Scheitel (0.5) nach links unten (1).
static func outline(shape: String, t: float) -> Vector2:
	var a := PI * t
	match shape:
		"rund":
			var b := lerpf(-0.32, PI + 0.32, t)
			return Vector2(cos(b) * 11.6, 3.35 + sin(b) * 8.4)
		"gotik":
			# Zwei Kreisbögen, die sich in der Spitze treffen.
			var side := 1.0 if t <= 0.5 else -1.0
			var b := lerpf(0.0, acos(6.0 / 17.0), 1.0 - absf(t - 0.5) * 2.0)
			return Vector2(side * (cos(b) * 17.0 - 6.0), sin(b) * 17.0 * 0.74 - 0.3)
		"krag":
			return _corner([Vector2(11, -0.3), Vector2(10.6, 5.2), Vector2(8.6, 5.3), Vector2(8.4, 6.9), Vector2(6.2, 7.0), Vector2(6.0, 8.6), Vector2(3.8, 8.7), Vector2(3.6, 10.0), Vector2(0, 10.0)], t)
		"stufen":
			return _corner([Vector2(11, -0.3), Vector2(11, 4.6), Vector2(8.2, 4.6), Vector2(8.2, 7.4), Vector2(5.4, 7.4), Vector2(5.4, 9.8), Vector2(0, 9.8)], t)
		"kasten":
			return _corner([Vector2(11, -0.3), Vector2(11, 7.6), Vector2(10.4, 8.3), Vector2(0, 8.6)], t)
		"sechs":
			return _corner([Vector2(10.8, -0.3), Vector2(12.4, 3.4), Vector2(8.0, 8.8), Vector2(0, 8.8)], t)
		"zelt":
			return _corner([Vector2(11, -0.3), Vector2(11, 5.0), Vector2(7.0, 6.6), Vector2(3.0, 9.2), Vector2(0, 11.6)], t)
		"schiff":
			return _corner([Vector2(9.4, -0.3), Vector2(11.4, 2.6), Vector2(12.0, 5.2), Vector2(11.4, 8.2), Vector2(0, 8.7)], t)
	return Vector2(cos(a) * WIDE, sin(a) * 8.9 - 0.3)


## Punkt auf einem gespiegelten Eckenzug, gleichmäßig nach Länge.
static func _corner(half: Array, t: float) -> Vector2:
	var total := 0.0
	for i in half.size() - 1:
		total += half[i].distance_to(half[i + 1])
	var goal := (1.0 - absf(t - 0.5) * 2.0) * total
	var side := 1.0 if t <= 0.5 else -1.0
	for i in half.size() - 1:
		var part: float = half[i].distance_to(half[i + 1])
		if goal <= part or i == half.size() - 2:
			var p: Vector2 = half[i].lerp(half[i + 1], minf(goal / part, 1.0))
			return Vector2(p.x * side, p.y)
		goal -= part
	return Vector2.ZERO


## Richtung nach außen, senkrecht zum Querschnitt.
static func outward(shape: String, t: float) -> Vector2:
	var along := outline(shape, minf(t + 0.004, 1.0)) - outline(shape, maxf(t - 0.004, 0.0))
	return Vector2(along.y, -along.x).normalized()


static func theme_of(spec: Dictionary, index: int) -> String:
	var zone: Array = spec.tunnels[index]
	return zone[2] if zone.size() > 2 and zone[2] is String else spec.get("tunnel", "stollen")


func build(p_track: Track, p_scenery: Scenery) -> void:
	track = p_track
	scenery = p_scenery
	_noise.frequency = 0.16
	var list := track.zones("tunnels")
	for i in list.size():
		_tunnel(list[i], theme_of(track.spec, mini(i, track.spec.tunnels.size() - 1)))


func _tunnel(zone: Vector2, name_: String) -> void:
	var theme := THEMES[name_]
	var big := (track.wall + 1.0) / WIDE
	if theme.cover != "offen":
		_walls(zone, theme, big)
	if theme.cover == "berg":
		_hill(zone, theme, big)
	elif theme.cover == "huelle":
		_shell(zone, theme, big)
	var gates: Array[Transform3D] = [track.frame_at(zone.x).scaled_local(Vector3.ONE * big),
		(track.frame_at(zone.y) * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)).scaled_local(Vector3.ONE * big)]
	Toon.scatter(self, Props.mesh("tor_" + name_), Props.mesh("tor_" + name_, 0.4), gates, [], 40.0, 95.0, 480.0)
	var ribs: Array[Transform3D] = []
	var count := maxi(2, roundi((zone.y - zone.x) / theme.gap))
	for i in range(1, count):
		var frame := track.frame_at(lerpf(zone.x, zone.y, float(i) / count))
		# Jede zweite Rippe gespiegelt, damit sich nichts sichtbar wiederholt.
		ribs.append((frame * Transform3D(Basis(Vector3.UP, PI if i % 2 else 0.0), Vector3.ZERO)).scaled_local(Vector3.ONE * big))
	# Aufwendige Rippen werden schon früher durch die grobe Fassung ersetzt.
	var rib := Props.mesh("rippe_" + name_) as ArrayMesh
	Toon.scatter(self, rib, Props.mesh("rippe_" + name_, 0.4), ribs, [], 45.0, 60.0 * clampf(sqrt(24000.0 / rib.surface_get_array_index_len(0)), 0.35, 1.0), 300.0)


func _bump(p: Vector3) -> float:
	return _noise.get_noise_3dv(p) * 0.75 + _noise.get_noise_3dv(p * 2.7) * 0.45


## Netz aus Ringen an der Strecke entlang. shape(ring, t) liefert Ort in Metern (x, y), tint die Farbe.
func _rings(zone: Vector2, step: float, sides: int, place: Callable, tint: Callable, skin: int, material: Material, inwards: bool, sharp := false) -> void:
	var count := maxi(2, roundi((zone.y - zone.x) / step))
	var at: Array[PackedVector3Array] = []
	for i in count + 1:
		var along := lerpf(zone.x, zone.y, float(i) / count)
		var frame := track.frame_at(along)
		var ring := PackedVector3Array()
		for k in sides + 1:
			var p: Vector2 = place.call(along, float(k) / sides, frame)
			ring.append(frame * Vector3(p.x, p.y, 0))
		at.append(ring)
	# In Abschnitten, damit nur Sichtbares gezeichnet wird.
	var piece := 24
	for from in range(0, count, piece):
		var to := mini(from + piece, count)
		var verts := PackedVector3Array()
		var normals := PackedVector3Array()
		var colors := PackedColorArray()
		var uvs := PackedVector2Array()
		var indices := PackedInt32Array()
		# Streifen und Kanten sollen scharf bleiben: jedes Feld bekommt eigene Ecken.
		for i in range(from, to if sharp else from):
			for k in sides:
				var corners := [at[i][k], at[i + 1][k], at[i][k + 1], at[i + 1][k + 1]]
				var face: Vector3 = (corners[1] - corners[0]).cross(corners[2] - corners[0])
				if face.length_squared() < 0.000001:
					face = (corners[3] - corners[1]).cross(corners[3] - corners[2])
				face = face.normalized() * (-1.0 if inwards else 1.0)
				var c: Color = tint.call(lerpf(zone.x, zone.y, (i + 0.5) / count), (k + 0.5) / sides, corners[0])
				var first := verts.size()
				for corner: Vector3 in corners:
					verts.append(corner)
					normals.append(face)
					colors.append(c)
					uvs.append(Vector2(skin + 1.0, 0.0))
				for v: int in [0, 1, 2, 2, 1, 3] if inwards else [0, 2, 1, 2, 3, 1]:
					indices.append(first + v)
		for i in range(from, from if sharp else to + 1):
			for k in sides + 1:
				var n := (at[mini(i + 1, count)][k] - at[maxi(i - 1, 0)][k]).cross(at[i][mini(k + 1, sides)] - at[i][maxi(k - 1, 0)]).normalized()
				verts.append(at[i][k])
				normals.append(-n if inwards else n)
				var c: Color = tint.call(lerpf(zone.x, zone.y, float(i) / count), float(k) / sides, at[i][k])
				colors.append(c)
				uvs.append(Vector2(skin + 1.0, 0.0))
		var row := sides + 1
		for i in 0 if sharp else to - from:
			for k in sides:
				var a := i * row + k
				var face := (verts[a + 1] - verts[a]).cross(verts[a + row] - verts[a])
				var quad := [a, a + row, a + 1, a + 1, a + row, a + row + 1] if face.dot(normals[a]) > 0.0 else [a, a + 1, a + row, a + 1, a + row + 1, a + row]
				for v: int in quad:
					indices.append(v)
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_INDEX] = indices
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		Toon.instance(mesh, self).material_override = material


func _color(theme: Dictionary, along: float, t: float, p: Vector3) -> Color:
	var pair: Array = theme.get("paints", theme.walls)
	if theme.has("stripes"):
		return pair[posmod(floori(along / theme.stripes), pair.size())]
	return (pair[0] as Color).lerp(pair[1], clampf(0.5 + _noise.get_noise_3dv(p * 1.7) * 1.1, 0.0, 1.0)).darkened(0.12 * absf(t - 0.5) * 2.0)


func _walls(zone: Vector2, theme: Dictionary, big: float) -> void:
	var shape: String = theme.shape
	var rough: float = theme.rough
	var glass: bool = theme.cover == "glas"
	var gloss: float = 1.0 - theme.get("gloss", 0.0) * 0.5
	var gap := (zone.y - zone.x) / maxi(2, roundi((zone.y - zone.x) / theme.gap))
	var place := func(along: float, t: float, frame: Transform3D) -> Vector2:
		var p := outline(shape, t) * big
		var push := 0.0
		if rough > 0.0:
			# Nur nach außen, und an den Portalen glatt.
			push = rough * absf(_bump(frame * Vector3(p.x, p.y, 0))) * 1.6 * smoothstep(0.0, 4.0, minf(along - zone.x, zone.y - along))
			if theme.skin == 15: # An den Rippen liegt die Wand an, sonst schweben Kristalle und Eiszapfen in der Luft.
				push *= lerpf(0.0, 1.0, smoothstep(0.8, 3.4, absf(fposmod(along - zone.x + gap / 2.0, gap) - gap / 2.0)))
		if theme.has("waves"):
			push = theme.waves * (0.5 + 0.5 * signf(sin(along * 7.0)))
		return p + outward(shape, t) * push
	var tint := func(along: float, t: float, p: Vector3) -> Color:
		var c := _color(theme, along, t, p)
		if theme.has("glow"):
			# Adern: weich auslaufend, leuchtend oder nur glänzend
			var vein := 1.0 - smoothstep(0.0, theme.get("veins", 0.04), absf(_noise.get_noise_3dv(p * 0.8 + Vector3(40, 0, 0))))
			return Color(c.lerp(theme.glow, vein * 0.9), lerpf(gloss, theme.get("shine", 0.0), vein))
		return Color(c, gloss)
	var material: Material = Toon.paint()
	if glass:
		var pane := StandardMaterial3D.new()
		pane.albedo_color = Color(theme.walls[0], 0.16)
		pane.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pane.cull_mode = BaseMaterial3D.CULL_DISABLED
		pane.roughness = 0.05
		pane.metallic_specular = 0.9
		pane.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
		material = pane
	_rings(zone, 0.6 if theme.has("stripes") else 1.1 if rough > 0.0 or theme.has("glow") else 1.6, 36 if rough > 0.0 else 24, place, tint, theme.skin, material, true, theme.has("stripes") and rough == 0.0)


## Außenhaut eines frei stehenden Bauwerks.
func _shell(zone: Vector2, theme: Dictionary, big: float) -> void:
	var shape: String = theme.shape
	var thick: float = 1.5 + theme.rough
	var place := func(_along: float, t: float, frame: Transform3D) -> Vector2:
		var p := outline(shape, t) * big
		p.y = maxf(p.y, -0.3) if t > 0.03 and t < 0.97 else -5.0
		return p + outward(shape, t) * (thick + theme.rough * _bump(frame * Vector3(p.x, p.y, 0)))
	var tint := func(along: float, t: float, p: Vector3) -> Color:
		if theme.has("bark"):
			return (theme.bark as Color).lightened(clampf(0.1 + _noise.get_noise_3dv(p * 1.3) * 0.35, 0.0, 0.4))
		return _color(theme, along, t, p)
	_rings(zone, 1.8, 26, place, tint, theme.out, Toon.paint(), false, theme.has("stripes") and theme.rough == 0.0)
	# Stirnseiten zwischen Innen- und Außenhaut
	for end: float in [zone.x, zone.y]:
		var way := -1.0 if end == zone.x else 1.0
		var face := func(along: float, t: float, _frame: Transform3D) -> Vector2:
			var k := absf(along - end) / 0.05
			return outline(shape, t) * big + outward(shape, t) * thick * clampf(k, 0.0, 1.0)
		_rings(Vector2(end, end + 0.05) if way < 0.0 else Vector2(end - 0.05, end), 0.05, 26, face, tint, theme.out, Toon.paint(), false)


## Berg über der Straße: das Gelände daneben hebt Scenery._mounds an, hier kommt der Deckel darüber.
func _hill(zone: Vector2, theme: Dictionary, big: float) -> void:
	var shape: String = theme.shape
	var base: Color = track.spec.ground[0]
	var far: Color = track.spec.ground[1]
	var place := func(along: float, t: float, frame: Transform3D) -> Vector2:
		var rise := smoothstep(0.0, 13.0, minf(along - zone.x, zone.y - along))
		var low := outline(shape, t) * big * 1.03 + outward(shape, t) * 1.6
		if t < 0.02 or t > 0.98:
			low.y = -3.0
		var x := cos(PI * t) * (track.wall + 13.0)
		var world := frame * Vector3(x, 0, 0)
		var top := cover_height(track, zone, along, absf(x)) + 1.3 * _bump(world * 0.6)
		# Zum Rand hin unter das Gelände tauchen
		top = lerpf(top, scenery.ground_height(world.x, world.z) - frame.origin.y - 0.6, smoothstep(track.wall + 6.0, track.wall + 12.5, absf(x)))
		return low.lerp(Vector2(x, maxf(top, low.y if absf(x) < track.wall else -9.0)), rise)
	var tint := func(_along: float, t: float, p: Vector3) -> Color:
		return base.lerp(far, clampf(_noise.get_noise_3dv(p * 0.5) * 0.8 + 0.2, 0.0, 1.0)).darkened(0.1 * absf(t - 0.5))
	_rings(zone, 2.0, 30, place, tint, 0, scenery.ground_paint if scenery.ground_paint else Toon.paint(), false)


## Höhe des Berges über der Straße, x = Abstand zur Straßenmitte.
static func cover_height(on: Track, zone: Vector2, along: float, x: float) -> float:
	var theme: Dictionary = THEMES[on.spec.get("tunnel", "stollen")]
	var tall: float = outline(theme.shape, 0.5).y * (on.wall + 1.0) / WIDE + theme.rough + 3.0
	var ends := smoothstep(0.0, 13.0, minf(along - zone.x, zone.y - along))
	return tall * ends * (1.0 - 0.18 * pow(minf(x / (on.wall + 13.0), 1.0), 2.0)) * (1.0 - smoothstep(on.wall + 14.0, on.wall + 44.0, x))
