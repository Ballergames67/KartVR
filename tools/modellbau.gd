extends RefCounted
## Werkzeug zum Bauen von Rohmodellen aus gedrehten, gezogenen und verrauschten Formen.
## Jedes Teil bekommt Farbe, Glanz und Oberfläche (siehe look.gdshaderinc). Danach läuft tools/verfeinern.gd darüber.

const LACK := 0
const FELS := 1
const HOLZ := 2
const LAUB := 3
const SAND := 4
const SCHNEE := 5
const FELL := 6
const PFLASTER := 10
const MOOS := 11
const METALL := 12
const STOFF := 13
const KRISTALL := 15

## 1 = feine Fassung, kleiner = grobe für die Ferne.
static var detail := 1.0

var points := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var uvs := PackedVector2Array()
var corners := PackedInt32Array()
## Bewegung für den Shader: Drehpunkt + Art, Tempo/Ausschlag/Versatz/Umlauf. Gilt für alles, was danach gebaut wird.
var move_a := Color(0, 0, 0, 0)
var move_b := Color(0, 0, 0, 0)
var _moves_a := PackedFloat32Array()
var _moves_b := PackedFloat32Array()
var _moving := false
var place := Transform3D.IDENTITY
## Dreht die Seite um, die ein Gitter zeigt (für gespiegelte oder von innen gesehene Teile).
var inside := false
var _noise := FastNoiseLite.new()


## Bewegtes Teil. pivot im Raum des Modells, nicht des Bauplatzes (place). kind siehe toon_anim.gdshader (1-3 drehen um x/y/z, 4-6 pendeln, 7 heben, 10 atmen, 11 aufsteigen, 13 blinken).
func move(kind: int, pivot := Vector3.ZERO, speed := 1.0, amount := 0.0, shift := 0.0) -> void:
	_moving = _moving or kind > 0
	move_a = Color(pivot.x, pivot.y, pivot.z, kind)
	move_b = Color(speed, amount, shift, 0)


func _add(p: Vector3, n: Vector3, c: Color, skin: int) -> void:
	points.append(place * p)
	normals.append((place.basis.inverse().transposed() * n).normalized())
	colors.append(c)
	uvs.append(Vector2(skin + 1.0, 0))
	_moves_a.append_array([move_a.r, move_a.g, move_a.b, move_a.a])
	_moves_b.append_array([move_b.r, move_b.g, move_b.b, move_b.a])


## Farbe mit Glanz: 0 matt, 1 Hochglanz, -1 leuchtet.
static func shade(c: Color, gloss := 0.0) -> Color:
	return Color(c, 0.0 if gloss < 0.0 else 1.0 - gloss * 0.5)


## Gitter aus rows x cols Punkten, shape(u, v) liefert den Ort. Normalen folgen aus der Form.
func grid(rows: int, cols: int, shape: Callable, c: Color, skin: int, gloss := 0.0, tint := Callable()) -> void:
	var at := PackedVector3Array()
	for r in rows + 1:
		for k in cols + 1:
			at.append(shape.call(float(k) / cols, float(r) / rows))
	var start := points.size()
	var flip := place.basis.determinant() < 0.0
	for r in rows + 1:
		for k in cols + 1:
			var wrap := at[r * (cols + 1)].distance_to(at[r * (cols + 1) + cols]) < 0.0001
			var left := at[r * (cols + 1) + (k - 1 if k > 0 else (cols - 1 if wrap else 0))]
			var right := at[r * (cols + 1) + (k + 1 if k < cols else (1 if wrap else cols))]
			var low := at[maxi(r - 1, 0) * (cols + 1) + k]
			var high := at[mini(r + 1, rows) * (cols + 1) + k]
			var n := (high - low).cross(right - left)
			if n.length_squared() < 1e-12:
				n = at[r * (cols + 1) + k] - at[mini(maxi(r + (1 if r == 0 else -1), 0), rows) * (cols + 1)]
				n = Vector3.DOWN if r == 0 else Vector3.UP
			_add(at[r * (cols + 1) + k], -n.normalized() if inside else n.normalized(), shade(tint.call(float(k) / cols, float(r) / rows) if tint.is_valid() else c, gloss), skin)
	for r in rows:
		for k in cols:
			var a := start + r * (cols + 1) + k
			var b := a + cols + 1
			for i: int in ([a, a + 1, b, a + 1, b + 1, b] if flip else [a, b, a + 1, a + 1, b, b + 1]):
				corners.append(i)


## Drehkörper: Profil [Radius, Höhe] von unten nach oben um die y-Achse.
func lathe(profile: Array, segments: int, c: Color, skin: int, gloss := 0.0, wobble := 0.0, tint := Callable()) -> void:
	_noise.frequency = 0.9
	segments = maxi(6, roundi(segments * detail))
	# Zwischenpunkte, damit Rundungen und Rauschen genug Ecken haben.
	var fine: Array[Vector2] = []
	for i in profile.size() - 1:
		var steps := clampi(ceili(profile[i].distance_to(profile[i + 1]) / 0.35 * detail), 1, 8)
		for k in steps:
			fine.append(profile[i].lerp(profile[i + 1], float(k) / steps))
	fine.append(profile[-1])
	grid(fine.size() - 1, segments, func(u: float, v: float) -> Vector3:
		var p := fine[roundi(v * (fine.size() - 1))]
		var a := TAU * u
		var dir := Vector3(cos(a), 0, sin(a))
		var r := p.x * (1.0 + wobble * _noise.get_noise_3d(dir.x * 1.5, p.y, dir.z * 1.5) * 1.6)
		return dir * r + Vector3.UP * p.y, c, skin, gloss, tint)


## Drehkörper mit Fuß bei at.
func lathe_at(at: Vector3, profile: Array, segments: int, c: Color, skin: int, gloss := 0.0, size := 1.0) -> void:
	var before := place
	place = before * Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), at)
	lathe(profile, segments, c, skin, gloss)
	place = before


## Klumpen: Kugel mit Radien und Rauschen.
func blob(at: Vector3, size: Vector3, c: Color, skin: int, gloss := 0.0, rough := 0.0, seed_ := 0, fine := 1.0, tint := Callable()) -> void:
	_noise.seed = seed_
	_noise.frequency = 0.55
	var cols := maxi(7, roundi(22 * fine * detail))
	grid(maxi(5, roundi(14 * fine * detail)), cols, func(u: float, v: float) -> Vector3:
		var a := TAU * u
		var b := PI * (v - 0.5)
		var d := Vector3(cos(a) * cos(b), sin(b), sin(a) * cos(b))
		return at + d * size * (1.0 + rough * _noise.get_noise_3dv(d * 2.2) * 1.8), c, skin, gloss, tint)


## Stab von a nach b, Radien an beiden Enden, mit Deckeln.
func rod(a: Vector3, b: Vector3, ra: float, rb: float, c: Color, skin: int, gloss := 0.0, segments := 14, wobble := 0.0) -> void:
	var before := place
	var up := (b - a).normalized()
	var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD).normalized()
	place = before * Transform3D(Basis(side, up, side.cross(up)), a)
	var long := a.distance_to(b)
	var e := minf(ra, rb) * 0.18
	lathe([Vector2(0, 0), Vector2(ra - e, 0), Vector2(ra, e), Vector2(rb, long - e), Vector2(rb - e, long), Vector2(0, long)], segments, c, skin, gloss, wobble)
	place = before


## Kasten mit abgerundeten Kanten, Mitte bei at.
func box(at: Vector3, size: Vector3, c: Color, skin: int, gloss := 0.0, turn := Vector3.ZERO, soft := 0.12) -> void:
	var before := place
	place = before * Transform3D(Basis.from_euler(turn), at)
	var h := size * 0.5
	var e := minf(h.x, minf(h.y, h.z)) * clampf(soft * 2.0, 0.02, 0.9)
	var dirs: Array[Vector3] = [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]
	for d in dirs:
		var u := Vector3(absf(d.y) + absf(d.z), 0, absf(d.x)).normalized() if d.y == 0.0 else Vector3.RIGHT
		if d.x != 0.0:
			u = Vector3.BACK
		var w := u.cross(d)
		grid(4, 4, func(s: float, t: float) -> Vector3:
			var cuts := [-1.0, -0.98, 0.0, 0.98, 1.0]
			var su: float = cuts[roundi(s * 4)]
			var sw: float = cuts[roundi(t * 4)]
			var p := (d + u * su + w * sw) * h
			# Innerer Kern plus Kugelrand.
			var core := p.clamp(-(h - Vector3.ONE * e), h - Vector3.ONE * e)
			var out := Vector3(signf(p.x) if absf(p.x) > h.x - e * 0.5 else 0.0, signf(p.y) if absf(p.y) > h.y - e * 0.5 else 0.0, signf(p.z) if absf(p.z) > h.z - e * 0.5 else 0.0)
			return core + out.normalized() * e, c, skin, gloss)
	place = before


## Ring um die Achse axis.
func ring(at: Vector3, radius: float, thick: float, axis: Vector3, c: Color, skin: int, gloss := 0.0, segments := 26, stretch := Vector3.ONE, tint := Callable()) -> void:
	var before := place
	var side := axis.cross(Vector3.RIGHT if absf(axis.x) < 0.9 else Vector3.FORWARD).normalized()
	place = before * Transform3D(Basis(side, axis, side.cross(axis)).scaled_local(stretch), at)
	grid(maxi(5, roundi(12 * detail)), maxi(8, roundi(segments * detail)), func(u: float, v: float) -> Vector3:
		var a := TAU * u
		var b := TAU * v
		return Vector3(cos(a) * (radius + cos(b) * thick), sin(b) * thick, sin(a) * (radius + cos(b) * thick)), c, skin, gloss, tint)
	place = before


## Kette aus Gliedern von a nach b.
func chain(a: Vector3, b: Vector3, size: float, c: Color) -> void:
	var count := maxi(2, roundi(a.distance_to(b) / (size * 2.6)))
	var way := (b - a).normalized()
	var side := way.cross(Vector3.RIGHT if absf(way.x) < 0.9 else Vector3.FORWARD).normalized()
	for i in count:
		var axis := side if i % 2 == 0 else side.cross(way)
		var before := place
		var u := way
		place = before * Transform3D(Basis(axis.cross(u), axis, u).orthonormalized(), a.lerp(b, (i + 0.5) / count))
		grid(maxi(3, roundi(6 * detail)), maxi(6, roundi(12 * detail)), func(s: float, t: float) -> Vector3:
			var p := TAU * s
			var q := TAU * t
			var r := size * 0.75 + cos(q) * size * 0.24
			return Vector3(cos(p) * r, sin(q) * size * 0.24, sin(p) * r * 1.9), c, METALL, 0.45)
		place = before


## Spitze Zacke (Kristall, Eis, Dorn) mit Facetten.
func spike(a: Vector3, b: Vector3, radius: float, c: Color, skin: int, gloss := 0.0, sides := 6) -> void:
	var up := (b - a).normalized()
	var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD).normalized()
	var other := side.cross(up)
	var long := a.distance_to(b)
	for i in sides:
		var u := TAU * i / sides
		var w := TAU * (i + 1) / sides
		var ring_: Array = [[0.0, 0.8], [0.55 + 0.08 * sin(i * 3.0), 1.0], [1.0, 0.0]]
		for k in 2:
			var p: Vector3 = a + up * long * ring_[k][0] + (side * cos(u) + other * sin(u)) * radius * ring_[k][1]
			var q: Vector3 = a + up * long * ring_[k][0] + (side * cos(w) + other * sin(w)) * radius * ring_[k][1]
			var r: Vector3 = a + up * long * ring_[k + 1][0] + (side * cos(w) + other * sin(w)) * radius * ring_[k + 1][1]
			var s: Vector3 = a + up * long * ring_[k + 1][0] + (side * cos(u) + other * sin(u)) * radius * ring_[k + 1][1]
			var n: Vector3 = (q - p).cross(s - p if k == 0 else r - p).normalized()
			if n.dot((p + q) * 0.5 - a - up * long * 0.3) < 0.0:
				n = -n
			var start := points.size()
			var tone: Color = c.lightened(0.18 * ring_[k][0] + (0.08 if i % 2 else 0.0))
			for x: Vector3 in [p, q, r, s]:
				_add(x, n, shade(tone, gloss), skin)
			var front: bool = (place.basis.inverse().transposed() * n).dot((points[start + 2] - points[start]).cross(points[start + 1] - points[start])) > 0.0
			for x: int in ([0, 1, 2, 0, 2, 3] if front else [0, 2, 1, 0, 3, 2]):
				corners.append(start + x)


func mesh() -> ArrayMesh:
	# Umlauf an die Normalen angleichen: Vorderseite im Uhrzeigersinn.
	for t in range(0, corners.size(), 3):
		var a := corners[t]
		var b := corners[t + 1]
		var c := corners[t + 2]
		var face := (points[c] - points[a]).cross(points[b] - points[a])
		if face.dot(normals[a] + normals[b] + normals[c]) < 0.0:
			corners[t + 1] = c
			corners[t + 2] = b
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = corners
	var flags := 0
	if _moving:
		arrays[Mesh.ARRAY_CUSTOM0] = _moves_a
		arrays[Mesh.ARRAY_CUSTOM1] = _moves_b
		flags = Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
	m.set_meta("anim", _moving)
	m.set_meta("sway", 0.0)
	if _moving:
		m.custom_aabb = _reach(m.get_aabb())
	return m


## Kasten, der auch die Bewegung einschließt. Sonst verschwindet am Bildrand, was sich aus der Ruhelage bewegt.
func _reach(box: AABB) -> AABB:
	var more := 0.0
	var wide := 0.0
	for i in points.size():
		var kind := _moves_a[i * 4 + 3]
		if kind > 6.5:
			more = maxf(more, absf(_moves_b[i * 4 + 1]) * (1.0 if kind != 10.0 else box.size.length() * 0.5))
		elif kind > 0.5:
			var arm := points[i].distance_to(Vector3(_moves_a[i * 4], _moves_a[i * 4 + 1], _moves_a[i * 4 + 2]))
			more = maxf(more, arm * minf(absf(_moves_b[i * 4 + 1]), 1.0) if kind > 3.5 else arm * 2.0)
		if _moves_b[i * 4 + 3] != 0.0:
			wide = maxf(wide, Vector2(points[i].x, points[i].z).length())
	if wide > 0.0:
		box = box.merge(AABB(Vector3(-wide, box.position.y, -wide), Vector3(wide * 2.0, box.size.y, wide * 2.0)))
	return box.grow(more + 0.1)
