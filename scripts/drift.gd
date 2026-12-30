class_name Drift
## Driften des eigenen Fahrzeugs: Das Heck kommt in Lenkrichtung herum und will von selbst immer weiter.
## Wer den Winkel mit leichtem Gegenlenken hält, sammelt Ladung für einen Schub am Ende.

## Bereich des Driftwinkels (Radiant), in dem sich Ladung sammelt
const GOOD := Vector2(0.14, 0.85)
## Darüber dreht man sich ein und die Ladung ist weg.
const TOO_FAR := 1.05
## Ab hier wehrt sich das Heck, je weiter, desto mehr. Das lässt Zeit zum Gegenlenken.
const EDGE := 0.65
## Ab hier warnen die Controller: gleich dreht man sich ein.
const WARN := 0.82
const START := 0.2
const MIN_SPEED := 10.0
## Sekunden Ladung für die drei Stufen
const LEVELS: Array[float] = [0.7, 1.6, 2.6]
const COLORS: Array[Color] = [Color(0.85, 0.85, 0.9), Color("4ab8ff"), Color("ff9a2e"), Color("c45aff")]
## Kürzester und längster Schub
const BOOST := Vector2(0.5, 1.8)

enum { RUNNING, DONE, LOST }

## -1 rechts, 0 aus, 1 links
var side := 0
## Winkel zwischen Fahrzeug und Fahrtrichtung, positiv = nach links gedreht
var angle := 0.0
var charge := 0.0
## Nach dem Ende muss die Taste erst losgelassen werden.
var _locked := false


func level() -> int:
	var found := 0
	for need in LEVELS:
		found += int(charge >= need)
	return found


func reset() -> void:
	side = 0
	angle = 0.0
	charge = 0.0
	_locked = true


## steer: positiv = links. bend: Krümmung der Strecke, positiv = links. Liefert, ob der Drift gerade endete und wie.
func update(delta: float, pressed: bool, allowed: bool, steer: float, speed: float, bend: float) -> int:
	if not pressed:
		_locked = false
	if side == 0:
		angle *= exp(-7.0 * delta)
		if pressed and allowed and not _locked and speed > MIN_SPEED and absf(steer) > 0.12:
			side = 1 if steer > 0.0 else -1
			charge = 0.0
			angle = side * maxf(absf(angle), 0.02)
		return RUNNING
	if not allowed:
		side = 0
		_locked = true
		return LOST
	var slip := angle * side
	var inward := steer * side
	# Der erste Moment stellt das Heck quer, danach zieht es sich von allein weiter ein.
	# Gegenlenken greift stärker als Einschlagen.
	var pull := (0.6 if inward > 0.0 else 1.1) * inward + 0.3 * (slip - 0.3) + 0.1 + 2.5 * maxf(0.0, START - slip) * float(charge < 0.3)
	if pull > 0.0:
		pull *= lerpf(1.0, 0.45, clampf(inverse_lerp(EDGE, TOO_FAR, slip), 0.0, 1.0))
	slip += pull * delta
	angle = maxf(slip, 0.0) * side
	if slip > TOO_FAR:
		side = 0
		_locked = true
		return LOST
	if slip > GOOD.x and slip < GOOD.y:
		# Auf der Geraden zu driften bringt kaum etwas.
		charge += delta * (1.0 if bend * side > 0.006 else 0.3)
	elif charge < 0.3:
		charge += delta * 0.3
	if not pressed or speed < MIN_SPEED * 0.8 or (slip < 0.05 and charge > 0.3):
		side = 0
		_locked = pressed
		return DONE
	return RUNNING


## Wie schnell sich die Fahrtrichtung dreht (Anteil der schnellsten Drehung, positiv = links).
## Je weiter das Heck steht, desto enger die Kurve: Eine Wendel hält man bei vollem Tempo mit gut 0,45 Winkel und leichtem Gegenlenken.
func turn(steer: float) -> float:
	var inward := steer * side
	return side * clampf(0.02 + 1.72 * absf(angle) + (0.5 if inward > 0.0 else 0.8) * inward, 0.0, 1.3)


## Sekunden Schub für die gesammelte Ladung, 0 wenn sie nicht reicht.
func reward() -> float:
	if charge < LEVELS[0]:
		return 0.0
	return lerpf(BOOST.x, BOOST.y, clampf(inverse_lerp(LEVELS[0], LEVELS[2] + 0.6, charge), 0.0, 1.0))
