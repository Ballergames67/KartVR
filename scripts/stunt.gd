class_name Stunt
## Ein eingefügtes Streckenelement und seine Lage in Metern seit dem Start.

const LOOP := "loop"
const HELIX := "helix"
const FUNNEL := "trichter"
const BANK := "steil"

var kind := LOOP
var from := 0.0
var to := 0.0
var extras := {}
## Looping: Halbmesser, Fußpunkt und Achsen
var radius := 10.0
var foot := Vector3.ZERO
var ahead := Vector3.FORWARD
var right := Vector3.RIGHT
var shift := 12.0
## Wendel und Trichter: Mitte und Höhenunterschied
var middle := Vector3.ZERO
var rise := 0.0


## Lage im Looping, y zeigt zur Mitte des Kreises.
func loop_frame(offset: float) -> Transform3D:
	var t := clampf((offset - from) / (to - from), 0.0, 1.0)
	var a := TAU * t
	var origin := foot + ahead * radius * sin(a) + Vector3.UP * radius * (1.0 - cos(a)) + right * shift * smoothstep(0.0, 1.0, t)
	var along := ahead * cos(a) + Vector3.UP * sin(a)
	var up := -ahead * sin(a) + Vector3.UP * cos(a)
	return Transform3D(Basis(right, up, -along), origin)
