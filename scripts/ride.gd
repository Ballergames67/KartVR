class_name Ride
## Eine Passage, in der das Auto zum Flugzeug, U-Boot oder Jetski wird.
## Am Anfang und am Ende steht ein Portal, durch das alle müssen. Wo Passagen liegen, legt TrackExtras fest.

const CAR := 0
const PLANE := 1
const SUB := 2
const JET := 3
const NAMES: Array[String] = ["AUTO!", "FLUGZEUG!", "U-BOOT!", "JETSKI!"]
const HINTS: Array[String] = ["", "Lenkrad ziehen: hoch\nLenkrad drücken: runter", "Lenkrad ziehen: hoch\nLenkrad drücken: runter", "Über die Rampen springen!\nIn der Luft B oder Y: Trick"]
const COLORS: Array[Color] = [Color("#4fd860"), Color("#ffae1f"), Color("#2fc0ff"), Color("#ff5aa6")]
## Platz links und rechts der Mitte, nach oben und nach unten
const HALF: Array[float] = [0.0, 13.0, 10.0, 11.0]
const UP: Array[float] = [0.0, 6.0, 3.4, 0.0]
const DOWN: Array[float] = [0.0, 5.0, 2.6, 0.0]
## Höchsttempo des Spielers und Tempo der Gegner im Vergleich zur Straße
const TOP: Array[float] = [0.0, 24.0, 21.5, 23.5]
const PACE: Array[float] = [1.0, 1.08, 0.97, 1.05]
## Steigtempo in Metern pro Sekunde
const CLIMB: Array[float] = [0.0, 6.5, 4.6, 0.0]
const RING_SIZE := 2.5
## Rampe: Länge, Höhe am Ende, halbe Breite
const RAMP := Vector3(7.0, 1.5, 2.6)

var mode := PLANE
## Meter seit der Startlinie
var from := 0.0
var to := 0.0
var half := 13.0
## Höhe des Wasserspiegels
var level := 0.0
## Liegt im offenen Meer der Strecke statt in einem eigenen Becken
var sea := false
## Tauchen ohne Wasseroberfläche, die ganze Strecke liegt unter Wasser
var open := false
## So tief fällt der Boden unter einem Flug ab
var depth := 24.0
## Welt für die Deko, siehe RideWorld.WORLDS
var world := ""
## Ringe: Meter seit dem Start, Meter rechts, Meter über der Linie
var rings: Array[Vector3] = []
## Rampen und Turbofelder auf dem Wasser: Meter seit dem Start, Meter rechts
var ramps: Array[Vector2] = []
var pads: Array[Vector2] = []


func length() -> float:
	return to - from


## Fliegen und Tauchen: hier steuert man auch die Höhe.
func steers_height() -> bool:
	return mode == PLANE or mode == SUB


## Nummer des Rings (oder Turbofelds) an dieser Stelle, sonst -1.
func boost_at(offset: float, lateral: float, height: float) -> int:
	for i in rings.size():
		if absf(offset - rings[i].x) < 1.4 and Vector2(lateral - rings[i].y, height - rings[i].z).length() < RING_SIZE:
			return i
	for i in pads.size():
		if absf(offset - pads[i].x) < 2.4 and absf(lateral - pads[i].y) < 1.9 and height < 0.5:
			return rings.size() + i
	return -1


## Höhe der Rampe an dieser Stelle, 0 wenn dort keine ist.
func ramp_height(offset: float, lateral: float) -> float:
	for ramp in ramps:
		var along := offset - ramp.x
		if along >= 0.0 and along <= RAMP.x and absf(lateral - ramp.y) <= RAMP.z:
			return RAMP.y * along / RAMP.x
	return 0.0
