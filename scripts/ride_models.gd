class_name RideModels
## Deko der Passagen aus Grundformen: Bögen, Girlanden, Inseln, Bojen. Portale, Ringe, Umbauten und Tiere liegen in
## models/passage.res und models/umbau.res. Gibt es ein Modell gleichen Namens in einem Paket, wird das genommen.

const Former := preload("res://scripts/former.gd")
const DARK := Color("#2b2f45")

static var _cache: Dictionary[String, Mesh] = {}


## Modell zum Namen, color ist die Farbe des Fahrers oder der Passage.
static func mesh(kind: String, color := Color.WHITE, detail := 1.0) -> Mesh:
	if Props.packs_have(kind):
		return Props.tinted(Props.mesh(kind, detail), color)
	var key := "%s %s %.2f" % [kind, color.to_html(), detail]
	if not _cache.has(key):
		Toon.detail = detail
		_cache[key] = Toon.combine(Callable(RideModels, "_" + kind).call(color))
		Toon.detail = 1.0
	return _cache[key]


static func has(kind: String) -> bool:
	return RideModels.new().has_method("_" + kind)


## Girlande zwischen zwei Pfosten, half = halbe Breite. look siehe Decor.SETS.
static func garland(look: Array, half: float, detail: float) -> Mesh:
	Toon.detail = detail
	var post := Color("#f4f0e6") if look[0] in ["wimpel", "blatt"] else Color("#3a3450")
	var parts := []
	for side: float in [-1.0, 1.0]:
		parts.append([Toon.tube(0.16, 0.11, 8.2), Toon.at(side * half, 3.3, 0), post])
		parts.append([Toon.ball(0.24), Toon.at(side * half, 7.5, 0), Color(look[1][0] as String)])
	var count := roundi(half * 2.0 / 1.15)
	for i in count + 1:
		var x := lerpf(-half, half, float(i) / count)
		var y := 7.3 - 1.7 * (1.0 - pow(x / half, 2.0))
		if i < count:
			var next := lerpf(-half, half, float(i + 1) / count)
			var fall := 7.3 - 1.7 * (1.0 - pow(next / half, 2.0)) - y
			parts.append([Toon.box(Vector3(sqrt((next - x) * (next - x) + fall * fall), 0.035, 0.035)), Toon.at((x + next) / 2.0, y + fall / 2.0, 0, Vector3(0, 0, atan2(fall, next - x))), post])
		if i == 0 or i == count:
			continue
		var color := Color(look[1][i % look[1].size()] as String)
		match look[0]:
			"wimpel":
				var flag := PrismMesh.new()
				flag.size = Vector3(0.85, 0.95, 0.05)
				parts.append([flag, Toon.at(x, y - 0.5, 0, Vector3(0, 0, PI)), color])
			"kugel":
				parts.append([Toon.ball(0.42), Toon.at(x, y - 0.5, 0, Vector3.ZERO, Vector3(1, 0.92, 1)), Toon.lit(color)])
			"licht":
				parts.append([Toon.ball(0.21), Toon.at(x, y - 0.26, 0, Vector3.ZERO, Vector3(1, 1.25, 1)), Toon.lit(color)])
				if i % 3 == 0:
					parts.append([Toon.ball(0.3), Toon.at(x, y - 0.95, 0), Toon.lit(color.lightened(0.2))])
			"stern":
				for k in 3:
					parts.append([Toon.box(Vector3(0.62, 0.26, 0.12)), Toon.at(x, y - 0.5, 0, Vector3(0, 0, k * PI / 3.0)), Toon.lit(color)])
			"zapfen":
				parts.append([Toon.tube(0.02, 0.2, 0.8 + (i * 7 % 5) * 0.18), Toon.at(x, y - 0.45 - (i * 7 % 5) * 0.09, 0), Toon.lit(color) if color.s > 0.5 else color])
			_:
				for k in 2:
					parts.append([Toon.ball(0.32), Toon.at(x + (k - 0.5) * 0.45, y - 0.25 - k * 0.25, 0, Vector3(0, 0, 0.7 - k * 1.5), Vector3(1.2, 0.55, 0.25)), color.darkened(k * 0.12)])
	Toon.detail = 1.0
	return Toon.combine(parts)


## Flugzeugteile der anderen Fahrer in einem Stück, das spart Zeichenaufrufe.
static func plane_kit(color: Color, bike: int, detail := 1.0) -> Mesh:
	var key := "bausatz %s %d %.1f" % [color.to_html(), bike, detail]
	if not _cache.has(key):
		var shift := Morph.WING[bike] - Morph.WING[0]
		_cache[key] = Props.merged([mesh("umbau_flug_heck", color, detail), mesh("umbau_flug_l", color, detail), mesh("umbau_flug_r", color, detail)],
			[Vector3.ZERO, shift * Vector3(-1, 1, 1), shift])
	return _cache[key]


## Bogen über der Passage: Halbkreis um den Ursprung, dazu Beine nach unten. look siehe RideWorld.ARCHES.
static func arch(look: Array, radius: float, leg: float, detail: float) -> Mesh:
	var key := "bogen %s %.1f %.1f %.2f" % [look[2] + look[0][0] + look[0][1], radius, leg, detail]
	if _cache.has(key):
		return _cache[key]
	if look[2] == "fels":
		_cache[key] = Former.rock_arch(look[0], radius, leg, detail, look[0][2] == "#ff7a22")
		return _cache[key]
	if look[2] == "pilz":
		_cache[key] = Former.mushroom_arch(look[0], radius, leg, detail)
		return _cache[key]
	if look[2] == "kristall":
		_cache[key] = Former.crystal_arch(look[0], radius, leg, detail, look[1])
		return _cache[key]
	if look[2] not in ["block", "ball"]:
		_cache[key] = Former.fine_arch(look[2], look[0], radius, leg, detail)
		return _cache[key]
	Toon.detail = detail
	var parts := []
	var gap: float = {block = 2.7, ball = 2.3}.get(look[2], 2.1)
	var around := roundi(PI * radius / gap)
	var spots: Array[Vector3] = [] # x, y, Winkel
	for i in around + 1:
		var angle := PI * i / around
		spots.append(Vector3(cos(angle) * radius, sin(angle) * radius, angle))
	for i in range(1, ceili(leg / gap) + 1):
		spots.append(Vector3(radius + i * 0.12, -i * gap, 0.0))
		spots.append(Vector3(-radius - i * 0.12, -i * gap, PI))
	for i in spots.size():
		var color := Color(look[0][(i * 7 + i / 3) % look[0].size()] as String)
		if look[1] and color.get_luminance() > 0.25:
			color = Toon.lit(color)
		var odd := fposmod(i * 0.618, 1.0)
		var place := Vector3(spots[i].x, spots[i].y, (odd - 0.5) * 0.7)
		var turn := Basis(Vector3.BACK, spots[i].z)
		match look[2]:
			"block":
				# Bausteine mit Noppen auf der Außenseite
				parts.append([Toon.box(Vector3(2.0 + odd * 0.5, gap * 0.95, 2.4)), Transform3D(turn, place), color])
				for k in 4 if detail > 0.45 else 0:
					var stud := Vector3(1.1 + odd * 0.25, (k % 2 - 0.5) * gap * 0.46, (k / 2 - 0.5) * 1.15)
					parts.append([Toon.tube(0.36, 0.36, 0.34), Transform3D(turn * Basis(Vector3.BACK, PI / 2.0), place + turn * stud), color, 0])
			"ball":
				# Luftballons: ein großer, ein kleiner daneben
				parts.append([Toon.ball(1.4 + odd * 0.35), Transform3D(turn * Basis.from_scale(Vector3(1.08, 1.0, 1.0)), place), color, 0])
				var next := Color(look[0][(i * 3 + 1) % look[0].size()] as String)
				parts.append([Toon.ball(0.7 + odd * 0.3), Transform3D(turn, place + turn * Vector3((odd - 0.5) * 1.8, gap * 0.5, 1.2 if i % 2 else -1.2)), next, 0])
			_:
				parts.append([Toon.ball(1.75 + odd * 0.75), Transform3D(Basis.from_euler(Vector3(odd * 6.0, odd * 11.0, i)) * Basis.from_scale(Vector3(1.05, 0.82 + odd * 0.2, 0.92)), place), color])
	_cache[key] = Toon.combine(parts)
	Toon.detail = 1.0
	return _cache[key]


static func forget() -> void:
	_cache.clear()


# --- Unterwegs ---


static func _boje_meer(color: Color) -> Array:
	return [
		[Toon.ball(0.62, 0.8), Toon.at(0, 0.1, 0), color], [Toon.ring(0.5, 0.74), Toon.at(0, 0.16, 0), Color.WHITE],
		[Toon.tube(0.3, 0.12, 0.9), Toon.at(0, 0.85, 0), color.lightened(0.15)], [Toon.ball(0.2), Toon.at(0, 1.4, 0), Toon.lit(Color("#fff3a8"))]]


## Turbofeld zum Schwimmen: Pfeile auf einem Floß.
static func _floss(color: Color) -> Array:
	var parts := [[Toon.box(Vector3(3.8, 0.12, 4.8)), Toon.at(0, 0.02, 0), DARK]]
	for i in 3:
		for side: float in [-1.0, 1.0]:
			parts.append([Toon.box(Vector3(1.7, 0.06, 0.55)), Toon.at(side * 0.68, 0.11, 1.3 - i * 1.4, Vector3(0, side * 0.6, 0)), Toon.lit(Color("#ffe14a") if i % 2 == 0 else Color("#ff8a3c"))])
	for side: float in [-1.0, 1.0]:
		parts.append([Toon.pill(0.26, 5.2), Toon.at(side * 2.0, 0.08, 0, Vector3(PI / 2.0, 0, 0)), color])
	return parts


# --- Inseln und Tiere ---


## Schwebende Insel mit Wiese, Oberkante bei 0.
static func _island(size: float, grass: Color, rock: Color) -> Array:
	return [
		[Toon.ball(size), Toon.at(0, -size * 0.12, 0, Vector3.ZERO, Vector3(1, 0.26, 1)), grass], [Toon.tube(size * 0.12, size * 0.92, size * 1.05), Toon.at(0, -size * 0.65, 0), rock],
		[Toon.tube(size * 0.1, size * 0.42, size * 0.7), Toon.at(size * 0.5, -size * 0.5, size * 0.15), rock.darkened(0.1)], [Toon.tube(size * 0.08, size * 0.36, size * 0.6), Toon.at(-size * 0.45, -size * 0.45, -size * 0.3), rock.lightened(0.08)],
		[Toon.pill(size * 0.05, size * 0.6), Toon.at(size * 0.2, size * 0.35, 0), Color("#7a4d2b")], [Toon.ball(size * 0.32), Toon.at(size * 0.2, size * 0.75, 0), grass.lightened(0.12)],
		[Toon.ball(size * 0.22), Toon.at(size * 0.42, size * 0.6, size * 0.12), grass.lightened(0.04)], [Toon.ball(size * 0.14), Toon.at(-size * 0.45, size * 0.1, size * 0.3), rock.lightened(0.15)]]


static func _felsinsel(_color: Color) -> Array: return _island(4.2, Color("#c98a5a"), Color("#8d6a86"))
static func _eisinsel(_color: Color) -> Array: return _island(4.2, Color("#f4fbff"), Color("#8fc6ee"))
static func _lavainsel(_color: Color) -> Array:
	var parts := _island(4.0, Color("#4b3f52"), Color("#2f2838"))
	for i in 5:
		parts.append([Toon.ball(0.5), Toon.at(cos(i * 1.26) * 3.2, -0.5 - (i % 3) * 0.8, sin(i * 1.26) * 3.2), Toon.lit(Color("#ff7a1c"))])
	return parts
static func _mondinsel(_color: Color) -> Array: return _island(4.2, Color("#dfe2ec"), Color("#9498ab"))


## Tortenstück aus einer Welt: Scheibe oben, darunter gestapelte Klötze.
static func _stack(colors: Array[Color], size: Vector3, wobble: float) -> Array:
	var parts := []
	for i in colors.size():
		parts.append([Toon.box(size * Vector3(1.0 - i * 0.12, 1, 1.0 - i * 0.1)), Toon.at(sin(i * 2.1) * wobble, -i * size.y * 1.02, cos(i * 1.7) * wobble, Vector3(0, i * 0.35, 0)), colors[i]])
	return parts

static func _klotzinsel(_color: Color) -> Array:
	var parts := _stack([Color("#5fd86a"), Color("#ffd23c"), Color("#4aa8ff"), Color("#ff5a5a")], Vector3(5, 1.4, 5), 0.5)
	parts.append([Toon.box(Vector3(1.4, 1.4, 1.4)), Toon.at(-0.8, 1.4, 0.4, Vector3(0, 0.5, 0)), Color("#ff8a3c")])
	parts.append([Toon.tube(0.8, 0.0, 1.8), Toon.at(1.2, 1.6, -0.6), Color("#b46bff")])
	return parts

static func _buchinsel(_color: Color) -> Array:
	var parts := _stack([Color("#8c2f3f"), Color("#2f5f8c"), Color("#3f7a4a"), Color("#8c6a2f")], Vector3(5.4, 1.0, 4), 0.45)
	for i in 4:
		parts.append([Toon.box(Vector3(5.1 - i * 0.6, 0.7, 3.9 - i * 0.4)), Toon.at(sin(i * 2.1) * 0.45 + 0.25, -i * 1.02, cos(i * 1.7) * 0.45, Vector3(0, i * 0.35, 0)), Color("#f6ecd2")])
	parts.append([Toon.tube(0.28, 0.28, 1.3), Toon.at(1.0, 1.1, 0), Color("#fff4d8")])
	parts.append([Toon.ball(0.28), Toon.at(1.0, 2.05, 0, Vector3.ZERO, Vector3(0.7, 1.4, 0.7)), Toon.lit(Color("#ffc44a"))])
	return parts

static func _containerflug(_color: Color) -> Array:
	var parts := []
	var colors: Array[Color] = [Color("#ff6a4f"), Color("#3cb0ff"), Color("#ffc93c")]
	for i in 3:
		parts.append([Toon.box(Vector3(5.6, 2.2, 2.3)), Toon.at((i % 2) * 0.6, -1.1 + (i / 2) * 2.25, (i % 2) * 2.4 - 1.2), colors[i]])
		for k in 6:
			parts.append([Toon.box(Vector3(0.16, 1.9, 2.42)), Toon.at((i % 2) * 0.6 - 2.3 + k * 0.92, -1.1 + (i / 2) * 2.25, (i % 2) * 2.4 - 1.2), colors[i].darkened(0.16)])
	parts.append([Toon.ball(1.3), Toon.at(0, 5.6, 0), Color("#ffffff")])
	parts.append([Toon.ball(1.1), Toon.at(1.7, 5.0, 0.6), Color("#ff8fc0")])
	parts.append([Toon.ball(1.1), Toon.at(-1.6, 5.1, -0.4), Color("#7fe0ff")])
	for x: float in [-1.5, 0.0, 1.6]:
		parts.append([Toon.tube(0.05, 0.05, 3.6), Toon.at(x * 0.8, 3.2, 0, Vector3(0, 0, -x * 0.12)), Color("#f4f4f4")])
	return parts

static func _donutflug(_color: Color) -> Array:
	var parts := [[Toon.ring(0.55, 1.5), Toon.at(0, 0, 0), Color("#e0a35c")], [Toon.ring(0.62, 1.42), Toon.at(0, 0.12, 0, Vector3.ZERO, Vector3(1, 0.95, 1)), Color("#ff86bd")]]
	for i in 12:
		var angle := i * 0.72
		parts.append([Toon.pill(0.05, 0.26), Toon.at(cos(angle) * (0.85 + (i % 3) * 0.15), 0.56 - (i % 3) * 0.02, sin(angle) * (0.85 + (i % 3) * 0.15), Vector3(PI / 2.0, i * 1.1, 0)), [Color.WHITE, Color("#ffe04a"), Color("#6fdcff")][i % 3]])
	return parts

static func _papierboot(_color: Color) -> Array:
	var paper := Color("#fbf7ea")
	return [[Toon.tube(0.35, 1.15, 0.75), Toon.at(0, 0.3, 0, Vector3.ZERO, Vector3(0.65, 1, 1.6)), paper], [Toon.tube(0.75, 0.0, 1.5), Toon.at(0, 1.1, 0, Vector3.ZERO, Vector3(0.35, 1, 1.1)), Color("#eee6d0")]]


## Spitze Felsen, die aus dem Wasser ragen, mit Schaumring.
static func _needle(rock: Color, top: Color, foam: Color) -> Array:
	return [
		[Toon.tube(1.7, 0.5, 6.0), Toon.at(0, 2.2, 0, Vector3(0.05, 0, 0.07)), rock], [Toon.tube(1.2, 0.3, 3.6), Toon.at(1.5, 1.2, 0.5, Vector3(0, 0, -0.14)), rock.lightened(0.1)],
		[Toon.tube(1.0, 0.25, 2.6), Toon.at(-1.3, 0.9, -0.7, Vector3(0.1, 0, 0.12)), rock.darkened(0.1)], [Toon.ball(0.75), Toon.at(-0.35, 5.2, 0.25, Vector3.ZERO, Vector3(1, 0.5, 1)), top],
		[Toon.ring(1.7, 2.35), Toon.at(0.1, 0.03, 0, Vector3.ZERO, Vector3(1.2, 0.22, 1)), foam]]

static func _felsnadel_lava(_color: Color) -> Array: return _needle(Color("#3a303e"), Toon.lit(Color("#ff8a2a")), Toon.lit(Color("#ffc04a")))

static func _pinguine_schwimmen(_color: Color) -> Array:
	var parts := []
	for i in 3:
		var at := Vector3(i * 1.3 - 1.3, sin(i * 2.0) * 0.5, absf(i - 1.0) * 1.2)
		parts.append_array([[Toon.ball(0.36), Toon.at(at.x, at.y, at.z, Vector3.ZERO, Vector3(1, 0.95, 2.1)), Color("#2b3148")], [Toon.ball(0.3), Toon.at(at.x, at.y - 0.12, at.z - 0.05, Vector3.ZERO, Vector3(0.95, 0.9, 2.0)), Color.WHITE],
			[Toon.tube(0.1, 0.0, 0.35), Toon.at(at.x, at.y, at.z - 0.9, Vector3(-PI / 2.0, 0, 0)), Color("#ffae2a")]])
		for side: float in [-1.0, 1.0]:
			parts.append([Toon.pill(0.1, 0.65), Transform3D(Basis(Vector3.UP, side * 0.6) * Basis(Vector3.BACK, PI / 2.0) * Basis.from_scale(Vector3(0.35, 1, 1)), at + Vector3(side * 0.5, 0.05, 0.05)), Color("#2b3148")])
	return parts
