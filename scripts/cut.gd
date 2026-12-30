class_name Cut
## Eine Abkürzung: schmaler Weg von einer Innenkante der Strecke zur nächsten.

## Schmaler Steg, wer daneben kommt, stürzt ab.
const LEDGE := "steg"
## Steg mit Lücke, die man nur mit Turbo überspringt.
const LEAP := "sprung"
## Tiefer Boden, bremst ohne Turbo stark.
const MUD := "schlamm"

## Mindesttempo für den Sprung. Schub aus Drift, Windschatten und Regenbogen reicht nicht.
const LEAP_SPEED := 28.0
const MUD_SPEED := 7.5
const GAP := 11.0
## Um so viel ist der Weg an beiden Enden breiter.
const FLARE := 1.8
const ANGLE := 0.56

var kind := LEDGE
var from := 0.0
var to := 0.0
## 1 = rechts der Strecke, -1 = links
var side := 1.0
var half := 2.0
var length := 0.0
## Punkte im Abstand von etwa einem Meter
var points := PackedVector3Array()
## Öffnung in der Bande um from und to, halbe Länge in Metern
var mouth := Vector2(4, 4)


static func make(track: Track, p_from: float, p_to: float, p_side: float, p_kind: String) -> Cut:
	var cut := Cut.new()
	cut.from = p_from
	cut.to = p_to
	cut.side = p_side
	cut.kind = p_kind
	cut.half = 2.7 if p_kind == MUD else 2.1
	var a := track.frame_at(p_from)
	var b := track.frame_at(p_to)
	var start := a * Vector3(p_side * track.wall_at(p_from), 0, 0)
	var stop := b * Vector3(p_side * track.wall_at(p_to), 0, 0)
	var way := (stop - start) * Vector3(1, 0, 1)
	var long := way.length()
	# Flach abzweigen und flach wieder auffahren, dazwischen fast gerade.
	var leave := _soften(-a.basis.z, way)
	var join := _soften(-b.basis.z, way)
	var pull := minf(long * 0.36, 30.0)
	var across := way.normalized().cross(Vector3.UP)
	var sway := minf(long * 0.03, 2.0) * (-1.0 if track.mirrored else 1.0)
	var fine := PackedVector3Array()
	for i in 121:
		var t := i / 120.0
		var p := start.bezier_interpolate(start + leave * pull, stop - join * pull, stop, t)
		# Leichter Schwung, damit man auf dem Steg lenken muss.
		p += across * sin(t * TAU) * sway * smoothstep(0.0, 0.3, t) * smoothstep(0.0, 0.3, 1.0 - t)
		p.y = lerpf(start.y, stop.y, smoothstep(0.0, 1.0, t))
		fine.append(p)
	var steps := PackedFloat32Array([0.0])
	for i in 120:
		steps.append(steps[i] + Vector2(fine[i + 1].x - fine[i].x, fine[i + 1].z - fine[i].z).length())
	cut.length = steps[120]
	var count := maxi(6, roundi(cut.length))
	var k := 0
	for i in count + 1:
		var s := cut.length * i / count
		while k < 119 and steps[k + 1] < s:
			k += 1
		cut.points.append(fine[k].lerp(fine[k + 1], clampf((s - steps[k]) / maxf(steps[k + 1] - steps[k], 0.001), 0.0, 1.0)))
	var wide := cut.half + FLARE
	cut.mouth = Vector2(wide / maxf(absf(leave.dot(a.basis.x)), 0.25), wide / maxf(absf(join.dot(b.basis.x)), 0.25)) + Vector2.ONE * 0.8
	return cut


## Richtung zwischen Strecke und Luftlinie, höchstens so schräg, dass man sie mit Tempo erwischt.
static func _soften(road: Vector3, way: Vector3) -> Vector3:
	road = (road * Vector3(1, 0, 1)).normalized()
	var angle := road.signed_angle_to(way, Vector3.UP)
	return road.rotated(Vector3.UP, clampf(angle, -ANGLE, ANGLE))


func _at(s: float) -> Vector3:
	var at := clampf(s / length, 0.0, 1.0) * (points.size() - 1)
	var i := mini(int(at), points.size() - 2)
	return points[i].lerp(points[i + 1], at - i)


func frame_at(s: float) -> Transform3D:
	s = clampf(s, 0.0, length)
	var dir := _at(minf(s + 1.0, length)) - _at(maxf(s - 1.0, 0.0))
	dir.y = 0.0
	return Transform3D(Basis.looking_at(dir), _at(s))


func half_at(s: float) -> float:
	return half + FLARE * (1.0 - smoothstep(0.0, 11.0, minf(s, length - s)))


func slope_at(s: float) -> float:
	var a := _at(maxf(s - 1.0, 0.0))
	var b := _at(minf(s + 1.0, length))
	return (b.y - a.y) / maxf(Vector2(b.x - a.x, b.z - a.z).length(), 0.01)


## Meter seit dem Anfang (x) und seitliche Lage (y) eines Ortes.
func locate(pos: Vector3) -> Vector2:
	var best := INF
	var found := Vector2.ZERO
	for i in points.size() - 1:
		var a := Vector2(points[i].x, points[i].z)
		var along := Vector2(points[i + 1].x, points[i + 1].z) - a
		var to_pos := Vector2(pos.x, pos.z) - a
		var t := to_pos.dot(along) / along.length_squared()
		var k := clampf(t, 0.0, 1.0)
		var gap := to_pos.distance_squared_to(along * k)
		if gap < best:
			best = gap
			# An den Enden darf man darüber hinaus sein.
			if i == 0 and t < 0.0 or i == points.size() - 2 and t > 1.0:
				k = t
			found = Vector2((i + k) * length / (points.size() - 1), to_pos.dot(Vector2(-along.y, along.x).normalized()))
	return found


## Entspricht dieser Stelle auf der Strecke.
func offset_at(s: float) -> float:
	return lerpf(from, to, clampf(s / length, 0.0, 1.0))


func gap_from() -> float:
	return (length - GAP) / 2.0


func in_gap(s: float) -> bool:
	return kind == LEAP and s > gap_from() and s < gap_from() + GAP


## Höhe des Sprungs über der Lücke, Rampe davor eingerechnet.
func leap_height(s: float) -> float:
	if kind != LEAP:
		return 0.0
	var a := gap_from() - 4.0
	var t := (s - a) / (GAP + 6.0)
	return 2.4 * t * (1.0 - t) * 4.0 * 0.6 if t > 0.0 and t < 1.0 else 0.0
