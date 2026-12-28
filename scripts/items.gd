class_name Items
## Alle Items: Nummern, Namen, Auswahl nach Platzierung, Wirkung beim Einsetzen und Wurf.

const NONE := -1
const ROCKET := 0    ## das Fahrzeug wird zur Rakete und holt von selbst auf, hinten stärker als vorne
const HOMING := 1    ## Homing-Rocket, fliegt immer zum Ersten und explodiert dort
const RAINBOW := 2   ## 7 Sekunden unverwundbar und schneller, Berührung lähmt andere
const TURBO := 3     ## ein Schub
const TRIPLE := 4    ## drei Schübe
const MAGNET := 5    ## klaut einem zufälligen Fahrer das Item
const GPS := 6       ## fährt 5 Sekunden von selbst
const BOWLING := 7   ## rollt geradeaus und prallt bis zu neunmal ab
const DYNAMITE := 8  ## fliegt weit, explodiert 1,5 Sekunden nach dem Aufprall oder sofort bei einem Treffer
const SHIELD := 9    ## fängt den nächsten Treffer ab
const GLOVE := 10    ## Boxhandschuh, schlägt einmal zu und stößt zur Seite
const CLOUD := 11    ## Gewitterwolke, nach 2 Sekunden schrumpfen alle im Umkreis
const OIL := 12      ## Ölspur hinter dem Fahrzeug

## Trefferarten, die kein Item sind. Sie sind für Gefahren auf der Strecke da:
## kleben und kreiseln, auf Eis rutschen, hochgewirbelt werden.
const SLIME := 20
const FROST := 21
const WHIRL := 22

const NAMES: Array[String] = ["Rakete", "Homing-Rocket", "Regenbogen", "Turbo", "Dreifach-Turbo", "Magnet", "GPS", "Bowlingkugel",
	"Dynamit", "Schutzblase", "Boxhandschuh", "Gewitterwolke", "Ölspur"]
const HAZARD_NAMES: Dictionary[int, String] = {SLIME: "Schleim", FROST: "Eis", WHIRL: "Wirbelwind"}
## Gewichte für den Ersten und den Letzten, dazwischen wird gemischt: Vorne gibt es Abwehr, hinten Aufholhilfe.
const FRONT: Array[float] = [0, 0, 0, 2, 0.4, 1.5, 0.8, 3, 2.5, 3.5, 2, 0.4, 3.5]
const BACK: Array[float] = [4, 2, 2.8, 1.8, 3.5, 1.2, 1.8, 1.5, 1.5, 0.6, 1.5, 2, 0.4]
const TRIPLE_USES := 3
const THROW_SPEED := 17.0
const GRAVITY := 20.0
## Leuchtspur, Rand im Blickfeld und Warnschild
const COLORS: Array[Color] = [Color("ff5a2e"), Color("ff2e3c"), Color("ff7ae0"), Color("ffc83a"), Color("ffc83a"), Color("ff5a6a"), Color("3fd2ff"),
	Color("5a7dff"), Color("ff9a1e"), Color("7fe9ff"), Color("ff3a44"), Color("b9a4ff"), Color("6a5a8c")]
const HAZARD_COLORS: Dictionary[int, Color] = {SLIME: Color("c668ff"), FROST: Color("a8ecff"), WHIRL: Color("d8f2ff")}


## uses = übrige Nutzungen, der Dreifach-Turbo zeigt so viele Raketen.
static func mesh(type: int, uses := 0) -> ArrayMesh:
	return ItemModels.mesh(type, uses)


static func is_known(type: int) -> bool:
	return (type >= 0 and type < NAMES.size()) or HAZARD_NAMES.has(type)


static func title(type: int) -> String:
	return HAZARD_NAMES[type] if HAZARD_NAMES.has(type) else (NAMES[type] if is_known(type) else "")


static func color(type: int) -> Color:
	return HAZARD_COLORS[type] if HAZARD_COLORS.has(type) else (COLORS[type] if is_known(type) else Color.WHITE)


static func roll(place: int, racers: int) -> int:
	var t := float(place - 1) / maxf(1.0, racers - 1)
	var weights := PackedFloat32Array()
	for i in FRONT.size():
		weights.append(lerpf(FRONT[i], BACK[i], t))
	return RandomNumberGenerator.new().rand_weighted(weights)


static func uses_of(type: int) -> int:
	return TRIPLE_USES if type == TRIPLE else (0 if type == NONE else 1)


## Wird gezielt geworfen. Alles andere wirkt sofort.
static func is_throwable(type: int) -> bool:
	return type in [BOWLING, DYNAMITE, GLOVE]


## Fliegt als ItemShot durch die Welt.
static func is_shot(type: int) -> bool:
	return is_throwable(type) or type == HOMING


## Wurfkraft im Vergleich zum normalen Wurf
static func power(type: int) -> float:
	return 1.45 if type == DYNAMITE else 1.0


## Setzt ein Item ein, das nicht gezielt wird. false: Es ging gerade nicht, das Item bleibt.
static func use(type: int, racer: Racer) -> bool:
	match type:
		ROCKET:
			racer.start_rocket()
		HOMING:
			racer.race.throw_item(racer, HOMING, racer.global_transform * Vector3(0, 1.6, -0.6), -racer.global_basis.z * 10.0)
		RAINBOW:
			racer.start_rainbow()
		TURBO, TRIPLE:
			racer.boost()
		MAGNET:
			return racer.race.steal_item(racer)
		GPS:
			racer.start_gps()
		SHIELD:
			racer.shield()
		CLOUD, OIL:
			racer.race.release_item(racer, type)
	return true


## Nach vorne kommt das eigene Tempo dazu, nach hinten nicht: so landet das Item
## wirklich hinter dem Kart statt neben ihm herzufliegen.
static func throw_velocity(dir: Vector3, racer: Racer, strength := 1.0) -> Vector3:
	var own: Vector3 = racer.velocity()
	var inherit := 0.0
	if own.length() > 0.1:
		inherit = clampf(dir.dot(own.normalized()), 0.0, 1.0)
	return dir * THROW_SPEED * strength + own * inherit
