extends RefCounted
## Weiche Körper für Tiere und Figuren: Kugeln und Glieder verschmelzen zu einer Haut ohne Nähte,
## wie aus Ton geformt. Daraus entsteht ein Netz, das auf die gewünschte Zahl Dreiecke ausgedünnt wird.
##   var k := Koerper.new(Fell)
##   k.ball(Vector3(0, 1, 0), Vector3(0.4, 0.45, 0.8), braun)
##   k.limb([Schulter, Knie, Huf], [0.16, 0.08, 0.07], braun, 0.1)
##   k.swing(4, Hüfte, 6.0, 0.4, 0.0, Hüfte, Knie)
##   k.into(b, 0.02, 6000)
const M := preload("res://tools/modellbau.gd")
const F := preload("res://tools/figuren_modelle.gd")

var skin := 6
var gloss := 0.0
## Richtung der Haare oder Maserung: 0 senkrecht, 0.25 längs x, 0.5 längs z (Vierbeiner)
var grain := 0.5
## Unterhalb dieser Höhe (Beine) läuft die Maserung senkrecht.
var upright := 0.0
## Malt nach: func(p: Vector3, n: Vector3, c: Color) -> Color
var tint := Callable()
## Hebt die Haut an, in Metern: func(p: Vector3, n: Vector3) -> float
var relief := Callable()
var _prims: Array[Dictionary] = []
var _swings: Array[Dictionary] = []


func _init(p_skin := 6, p_gloss := 0.0) -> void:
	skin = p_skin
	gloss = p_gloss


## Ellipsoid. soft = wie weit es mit dem Rest verschmilzt (Meter), turn = Drehung (Euler).
func ball(at: Vector3, size: Vector3, c: Color, soft := 0.08, turn := Vector3.ZERO) -> void:
	_prims.append({at = at, size = size, turn = Basis.from_euler(turn).inverse(), c = c, soft = maxf(soft, 0.0001), cut = false})


## Höhlt aus: Maul, Augenhöhle, Ohrmuschel. c färbt die Innenseite.
func cut(at: Vector3, size: Vector3, c: Color, soft := 0.02, turn := Vector3.ZERO) -> void:
	_prims.append({at = at, size = size, turn = Basis.from_euler(turn).inverse(), c = c, soft = maxf(soft, 0.0001), cut = true})


## Glied durch die Punkte mit Halbmessern, dazwischen weich geschwungen. colors: eine Farbe oder eine je Punkt.
func limb(way: Array, thick: Array, colors: Variant, soft := 0.08, steps := 5) -> void:
	var spots := PackedVector3Array()
	var radii := PackedFloat32Array()
	var tones := PackedColorArray()
	var last := way.size() - 1
	for i in last:
		var p0: Vector3 = way[maxi(i - 1, 0)]
		var p3: Vector3 = way[mini(i + 2, last)]
		for k in steps + (1 if i == last - 1 else 0):
			var t := float(k) / steps
			spots.append((way[i] as Vector3).cubic_interpolate(way[i + 1], p0, p3, t))
			radii.append(lerpf(thick[i], thick[i + 1], smoothstep(0.0, 1.0, t)))
			tones.append((colors[i] as Color).lerp(colors[i + 1], t) if colors is Array else colors)
	_prims.append({way = spots, radii = radii, tones = tones, soft = maxf(soft, 0.0001), cut = false})


## Bewegung (Arten wie M.move) für die Haut: nichts bei from, voll ab to. Dazwischen biegt sie sich weich.
## within begrenzt sie auf Punkte, die näher als so viele Meter an der Strecke from-to liegen (0 = überall).
func swing(kind: int, pivot: Vector3, speed: float, amount: float, shift: float, from: Vector3, to: Vector3, within := 0.0) -> void:
	_swings.append({kind = kind, pivot = pivot, speed = speed, amount = amount, shift = shift, from = from, to = to, within = within})


## Baut die Haut mit Maschenweite cell, dünnt auf target Dreiecke aus und hängt sie an b.
func into(b: M, cell: float, target: int) -> void:
	var box := AABB()
	for i in _prims.size():
		var p := _prims[i]
		if p.cut:
			continue
		var own := _box_of(p)
		box = own if box.size == Vector3.ZERO else box.merge(own)
	var band := cell * 3.5
	box = box.grow(cell * 4.0)
	var nx := ceili(box.size.x / cell) + 1
	var ny := ceili(box.size.y / cell) + 1
	var nz := ceili(box.size.z / cell) + 1
	var sheet := nx * ny
	var far := band * 2.0
	var field := PackedFloat32Array()
	field.resize(sheet * nz)
	field.fill(far)
	var paint := PackedColorArray()
	paint.resize(sheet * nz)
	paint.fill(_first_color())
	for p in _prims:
		var soft: float = p.soft
		var reach := far + soft
		var own := _box_of(p).grow(reach)
		var lo := Vector3i(((own.position - box.position) / cell).floor()).clamp(Vector3i.ZERO, Vector3i(nx - 1, ny - 1, nz - 1))
		var hi := Vector3i(((own.end - box.position) / cell).ceil()).clamp(Vector3i.ZERO, Vector3i(nx - 1, ny - 1, nz - 1))
		var dx := hi.x - lo.x + 1
		var dy := hi.y - lo.y + 1
		var dz := hi.z - lo.z + 1
		var dist := PackedFloat32Array()
		dist.resize(dx * dy * dz)
		dist.fill(1e6)
		var tones := PackedColorArray()
		if p.has("way"):
			tones.resize(dx * dy * dz)
			for s in p.way.size() - 1:
				_segment(p, s, box.position, cell, lo, hi, dx, dy, reach, dist, tones)
		else:
			_ellipsoid(p, box.position, cell, lo, hi, dx, dy, reach, dist)
		var plain: Color = p.get("c", Color.WHITE)
		var stripe: bool = p.has("way")
		var blend := maxf(soft * 0.45, cell * 0.8)
		for z in dz:
			for y in dy:
				var from := (y + z * dy) * dx
				var to := lo.x + (lo.y + y) * nx + (lo.z + z) * sheet
				for x in dx:
					var d := dist[from + x]
					if d > reach:
						continue
					var old := field[to + x]
					if p.cut:
						d = -d
						var h := clampf(0.5 + 0.5 * (d - old) / soft, 0.0, 1.0)
						if h <= 0.0:
							continue
						field[to + x] = lerpf(old, d, h) + soft * h * (1.0 - h)
						paint[to + x] = paint[to + x].lerp(plain, clampf(0.5 + 0.5 * (d - old) / blend, 0.0, 1.0))
					else:
						var h := clampf(0.5 + 0.5 * (old - d) / soft, 0.0, 1.0)
						if h <= 0.0:
							continue
						field[to + x] = lerpf(old, d, h) - soft * h * (1.0 - h)
						paint[to + x] = paint[to + x].lerp(tones[from + x] if stripe else plain, clampf(0.5 + 0.5 * (old - d) / blend, 0.0, 1.0))
	_net(b, field, paint, box.position, cell, nx, ny, nz, target)


func _first_color() -> Color:
	return _prims[0].c if _prims[0].has("c") else _prims[0].tones[0]


static func _box_of(p: Dictionary) -> AABB:
	if p.has("way"):
		var box := AABB(p.way[0], Vector3.ZERO)
		var most := 0.0
		for i in p.way.size():
			box = box.expand(p.way[i])
			most = maxf(most, p.radii[i])
		return box.grow(most)
	var back: Basis = p.turn.transposed()
	var s: Vector3 = p.size
	var half := Vector3.ZERO
	for i in 3:
		half[i] = sqrt(pow(back.x[i] * s.x, 2) + pow(back.y[i] * s.y, 2) + pow(back.z[i] * s.z, 2))
	return AABB(p.at - half, half * 2.0)


static func _ellipsoid(p: Dictionary, base: Vector3, cell: float, lo: Vector3i, hi: Vector3i, dx: int, dy: int, _reach: float, dist: PackedFloat32Array) -> void:
	var turn: Basis = p.turn
	var at: Vector3 = p.at
	var r: Vector3 = p.size
	var least := minf(r.x, minf(r.y, r.z))
	var i := 0
	for z in range(lo.z, hi.z + 1):
		for y in range(lo.y, hi.y + 1):
			for x in range(lo.x, hi.x + 1):
				var q := turn * (base + Vector3(x, y, z) * cell - at) / r
				var k0 := q.length()
				var k1 := (q / r).length()
				dist[i] = k0 * (k0 - 1.0) / k1 if k1 > 1e-6 else -least
				i += 1


static func _segment(p: Dictionary, s: int, base: Vector3, cell: float, lo: Vector3i, _hi: Vector3i, dx: int, dy: int, reach: float, dist: PackedFloat32Array, tones: PackedColorArray) -> void:
	var a: Vector3 = p.way[s]
	var b: Vector3 = p.way[s + 1]
	var ra: float = p.radii[s]
	var rb: float = p.radii[s + 1]
	var ca: Color = p.tones[s]
	var cb: Color = p.tones[s + 1]
	var ba := b - a
	var long := maxf(ba.length_squared(), 1e-9)
	var own := AABB(a, Vector3.ZERO).expand(b).grow(maxf(ra, rb) + reach)
	var dz := dist.size() / (dx * dy)
	var u := (Vector3i(((own.position - base) / cell).floor()) - lo).clamp(Vector3i.ZERO, Vector3i(dx - 1, dy - 1, dz - 1))
	var v := (Vector3i(((own.end - base) / cell).ceil()) - lo).clamp(Vector3i.ZERO, Vector3i(dx - 1, dy - 1, dz - 1))
	for z in range(u.z, v.z + 1):
		for y in range(u.y, v.y + 1):
			var row := (y + z * dy) * dx
			for x in range(u.x, v.x + 1):
				var q := base + Vector3(lo.x + x, lo.y + y, lo.z + z) * cell - a
				var t := clampf(q.dot(ba) / long, 0.0, 1.0)
				var d := (q - ba * t).length() - lerpf(ra, rb, t)
				if d < dist[row + x]:
					dist[row + x] = d
					tones[row + x] = ca.lerp(cb, t)


func _net(b: M, field: PackedFloat32Array, paint: PackedColorArray, base: Vector3, cell: float, nx: int, ny: int, nz: int, target: int) -> void:
	var sheet := nx * ny
	var ids: Dictionary[int, int] = {}
	var f := F.Form.new()
	var steps: Array[int] = [0, 1, nx, nx + 1, sheet, sheet + 1, sheet + nx, sheet + nx + 1]
	var where: Array[Vector3] = [Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(1, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 1), Vector3(0, 1, 1), Vector3(1, 1, 1)]
	var edges: Array[Vector2i] = [Vector2i(0, 1), Vector2i(2, 3), Vector2i(4, 5), Vector2i(6, 7), Vector2i(0, 2), Vector2i(1, 3), Vector2i(4, 6), Vector2i(5, 7), Vector2i(0, 4), Vector2i(1, 5), Vector2i(2, 6), Vector2i(3, 7)]
	for z in nz - 1:
		for y in ny - 1:
			var row := y * nx + z * sheet
			for x in nx - 1:
				var i := row + x
				var first := field[i] < 0.0
				if field[i + 1] < 0.0 == first and field[i + nx] < 0.0 == first and field[i + nx + 1] < 0.0 == first and field[i + sheet] < 0.0 == first \
						and field[i + sheet + 1] < 0.0 == first and field[i + sheet + nx] < 0.0 == first and field[i + sheet + nx + 1] < 0.0 == first:
					continue
				var sum := Vector3.ZERO
				var count := 0
				var tone := Color(0, 0, 0, 0)
				for e in edges:
					var fa := field[i + steps[e.x]]
					var fb := field[i + steps[e.y]]
					if (fa < 0.0) == (fb < 0.0):
						continue
					var t := fa / (fa - fb)
					sum += where[e.x].lerp(where[e.y], t)
					tone += paint[i + steps[e.x]].lerp(paint[i + steps[e.y]], t)
					count += 1
				ids[i] = f.points.size()
				var at := sum / count
				f.points.append(base + (Vector3(x, y, z) + at) * cell)
				# Gefälle des Feldes ist die Normale.
				var n := Vector3.ZERO
				for k in 8:
					var w := field[i + steps[k]]
					n += Vector3((where[k].x * 2.0 - 1.0) * w, (where[k].y * 2.0 - 1.0) * w, (where[k].z * 2.0 - 1.0) * w)
				f.normals.append(n.normalized() if n.length_squared() > 1e-14 else Vector3.UP)
				tone = tone / count
				f.colors.append(tone)
				f.uvs.append(Vector2.ZERO)
	# Flächen über jeder Kante mit Vorzeichenwechsel
	for i: int in ids:
		for axis in 3:
			var along: int = [1, nx, sheet][axis]
			var u: int = [nx, sheet, 1][axis]
			var v: int = [sheet, 1, nx][axis]
			var inside := field[i] < 0.0
			if (field[i + along] < 0.0) == inside:
				continue
			var a: int = ids.get(i, -1)
			var c1: int = ids.get(i - u, -1)
			var c2: int = ids.get(i - u - v, -1)
			var c3: int = ids.get(i - v, -1)
			if c1 < 0 or c2 < 0 or c3 < 0:
				continue
			# Vorderseite im Uhrzeigersinn
			f.corners.append_array(PackedInt32Array([a, c2, c1, a, c3, c2] if inside else [a, c1, c2, a, c2, c3]))
	_soften(f)
	if relief.is_valid():
		for i in f.points.size():
			f.points[i] += f.normals[i] * float(relief.call(f.points[i], f.normals[i]))
		_normals(f)
	if tint.is_valid():
		for i in f.points.size():
			f.colors[i] = tint.call(f.points[i], f.normals[i], f.colors[i])
	var worth := PackedFloat32Array()
	worth.resize(f.points.size())
	worth.fill(1.0)
	# An Farbgrenzen bleiben mehr Ecken stehen, sonst werden Flecken zackig.
	for t in range(0, f.corners.size(), 3):
		var c0 := f.colors[f.corners[t]]
		var c1 := f.colors[f.corners[t + 1]]
		var gap := absf(c0.r - c1.r) + absf(c0.g - c1.g) + absf(c0.b - c1.b)
		if gap > 0.05:
			for i in 3:
				worth[f.corners[t + i]] = maxf(worth[f.corners[t + i]], 1.0 + minf(gap * 5.0, 3.0))
	var kept := F.simplify(f, f.corners, worth, target)
	var g := F._packed(f, kept)
	var start := b.points.size()
	for i in g.points.size():
		var p := g.points[i]
		var a := Color(0, 0, 0, 0)
		var m := Color(0, 0, 0, 0)
		var most := 0.0
		for s in _swings:
			var way: Vector3 = s.to - s.from
			var t := clampf((p - s.from).dot(way) / maxf(way.length_squared(), 1e-6), 0.0, 1.0)
			if s.within > 0.0:
				t *= 1.0 - smoothstep(s.within * 0.75, s.within, (p - s.from - way * maxf(0.0, (p - s.from).dot(way) / maxf(way.length_squared(), 1e-6))).length())
			t = smoothstep(0.0, 1.0, t)
			if t > most:
				most = t
				a = Color(s.pivot.x, s.pivot.y, s.pivot.z, s.kind)
				m = Color(s.speed, s.amount * t, s.shift, 0)
		if most > 0.0:
			b._moving = true
			var pivot := b.place * Vector3(a.r, a.g, a.b)
			b.move_a = Color(pivot.x, pivot.y, pivot.z, a.a)
			b.move_b = m
		else:
			b.move_a = Color(0, 0, 0, 0)
			b.move_b = Color(0, 0, 0, 0)
		b._add(p, g.normals[i], M.shade(g.colors[i], gloss) if g.colors[i].a > 0.99 else g.colors[i], skin)
		b.uvs[-1].x += grain if p.y > upright else 0.0
	b.move(0)
	var flip := b.place.basis.determinant() < 0.0
	for t in range(0, g.corners.size(), 3):
		b.corners.append(start + g.corners[t])
		b.corners.append(start + g.corners[t + (2 if flip else 1)])
		b.corners.append(start + g.corners[t + (1 if flip else 2)])


## Zwei Durchgänge glätten die Treppen des Rasters.
static func _soften(f: F.Form) -> void:
	for turn in 2:
		var sum := PackedVector3Array()
		sum.resize(f.points.size())
		var count := PackedInt32Array()
		count.resize(f.points.size())
		for t in range(0, f.corners.size(), 3):
			for k in 3:
				var a := f.corners[t + k]
				sum[a] += f.points[f.corners[t + (k + 1) % 3]] + f.points[f.corners[t + (k + 2) % 3]]
				count[a] += 2
		var push := 0.5 if turn == 0 else -0.35
		for i in f.points.size():
			if count[i] > 0:
				f.points[i] += (sum[i] / count[i] - f.points[i]) * push


static func _normals(f: F.Form) -> void:
	var sum := PackedVector3Array()
	sum.resize(f.points.size())
	for t in range(0, f.corners.size(), 3):
		var a := f.corners[t]
		var b := f.corners[t + 1]
		var c := f.corners[t + 2]
		var n := (f.points[c] - f.points[a]).cross(f.points[b] - f.points[a])
		sum[a] += n
		sum[b] += n
		sum[c] += n
	for i in sum.size():
		if sum[i].length_squared() > 1e-16:
			f.normals[i] = sum[i].normalized()
