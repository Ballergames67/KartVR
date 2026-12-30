class_name Scenery
extends Node3D
## Landschaft, Himmel und Deko der gewählten Strecke. Was wo steht, legt TrackList fest.

## Große feste Dinge in der Luft bleiben 8 m über der Fahrbahn, alles andere (Schwärme) 4,5 m und damit über Kopfhöhe.
const SOLID_IN_AIR: Array[String] = ["felsinsel", "wal", "balloon", "asteroiden", "satelliten", "ufos", "flugautos"]

const CELL := 6.0
## So oft wird ein Geländefeld abseits der Straße je Richtung geteilt.
const FINE := 2
## Strecken mit sehr vielen Arten von Deko: Kacheln dort um diesen Faktor größer, für Bäume und für alles übrige,
## sonst werden es mehr als 300 Zeichenaufrufe.
const CROWDED := {
	adlerhorst = [1.6, 2.0], bibliothek = [1.0, 1.6], bonbontal = [1.1, 1.9], dschungeltempel = [1.6, 2.0], frostgipfel = [1.2, 1.6],
	herbstwald = [1.0, 1.6], kirschhain = [1.0, 1.6], klippen = [1.0, 1.6], korallenriff = [1.4, 2.2], kristallhoehle = [1.0, 1.6], mondbasis = [1.0, 1.6],
	pilzwald = [1.1, 1.6], sonnenwiese = [1.2, 1.9], spielzeugkiste = [1.0, 1.6], sternenbahn = [1.0, 1.9], saturnringe = [1.6, 1.6], galaxie = [1.0, 1.6], wasserfall = [1.6, 1.6], winterdorf = [1.0, 1.6],
}
const MARGIN := 130.0
const REACH := 90.0
## Trümmer, die im All in beliebiger Lage treiben. Alles andere steht dort aufrecht.
const TUMBLING: Array[String] = ["asteroid", "spacecrystal", "starlet", "ringeis", "ringfels"]
## Modelle, die zur Straße schauen statt zufällig gedreht zu sein.
const FACING: Array[String] = ["sign", "lamp", "snowman", "sunflower", "lollipop", "donut", "parasol", "starlet"]
## Platzbedarf für große Modelle, sonst 1,2 m.
const RADIUS := {tower = 7.5, jungletree = 2.4, oak = 2.4, volcano = 30.0, peak = 30.0, temple = 13.0, cake = 7.5, windmill = 5.0, barn = 8.0,
	hut = 5.0, cabin = 6.0, igloo = 4.5, stand = 20.0, lighthouse = 7.0, wheel = 9.0, spire = 7.0, skull = 4.0, totem = 3.0, boat = 5.0}
## Feine Modelle für die einfachen Einzelstücke aus marks: alter Name -> [Modell, Größe, schaut zur Straße].
const FINER := {hut = ["strandbar", 1.2, true], cabin = ["almhuette", 1.1, true], igloo = ["iglu", 1.7, true], peak = ["bergspitze", 1.0, false], volcano = ["vulkanberg", 1.0, false],
	skull = ["lavagolem", 1.0, true], wheel = ["riesenrad", 1.35, true], spire = ["funkturm", 1.25, false], blimp = ["zeppelin", 1.6, false], temple = ["maya_pyramide", 1.8, true], totem = ["steinkopf", 1.3, true],
	cake = ["torte", 1.35, false], planet = ["planet_krater", 1.0, false], ringplanet = ["planet_ringe", 0.75, false], planet2 = ["planet_ozean", 1.0, false], rocket = ["weltraumrakete", 1.5, false], station = ["raumstation", 2.0, false]}
## Bewegte Teile: Modell -> Lage und Tempo.
const SPINNING := {windmill = [Vector3(0, 10.4, 3.0), 0.7], wheel = [Vector3(0, 18.5, 0), 0.18]}

var track: Track
var spec: Dictionary
var _rng := RandomNumberGenerator.new()
static var _far_shader: Shader
## Grate und Rinnen im Gelände abseits der Strecke, Rippen und Absätze an Felshängen
var _ridges := _noise(FastNoiseLite.FRACTAL_RIDGED, 0.0085, 4, 3)
var _ribs := _noise(FastNoiseLite.FRACTAL_RIDGED, 0.05, 2, 8)
var _origin := Vector2.ZERO
var _size := Vector2i.ZERO
var _heights := PackedFloat32Array()  ## fertige Geländehöhe
var _clear := PackedFloat32Array()    ## Abstand zur Straßenmitte, Brücken eingeschlossen
## Belegte Plätze (x, z, Radius), nach Feldern von 16 m sortiert. Jeder Platz steht in allen Feldern, die er berührt.
var _taken: Dictionary[Vector2i, PackedVector3Array] = {}
## Nächster Punkt der Strecke je Rasterfeld
var _near := PackedInt32Array()
var _spinners: Array = []
## Portale, Becken und Deko der Passagen
var world: RideWorld
var _sea_plane: MeshInstance3D
## Bögen, Girlanden, Riesenfiguren und Bewegliches
var decor: Decor
## Material des Geländes, auch die Ufer der Becken benutzen es
var ground_paint: ShaderMaterial


func build(p_track: Track) -> void:
	track = p_track
	spec = track.spec
	_rng.seed = 7
	_atmosphere()
	_measure()
	if not spec.get("space", false):
		_terrain()
	if spec.has("liquid"):
		_liquid()
	world = RideWorld.new()
	world.sea_plane = _sea_plane
	add_child(world)
	world.build(track, self)
	for mark: Array in spec.get("marks", []):
		_mark(mark)
	Hazards.reserve(track, self)
	var tunnels := Tunnels.new()
	add_child(tunnels)
	tunnels.build(track, self)
	var stunts := StuntWorld.new()
	add_child(stunts)
	stunts.build(track, self)
	var cuts := CutWorld.new()
	add_child(cuts)
	cuts.build(track, self)
	decor = Decor.new()
	add_child(decor)
	decor.build(track, self, world)
	for wish: Array in spec.get("landmarks", []):
		_landmark(wish)
	for wish: Array in Decor.SETS.get(spec.id, {}).get("giants", []):
		_landmark(wish)
	for wish: Array in spec.scatter:
		_scatter(wish)
	for wish: Array in spec.get("air", []):
		_air(wish)
	_backdrop()
	_gate()
	_curve_signs()
	_verge()
	if spec.has("flakes"):
		var wish: Array = spec.flakes
		world.dry.append(floaters(wish[0], wish[1], wish[2] * 2.0, wish[3]))
	Props.forget()


func _process(delta: float) -> void:
	for spinner: Array in _spinners:
		spinner[0].rotate_object_local(Vector3.BACK, spinner[1] * delta)


# --- Licht und Himmel ---

func _atmosphere() -> void:
	var sky_material := ShaderMaterial.new()
	sky_material.shader = Toon.styled(preload("res://shaders/sky.gdshader"), spec.get("sky_style", 0))
	var names := ["top", "horizon", "bottom", "sun"]
	for i in 4:
		sky_material.set_shader_parameter(names[i], spec.sky[i])
	sky_material.set_shader_parameter("stars", spec.get("stars", 0.0))
	sky_material.set_shader_parameter("nebula", spec.get("nebula", Color.BLACK))
	sky_material.set_shader_parameter("cirrus", maxf(spec.get("cirrus", 0.0), minf(spec.clouds / 24.0, 1.0)))
	sky_material.set_shader_parameter("cirrus_color", spec.get("cirrus_color", Color.WHITE))
	var sky := Sky.new()
	sky.sky_material = sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = spec.light[2]
	# Weniger Streulicht, mehr Sonne: so werfen die Oberflächen Schatten und Glanz.
	env.ambient_light_energy = spec.light[3] * 0.72
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	if spec.fog > 0.0:
		env.fog_enabled = true
		env.fog_light_color = spec.get("fog_color", spec.sky[1])
		env.fog_density = spec.fog
		env.fog_sky_affect = 0.0
	$"../WorldEnvironment".environment = env
	# Dieselben Farben spiegeln sich in allen Modellen.
	RenderingServer.global_shader_parameter_set("himmel_oben", spec.sky[0])
	RenderingServer.global_shader_parameter_set("himmel_rand", spec.sky[1])
	RenderingServer.global_shader_parameter_set("himmel_boden", (spec.ground[0] as Color).lerp(spec.sky[2], 0.4) if spec.has("ground") else spec.sky[2])
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 5.0
	env.tonemap_exposure = 0.86
	var sun: DirectionalLight3D = $"../Sun"
	sun.light_color = spec.light[0]
	sun.light_energy = spec.light[1] * 1.3
	sun.rotation_degrees = spec.light[4]
	RenderingServer.global_shader_parameter_set("sonne", sun.basis.z)


# --- Gelände ---

## Trägt die Strecke in ein Raster ein: daraus folgen Geländehöhe und freie Plätze.
func _measure() -> void:
	var box := Rect2(track.points[0].x, track.points[0].z, 0, 0)
	var mean := 0.0
	for p in track.points:
		box = box.expand(Vector2(p.x, p.z))
		mean += p.y / track.points.size()
	box = box.grow(MARGIN)
	_origin = box.position
	_size = Vector2i(ceili(box.size.x / CELL) + 1, ceili(box.size.y / CELL) + 1)
	var count := _size.x * _size.y
	var sums := PackedFloat32Array()
	var weights := PackedFloat32Array()
	var ground := PackedFloat32Array()
	_clear.resize(count)
	_clear.fill(REACH)
	_near.resize(count)
	ground.resize(count)
	ground.fill(REACH)
	sums.resize(count)
	weights.resize(count)
	# Unter Brücken darf kein Hügel durch die Fahrbahn stoßen: höchstens so hoch wie die Fahrbahn minus Freiraum.
	var roof := PackedFloat32Array()
	roof.resize(count)
	roof.fill(INF)
	var bridges := track.zones("bridges")
	var reach := int(REACH / CELL)
	for i in range(0, track.points.size(), 4):
		var p := track.points[i]
		# In Steilkurven zählt die Höhe der Innenseite, und ein Looping formt kein Gelände.
		p.y = track.base[i]
		if track.loop_at(i * track.spacing):
			continue
		var on_bridge := track.in_zone(i * track.spacing, bridges)
		var under := 0.0
		if on_bridge:
			under = lerpf(0.8, 4.5, smoothstep(0.0, 14.0, _to_end(i * track.spacing, bridges)))
		var middle := Vector2i(((Vector2(p.x, p.z) - _origin) / CELL).round())
		for zi in range(maxi(0, middle.y - reach), mini(_size.y, middle.y + reach + 1)):
			for xi in range(maxi(0, middle.x - reach), mini(_size.x, middle.x + reach + 1)):
				var dx := _origin.x + xi * CELL - p.x
				var dz := _origin.y + zi * CELL - p.z
				var gap := dx * dx + dz * dz
				var k := zi * _size.x + xi
				if gap < _clear[k] * _clear[k]:
					_clear[k] = sqrt(gap)
					_near[k] = i
				if on_bridge:
					roof[k] = minf(roof[k], p.y - under + maxf(0.0, sqrt(gap) - track.wall - 5.0) * 0.55)
					continue
				if gap < ground[k] * ground[k]:
					ground[k] = sqrt(gap)
				var weight := 1.0 / pow(gap + 4.0, 3.0)
				sums[k] += p.y * weight
				weights[k] += weight
	# Weit weg von der Straße zählt die mittlere Höhe.
	var far_weight := 1.0 / pow(70.0 * 70.0, 3.0)
	_heights.resize(count)
	for k in count:
		var x := _origin.x + (k % _size.x) * CELL
		var z := _origin.y + (k / _size.x) * CELL
		_heights[k] = _shape(x, z, (sums[k] + mean * far_weight) / (weights[k] + far_weight), ground[k], _clear[k])
		_heights[k] = minf(_heights[k], roof[k])
	_abyss()
	if not spec.get("space", false):
		_mounds()
		_trenches()
	if not spec.get("space", false):
		for ride in track.rides:
			_carve(ride)


## Hebt das Gelände neben Tunneln an, sodass die Straße durch einen Berg führt. Den Deckel baut Tunnels.
func _mounds() -> void:
	var list := track.zones("tunnels")
	for n in list.size():
		var zone := list[n]
		if Tunnels.THEMES[Tunnels.theme_of(spec, mini(n, spec.tunnels.size() - 1))].cover != "berg":
			continue
		# Andere Teile der Strecke bleiben frei.
		var others := PackedVector2Array()
		var middle := (zone.x + zone.y) / 2.0
		var centre := track.frame_at(middle).origin
		var reach := (zone.y - zone.x) / 2.0 + track.wall + 60.0
		for i in range(0, track.points.size(), 5):
			var away := absf(wrapf(i * track.spacing - middle, -track.length / 2.0, track.length / 2.0)) - (zone.y - zone.x) / 2.0
			var p := track.points[i]
			if away > 30.0 and Vector2(p.x - centre.x, p.z - centre.z).length() < reach + 40.0:
				others.append(Vector2(p.x, p.z))
		for k in _heights.size():
			if _clear[k] < track.wall + 6.5 or _clear[k] > track.wall + 46.0:
				continue
			var spot := _origin + Vector2(k % _size.x, k / _size.x) * CELL
			if spot.distance_to(Vector2(centre.x, centre.z)) > reach:
				continue
			var found := track.locate_near(Vector3(spot.x, 0, spot.y), middle, int((zone.y - zone.x) / 2.0 / track.spacing) + 4)
			if found.offset <= zone.x or found.offset >= zone.y:
				continue
			var keep := 1.0
			for other in others:
				keep = minf(keep, smoothstep(track.wall + 6.0, track.wall + 26.0, other.distance_to(spot)))
			var top := found.frame.origin.y + Tunnels.cover_height(track, zone, found.offset, absf(found.lateral))
			_heights[k] = lerpf(_heights[k], maxf(_heights[k], top), keep)


## Unter Stegen fällt das Gelände ab, durch tiefen Boden führt der Weg ebenerdig.
func _trenches() -> void:
	for cut in track.cuts:
		var box := Rect2(cut.points[0].x, cut.points[0].z, 0, 0)
		for p in cut.points:
			box = box.expand(Vector2(p.x, p.z))
		box = box.grow(22.0)
		var start := Vector2i(((box.position - _origin) / CELL).floor()).maxi(0)
		var stop := Vector2i(((box.end - _origin) / CELL).ceil())
		for zi in range(start.y, mini(stop.y, _size.y - 1) + 1):
			for xi in range(start.x, mini(stop.x, _size.x - 1) + 1):
				var k := zi * _size.x + xi
				var spot := _origin + Vector2(xi, zi) * CELL
				var found := cut.locate(Vector3(spot.x, 0, spot.y))
				var gap := absf(found.y)
				if found.x < -4.0 or found.x > cut.length + 4.0 or gap > 20.0:
					continue
				var line := cut.frame_at(found.x).origin.y
				# Direkt an der Strecke bleibt der Boden, wie er ist.
				var free := smoothstep(track.wall + 0.5, track.wall + 9.0, _clear[k])
				if cut.kind == Cut.MUD:
					_heights[k] = lerpf(lerpf(_heights[k], minf(_heights[k], line - 0.7), 1.0 - free), line - 0.35, free * (1.0 - smoothstep(6.0, 18.0, gap)))
				else:
					var deep := minf(_heights[k], line - 7.5)
					_heights[k] = lerpf(minf(_heights[k], line - 0.8) if gap < 7.0 else _heights[k], deep, free * (1.0 - smoothstep(6.0, 18.0, gap)))


## Formt das Gelände an einer Passage: Schlucht unter dem Flug, Becken um das Wasser.
func _carve(ride: Ride) -> void:
	var path := PackedVector3Array()
	var gap_s := 3.0
	var count := int(ride.length() / gap_s)
	var box := Rect2()
	for i in count + 1:
		var p := track.frame_at(ride.from + i * gap_s).origin
		path.append(p)
		box = Rect2(p.x, p.z, 0, 0) if i == 0 else box.expand(Vector2(p.x, p.z))
	box = box.grow(56.0)
	# Andere Teile der Strecke behalten ihren Boden.
	var others := PackedVector2Array()
	var s := 0.0
	while s < track.length:
		var away := absf(wrapf(s - (ride.from + ride.to) / 2.0, -track.length / 2.0, track.length / 2.0)) - ride.length() / 2.0
		var p := track.frame_at(s).origin
		if away > 70.0 and box.has_point(Vector2(p.x, p.z)):
			others.append(Vector2(p.x, p.z))
		s += 6.0
	var start := Vector2i(((box.position - _origin) / CELL).floor()).maxi(0)
	var stop := Vector2i(((box.end - _origin) / CELL).ceil())
	for zi in range(start.y, mini(stop.y, _size.y - 1) + 1):
		for xi in range(start.x, mini(stop.x, _size.x - 1) + 1):
			if _clear[zi * _size.x + xi] > 56.0:
				continue
			var spot := _origin + Vector2(xi, zi) * CELL
			var best := INF
			var at := 0
			# Erst grob suchen, dann rund um den besten Treffer genau.
			for i in range(0, path.size(), 5):
				var gap := (path[i].x - spot.x) * (path[i].x - spot.x) + (path[i].z - spot.y) * (path[i].z - spot.y)
				if gap < best:
					best = gap
					at = i
			if best > 62.0 * 62.0:
				continue
			for i in range(maxi(at - 4, 0), mini(at + 5, path.size())):
				var gap := (path[i].x - spot.x) * (path[i].x - spot.x) + (path[i].z - spot.y) * (path[i].z - spot.y)
				if gap < best:
					best = gap
					at = i
			if best > 56.0 * 56.0:
				continue
			# Vor und hinter den Portalen bleibt die Straße, wie sie ist.
			if at in [0, path.size() - 1]:
				var dir := track.frame_at(ride.from + at * gap_s).basis.z * (1.0 if at == 0 else -1.0)
				if (Vector3(spot.x, 0, spot.y) - path[at]).dot(dir) > 0.5:
					continue
			var keep := 1.0
			for other in others:
				keep = minf(keep, smoothstep(track.wall + 5.0, track.wall + 22.0, other.distance_to(spot)))
			if keep <= 0.0:
				continue
			var k := zi * _size.x + xi
			_heights[k] = lerpf(_heights[k], _carved(ride, at * gap_s, sqrt(best), path[at].y, _heights[k], spot), keep)


func _carved(ride: Ride, s: float, gap: float, line: float, before: float, spot: Vector2) -> float:
	var end := RideWorld.edge(ride, s)
	if ride.mode == Ride.PLANE:
		var bumps := 2.6 * sin(spot.x * 0.11) * cos(spot.y * 0.13)
		var deep := line - ride.depth + bumps * smoothstep(8.0, 18.0, gap)
		return lerpf(minf(before, deep), before, maxf(smoothstep(ride.half + 5.0, ride.half + 34.0, gap), 1.0 - smoothstep(4.0, 24.0, end)))
	var wide := RideWorld.wide_at(track, ride, s)
	var bed := RideWorld.bed_at(track, ride, s)
	if ride.sea or ride.open:
		return lerpf(minf(before, bed - 1.2), before, smoothstep(wide + 6.0, wide + 32.0, gap))
	if gap < wide + 5.0:
		return minf(bed - 1.8, ride.level - 2.5)
	return lerpf(RideWorld.bank_at(track, ride, s) - 0.4, before, smoothstep(wide + 15.0, wide + 42.0, gap))


## Abstand zum Ende der Zone, in der offset liegt.
func _to_end(offset: float, list: Array[Vector2]) -> float:
	var best := 0.0
	for zone in list:
		for turn in [-track.length, 0.0, track.length]:
			if offset + turn >= zone.x and offset + turn <= zone.y:
				best = maxf(best, minf(offset + turn - zone.x, zone.y - offset - turn))
	return best


## Geländehöhe aus der Höhe der nächsten Straße und dem Abstand zu ihr.
func _shape(x: float, z: float, road_height: float, gap: float, clear: float) -> float:
	if track.mirrored:
		x = -x
	var hills: float = spec.get("hills", 0.0)
	var bumps := hills * (0.5 + 0.35 * sin(x * 0.043 + sin(z * 0.031) * 1.3) + 0.3 * cos(z * 0.051 + x * 0.017) + 0.15 * sin(x * 0.11 + z * 0.09))
	var rim: float = spec.get("rim", 0.0) * smoothstep(50.0, 90.0, gap)
	if _wild():
		# Abseits der Strecke Bergrücken und Taleinschnitte statt glatter Wellen.
		var far := smoothstep(track.wall + 24.0, track.wall + 60.0, clear)
		if far > 0.0:
			var ridge := clampf(_ridges.get_noise_2d(x, z) * 0.6 + 0.5, 0.0, 1.0)
			bumps *= 1.0 + far * (ridge * 1.3 - 0.45)
			rim *= lerpf(1.0, 0.42 + 1.15 * ridge, far)
	var natural: float = road_height * 0.85 + bumps + rim
	if spec.has("island"):
		var shore: float = track.wall + spec.island
		natural = lerpf(road_height + bumps * 0.6, spec.liquid_level - 6.0, smoothstep(track.wall + 9.0, shore, gap))
	return lerpf(road_height - 0.7, natural, smoothstep(track.wall + 6.0, track.wall + 34.0, gap))


## Neben offenen Kanten bricht das Gelände ab. 1 = tief, 0 = normal.
func _abyss() -> void:
	if not spec.has("drops") or spec.get("space", false):
		return
	var depth: float = spec.get("abyss", 48.0)
	var count := track.points.size()
	for k in _heights.size():
		var x := _origin.x + (k % _size.x) * CELL
		var z := _origin.y + (k / _size.x) * CELL
		if _clear[k] >= REACH:
			continue
		var best := INF
		var at := 0
		for step in range(-4, 5):
			var i := posmod(_near[k] + step, count)
			var p := track.points[i]
			var gap := (p.x - x) * (p.x - x) + (p.z - z) * (p.z - z)
			if gap < best:
				best = gap
				at = i
		var frame := track.frame_at(at * track.spacing)
		var side := (Vector3(x, 0, z) - frame.origin).dot(frame.basis.x)
		if absf(side) < track.road * 0.4 or not track.is_open(at * track.spacing, signf(side)):
			continue
		_heights[k] = lerpf(track.points[at].y - depth, _heights[k], smoothstep(48.0, 86.0, sqrt(best)))


func _at_grid(values: PackedFloat32Array, x: float, z: float) -> float:
	var gx := clampf((x - _origin.x) / CELL, 0.0, _size.x - 1.001)
	var gz := clampf((z - _origin.y) / CELL, 0.0, _size.y - 1.001)
	var i := int(gz) * _size.x + int(gx)
	var tx := gx - int(gx)
	return lerpf(lerpf(values[i], values[i + 1], tx), lerpf(values[i + _size.x], values[i + _size.x + 1], tx), gz - int(gz))


func ground_height(x: float, z: float) -> float:
	return _at_grid(_heights, x, z)


## Boden oder Wasserspiegel, je nachdem, was höher liegt.
func solid_height(pos: Vector3) -> float:
	return maxf(ground_height(pos.x, pos.z), spec.get("liquid_level", -1000.0))


## Meter bis zur nächsten Straßenmitte, Brücken eingeschlossen.
func road_distance(pos: Vector3) -> float:
	return _at_grid(_clear, pos.x, pos.z)


static func _noise(kind: int, frequency: float, octaves: int, seed_: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.fractal_type = kind as FastNoiseLite.FractalType
	n.frequency = frequency
	n.fractal_octaves = octaves
	n.seed = seed_
	return n


## Natur, also keine Dielen, Tischdecke oder Betonplatten.
func _wild() -> bool:
	return not spec.get("ground_style", 0) in [6, 7, 9]


func _terrain() -> void:
	var material := ShaderMaterial.new()
	ground_paint = material
	material.shader = Toon.styled(preload("res://shaders/ground.gdshader"), spec.get("ground_style", 0))
	material.set_shader_parameter("accent", spec.get("ground_accent", Color.WHITE))
	material.set_shader_parameter("rock", spec.get("rock", Color(0.5, 0.47, 0.52)))
	# In Kacheln, damit nur Sichtbares gezeichnet wird. Gerechnet wird auf allen Kernen.
	var tile := 28
	var tiles: Array[Rect2i] = []
	for tz in range(0, _size.y - 1, tile):
		for tx in range(0, _size.x - 1, tile):
			tiles.append(Rect2i(tx, tz, mini(tile, _size.x - 1 - tx), mini(tile, _size.y - 1 - tz)))
	var slopes := PackedVector3Array()
	slopes.resize(_heights.size())
	for k in _heights.size():
		var gx := k % _size.x
		var y := _heights[k]
		var left := _heights[k - 1] if gx > 0 else y
		var right := _heights[k + 1] if gx < _size.x - 1 else y
		var up := _heights[k - _size.x] if k >= _size.x else y
		var down := _heights[k + _size.x] if k + _size.x < _heights.size() else y
		slopes[k] = Vector3(left - right, 2.0 * CELL, up - down).normalized()
	var ready: Array[Array] = []
	ready.resize(tiles.size())
	var job := WorkerThreadPool.add_group_task(func(i: int) -> void: ready[i] = _terrain_tile(tiles[i], slopes), tiles.size(), -1, true)
	WorkerThreadPool.wait_for_group_task_completion(job)
	for arrays in ready:
		if arrays.is_empty():
			continue
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, material)
		Toon.instance(mesh, self)


## Eine Kachel. Abseits der Straße sind die Felder feiner geteilt: Hänge bekommen Rippen und Absätze, Flaches kleine Buckel.
## Nur das Bild ändert sich, _heights bleibt, damit Deko und Fahrbahn stehen, wo sie sind.
func _terrain_tile(area: Rect2i, slopes: PackedVector3Array) -> Array:
	var level: float = spec.get("liquid_level", -1000.0)
	var highest := level - 100.0
	for gz in range(area.position.y, area.end.y + 1):
		for gx in range(area.position.x, area.end.x + 1):
			highest = maxf(highest, _heights[gz * _size.x + gx])
	if highest < level - 1.0:
		return []
	var wild := _wild()
	var parts := FINE if wild else 1
	var step := CELL / parts
	var wide := area.size.x * parts + 1
	var high := area.size.y * parts + 1
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	verts.resize(wide * high)
	normals.resize(wide * high)
	colors.resize(wide * high)
	# Rand von einem Feld, damit die Neigung auch an der Kachelkante stimmt.
	var lift := PackedFloat32Array()
	lift.resize((wide + 2) * (high + 2))
	var from := track.wall + 12.0
	if wild:
		for zi in high + 2:
			for xi in wide + 2:
				var x := _origin.x + area.position.x * CELL + (xi - 1) * step
				var z := _origin.y + area.position.y * CELL + (zi - 1) * step
				var gap := _at_grid(_clear, x, z)
				if gap <= from:
					continue
				var y := _at_grid(_heights, x, z)
				var gx := clampi(int((x - _origin.x) / CELL + 0.5), 0, _size.x - 1)
				var gz := clampi(int((z - _origin.y) / CELL + 0.5), 0, _size.y - 1)
				var steep := smoothstep(0.03, 0.3, 1.0 - slopes[gz * _size.x + gx].y)
				var rib := _ribs.get_noise_2d(x, z)
				# Absätze: der Hang springt in Stufen, deren Kanten verrauscht sind.
				var t := y * 0.13 + rib * 0.55
				var ledge := smoothstep(0.35, 0.9, t - floorf(t)) - (t - floorf(t))
				lift[zi * (wide + 2) + xi] = smoothstep(from, from + 16.0, gap) * (0.18 * rib + steep * (1.5 * rib + 2.6 * ledge))
	for zi in high:
		for xi in wide:
			var i := zi * wide + xi
			var gx := area.position.x + xi / parts
			var gz := area.position.y + zi / parts
			var tx := float(xi % parts) / parts
			var tz := float(zi % parts) / parts
			var k := gz * _size.x + gx
			var normal := slopes[k]
			var y := _heights[k]
			if tx > 0.0 or tz > 0.0:
				var kx := k + (1 if tx > 0.0 else 0)
				var kz := _size.x if tz > 0.0 else 0
				normal = slopes[k].lerp(slopes[kx], tx).lerp(slopes[k + kz].lerp(slopes[kx + kz], tx), tz)
				y = lerpf(lerpf(_heights[k], _heights[kx], tx), lerpf(_heights[k + kz], _heights[kx + kz], tx), tz)
			var x := _origin.x + gx * CELL + tx * CELL
			var z := _origin.y + gz * CELL + tz * CELL
			var hollow := 0.0
			if wild:
				var n := (zi + 1) * (wide + 2) + xi + 1
				var dx := lift[n + 1] - lift[n - 1]
				var dz := lift[n + wide + 2] - lift[n - wide - 2]
				normal = (normal / normal.y - Vector3(dx, 0, dz) / (2.0 * step)).normalized()
				hollow = clampf((lift[n + 1] + lift[n - 1] + lift[n + wide + 2] + lift[n - wide - 2]) * 0.25 - lift[n], -0.6, 0.6)
				y += lift[n]
			verts[i] = Vector3(x, y, z)
			normals[i] = normal
			# Steile Hänge und Mulden dunkler, Kanten heller, das macht die Formen lesbar.
			var color := _tone(_at_grid(_clear, x, z), x, z).darkened(clampf((0.93 - normal.y) * 0.5, 0.0, 0.2))
			color = color.darkened(hollow * 0.5) if hollow > 0.0 else color.lightened(-hollow * 0.25)
			if wild:
				# Trockene und satte Flecken, dazu im Alphawert Streifen für den Fels: 1 hell, 0 dunkel.
				var dry := _ribs.get_noise_2d(x * 0.31 + 90.0, z * 0.31)
				color = color.lerp(Color(color.r * 1.18, color.g * 1.02, color.b * 0.8) if dry > 0.0 else Color(color.r * 0.72, color.g * 0.82, color.b * 0.8), minf(absf(dry) * 1.1, 0.7) * smoothstep(track.wall + 1.0, track.wall + 14.0, _at_grid(_clear, x, z)))
				color.a = clampf(0.62 + 0.5 * _ribs.get_noise_2d(x * 0.8 + 40.0, z * 0.8 + y * 0.5) - hollow * 0.6, 0.0, 1.0)
			colors[i] = color
	for zi in area.size.y:
		for xi in area.size.x:
			var gap := _clear[(area.position.y + zi) * _size.x + area.position.x + xi]
			# Am Straßenrand reicht das grobe Feld, dort ist nichts verschoben.
			var fine := parts if gap > from - CELL * 1.5 else 1
			var by := parts / fine
			for fz in fine:
				for fx in fine:
					var i := (zi * parts + fz * by) * wide + xi * parts + fx * by
					var below := i + wide * by
					# Die Teilung folgt der kürzeren Diagonale, so laufen Grate nicht im Zickzack.
					if absf(verts[i].y - verts[below + by].y) < absf(verts[i + by].y - verts[below].y):
						indices.append_array([i, i + by, below + by, i, below + by, below])
					else:
						indices.append_array([i, i + by, below, i + by, below + by, below])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	return arrays


## Farbe des Geländes je nach Abstand zur Strecke
func _tone(gap: float, x: float, z: float) -> Color:
	var tone := clampf((gap - track.wall - 3.0) / 45.0 + 0.25 * sin(x * 0.07) * cos(z * 0.06), 0.0, 1.0)
	return (spec.ground[0] as Color).lerp(spec.ground[1], tone)


func ground_color(x: float, z: float) -> Color:
	return _tone(_at_grid(_clear, x, z), x, z)


func _liquid() -> void:
	var material := ShaderMaterial.new()
	material.shader = Toon.styled(preload("res://shaders/liquid.gdshader"), spec.get("liquid_style", 0))
	material.set_shader_parameter("deep", spec.liquid[0])
	material.set_shader_parameter("bright", spec.liquid[1])
	material.set_shader_parameter("foam", spec.liquid[2])
	material.set_shader_parameter("speed", spec.get("liquid_speed", 1.0))
	material.set_shader_parameter("sky", spec.sky[1])
	var plane := PlaneMesh.new()
	plane.size = Vector2(1600, 1600)
	var middle := _origin + Vector2(_size) * CELL / 2.0
	_sea_plane = Toon.instance(plane, self, Toon.at(middle.x, spec.liquid_level, middle.y))
	_sea_plane.material_override = material


# --- Deko ---

func _mark(mark: Array) -> void:
	var kind: String = mark[0]
	var size: float = mark[3]
	var base := 0.0
	if kind == "boat":
		base = spec.liquid_level
	elif not spec.get("space", false):
		# Am tiefsten Punkt der Grundfläche aufsetzen, damit nichts über dem Hang schwebt.
		var foot: float = RADIUS.get(kind, 3.0) * size * 0.7
		base = INF
		for corner: Vector2 in [Vector2.ZERO, Vector2(foot, 0), Vector2(-foot, 0), Vector2(0, foot), Vector2(0, -foot)]:
			base = minf(base, ground_height(mark[1] + corner.x, mark[2] + corner.y))
	if mark[5] == 0.0:
		reserve(Vector3(mark[1], 0, mark[2]), RADIUS.get(kind, 3.0) * size)
	if FINER.has(kind) and Props.packs_have(FINER[kind][0]):
		var finer: Array = FINER[kind]
		var turn := _to_road(mark[1], mark[2]) if finer[2] else deg_to_rad(mark[4])
		var piece: Node3D
		if Props.reach(finer[0]) * size < 25.0:
			piece = Props.single_piece(finer[0])
			add_child(piece)
		else:  # Berge und Planeten bleiben immer fein
			piece = Toon.instance(Props.mesh(finer[0]), self)
		piece.transform = Toon.at(mark[1], base + mark[5], mark[2], Vector3(0, turn, 0), Vector3.ONE * size * finer[1])
		return
	var node := Toon.instance(Props.mesh(kind), self, Toon.at(mark[1], base + mark[5], mark[2], Vector3(0, deg_to_rad(mark[4]), 0), Vector3.ONE * size))
	if SPINNING.has(kind) and not Props.packs_have(kind):
		var blades := Toon.instance(Props.mesh(kind + "_blades"), node, Transform3D(Basis.IDENTITY, SPINNING[kind][0]))
		_spinners.append([blades, SPINNING[kind][1]])


## Drehung, mit der ein Modell (Front -Z) von diesem Ort zur nächsten Stelle der Straße schaut.
func _to_road(x: float, z: float) -> float:
	var best := INF
	var turn := 0.0
	var along := 0.0
	while along < track.length:
		var spot := track.frame_at(along).origin
		var away := Vector2(spot.x - x, spot.z - z)
		if away.length() < best:
			best = away.length()
			turn = atan2(-away.x, -away.y)
		along += 5.0
	return turn


## Großes Einzelstück: sucht sich selbst freie Plätze nahe der Strecke und schaut zur Straße.
func reserve(pos: Vector3, room: float) -> void:
	for x in range(floori((pos.x - room) / 16.0), floori((pos.x + room) / 16.0) + 1):
		for z in range(floori((pos.z - room) / 16.0), floori((pos.z + room) / 16.0) + 1):
			var key := Vector2i(x, z)
			var list: PackedVector3Array = _taken.get(key, PackedVector3Array())
			list.append(Vector3(pos.x, pos.z, room))
			_taken[key] = list


func is_taken(pos: Vector3, room: float) -> bool:
	for x in range(floori((pos.x - room) / 16.0), floori((pos.x + room) / 16.0) + 1):
		for z in range(floori((pos.z - room) / 16.0), floori((pos.z + room) / 16.0) + 1):
			for other: Vector3 in _taken.get(Vector2i(x, z), PackedVector3Array()):
				var reach := other.z + room
				if (other.x - pos.x) * (other.x - pos.x) + (other.y - pos.z) * (other.y - pos.z) < reach * reach:
					return true
	return false


## Entlastet eine überforderte Brille: Feines nur noch ganz nah, Bewegliches weg.
func thin_out() -> void:
	decor.hide_movers()
	for node: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		if node.visibility_range_begin > 20.0:
			node.visibility_range_begin *= 0.6
		elif node.visibility_range_end > 20.0 and node.visibility_range_end < 80.0:
			node.visibility_range_end *= 0.6


func _landmark(wish: Array) -> void:
	var kind: String = wish[0]
	var size: float = wish[2]
	var space: bool = spec.get("space", false)
	var room := Props.reach(kind) * size
	var placed := 0
	var start := _rng.randf()
	for attempt in 160:
		if placed == wish[1]:
			return
		var along := fposmod(start + float(placed) / wish[1] + (attempt % 40) * 0.0243, 1.0) * track.length
		var side := 1.0 if attempt % 2 else -1.0
		var far := track.wall + _ride_room(along) + room + 2.5 + (attempt / 40) * 14.0 + (attempt * 0.7 if Props.floats(kind) else 0.0)
		if track.is_open(along, side) and not space:
			continue
		var frame := track.frame_at(along)
		var pos := frame * Vector3(side * far, 0, 0)
		if _at_grid(_clear, pos.x, pos.z) < track.wall + room * 0.9 + 1.5:
			continue
		if is_taken(pos, room * 0.9):
			continue
		if space:
			pos.y += _rng.randf_range(-14.0, 3.0)
		else:
			var low := INF
			for corner: Vector2 in [Vector2.ZERO, Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
				low = minf(low, ground_height(pos.x + corner.x * room * 0.6, pos.z + corner.y * room * 0.6))
			var level: float = spec.get("liquid_level", -1000.0)
			if Props.floats(kind) != (low < level - 0.4) or absf(low - level) < 0.35:
				continue
			pos.y = level if Props.floats(kind) else low
		reserve(pos, room)
		var look := Basis.looking_at(frame.basis.x * side) * Basis(Vector3.UP, PI)
		var node := Props.single_piece(kind)
		add_child(node)
		node.transform = Transform3D(look.scaled(Vector3.ONE * size), pos)
		placed += 1


## Dinge in der Luft über und neben der Strecke: [Modell, Anzahl, Höhe von, bis, Größe].
func _air(wish: Array) -> void:
	for i: int in wish[1]:
		var frame := track.frame_at(track.length * (i + _rng.randf() * 0.6) / wish[1])
		var side := _rng.randf_range(-1.0, 1.0) * (track.wall + 26.0)
		var node := Props.single_piece(wish[0])
		add_child(node)
		node.transform = Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * wish[4]), frame * Vector3(side, _rng.randf_range(wish[2], wish[3]), 0))
		node.position.y += _lift_over_road(wish[0], node.position, wish[4])


## So viel weiter außen muss Deko an einer Passage stehen, damit Wasser und Ufer frei bleiben.
func _ride_room(offset: float) -> float:
	var ride := track.ride_at(offset)
	return 0.0 if ride == null else ride.half - track.wall + (4.0 if ride.mode == Ride.PLANE else 15.0)


## So viel muss etwas Schwebendes höher, damit es nirgends in die Fahrbahn ragt.
func _lift_over_road(kind: String, pos: Vector3, size: float) -> float:
	var box := Props.mesh(kind).get_aabb()
	var room := track.wall + Props.reach(kind) * size
	var gap := 8.0 if kind in SOLID_IN_AIR else 4.5
	var lift := 0.0
	for i in track.points.size():
		var point := track.points[i]
		if Vector2(point.x - pos.x, point.z - pos.z).length() < room:
			lift = maxf(lift, point.y + track.room_at(i * track.spacing).y + gap - pos.y - box.position.y * size)
	return lift


## Ring aus Bergen, Häusern oder Wänden am Horizont. Modell mit Radius 1, wächst mit der Strecke.
func _backdrop() -> void:
	if not spec.has("backdrop"):
		return
	var middle := _origin + Vector2(_size) * CELL / 2.0
	var lowest := INF
	for p in track.points:
		lowest = minf(lowest, p.y)
	var wide := maxf(_size.x, _size.y) * CELL * 0.5 + 60.0
	var node := Toon.instance(Props.mesh("backdrop_" + spec.backdrop), self, Toon.at(middle.x, lowest + spec.get("backdrop_y", -8.0), middle.y, Vector3.ZERO, Vector3(wide, spec.get("backdrop_height", wide), wide)))
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Gebirge und Hügel zeichnet der Geländeshader, mit Struktur in Bergmaß und Dunst in der Himmelsfarbe.
	if node.mesh.has_meta("ferne"):
		var layer: float = node.mesh.get_meta("ferne")
		var material := ShaderMaterial.new()
		if _far_shader == null:   # einmal für alle Strecken, sonst übersetzt ihn die Brille bei jedem Laden neu
			_far_shader = Shader.new()
			_far_shader.code = Toon.styled(preload("res://shaders/ground.gdshader"), 20).code.replace("specular_disabled;", "specular_disabled, fog_disabled;")
		material.shader = _far_shader
		material.set_shader_parameter("nebel", spec.get("fog_color", spec.sky[1]))
		material.set_shader_parameter("nebel_dichte", spec.fog * 0.45)
		material.set_shader_parameter("ferne", layer)
		material.set_shader_parameter("ferne_hell", {4.0: 1.55, 5.0: 1.1, 11.0: 2.0}.get(layer, 1.5))
		material.set_shader_parameter("schichten", node.mesh.get_meta("schichten"))
		node.material_override = material


## Verteilt ein Modell zufällig neben der Strecke.
func _scatter(wish: Array) -> void:
	var kind: String = wish[0]
	var count := roundi(wish[1] * (1.3 if wish[3] <= 25 else 1.1))
	var space: bool = spec.get("space", false)
	var room: float = RADIUS.get(kind, maxf(0.5, Props.reach(kind) * 0.6))
	var places: Array[Transform3D] = []
	var colors: Array[Color] = []
	for attempt in count * 12:
		if places.size() == count:
			break
		# Laternen stehen gleichmäßig, alles andere zufällig.
		var along := float(attempt) / count if kind == "lamp" else _rng.randf()
		var side := -1.0 if (attempt % 2 == 0 if kind == "lamp" else _rng.randf() < 0.5) else 1.0
		var frame := track.frame_at(along * track.length)
		var size := _rng.randf_range(wish[4], wish[5])
		# Nah an der Strecke dichter als weit weg.
		var out: float = track.wall + _ride_room(along * track.length) + lerpf(wish[2], wish[3], pow(_rng.randf(), 1.5))
		var pos := frame * Vector3(side * out, 0, 0)
		if _at_grid(_clear, pos.x, pos.z) < track.wall + wish[2] * 0.8:
			continue
		if is_taken(pos, room * size):
			continue
		if space:
			pos.y += _rng.randf_range(-16.0, 12.0)
		else:
			pos.y = ground_height(pos.x, pos.z) - 0.1
			if pos.y < spec.get("liquid_level", -1000.0) + 0.4:
				continue
		reserve(pos, room * size)
		var turn := Basis(Vector3.UP, _rng.randf() * TAU)
		if kind == "tower":
			turn = Basis(Vector3.UP, PI / 2.0 * _rng.randi_range(0, 3))
		elif kind in FACING or Props.packs_have(kind) and Props.faces(kind):
			# Fertige Modelle schauen nach -Z, die alten aus Grundformen nach +Z.
			turn = Basis.looking_at(frame.basis.x * (-side if Props.packs_have(kind) else side)) * Basis(Vector3.UP, 0.0 if kind == "lamp" else _rng.randf_range(-0.5, 0.5))
		elif space and kind in TUMBLING:
			turn = Basis.from_euler(Vector3(_rng.randf(), _rng.randf(), _rng.randf()) * TAU)
		var stretch := Vector3.ONE * size
		if kind == "tower":
			stretch.y *= _rng.randf_range(0.5, 1.5)
		places.append(Transform3D(turn.scaled_local(stretch), pos))
		colors.append(Props.RAINBOW[_rng.randi() % 6].lightened(0.15) if kind == "gumdrop" else Color.WHITE)
	# Kleinkram verschwindet früher, große Dinge bleiben weit sichtbar.
	var small: bool = wish[3] <= 25
	# Sehr feine Bäume in kleineren Kacheln, sonst wird zu viel auf einmal fein gezeichnet.
	var model: ArrayMesh = Props.mesh(kind)
	var fine := not small and model.surface_get_array_index_len(0) > 24000
	# Niedriges wie Büsche ist in der Ferne kaum zu sehen und muss dort nicht gezeichnet werden.
	var low: bool = model.get_aabb().size.y * wish[5] < 3.0
	# Aufwendige Modelle wechseln früher zur groben Fassung.
	var near_end := (32.0 if small else 38.0 if fine else 46.0) * clampf(sqrt(12000.0 / model.surface_get_array_index_len(0)), 0.68, 1.0)
	# Nah oder fern entscheidet der Abstand zur Kachelmitte: In großen Kacheln stehen grobe Bäume direkt an der Straße.
	var tile := 40.0 if small or fine else 52.0
	var far_end := 120.0 if small else 180.0 if low else 340.0
	if CROWDED.has(spec.id):
		# Kniehohes sieht man dort ab 130 m ohnehin nicht mehr, das schafft Platz für kleine Baumkacheln.
		far_end = minf(far_end, 130.0) if low else far_end
		tile *= CROWDED[spec.id][0 if ModelIndex.WHERE.get(kind, "").begins_with("baum_") else 1]
	Toon.scatter(self, model, Props.mesh(kind, 0.4), places, colors, tile, near_end, far_end)


func _gate() -> void:
	var x := track.wall + 2.0
	var frame := track.frame_at(0)
	for side: float in [-1.0, 1.0]:
		Toon.instance(Props.mesh("post_" + spec.gate), self, frame * Toon.at(side * x, -0.4, 0))
	# Das Banner ist 26 m breit gebaut.
	Toon.instance(Props.mesh("banner_" + spec.get("banner", "metall")), self, frame * Toon.at(0, 7.8, 0, Vector3.ZERO, Vector3(x * 2.0 / 26.0, 1, 1)))
	for side: float in [1.0, -1.0]:
		var label := Label3D.new()
		label.text = spec.name
		label.font = UiKit.title_font()
		label.font_size = 120
		label.outline_size = 30
		label.outline_modulate = Color(0.08, 0.06, 0.16)
		label.pixel_size = 0.0125
		label.transform = frame * Toon.at(0, 8.72, side * 0.3, Vector3(0, 0.0 if side > 0.0 else PI, 0))
		add_child(label)


## Gras, Muscheln, Schneehaufen und anderer Kleinkram auf dem Streifen zwischen Randstein und Bande.
## Reine Deko zum Drüberfahren, jede Strecke hat ihr eigenes Modell saum_<id>.
func _verge() -> void:
	var kind := "saum_" + str(spec.id)
	if not Props.packs_have(kind):
		return
	var room := track.wall - track.road - 1.1
	if room < 0.8:
		return
	var places: Array[Transform3D] = []
	var tunnels := track.zones("tunnels")
	var steps := int(track.length / 2.7)
	for i in steps:
		var at := (i + _rng.randf_range(-0.3, 0.3)) / steps * track.length
		if track.in_zone(at, tunnels) or track.ride_at(at) or track.stunt_at(at) or track.wall_at(at) < track.wall - 0.1:
			continue
		for side: float in [-1.0, 1.0]:
			if track.is_open(at, side) or track.mouth_at(at, side, true):
				continue
			# Meist nah an der Bande, manchmal näher am Randstein.
			var out := track.wall - 0.75 - pow(_rng.randf(), 1.8) * maxf(room - 1.5, 0.0)
			var turn := Basis(Vector3.UP, (PI if _rng.randf() < 0.5 else 0.0) + _rng.randf_range(-0.25, 0.25))
			places.append(track.frame_at(at) * Transform3D(turn.scaled_local(Vector3(minf(1.0, room / 1.6), 1, 1) * _rng.randf_range(1.15, 1.5)), Vector3(side * out, 0.0, 0)))
	Toon.scatter(self, Props.mesh(kind), Props.mesh(kind, 0.4), places, [], 26.0, 19.0, 74.0)


## Pfeilschilder an der Außenseite enger Kurven.
func _curve_signs() -> void:
	var left: Array[Transform3D] = []
	var right: Array[Transform3D] = []
	var tunnels := track.zones("tunnels")
	var s := 0.0
	while s < track.length:
		var bend := track.bend_at(s)
		if absf(bend) < 0.024 or track.in_zone(s, tunnels) or track.ride_at(s) or track.stunt_at(s) or track.near_mouth(s, 1.5):
			s += 5.0
			continue
		var frame := track.frame_at(s)
		var pos := frame * Vector3(signf(bend) * (track.wall + 1.9), 0, 0)
		var approach := track.frame_at(s - 22.0).origin - pos
		approach.y = 0.0
		(left if bend > 0.0 else right).append(Transform3D(Basis.looking_at(-approach), pos))
		s += 14.0
	Toon.scatter(self, Props.mesh("arrows_left"), null, left, [], 80.0, 75.0, 180.0)
	Toon.scatter(self, Props.mesh("arrows_right"), null, right, [], 80.0, 75.0, 180.0)


## Kleinteile in der Luft rund um den Fahrer: Schnee, Blüten, Funken, unter Wasser Schwebeteilchen.
func floaters(tint: Color, drift: Vector3, size: float, count: int) -> MultiMeshInstance3D:
	# Kleines Sechseck statt Quadrat, das wirkt wie Blütenblatt, Flocke oder Funke.
	var corners := PackedVector3Array([Vector3.ZERO])
	for i in 7:
		corners.append(Vector3(cos(TAU * i / 6.0) * 0.5, sin(TAU * i / 6.0) * 0.5 * spec.get("flake_flat", 1.0), 0))
	var fan := PackedInt32Array()
	for i in range(1, 7):
		fan.append_array([0, i + 1, i])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = corners
	arrays[Mesh.ARRAY_INDEX] = fan
	var quad := ArrayMesh.new()
	quad.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/flakes.gdshader")
	material.set_shader_parameter("tint", tint)
	material.set_shader_parameter("drift", drift)
	material.set_shader_parameter("size", size)
	quad.surface_set_material(0, material)
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_custom_data = true
	multi.mesh = quad
	multi.instance_count = count
	for i in count:
		multi.set_instance_transform(i, Transform3D.IDENTITY)
		multi.set_instance_custom_data(i, Color(_rng.randf(), _rng.randf(), _rng.randf(), _rng.randf()))
	var node := MultiMeshInstance3D.new()
	node.multimesh = multi
	node.custom_aabb = AABB(Vector3.ONE * -2000, Vector3.ONE * 4000)
	add_child(node)
	return node
