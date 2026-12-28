extends "res://tools/verfeinern.gd"
## Baut die Items, ihre Effekte (m_…) und die Itemboxen (k_…) und legt sie samt Verdeckung in models/items.res
## und models/boxes.res ab, alles andere darin bleibt:
##   godot --headless --path . --xr-mode off -s tools/item_modelle.gd -- [nur=gps,wolke,box_eis]
## Bewegung der Kleinteile siehe shaders/item.gdshader. Items sind etwa einen Meter groß und zeigen nach -Z.

const M := preload("res://tools/modellbau.gd")
const ROT := Color("#c8201c")
const CREME := Color("#f2e6cc")
const MESSING := Color("#bd8427")
const GOLD := Color("#e59c1a")
const STAHL := Color("#7b8392")
const CHROM := Color("#a3acbc")
const DUNKEL := Color("#22232c")
const GUMMI := Color("#2c2c33")
const BOGEN: Array[Color] = [Color("e8242f"), Color("ff8a1e"), Color("ffd92e"), Color("3fc24a"), Color("2f86ff"), Color("8a43e0")]
## Nase nach vorn: gebaut wird aufrecht
const VORN := Vector3(-PI / 2, 0, 0)
## Bewegungen, bei denen die Verdeckung nicht mitwandern könnte
const OHNE_SCHATTEN: Array[int] = [14, 15, 16, 17, 18, 21, 26, 27]
## Baut gerade die grobe Fassung für die Ferne
var _grob := false


func _initialize() -> void:
	var only: Array = []
	for word in OS.get_cmdline_user_args():
		if word.begins_with("nur="):
			only = Array(word.substr(4).split(","))
	for i in 20:
		var y := 1.0 - (i + 0.5) / 10.0
		_rays.append(Vector3(cos(i * 2.39996) * sqrt(1.0 - y * y), y, sin(i * 2.39996) * sqrt(1.0 - y * y)))
	var jobs: Array[Dictionary] = []
	for method in get_script().get_script_method_list():
		var kind: String = method.name.substr(2)
		if not method.name.left(2) in ["m_", "k_"] or (not only.is_empty() and not kind in only):
			continue
		for far: bool in ([false, true] if method.name.begins_with("k_") else [false]):
			_grob = far
			M.detail = 0.55 if far else 1.0
			var b := M.new()
			call(method.name, b)
			jobs.append({kind = kind + ("_lod" if far else ""), b = b})
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(func(i: int) -> void: _verdecken(jobs[i]), jobs.size()))
	var pack: ModelPack = load("res://models/items.res")
	var boxes: ModelPack = load("res://models/boxes.res")
	for job in jobs:
		var mesh: ArrayMesh = job.b.mesh()
		mesh.resource_name = job.kind
		mesh.set_meta("face", false)
		mesh.set_meta("float", false)
		mesh.set_meta("item", true)
		if job.kind == "gps":   # Die Karte ragt nur im Rohzustand über den Rand hinaus.
			mesh.custom_aabb = AABB(Vector3(-0.5, -0.46, -0.5), Vector3(1.0, 1.0, 1.0))
		(boxes if job.kind.begins_with("box_") and not job.kind.begins_with("box_standard") else pack).meshes[job.kind] = mesh
		print("MODELL %s %d" % [job.kind, mesh.surface_get_array_index_len(0) / 3])
	var failed := ResourceSaver.save(pack, "res://models/items.res", ResourceSaver.FLAG_COMPRESS)
	failed += ResourceSaver.save(boxes, "res://models/boxes.res", ResourceSaver.FLAG_COMPRESS)
	print("gebaut: %d, Fehler %d" % [jobs.size(), failed])
	quit()


func _verdecken(job: Dictionary) -> void:
	var b: M = job.b
	if job.kind == "feuerball" or job.kind == "druckwelle" or job.kind in ["bit_rauch", "bit_qualm"]:
		return
	# Der Umlauf ist für das Raster gleich, die Ecken dürfen noch ungeordnet sein.
	var box := AABB(b.points[0], Vector3.ZERO)
	for p in b.points:
		box = box.expand(p)
	_shade(b.points, b.normals, b.uvs, b.corners, box, 60.0, false)
	for i in b.points.size():
		if roundi(b._moves_a[i * 4 + 3]) in OHNE_SCHATTEN or b.colors[i].a < 0.1:
			b.uvs[i].y = 0.0
		elif job.kind.ends_with("_lod"):   # wenige Ecken: volle Verdeckung zöge dunkle Dreiecke über die Flächen
			b.uvs[i].y *= 0.45


# --- Werkzeug ---

## Bewegung für alles, was danach gebaut wird. at im Raum des Bauplatzes.
func _regt(b: M, kind: int, at := Vector3.ZERO, speed := 1.0, amount := 0.0, shift := 0.0, extra := 0.0) -> void:
	b.move(kind, b.place * at, speed, amount, shift)
	b.move_b.a = extra


func _still(b: M) -> void:
	b.move(0)


## Baut an einem anderen Platz weiter und kehrt zurück.
func _an(b: M, at: Transform3D, build: Callable) -> void:
	var before := b.place
	b.place = before * at
	build.call()
	b.place = before


## Drehkörper mit eigener Formel: shape(t) liefert Halbmesser und Höhe, tint(u, t) die Farbe.
func _huelle(b: M, rows: int, cols: int, shape: Callable, tint: Callable, gloss := 0.8, skin := 0) -> void:
	b.grid(rows, cols, func(u: float, t: float) -> Vector3:
		var p: Vector2 = shape.call(t)
		return Vector3(cos(TAU * u) * p.x, p.y, sin(TAU * u) * p.x), Color.WHITE, skin, gloss, tint)


## Drehkörper aus Stützpunkten mit weichen Kanten: jede Ecke wird leicht gerundet.
func _dreh(b: M, profile: Array, cols: int, c: Color, gloss := 0.7, skin := 0, tint := Callable()) -> void:
	var fine: Array[Vector2] = [profile[0]]
	for i in range(1, profile.size() - 1):
		var before: Vector2 = profile[i - 1]
		var here: Vector2 = profile[i]
		var after: Vector2 = profile[i + 1]
		var e := minf(0.008, minf(here.distance_to(before), here.distance_to(after)) * 0.35)
		fine.append(here + (before - here).normalized() * e)
		fine.append(here + (after - here).normalized() * e)
	fine.append(profile[-1])
	b.grid(fine.size() - 1, cols, func(u: float, v: float) -> Vector3:
		var p := fine[roundi(v * (fine.size() - 1))]
		return Vector3(cos(TAU * u) * p.x, p.y, sin(TAU * u) * p.x), c, skin, gloss, tint)


## Rohr entlang eines Weges. thick(t) Halbmesser, tint(t) Farbe, edgy > 2 macht den Querschnitt eckig.
## arc: [Art, Tempo, Ausschlag, Nummer, Zusatz] bewegt jeden Ring einzeln, Versatz = Nummer * 10 + Ort.
func _rohr(b: M, way: PackedVector3Array, thick: Callable, sides: int, tint: Callable, skin := 0, gloss := 0.6, edgy := 2.0, arc := [], caps := true) -> void:
	var n := way.size()
	var side := Vector3.ZERO
	var rings: Array[PackedInt32Array] = []
	for i in n:
		var dir := (way[mini(i + 1, n - 1)] - way[maxi(i - 1, 0)]).normalized()
		if i == 0:
			side = dir.cross(Vector3.BACK if absf(dir.z) < 0.9 else Vector3.UP)
		side = (side - dir * side.dot(dir)).normalized()
		var up := side.cross(dir)
		var t := float(i) / (n - 1)
		if not arc.is_empty():
			_regt(b, arc[0], way[i], arc[1], arc[2], arc[3] * 10.0 + t * 0.999, arc[4])
		var ring_ := PackedInt32Array()
		var c := M.shade(tint.call(t), gloss)
		for k in sides + 1:
			var a := TAU * k / sides
			var x := cos(a)
			var y := sin(a)
			var f := pow(pow(absf(x), edgy) + pow(absf(y), edgy), -1.0 / edgy)
			var normal := side * signf(x) * pow(absf(x), edgy - 1.0) + up * signf(y) * pow(absf(y), edgy - 1.0)
			ring_.append(b.points.size())
			b._add(way[i] + (side * x + up * y) * f * maxf(thick.call(t), 0.0001), normal.normalized(), c, skin)
		rings.append(ring_)
	for i in n - 1:
		for k in sides:
			b.corners.append_array([rings[i][k], rings[i][k + 1], rings[i + 1][k], rings[i][k + 1], rings[i + 1][k + 1], rings[i + 1][k]])
	if not caps or not arc.is_empty():
		return
	for end: int in [0, n - 1]:
		var out := (way[0] - way[1] if end == 0 else way[n - 1] - way[n - 2]).normalized()
		var c := M.shade(tint.call(float(end) / (n - 1)), gloss)
		var middle := b.points.size()
		b._add(way[end], out, c, skin)
		for k in sides + 1:
			b._add(b.place.affine_inverse() * b.points[rings[end][k]], out, c, skin)
		for k in sides:
			b.corners.append_array([middle, middle + 1 + k, middle + 2 + k])


## Flache Form mit gefasten Kanten in der XY-Ebene, vorn und hinten gleich.
func _platte(b: M, form: PackedVector2Array, thick: float, bevel: float, c: Color, edge: Color, gloss := 0.7, skin := 0) -> void:
	var n := form.size()
	var turn := -1.0 if Geometry2D.is_polygon_clockwise(form) else 1.0
	var outs := PackedVector2Array()
	var mids := PackedVector2Array()
	var inner := PackedVector2Array()
	for i in n:
		var d := (form[(i + 1) % n] - form[i]).normalized()
		outs.append(Vector2(d.y, -d.x) * turn)
	for i in n:
		var a := outs[(i + n - 1) % n]
		var mid := (a + outs[i]).normalized()
		mids.append(mid)
		inner.append(form[i] - mid * bevel / maxf(mid.dot(a), 0.45))
	var faces := Geometry2D.triangulate_polygon(form)
	var front := M.shade(c, gloss)
	var rim := M.shade(edge, gloss)
	var h := thick / 2.0
	for z: float in [1.0, -1.0]:
		var start := b.points.size()
		for p in inner:
			b._add(Vector3(p.x, p.y, z * h), Vector3(0, 0, z), front, skin)
		for i in faces:
			b.corners.append(start + i)
	for i in n:
		var j := (i + 1) % n
		var ni := mids[i] if mids[i].dot(outs[i]) > 0.86 else outs[i]
		var nj := mids[j] if mids[j].dot(outs[i]) > 0.86 else outs[i]
		var levels := [[inner[i], inner[j], h, 0.7], [form[i], form[j], h - bevel, 0.35], [form[i], form[j], bevel - h, -0.35], [inner[i], inner[j], -h, -0.7]]
		var start := b.points.size()
		for level: Array in levels:
			b._add(Vector3(level[0].x, level[0].y, level[2]), Vector3(ni.x, ni.y, level[3]).normalized(), rim, skin)
			b._add(Vector3(level[1].x, level[1].y, level[2]), Vector3(nj.x, nj.y, level[3]).normalized(), rim, skin)
		for k in 3:
			var s := start + k * 2
			b.corners.append_array([s, s + 1, s + 2, s + 1, s + 3, s + 2])


## Ecken abrunden: jeder Durchgang schneidet sie ab.
static func _rund(form: PackedVector2Array, times := 2, cut := 0.22) -> PackedVector2Array:
	for k in times:
		var next := PackedVector2Array()
		for i in form.size():
			var a := form[i]
			var z := form[(i + 1) % form.size()]
			next.append(a.lerp(z, cut))
			next.append(a.lerp(z, 1.0 - cut))
		form = next
	return form


static func _stern(outer: float, inner: float, points_ := 5) -> PackedVector2Array:
	var form := PackedVector2Array()
	for i in points_ * 2:
		form.append(Vector2.from_angle(PI / 2 + PI * i / points_) * (outer if i % 2 == 0 else inner))
	return form


static func _zickzack(size: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Vector2 in [Vector2(0.10, 0.5), Vector2(-0.24, -0.04), Vector2(-0.03, -0.04), Vector2(-0.12, -0.5), Vector2(0.24, 0.10), Vector2(0.04, 0.10), Vector2(0.26, 0.5)]:
		out.append(p * size)
	return out


## Halbkugelige Nieten im Kreis
func _nieten(b: M, count: int, radius: float, y: float, size: float, c: Color, from := 0.0) -> void:
	for i in count:
		var a := TAU * (i + from) / count
		b.blob(Vector3(cos(a) * radius, y, sin(a) * radius), Vector3.ONE * size, c, M.LACK, 0.8, 0.0, 0, 0.3)


## Düsenflamme ab at, axis 0 längs +z und 1 längs -y des Modells: heller Kern, der nach unten orange und rot wird, dazu einzelne Zungen.
func _flamme(b: M, at: Vector3, radius: float, long: float, axis := 1.0, hot := Color("#fff3b0"), mid := Color("#ff9a1c"), cold := Color("#f0330c"), tongues := 5, speed := 26.0) -> void:
	var way := (b.place.basis.inverse() * (Vector3(0, -1, 0) if axis > 0.5 else Vector3(0, 0, 1))).normalized()
	if axis > 0.5:
		way = Vector3.DOWN
	var around := Basis(Quaternion(Vector3.UP, way))
	var tint := func(_u: float, t: float) -> Color:
		return hot.lerp(mid, smoothstep(0.12, 0.5, t)).lerp(cold, smoothstep(0.55, 0.95, t))
	# Kern mit welligem Querschnitt, der sich nach hinten verdreht
	_regt(b, 17, at, speed, 0.2, 0.0, axis)
	_an(b, Transform3D(around, at), func() -> void:
		b.grid(20, 18, func(u: float, v: float) -> Vector3:
			var a := TAU * u
			var r := radius * (0.8 + 0.45 * sin(v * PI * 0.85)) * pow(1.0 - v, 0.7) * (1.0 + 0.2 * v * sin(a * 3.0 + v * 7.0))
			return Vector3(cos(a) * r, v * long, sin(a) * r), hot, M.LACK, -1.0, tint))
	# Zungen lösen sich vom Kern und laufen spitz aus.
	for i in tongues:
		var a := TAU * i / tongues + 0.3
		var size := 0.66 + 0.3 * absf(sin(i * 2.3))
		_regt(b, 17, at, speed * 1.1, 0.26, i * 0.5 + 0.4, axis)
		_an(b, Transform3D(around, at), func() -> void:
			_rohr(b, _kurve(func(t: float) -> Vector3:
				var turn := a + t * 0.7
				return Vector3(cos(turn), 0, sin(turn)) * radius * (0.55 + 0.75 * sin(t * PI * 0.62)) + Vector3.UP * (0.06 + t * size) * long, 13),
				func(t: float) -> float: return radius * 0.6 * pow(maxf(0.0, 1.0 - t), 0.85) * smoothstep(-0.25, 0.4, t), 8,
				func(t: float) -> Color: return mid.lerp(cold, smoothstep(0.0, 0.8, t)), 0, -1.0, 2.0, [], false))
	_still(b)


static func _kurve(where: Callable, steps: int) -> PackedVector3Array:
	var way := PackedVector3Array()
	for i in steps + 1:
		way.append(where.call(float(i) / steps))
	return way


# --- Raketen ---

## Rumpf aufrecht: Heck bei -0.42, Spitze bei 0.62
static func _rumpf(t: float) -> Vector2:
	var wide := sqrt(maxf(0.0, 1.0 - pow(maxf(0.0, (t - 0.42) / 0.58), 2.2))) * lerpf(0.72, 1.0, smoothstep(0.0, 0.35, t))
	return Vector2(0.24 * wide, lerpf(-0.42, 0.62, t))


func _rakete(b: M, body: Color, stripe: Color, nose: Color, metal: Color, licks: Color, slim: float) -> void:
	var seams: Array[float] = [0.2, 0.47, 0.72]
	M.detail = 0.7
	_huelle(b, 56, 48, func(v: float) -> Vector2:
		var t := 1.0 - pow(1.0 - v, 1.25)
		var p := _rumpf(t)
		for s in seams:
			p.x -= 0.007 * (1.0 - smoothstep(0.0, 0.009, absf(t - s)))
		return Vector2(p.x * slim, p.y), func(_u: float, v: float) -> Color:
			var t := 1.0 - pow(1.0 - v, 1.25)
			for s in seams:
				if absf(t - s) < 0.006:
					return DUNKEL
			if t > 0.72:
				return nose
			return stripe if t > 0.5 and t < 0.56 else body, 0.95)
	# Aufgemalte Flammen züngeln vom Heck nach vorn: zwei hauchdünne Schichten, damit die Ränder scharf bleiben.
	for i in 8:
		var long := 0.45 if i % 2 == 0 else 0.33
		for layer_: Array in [[1.0, 0.002, stripe], [0.8, 0.0035, licks]]:
			b.grid(16, 6, func(u: float, v: float) -> Vector3:
				var t := lerpf(0.02, long * (1.0 if layer_[0] == 1.0 else 0.92), v)
				var wide: float = 0.4 * layer_[0] * pow(1.0 - v, 0.7) * (0.8 + 0.35 * sin(v * 5.0))
				var a: float = TAU * (i + 0.5) / 8.0 + (u - 0.5) * wide * 1.9 + 0.12 * sin(v * 4.5)
				var p := _rumpf(t)
				return Vector3(cos(a) * (p.x * slim + layer_[1]), p.y, sin(a) * (p.x * slim + layer_[1])), Color.WHITE, M.LACK, 0.95, func(_u: float, v: float) -> Color:
					return stripe if layer_[0] == 1.0 else Color("#ffdc50").lerp(licks, smoothstep(0.0, 0.7, v)))
	for s in seams:
		_nieten(b, 14, _rumpf(s - 0.02).x * slim, _rumpf(s - 0.02).y, 0.009, metal)
	b.ring(Vector3(0, _rumpf(0.725).y, 0), _rumpf(0.725).x * slim, 0.012, Vector3.UP, metal, M.LACK, 1.0, 44)
	b.ring(Vector3(0, -0.41, 0), 0.172 * slim, 0.016, Vector3.UP, metal, M.LACK, 1.0, 36)
	# Glocke der Düse mit Rippen, innen glüht sie
	_dreh(b, [Vector2(0.10, -0.40), Vector2(0.125, -0.42), Vector2(0.115, -0.46), Vector2(0.15, -0.50), Vector2(0.19, -0.565), Vector2(0.2, -0.575), Vector2(0.185, -0.575), Vector2(0.14, -0.5), Vector2(0.1, -0.46)], 32, metal, 0.9)
	_dreh(b, [Vector2(0.0, -0.47), Vector2(0.135, -0.5)], 20, Color("#ff7a1e"), -1.0)
	for i in 2:
		b.ring(Vector3(0, -0.475 - i * 0.04, 0), 0.137 + i * 0.027, 0.007, Vector3.UP, metal.darkened(0.25), M.LACK, 0.8, 28)
	# Leitwerk: drei Flossen mit Metallkante und Steuerdüse
	var fin := _rund(PackedVector2Array([Vector2(0.14, 0.06), Vector2(0.25, -0.02), Vector2(0.43, -0.29), Vector2(0.455, -0.55), Vector2(0.38, -0.52), Vector2(0.3, -0.41), Vector2(0.13, -0.38)]), 2, 0.16)
	var trim := _rund(PackedVector2Array([Vector2(0.35, -0.21), Vector2(0.445, -0.31), Vector2(0.475, -0.57), Vector2(0.415, -0.55)]), 2, 0.2)
	for i in 3:
		_an(b, Transform3D(Basis(Vector3.UP, TAU * i / 3.0 - PI / 2), Vector3.ZERO), func() -> void:
			_platte(b, fin, 0.05, 0.014, body.darkened(0.1), stripe, 0.9)
			_platte(b, trim, 0.062, 0.012, stripe, metal, 0.9)
			b.rod(Vector3(0.462, -0.6, 0), Vector3(0.462, -0.34, 0), 0.024, 0.017, metal, M.LACK, 0.9, 12)
			b.blob(Vector3(0.462, -0.335, 0), Vector3(0.017, 0.03, 0.017), licks, M.LACK, 0.9, 0.0, 0, 0.4)
			for k in 3:
				b.blob(Vector3(0.2 + k * 0.05, -0.12 - k * 0.075, 0), Vector3(0.011, 0.011, 0.033), metal, M.LACK, 0.9, 0.0, 0, 0.3))
	# Bullaugen an den Seiten, oben eine Glaskanzel, dazwischen Leitungen
	for side: float in [-1.0, 1.0]:
		_an(b, Toon.at(side * 0.212 * slim, 0.15, 0.06, Vector3(0, 0, -side * PI / 2)), func() -> void:
			b.ring(Vector3.ZERO, 0.066, 0.016, Vector3.UP, metal, M.LACK, 1.0, 26)
			b.blob(Vector3.ZERO, Vector3(0.058, 0.03, 0.058), Color("#2c9ee0"), M.LACK, 1.0, 0.0, 0, 0.7, func(u: float, v: float) -> Color:
				return Color("#1d6fb8").lerp(Color("#a5ecff"), smoothstep(0.6, 1.0, v) * (0.5 + 0.5 * sin(u * TAU))))
			_nieten(b, 8, 0.066, 0.016, 0.006, metal.darkened(0.3)))
		_rohr(b, _kurve(func(t: float) -> Vector3:
			var p := _rumpf(lerpf(0.06, 0.66, t))
			var a := PI / 2 + side * (0.75 + 0.12 * sin(t * PI))
			return Vector3(cos(a) * (p.x * slim + 0.012), p.y, sin(a) * (p.x * slim + 0.012)), 18), func(_t: float) -> float: return 0.012, 8, func(_t: float) -> Color: return metal, 0, 0.95)
	b.blob(Vector3(0, 0.17, 0.2 * slim), Vector3(0.082, 0.14, 0.085), Color("#2c9ee0"), M.LACK, 1.0, 0.0, 0, 1.0, func(_u: float, v: float) -> Color:
		return Color("#175a9c").lerp(Color("#8fe4ff"), smoothstep(0.35, 0.95, v)))
	b.ring(Vector3(0, 0.17, 0.212 * slim), 0.084, 0.012, Vector3.BACK, metal, M.LACK, 1.0, 30, Vector3(1.0, 1.0, 1.66))
	b.ring(Vector3(0, 0.17, 0.2 * slim), 0.085, 0.009, Vector3.UP, metal, M.LACK, 1.0, 26)


func m_rakete(b: M) -> void:
	b.place = Toon.at(0, 0, 0, VORN)
	_rakete(b, ROT, CREME, CREME, MESSING, Color("#ff9a1c"), 1.0)
	b.rod(Vector3(0, 0.6, 0), Vector3(0, 0.665, 0), 0.02, 0.008, MESSING, M.LACK, 1.0, 12)
	b.blob(Vector3(0, 0.675, 0), Vector3.ONE * 0.017, ROT, M.LACK, 1.0, 0.0, 0, 0.4)
	_flamme(b, Vector3(0, -0.52, 0), 0.125, 0.4, 0.0)


## Schlank und dunkel, mit kreisendem Suchkopf und Krone: die ist für den Ersten.
func m_homing(b: M) -> void:
	b.place = Toon.at(0, 0, 0, VORN)
	_rakete(b, Color("#2a2d3a"), Color("#d31c26"), Color("#3a3e4e"), STAHL, Color("#e02020"), 0.92)
	# Suchkopf: Auge in einem kreisenden Ring mit drei Fühlern
	_dreh(b, [Vector2(0.115, 0.53), Vector2(0.12, 0.56), Vector2(0.095, 0.61), Vector2(0.075, 0.62), Vector2(0.0, 0.6)], 30, CHROM, 1.0)
	b.blob(Vector3(0, 0.615, 0), Vector3(0.07, 0.055, 0.07), Color("#ff1a10"), M.LACK, -1.0, 0.0, 0, 0.9, func(_u: float, v: float) -> Color:
		return Color("#8a0505").lerp(Color("#ff3414"), smoothstep(0.55, 0.8, v)).lerp(Color("#fff0c0"), smoothstep(0.86, 0.95, v)))
	_regt(b, 3, Vector3.ZERO, 3.4)
	b.ring(Vector3(0, 0.6, 0), 0.105, 0.014, Vector3.UP, STAHL, M.LACK, 1.0, 34)
	for i in 3:
		_an(b, Transform3D(Basis(Vector3.UP, TAU * i / 3.0), Vector3.ZERO), func() -> void:
			b.box(Vector3(0.108, 0.6, 0), Vector3(0.05, 0.045, 0.06), DUNKEL, M.LACK, 0.7)
			b.rod(Vector3(0.112, 0.6, 0), Vector3(0.085, 0.69, 0), 0.011, 0.007, STAHL, M.LACK, 1.0, 8)
			b.blob(Vector3(0.084, 0.696, 0), Vector3.ONE * 0.014, Color("#ff4a28"), M.LACK, -1.0, 0.0, 0, 0.4))
	_still(b)
	# Warnlichter am Rumpf
	for i in 6:
		var a := TAU * (i + 0.5) / 6.0
		var p := _rumpf(0.64)
		_regt(b, 13, Vector3.ZERO, 7.0, 0.0, i * TAU / 3.0)
		b.blob(Vector3(cos(a) * p.x * 0.92, p.y, sin(a) * p.x * 0.92), Vector3.ONE * 0.016, Color("#ff3a20"), M.LACK, -1.0, 0.0, 0, 0.4)
	_still(b)
	# Krone auf dem Rücken, nach oben offen
	_an(b, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, -0.09, 0.2)), func() -> void:
		b.grid(8, 60, func(u: float, v: float) -> Vector3:
			var a := TAU * u
			var tip := pow(absf(cos(a * 2.5)), 3.0)
			var high := v * (0.07 + 0.13 * tip)
			var r := 0.125 + 0.03 * v + 0.012 * v * v * tip
			return Vector3(cos(a) * r, high, sin(a) * r), GOLD, M.LACK, 1.0)
		b.inside = true
		b.grid(8, 60, func(u: float, v: float) -> Vector3:
			var a := TAU * u
			var tip := pow(absf(cos(a * 2.5)), 3.0)
			var r := 0.113 + 0.03 * v + 0.012 * v * v * tip
			return Vector3(cos(a) * r, v * (0.07 + 0.13 * tip), sin(a) * r), GOLD.darkened(0.25), M.LACK, 0.8)
		b.inside = false
		b.ring(Vector3(0, 0.01, 0), 0.125, 0.016, Vector3.UP, GOLD, M.LACK, 1.0, 36)
		b.blob(Vector3(0, 0.01, 0), Vector3(0.115, 0.05, 0.115), Color("#7a1030"), M.STOFF, 0.0, 0.0, 0, 0.8)
		for i in 5:
			var a := TAU * i / 5.0
			var out := Vector3(cos(a), 0, sin(a))
			b.blob(out * 0.168 + Vector3.UP * 0.208, Vector3.ONE * 0.02, Color("#ff3048"), M.LACK, 1.0, 0.0, 0, 0.5)
			b.blob(out * 0.139 + Vector3.UP * 0.052, Vector3(0.018, 0.022, 0.018), Color("#38b6ff") if i % 2 else Color("#ff3048"), M.LACK, 1.0, 0.0, 0, 0.5)
			b.blob(out.rotated(Vector3.UP, PI / 5) * 0.137 + Vector3.UP * 0.04, Vector3.ONE * 0.012, CREME, M.LACK, 1.0, 0.0, 0, 0.4))
	_flamme(b, Vector3(0, -0.52, 0), 0.118, 0.4, 0.0, Color("#e8fbff"), Color("#ff7a28"), Color("#d8102c"), 6, 31.0)


# --- Turbo ---

func _turbo(b: M) -> void:
	var paint := Color("#ff9d14")
	M.detail = 0.65
	var before := b.points.size()
	_huelle(b, 40, 60, func(v: float) -> Vector2:
		# Flasche: Bauch unten, eingezogener Hals, runde Spitze
		var y := lerpf(-0.24, 0.44, 1.0 - pow(1.0 - v, 1.3))
		var r := 0.168 + 0.012 * sin((y + 0.24) * 5.0)
		if y > 0.17:
			r *= sqrt(maxf(0.0, 1.0 - pow((y - 0.17) / 0.27, 2.0)))
		if y < -0.18:
			r *= lerpf(0.86, 1.0, smoothstep(-0.24, -0.18, y))
		if absf(y - 0.17) < 0.007 or absf(y + 0.15) < 0.007:
			r -= 0.006
		return Vector2(r, y), func(u: float, v: float) -> Color:
			var y := lerpf(-0.24, 0.44, 1.0 - pow(1.0 - v, 1.3))
			if absf(y - 0.17) < 0.008 or absf(y + 0.15) < 0.008:
				return DUNKEL
			if y > 0.17:
				return ROT if y < 0.37 else CREME
			if y < -0.15:
				return Color("#d9620c")
			# schräge Rennstreifen
			var band := fposmod(u * 3.0, 1.0)
			return CREME if band > 0.84 or band > 0.64 and band < 0.72 else paint, 1.0)
	# Das Gitter verdrillen, dann laufen die Streifen schräg und bleiben scharf.
	for i in range(before, b.points.size()):
		var local := b.place.affine_inverse() * b.points[i]
		var twist := Basis(Vector3.UP, local.y * 4.0)
		b.points[i] = b.place * (twist * local)
		b.normals[i] = (b.place.basis.orthonormalized() * (twist * (b.place.basis.orthonormalized().inverse() * b.normals[i]))).normalized()
	b.ring(Vector3(0, 0.17, 0), 0.172, 0.014, Vector3.UP, CHROM, M.LACK, 1.0, 40)
	b.ring(Vector3(0, -0.15, 0), 0.172, 0.013, Vector3.UP, CHROM, M.LACK, 1.0, 40)
	_nieten(b, 12, 0.178, 0.145, 0.008, MESSING)
	b.rod(Vector3(0, 0.43, 0), Vector3(0, 0.475, 0), 0.02, 0.012, CHROM, M.LACK, 1.0, 12)
	# Druckanzeige vorn: Der Zeiger zittert im roten Bereich.
	_an(b, Toon.at(0, 0.03, 0.165, Vector3(PI / 2, 0, 0)), func() -> void:
		_dreh(b, [Vector2(0.092, -0.02), Vector2(0.095, 0.022), Vector2(0.082, 0.034), Vector2(0.074, 0.02), Vector2(0.0, 0.02)], 32, CHROM, 1.0, 0, func(_u: float, v: float) -> Color:
			return CHROM if v < 0.72 else Color("#fbf6e8"))
		for i in 9:
			var a := lerpf(-2.3, 2.3, i / 8.0)
			b.box(Vector3(sin(a) * 0.06, 0.0225, -cos(a) * 0.06), Vector3(0.006, 0.006, 0.018), Color("#e02818") if i > 5 else DUNKEL, M.LACK, 0.2, Vector3(0, -a, 0)))
	_regt(b, 6, Vector3(0, 0.03, 0.2), 5.0, 0.22, 0.0, 0.8)
	_an(b, Toon.at(0, 0.03, 0.193, Vector3(0, 0, -1.7)), func() -> void:
		b.rod(Vector3(0, -0.018, 0), Vector3(0, 0.058, 0), 0.007, 0.003, Color("#e02818"), M.LACK, 0.6, 8))
	_still(b)
	b.blob(Vector3(0, 0.03, 0.197), Vector3(0.012, 0.012, 0.008), DUNKEL, M.LACK, 0.9, 0.0, 0, 0.4)
	# Blitz auf der Rückseite
	_an(b, Toon.at(0, 0.01, -0.172), func() -> void:
		_platte(b, _kreis(0.088, 28), 0.03, 0.007, DUNKEL, CHROM, 0.9)
		_platte(b, _zickzack(0.135), 0.05, 0.007, Color("#ffd62e"), Color("#fff0a0"), 0.9))
	# Leitwerk
	var fin := _rund(PackedVector2Array([Vector2(0.13, 0.0), Vector2(0.21, -0.05), Vector2(0.295, -0.22), Vector2(0.305, -0.4), Vector2(0.25, -0.36), Vector2(0.2, -0.27), Vector2(0.12, -0.23)]), 2, 0.17)
	for i in 4:
		_an(b, Transform3D(Basis(Vector3.UP, TAU * i / 4.0 + PI / 4), Vector3.ZERO), func() -> void:
			_platte(b, fin, 0.036, 0.011, ROT, CREME, 0.95)
			b.rod(Vector3(0.302, -0.43, 0), Vector3(0.302, -0.24, 0), 0.019, 0.013, CREME, M.LACK, 0.95, 10)
			b.blob(Vector3(0.302, -0.235, 0), Vector3(0.013, 0.02, 0.013), ROT, M.LACK, 0.95, 0.0, 0, 0.35))
	_dreh(b, [Vector2(0.08, -0.22), Vector2(0.1, -0.25), Vector2(0.09, -0.28), Vector2(0.14, -0.345), Vector2(0.145, -0.355), Vector2(0.13, -0.355), Vector2(0.08, -0.28)], 28, CHROM, 1.0)
	_dreh(b, [Vector2(0.0, -0.29), Vector2(0.1, -0.3)], 18, Color("#ff8a1e"), -1.0)
	_flamme(b, Vector3(0, -0.31, 0), 0.092, 0.33, 1.0, Color("#dff6ff"), Color("#ffb02a"), Color("#f2420e"), 5, 29.0)


static func _kreis(radius: float, count: int) -> PackedVector2Array:
	var form := PackedVector2Array()
	for i in count:
		form.append(Vector2.from_angle(TAU * i / count) * radius)
	return form


func m_item_turbo(b: M) -> void:
	_turbo(b)


## So viele Raketen, wie noch Schübe übrig sind.
func _mehrere(b: M, spots: Array[Transform3D]) -> void:
	for spot in spots:
		b.place = spot
		_turbo(b)
	b.place = Transform3D.IDENTITY


func m_dreifach1(b: M) -> void:
	_mehrere(b, [Toon.at(0, 0, 0, Vector3.ZERO, Vector3.ONE * 0.8)])


func m_dreifach2(b: M) -> void:
	_mehrere(b, [Toon.at(-0.2, 0, 0, Vector3(0, 0, 0.18), Vector3.ONE * 0.72), Toon.at(0.2, 0, 0, Vector3(0, 0, -0.18), Vector3.ONE * 0.72)])


func m_dreifach3(b: M) -> void:
	_mehrere(b, [Toon.at(0, 0.12, -0.12, Vector3.ZERO, Vector3.ONE * 0.72), Toon.at(-0.27, -0.1, 0.12, Vector3(0, 0, 0.3), Vector3.ONE * 0.66), Toon.at(0.27, -0.1, 0.12, Vector3(0, 0, -0.3), Vector3.ONE * 0.66)])


# --- Regenbogen ---

func m_regenbogen(b: M) -> void:
	_regt(b, 20, Vector3(0, -0.22, 0), 2.6, 0.5)
	for i in 6:
		_rohr(b, _kurve(func(t: float) -> Vector3: return Vector3(cos(t * PI), sin(t * PI), 0) * (0.52 - i * 0.054) + Vector3(0, -0.22, 0), 56),
			func(_t: float) -> float: return 0.0315, 12, func(_t: float) -> Color: return BOGEN[i], 0, 1.0, 2.4, [], false)
	_still(b)
	# Goldene Fassung außen und innen
	for r: float in [0.558, 0.214]:
		_rohr(b, _kurve(func(t: float) -> Vector3: return Vector3(cos(t * PI), sin(t * PI), 0) * r + Vector3(0, -0.22, 0), 44), func(_t: float) -> float: return 0.011, 8, func(_t: float) -> Color: return GOLD, 0, 1.0, 2.0, [], false)
	for side: float in [-1.0, 1.0]:
		var puffs := [[0.0, 0.0, 0.0, 0.155], [0.14, -0.035, 0.03, 0.115], [-0.14, -0.03, -0.02, 0.12], [0.06, 0.09, 0.05, 0.105], [-0.07, 0.07, -0.05, 0.11], [0.02, -0.02, 0.13, 0.105], [-0.04, -0.03, -0.13, 0.105], [0.09, -0.05, -0.1, 0.09], [-0.1, -0.06, 0.1, 0.09]]
		for k in puffs.size():
			var puff: Array = puffs[k]
			var at := Vector3(side * (0.385 + puff[0]), -0.26 + puff[1], puff[2])
			_regt(b, 19, at, 1.8, 0.0045, k * 1.3 + side, 0.0)
			b.blob(at, Vector3(1.05, 0.92, 1.05) * puff[3], Color("#f6f8ff"), M.SCHNEE, 0.0, 0.05, k, 0.85, func(_u: float, v: float) -> Color:
				return Color("#b9c4ec").lerp(Color("#ffffff"), smoothstep(0.1, 0.7, v)))
	# Funkelnde Sterne rund um den Bogen
	for i in 9:
		var a := lerpf(0.25, PI - 0.25, i / 8.0)
		var at := Vector3(cos(a), sin(a), 0) * (0.62 + 0.035 * (i % 3)) + Vector3(0, -0.22, 0.07 * sin(i * 2.4))
		_regt(b, 10, at, 4.2, 0.75, i * 2.2)
		_an(b, Toon.at(at.x, at.y, at.z, Vector3(0, i * 0.7, i * 0.5)), func() -> void:
			_platte(b, _stern(0.034, 0.014, 4 if i % 2 else 5), 0.018, 0.005, Color("#fff2b0"), Color("#ffd23a"), -1.0))
	_still(b)


# --- Magnet ---

func m_item_magnet(b: M) -> void:
	var way := PackedVector3Array()
	for i in 6:
		way.append(Vector3(-0.235, lerpf(-0.27, 0.08, i / 5.0), 0))
	for i in range(1, 32):
		var a := PI - PI * i / 32.0
		way.append(Vector3(cos(a) * 0.235, 0.1 + sin(a) * 0.235, 0))
	for i in 6:
		way.append(Vector3(0.235, lerpf(0.08, -0.27, i / 5.0), 0))
	_rohr(b, way, func(_t: float) -> float: return 0.1, 24, func(_t: float) -> Color: return ROT, 0, 1.0, 4.0)
	# Feine Zierlinie rundum
	for z: float in [-1.0, 1.0]:
		var line := PackedVector3Array()
		for p in way:
			line.append(p + Vector3(0, 0, z * 0.0985))
		_rohr(b, line, func(_t: float) -> float: return 0.009, 6, func(_t: float) -> Color: return CREME, 0, 0.9)
	for side: float in [-1.0, 1.0]:
		var x := side * 0.235
		_rohr(b, PackedVector3Array([Vector3(x, -0.46, 0), Vector3(x, -0.45, 0), Vector3(x, -0.35, 0), Vector3(x, -0.29, 0), Vector3(x, -0.265, 0)]),
			func(t: float) -> float: return 0.093 if t < 0.1 else 0.105, 24, func(_t: float) -> Color: return CHROM, 0, 1.0, 4.5)
		_rohr(b, PackedVector3Array([Vector3(x, -0.275, 0), Vector3(x, -0.25, 0)]), func(_t: float) -> float: return 0.113, 24, func(_t: float) -> Color: return DUNKEL, 0, 0.8, 4.5)
		# Kupferwicklung
		_rohr(b, _kurve(func(t: float) -> Vector3:
			var a := t * TAU * 6.0
			var f := pow(pow(absf(cos(a)), 4.0) + pow(absf(sin(a)), 4.0), -0.25)
			return Vector3(x + cos(a) * 0.113 * f, lerpf(-0.235, -0.07, t), sin(a) * 0.113 * f), 144), func(_t: float) -> float: return 0.0145, 7, func(_t: float) -> Color: return Color("#b05a24"), 0, 1.0)
		b.ring(Vector3(x, -0.055, 0), 0.115, 0.012, Vector3.UP, MESSING, M.LACK, 1.0, 26)
	for z: float in [-1.0, 1.0]:
		_an(b, Toon.at(0, 0.335, z * 0.105), func() -> void:
			_platte(b, _kreis(0.078, 30), 0.026, 0.008, DUNKEL, GOLD, 1.0)
			_platte(b, _stern(0.064, 0.028), 0.05, 0.01, GOLD, Color("#ffe48a"), 1.0))
		for side: float in [-1.0, 1.0]:
			_an(b, Toon.at(side * 0.235, -0.36, z * 0.107), func() -> void:
				b.box(Vector3.ZERO, Vector3(0.085, 0.022, 0.014), ROT if side < 0 else Color("#2456c8"), M.LACK, 0.9)
				if side < 0:
					b.box(Vector3.ZERO, Vector3(0.022, 0.085, 0.014), ROT, M.LACK, 0.9))
	# Überspringende Funken zwischen den Polen
	for i in 4:
		var from := Vector3(-0.2 + 0.05 * (i % 2), -0.462, 0.05 * (i - 1.5) * 0.8)
		var to := Vector3(0.2 - 0.05 * (i / 2), -0.462, -0.04 * (i - 1.5))
		_rohr(b, _kurve(func(t: float) -> Vector3: return from.lerp(to, t) - Vector3(0, sin(t * PI) * (0.05 + 0.025 * i), 0), 12),
			func(t: float) -> float: return 0.0115 * (0.55 + 0.45 * sin(t * PI)), 5, func(t: float) -> Color: return Color("#6fd8ff").lerp(Color("#ffffff"), sin(t * PI)), 0, -1.0, 2.0, [18, 9.0, 0.045, float(i), 0.0])
	# Muttern und Späne werden angezogen.
	for i in 6:
		var x := (-1.0 if i % 2 else 1.0) * (0.17 + 0.05 * (i % 3))
		var at := Vector3(x, -0.66 - 0.02 * (i % 3), 0.05 * sin(i * 2.0))
		_regt(b, 11, at, 0.75, 0.2, i * 0.171)
		_an(b, Toon.at(at.x, at.y, at.z, Vector3(i, i * 1.7, i * 0.6)), func() -> void:
			if i % 2:
				_platte(b, _kreis(0.03, 6), 0.022, 0.005, STAHL, CHROM, 1.0)
				_platte(b, _kreis(0.014, 10), 0.024, 0.002, DUNKEL, DUNKEL, 0.4)
			else:
				b.rod(Vector3(0, -0.028, 0), Vector3(0, 0.024, 0), 0.008, 0.008, STAHL, M.LACK, 1.0, 8)
				_dreh(b, [Vector2(0, 0.02), Vector2(0.019, 0.02), Vector2(0.019, 0.034), Vector2(0, 0.034)], 6, STAHL, 1.0))
	_still(b)


# --- GPS ---

static func _route(z: float) -> float:
	return 0.13 * sin(z * TAU) + 0.05 * sin(z * TAU * 2.0 + 1.0)


## Schlichter Quader ohne Boden
func _haus(b: M, at: Vector3, size: Vector3, c: Color, turn: float) -> void:
	_an(b, Transform3D(Basis(Vector3.UP, turn), at), func() -> void:
		for n: Vector3 in [Vector3.UP, Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
			var side := Vector3.RIGHT if n.y != 0.0 or n.z != 0.0 else Vector3.BACK
			var up := n.cross(side)
			var start := b.points.size()
			for k: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				b._add((n + side * k.x + up * k.y) * size * 0.5 + Vector3.UP * size.y * 0.5, n, M.shade(c if n.y != 0.0 else c.darkened(0.25), 0.3), M.LACK)
			b.corners.append_array([start, start + 1, start + 2, start + 1, start + 3, start + 2]))


func m_gps(b: M) -> void:
	M.detail = 0.8
	# Gerät: rund, gummiert, mit Metallring und Tasten
	_dreh(b, [Vector2(0, -0.45), Vector2(0.4, -0.45), Vector2(0.45, -0.435), Vector2(0.475, -0.40), Vector2(0.475, -0.36), Vector2(0.455, -0.335)], 60, GUMMI, 0.35)
	for i in 30:
		var a := TAU * i / 30.0
		b.box(Vector3(cos(a), 0, sin(a)) * 0.474 + Vector3(0, -0.38, 0), Vector3(0.014, 0.045, 0.045), GUMMI.lightened(0.08), M.LACK, 0.3, Vector3(0, -a, 0))
	_dreh(b, [Vector2(0.462, -0.345), Vector2(0.468, -0.318), Vector2(0.448, -0.296), Vector2(0.415, -0.3), Vector2(0.398, -0.322)], 72, CHROM, 1.0)
	_dreh(b, [Vector2(0.4, -0.322), Vector2(0.0, -0.322)], 60, Color("#10202e"), 0.4)
	for i in 4:
		var a := TAU * i / 4.0
		_an(b, Transform3D(Basis(Vector3.UP, -a + PI / 2), Vector3(cos(a), 0, sin(a)) * 0.434 + Vector3(0, -0.292, 0)), func() -> void:
			b.box(Vector3.ZERO, Vector3(0.018, 0.012, 0.034), ROT if i == 3 else DUNKEL, M.LACK, 0.6))
	for i in 12:
		var a := TAU * (i + 0.5) / 12.0
		_regt(b, 13, Vector3.ZERO, 3.0, 0.0, -i * TAU / 12.0)
		b.blob(Vector3(cos(a) * 0.433, -0.294, sin(a) * 0.433), Vector3(0.011, 0.008, 0.011), Color("#46dcff"), M.LACK, -1.0, 0.0, 0, 0.35)
	# Karte: Muster mit Kästchenlänge 1, das unter dem Pfeil durchläuft. Außerhalb des Rands schiebt es der Shader zusammen.
	_regt(b, 14, Vector3(0, -0.318, 0), 0.3, 0.392)
	var strip := func(where: Callable, wide: float, y: float, c: Color, steps: int, shine: float) -> void:
		b.grid(steps, 1, func(u: float, v: float) -> Vector3:
			var p: Vector2 = where.call(v)
			var q: Vector2 = where.call(v + 0.001)
			var side := (q - p).normalized().orthogonal() * wide * (u - 0.5)
			return Vector3(p.x + side.x, y, p.y + side.y), c, M.LACK, shine)
	for k in range(-2, 1):
		var base := float(k)
		# Grünflächen, Wasser, Nebenstraßen, Häuser
		for patch: Array in [[-0.42, 0.2, 0.2, 0.26, "#2f8f4a"], [0.45, 0.72, 0.2, 0.2, "#37a052"], [0.38, 0.22, 0.15, 0.12, "#2f8f4a"], [-0.5, 0.75, 0.22, 0.16, "#1f6fd0"], [-0.36, 0.86, 0.14, 0.1, "#1f6fd0"]]:
			b.grid(3, 16, func(u: float, v: float) -> Vector3:
				var r := (1.0 - v) * (1.0 + 0.12 * sin(u * TAU * 3.0 + patch[0] * 9.0))
				return Vector3(patch[0] + cos(u * TAU) * patch[2] * r, -0.3165, base + patch[1] + sin(u * TAU) * patch[3] * r), Color(patch[4]), M.LACK, -1.0)
		for road: Array in [[0.12, 0.1], [0.4, -0.16], [0.63, 0.06], [0.9, -0.1]]:
			strip.call(func(v: float) -> Vector2: return Vector2(lerpf(-1.0, 1.0, v), base + road[0] + road[1] * lerpf(-1.0, 1.0, v)), 0.026, -0.3145, Color("#8fa6b8"), 26, -1.0)
		for road: Array in [[-0.3, 0.05], [0.31, -0.04]]:
			strip.call(func(v: float) -> Vector2: return Vector2(road[0] + road[1] * sin(v * TAU), base + v), 0.022, -0.3145, Color("#8fa6b8"), 26, -1.0)
		for house: Array in [[-0.17, 0.25, 0.05, 0.06], [-0.22, 0.52, 0.06, 0.09], [0.2, 0.5, 0.06, 0.07], [0.14, 0.02, 0.05, 0.05], [-0.2, 0.0, 0.045, 0.08], [0.21, 0.83, 0.05, 0.1], [0.42, 0.44, 0.06, 0.06], [-0.42, 0.5, 0.06, 0.05], [0.42, 0.97, 0.05, 0.08], [-0.13, 0.76, 0.05, 0.055]]:
			_haus(b, Vector3(house[0], -0.316, base + house[1]), Vector3(house[2], house[3], house[2] * 1.2), Color("#c9d8e6"), house[1] * 4.0)
		# Die Route selbst: breit und leuchtend, mit heller Mitte
		strip.call(func(v: float) -> Vector2: return Vector2(_route(base + v), base + v), 0.078, -0.3125, Color("#0a62b8"), 48, -1.0)
		strip.call(func(v: float) -> Vector2: return Vector2(_route(base + v), base + v), 0.052, -0.311, Color("#35d6ff"), 48, -1.0)
	# Pfeil in der Mitte, darunter ein atmender Ring
	_regt(b, 10, Vector3(0, -0.3, 0), 4.0, 0.16)
	b.ring(Vector3(0, -0.302, 0), 0.105, 0.008, Vector3.UP, Color("#ffffff"), M.LACK, -1.0, 36)
	_regt(b, 7, Vector3.ZERO, 4.0, 0.008)
	_an(b, Toon.at(0, -0.262, 0.0, Vector3(-PI / 2 + 0.12, 0, 0)), func() -> void:
		var arrow := _rund(PackedVector2Array([Vector2(0, 0.105), Vector2(0.08, -0.085), Vector2(0, -0.045), Vector2(-0.08, -0.085)]), 2, 0.12)
		_platte(b, arrow, 0.04, 0.013, Color("#ff5a1e"), Color("#ffe2c0"), 1.0))
	# Zielnadel schwebt darüber
	_regt(b, 7, Vector3.ZERO, 2.4, 0.03)
	_huelle(b, 44, 44, func(v: float) -> Vector2:
		var turn := lerpf(-PI / 2, PI / 2, v)
		var wide := cos(turn)
		var high := sin(turn)
		if high < -0.35:
			var t := inverse_lerp(-0.35, -1.0, high)
			wide = lerpf(sqrt(1.0 - 0.35 * 0.35), 0.0, pow(t, 0.92))
			high = lerpf(-0.35, -1.75, t)
		return Vector2(wide * 0.225, 0.27 + high * 0.225), func(_u: float, v: float) -> Color:
			return Color("#a8121c").lerp(Color("#ec2430"), smoothstep(0.1, 0.6, v)), 1.0)
	for z: float in [-1.0, 1.0]:
		_an(b, Toon.at(0, 0.28, z * 0.168, Vector3(z * PI / 2, 0, 0)), func() -> void:
			_dreh(b, [Vector2(0.128, -0.03), Vector2(0.13, 0.03), Vector2(0.112, 0.042), Vector2(0.1, 0.034), Vector2(0.06, 0.056), Vector2(0.0, 0.064)], 34, CREME, 1.0, 0, func(_u: float, v: float) -> Color:
				return CHROM if v < 0.6 else Color("#ffffff"))
			b.blob(Vector3(0, 0.058, 0), Vector3(0.05, 0.016, 0.05), Color("#35d6ff"), M.LACK, -1.0, 0.0, 0, 0.6))
	_still(b)


# --- Bowlingkugel ---

func m_bowling(b: M) -> void:
	var swirl := FastNoiseLite.new()
	swirl.seed = 5
	swirl.frequency = 0.3
	swirl.fractal_octaves = 2
	var holes: Array[Vector3] = [Vector3(-0.2, 0.9, 0.16).normalized(), Vector3(0.2, 0.9, 0.16).normalized(), Vector3(0.0, 0.86, -0.36).normalized()]
	var dir_of := func(u: float, v: float) -> Vector3:
		var a := TAU * u
		var c := PI * (v - 0.5)
		return Vector3(cos(a) * cos(c), sin(c), sin(a) * cos(c))
	b.grid(70, 110, func(u: float, v: float) -> Vector3:
		var d: Vector3 = dir_of.call(u, v)
		var deep := 0.0
		for hole in holes:
			deep = maxf(deep, 1.0 - smoothstep(0.17, 0.215, d.angle_to(hole)))
		return d * (0.44 - 0.12 * deep), Color.WHITE, M.LACK, 1.0, func(u: float, v: float) -> Color:
			var d: Vector3 = dir_of.call(u, v)
			var warp := Vector3(swirl.get_noise_3dv(d * 1.4), swirl.get_noise_3dv(d * 1.4 + Vector3.ONE * 9.0), swirl.get_noise_3dv(d * 1.4 - Vector3.ONE * 7.0))
			var broad := swirl.get_noise_3dv(d * 1.3 + warp * 0.9)
			var vein := absf(swirl.get_noise_3dv(d * 1.9 + warp * 1.1 + Vector3(4, 0, 0)))
			var c := Color("#0d1550").lerp(Color("#3a1c9a"), smoothstep(-0.25, 0.3, broad)).lerp(Color("#0f63c4"), smoothstep(0.12, 0.45, broad))
			c = c.lerp(Color("#58d2ff"), (1.0 - smoothstep(0.02, 0.1, vein)) * 0.85)
			return c.lerp(Color("#f4fbff"), 1.0 - smoothstep(0.0, 0.035, vein)))
	for hole in holes:
		_an(b, Transform3D(Basis(Quaternion(Vector3.UP, hole)), hole * 0.4), func() -> void:
			_dreh(b, [Vector2(0.094, 0.02), Vector2(0.09, 0.038), Vector2(0.074, 0.047), Vector2(0.062, 0.04), Vector2(0.058, 0.0), Vector2(0.056, -0.09), Vector2(0.0, -0.095)], 30, CHROM, 1.0, 0, func(_u: float, v: float) -> Color:
				return Color("#8f9ce0") if v < 0.5 else Color("#07070d")))
	# Goldener Stern als Marke, vorn und hinten
	for z: float in [-1.0, 1.0]:
		_an(b, Toon.at(0, -0.02, z * 0.437), func() -> void:
			_platte(b, _kreis(0.105, 34), 0.016, 0.005, Color("#0b1040"), GOLD, 1.0)
			_platte(b, _stern(0.088, 0.038), 0.03, 0.008, GOLD, Color("#ffe48a"), 1.0))


# --- Dynamit ---

func m_dynamit(b: M) -> void:
	var lay := Toon.at(0, 0, 0, Vector3(0, 0, -0.5))
	var crease := FastNoiseLite.new()
	crease.frequency = 5.0
	b.place = lay
	var spots: Array[Vector3] = []
	for i in 3:
		var a := TAU * i / 3.0 + PI / 2
		spots.append(Vector3(cos(a), 0, sin(a)) * 0.122)
	for i in 3:
		var tall := 0.012 * (i - 1)
		_an(b, Transform3D(Basis(Vector3.UP, i * 1.1), spots[i] + Vector3.UP * tall), func() -> void:
			_huelle(b, 26, 34, func(v: float) -> Vector2:
				var y := lerpf(-0.41, 0.29, v)
				var end := smoothstep(0.0, 0.03, v) * smoothstep(1.0, 0.97, v)
				return Vector2(0.092 + 0.013 * end + 0.0025 * crease.get_noise_2d(y * 3.0, i * 7.0), y), func(u: float, v: float) -> Color:
					var worn := crease.get_noise_3d(cos(u * TAU) * 0.6, v * 3.0, sin(u * TAU) * 0.6 + i)
					return Color("#c81e18").lerp(Color("#8e0f10"), smoothstep(0.0, 0.5, worn)).lerp(Color("#e8503a"), smoothstep(0.1, 0.5, -worn) * 0.6), 0.45, M.LACK)
			# Deckel aus Wachspapier, nach innen gewölbt
			for end: float in [-1.0, 1.0]:
				var y := 0.29 if end > 0 else -0.41
				b.inside = end < 0
				b.grid(5, 30, func(u: float, v: float) -> Vector3:
					return Vector3(cos(u * TAU), 0, sin(u * TAU)) * 0.093 * (1.0 - v) + Vector3.UP * (y - end * 0.022 * sin(minf(v * 3.0, 1.0) * PI / 2)), Color("#d8b06a"), M.SAND, 0.0, func(_u: float, v: float) -> Color:
						return Color("#f0d6a0").lerp(Color("#a8783c"), smoothstep(0.1, 0.5, v)))
				b.inside = false)
	# Zwei Seile um das Bündel, je drei Schläge
	for y: float in [-0.29, 0.17]:
		for k in 3:
			_rohr(b, _kurve(func(t: float) -> Vector3:
				var a := t * TAU
				var out := Vector3(cos(a), 0, sin(a))
				var reach := 0.0
				for spot in spots:
					reach = maxf(reach, spot.dot(out))
				var side := Vector3(-sin(a), 0, cos(a))
				var shift := 0.0
				for spot in spots:
					if is_equal_approx(spot.dot(out), reach):
						shift = spot.dot(side)
				return out * (reach + 0.118) + side * shift * 0.75 + Vector3.UP * (y + (k - 1) * 0.027 + 0.006 * sin(a * 2.0 + k)), 60),
				func(t: float) -> float: return 0.0145 + 0.002 * sin(t * 260.0), 7, func(t: float) -> Color: return Color("#c49a5e").lerp(Color("#8a6436"), 0.5 + 0.5 * sin(t * 260.0)), M.STOFF, 0.0, 2.0, [], false)
	# Schilder vorn und hinten
	for face: float in [1.0, -1.0]:
		_an(b, Transform3D(Basis(Vector3.UP, 0.0 if face > 0 else PI), Vector3(0, -0.06, 0.232 if face > 0 else -0.172)), func() -> void:
			if face > 0:
				b.place = b.place * Transform3D(Basis.from_scale(Vector3(0.7, 0.7, 1.0)), Vector3.ZERO)
			_platte(b, _rund(PackedVector2Array([Vector2(-0.17, -0.09), Vector2(0.17, -0.085), Vector2(0.168, 0.09), Vector2(-0.172, 0.085)]), 2, 0.08), 0.016, 0.005, CREME, Color("#c8a872"), 0.25)
			var ink := Color("#241a1a")
			for t_x: float in [-0.105, 0.105]:
				b.box(Vector3(t_x, 0.045, 0.01), Vector3(0.078, 0.022, 0.012), ink, M.LACK, 0.3)
				b.box(Vector3(t_x, -0.005, 0.01), Vector3(0.024, 0.09, 0.012), ink, M.LACK, 0.3)
			for n_x: float in [-0.028, 0.028]:
				b.box(Vector3(n_x, 0.003, 0.01), Vector3(0.018, 0.106, 0.012), ink, M.LACK, 0.3)
			b.box(Vector3(0, 0.003, 0.01), Vector3(0.018, 0.112, 0.012), ink, M.LACK, 0.3, Vector3(0, 0, 0.42)))
	# Zündkapsel und die Lunte, die abbrennt
	b.rod(Vector3(0, 0.27, 0), Vector3(0, 0.325, 0), 0.03, 0.024, MESSING, M.LACK, 1.0, 14)
	b.place = Transform3D.IDENTITY
	_rohr(b, _kurve(func(t: float) -> Vector3: return ItemShapes.lunte(t), 40), func(t: float) -> float: return 0.0165 + 0.0025 * sin(t * 170.0), 8,
		func(t: float) -> Color: return Color("#e0cda0").lerp(Color("#8c7a56"), 0.5 + 0.5 * sin(t * 170.0)), M.STOFF, 0.0, 2.0, [15, 1.0, 0.0, 0.0, 0.0])
	var tip := ItemShapes.lunte(1.0)
	_regt(b, 16, tip, 1.0, 0.0, 0.0)
	b.blob(tip, Vector3.ONE * 0.034, Color("#fff6d0"), M.LACK, -1.0, 0.0, 0, 0.5)
	for i in 14:
		var out := Vector3(sin(i * 2.4), cos(i * 1.7), sin(i * 4.1)).normalized()
		_regt(b, 16, tip, 1.0, 0.0, float(i % 3))
		b.rod(tip + out * 0.02, tip + out * (0.1 + 0.05 * (i % 3)), 0.0085, 0.001, Color("#ffd257") if i % 2 else Color("#ff8a22"), M.LACK, -1.0, 6)
	for i in 10:
		_regt(b, 26, tip, 2.2 + 0.4 * (i % 4), 0.2 + 0.03 * (i % 3), i * 0.37)
		b.blob(tip, Vector3.ONE * 0.011, Color("#ffcf4a") if i % 2 else Color("#ff7a1c"), M.LACK, -1.0, 0.0, 0, 0.3)
	_still(b)


# --- Schutzblase ---

## Sechsecke rund um eine Kugel: Ecken eines unterteilten Zwanzigflächners, verbunden zu seinem Gegenstück.
static func _waben(steps: int) -> Array:
	var g := (1.0 + sqrt(5.0)) / 2.0
	var v: Array[Vector3] = [Vector3(-1, g, 0), Vector3(1, g, 0), Vector3(-1, -g, 0), Vector3(1, -g, 0), Vector3(0, -1, g), Vector3(0, 1, g), Vector3(0, -1, -g), Vector3(0, 1, -g), Vector3(g, 0, -1), Vector3(g, 0, 1), Vector3(-g, 0, -1), Vector3(-g, 0, 1)]
	var faces := [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8], [3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
	var around: Dictionary[Vector3i, Array] = {}
	var where: Dictionary[Vector3i, Vector3] = {}
	for face: Array in faces:
		var a := v[face[0]]
		var b_ := v[face[1]]
		var c := v[face[2]]
		var at := func(i: int, j: int) -> Vector3: return (a + (b_ - a) * i / steps + (c - a) * j / steps).normalized()
		for i in steps:
			for j in steps - i:
				var tris := [[at.call(i, j), at.call(i + 1, j), at.call(i, j + 1)]]
				if i + j < steps - 1:
					tris.append([at.call(i + 1, j), at.call(i + 1, j + 1), at.call(i, j + 1)])
				for tri: Array in tris:
					var mid: Vector3 = (tri[0] + tri[1] + tri[2]).normalized()
					for p: Vector3 in tri:
						var key := Vector3i((p * 1000.0).round())
						if not around.has(key):
							around[key] = []
							where[key] = p
						around[key].append(mid)
	var cells := []
	for key in around:
		var m := where[key]
		var side := m.cross(Vector3.UP if absf(m.y) < 0.9 else Vector3.RIGHT).normalized()
		var up := side.cross(m)
		var corners_: Array = around[key]
		corners_.sort_custom(func(p: Vector3, q: Vector3) -> bool: return atan2(p.dot(up), p.dot(side)) < atan2(q.dot(up), q.dot(side)))
		cells.append([m, corners_])
	return cells


## Leuchtender Rahmen je Wabe, von innen und außen sichtbar. Jede bewegt sich für sich.
func _huellen_waben(b: M, steps: int, radius: float, outer: float, inner: float, high: float, c: Color, lift: float) -> void:
	for cell: Array in _waben(steps):
		var m: Vector3 = cell[0]
		var ring_: Array = cell[1]
		var n := ring_.size()
		_regt(b, 22, m * radius, 1.0, lift)
		for i in n:
			var p: Vector3 = ring_[i]
			var q: Vector3 = ring_[(i + 1) % n]
			var at := func(k: Vector3, f: float, h: float) -> Vector3: return m.lerp(k, f).normalized() * (radius + h)
			var out := ((p + q) * 0.5 - m).normalized()
			var mid := (outer + inner) / 2
			for strip: Array in [[outer, 0.0, mid, high, (out + m * 1.2).normalized()], [mid, high, inner, 0.0, (m * 1.2 - out).normalized()], [outer, 0.0, inner, 0.0, -m]]:
				var start := b.points.size()
				for corner: Array in [[p, strip[0], strip[1]], [q, strip[0], strip[1]], [p, strip[2], strip[3]], [q, strip[2], strip[3]]]:
					b._add(at.call(corner[0], corner[1], corner[2]), strip[4], M.shade(c, -1.0), M.LACK)
				b.corners.append_array([start, start + 1, start + 2, start + 1, start + 3, start + 2])
	_still(b)


func m_schild(b: M) -> void:
	_huellen_waben(b, 3, 1.0, 0.95, 0.85, 0.012, Color("#30b8ff"), 0.03)


## Dieselbe Hülle für das eigene Kart: hauchdünne Stege, damit die Strecke frei bleibt
func m_schild_innen(b: M) -> void:
	_huellen_waben(b, 3, 1.0, 0.945, 0.917, 0.005, Color("#58c8ff"), 0.02)


func m_item_blase(b: M) -> void:
	_huellen_waben(b, 2, 0.42, 0.97, 0.875, 0.013, Color("#30b8ff"), 0.018)
	# Wappenschild im Inneren
	var shape := PackedVector2Array()
	for i in 15:
		var t := i / 14.0
		shape.append(Vector2(lerpf(-0.17, 0.17, t), 0.17 - 0.028 * sin(t * TAU) * signf(t - 0.5) - 0.02 * (1.0 - absf(t - 0.5) * 2.0)))
	for i in range(1, 12):
		var t := i / 12.0
		shape.append(Vector2(0.17 * pow(cos(t * PI / 2), 0.7), 0.17 - 0.44 * pow(t, 0.95)))
	shape.append(Vector2(0, -0.275))
	for i in range(11, 0, -1):
		var t := i / 12.0
		shape.append(Vector2(-0.17 * pow(cos(t * PI / 2), 0.7), 0.17 - 0.44 * pow(t, 0.95)))
	var small := PackedVector2Array()
	for p in shape:
		small.append(Vector2(p.x, p.y + 0.04) * 0.8 + Vector2(0, -0.032))
	_regt(b, 7, Vector3.ZERO, 2.2, 0.018)
	_platte(b, shape, 0.07, 0.024, GOLD, GOLD, 1.0)
	_platte(b, small, 0.1, 0.022, Color("#1f5fd8"), Color("#8fd0ff"), 1.0)
	_an(b, Toon.at(0, -0.01, 0), func() -> void: _platte(b, _stern(0.092, 0.04), 0.135, 0.013, Color("#ffe9a0"), GOLD, 1.0))
	for z: float in [-1.0, 1.0]:
		for i in 7:
			var t := i / 6.0
			var p := Vector2(lerpf(-0.13, 0.13, t), 0.155 - 0.012 * (1.0 - absf(t - 0.5) * 2.0))
			b.blob(Vector3(p.x, p.y, z * 0.035), Vector3.ONE * 0.009, CHROM, M.LACK, 1.0, 0.0, 0, 0.3)
	# Zwei Lichter kreisen auf schrägen Bahnen.
	for i in 2:
		_regt(b, 2, Vector3.ZERO, 2.6 * (1.0 if i else -1.0), 0.0, i * 1.4)
		_rohr(b, _kurve(func(t: float) -> Vector3:
			var a := t * 2.2
			return Vector3(cos(a) * 0.47, (0.13 if i else -0.15) + 0.05 * sin(a), sin(a) * 0.47), 26), func(t: float) -> float: return 0.017 * pow(t, 1.4) + 0.0008, 7, func(t: float) -> Color: return Color("#3aa8ff").lerp(Color("#ffffff"), t), 0, -1.0)
		b.blob(Vector3(cos(2.2) * 0.47, (0.13 if i else -0.15) + 0.05 * sin(2.2), sin(2.2) * 0.47), Vector3.ONE * 0.03, Color("#ffffff"), M.LACK, -1.0, 0.0, 0, 0.5)
	_still(b)


# --- Gewitterwolke ---

func m_wolke(b: M) -> void:
	var puffs := [[0.0, 0.13, 0.0, 0.26], [0.25, 0.07, 0.04, 0.2], [-0.26, 0.06, -0.02, 0.21], [0.13, 0.27, -0.05, 0.18], [-0.13, 0.25, 0.06, 0.19], [0.41, 0.02, 0.0, 0.13], [-0.42, 0.01, 0.02, 0.14],
		[0.1, 0.06, 0.19, 0.17], [-0.12, 0.05, -0.19, 0.18], [0.02, 0.36, 0.02, 0.13], [0.27, 0.19, 0.08, 0.13], [-0.29, 0.18, 0.08, 0.13], [-0.15, 0.04, 0.2, 0.14], [0.2, 0.06, -0.17, 0.15], [0.33, 0.1, -0.1, 0.11], [-0.33, 0.1, -0.11, 0.11], [0.0, -0.02, 0.05, 0.19]]
	for i in puffs.size():
		var p: Array = puffs[i]
		var at := Vector3(p[0], p[1], p[2])
		_regt(b, 19, at, 1.5 + 0.13 * (i % 4), 0.0075, i * 1.9, 1.0)
		b.blob(at, Vector3(1.0, 0.9, 1.0) * p[3], Color.WHITE, M.SCHNEE, 0.0, 0.07, i, 0.95, func(_u: float, v: float) -> Color:
			var high: float = p[1] + (v - 0.5) * 2.0 * p[3]
			return Color("#34344c").lerp(Color("#6d6e92"), smoothstep(-0.08, 0.2, high)).lerp(Color("#a9abc8"), smoothstep(0.2, 0.5, high)))
	# Blitze zucken aus dem Bauch, einer bleibt immer stehen
	for bolt: Array in [[0.02, -0.33, 0.0, 0.62, -0.1, 0.85, 0.35, 3.1], [0.29, -0.24, 0.04, 0.42, 0.25, 0.3, 1.0, 2.3], [-0.29, -0.25, -0.04, 0.42, -0.35, 0.3, 1.0, 2.7]]:
		_regt(b, 27, Vector3(bolt[0], bolt[1] + bolt[3] * 0.4, bolt[2]), bolt[7], bolt[6], bolt[0] * 9.0 + 3.0, bolt[5])
		_an(b, Toon.at(bolt[0], bolt[1], bolt[2], Vector3(0, 0, bolt[4])), func() -> void:
			_platte(b, _zickzack(bolt[3]), 0.06, 0.012, Color("#ffe04a"), Color("#fff7c0"), -1.0))
	for i in 5:
		var a := TAU * i / 5.0
		var from := Vector3(cos(a) * 0.34, -0.03, sin(a) * 0.2)
		var to := Vector3(cos(a + 1.1) * 0.36, -0.05, sin(a + 1.1) * 0.21)
		_rohr(b, _kurve(func(t: float) -> Vector3: return from.lerp(to, t) + Vector3(0, -0.12 * sin(t * PI), 0), 10), func(t: float) -> float: return 0.009 * (0.5 + 0.5 * sin(t * PI)), 5,
			func(_t: float) -> Color: return Color("#cfc4ff"), 0, -1.0, 2.0, [18, 7.0, 0.04, float(i + 5), 0.0])
	for i in 12:
		var at := Vector3(sin(i * 2.7) * 0.36, -0.12, cos(i * 1.9) * 0.15)
		_regt(b, 11, at, 1.5 + 0.2 * (i % 3), -0.42, i * 0.31)
		b.blob(at, Vector3(0.011, 0.036, 0.011), Color("#8fc8ff"), M.LACK, 1.0, 0.0, 0, 0.35)
	_still(b)


# --- Ölfass ---

func m_oel(b: M) -> void:
	var tilt := Toon.at(0.03, 0.05, 0, Vector3(0, 0, 0.3))
	b.place = tilt
	var steel := Color("#2a5a78")
	var rows: Array[Vector2] = []
	for p: Vector2 in [Vector2(0.0, -0.36), Vector2(0.24, -0.36), Vector2(0.272, -0.352), Vector2(0.276, -0.335), Vector2(0.262, -0.315), Vector2(0.26, -0.15), Vector2(0.284, -0.125), Vector2(0.26, -0.1), Vector2(0.26, 0.1), Vector2(0.284, 0.125), Vector2(0.26, 0.15), Vector2(0.262, 0.3), Vector2(0.278, 0.32), Vector2(0.28, 0.345), Vector2(0.262, 0.358), Vector2(0.246, 0.345), Vector2(0.246, 0.2), Vector2(0.246, 0.12)]:
		rows.append(p)
	var worn := FastNoiseLite.new()
	worn.frequency = 3.5
	# Punkte verdichten, damit Streifen und Rost scharf genug sind
	var fine: Array[Vector2] = []
	for i in rows.size() - 1:
		var steps := maxi(1, ceili(rows[i].distance_to(rows[i + 1]) / 0.03))
		for k in steps:
			fine.append(rows[i].lerp(rows[i + 1], float(k) / steps))
	fine.append(rows[-1])
	b.grid(fine.size() - 1, 84, func(u: float, v: float) -> Vector3:
		var p := fine[roundi(v * (fine.size() - 1))]
		var a := u * TAU + p.y * 1.6   # verdrillt, damit die Warnstreifen schräg und scharf sind
		return Vector3(cos(a) * p.x, p.y, sin(a) * p.x), steel, M.LACK, 0.8, func(u: float, v: float) -> Color:
			var i := roundi(v * (fine.size() - 1))
			var p := fine[i]
			if i > fine.size() - 9:
				return Color("#15161c")
			var rust := worn.get_noise_3d(cos(u * TAU) * 0.5, p.y, sin(u * TAU) * 0.5)
			var c := steel
			if p.y > -0.3 and p.y < -0.17:
				c = Color("#ffc21e") if fposmod(roundf(u * 84.0) / 6.0, 1.0) < 0.49 else DUNKEL
			elif p.y > 0.3:
				c = STAHL
			return c.lerp(Color("#7a4322"), smoothstep(0.28, 0.45, rust) * 0.8))
	# Marke mit Tropfen, vorn und hinten
	var drop := PackedVector2Array()
	for i in 30:
		var a := TAU * i / 30.0
		var up := maxf(0.0, sin(a))
		drop.append(Vector2(cos(a) * 0.062 * (1.0 - 0.55 * up), sin(a) * 0.062 + pow(up, 5.0) * 0.06))
	for z: float in [-1.0, 1.0]:
		_an(b, Toon.at(0, 0.0, z * 0.263), func() -> void:
			_platte(b, _kreis(0.1, 32), 0.022, 0.007, CREME, CHROM, 0.8)
			_an(b, Toon.at(0, -0.018, 0), func() -> void: _platte(b, drop, 0.046, 0.008, Color("#15131c"), Color("#4a4460"), 1.0)))
	# Bügel und Spundloch
	for side: float in [-1.0, 1.0]:
		_an(b, Toon.at(0, 0.23, side * 0.262), func() -> void:
			b.box(Vector3.ZERO, Vector3(0.05, 0.06, 0.02), STAHL, M.LACK, 0.9)
			b.ring(Vector3(0, -0.05, side * 0.018), 0.045, 0.009, Vector3.BACK, CHROM, M.LACK, 1.0, 22))
	# Öl: Oberfläche schwappt im Fass, waagerecht zur Welt
	var black := Color("#0c0a14")
	b.place = Transform3D.IDENTITY
	var top := tilt * Vector3(0, 0.275, 0)
	_regt(b, 21, top, 3.1, 0.13, 0.0, 0.014)
	b.grid(12, 40, func(u: float, v: float) -> Vector3:
		var r := 0.243 * (1.0 - v)
		return top + Vector3(cos(u * TAU) * r * 1.03, 0, sin(u * TAU) * r), black, M.LACK, 1.0)
	# Es läuft über den tiefen Rand und tropft in eine Lache.
	_still(b)
	var lip := tilt * Vector3(-0.265, 0.355, 0)
	for i in 3:
		var z := (i - 1) * 0.085
		var long := [0.42, 0.62, 0.34][i] as float
		_rohr(b, _kurve(func(t: float) -> Vector3:
			var inner := tilt * Vector3(-0.235, 0.29, z)
			var over := lip + Vector3(-0.012, 0.004, z)
			if t < 0.3:
				return inner.lerp(over, t / 0.3)
			return over + (tilt.basis * Vector3(-0.012, -1, 0)) * (t - 0.3) / 0.7 * long * 0.9, 20), func(t: float) -> float: return (0.034 if i == 1 else 0.024) * (1.0 - 0.45 * t) + 0.012 * smoothstep(0.86, 1.0, t), 10, func(_t: float) -> Color: return black, 0, 1.0)
		var foot: Vector3 = lip + Vector3(-0.012, 0.004, z) + (tilt.basis * Vector3(-0.012, -1, 0)) * long * 0.9
		b.blob(foot, Vector3(0.026, 0.034, 0.026), black, M.LACK, 1.0, 0.0, 0, 0.5)
	for i in 5:
		var at := Vector3(-0.31 + 0.02 * (i % 3), -0.12, (i - 2) * 0.05)
		_regt(b, 11, at, 0.9 + 0.1 * (i % 2), -0.29, i * 0.23)
		b.blob(at, Vector3(0.017, 0.03, 0.017), black, M.LACK, 1.0, 0.0, 0, 0.45)
	_regt(b, 21, Vector3(-0.28, -0.43, 0), 2.2, 0.012, 1.0, 0.016)
	b.grid(8, 44, func(u: float, v: float) -> Vector3:
		var a := u * TAU
		var r := (0.3 + 0.035 * sin(a * 3.0) + 0.025 * sin(a * 5.0 + 1.0)) * (1.0 - v)
		return Vector3(-0.24 + cos(a) * r * 1.15, -0.445 + 0.03 * sin(minf(v * 4.0, 1.0) * PI / 2), sin(a) * r * 0.85), black, M.LACK, 1.0)
	_still(b)


# --- Wirkungen im Rennen ---

## Zwei Auspuffflammen nach +Z: weißblauer Kern, orange, rot. [Ort, Halbmesser, Länge]
func _auspuff(b: M, places: Array) -> void:
	for place: Array in places:
		_flamme(b, place[0], place[1], place[2], 0.0, Color("#e6f8ff"), Color("#ffac26"), Color("#f0400c"), 6, 34.0)
	_still(b)


func m_flammen(b: M) -> void:
	_auspuff(b, [[Vector3(-0.24, 0.515, 1.1), 0.1, 0.92], [Vector3(0.24, 0.515, 1.1), 0.1, 0.92]])


func m_flammen_rad(b: M) -> void:
	_auspuff(b, [[Vector3(-0.2, 0.435, 0.9), 0.085, 0.86], [Vector3(0.2, 0.435, 0.9), 0.085, 0.86]])


## Blitz von oben mit Ästen, einen Meter hoch, Fuß im Ursprung
func m_blitz(b: M) -> void:
	var main := func(t: float) -> Vector3:
		var k := t * 13.0
		return Vector3(sin(k * 2.7) * 0.085 + sin(k * 1.3 + 1.0) * 0.05, t, cos(k * 3.9) * 0.085) * Vector3(minf(1.0, t * 5.0), 1, minf(1.0, t * 5.0))
	_rohr(b, _kurve(main, 26), func(t: float) -> float: return 0.02 + 0.016 * t, 7, func(_t: float) -> Color: return Color("#fffdf0"), 0, -1.0, 2.0, [18, 26.0, 0.02, 1.0, 1.0])
	for i in 6:
		var from := 0.26 + i * 0.115
		var root: Vector3 = main.call(roundf(from * 26.0) / 26.0)
		var out := Vector3(cos(i * 2.4), -0.75, sin(i * 2.4)) * (0.16 + 0.04 * (i % 3))
		_rohr(b, _kurve(func(t: float) -> Vector3: return root + out * t + Vector3(sin(t * 17.0 + i), 0, cos(t * 13.0 + i)) * 0.03 * t, 9), func(t: float) -> float: return 0.015 * (1.0 - t) + 0.002, 5,
			func(t: float) -> Color: return Color("#fff8d8").lerp(Color("#9a86ff"), smoothstep(0.0, 0.7, t)), 0, -1.0, 2.0, [18, 21.0, 0.02, float(i + 2), 1.0])
	# Sternförmiger Einschlag am Boden
	for i in 9:
		var a := TAU * i / 9.0
		_rohr(b, _kurve(func(t: float) -> Vector3: return Vector3(cos(a + 0.35 * sin(t * 9.0 + i)), 0.012, sin(a + 0.35 * sin(t * 9.0 + i))) * Vector3(t, 1, t) * (0.42 + 0.12 * (i % 3)), 8), func(t: float) -> float: return 0.014 * (1.0 - t) + 0.001, 5,
			func(t: float) -> Color: return Color("#fffce0").lerp(Color("#8f7cff"), t), 0, -1.0, 2.0, [18, 24.0, 0.012, float(i + 9), 1.0])


## Reichweite der Gewitterwolke, Halbmesser 1: glimmende Linie, über die Entladungen laufen
func m_wolkenring(b: M) -> void:
	_rohr(b, _kurve(func(t: float) -> Vector3: return Vector3(cos(t * TAU), 0, sin(t * TAU)), 128), func(_t: float) -> float: return 0.0055, 5, func(t: float) -> Color: return Color("#8f7cf0").lerp(Color("#c8bcff"), 0.5 + 0.5 * sin(t * TAU * 12.0)), 0, -1.0, 2.0, [], false)
	for i in 18:
		var a := TAU * i / 18.0
		_rohr(b, _kurve(func(t: float) -> Vector3: return Vector3(cos(a + t * 0.36), 0.03 + 0.035 * sin(t * PI), sin(a + t * 0.36)), 12), func(t: float) -> float: return 0.0045 * (0.5 + 0.5 * sin(t * PI)), 4,
			func(_t: float) -> Color: return Color("#f0eaff"), 0, -1.0, 2.0, [18, 8.0, 0.03, float(i), 0.0])


## Ballen der Explosion. Die Werte je Ecke liest shaders/feuerball.gdshader.
func m_feuerball(b: M) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 19:
		var smoke := i > 11
		var y := rng.randf_range(-0.1, 0.95) if not smoke else rng.randf_range(0.2, 0.9)
		var a := i * 2.39996
		var out := Vector3(cos(a) * sqrt(1.0 - y * y * 0.8), y, sin(a) * sqrt(1.0 - y * y * 0.8)) * rng.randf_range(0.42, 0.62)
		if i == 0:
			out = Vector3(0, 0.12, 0)
		b._moving = true
		b.move_a = Color(out.x, out.y, out.z, 0.55 if i == 0 else rng.randf_range(0.3, 0.44))
		b.move_b = Color(rng.randf_range(0.08, 0.2) if smoke else rng.randf_range(0.0, 0.07), rng.randf_range(0.5, 1.0) if smoke else rng.randf_range(0.1, 0.35), rng.randf() * 6.0, rng.randf_range(0.6, 1.0) if smoke else rng.randf_range(0.0, 0.35))
		b.blob(Vector3.ZERO, Vector3.ONE, Color.WHITE, M.LACK, 0.0, 0.0, 0, 1.1)


func m_druckwelle(b: M) -> void:
	b.grid(4, 72, func(u: float, v: float) -> Vector3:
		return Vector3(cos(u * TAU), 0, sin(u * TAU)) * lerpf(0.5, 1.0, v), Color.WHITE, M.LACK)
	for i in b.uvs.size():
		b.uvs[i] = Vector2((b.points[i].length() - 0.5) * 2.0, 0)


# --- Boxhandschuh ---

## Weicher Verlauf durch Stützwerte, v von 0 bis 1.
static func _weich(list: Array, v: float) -> float:
	var f := clampf(v, 0.0, 1.0) * (list.size() - 1)
	var i := mini(int(f), list.size() - 2)
	return cubic_interpolate(list[i], list[i + 1], list[maxi(i - 1, 0)], list[mini(i + 2, list.size() - 1)], f - i)


## Oberfläche des Handschuhs: y nach vorn, z zum Handrücken. u rundum (0.25 = oben), v vom Handgelenk zur Spitze.
static func _faust_ort(u: float, v: float) -> Vector3:
	var y := _weich([0.13, 0.155, 0.19, 0.25, 0.32, 0.39, 0.45, 0.492, 0.516, 0.522], v)
	var a := TAU * u
	var x := cos(a)
	var z := sin(a)
	var f := pow(pow(absf(x), 2.4) + pow(absf(z), 2.4), -1.0 / 2.4)
	var wide := _weich([0.112, 0.118, 0.14, 0.172, 0.186, 0.186, 0.17, 0.135, 0.075, 0.0], v)
	var high := _weich([0.112, 0.12, 0.145, 0.175, 0.184, 0.18, 0.158, 0.118, 0.062, 0.0], v) if z > 0.0 else _weich([0.112, 0.114, 0.125, 0.15, 0.172, 0.178, 0.162, 0.125, 0.07, 0.0], v)
	# Falte, wo sich die Finger einrollen, und Fältchen am Handgelenk
	f *= 1.0 - 0.12 * exp(-pow((y - 0.3) / 0.017, 2.0)) * smoothstep(-0.25, -0.7, z)
	f *= 1.0 + 0.016 * sin(y * 210.0 + sin(a * 3.0) * 1.6) * smoothstep(0.23, 0.16, y)
	return Vector3(x * f * wide, y, z * f * high)


func m_faust_vorn(b: M) -> void:
	var leder := Color("#c4141a")
	var naht := Color("#7c0a10")
	_an(b, Toon.at(0, 0, 0, VORN), func() -> void:
		b.grid(46, 56, _faust_ort, leder, M.LACK, 0.85, func(u: float, v: float) -> Color:
			var p := _faust_ort(u, v)
			var fold := exp(-pow((p.y - 0.3) / 0.024, 2.0)) * smoothstep(-0.03, -0.1, p.z)
			return leder.lerp(Color("#e02a24"), smoothstep(0.0, 0.17, p.z)).lerp(naht, maxf(fold * 0.8, 0.5 * smoothstep(0.17, 0.14, p.y))))
		# Daumen liegt seitlich an
		var way := func(t: float) -> Vector3:
			return Vector3(_weich([-0.08, -0.16, -0.21, -0.217, -0.19, -0.145], t), _weich([0.15, 0.195, 0.255, 0.325, 0.39, 0.435], t), _weich([-0.02, -0.04, -0.05, -0.045, -0.035, -0.03], t))
		var skin := func(u: float, v: float) -> Vector3:
			var t := sin(v * PI / 2)
			var dir: Vector3 = (way.call(minf(t + 0.02, 1.0)) - way.call(maxf(t - 0.02, 0.0))).normalized()
			var side := dir.cross(Vector3.BACK).normalized()
			var thick := 0.059 * smoothstep(-0.5, 0.35, t) * sqrt(maxf(1.0 - pow(maxf(t - 0.74, 0.0) / 0.26, 2.0), 0.0))
			return way.call(t) + (side * cos(TAU * u) + side.cross(dir) * sin(TAU * u) * 1.08) * thick
		b.grid(30, 26, skin, leder, M.LACK, 0.85, func(u: float, _v: float) -> Color: return leder.lerp(Color("#e02a24"), 0.5 + 0.5 * sin(TAU * u)))
		# Paspel mit Stichen rund um die Faust, am Daumen und quer über den Handrücken
		var rand := func(t: float, off: float) -> Vector3:
			var v := 1.0 - absf(t * 2.0 - 1.0) * 0.88
			return _faust_ort(-0.02 + off if t < 0.5 else 0.52 - off, v) * Vector3(1.004, 1.0, 1.004)
		var quer := func(t: float, off: float) -> Vector3: return _faust_ort(0.02 + t * 0.46, 0.33 + off - 0.06 * sin(t * PI)) * Vector3(1.004, 1.0, 1.004)
		var daumen := func(t: float, off: float) -> Vector3: return skin.call(0.5 + off, 0.12 + t * 0.8)
		for line: Array in [[rand, 60, 0.011], [quer, 30, 0.013], [daumen, 24, 0.03]]:
			var at: Callable = line[0]
			_rohr(b, _kurve(func(t: float) -> Vector3: return at.call(t, 0.0), line[1]), func(_t: float) -> float: return 0.0052, 7, func(_t: float) -> Color: return naht, 0, 0.6)
			for side: float in [1.0, -1.0]:
				for i in line[1] / 2:
					var t: float = (i + 0.5) / (line[1] / 2.0)
					var step: float = 0.24 / line[1]
					if line[0] == rand and absf(t - 0.5) < 0.09:   # dort sitzt der Stern
						continue
					_rohr(b, PackedVector3Array([at.call(t - step, line[2] * side), at.call(t + step, line[2] * side)]), func(_t: float) -> float: return 0.0024, 4, func(_t: float) -> Color: return Color("#ffd9b8"), 0, 0.2)
		# Manschette aus Satin mit Band, Paspeln und dunklem Futter
		_dreh(b, [Vector2(0, 0.082), Vector2(0.096, 0.08), Vector2(0.1, 0.052), Vector2(0.113, 0.044), Vector2(0.128, 0.05), Vector2(0.134, 0.07), Vector2(0.134, 0.118), Vector2(0.127, 0.14), Vector2(0.1, 0.15)], 44, CREME, 0.5, 0, func(_u: float, v: float) -> Color:
			return Color("#2a1013") if v < 0.22 else Color("#fbf4e6"))
		_dreh(b, [Vector2(0.13, 0.072), Vector2(0.139, 0.075), Vector2(0.139, 0.115), Vector2(0.13, 0.118)], 44, Color("#1b45c8"), 0.5, 0, func(_u: float, v: float) -> Color:
			return Color("#ffb81c") if v < 0.35 or v > 0.65 else Color("#1b45c8"))
		b.ring(Vector3(0, 0.05, 0), 0.128, 0.0085, Vector3.UP, leder, M.LACK, 0.8, 40)
		b.ring(Vector3(0, 0.142, 0), 0.126, 0.0085, Vector3.UP, leder, M.LACK, 0.8, 40)
		# Schnürung an der Unterseite mit Schleife
		var ose := func(side: float, k: int) -> Vector3: return _faust_ort(0.75 + side * 0.045, 0.06 + k * 0.085) * Vector3(1.01, 1.0, 1.01)
		for k in 4:
			for side: float in [1.0, -1.0]:
				var spot: Vector3 = ose.call(side, k)
				b.ring(spot, 0.009, 0.0035, Vector3.BACK, GOLD, M.LACK, 0.9, 12)
				if k < 3:
					_rohr(b, PackedVector3Array([spot, (spot + ose.call(-side, k + 1)) / 2.0 + Vector3(0, 0, -0.008 - 0.004 * side), ose.call(-side, k + 1)]), func(_t: float) -> float: return 0.0052, 7, func(_t: float) -> Color: return Color("#fbf4e6"), 0, 0.3)
		for side: float in [1.0, -1.0]:
			_rohr(b, _kurve(func(t: float) -> Vector3: return Vector3(side * 0.062 * sin(t * PI), 0.135 - 0.03 * sin(t * TAU), -0.142 - 0.012 * sin(t * PI)), 18), func(_t: float) -> float: return 0.0055, 7, func(_t: float) -> Color: return Color("#fbf4e6"), 0, 0.3)
			_rohr(b, _kurve(func(t: float) -> Vector3: return Vector3(side * (0.05 * t), 0.135 - 0.06 * t * t, -0.142 - 0.02 * sin(t * PI)), 8), func(_t: float) -> float: return 0.005, 7, func(t: float) -> Color: return Color("#fbf4e6") if t < 0.85 else GOLD, 0, 0.3)
		b.blob(Vector3(0, 0.135, -0.145), Vector3(0.012, 0.012, 0.01), Color("#fbf4e6"), M.LACK, 0.3)
		# Goldener Stern vorn und auf dem Handrücken
		for spot: Transform3D in [Toon.at(0, 0.519, 0, VORN), Toon.at(0, 0.325, 0.183)]:
			_an(b, spot, func() -> void:
				_platte(b, _kreis(0.066, 34), 0.018, 0.005, Color("#fbf4e6"), Color("#ffb81c"), 0.7)
				_platte(b, _rund(_stern(0.056, 0.027), 1, 0.12), 0.034, 0.008, Color("#ffae00"), Color("#ffcf4a"), 1.0)))


## Feder des Boxhandschuhs, 1 lang nach -z. Sie wird im Spiel weit auseinandergezogen; der Shader (Art 28) hält den Draht dabei rund.
func m_feder(b: M) -> void:
	var turns := 13.0
	var steps := 260
	var sides := 7
	var first := b.points.size()
	for i in steps + 1:
		var t := float(i) / steps
		var a := TAU * turns * t
		var radius := 0.104 * (0.8 + 0.2 * smoothstep(0.0, 0.03, minf(t, 1.0 - t)))
		var at := Vector3(cos(a) * radius, sin(a) * radius, -t)
		var out := Vector3(cos(a), sin(a), 0)
		var up := Vector3(-sin(a) * TAU * turns * radius, cos(a) * TAU * turns * radius, -1.0).normalized().cross(out)
		for k in sides + 1:
			var w := TAU * k / sides
			_regt(b, 28, at, TAU * turns, 0.0125, w)
			var n := out * cos(w) + up * sin(w)
			b._add(at + n * 0.0125, n, M.shade(CHROM.lerp(Color("#5a6274"), 0.5 - 0.5 * cos(w)), 1.0), M.LACK)
	_still(b)
	for i in steps:
		for k in sides:
			var p := first + i * (sides + 1) + k
			var q := p + sides + 1
			b.corners.append_array([p, q, p + 1, p + 1, q, q + 1])


## Aufprall wie im Comic: drei gezackte Schichten
func m_pow(b: M) -> void:
	for layer_: Array in [[1.0, 0.62, 11, 0.07, "#c81410", "#ff5a2a", 0.0], [0.78, 0.5, 11, 0.12, "#ff9a14", "#ffc83a", 0.28], [0.5, 0.32, 9, 0.17, "#ffe85a", "#ffffff", 0.0]]:
		var form := PackedVector2Array()
		for i in layer_[2] * 2:
			var far: float = layer_[0] * (0.86 + 0.14 * sin(i * 5.3)) if i % 2 == 0 else layer_[1]
			form.append(Vector2.from_angle(PI * i / layer_[2] + layer_[6]) * far)
		_platte(b, form, layer_[3], 0.025, Color(layer_[4]), Color(layer_[5]), -1.0)


## Funke als Strich längs y, 1 lang
func m_bit_strich(b: M) -> void:
	b.grid(4, 5, func(u: float, v: float) -> Vector3:
		return Vector3(cos(u * TAU), 0, sin(u * TAU)) * 0.05 * sin(minf(v * 1.35, 1.0) * PI) * (1.0 - 0.3 * v) + Vector3.UP * (v - 0.5), Color.WHITE, M.LACK, -1.0)


## Derselbe Strich ohne eigenes Leuchten: Farbe und Deckkraft bestimmt das Material (Fahrtwind, Windschatten).
func m_strich(b: M) -> void:
	b.grid(6, 5, func(u: float, v: float) -> Vector3:
		return Vector3(cos(u * TAU), 0, sin(u * TAU)) * sin(minf(v * 1.6, 1.0 + (v - 0.625) * 0.0) * PI * (0.5 if v < 0.625 else 1.0 - 0.5 * (1.0 - v) / 0.375)) + Vector3.UP * (v - 0.5), Color.WHITE, M.LACK)


## Zugstrahl des Magneten, längs y von -0.5 bis 0.5: zwei Wendeln und springende Funken
func m_strahl(b: M) -> void:
	for i in 2:
		_regt(b, 2, Vector3.ZERO, 9.0, 0.0, i * PI)
		_rohr(b, _kurve(func(t: float) -> Vector3: return Vector3(cos(t * TAU * 5.0), 0, sin(t * TAU * 5.0)) * 0.13 * (0.25 + sin(t * PI)) + Vector3.UP * (t - 0.5), 70), func(_t: float) -> float: return 0.02, 5,
			func(t: float) -> Color: return Color("#ff5a6a").lerp(Color("#5ad8ff"), t if i == 0 else 1.0 - t), 0, -1.0, 2.0, [], false)
	for i in 3:
		_rohr(b, _kurve(func(t: float) -> Vector3: return Vector3(sin(i * 2.1) * 0.05, t - 0.5, cos(i * 2.1) * 0.05), 22), func(_t: float) -> float: return 0.014, 4,
			func(_t: float) -> Color: return Color("#eaf8ff"), 0, -1.0, 2.0, [18, 16.0, 0.09, float(i), 0.0])


## Wegpfeil auf der Straße, solange das GPS fährt
func m_wegpfeil(b: M) -> void:
	_an(b, Toon.at(0, 0, 0, Vector3(-PI / 2, 0, 0)), func() -> void:
		_platte(b, PackedVector2Array([Vector2(0, 1.9), Vector2(1.15, 0.0), Vector2(1.15, -1.0), Vector2(0, 0.8), Vector2(-1.15, -1.0), Vector2(-1.15, 0.0)]), 0.07, 0.05, Color("#22c4ff"), Color("#c8f4ff"), -1.0))


## Brocken, die bei einer Explosion davonfliegen
func m_bit_brocken(b: M) -> void:
	b.blob(Vector3.ZERO, Vector3(0.13, 0.09, 0.11), Color.WHITE, M.FELS, 0.0, 0.55, 4, 0.5)


## Splitter einer Itembox: gewölbte Scherbe mit Kante
func m_bit_splitter(b: M) -> void:
	_platte(b, _rund(PackedVector2Array([Vector2(-0.13, -0.09), Vector2(0.12, -0.12), Vector2(0.15, 0.05), Vector2(-0.02, 0.15)]), 2, 0.2), 0.085, 0.032, Color.WHITE, Color.WHITE, 0.8)


## Rauchballen, rundum gleich
func m_bit_rauch(b: M) -> void:
	for at: Vector3 in [Vector3.ZERO, Vector3(0.09, 0.04, 0.02), Vector3(-0.07, 0.06, 0.05), Vector3(0.0, -0.05, -0.08)]:
		b.blob(at, Vector3.ONE * (0.14 if at == Vector3.ZERO else 0.1), Color.WHITE, M.SCHNEE, 0.0, 0.0, 0, 0.55)


## Rauchschwade am Blickrand: länglich und stärker gebauscht als der kleine Ballen
func m_bit_qualm(b: M) -> void:
	for i in 13:
		var a := i * 2.39996
		var far := sqrt(i / 13.0)
		b.blob(Vector3(cos(a) * far * 0.24, sin(a) * far * 0.13, 0.05 * sin(i * 4.1)), Vector3(1.0, 0.92, 0.7) * lerpf(0.105, 0.05, far) * (0.85 + 0.3 * absf(sin(i * 2.7))), Color.WHITE, M.SCHNEE, 0.0, 0.0, 0, 0.5)


# --- Itemboxen ---
# Kantenlänge gut ein Meter, Mitte im Ursprung. Jede entsteht zweimal: fein für nah, grob (_lod) für fern.

## Quader mit echten Rundungen. tint bekommt den Ort, dent verschiebt ihn.
func _kasten(b: M, at: Vector3, h: Vector3, e: float, c: Color, gloss := 0.6, skin := 0, tint := Callable(), steps := 1, dent := Callable(), soft := 3) -> void:
	if _grob:
		soft = 1
	var cuts := func(half: float) -> PackedFloat32Array:
		var found := PackedFloat32Array([-half])
		for k in range(1, soft + 1):
			found.append(-half + e * k / soft)
		for k in range(1, steps + 1):
			found.append(lerpf(e - half, half - e, float(k) / steps))
		for k in range(1, soft + 1):
			found.append(half - e + e * k / soft)
		return found
	for d: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]:
		var u := Vector3.RIGHT if d.x == 0.0 else Vector3.BACK
		var w := u.cross(d)
		var cu: PackedFloat32Array = cuts.call(h.dot(u.abs()))
		var cw: PackedFloat32Array = cuts.call(h.dot(w.abs()))
		var n := cu.size() - 1
		var where := func(s: float, t: float) -> Vector3:
			var p := d * h.dot(d.abs()) + u * cu[roundi(s * n)] + w * cw[roundi(t * n)]
			var core := p.clamp(Vector3.ONE * e - h, h - Vector3.ONE * e)
			p = at + core + (p - core).normalized() * e
			return dent.call(p) if dent.is_valid() else p
		b.grid(n, n, where, c, skin, gloss, func(s: float, t: float) -> Color: return tint.call(where.call(s, t)) if tint.is_valid() else c)


## Fragezeichen mit dunkler Fassung, mittig in der Ebene z = 0, schaut nach +z
func _frage(b: M, size: float, c: Color, edge: Color, gloss := 0.7, edge_gloss := 0.4) -> void:
	var turn := PI * 0.3
	var way := _kurve(func(t: float) -> Vector3:
		if t < 0.7:
			var a := lerpf(PI * 1.05, -turn, t / 0.7)
			return Vector3(cos(a) * 0.17, 0.14 + sin(a) * 0.17, 0) * size
		var k := (t - 0.7) / 0.3
		var from := Vector3(cos(turn) * 0.17, 0.14 - sin(turn) * 0.17, 0)
		return from.lerp(Vector3(0.0, -0.055, 0), k).lerp(Vector3(0.0, -0.055, 0).lerp(Vector3(0, -0.16, 0), k), k) * size, 11 if _grob else 19)
	for layer_: Array in ([[0.062, 0.0, c, gloss, 5]] if _grob else [[0.086, -0.035, edge, edge_gloss, 6], [0.06, 0.018, c, gloss, 8]]):
		var line := PackedVector3Array()
		for p in way:
			line.append(p + Vector3(0, 0, layer_[1] * size))
		_rohr(b, line, func(t: float) -> float: return layer_[0] * size * sqrt(clampf(minf(t, 1.0 - t) * 14.0 + 0.05, 0.0, 1.0)), layer_[4], func(_t: float) -> Color: return layer_[2], 0, layer_[3])
		b.blob(Vector3(0, -0.285, layer_[1]) * size, Vector3.ONE * (layer_[0] + 0.012) * size, layer_[2], M.LACK, layer_[3], 0.0, 0, 0.45 if _grob else 0.55)


## Viermal rundum bauen, jeweils mit Blick nach +z
func _rundum(b: M, build: Callable, count := 4, from := 0.0) -> void:
	for i in count:
		_an(b, Transform3D(Basis(Vector3.UP, from + TAU * i / count), Vector3.ZERO), build)


func _ecken(size: Vector3) -> Array[Vector3]:
	var found: Array[Vector3] = []
	for i in 8:
		found.append(Vector3(size.x if i & 1 else -size.x, size.y if i & 2 else -size.y, size.z if i & 4 else -size.z))
	return found


## Polierter Goldstab. Die Spiegelstreifen sind aufgemalt, sonst sieht ein gerader Stab aus wie Holz.
func _goldstab(b: M, from: Vector3, to: Vector3, ra: float, rb: float) -> void:
	var up := (to - from).normalized()
	var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD).normalized()
	_an(b, Transform3D(Basis(side, up, side.cross(up)), from), func() -> void:
		b.grid(1, 8 if _grob else 20, func(u: float, v: float) -> Vector3: return Vector3(cos(TAU * u) * lerpf(ra, rb, v), v * from.distance_to(to), sin(TAU * u) * lerpf(ra, rb, v)), GOLD, M.LACK, 0.8, func(u: float, _v: float) -> Color:
			var wave := pow(0.5 + 0.5 * sin(u * TAU * 3.0 + 0.6), 1.6)
			return Color("#c8780a").lerp(Color("#ffb81c"), wave).lerp(Color("#fff2b0"), smoothstep(0.86, 1.0, wave))))


## Rahmen aus Stäben mit Ringen und Eckkugeln
func _rahmen(b: M, h: float, thick: float, knob: Color, knob_size: float, knob_gloss := 0.9) -> void:
	for axis in 3:
		for i in 4:
			var p := Vector3.ONE * h
			p[(axis + 1) % 3] *= -1.0 if i & 1 else 1.0
			p[(axis + 2) % 3] *= -1.0 if i & 2 else 1.0
			var q := p
			q[axis] = -h
			_goldstab(b, q, p, thick, thick)
			if not _grob:
				for t: float in [0.0, 1.0]:   # Muffe vor der Eckkugel
					var dir := (p - q).normalized() * (1.0 - t * 2.0)
					var from := q.lerp(p, t) + dir * knob_size * 0.8
					b.rod(from, from + dir * 0.06, thick * 1.42, thick * 1.25, Color("#c47a08"), M.LACK, 1.0, 12)
	for p in _ecken(Vector3.ONE * h):
		b.blob(p, Vector3.ONE * knob_size, knob, M.LACK, knob_gloss, 0.0, 0, 0.45 if _grob else 0.8)


## Haube aus Schnee oder Zuckerguss, läuft in Nasen über die Kante
func _haube(b: M, h: float, top: float, high: float, thick: float, drip: float, c: Color, skin: int, gloss: float, seed_ := 0.0) -> void:
	b.grid(6 if _grob else 13, 22 if _grob else 60, func(u: float, v: float) -> Vector3:
		var a := TAU * u
		var t := 1.0 - v
		var edge := pow(pow(absf(cos(a)), 7.0) + pow(absf(sin(a)), 7.0), -1.0 / 7.0) * h
		var nose := drip * (0.25 + 0.75 * pow(0.5 + 0.5 * sin(a * 7.0 + seed_), 2.0) * (0.6 + 0.4 * sin(a * 3.0 + seed_ * 2.0)))
		if t < 0.55:
			var k := t / 0.55
			return Vector3(cos(a) * edge * k, top + thick + high * (1.0 - k * k) + 0.012 * sin(a * 3.0 + k * 9.0) * k, sin(a) * edge * k)
		var k := (t - 0.55) / 0.45
		var out := thick * sin(minf(k * 1.25, 1.0) * PI) * 0.9 - (0.012 if k > 0.95 else 0.0)
		return Vector3(cos(a) * (edge + out), top + thick - (thick + nose) * smoothstep(0.0, 1.0, k), sin(a) * (edge + out)), c, skin, gloss)


## Schleifenband entlang eines Weges in der xy-Ebene
func _band(b: M, way: PackedVector3Array, wide: Callable, thin: float, c: Color, gloss: float) -> void:
	var n := way.size() - 1
	b.grid(n, 6 if _grob else 10, func(u: float, v: float) -> Vector3:
		var i := roundi(v * n)
		var dir := (way[mini(i + 1, n)] - way[maxi(i - 1, 0)]).normalized()
		var side := dir.cross(Vector3.BACK)
		var a := TAU * u
		return way[i] + Vector3.BACK * cos(a) * wide.call(v) + side * sin(a) * thin, c, M.LACK, gloss)


func k_box_standard(b: M) -> void:
	_kasten(b, Vector3.ZERO, Vector3.ONE * 0.47, 0.07, Color.WHITE, 0.9, 0, func(p: Vector3) -> Color:
		var wave := sin(p.x * 5.0 + p.z * 4.0 + sin(p.y * 6.0)) * 0.12
		return Color("#2a35d8").lerp(Color("#b43cf0"), clampf(p.y + 0.5 + wave, 0.0, 1.0)), 1 if _grob else 7)
	_rahmen(b, 0.485, 0.042, Color("#ff2f7a"), 0.088)
	_rundum(b, func() -> void:
		_an(b, Toon.at(0, 0.02, 0.5), func() -> void: _frage(b, 1.0, Color("#fff6dc"), Color("#3a1470"), 0.8)))
	if not _grob:
		for side: float in [1.0, -1.0]:
			_an(b, Toon.at(0, 0.48 * side, 0, Vector3(-PI / 2 * side, 0, 0)), func() -> void: _platte(b, _rund(_stern(0.27, 0.13), 1, 0.16), 0.06, 0.02, Color("#ffae00"), Color("#ffcf4a"), 0.9))


func k_box_geschenk(b: M) -> void:
	var paper := func(p: Vector3) -> Color: return Color("#cc1428").lerp(Color("#f03442"), clampf(p.y + 0.55, 0.0, 1.0))
	_kasten(b, Vector3(0, -0.09, 0), Vector3(0.47, 0.43, 0.47), 0.045, Color.WHITE, 0.55, 0, paper)
	_kasten(b, Vector3(0, 0.36, 0), Vector3(0.53, 0.115, 0.53), 0.045, Color.WHITE, 0.6, 0, func(p: Vector3) -> Color: return Color("#d01c30").lerp(Color("#ff4a55"), clampf((p.y - 0.25) * 4.0, 0.0, 1.0)))
	for turn: float in [0.0, PI / 2]:
		_an(b, Transform3D(Basis(Vector3.UP, turn), Vector3.ZERO), func() -> void:
			_kasten(b, Vector3(0, -0.09, 0), Vector3(0.095, 0.438, 0.482), 0.012, GOLD, 0.85, 0, Callable(), 1, Callable(), 1)
			_kasten(b, Vector3(0, 0.36, 0), Vector3(0.1, 0.123, 0.542), 0.014, Color("#f4b02c"), 0.85, 0, Callable(), 1, Callable(), 1))
	# Punkte auf dem Papier
	if not _grob:
		_rundum(b, func() -> void:
			for spot: Vector2 in [Vector2(-0.34, 0.12), Vector2(0.34, 0.12), Vector2(-0.33, -0.38), Vector2(0.33, -0.38), Vector2(-0.2, 0.17), Vector2(0.2, 0.17), Vector2(-0.38, -0.12), Vector2(0.38, -0.12)]:
				b.blob(Vector3(spot.x, spot.y, 0.468), Vector3(0.03, 0.03, 0.008), Color("#ffd97a"), M.LACK, 0.8, 0.0, 0, 0.3))
	# Medaillon mit Fragezeichen, auch am Boden: Die Box taumelt.
	var medal := func() -> void:
		_an(b, Toon.at(0, -0.1, 0.475, Vector3(PI / 2, 0, 0)), func() -> void:
			_dreh(b, [Vector2(0.27, -0.02), Vector2(0.27, 0.022), Vector2(0.24, 0.036), Vector2(0.225, 0.02), Vector2(0, 0.026)], 14 if _grob else 32, CREME, 0.6, 0, func(_u: float, v: float) -> Color: return GOLD if v < 0.62 else Color("#fff4dc")))
		_an(b, Toon.at(0, -0.09, 0.52), func() -> void: _frage(b, 0.72, Color("#e0202f"), Color("#7c0a18"), 0.8))
	_rundum(b, medal)
	_an(b, Toon.at(0, -0.05, 0.1, Vector3(PI / 2, 0, 0)), medal)
	# Schleife mit Schlaufen, Enden und Knoten
	for side: float in [1.0, -1.0]:
		for tilt: float in [0.35, -0.6]:
			_an(b, Transform3D(Basis(Vector3.UP, tilt), Vector3(0, 0.5, 0)), func() -> void:
				var long := 0.4 if tilt > 0.0 else 0.33
				_band(b, _kurve(func(t: float) -> Vector3:
					var a := t * TAU
					return Vector3(side * (1.0 - cos(a)) * long * 0.5, 0.05 + 0.15 * sin(a * side) * side + (1.0 - cos(a)) * 0.075, 0), 9 if _grob else 20),
					func(t: float) -> float: return 0.035 + 0.06 * sin(t * PI), 0.014, GOLD.lightened(0.1), 0.85))
		_an(b, Transform3D(Basis(Vector3.UP, 0.8), Vector3(0, 0.49, 0)), func() -> void:
			_band(b, _kurve(func(t: float) -> Vector3: return Vector3(side * t * 0.42, 0.03 + 0.035 * sin(t * 7.0) * (1.0 - t * 0.4), 0), 5 if _grob else 12), func(t: float) -> float: return 0.045 + 0.03 * t, 0.012, GOLD, 0.85))
	b.blob(Vector3(0, 0.555, 0), Vector3(0.075, 0.065, 0.075), Color("#ffc84a"), M.LACK, 0.9, 0.0, 0, 0.8)


func k_box_truhe(b: M) -> void:
	var wood := Color("#8a4a22")
	_kasten(b, Vector3(0, -0.2, 0), Vector3(0.52, 0.28, 0.39), 0.03, wood, 0.15, M.HOLZ, func(p: Vector3) -> Color: return wood.darkened(0.25 if absf(fposmod(p.y * 7.2, 1.0) - 0.5) > 0.42 else 0.1 * sin(floorf(p.y * 7.2) * 5.0) + 0.1), 1 if _grob else 10)
	# Gold quillt unter dem Deckel hervor
	b.blob(Vector3(0, 0.08, 0.02), Vector3(0.46, 0.13, 0.36), GOLD, M.LACK, -1.0, 0.1, 3, 0.7)
	if not _grob:
		for i in 11:
			var x := -0.42 + i * 0.084
			_an(b, Toon.at(x, 0.115 + 0.018 * sin(i * 2.4), 0.375, Vector3(PI / 2 - 0.5 + 0.35 * sin(i * 1.7), 0.3 * sin(i * 3.1), 0)), func() -> void:
				_dreh(b, [Vector2(0.0, -0.012), Vector2(0.055, -0.012), Vector2(0.055, 0.012), Vector2(0.042, 0.012), Vector2(0.036, 0.006), Vector2(0, 0.006)], 11, Color("#ffc53a"), 0.95))
	# Deckel, einen Spalt offen
	_an(b, Transform3D(Basis(Vector3.RIGHT, -0.26), Vector3(0, 0.1, -0.38)), func() -> void:
		var lid := func(size: float, half: float, c: Color, gloss: float, skin: int, cols: int) -> void:
			b.grid(1, cols, func(u: float, v: float) -> Vector3:
				var a := PI * (1.0 - u)
				return Vector3(lerpf(half, -half, v), sin(a) * 0.33 * size, 0.38 + cos(a) * 0.39 * size), c, skin, gloss, func(u: float, _v: float) -> Color: return c.darkened(0.12 * (0.5 + 0.5 * sin(floorf(u * 9.0) * 5.0))) if skin == M.HOLZ else c)
			for side: float in [1.0, -1.0]:
				var start := b.points.size()
				b._add(Vector3(half * side, 0, 0.38), Vector3.RIGHT * side, M.shade(c.darkened(0.1), gloss), skin)
				for i in cols + 1:
					var a := PI * i / cols
					b._add(Vector3(half * side, sin(a) * 0.33 * size, 0.38 + cos(a) * 0.39 * size), Vector3.RIGHT * side, M.shade(c.darkened(0.1), gloss), skin)
				for i in cols:
					b.corners.append_array([start, start + 1 + i, start + 2 + i] if side > 0.0 else [start, start + 2 + i, start + 1 + i])
		lid.call(1.0, 0.52, wood, 0.15, M.HOLZ, 10 if _grob else 36)
		for x: float in [-0.36, 0.0, 0.36]:
			_an(b, Toon.at(x, 0, 0), func() -> void: lid.call(1.05, 0.055, GOLD, 0.85, M.LACK, 10 if _grob else 24))
			if not _grob:
				for i in 5:
					var a := PI * (0.14 + i * 0.18)
					b.blob(Vector3(x, sin(a) * 0.345, 0.38 + cos(a) * 0.41), Vector3.ONE * 0.022, Color("#ffd97a"), M.LACK, 0.9, 0.0, 0, 0.35)
		for side: float in [1.0, -1.0]:
			_kasten(b, Vector3(0.525 * side, 0.02, 0.38), Vector3(0.02, 0.035, 0.41), 0.012, GOLD, 0.85, 0, Callable(), 1, Callable(), 1)
		_kasten(b, Vector3(0, 0.02, 0.785), Vector3(0.545, 0.035, 0.02), 0.012, GOLD, 0.85, 0, Callable(), 1, Callable(), 1))
	# Beschläge am Kasten
	_kasten(b, Vector3(0, 0.05, 0.0), Vector3(0.54, 0.035, 0.41), 0.014, GOLD, 0.85, 0, Callable(), 1, Callable(), 1)
	_kasten(b, Vector3(0, -0.46, 0.0), Vector3(0.54, 0.035, 0.41), 0.014, GOLD.darkened(0.15), 0.85, 0, Callable(), 1, Callable(), 1)
	for x: float in [-0.36, 0.36]:
		_kasten(b, Vector3(x, -0.2, 0), Vector3(0.055, 0.29, 0.405), 0.012, GOLD, 0.85, 0, Callable(), 1, Callable(), 1)
		if not _grob:
			for y: float in [-0.36, -0.2, -0.04]:
				for z: float in [0.405, -0.405]:
					b.blob(Vector3(x, y, z), Vector3.ONE * 0.022, Color("#ffd97a"), M.LACK, 0.9, 0.0, 0, 0.35)
	# Schlossplatte mit Fragezeichen, hinten noch einmal
	for turn: float in [0.0, PI]:
		_an(b, Transform3D(Basis(Vector3.UP, turn), Vector3.ZERO), func() -> void:
			_an(b, Toon.at(0, -0.17, 0.415), func() -> void:
				_platte(b, _rund(PackedVector2Array([Vector2(-0.23, 0.27), Vector2(0.23, 0.27), Vector2(0.23, -0.12), Vector2(0, -0.28), Vector2(-0.23, -0.12)]), 1 if _grob else 2, 0.18), 0.06, 0.022, Color("#6b2fae"), GOLD, 0.8)
				_an(b, Toon.at(0, 0.03, 0.05), func() -> void: _frage(b, 0.7, Color("#ffe08a"), Color("#2c0f52"), 0.9))))


func k_box_kristall(b: M) -> void:
	_kasten(b, Vector3.ZERO, Vector3.ONE * 0.43, 0.11, Color.WHITE, 0.95, 0, func(p: Vector3) -> Color:
		var vein := pow(absf(sin(p.x * 7.0 + sin(p.y * 6.0) * 1.6 + p.z * 5.0)), 9.0)
		return Color("#3b2fc8").lerp(Color("#48d8ff"), clampf(p.y + 0.5, 0.0, 1.0)).lerp(Color("#e6fbff"), vein * 0.7), 2 if _grob else 9)
	var n := 0
	for corner in _ecken(Vector3.ONE * 0.4):
		n += 1
		var out := corner.normalized()
		for k in (1 if _grob else 4):
			var lean := (out + Vector3(sin(n * 3.1 + k * 2.1), cos(n * 1.7 + k * 2.6), sin(n * 2.3 + k * 4.0)) * (0.0 if k == 0 else 0.55)).normalized()
			b.spike(corner * 0.82, corner * 0.82 + lean * (0.46 if k == 0 else 0.26 + 0.05 * sin(n + k)), 0.105 if k == 0 else 0.055, [Color("#8ff0ff"), Color("#c49aff"), Color("#ff9ae6"), Color("#a8c6ff")][(n + k) % 4], M.LACK, 0.95, 6)
	_rundum(b, func() -> void:
		_an(b, Toon.at(0, 0.02, 0.46), func() -> void: _frage(b, 0.92, Color("#ffffff"), Color("#2b1c8c"), -1.0, 0.8)))


func k_box_lava(b: M) -> void:
	var crack := FastNoiseLite.new()
	crack.noise_type = FastNoiseLite.TYPE_CELLULAR
	crack.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	crack.frequency = 2.3
	crack.seed = 4
	var gap := func(p: Vector3) -> float: return smoothstep(-0.93, -0.78, crack.get_noise_3dv(p))
	# Glühender Kern, darüber die gerissene Kruste
	_kasten(b, Vector3.ZERO, Vector3.ONE * 0.445, 0.08, Color.WHITE, -1.0, 0, func(p: Vector3) -> Color: return Color("#ff5a0a").lerp(Color("#ffc02a"), 0.5 + 0.5 * sin(p.x * 8.0 + sin(p.y * 7.0) * 2.0 + p.z * 6.0)), 2 if _grob else 5)
	_kasten(b, Vector3.ZERO, Vector3.ONE * 0.47, 0.1, Color.WHITE, 0.12, M.FELS, func(p: Vector3) -> Color:
		return Color("#b8330c").lerp(Color("#2b2326"), gap.call(p)).lerp(Color("#57474a"), 0.35 + 0.35 * sin(p.x * 9.0 + p.y * 7.0)), 5 if _grob else 14, func(p: Vector3) -> Vector3:
		return p * lerpf(0.9, 1.04 + 0.05 * sin(p.x * 11.0 + p.z * 9.0) * sin(p.y * 10.0), gap.call(p)))
	_rundum(b, func() -> void:
		_an(b, Toon.at(0, 0.02, 0.53), func() -> void: _frage(b, 1.0, Color("#ffe27a"), Color("#3a1410"), -1.0, 0.2)))


func k_box_neon(b: M) -> void:
	_kasten(b, Vector3.ZERO, Vector3.ONE * 0.44, 0.06, Color.WHITE, 0.95, 0, func(p: Vector3) -> Color: return Color("#0c0a3a").lerp(Color("#2a1470"), clampf(p.y + 0.5, 0.0, 1.0)))
	for axis in 3:
		for i in 4:
			var p := Vector3.ONE * 0.5
			p[(axis + 1) % 3] *= -1.0 if i & 1 else 1.0
			p[(axis + 2) % 3] *= -1.0 if i & 2 else 1.0
			p[axis] = 0.43
			var q := p
			q[axis] = -0.43
			b.rod(q, p, 0.026, 0.026, [Color("#28f0d0"), Color("#ff4fd8"), Color("#4a9bff")][axis], M.LACK, -1.0, 5 if _grob else 9)
	for p in _ecken(Vector3.ONE * 0.5):
		_kasten(b, p, Vector3.ONE * 0.066, 0.022, CHROM, 0.9, 0, Callable(), 1, Callable(), 2)
	_rundum(b, func() -> void:
		if not _grob:
			for y: float in [-0.36, 0.36]:   # Leuchtstreifen und Schrauben
				_kasten(b, Vector3(0, y, 0.442), Vector3(0.3, 0.012, 0.01), 0.005, Color("#4a9bff"), -1.0, 0, Callable(), 1, Callable(), 1)
				for x: float in [-0.37, 0.37]:
					b.blob(Vector3(x, y, 0.44), Vector3(0.022, 0.022, 0.014), CHROM, M.LACK, 0.9, 0.0, 0, 0.35)
			b.ring(Vector3(0, 0, 0.445), 0.315, 0.012, Vector3.BACK, Color("#28f0d0"), M.LACK, -1.0, 26)
		_an(b, Toon.at(0, 0.02, 0.48), func() -> void: _frage(b, 0.85, Color("#ff7ae6"), Color("#5a0a78"), -1.0, 0.8)))


func k_box_candy(b: M) -> void:
	_kasten(b, Vector3(0, -0.04, 0), Vector3(0.42, 0.46, 0.42), 0.09, Color.WHITE, 0.6, 0, func(p: Vector3) -> Color: return Color("#ff8fc4") if absf(p.y + 0.12) > 0.035 else Color("#fff0dc"), 1 if _grob else 10)
	_haube(b, 0.42, 0.4, 0.09, 0.05, 0.24, Color("#fffaf4"), M.LACK, 0.75, 1.0)
	# Zuckerstangen an den Kanten
	for i in 4:
		var at := Vector3(0.45 if i & 1 else -0.45, 0, 0.45 if i & 2 else -0.45)
		_dreh_an(b, at, [Vector2(0, -0.54), Vector2(0.045, -0.53), Vector2(0.066, -0.49), Vector2(0.066, 0.46), Vector2(0.045, 0.51), Vector2(0, 0.525)], 8 if _grob else 14, 4 if _grob else 30, 0.85, func(u: float, y: float) -> Color: return Color("#e8243c") if fposmod(u * 2.0 + y * 4.5, 1.0) < 0.45 else Color("#fffaf4"))
	if not _grob:
		for i in 26:
			var a := i * 2.39996
			var r := 0.36 * sqrt((i + 0.5) / 26.0)
			b.rod(Vector3(cos(a) * r, 0.545 - r * r * 0.55, sin(a) * r), Vector3(cos(a) * r + cos(a * 3.0) * 0.05, 0.55 - r * r * 0.55, sin(a) * r + sin(a * 3.0) * 0.05), 0.013, 0.013, BOGEN[i % 6], M.LACK, 0.8, 6)
	b.blob(Vector3(0, 0.6, 0), Vector3.ONE * 0.085, Color("#d8142e"), M.LACK, 1.0, 0.0, 0, 0.7)
	_rundum(b, func() -> void:
		_an(b, Toon.at(0, -0.08, 0.45), func() -> void: _frage(b, 0.85, Color("#fff6e8"), Color("#6b2a16"), 0.8, 0.7)))


## Runder Stab mit feinen Ringen, damit Muster darauf scharf bleiben. tint bekommt Umlauf und Höhe.
func _dreh_an(b: M, at: Vector3, profile: Array, cols: int, rows: int, gloss: float, tint: Callable) -> void:
	var fine: Array[Vector2] = []
	for i in profile.size() - 1:
		var steps := maxi(1, roundi(rows * (profile[i + 1].y - profile[i].y)))
		for k in steps:
			fine.append(profile[i].lerp(profile[i + 1], float(k) / steps))
	fine.append(profile[-1])
	var n := fine.size() - 1
	b.grid(n, cols, func(u: float, v: float) -> Vector3:
		var p := fine[roundi(v * n)]
		return at + Vector3(cos(TAU * u) * p.x, p.y, sin(TAU * u) * p.x), Color.WHITE, M.LACK, gloss, func(u: float, v: float) -> Color: return tint.call(u, fine[roundi(v * n)].y))


func k_box_spielzeug(b: M) -> void:
	_kasten(b, Vector3.ZERO, Vector3.ONE * 0.5, 0.075, Color("#e2b274"), 0.35, M.HOLZ, Callable(), 1 if _grob else 3)
	var n := 0
	for face: Vector3 in [Vector3.ZERO, Vector3(0, PI / 2, 0), Vector3(0, PI, 0), Vector3(0, -PI / 2, 0), Vector3(-PI / 2, 0, 0), Vector3(PI / 2, 0, 0)]:
		var c: Color = [Color("#e8242f"), Color("#2f86ff"), Color("#3fc24a"), Color("#ff9a1e"), Color("#8a43e0"), Color("#ffc92e")][n]
		n += 1
		_an(b, Transform3D(Basis.from_euler(face), Vector3.ZERO), func() -> void:
			var frame := _rund(PackedVector2Array([Vector2(-0.4, -0.4), Vector2(0.4, -0.4), Vector2(0.4, 0.4), Vector2(-0.4, 0.4)]), 1 if _grob else 3, 0.12)
			var field := PackedVector2Array()
			for p in frame:
				field.append(p * 0.82)
			_an(b, Toon.at(0, 0, 0.5), func() -> void: _platte(b, frame, 0.05, 0.016, c, c.lightened(0.15), 0.8))
			_an(b, Toon.at(0, 0, 0.512), func() -> void: _platte(b, field, 0.05, 0.012, Color("#fff4dc"), Color("#fff4dc"), 0.6))
			_an(b, Toon.at(0, 0.02, 0.56), func() -> void: _frage(b, 0.85, c, c.darkened(0.6), 0.85)))


func k_box_stern(b: M) -> void:
	_kasten(b, Vector3.ZERO, Vector3.ONE * 0.43, 0.13, Color.WHITE, 0.9, 0, func(p: Vector3) -> Color:
		var cloud := 0.5 + 0.5 * sin(p.x * 6.0 + sin(p.y * 5.0 + p.z * 4.0) * 2.0)
		return Color("#1c1060").lerp(Color("#6a2fd0"), cloud * 0.7).lerp(Color("#2f7ae8"), clampf(p.y, 0.0, 0.5)), 2 if _grob else 9)
	for turn: Vector3 in [Vector3(0.45, 0, 0.3), Vector3(-0.5, 0, -0.35)]:
		b.ring(Vector3.ZERO, 0.74, 0.02, Basis.from_euler(turn) * Vector3.UP, GOLD, M.LACK, 0.95, 26 if _grob else 64)
		_an(b, Transform3D(Basis.from_euler(turn), Vector3.ZERO), func() -> void: b.blob(Vector3(0.74, 0, 0), Vector3.ONE * 0.075, Color("#ff9ae6") if turn.x > 0.0 else Color("#5ad8ff"), M.LACK, 0.9, 0.0, 0, 0.7))
	for corner in _ecken(Vector3.ONE * 0.41):
		var out := corner.normalized()
		_an(b, Transform3D(Basis.looking_at(-out), corner), func() -> void: _platte(b, _rund(_stern(0.17, 0.085), 1, 0.14), 0.09, 0.03, Color("#ffd24a"), GOLD, 0.95))
	if not _grob:
		for i in 28:
			var y := 1.0 - (i + 0.5) / 14.0
			var d := Vector3(cos(i * 2.39996) * sqrt(1.0 - y * y), y, sin(i * 2.39996) * sqrt(1.0 - y * y))
			b.blob(d / maxf(absf(d.x), maxf(absf(d.y), absf(d.z))) * 0.428, Vector3.ONE * (0.008 + 0.008 * absf(sin(i * 3.0))), Color("#fff6c8"), M.LACK, -1.0, 0.0, 0, 0.3)
	_rundum(b, func() -> void:
		_an(b, Toon.at(0, 0.02, 0.46), func() -> void: _frage(b, 0.88, Color("#fff0a0"), Color("#1a0c50"), -1.0, 0.8)))


func k_box_muschel(b: M) -> void:
	for half: float in [1.0, -1.0]:
		_an(b, Transform3D(Basis(Vector3.RIGHT, -0.62 if half > 0.0 else 0.12), Vector3(0, -0.2, -0.42)), func() -> void:
			for inside: bool in [false, true]:
				b.inside = inside != (half < 0.0)
				b.grid(6 if _grob else 14, 28 if _grob else 84, func(u: float, v: float) -> Vector3:
					var a := lerpf(-1.32, 1.32, u)
					var rib := absf(cos(u * PI * 9.0))
					var r := v * (0.98 + 0.07 * rib * v) * (1.0 - 0.13 * absf(a) / 1.32)
					var bulge := (sin(v * PI * 0.72 + 0.1) * 0.27 + 0.035 * rib * v) * cos(a * 0.8)
					return Vector3(sin(a) * r, (bulge - (0.03 if inside else 0.0)) * half, cos(a) * r), Color.WHITE, M.LACK, 0.9 if inside else 0.55, func(u: float, v: float) -> Color:
					if v > 0.96:
						return Color("#ffb81c")
					if inside:
						return Color("#ff5f9e").lerp(Color("#b98aff"), v)
					# Rippen hell, Täler kräftig, dazu Wachstumsringe
					return Color("#e8305c").lerp(Color("#ffb48c"), absf(cos(u * PI * 9.0)) * smoothstep(0.1, 0.7, v)).darkened(0.16 * (0.5 + 0.5 * sin(v * 42.0))))
			b.inside = false
			_an(b, Transform3D(Basis(Vector3.RIGHT, -PI / 2 * half) * Basis(Vector3.BACK, PI), Vector3(0, 0.322 * half, 0.56)), func() -> void: _frage(b, 0.62, Color("#fff6ea"), Color("#6a1450"), 0.8)))
	b.blob(Vector3(0, -0.12, -0.44), Vector3(0.2, 0.09, 0.09), Color("#ff7fa8"), M.LACK, 0.6, 0.15, 2, 0.8)
	# Perle auf weichem Polster
	b.blob(Vector3(0, -0.24, 0.0), Vector3(0.42, 0.1, 0.36), Color("#ff9ac0"), M.LACK, 0.7, 0.2, 5, 1.0)
	b.blob(Vector3(0, 0.07, 0.03), Vector3.ONE * 0.29, Color("#f4ecff"), M.LACK, 1.0, 0.0, 0, 1.0 if _grob else 1.7, func(u: float, v: float) -> Color: return Color("#fff4fa").lerp(Color("#c8dcff"), 0.5 + 0.5 * sin(v * 6.0 + u * TAU)))
	_an(b, Toon.at(0, 0.03, 0.325), func() -> void: _frage(b, 0.55, Color("#ff4f9a"), Color("#6a1450"), 0.9))


func k_box_eis(b: M) -> void:
	_kasten(b, Vector3(0, -0.03, 0), Vector3(0.46, 0.47, 0.46), 0.08, Color.WHITE, 1.0, 0, func(p: Vector3) -> Color:
		var vein := pow(absf(sin(p.x * 5.0 + sin(p.y * 7.0 + p.z * 3.0) * 1.8 + p.z * 4.0)), 16.0)
		return Color("#1f78d0").lerp(Color("#8fe2ff"), clampf(p.y + 0.45, 0.0, 1.0)).lerp(Color("#f2fcff"), vein * 0.8), 2 if _grob else 10)
	_haube(b, 0.45, 0.4, 0.12, 0.075, 0.2, Color("#f4f9ff"), M.SCHNEE, 0.1, 2.4)
	_rundum(b, func() -> void:
		for i in (3 if _grob else 7):   # Eiszapfen
			var x := -0.38 + i * (0.38 if _grob else 0.127)
			var long := 0.12 + 0.1 * absf(sin(i * 2.3))
			_an(b, Toon.at(x, 0.33, 0.5), func() -> void: b.lathe([Vector2(0.0, -long), Vector2(0.012, -long * 0.6), Vector2(0.03, 0.0)], 6 if _grob else 9, Color("#d4f2ff"), M.LACK, 1.0))
		_an(b, Toon.at(0, -0.12, 0.475), func() -> void: _frage(b, 0.82, Color("#ffffff"), Color("#0f3f86"), 0.8, 0.8)))


func k_box_laterne(b: M) -> void:
	# Papierschirm, von innen beleuchtet
	b.grid(4 if _grob else 14, 24 if _grob else 72, func(u: float, v: float) -> Vector3:
		var a := TAU * u
		var r := (0.4 + 0.1 * sin(v * PI)) * (1.0 - 0.035 * pow(absf(cos(a * 4.0)), 3.0))
		return Vector3(cos(a) * r, lerpf(-0.42, 0.4, v), sin(a) * r), Color.WHITE, M.LACK, -1.0, func(u: float, v: float) -> Color:
		return Color("#e8501e").lerp(Color("#ffd060"), sin(v * PI)).lerp(Color("#fff0b0"), 0.35 * sin(v * PI) * absf(sin(u * TAU * 4.0))))
	for i in 8:   # Rippen aus Bambus
		var a := TAU * i / 8.0 + PI / 8
		_rohr(b, _kurve(func(t: float) -> Vector3: return Vector3(cos(a), 0, sin(a)) * (0.405 + 0.1 * sin(t * PI)) + Vector3.UP * lerpf(-0.43, 0.41, t), 5 if _grob else 14), func(_t: float) -> float: return 0.02, 4 if _grob else 8, func(_t: float) -> Color: return Color("#7a1616"), 0, 0.7)
	for y: float in [-0.44, 0.42]:
		_an(b, Toon.at(0, y, 0), func() -> void: _dreh(b, [Vector2(0, -0.035), Vector2(0.42, -0.035), Vector2(0.45, 0.0), Vector2(0.42, 0.035), Vector2(0, 0.035)], 16 if _grob else 40, GOLD, 0.9))
	# Geschwungenes Dach
	b.grid(5 if _grob else 12, 24 if _grob else 64, func(u: float, v: float) -> Vector3:
		var a := TAU * u
		var t := 1.0 - v
		var corner := pow(absf(cos(a * 4.0)), 6.0)
		var r := 0.05 + t * (0.55 + 0.08 * corner)
		return Vector3(cos(a) * r, 0.74 - 0.31 * pow(t, 0.55) + 0.1 * corner * t * t * t, sin(a) * r), Color("#b81c22"), M.LACK, 0.65, func(u: float, v: float) -> Color: return GOLD if v < 0.09 else Color("#b81c22").darkened(0.35 if absf(fposmod(u * 24.0, 1.0) - 0.5) > 0.36 else 0.0))
	b.inside = true
	b.grid(1, 24 if _grob else 64, func(u: float, v: float) -> Vector3:
		var a := TAU * u
		var corner := pow(absf(cos(a * 4.0)), 6.0)
		var r := lerpf(0.6 + 0.08 * corner, 0.4, v)
		return Vector3(cos(a) * r, 0.43 + 0.1 * corner * (1.0 - v), sin(a) * r), Color("#6b1216"), M.LACK, 0.4)
	b.inside = false
	b.blob(Vector3(0, 0.79, 0), Vector3.ONE * 0.075, GOLD, M.LACK, 0.95, 0.0, 0, 0.8)
	_an(b, Toon.at(0, -0.47, 0), func() -> void: b.lathe([Vector2(0.0, -0.3), Vector2(0.055, -0.3), Vector2(0.03, -0.12), Vector2(0.045, -0.08), Vector2(0.03, -0.03), Vector2(0.015, 0)], 8 if _grob else 18, Color("#d8242c"), M.STOFF, 0.0))
	_rundum(b, func() -> void:
		_an(b, Toon.at(0, 0.0, 0.52), func() -> void: _frage(b, 0.85, Color("#c4161e"), Color("#fff0c0"), 0.85, -1.0)), 4, PI / 2)


func k_box_stein(b: M) -> void:
	var rough := FastNoiseLite.new()
	rough.frequency = 1.6
	rough.seed = 8
	_kasten(b, Vector3.ZERO, Vector3.ONE * 0.49, 0.07, Color.WHITE, 0.05, M.FELS, func(p: Vector3) -> Color:
		var moss := smoothstep(0.28, 0.5, p.y + rough.get_noise_3dv(p * 2.2) * 0.35)
		return Color("#8d8878").lerp(Color("#b0a892"), 0.5 + rough.get_noise_3dv(p * 3.0)).lerp(Color("#5c9a34"), moss), 4 if _grob else 11, func(p: Vector3) -> Vector3:
		return p * (1.0 + rough.get_noise_3dv(p * 2.5) * 0.06))
	_rundum(b, func() -> void:
		# Gemeißelter Rahmen und leuchtende Runen
		for side: float in [1.0, -1.0]:
			_kasten(b, Vector3(0, 0.4 * side, 0.49), Vector3(0.44, 0.055, 0.045), 0.02, Color("#a59c84"), 0.05, M.FELS, Callable(), 1, Callable(), 1)
			_kasten(b, Vector3(0.4 * side, 0, 0.49), Vector3(0.055, 0.34, 0.045), 0.02, Color("#9a917a"), 0.05, M.FELS, Callable(), 1, Callable(), 1)
			if not _grob:
				for k in 4:
					var tall := 0.014 + 0.026 * (k % 2)
					for spot: Transform3D in [Toon.at(0.4 * side, -0.24 + k * 0.16, 0.535), Toon.at(-0.24 + k * 0.16, 0.4 * side, 0.535, Vector3(0, 0, PI / 2))]:
						_an(b, spot, func() -> void: _platte(b, PackedVector2Array([Vector2(0, -tall - 0.014), Vector2(0.022, -tall), Vector2(0.022, tall), Vector2(0, tall + 0.014), Vector2(-0.022, tall), Vector2(-0.022, -tall)]), 0.016, 0.005, Color("#7dff6a"), Color("#7dff6a"), -1.0))
		_an(b, Toon.at(0, 0.02, 0.51), func() -> void: _frage(b, 0.8, Color("#9dff7a"), Color("#1f3a1c"), -1.0, 0.2)))
	for i in (4 if _grob else 11):   # Moospolster
		var a := i * 2.39996
		b.blob(Vector3(cos(a) * 0.4, 0.49 - 0.04 * (i % 3), sin(a) * 0.4), Vector3(0.15, 0.055, 0.13) * (0.8 + 0.4 * absf(sin(i * 1.9))), Color("#5fa82f") if i % 2 else Color("#7cc23c"), M.MOOS, 0.0, 0.5, i, 0.5 if _grob else 0.62)


func k_box_gold(b: M) -> void:
	_kasten(b, Vector3.ZERO, Vector3.ONE * 0.45, 0.04, Color.WHITE, 0.85, 0, func(p: Vector3) -> Color:
		if _grob:   # zu wenige Ecken für die Adern, das gäbe dunkle Dreiecke
			return Color("#2a55b0")
		var vein := pow(absf(sin(p.x * 6.0 + sin(p.y * 8.0 + p.z * 5.0) * 1.5)), 22.0)
		return Color("#0f2a78").lerp(Color("#1f56c0"), 0.5 + 0.5 * sin(p.y * 5.0 + p.x * 3.0 + p.z * 4.0)).lerp(GOLD, vein), 2 if _grob else 11)
	_rahmen(b, 0.475, 0.055, Color("#d8142e"), 0.095, 1.0)
	_rundum(b, func() -> void:
		if not _grob:
			for side: float in [1.0, -1.0]:
				for k in 5:   # Rautenfries
					_an(b, Toon.at(-0.28 + k * 0.14, 0.36 * side, 0.455, Vector3(0, 0, PI / 4)), func() -> void:
						var c := Color("#ffae00") if k % 2 == 0 else Color("#19c8a0")
						_platte(b, PackedVector2Array([Vector2(-0.036, -0.036), Vector2(0.036, -0.036), Vector2(0.036, 0.036), Vector2(-0.036, 0.036)]), 0.036, 0.014, c, c.lightened(0.2), 0.95))
		_an(b, Toon.at(0, 0.0, 0.49), func() -> void: _frage(b, 0.86, Color("#ffc53a"), Color("#4a2408"), 0.95, 0.6)))
	for side: float in [1.0, -1.0]:
		_an(b, Toon.at(0, 0.455 * side, 0, Vector3(-PI / 2 * side, 0, 0)), func() -> void: _platte(b, _rund(_stern(0.26, 0.14, 8), 1, 0.14), 0.05, 0.018, Color("#ffae00"), Color("#ffcf4a"), 0.95))
