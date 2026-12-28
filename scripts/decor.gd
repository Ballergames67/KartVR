class_name Decor
extends Node3D
## Das große Drumherum: Themenbögen über der Straße, Girlanden, Riesenfiguren und Dinge, die durch die Strecke ziehen.
## Dazu hat jede Strecke ihren eigenen Prachtbogen (bogen_<id>) und ihren Riesen (riese_<id>).
## Was wohin gehört, steht je Strecke in SETS. Ist die Brille überlastet, blendet Scenery.thin_out das Bewegliche aus.

## arch: die schlichten Bögen zwischen den Prachtbögen [Aussehen aus RideWorld.ARCHES, Figur obendrauf, deren Größe]
## line: Girlande [Form, Farben], Formen: wimpel, kugel, licht, stern, zapfen, blatt
## giants: Riesenfiguren [Modell, Anzahl, Größe]
## movers: zieht über die Strecke [Modell, Anzahl, Größe, Höhe, Tempo]
const SETS: Dictionary[String, Dictionary] = {
	sonnenwiese = {arch = ["stein", "sunflower", 2.6], line = ["wimpel", ["#ff5a5a", "#ffd23c", "#4aa8ff", "#5fd86a"]], giants = [["sunflower", 9, 4.6], ["hay", 4, 3.0]], movers = [["voegel", 2, 1.0, 12, 7], ["zeppelin", 1, 1.6, 27, 4], ["gleitschirm", 2, 1.0, 18, 6]]},
	kirschhain = {arch = ["holz", "steinlaterne", 2.4], line = ["kugel", ["#ff5a5a", "#ffcf5a", "#ff9ac0"]], giants = [["steinlaterne", 8, 4.6], ["fans3", 2, 2.0]], movers = [["fische_rosa", 3, 1.3, 13, 5], ["kraniche", 2, 1.1, 17, 7], ["fische_gelb", 2, 1.3, 15, 5]]},
	herbstwald = {arch = ["holz", "kuerbisse", 3.0], line = ["blatt", ["#ff7a2a", "#ffc23c", "#d8422a", "#a86a2a"]], giants = [["pilze", 6, 5.0], ["kuerbisse", 6, 4.6]], movers = [["voegel", 3, 1.1, 13, 7], ["balloon", 3, 1.0, 22, 2.5]]},
	tulpenmuehlen = {arch = ["party", "riesentulpe_rot", 1.8], line = ["wimpel", ["#ff4f5e", "#ffffff", "#3c8cff", "#ff9a2a"]], giants = [["riesentulpe_rot", 4, 3.6], ["riesentulpe_gelb", 4, 3.6], ["riesentulpe_pink", 4, 3.6], ["kuh", 3, 3.2]], movers = [["balloon", 4, 1.0, 22, 2.5], ["kraniche", 2, 1.1, 14, 7]]},
	palmenbucht = {arch = ["sand", "shell", 3.2], line = ["wimpel", ["#38d0d8", "#ffffff", "#ff8a5a", "#ffe04a"]], giants = [["shell", 5, 6.0], ["krabbe", 5, 5.5], ["parasol", 4, 2.4]], movers = [["moewen", 3, 1.1, 11, 8], ["gleitschirm", 3, 1.0, 18, 6]]},
	korallenriff = {arch = ["koralle", "riesenmuschel", 1.6], line = ["kugel", ["#ff9ed2", "#fff2c0", "#9ee8ff"]], giants = [["seetang", 14, 3.4], ["faecherkoralle", 8, 3.6], ["riesenmuschel", 4, 2.3]], movers = [["wal", 1, 2.4, 19, 5], ["schildkroete", 4, 1.7, 9, 3.5], ["hai", 3, 1.4, 12, 7], ["rochen", 4, 1.7, 10, 5], ["delfin", 4, 1.3, 11, 9]]},
	piratenbucht = {arch = ["holz", "jollyroger", 2.2], line = ["wimpel", ["#26222e", "#d8323a", "#f4ecd8"]], giants = [["jollyroger", 6, 3.0], ["kanone", 5, 3.6], ["krabbe", 3, 5.0]], movers = [["piratenschiff", 1, 1.0, 21, 4], ["moewen", 3, 1.1, 12, 8]]},
	klippen = {arch = ["stein", "schaf", 2.4], line = ["wimpel", ["#d8323a", "#ffffff"]], giants = [["schaf", 6, 4.4], ["heide", 6, 4.0]], movers = [["moewen", 4, 1.1, 10, 8], ["gleitschirm", 3, 1.0, 18, 6], ["zeppelin", 1, 1.4, 28, 4]]},
	oasenbasar = {arch = ["sand", "kruege", 2.6], line = ["wimpel", ["#c8324a", "#ffc23c", "#2a8a9a", "#8a3aa8"]], giants = [["kruege", 6, 4.4], ["kamel", 5, 3.2]], movers = [["teppichflieger", 8, 1.7, 9, 9]]},
	pharaonengrab = {arch = ["gold", "skarabaeus", 3.4], line = ["wimpel", ["#ffc83a", "#2a5fc8", "#d8522a"]], giants = [["anubis", 8, 4.4], ["skarabaeus", 5, 5.0], ["obelisk", 4, 3.2]], movers = [["teppichflieger", 4, 1.6, 10, 8], ["geier", 2, 1.1, 17, 6]]},
	kaktuscanyon = {arch = ["sand", "rinderschaedel", 3.6], line = ["wimpel", ["#d8422a", "#fff0d0", "#2a7ac8"]], giants = [["kaktus", 8, 3.4], ["rinderschaedel", 5, 6.0], ["kugelkaktus", 4, 4.0]], movers = [["geier", 3, 1.1, 15, 6], ["balloon", 3, 1.0, 23, 2.5]]},
	goldmine = {arch = ["holz", "goldfels", 2.0], line = ["licht", ["#ffd24a", "#ffb02a"]], giants = [["goldfels", 7, 3.4], ["dynamit", 6, 4.6], ["lore", 4, 3.2]], movers = [["fledermaeuse", 2, 1.1, 12, 9], ["zeppelin", 1, 1.5, 26, 4]]},
	frostgipfel = {arch = ["eis", "schneemann", 2.0], line = ["wimpel", ["#3c8cff", "#ffffff", "#ff4f5e"]], giants = [["schneemann", 8, 4.4], ["skifahrer", 4, 3.6]], movers = [["gleitschirm", 3, 1.0, 17, 6], ["balloon", 3, 1.0, 23, 2.5], ["adler", 2, 1.2, 14, 8]]},
	gletscher = {arch = ["eis", "", 0], line = ["zapfen", ["#c8f0ff", "#7fd0ff", "#ffffff"]], giants = [["eiszacken", 9, 3.6], ["robbe", 5, 4.2]], movers = [["wal", 2, 1.8, 22, 5], ["moewen", 3, 1.1, 12, 8]]},
	polarlicht = {arch = ["kristall", "hirsch_licht", 1.8], line = ["licht", ["#6ff0c8", "#7fb8ff", "#d88aff"]], giants = [["leuchtblume", 9, 6.4], ["hirsch_licht", 5, 3.8], ["eisbaer", 3, 3.4]], movers = [["sternenwal", 1, 1.9, 21, 5], ["sternschnuppe", 5, 1.5, 19, 16], ["kraniche", 2, 1.1, 15, 7]]},
	winterdorf = {arch = ["bonbon", "geschenke", 2.0], line = ["licht", ["#ff5a5a", "#5fe07a", "#ffd24a", "#6fc8ff"]], giants = [["lebkuchenmann", 7, 4.8], ["geschenke", 6, 3.8], ["zuckerstange", 8, 3.2]], movers = [["schlitten", 2, 1.1, 14, 10], ["luftballons", 2, 1.0, 16, 4]]},
	vulkanschlund = {arch = ["lava", "", 0], line = ["zapfen", ["#ff7a22", "#ffc23c"]], giants = [["basaltsaeulen", 6, 3.8], ["salamander", 5, 5.4]], movers = [["drachen", 2, 1.2, 17, 8], ["phoenix", 4, 2.0, 11, 10]]},
	drachenhort = {arch = ["spuk", "drachenschaedel", 0.6], line = ["wimpel", ["#a8283a", "#ffc23c", "#3a2a48"]], giants = [["schildspeer", 7, 4.0], ["drachenknochen", 5, 3.4], ["dracheneier", 4, 3.6]], movers = [["drachen", 4, 1.2, 14, 9], ["phoenix", 3, 2.0, 11, 10]]},
	schmiede = {arch = ["lava", "zahnraeder", 1.8], line = ["licht", ["#ff9a2a", "#ffd24a"]], giants = [["zahnraeder", 8, 3.8], ["waffenstaender", 5, 3.6], ["schmiedezwerg", 4, 3.8]], movers = [["fledermaeuse", 3, 1.1, 11, 9], ["zeppelin", 1, 1.4, 25, 4]]},
	aschewald = {arch = ["lava", "feuerblume", 3.0], line = ["blatt", ["#ff7a22", "#ffc23c", "#5a4a5e"]], giants = [["feuerblume", 8, 4.8], ["glutstumpf", 6, 3.4]], movers = [["phoenix", 7, 2.1, 11, 10], ["fledermaeuse", 2, 1.1, 13, 9]]},
	adlerhorst = {arch = ["stein", "edelweiss", 3.6], line = ["wimpel", ["#3c8cff", "#ffffff", "#5fd86a", "#ff5a5a", "#ffd23c"]], giants = [["edelweiss", 6, 5.6], ["enzian", 6, 6.4], ["murmeltier", 5, 4.6]], movers = [["adler", 4, 1.2, 12, 9], ["gleitschirm", 3, 1.0, 17, 6], ["balloon", 2, 1.0, 23, 2.5]]},
	wolkenkloster = {arch = ["gold", "steinlaterne2", 2.0], line = ["wimpel", ["#3c8cff", "#ffffff", "#ff4f4f", "#5fd86a", "#ffd23c"]], giants = [["steinlaterne2", 6, 4.2], ["gong", 5, 3.2], ["moench", 4, 3.8]], movers = [["drachenflieger", 5, 1.4, 11, 7], ["kraniche", 3, 1.1, 15, 7], ["fische_rosa", 2, 1.3, 13, 5]]},
	kristallhoehle = {arch = ["kristall", "", 0], line = ["zapfen", ["#c89aff", "#7fe4ff", "#ff9ae0", "#8af0c8"]], giants = [["leuchtpilz_blau", 8, 4.2], ["kristallschnecke", 6, 5.2]], movers = [["fledermaeuse", 3, 1.1, 10, 9], ["irrlicht", 9, 1.3, 7, 6], ["qualle", 5, 1.2, 10, 3]]},
	wasserfall = {arch = ["stein", "frosch", 2.8], line = ["blatt", ["#5fc85a", "#8ae06a", "#ff9ac8"]], giants = [["frosch", 7, 4.8], ["farn", 8, 3.8], ["otter", 4, 4.8]], movers = [["libellen", 4, 1.4, 6, 8], ["papagei", 5, 1.5, 9, 9], ["kraniche", 2, 1.1, 15, 7]]},
	neonstadt = {arch = ["neon", "hologramm", 0.7], line = ["licht", ["#ff3cb4", "#3cf0ff", "#ffe04a"]], giants = [["roboter", 7, 6.0], ["neonschild", 6, 2.8], ["getraenkeautomat", 4, 3.6]], movers = [["flugautos", 4, 1.1, 14, 14], ["ufos", 1, 1.0, 21, 7], ["zeppelin", 1, 1.6, 28, 4]]},
	containerhafen = {arch = ["block", "gummiente", 3.0], line = ["licht", ["#ffd24a", "#ff7a3c"]], giants = [["container2", 5, 2.0], ["poller", 4, 3.4], ["gabelstapler", 4, 2.6]], movers = [["moewen", 3, 1.1, 12, 8], ["containerflug", 5, 1.0, 16, 4], ["zeppelin", 1, 1.6, 28, 4]]},
	hochhausdaecher = {arch = ["neon", "tauben", 3.6], line = ["licht", ["#ffd24a", "#fff0c0", "#ff8a5a"]], giants = [["tauben", 7, 5.6], ["dachgarten", 5, 2.4], ["antenne", 5, 2.8]], movers = [["flugautos", 3, 1.1, 15, 14], ["zeppelin", 2, 1.5, 24, 4], ["voegel", 3, 1.0, 10, 8]]},
	rummelplatz = {arch = ["party", "clown", 2.2], line = ["licht", ["#ff5a5a", "#ffd23c", "#4ac8ff", "#7fe05a"]], giants = [["clown", 7, 4.6], ["zuckerwatte", 8, 4.6], ["teddy", 5, 4.6]], movers = [["luftballons", 3, 1.0, 13, 4], ["balloon", 3, 1.0, 22, 2.5], ["zeppelin", 1, 1.5, 28, 4]]},
	dschungeltempel = {arch = ["tempel", "tiki", 2.0], line = ["blatt", ["#4fb84a", "#8ad85a", "#ff6a9a"]], giants = [["tiki", 7, 4.4], ["riesenblume", 7, 4.8], ["affe", 4, 4.6], ["fleischfresser", 5, 4.4]], movers = [["papagei", 9, 1.7, 9, 9], ["libellen", 3, 1.3, 6, 8]]},
	pilzwald = {arch = ["pilz", "waldgeist", 3.4], line = ["kugel", ["#7fe4ff", "#d6a0ff", "#8af0a8"]], giants = [["waldgeist", 7, 6.4], ["schnecke", 6, 5.0], ["schirmling", 7, 3.8]], movers = [["irrlicht", 9, 1.3, 7, 6], ["libellen", 3, 1.4, 7, 8], ["qualle", 4, 1.1, 11, 3]]},
	dinotal = {arch = ["stein", "dino_ei", 2.6], line = ["blatt", ["#5fae4a", "#9ad05a", "#c87a3a"]], giants = [["dino_ei", 6, 4.2], ["farn", 7, 4.4], ["triceratops", 3, 2.2]], movers = [["flugsaurier", 4, 1.1, 14, 9], ["libellen", 2, 2.0, 8, 8]]},
	geisterschloss = {arch = ["spuk", "geisterkuerbis", 3.4], line = ["licht", ["#ff9a2a", "#8aff7a", "#c87aff"]], giants = [["geisterkuerbis", 9, 5.2], ["schwarze_katze", 5, 6.4], ["gespenst", 5, 3.8]], movers = [["gespenst", 9, 1.9, 9, 7], ["fledermaeuse", 4, 1.1, 12, 9]]},
	bonbontal = {arch = ["bonbon", "cupcake", 2.4], line = ["kugel", ["#ff6fae", "#ffe04a", "#6fdcff", "#ffffff"]], giants = [["gummibaer", 9, 4.8], ["lolli_rot", 7, 2.7], ["cupcake", 5, 4.2]], movers = [["donutflug", 7, 1.6, 10, 5], ["luftballons", 2, 1.0, 14, 4], ["gummibaer", 4, 1.8, 12, 5]]},
	spielzeugkiste = {arch = ["block", "teddy", 2.6], line = ["wimpel", ["#ff5a5a", "#ffd23c", "#4aa8ff", "#5fd86a"]], giants = [["teddy", 7, 5.6], ["gummiente", 6, 6.4], ["buntstifte", 7, 4.4], ["aufziehroboter", 4, 4.8]], movers = [["papierflieger", 4, 1.0, 12, 9], ["klotzinsel", 5, 0.9, 16, 3], ["luftballons", 2, 1.0, 15, 4]]},
	fruehstueck = {arch = ["gold", "erdbeeren", 1.8], line = ["wimpel", ["#ff6a6a", "#ffffff"]], giants = [["toast", 7, 3.8], ["croissant", 6, 4.4], ["streuer", 5, 3.8], ["spiegelei", 4, 3.4]], movers = [["donutflug", 7, 1.7, 11, 5], ["bienen", 3, 1.5, 8, 8]]},
	bibliothek = {arch = ["holz", "eule", 3.2], line = ["licht", ["#ffd24a", "#fff0b0"]], giants = [["eule", 6, 5.4], ["schachfigur", 6, 3.8], ["kerze", 6, 4.0], ["buecherwurm", 4, 4.2]], movers = [["fliegende_buecher", 5, 1.2, 10, 7], ["papierflieger", 3, 1.0, 14, 9], ["buchinsel", 4, 0.9, 17, 3]]},
	sternenbahn = {arch = ["stern", "lachstern", 3.4], line = ["stern", ["#ffe04a", "#ff9ae0", "#7fe4ff"]], giants = [["lachstern", 9, 4.8], ["schlafmond", 5, 3.8], ["miniplanet", 6, 4.4]], movers = [["sternschnuppe", 7, 2.0, 12, 18], ["weltraumrakete", 2, 1.0, 17, 12], ["ufos", 2, 1.0, 15, 8]]},
	mondbasis = {arch = ["mond", "alien", 2.8], line = ["licht", ["#6ff2e0", "#ffffff"]], giants = [["alien", 8, 4.8], ["astronaut", 6, 4.4], ["mondkristall", 8, 4.6]], movers = [["ufos", 3, 1.0, 14, 9], ["weltraumrakete", 2, 1.0, 20, 12], ["sternschnuppe", 4, 1.8, 18, 18]]},
	saturnringe = {arch = ["kristall", "ringkristall", 1.6], line = ["stern", ["#7fe4ff", "#ffd95c"]], giants = [["ringkristall", 8, 3.8], ["ringastronaut", 6, 3.8]], movers = [["ufos", 2, 1.0, 14, 9], ["frachter", 1, 1.0, 19, 6], ["sternschnuppe", 6, 1.8, 14, 18]]},
	galaxie = {arch = ["stern", "sternenfuchs", 2.0], line = ["stern", ["#ff9ae0", "#7fe4ff", "#ffe04a"]], giants = [["sternblume", 7, 3.8], ["sternenfuchs", 6, 4.4], ["energiekristall", 8, 4.6]], movers = [["sternenwal", 2, 1.6, 16, 5], ["nebelqualle", 8, 2.0, 9, 3], ["sternschnuppe", 6, 2.0, 13, 18]]},
}

## Prachtbogen: hier stehen seine Beine, Meter neben der Straßenmitte. Die Durchfahrt ist 26 m breit und 9 m hoch.
const LEGS := Vector2(13.0, 23.5)
## Prachtbögen dürfen etwas tiefer stehen, wenn der Boden neben der Straße abfällt.
const SINK := 2.5

var track: Track
var scenery: Scenery
var world: RideWorld
var _arch_at: Array[float] = []
var _giant_place := Vector3.INF
var _colors: Array[Color] = []
var _next := 0
var _confetti: Bits
## [Node, Startpunkt 0..1, Meter seitlich, Höhe, Tempo, Größe, Versatz]
var _movers: Array[Array] = []
var _clock := 0.0
var _rng := RandomNumberGenerator.new()


## Vor der übrigen Deko aufrufen, damit nichts in den Pfosten steht.
func build(p_track: Track, p_scenery: Scenery, p_world: RideWorld) -> void:
	track = p_track
	scenery = p_scenery
	world = p_world
	_rng.seed = 5
	var set_: Dictionary = SETS.get(track.spec.id, SETS.sonnenwiese)
	_giant("riese_" + track.spec.id)
	_road_arches(set_.arch, _free_spots(12.0))
	_garlands(set_.line)
	for wish: Array in set_.movers:
		_add_mover(wish)
	RideModels.forget()


## Stellen, an denen ein Bogen über die ganze Straße passt.
func _free_spots(step: float) -> Array[float]:
	var spots: Array[float] = []
	var at := 60.0
	while at < track.length - 50.0:
		if _is_free(at):
			spots.append(at)
		at += step
	return spots


func _is_free(at: float) -> bool:
	if track.in_zone(at, track.zones("tunnels")) or track.is_open(at, 1.0) or track.is_open(at, -1.0) or track.wall_at(at) < track.wall - 0.1:
		return false
	if track.stunts.any(func(stunt: Stunt) -> bool: return at > stunt.from - 30.0 and at < stunt.to + 30.0) or track.near_mouth(at, 14.0):
		return false
	for ride in track.rides:
		if at > ride.from - 44.0 and at < ride.to + 44.0:
			return false
	for spot in track.hazard_spots:
		if absf(spot.offset - at) < 16.0:
			return false
	var frame := track.frame_at(at)
	var here := frame.origin
	# Der Blick auf den Riesen bleibt frei.
	if _giant_place != Vector3.INF:
		var way := _giant_place - here
		var ahead := -frame.basis.z.dot(way.normalized())
		if way.length() < 85.0 and ahead > 0.8 or way.length() < 62.0 and ahead > -0.3:
			return false
	var away := 45.0
	while away < track.length - 45.0:
		var other := track.frame_at(at + away).origin
		if Vector2(other.x - here.x, other.z - here.z).length() < track.wall * 2.0 + 6.0:
			return false
		away += 8.0
	return true


## Abwechselnd ein Prachtbogen und ein schlichter mit Figur obendrauf. Wo der breite nicht passt, steht der schlichte.
func _road_arches(look: Array, spots: Array[float]) -> void:
	var radius := track.wall + 2.2
	var shape: Array = RideWorld.ARCHES[look[0]]
	for name_: String in shape[0]:
		_colors.append(Color(name_).lightened(0.1))
	var leg := 0.0 if track.spec.get("space", false) else 3.0
	var wanted := clampi(int(track.length / 150.0), 5, 10)
	var gap := track.length / wanted * 0.6
	var grand: Array[Transform3D] = []
	var places: Array[Transform3D] = []
	var tops: Array[Transform3D] = []
	var last := -INF
	var plain_last := true
	for at in spots:
		if _arch_at.size() == wanted or at - last < gap:
			continue
		var frame := track.frame_at(at)
		# Der Bogen steht senkrecht, auch wenn die Straße steigt.
		var upright := Transform3D(Basis.looking_at(Vector3(-frame.basis.z.x, 0, -frame.basis.z.z).normalized()), frame.origin)
		var sink := _room_for_legs(upright)
		if plain_last and is_inf(sink) and at - maxf(last, 0.0) < gap * 1.5:
			continue
		last = at
		_arch_at.append(at)
		plain_last = not plain_last or is_inf(sink)
		if not plain_last:
			# Die Schauseite zeigt zu den ankommenden Fahrern.
			grand.append(upright * Toon.at(0, sink, 0, Vector3(0, PI, 0)))
			for side: float in [-1.0, 1.0]:
				scenery.reserve(upright * Vector3(side * (LEGS.x + LEGS.y) / 2.0, 0, 0), 6.5)
			continue
		places.append(upright * Toon.at(0, -0.6, 0))
		if look[1] != "":
			tops.append(upright * Toon.at(0, radius - 0.6 + 1.4, 0, Vector3(0, PI, 0) if Props.faces(look[1]) else Vector3.ZERO, Vector3.ONE * float(look[2])))
		for side: float in [-1.0, 1.0]:
			scenery.reserve(frame * Vector3(side * radius, 0, 0), 3.0)
	if not grand.is_empty():
		var kind: String = "bogen_" + track.spec.id
		Toon.scatter(self, Props.mesh(kind), Props.mesh(kind, 0.4), grand, [], 40.0, 55.0, 420.0)
	if not places.is_empty():
		Toon.scatter(self, RideModels.arch(shape, radius, leg, 0.5), RideModels.arch(shape, radius, leg, 0.3), places, [], 40.0, 45.0, 420.0)
	if not tops.is_empty():
		Toon.scatter(self, world.shape(look[1]), world.shape(look[1], false), tops, [], 40.0, 34.0, 300.0)


## So weit muss ein Prachtbogen hier nach unten (0 oder weniger). INF, wenn seine Beine keinen Platz haben.
func _room_for_legs(upright: Transform3D) -> float:
	var space: bool = track.spec.get("space", false)
	var low := 0.0
	for side: float in [-1.0, 1.0]:
		for x: float in [LEGS.x + 1.0, LEGS.x + 5.0, LEGS.y]:
			for z: float in [-3.0, 3.0]:
				var foot := upright * Vector3(side * x, 0, z)
				if scenery.road_distance(foot) < minf(x - 2.0, track.wall + 3.0):
					return INF
				if not space:
					var ground := scenery.solid_height(foot)
					if ground > upright.origin.y + 3.5:
						return INF
					low = minf(low, ground - upright.origin.y + 0.4)
		if scenery.is_taken(upright * Vector3(side * (LEGS.x + LEGS.y) / 2.0, 0, 0), 5.5):
			return INF
	return INF if low < -SINK - 0.4 else maxf(low, -SINK)


## Der Riese der Strecke steht dort, wo man ihn aus der Fahrt am längsten vor sich hat, und schaut einen an.
func _giant(kind: String) -> void:
	var space: bool = track.spec.get("space", false)
	var room := clampf(Props.reach(kind) * 0.85, 15.0, 25.0)
	var views: Array[Transform3D] = []
	var tunnels := track.zones("tunnels")
	for i in range(0, int(track.length), 14):
		if not track.in_zone(i, tunnels):
			views.append(track.frame_at(i))
	var best := 0.0
	var spot := Vector3.ZERO
	var eye := Vector3.ZERO
	for i in views.size():
		for side: float in [-1.0, 1.0]:
			for extra: float in [5.0, 16.0, 30.0]:
				var pos := views[i] * Vector3(side * (track.wall + room + extra), 0, 0)
				if scenery.road_distance(pos) < track.wall + room + 3.0 or scenery.is_taken(pos, room) or _near_ride(pos, room):
					continue
				var uneven := 0.0
				if not space:
					var low := INF
					var high := -INF
					for k in 8:
						var ground := scenery.solid_height(pos + Vector3.RIGHT.rotated(Vector3.UP, k * TAU / 8.0) * room * 0.7)
						low = minf(low, ground)
						high = maxf(high, ground)
					uneven = high - low
					pos.y = lerpf(low, high, 0.25)
				var score := 0.0
				var middle := Vector3.ZERO
				for view in views:
					var way := pos - view.origin
					var far := way.length()
					if far > 180.0 or far < 30.0:
						continue
					var ahead := -view.basis.z.dot(way) / far
					if ahead > 0.8 and (space or _sees(view.origin, pos)):
						var worth := (ahead - 0.8) * minf(1.0, pow(60.0 / far, 1.5))
						score += worth
						middle += view.origin * worth
				var value := score / (1.0 + uneven * 0.12)
				if value > best:
					best = value
					spot = pos
					eye = middle / score
	if best <= 0.0:
		return
	_giant_place = spot
	var look := eye - spot
	look.y = 0.0
	look = look.normalized()
	var node := Props.single_piece(kind)
	add_child(node)
	node.transform = Transform3D(Basis.looking_at(look), spot)
	scenery.reserve(spot, room)
	# Der Blick auf ihn bleibt frei, sonst verschwindet er hinter Häusern und Bäumen.
	for k in 6:
		var free := spot + look * (room + 5.0 + k * 11.0)
		if scenery.road_distance(free) > 9.0:
			scenery.reserve(free, 8.0)


## Kein Hügel zwischen Fahrer und Riese, wenigstens die obere Hälfte ist zu sehen.
func _sees(from: Vector3, giant: Vector3) -> bool:
	var eye := from + Vector3.UP * 1.2
	var chest := giant + Vector3.UP * 14.0
	for part: float in [0.3, 0.5, 0.7]:
		var point := eye.lerp(chest, part)
		if scenery.ground_height(point.x, point.z) > point.y:
			return false
	return true


## Passagen brauchen ihr Becken oder ihre Schlucht für sich.
func _near_ride(pos: Vector3, room: float) -> bool:
	for ride in track.rides:
		var wide := ride.half + (16.0 if ride.mode == Ride.PLANE else 20.0) + room
		for i in range(0, int(ride.length()), 20):
			var point := track.frame_at(ride.from + i).origin
			if Vector2(point.x - pos.x, point.z - pos.z).length() < wide:
				return true
	return false



## Girlanden quer über die Straße, immer ein paar hintereinander.
func _garlands(look: Array) -> void:
	var places: Array[Transform3D] = []
	var at := 95.0
	while at < track.length - 60.0:
		var fits := true
		for k in 4:
			if not _is_free(at + k * 13.0) or _arch_at.any(func(other: float) -> bool: return absf(other - at - k * 13.0) < 15.0):
				fits = false
		if fits:
			for k in 4:
				var frame := track.frame_at(at + k * 13.0)
				places.append(Transform3D(Basis.looking_at(Vector3(-frame.basis.z.x, 0, -frame.basis.z.z).normalized()), frame.origin))
				for side: float in [-1.0, 1.0]:
					scenery.reserve(frame * Vector3(side * (track.wall + 0.7), 0, 0), 0.8)
			at += 135.0
		else:
			at += 20.0
	if not places.is_empty():
		Toon.scatter(self, RideModels.garland(look, track.wall + 0.75, 0.6), RideModels.garland(look, track.wall + 0.75, 0.25), places, [], 60.0, 42.0, 230.0)


func _add_mover(wish: Array) -> void:
	for i: int in wish[1]:
		var node := Node3D.new()
		add_child(node)
		var reach: float = world.reach(wish[0]) * float(wish[2])
		var near := Toon.instance(world.shape(wish[0]), node)
		var far := world.shape(wish[0], false)
		near.layers = RearView.MAIN_ONLY
		near.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if far != near.mesh:
			var limit := clampf(reach * 6.0, 18.0, 60.0)
			near.visibility_range_end = limit
			var distant := Toon.instance(far, node)
			distant.visibility_range_begin = limit
			distant.visibility_range_end = 380.0
			distant.layers = RearView.MAIN_ONLY
			distant.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			near.visibility_range_end = 380.0
		var way := -1.0 if _rng.randf() < 0.75 else 1.0
		var side := (-1.0 if i % 2 else 1.0) * _rng.randf_range(0.0, track.wall + 6.0)
		_movers.append([node, (i + _rng.randf() * 0.7) / wish[1], side, float(wish[3]) + reach * 0.3 + _rng.randf_range(-1.0, 3.0), way * float(wish[4]), float(wish[2]), _rng.randf() * TAU])


func _process(delta: float) -> void:
	_clock += delta
	for mover in _movers:
		_move(mover)
	if world.kart and not _arch_at.is_empty():
		_celebrate(world.kart)


func _move(mover: Array) -> void:
	var at := float(mover[1]) * track.length + _clock * float(mover[4])
	var frame := track.frame_at(at)
	var phase := _clock * 0.7 + float(mover[6])
	var ahead := track.frame_at(at + signf(mover[4]) * 14.0)
	var lift := maxf(track.room_at(at).y, track.room_at(at + signf(mover[4]) * 30.0).y)
	var spot := frame.origin + frame.basis.x * (float(mover[2]) + sin(phase * 0.5) * 3.0) + Vector3.UP * (float(mover[3]) + lift * 0.8 + sin(phase) * 1.2)
	var node: Node3D = mover[0]
	# Weich nachziehen, damit niemand an Hügeln springt.
	if node.position == Vector3.ZERO or node.position.distance_squared_to(spot) > 900.0:
		node.position = spot
	node.position = node.position.lerp(spot, 0.04)
	var way := ahead.origin - frame.origin
	way.y = 0.0
	node.basis = (Basis.looking_at(way.normalized()) * Basis(Vector3.BACK, sin(phase * 0.8) * 0.12)).scaled(Vector3.ONE * float(mover[5]))


func hide_movers() -> void:
	for mover in _movers:
		mover[0].queue_free()
	_movers.clear()


## Konfetti, sobald man durch einen Bogen fährt.
func _celebrate(kart: Kart) -> void:
	var at := fposmod(kart.distance, track.length)
	for spot in _arch_at:
		var gap := at - spot
		if gap > -14.0 and gap < 0.0 and _next != int(spot) and kart.speed > 6.0:
			_next = int(spot)
			if _confetti == null:
				_confetti = Bits.make("", 44, self, Toon.combine([[Toon.box(Vector3(1, 0.7, 0.12)), Toon.at(0, 0, 0), Color.WHITE]]))
				_confetti.gravity = 3.2
				_confetti.drag = 1.4
			var frame := track.frame_at(spot)
			for i in 44:
				var side := -1.0 if i % 2 else 1.0
				_confetti.emit(frame * Vector3(side * (track.wall - 1.0), 4.0, 0), frame.basis * Vector3(-side * randf_range(2.0, 9.0), randf_range(4.0, 9.0), randf_range(-3.0, 3.0)), randf_range(0.14, 0.26), randf_range(1.8, 2.8), _colors[i % _colors.size()])
