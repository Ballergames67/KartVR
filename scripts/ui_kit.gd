class_name UiKit
extends Node
## Baukasten der Oberfläche: Seiten, Karten, Knöpfe, Auswahlzeilen und alle Bewegungen.
## Die Tafel wird nur gezeichnet, solange sich etwas bewegt. Danach steht sie still und kostet nichts.
##
##   kit.setup(viewport)
##   kit.page(UiKit.SKY)                      neue Seite, die alte fliegt hinaus
##   kit.header("Titel", "klein darüber")
##   var knopf := kit.button(rect, "Los!", UiKit.GREEN)
##   kit.focus(knopf, true)                   gewählt: wächst und leuchtet
##   kit.press(knopf)                         kurz gestaucht

const INK := UiShape.INK
const CREAM := Color("fffaf0")
const YELLOW := Color("ffd22e")
const GREEN: Array[Color] = [Color("6ee84a"), Color("16a84a")]
const ORANGE: Array[Color] = [Color("ffb52e"), Color("ff6a1a")]
const RED: Array[Color] = [Color("ff6a5a"), Color("e01e3a")]
const BLUE: Array[Color] = [Color("4ac8ff"), Color("1a6ef0")]
const PURPLE: Array[Color] = [Color("b47aff"), Color("6a32d8")]
const TEAL: Array[Color] = [Color("3ae0c8"), Color("0e9aa0")]
const PINK: Array[Color] = [Color("ff8ac8"), Color("e83a8a")]
const GREY: Array[Color] = [Color("8a92c0"), Color("4a5088")]
## Hintergründe der Seiten
const SKY: Array[Color] = [Color("12a4ff"), Color("0a3cc0")]
const SUNSET: Array[Color] = [Color("ff9a1e"), Color("d8265a")]
const GRAPE: Array[Color] = [Color("9a4aff"), Color("3a1690")]
const LAGOON: Array[Color] = [Color("14c0b0"), Color("0a4a8a")]
const FOREST: Array[Color] = [Color("34c45a"), Color("0a6a6a")]
const SLATE: Array[Color] = [Color("5a6ab8"), Color("241c5a")]
const GOLD: Array[Color] = [Color("ffb81e"), Color("e0481e")]
## Farben der elf Pokale
const CUP_COLORS: Array[Array] = [
	[Color("ffc21e"), Color("ff7a1a")], [Color("2ac8f0"), Color("1466c8")], [Color("f0a83a"), Color("b8501a")], [Color("8ad8ff"), Color("3a78d8")],
	[Color("ff5a2a"), Color("8a1030")], [Color("6a9ae8"), Color("2a4a98")], [Color("e84ad0"), Color("4a1ea0")], [Color("4ab84a"), Color("1a5a3a")],
	[Color("ff8ac8"), Color("b83a9a")], [Color("7a4af0"), Color("1e1060")], [Color("ff5a7a"), Color("5a3ad8")]]

static var _title_font: Font
static var _text_font: Font

var view: SubViewport
var root: Control
var back: UiShape
var _busy := 0.0
var _old: Control
var _order := 0


func setup(p_view: SubViewport) -> void:
	view = p_view
	view.msaa_2d = Viewport.MSAA_4X
	process_mode = PROCESS_MODE_ALWAYS


static func title_font() -> Font:
	if _title_font == null:
		_title_font = load("res://ui/font/titel.ttf") if ResourceLoader.exists("res://ui/font/titel.ttf") else ThemeDB.fallback_font
	return _title_font


static func text_font() -> Font:
	if _text_font == null:
		_text_font = load("res://ui/font/text.ttf") if ResourceLoader.exists("res://ui/font/text.ttf") else ThemeDB.fallback_font
	return _text_font


static func cup_color(cup: int) -> Array[Color]:
	var pair: Array = CUP_COLORS[posmod(cup, CUP_COLORS.size())]
	return [pair[0], pair[1]]


# --- Zeichnen nur bei Bewegung ---

## Hält die Tafel so viele Sekunden lang lebendig.
func run(seconds: float) -> void:
	_busy = maxf(_busy, seconds + 0.05)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS


## Einmal neu zeichnen, zum Beispiel nach einem geänderten Text.
func refresh() -> void:
	if _busy <= 0.0:
		view.render_target_update_mode = SubViewport.UPDATE_ONCE


func _process(delta: float) -> void:
	if _busy <= 0.0:
		return
	_busy -= delta
	if _busy <= 0.0:
		view.render_target_update_mode = SubViewport.UPDATE_ONCE


# --- Seite ---

## Beginnt eine Seite. move: 1 von rechts, -1 von links, 0 ohne Wechselbewegung (gleiche Seite, neue Werte).
func page(colors: Array[Color], move := 1) -> Control:
	var area := Vector2(view.size)
	if is_instance_valid(_old):
		_old.queue_free()
	_old = root
	_order = 0
	root = Control.new()
	root.size = area
	root.process_mode = Node.PROCESS_MODE_ALWAYS
	view.add_child(root)
	back = UiShape.make(Rect2(Vector2.ZERO, area), colors[0], colors[1], 34)
	back.pattern = UiShape.Pattern.RAYS
	back.pattern_color = Color(1, 1, 1, 0.075)
	root.add_child(back)
	var dots := UiShape.make(Rect2(0, area.y * 0.55, area.x, area.y * 0.45), Color.TRANSPARENT, Color.TRANSPARENT, 34)
	dots.pattern = UiShape.Pattern.DOTS
	dots.pattern_size = 34
	dots.pattern_color = Color(0, 0, 0, 0.1)
	root.add_child(dots)
	if _old == null:
		run(0.1)
		return root
	if move == 0:
		_old.queue_free()
		_old = null
		refresh()
		return root
	# Die neue Seite schiebt die alte hinaus.
	run(0.4)
	root.position.x = area.x * move
	root.create_tween().tween_property(root, "position:x", 0.0, 0.34).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	var leave := _old.create_tween()
	leave.tween_property(_old, "position:x", -area.x * 0.6 * move, 0.34).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	leave.tween_callback(_old.queue_free)
	return root


## Schräges Titelband mit Zielflagge.
func header(title: String, small := "", color: Array[Color] = RED) -> void:
	var font := title_font()
	var wide := clampf(font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 66).x + 150.0, 420.0, 1250.0)
	var band := UiShape.make(Rect2(-40, 34, wide, 104), color[0], color[1], 14)
	band.skew = 46
	band.rim = 7
	band.edge = 6
	band.shadow = Vector2(8, 12)
	band.gloss = 0.7
	root.add_child(band)
	var flag := UiShape.make(Rect2(wide - 128, 0, 66, 104), CREAM, CREAM, 0)
	flag.skew = 46
	flag.pattern = UiShape.Pattern.CHECKER
	flag.pattern_size = 26
	flag.pattern_color = INK
	band.add_child(flag)
	label(Rect2(94, 2, wide - 240, 98), title, 62, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, band, true, 12)
	if small != "":
		label(Rect2(56, 142, 900, 44), small, 33, Color(1, 1, 1, 0.92), HORIZONTAL_ALIGNMENT_LEFT, root, false, 8)
	slide(band, Vector2(-500, 0), 0.05)


# --- Bausteine ---

func label(rect: Rect2, text: String, size: int, color := Color.WHITE, align := HORIZONTAL_ALIGNMENT_LEFT, parent: Control = null, big := false, outline := 0) -> Label:
	# Lange Texte schrumpfen, bis sie passen.
	var font := title_font() if big else text_font()
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var node := Label.new()
	node.text = text
	node.add_theme_font_override("font", font)
	node.add_theme_font_size_override("font_size", mini(size, floori(size * rect.size.x / maxf(wide, 1.0))))
	node.add_theme_color_override("font_color", color)
	if outline > 0:
		node.add_theme_constant_override("outline_size", outline)
		node.add_theme_color_override("font_outline_color", INK)
	node.horizontal_alignment = align
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	node.position = rect.position
	node.size = rect.size
	node.pivot_offset = rect.size / 2.0
	(parent if parent else root).add_child(node)
	return node


## Ruhige Fläche für Listen und Vorschau.
func panel(rect: Rect2, dark := true, parent: Control = null) -> UiShape:
	var shape := UiShape.make(rect, Color(0.07, 0.04, 0.2, 0.62) if dark else CREAM, Color(0.05, 0.03, 0.16, 0.72) if dark else Color("efe6ff"), 28)
	if not dark:
		shape.edge = 6
		shape.shadow = Vector2(8, 12)
	(parent if parent else root).add_child(shape)
	return shape


func picture(rect: Rect2, name: String, fill := false, parent: Control = null, corner := 0.0) -> TextureRect:
	var path := "res://ui/%s.webp" % name
	var node := TextureRect.new()
	if ResourceLoader.exists(path):
		node.texture = load(path)
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if fill else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	node.position = rect.position
	node.size = rect.size
	node.pivot_offset = rect.size / 2.0
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if corner > 0.0:
		# Runde Ecken: die Fläche darunter schneidet das Bild zu.
		var mask := UiShape.make(rect, Color.WHITE, Color.WHITE, corner)
		mask.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
		(parent if parent else root).add_child(mask)
		node.position = Vector2.ZERO
		mask.add_child(node)
		return node
	(parent if parent else root).add_child(node)
	return node


## Dicker Knopf. icon: Bildname aus res://ui, links vom Text.
func button(rect: Rect2, text: String, color: Array[Color] = BLUE, size := 44, icon := "") -> UiShape:
	var shape := UiShape.make(rect, color[0], color[1], minf(30.0, rect.size.y * 0.3))
	shape.lip = clampf(rect.size.y * 0.1, 6.0, 13.0)
	shape.edge = 6
	shape.shadow = Vector2(5, 9)
	shape.gloss = 1.0
	root.add_child(shape)
	var room := Rect2(26, 0, rect.size.x - 52, rect.size.y - shape.lip)
	if icon != "":
		var high := rect.size.y * 1.12
		picture(Rect2(14, -rect.size.y * 0.16, high, high), icon, false, shape)
		room = Rect2(high + 18, 0, rect.size.x - high - 40, room.size.y)
	label(room, text, size, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, shape, size >= 44, 10)
	pop(shape)
	return shape


## Große Karte mit Bild, das oben etwas herausragt.
func card(rect: Rect2, title: String, info: String, image: String, color: Array[Color], tilt := 0.0) -> UiShape:
	var shape := UiShape.make(rect, color[0], color[1], 34)
	shape.rim = 9
	shape.edge = 7
	shape.shadow = Vector2(9, 15)
	shape.pattern = UiShape.Pattern.RAYS
	shape.pattern_color = Color(1, 1, 1, 0.14)
	shape.rotation = tilt
	root.add_child(shape)
	var foot := 156.0 if info != "" else 100.0
	var image_node := picture(Rect2(8, -18, rect.size.x - 16, rect.size.y - foot + 34), image, false, shape)
	image_node.name = "Bild"
	var strip := UiShape.make(Rect2(0, rect.size.y - foot, rect.size.x, foot), CREAM, Color("f2e8ff"), 26)
	shape.add_child(strip)
	label(Rect2(26, 12, rect.size.x - 52, 72), title, 52, INK, HORIZONTAL_ALIGNMENT_LEFT, strip, true)
	if info != "":
		label(Rect2(28, 86, rect.size.x - 56, 48), info, 31, Color("5a4a80"), HORIZONTAL_ALIGNMENT_LEFT, strip)
	pop(shape, 0.5)
	return shape


## Kleine Kachel zum Auswählen (Fahrer, Fahrzeug, Pokal, Strecke). fill füllt die Kachel mit einem Foto.
func tile(rect: Rect2, image: String, title: String, color: Array[Color], chosen := false, fill := false, size := 28) -> UiShape:
	var shape := UiShape.make(rect, color[0], color[1], minf(24.0, rect.size.y * 0.18))
	shape.rim = 6
	shape.rim_color = YELLOW if chosen else CREAM
	shape.edge = 5
	shape.shadow = Vector2(4, 7)
	root.add_child(shape)
	var foot := size * 1.5 if title != "" else 0.0
	var image_node: TextureRect
	if fill:
		image_node = picture(Rect2(Vector2.ZERO, rect.size - Vector2(0, foot * 0.8)), image, true, shape, shape.radius)
	else:
		image_node = picture(Rect2(5, -6, rect.size.x - 10, rect.size.y - foot + 10), image, false, shape)
	image_node.name = "Bild"
	if title != "":
		var strip := UiShape.make(Rect2(0, rect.size.y - foot, rect.size.x, foot), YELLOW if chosen else CREAM, YELLOW.darkened(0.06) if chosen else Color("f2e8ff"), minf(18.0, foot * 0.4))
		shape.add_child(strip)
		label(Rect2(10, 0, rect.size.x - 20, foot), title, size, INK, HORIZONTAL_ALIGNMENT_CENTER, strip)
	pop(shape, 0.7)
	return shape


## Zeile „Name: Wert“ mit zwei Pfeilen. Liefert [links, Mitte, rechts].
func choice(rect: Rect2, title: String, value: String, color: Array[Color] = SLATE) -> Array[UiShape]:
	var arrow := minf(rect.size.y, 96.0)
	var shapes: Array[UiShape] = []
	var middle := UiShape.make(Rect2(rect.position.x + arrow + 12, rect.position.y, rect.size.x - arrow * 2 - 24, rect.size.y), Color(CREAM), Color("efe4ff"), 22)
	middle.edge = 5
	middle.shadow = Vector2(4, 7)
	var tint := UiShape.make(Rect2(0, 0, middle.size.x * 0.4, rect.size.y), color[0], color[1], 20)
	for side in [-1, 1]:
		var x := rect.position.x if side < 0 else rect.end.x - arrow
		var shape := UiShape.make(Rect2(x, rect.position.y, arrow, rect.size.y), ORANGE[0], ORANGE[1], 22)
		shape.lip = 8
		shape.edge = 5
		shape.gloss = 1.0
		shape.shadow = Vector2(4, 7)
		root.add_child(shape)
		var mid := Vector2(arrow, rect.size.y - 8) / 2.0
		var sign := Polygon2D.new()
		var k := rect.size.y * 0.24
		sign.polygon = PackedVector2Array([mid + Vector2(side * k, 0), mid + Vector2(-side * k * 0.75, -k), mid + Vector2(-side * k * 0.75, k)])
		sign.color = Color.WHITE
		shape.add_child(sign)
		shapes.append(shape)
		slide(shape, Vector2(260, 0))
		_order -= 1
	root.add_child(middle)
	middle.add_child(tint)
	label(Rect2(20, 0, tint.size.x - 34, rect.size.y), title, mini(36, roundi(rect.size.y * 0.6)), Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, tint, false, 8)
	var text := label(Rect2(tint.size.x + 14, 0, middle.size.x - tint.size.x - 34, rect.size.y), value, mini(42, roundi(rect.size.y * 0.68)), INK, HORIZONTAL_ALIGNMENT_CENTER, middle)
	text.name = "Wert"
	slide(middle, Vector2(260, 0))
	for shape: UiShape in [shapes[0], middle, shapes[1]]:
		shape.set_meta("platz", Vector2(shape.get_meta("platz", shape.position)))
	return [shapes[0], middle, shapes[1]]


## Rundes Abzeichen mit Text, zum Beispiel ein Platz.
func badge(at: Vector2, r: float, text: String, color: Array[Color] = GOLD, parent: Control = null) -> UiShape:
	var shape := UiShape.make(Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), color[0], color[1], r)
	shape.edge = maxf(3.0, r * 0.12)
	shape.rim = maxf(2.0, r * 0.1)
	(parent if parent else root).add_child(shape)
	label(Rect2(0, -r * 0.04, r * 2.0, r * 2.0), text, roundi(r * 1.15), Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, shape, true, roundi(r * 0.26))
	return shape


## Streckenplan als dicke Linie mit Startpunkt.
func route(rect: Rect2, corners: Array, parent: Control = null, color := Color.WHITE) -> void:
	var points := route_points(corners)
	var bounds := Rect2(points[0], Vector2.ZERO)
	for point in points:
		bounds = bounds.expand(point)
	var zoom := minf((rect.size.x - 30) / bounds.size.x, (rect.size.y - 30) / bounds.size.y)
	var thick := clampf(minf(rect.size.x, rect.size.y) / 116.0, 0.45, 1.0)
	for layer in 2:
		var line := Line2D.new()
		line.width = (20 if layer == 0 else 10) * thick
		line.closed = true
		line.joint_mode = Line2D.LINE_JOINT_ROUND
		line.default_color = INK if layer == 0 else color
		for point in points:
			line.add_point(rect.get_center() + (point - bounds.get_center()) * zoom)
		(parent if parent else root).add_child(line)
	badge(rect.get_center() + (Vector2(corners[0].x, corners[0].z) - bounds.get_center()) * zoom, 13 * thick, "", RED, parent)


## Ecken wie auf der echten Strecke abgerundet.
static func route_points(corners: Array) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in corners.size():
		var here := Vector2(corners[i].x, corners[i].z)
		var before := Vector2(corners[i - 1].x, corners[i - 1].z)
		var after := Vector2(corners[(i + 1) % corners.size()].x, corners[(i + 1) % corners.size()].z)
		var a := here.move_toward(before, minf(corners[i].w, here.distance_to(before) * 0.45))
		var b := here.move_toward(after, minf(corners[i].w, here.distance_to(after) * 0.45))
		for k in 7:
			points.append(a.bezier_interpolate(a.lerp(here, 0.6), b.lerp(here, 0.6), b, k / 6.0))
	return points


# --- Bewegungen, alle enden von selbst ---

## Aufploppen, jedes weitere Teil der Seite etwas später.
func pop(node: Control, from := 0.3) -> void:
	if still:
		return
	var wait := 0.1 + _order * 0.035
	_order += 1
	run(wait + 0.4)
	node.scale = Vector2.ONE * from
	node.modulate.a = 0.0
	var tween := node.create_tween()
	tween.tween_interval(wait)
	tween.tween_property(node, "modulate:a", 1.0, 0.06)
	tween.parallel().tween_property(node, "scale", Vector2.ONE, 0.36).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func slide(node: Control, from: Vector2, extra := 0.0) -> void:
	if still:
		return
	var wait := extra + 0.08 + _order * 0.035
	_order += 1
	run(wait + 0.42)
	var goal := node.position
	node.set_meta("platz", goal)
	node.position = goal + from
	node.modulate.a = 0.0
	var tween := node.create_tween()
	tween.tween_interval(wait)
	tween.tween_property(node, "modulate:a", 1.0, 0.08)
	tween.parallel().tween_property(node, "position", goal, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Beim Umblättern der Werte soll nicht die ganze Seite neu hüpfen.
var still := false


## Gewählt oder nicht: wächst, leuchtet, das Bild wippt.
func focus(node: UiShape, on: bool) -> void:
	if not is_instance_valid(node) or node.has_meta("fokus") and node.get_meta("fokus") == on:
		return
	node.set_meta("fokus", on)
	node.z_index = 1 if on else 0
	run(0.4)
	if node.has_meta("tween") and is_instance_valid(node.get_meta("tween")):
		(node.get_meta("tween") as Tween).kill()
	var grow := clampf(1.0 + 16.0 / maxf(node.size.x, node.size.y), 1.02, 1.09)
	var tween := node.create_tween().set_parallel()
	node.set_meta("tween", tween)
	node.modulate.a = 1.0
	tween.tween_property(node, "glow", 1.0 if on else 0.0, 0.12)
	tween.tween_property(node, "scale", Vector2.ONE * (grow if on else 1.0), 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var image := node.find_child("Bild", true, false) as Control
	if image and image.get_parent() == node:
		tween.tween_property(image, "scale", Vector2.ONE * (1.09 if on else 1.0), 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if on:
			image.rotation = -0.05
			tween.tween_property(image, "rotation", 0.0, 0.38).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func press(node: UiShape) -> void:
	if not is_instance_valid(node):
		return
	run(0.35)
	var tween := node.create_tween()
	tween.tween_property(node, "scale", Vector2(0.95, 0.88), 0.05)
	tween.tween_property(node, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Neuer Wert in einer Auswahlzeile: der alte rutscht weg, der neue rein. step -1 oder 1.
func swap(node: Label, step: int) -> void:
	run(0.3)
	var goal := node.position
	node.position.x = goal.x + 70.0 * step
	node.modulate.a = 0.0
	var tween := node.create_tween().set_parallel()
	tween.tween_property(node, "position:x", goal.x, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(node, "modulate:a", 1.0, 0.1)


## Zahl hochzählen. pattern enthält ein %d.
func count(node: Label, pattern: String, from: int, to: int, wait := 0.3, seconds := 0.7) -> void:
	run(wait + seconds + 0.1)
	node.text = pattern % from
	var tween := node.create_tween()
	tween.tween_interval(wait)
	tween.tween_method(func(value: float) -> void: node.text = pattern % roundi(value), float(from), float(to), seconds).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)


## Karos wischen über die Tafel, zum Beispiel beim Laden. closed: am Ende bedeckt.
func wipe(closed := true) -> void:
	run(0.5)
	var area := Vector2(view.size)
	var s := 96.0
	for x in ceili(area.x / s):
		for y in ceili(area.y / s):
			var box := ColorRect.new()
			box.color = INK if (x + y) % 2 == 0 else CREAM
			box.size = Vector2(s, s) + Vector2.ONE
			box.position = Vector2(x, y) * s
			box.pivot_offset = box.size / 2.0
			box.scale = Vector2.ZERO if closed else Vector2.ONE
			root.add_child(box)
			var tween := box.create_tween()
			tween.tween_interval((x + y) * 0.011)
			tween.tween_property(box, "scale", Vector2.ONE if closed else Vector2.ZERO, 0.16)
			if not closed:
				tween.tween_callback(box.queue_free)
