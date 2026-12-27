class_name Items
## Alle Items: Aussehen, Auswahl nach Platzierung und Wurfgeschwindigkeit.

const NONE := -1
const ROLLER := 0   ## rollt geradeaus und prallt an Banden ab
const SEEKER := 1   ## verfolgt den Nächsten in Wurfrichtung
const SLIME := 2    ## bleibt liegen, wer hineinfährt, dreht sich
const BOMB := 3     ## explodiert kurz nach der Landung
const TURBO := 4    ## Schub
const SHIELD := 5   ## schützt vor Treffern
const FROST := 6    ## Eisfläche, auf der man geradeaus rutscht
const WHIRL := 7    ## Wirbelwind, zieht in Schlangenlinien über die Strecke und hebt jeden hoch
const MAGNET := 8   ## zieht einen zum Vordermann
const GLOVE := 9    ## Boxhandschuh, schlägt einmal zu und stößt zur Seite

const NAMES: Array[String] = ["Rollkugel", "Suchdrohne", "Schleim", "Knallfrucht", "Turbo", "Schutzblase", "Frostkugel", "Wirbelwind", "Magnet", "Boxhandschuh"]
## Gewichte für vorne und hinten im Feld: Führende bekommen Abwehr, Letzte Aufholhilfe.
const FRONT: Array[float] = [3, 0.5, 5, 1, 0.5, 2, 3.5, 0.5, 0, 2]
const BACK: Array[float] = [2, 3.5, 0.5, 2, 4.5, 1.5, 1, 2.5, 4, 2]
const THROW_SPEED := 17.0
const GRAVITY := 20.0
## Leuchtspur beim Wurf
const COLORS: Array[Color] = [Color(0.3, 1, 0.45), Color(1, 0.35, 0.35), Color(0.8, 0.45, 1), Color(1, 0.65, 0.15), Color(1, 0.85, 0.2), Color(0.5, 0.95, 1),
	Color(0.6, 0.9, 1), Color(0.85, 0.9, 1), Color(1, 0.3, 0.4), Color(1, 0.35, 0.3)]


static func mesh(type: int) -> ArrayMesh:
	return ItemModels.mesh(type)


static func roll(place: int, racers: int) -> int:
	var t := float(place - 1) / maxf(1.0, racers - 1)
	var weights := PackedFloat32Array()
	for i in FRONT.size():
		weights.append(lerpf(FRONT[i], BACK[i], t))
	return RandomNumberGenerator.new().rand_weighted(weights)


static func is_throwable(type: int) -> bool:
	return type in [ROLLER, SEEKER, SLIME, BOMB, FROST, WHIRL, GLOVE]


static func use(type: int, racer: Racer) -> void:
	if type == TURBO:
		racer.boost()
	elif type == SHIELD:
		racer.shield()
	elif type == MAGNET:
		racer.pull()


## Nach vorne kommt das eigene Tempo dazu, nach hinten nicht: so landet das Item
## wirklich hinter dem Kart statt neben ihm herzufliegen.
static func throw_velocity(dir: Vector3, racer: Racer, strength := 1.0) -> Vector3:
	var own: Vector3 = racer.velocity()
	var inherit := 0.0
	if own.length() > 0.1:
		inherit = clampf(dir.dot(own.normalized()), 0.0, 1.0)
	return dir * THROW_SPEED * strength + own * inherit
