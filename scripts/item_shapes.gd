class_name ItemShapes
## Berechnete Modelle der neuen Items. Jedes ist ein Zeichenaufruf, etwa einen Meter groß und zeigt nach -Z.

const STEEL := Color(0.62, 0.65, 0.72)
const DARK := Color(0.13, 0.13, 0.17)
const BRASS := Color(0.86, 0.62, 0.22)
const RED := Color(0.86, 0.12, 0.12)
const CREAM := Color(0.95, 0.91, 0.82)
const RAINBOW: Array[Color] = [Color("e8242f"), Color("ff8a1e"), Color("ffd92e"), Color("3fc24a"), Color("2f86ff"), Color("8a43e0")]
## Liegt ein Drehkörper so, zeigt seine Spitze nach vorn.
const FORWARD := Vector3(-PI / 2, 0, 0)

static var _cache: Dictionary[String, ArrayMesh] = {}


static func mesh(kind: String) -> ArrayMesh:
	if not _cache.has(kind):
		var lists: Array = ItemShapes.new().call("_" + kind)
		_cache[kind] = _join(lists[0], lists[1])
	return _cache[kind]


## Matte und glänzende Teile in einem Netz. Der Glanz steckt in der Deckkraft der Eckpunkte, siehe toon.gdshader.
static func _join(matte: Array, shiny: Array) -> ArrayMesh:
	var whole := Toon.combine(matte + shiny)
	if shiny.is_empty():
		return whole
	var first := 0
	for part: Array in matte:
		first += (part[0].surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var arrays := whole.surface_get_arrays(0)
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	for i in range(first, colors.size()):
		colors[i].a = 0.5
	arrays[Mesh.ARRAY_COLOR] = colors
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	out.surface_set_material(0, Toon.paint())
	return out


## Verlauf der Zündschnur im Dynamit, s von 0 (Bündel) bis 1 (Spitze). Dieselbe Rechnung steht in shaders/item.gdshader.
static func lunte(s: float) -> Vector3:
	return Vector3(0.155 + s * 0.17 + sin(s * 5.0) * 0.045, 0.275 + s * 0.24 - s * s * 0.03, sin(s * 4.0) * 0.06)


# --- Grundformen ---

static func _mesh_from(points: PackedVector3Array, normals: PackedVector3Array, indices: PackedInt32Array) -> ArrayMesh:
	# Reihenfolge der Ecken nach den Normalen richten, dann stimmt die Vorderseite immer.
	for i in range(0, indices.size(), 3):
		var a := points[indices[i]]
		var face := (points[indices[i + 2]] - a).cross(points[indices[i + 1]] - a)
		if face.dot(normals[indices[i]] + normals[indices[i + 1]] + normals[indices[i + 2]]) < 0.0:
			var other := indices[i + 1]
			indices[i + 1] = indices[i + 2]
			indices[i + 2] = other
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


## Drehkörper um die Y-Achse. profile: Halbmesser und Höhe, außen von unten nach oben (abwärts zeigt die Fläche nach innen).
static func lathe(profile: PackedVector2Array, segments := 36) -> ArrayMesh:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for i in profile.size():
		var way := (profile[mini(i + 1, profile.size() - 1)] - profile[maxi(i - 1, 0)]).normalized()
		for s in segments + 1:
			var turn := TAU * s / segments
			points.append(Vector3(cos(turn) * profile[i].x, profile[i].y, sin(turn) * profile[i].x))
			normals.append(Vector3(cos(turn) * way.y, -way.x, sin(turn) * way.y).normalized())
	for i in profile.size() - 1:
		for s in segments:
			var a := i * (segments + 1) + s
			var b := a + segments + 1
			indices.append_array([a, a + 1, b, a + 1, b + 1, b])
	return _mesh_from(points, normals, indices)


## Rohr entlang einer Punktkette, an den Enden verjüngt es sich nach thick.
static func pipe(path: PackedVector3Array, thick: float, segments := 12) -> ArrayMesh:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for i in path.size():
		var way := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		var side := way.cross(Vector3.BACK if absf(way.z) < 0.9 else Vector3.UP).normalized()
		var up := side.cross(way)
		for s in segments + 1:
			var turn := TAU * s / segments
			var out := side * cos(turn) + up * sin(turn)
			points.append(path[i] + out * thick)
			normals.append(out)
	for i in path.size() - 1:
		for s in segments:
			var a := i * (segments + 1) + s
			var b := a + segments + 1
			indices.append_array([a, a + 1, b, a + 1, b + 1, b])
	return _mesh_from(points, normals, indices)


## Flache Form mit Dicke, zum Beispiel Flossen und Blitze. Die Punkte liegen in der XY-Ebene.
static func plate(shape: PackedVector2Array, depth: float) -> ArrayMesh:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var faces := Geometry2D.triangulate_polygon(shape)
	for side: float in [-1.0, 1.0]:
		var start := points.size()
		for p in shape:
			points.append(Vector3(p.x, p.y, side * depth / 2.0))
			normals.append(Vector3(0, 0, side))
		for i in faces:
			indices.append(start + i)
	var turn := -1.0 if Geometry2D.is_polygon_clockwise(shape) else 1.0
	for i in shape.size():
		var a := shape[i]
		var b := shape[(i + 1) % shape.size()]
		var out := Vector3(b.y - a.y, a.x - b.x, 0).normalized() * turn
		var start := points.size()
		for p: Vector3 in [Vector3(a.x, a.y, -depth / 2), Vector3(b.x, b.y, -depth / 2), Vector3(b.x, b.y, depth / 2), Vector3(a.x, a.y, depth / 2)]:
			points.append(p)
			normals.append(out)
		indices.append_array([start, start + 1, start + 2, start, start + 2, start + 3])
	return _mesh_from(points, normals, indices)


static func _bolt_shape(size: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Vector2 in [Vector2(0.10, 0.5), Vector2(-0.22, -0.02), Vector2(-0.03, -0.02), Vector2(-0.12, -0.5), Vector2(0.22, 0.10), Vector2(0.03, 0.10), Vector2(0.26, 0.5)]:
		out.append(p * size)
	return out


## Rumpf einer Rakete: rund auslaufende Spitze, leicht bauchig, hinten eingezogen.
static func _hull(radius: float, tail: float, nose: float, from := 0.0, to := 1.0, grow := 0.0) -> ArrayMesh:
	var profile := PackedVector2Array()
	for i in 25:
		var t := lerpf(from, to, i / 24.0)
		var wide := sqrt(maxf(0.0, 1.0 - pow(maxf(0.0, (t - 0.42) / 0.58), 2.2))) * lerpf(0.72, 1.0, smoothstep(0.0, 0.35, t))
		profile.append(Vector2(radius * wide + grow, lerpf(tail, nose, t)))
	return lathe(profile, 40)


# --- Items: je [matte Teile, glänzende Teile] ---

func _rakete() -> Array:
	return _rocket(RED, CREAM, BRASS)


func _rocket(body: Color, stripe: Color, metal: Color) -> Array:
	var turned := Toon.at(0, 0, 0, FORWARD)
	var matte := []
	var shiny := [[_hull(0.24, -0.42, 0.62, 0.0, 0.72), turned, body], [_hull(0.24, -0.42, 0.62, 0.72, 1.0), turned, stripe],
		[_hull(0.24, -0.42, 0.62, 0.3, 0.36, 0.012), turned, stripe], [_hull(0.24, -0.42, 0.62, 0.70, 0.73, 0.014), turned, metal],
		[lathe(PackedVector2Array([Vector2(0.0, -0.44), Vector2(0.13, -0.45), Vector2(0.185, -0.56), Vector2(0.2, -0.56), Vector2(0.15, -0.46), Vector2(0.12, -0.40)])), turned, metal]]
	for i in 3:
		var around := Transform3D(Basis(Vector3.BACK, TAU * i / 3.0 + PI / 2), Vector3.ZERO)
		var fin := PackedVector2Array([Vector2(0.15, 0.05), Vector2(0.26, -0.02), Vector2(0.44, -0.3), Vector2(0.46, -0.52), Vector2(0.38, -0.5), Vector2(0.3, -0.4), Vector2(0.14, -0.38)])
		shiny.append([plate(fin, 0.045), around * Toon.at(0, 0, 0, FORWARD), stripe if i == 0 else body.darkened(0.15)])
		for k in 5:
			matte.append([Toon.ball(0.012), around * Toon.at(0.243, 0, 0.18 - k * 0.09), metal])
	# Bullauge oben
	for side: float in [-1.0, 1.0]:
		shiny.append([Toon.ring(0.06, 0.09), Toon.at(side * 0.225, 0.05, -0.12, Vector3(0, 0, PI / 2 - side * 0.2)), metal])
		shiny.append([Toon.ball(0.068), Toon.at(side * 0.205, 0.05, -0.12, Vector3.ZERO, Vector3(0.6, 1, 1)), Color(0.25, 0.65, 0.95)])
	matte.append([lathe(PackedVector2Array([Vector2(0.0, -0.88), Vector2(0.07, -0.78), Vector2(0.14, -0.6), Vector2(0.11, -0.45)])), turned, Toon.lit(Color(1, 0.62, 0.12))])
	matte.append([lathe(PackedVector2Array([Vector2(0.0, -0.76), Vector2(0.03, -0.7), Vector2(0.08, -0.6), Vector2(0.06, -0.45)])), Toon.at(0, 0.03, -0.02, FORWARD, Vector3(1.4, 1, 1.4)), Toon.lit(Color(1, 0.95, 0.55))])
	return [matte, shiny]


## Schlanker, dunkler, mit Suchauge und Krone: die ist für den Ersten.
func _homing() -> Array:
	var lists := _rocket(Color(0.16, 0.17, 0.23), RED, STEEL)
	var matte: Array = lists[0]
	var shiny: Array = lists[1]
	shiny.append([Toon.ring(0.05, 0.085), Toon.at(0, 0, -0.585, Vector3(PI / 2, 0, 0)), STEEL])
	matte.append([Toon.ball(0.062), Toon.at(0, 0, -0.6), Toon.lit(Color(1, 0.12, 0.08))])
	var crown := PackedVector2Array([Vector2(-0.16, 0), Vector2(0.16, 0), Vector2(0.2, 0.2), Vector2(0.09, 0.1), Vector2(0, 0.24), Vector2(-0.09, 0.1), Vector2(-0.2, 0.2)])
	shiny.append([plate(crown, 0.05), Toon.at(0, 0.2, 0.0), Color(1, 0.78, 0.15)])
	for x: float in [-0.2, 0.0, 0.2]:
		shiny.append([Toon.ball(0.03), Toon.at(x, 0.4 if x != 0.0 else 0.44, 0.0), Color(0.95, 0.2, 0.3)])
	return [matte, shiny]


func _regenbogen() -> Array:
	var shiny := []
	for i in RAINBOW.size():
		var path := PackedVector3Array()
		for k in 25:
			var turn := PI * k / 24.0
			path.append(Vector3(cos(turn), sin(turn), 0) * (0.52 - i * 0.055))
		shiny.append([pipe(path, 0.031), Toon.at(0, -0.22, 0), RAINBOW[i]])
	var matte := []
	for side: float in [-1.0, 1.0]:
		for puff: Array in [[0.0, 0.0, 0.17], [0.14, -0.03, 0.13], [-0.14, -0.03, 0.13], [0.05, 0.1, 0.12], [-0.06, 0.02, 0.14]]:
			matte.append([Toon.ball(puff[2]), Toon.at(side * 0.385 + puff[0], -0.25 + puff[1], puff[0] * 0.4), Color(0.97, 0.98, 1.0)])
	return [matte, shiny]


func _pin(profile_size: float) -> ArrayMesh:
	var profile := PackedVector2Array()
	for i in 29:
		var turn := lerpf(-PI / 2, PI / 2, i / 28.0)
		# Kugel, die nach unten in eine Spitze ausläuft
		var wide := cos(turn)
		var high := sin(turn)
		if high < -0.35:
			var t := inverse_lerp(-0.35, -1.0, high)
			wide = lerpf(sqrt(1.0 - 0.35 * 0.35), 0.0, t)
			high = lerpf(-0.35, -1.75, t)
		profile.append(Vector2(wide, high) * profile_size)
	return lathe(profile, 40)


func _gps() -> Array:
	var shiny := [[_pin(0.3), Toon.at(0, 0.22, 0), Color(0.92, 0.16, 0.2)],
		[Toon.ring(0.1, 0.16), Toon.at(0, 0.24, -0.26, Vector3(PI / 2, 0, 0)), CREAM], [Toon.ring(0.1, 0.16), Toon.at(0, 0.24, 0.26, Vector3(PI / 2, 0, 0)), CREAM],
		[lathe(PackedVector2Array([Vector2(0, -0.44), Vector2(0.44, -0.44), Vector2(0.47, -0.41), Vector2(0.47, -0.36), Vector2(0.43, -0.33), Vector2(0, -0.33)])), Toon.at(0, 0, 0), DARK]]
	var matte := [[Toon.ball(0.1), Toon.at(0, 0.24, -0.25, Vector3.ZERO, Vector3(1, 1, 0.5)), Toon.lit(Color(1, 1, 1))], [Toon.ball(0.1), Toon.at(0, 0.24, 0.25, Vector3.ZERO, Vector3(1, 1, 0.5)), Toon.lit(Color(1, 1, 1))]]
	for r: float in [0.2, 0.3, 0.39]:
		matte.append([Toon.ring(r - 0.018, r), Toon.at(0, -0.328, 0, Vector3.ZERO, Vector3(1, 0.5, 1)), Toon.lit(Color(0.25, 0.85, 1.0))])
	return [matte, shiny]


func _bowling() -> Array:
	var shiny := [[Toon.ball(0.44), Toon.at(0, 0, 0), Color(0.12, 0.17, 0.5)]]
	var matte := []
	for hole: Vector3 in [Vector3(-0.16, 0.9, 0.12), Vector3(0.16, 0.9, 0.12), Vector3(0.0, 0.88, -0.28)]:
		var out := hole.normalized()
		var turn := Basis(Quaternion(Vector3.UP, out))
		matte.append([Toon.tube(0.062, 0.062, 0.02), Transform3D(turn, out * 0.432), Color(0.02, 0.02, 0.04)])
		shiny.append([Toon.ring(0.056, 0.076), Transform3D(turn, out * 0.434), Color(0.4, 0.5, 0.95)])
	# Helle Adern im Kunststoff machen das Rollen sichtbar.
	for i in 7:
		var path := PackedVector3Array()
		var axis := Vector3(sin(i * 2.1), cos(i * 1.3), sin(i * 3.7 + 1.0)).normalized()
		var from := axis.cross(Vector3(cos(i * 1.9), 0.3, sin(i * 0.9))).normalized()
		for k in 16:
			path.append((from.rotated(axis, k * 0.13) + axis * 0.16 * sin(k * 0.7 + i)).normalized() * 0.438)
		shiny.append([pipe(path, 0.009 + 0.004 * (i % 3), 6), Toon.at(0, 0, 0), [Color(0.35, 0.6, 1.0), Color(0.6, 0.35, 0.95), Color(0.25, 0.85, 0.95)][i % 3]])
	return [matte, shiny]


func _dynamit() -> Array:
	var lay := Toon.at(0, 0, 0, Vector3(0, 0, -0.5))
	var stick := PackedVector2Array([Vector2(0, -0.42), Vector2(0.14, -0.42), Vector2(0.17, -0.39), Vector2(0.17, 0.27), Vector2(0.14, 0.3), Vector2(0, 0.3)])
	var matte := [[lathe(stick), lay, Color(0.8, 0.13, 0.1)]]
	for y: float in [-0.35, 0.23]:
		matte.append([lathe(PackedVector2Array([Vector2(0.168, y - 0.03), Vector2(0.178, y - 0.02), Vector2(0.178, y + 0.02), Vector2(0.168, y + 0.03)])), lay, Color(0.62, 0.46, 0.28)])
	matte.append([lathe(PackedVector2Array([Vector2(0.165, -0.2), Vector2(0.175, -0.19), Vector2(0.175, 0.07), Vector2(0.165, 0.08)])), lay, CREAM])
	for side: float in [0.0, PI]:
		var face := lay * Transform3D(Basis(Vector3.UP, side), Vector3.ZERO)
		matte.append([plate(_bolt_shape(0.2), 0.02), face * Toon.at(0, -0.06, 0.172), Color(0.12, 0.1, 0.1)])
	var fuse := PackedVector3Array()
	for k in 15:
		var t := k / 14.0
		fuse.append(Vector3(sin(t * 4.2) * 0.1, 0.29 + t * 0.27, sin(t * 3.0) * 0.05))
	matte.append([pipe(fuse, 0.019, 8), lay, Color(0.78, 0.7, 0.52)])
	var tip := lay * fuse[-1]
	matte.append([Toon.ball(0.055), Toon.at(tip.x, tip.y, tip.z), Toon.lit(Color(1, 0.9, 0.4))])
	for i in 7:
		var out := Vector3(sin(i * 2.4), cos(i * 1.7), sin(i * 4.1)).normalized()
		matte.append([Toon.tube(0.012, 0.0, 0.13), Transform3D(Basis(Quaternion(Vector3.UP, out)), tip + out * 0.08), Toon.lit(Color(1, 0.6, 0.15))])
	return [matte, []]


func _wolke() -> Array:
	var matte := []
	for puff: Array in [[0.0, 0.16, 0.0, 0.3], [0.27, 0.08, 0.04, 0.23], [-0.28, 0.07, -0.02, 0.24], [0.13, 0.3, -0.05, 0.21], [-0.14, 0.27, 0.06, 0.22],
			[0.43, 0.02, 0.0, 0.14], [-0.44, 0.01, 0.02, 0.15], [0.1, 0.06, 0.2, 0.2], [-0.12, 0.06, -0.2, 0.21]]:
		matte.append([Toon.ball(puff[3]), Toon.at(puff[0], puff[1], puff[2]), Color(0.36, 0.36, 0.5).lightened(clampf(puff[1] * 0.9, 0.0, 0.3))])
	matte.append([plate(_bolt_shape(0.62), 0.07), Toon.at(0.02, -0.27, 0, Vector3(0, 0, -0.1)), Toon.lit(Color(1, 0.88, 0.2))])
	matte.append([plate(_bolt_shape(0.34), 0.05), Toon.at(0.3, -0.16, 0.04, Vector3(0, 0, 0.25)), Toon.lit(Color(1, 0.95, 0.55))])
	matte.append([plate(_bolt_shape(0.34), 0.05), Toon.at(-0.3, -0.18, -0.04, Vector3(0, 0, -0.35)), Toon.lit(Color(1, 0.95, 0.55))])
	return [matte, []]


func _oel() -> Array:
	var tilt := Toon.at(0.02, 0.06, 0, Vector3(0, 0, 0.42))
	var barrel := PackedVector2Array([Vector2(0, -0.36), Vector2(0.25, -0.36), Vector2(0.27, -0.33), Vector2(0.255, -0.3), Vector2(0.26, -0.13), Vector2(0.285, -0.11), Vector2(0.26, -0.09),
		Vector2(0.26, 0.09), Vector2(0.285, 0.11), Vector2(0.26, 0.13), Vector2(0.255, 0.3), Vector2(0.27, 0.33), Vector2(0.25, 0.36), Vector2(0.235, 0.33), Vector2(0, 0.33)])
	var shiny := [[lathe(barrel), tilt, Color(0.2, 0.34, 0.42)], [Toon.tube(0.06, 0.06, 0.05), tilt * Toon.at(-0.12, 0.35, 0), STEEL]]
	var spill := PackedVector3Array()
	for k in 12:
		var t := k / 11.0
		spill.append(tilt * Vector3(-0.12, 0.35, 0) + Vector3(-0.17 * t, 0.06 * sin(t * PI) - 0.55 * t * t, 0))
	var black := Color(0.05, 0.04, 0.08)
	shiny.append([pipe(spill, 0.045), Toon.at(0, 0, 0), black])
	shiny.append([Toon.ball(0.3), Toon.at(-0.3, -0.36, 0, Vector3.ZERO, Vector3(1.1, 0.16, 0.9)), black])
	shiny.append([Toon.ball(0.16), Toon.at(0.06, -0.37, 0.12, Vector3.ZERO, Vector3(1.4, 0.18, 1.0)), black])
	var matte := []
	for side: float in [0.0, PI]:
		matte.append([_drop(), tilt * Transform3D(Basis(Vector3.UP, side), Vector3.ZERO) * Toon.at(0, -0.02, 0.262), Color(1, 0.8, 0.15)])
	return [matte, shiny]


func _drop() -> ArrayMesh:
	var shape := PackedVector2Array()
	for i in 20:
		var turn := TAU * i / 20.0
		var sharp := pow(maxf(0.0, sin(turn)), 5.0) * 0.07
		shape.append(Vector2(cos(turn) * 0.08 * (1.0 - 0.5 * maxf(0.0, sin(turn))), sin(turn) * 0.08 + sharp))
	return plate(shape, 0.02)


## Warnschild: Dreieck mit Rand
func _warnung() -> Array:
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	for i in 3:
		var corner := Vector2(0, 1).rotated(TAU * i / 3.0)
		for k in 7:
			var out := corner.angle() + lerpf(-PI / 3, PI / 3, k / 6.0)
			outer.append(corner * 0.8 + Vector2.from_angle(out) * 0.22)
			inner.append(corner * 0.74 + Vector2.from_angle(out) * 0.12)
	return [[[plate(outer, 0.06), Toon.at(0, 0, 0), Toon.lit(Color(1.0, 0.13, 0.1))], [plate(inner, 0.09), Toon.at(0, 0, 0), Toon.lit(Color(1, 0.86, 0.2))]], []]


## Zackiger Blitz von oben, einen Meter hoch, Fuß im Ursprung
func _blitz() -> Array:
	var matte := []
	for strand: Array in [[0.0, 0.035, Color(1, 0.98, 0.8)], [2.0, 0.02, Color(0.75, 0.7, 1.0)]]:
		var path := PackedVector3Array()
		for k in 10:
			var t := k / 9.0
			path.append(Vector3(sin(k * 2.7 + strand[0]) * 0.09, t, cos(k * 3.9 + strand[0]) * 0.09) * Vector3(minf(1.0, t * 4.0), 1, minf(1.0, t * 4.0)))
		matte.append([pipe(path, strand[1], 6), Toon.at(0, 0, 0), Toon.lit(strand[2])])
	return [matte, []]
