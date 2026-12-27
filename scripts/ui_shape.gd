class_name UiShape
extends Control
## Gezeichnete Fläche im Aufkleber-Look: Verlauf, weiße Kante, dunkle Kontur, Schatten, Glanz, Muster.
## Alles wird in _draw() aus Vielecken gebaut, deshalb scharf in jeder Größe und ohne Texturen.

enum Pattern { NONE, CHECKER, STRIPES, DOTS, RAYS }

const INK := Color("1c1238")

var top := Color.WHITE
var bottom := Color.WHITE
var radius := 26.0
## Schräge in Pixeln: Oberkante wandert so weit nach rechts.
var skew := 0.0
## Höhe der dunklen Unterkante, gibt Knöpfen Dicke.
var lip := 0.0
var rim := 0.0
var rim_color := Color("fffaf0")
var edge := 0.0
var edge_color := INK
var shadow := Vector2.ZERO
var gloss := 0.0
var pattern := Pattern.NONE
var pattern_color := Color(1, 1, 1, 0.1)
var pattern_size := 40.0
## 0 bis 1: gelber Schein für den gewählten Knopf.
var glow := 0.0:
	set(value):
		glow = value
		queue_redraw()


static func make(rect: Rect2, a: Color, b: Color, p_radius := 26.0) -> UiShape:
	var shape := UiShape.new()
	shape.position = rect.position
	shape.size = rect.size
	shape.pivot_offset = rect.size / 2.0
	shape.top = a
	shape.bottom = b
	shape.radius = p_radius
	shape.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return shape


## Rechteck mit runden Ecken, um grow vergrößert und nach Bedarf schräg.
func _outline(grow: float, move := Vector2.ZERO, cut_bottom := 0.0) -> PackedVector2Array:
	var points := PackedVector2Array()
	var a := Vector2(-grow, -grow)
	var b := size + Vector2(grow, grow - cut_bottom)
	var r := clampf(radius + grow, 0.0, minf(b.x - a.x, b.y - a.y) / 2.0)
	var steps := clampi(ceili(r / 4.0), 1, 12)
	for corner in 4:
		var middle: Vector2 = [Vector2(b.x - r, a.y + r), Vector2(b.x - r, b.y - r), Vector2(a.x + r, b.y - r), Vector2(a.x + r, a.y + r)][corner]
		for i in steps + 1:
			var angle := -PI / 2.0 + (corner + float(i) / steps) * PI / 2.0
			var point := middle + Vector2(cos(angle), sin(angle)) * r
			point.x += skew * (0.5 - point.y / maxf(size.y, 1.0))
			points.append(point + move)
	return points


func _fill(points: PackedVector2Array, a: Color, b: Color) -> void:
	if a == b:
		draw_colored_polygon(points, a)
		return
	var colors := PackedColorArray()
	for point in points:
		colors.append(a.lerp(b, clampf(point.y / maxf(size.y, 1.0), 0.0, 1.0)))
	draw_polygon(points, colors)


func _draw() -> void:
	var border := rim + edge
	if shadow != Vector2.ZERO:
		draw_colored_polygon(_outline(border, shadow), Color(edge_color, 0.38))
	if glow > 0.01:
		draw_colored_polygon(_outline(border + 13.0 * glow), Color(1.0, 0.94, 0.35, 0.95))
		if edge > 0.0:
			draw_colored_polygon(_outline(border + 4.0 * glow), edge_color)
	if edge > 0.0:
		draw_colored_polygon(_outline(border), edge_color)
	if rim > 0.0:
		draw_colored_polygon(_outline(rim), rim_color)
	if lip > 0.0:
		var low := bottom.darkened(0.42)
		draw_colored_polygon(_outline(0.0), low)
	var face := _outline(0.0, Vector2.ZERO, lip)
	_fill(face, top, bottom)
	if pattern != Pattern.NONE:
		_draw_pattern(face)
	if gloss > 0.0:
		var shine := UiShape.make(Rect2(Vector2.ZERO, size), top, top, radius)
		shine.skew = skew
		var strip := shine._outline(-minf(size.y * 0.075, 9.0), Vector2.ZERO, 0.0)
		shine.free()
		var half := PackedVector2Array([Vector2(-200, -50), Vector2(size.x + 200, -50), Vector2(size.x + 200, (size.y - lip) * 0.4), Vector2(-200, (size.y - lip) * 0.46)])
		for piece in Geometry2D.intersect_polygons(strip, half):
			draw_colored_polygon(piece, Color(1, 1, 1, 0.26 * gloss))


func _draw_pattern(face: PackedVector2Array) -> void:
	var s := pattern_size
	var pieces: Array[PackedVector2Array] = []
	match pattern:
		Pattern.CHECKER:
			for x in range(-1, ceili(size.x / s) + 2):
				for y in ceili(size.y / s):
					if (x + y) % 2 == 0:
						pieces.append(PackedVector2Array([Vector2(x, y) * s, Vector2(x + 1, y) * s, Vector2(x + 1, y + 1) * s, Vector2(x, y + 1) * s]))
		Pattern.STRIPES:
			var x := -size.y - s
			while x < size.x + s:
				pieces.append(PackedVector2Array([Vector2(x + size.y, 0), Vector2(x + size.y + s, 0), Vector2(x + s, size.y), Vector2(x, size.y)]))
				x += s * 2.0
		Pattern.DOTS:
			for x in ceili(size.x / s) + 1:
				for y in ceili(size.y / s) + 1:
					var at := Vector2(x + (y % 2) * 0.5, y) * s
					var r := s * 0.34 * clampf(at.y / size.y, 0.12, 1.0)
					var dot := PackedVector2Array()
					for i in 8:
						dot.append(at + Vector2.from_angle(i * TAU / 8.0) * r)
					pieces.append(dot)
		Pattern.RAYS:
			var from := Vector2(size.x * 0.5, size.y * 1.05)
			for i in 14:
				var angle := -PI + (i + 0.25) * PI / 14.0
				pieces.append(PackedVector2Array([from, from + Vector2.from_angle(angle) * 3000.0, from + Vector2.from_angle(angle + PI / 28.0) * 3000.0]))
	for piece in pieces:
		for part in Geometry2D.intersect_polygons(piece, face):
			if part.size() > 2:
				draw_colored_polygon(part, pattern_color)
