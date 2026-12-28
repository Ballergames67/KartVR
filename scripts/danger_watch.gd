class_name DangerWatch
extends Node3D
## Warnt vor allem, was von hinten kommt: Raketen, Homing-Rockets, Regenbogenfahrer und Bowlingkugeln.
## Ein Schild über dem Armaturenbrett zeigt Item, Abstand und Seite. Je näher, desto schneller blinkt und piept es.
## Darunter ein schmaler Balken für Windschatten, Drift und die Restzeit laufender Items.

## So weit hinten beginnt die Warnung je Item
const RANGE: Dictionary[int, float] = {Items.ROCKET: 70.0, Items.HOMING: 150.0, Items.RAINBOW: 28.0, Items.BOWLING: 45.0}
## Schild und Balken im Kart und auf dem Motorrad. Dort steht das Schild über dem Rückspiegel.
const PLACE: Array[Vector3] = [Vector3(0, 1.13, -1.15), Vector3(0, 1.6, -1.0)]
const BAR_PLACE: Array[Vector3] = [Vector3(0, 0.94, -1.1), Vector3(0, 1.2, -0.95)]
const SIZE := 0.13
const BAR := Vector2(0.3, 0.02)

var kart: Kart
var _sign: Node3D
var _icon: MeshInstance3D
var _arrow: MeshInstance3D
var _text: Label3D
var _bar: Node3D
var _fill: MeshInstance3D
var _paint: StandardMaterial3D
var _shown := Items.NONE
var _clock := 0.0
var _beep := 0.0


## Alles, was sich racer von hinten nähert: [Item, Meter, Meter seitlich], das Dringendste zuerst.
static func dangers(race: Race, racer: Racer) -> Array[Array]:
	var found: Array[Array] = []
	var length := race.track.length
	for other in race.racers:
		if other == racer or not other.untouchable() or race.same_team(other, racer):
			continue
		var type := Items.ROCKET if other.rocket_left > 0.0 else Items.RAINBOW
		var gap := wrapf(racer.distance - other.distance, -length / 2.0, length / 2.0)
		if gap > 0.0 and gap < RANGE[type] and other.speed > racer.speed + 1.0:
			found.append([type, gap, other.lateral - racer.lateral])
	for shot: ItemShot in race.shots.values():
		if shot.type == Items.HOMING:
			# Gefährlich nur für den, der gerade vorn liegt oder schon im Visier ist.
			var gap := wrapf(racer.distance - shot.offset, -length / 2.0, length / 2.0)
			if (shot.target == racer or (shot.target == null and race.first_racer() == racer)) and absf(gap) < RANGE[Items.HOMING]:
				found.append([Items.HOMING, maxf(gap, 1.0), 0.0])
		elif shot.type == Items.BOWLING and shot.thrower_id != racer.id:
			var gap := wrapf(racer.distance - shot.offset, -length / 2.0, length / 2.0)
			var ahead := -race.track.frame_at(shot.offset).basis.z
			if gap > 0.0 and gap < RANGE[Items.BOWLING] and shot.velocity.dot(ahead) > racer.speed + 1.0:
				found.append([Items.BOWLING, gap, shot.lateral - racer.lateral])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[1] / RANGE[a[0]] < b[1] / RANGE[b[0]])
	return found


func setup(p_kart: Kart) -> void:
	kart = p_kart
	_sign = Node3D.new()
	add_child(_sign)
	Toon.instance(ItemShapes.mesh("warnung"), _sign, Transform3D(Basis.from_scale(Vector3.ONE * SIZE), Vector3.ZERO))
	_icon = Toon.instance(null, _sign, Transform3D((Basis(Vector3.BACK, -0.5) * Basis(Vector3.UP, 1.3)).scaled(Vector3.ONE * SIZE * 0.9), Vector3(0, -0.014, 0.07)))
	var shape := PackedVector2Array([Vector2(0.0, 0.5), Vector2(0.62, 0.0), Vector2(0.0, -0.5)])
	_arrow = Toon.instance(ItemShapes.plate(shape, 0.1), _sign)
	_arrow.material_override = Toon.glow(Color(1.0, 0.13, 0.1))
	_text = Label3D.new()
	_text.font = UiKit.title_font()
	_text.font_size = 96
	_text.pixel_size = 0.065 / 96.0
	_text.outline_size = 26
	_text.outline_modulate = UiKit.INK
	_text.position = Vector3(0, -0.125, 0.03)
	_sign.add_child(_text)
	_sign.visible = false
	_bar = Node3D.new()
	add_child(_bar)
	var back := Toon.instance(Toon.box(Vector3(BAR.x + 0.012, BAR.y + 0.012, 0.004)), _bar)
	back.material_override = Toon.glow(UiKit.INK)
	_fill = Toon.instance(Toon.box(Vector3(1, BAR.y, 0.008)), _bar)
	_paint = Toon.glow(Color.WHITE)
	_fill.material_override = _paint
	_bar.visible = false


func set_vehicle(kind: int) -> void:
	_sign.position = PLACE[kind]
	_bar.position = BAR_PLACE[kind]


func update(delta: float) -> void:
	_clock += delta
	_show_bar()
	var all := dangers(kart.race, kart) if not kart.untouchable() and kart.finish_place == 0 else ([] as Array[Array])
	_sign.visible = not all.is_empty()
	if all.is_empty():
		_shown = Items.NONE
		_beep = 0.0
		return
	var type: int = all[0][0]
	var gap: float = all[0][1]
	var side: float = all[0][2]
	var near := 1.0 - clampf(gap / RANGE[type], 0.0, 1.0)
	if type != _shown:
		_shown = type
		_icon.mesh = Items.mesh(type)
	_text.text = "%d m" % maxi(1, roundi(gap))
	_arrow.visible = absf(side) > 1.0
	if _arrow.visible:
		var way := signf(side)
		_arrow.transform = Transform3D(Basis.from_scale(Vector3(way, 1, 1) * 0.09), Vector3(way * 0.15, 0, 0))
	# Pulsiert statt hart zu blinken, das ist in der Brille angenehmer.
	_sign.scale = Vector3.ONE * (1.0 + 0.14 * sin(_clock * lerpf(6.0, 20.0, near)) * lerpf(0.5, 1.0, near))
	_beep -= delta
	if _beep <= 0.0:
		_beep = lerpf(0.85, 0.16, near)
		Sounds.play(self, "warn", lerpf(-22.0, -12.0, near))
		kart.rumble(lerpf(0.1, 0.35, near), 0.05)


func _show_bar() -> void:
	var part := 0.0
	var color := Color.WHITE
	if kart.drift.side != 0:
		part = kart.drift.charge / Drift.LEVELS[2]
		color = Drift.COLORS[kart.drift.level()]
	elif kart.gps_left > 0.0:
		part = kart.gps_left / Racer.GPS_TIME
		color = Items.color(Items.GPS)
	elif kart.rainbow_left > 0.0:
		part = kart.rainbow_left / Racer.RAINBOW_TIME
		color = Color.from_hsv(fposmod(_clock * 0.55, 1.0), 0.75, 1.0)
	elif kart.shrink_left > 0.0:
		part = kart.shrink_left / Racer.SHRINK_TIME
		color = Items.color(Items.CLOUD)
	elif kart.shield_left > 0.0:
		part = kart.shield_left / Racer.SHIELD_TIME
		color = Items.color(Items.SHIELD)
	elif kart.draft > 0.25:
		part = kart.draft / Racer.DRAFT_TIME
		color = Color("7dffb0")
	_bar.visible = part > 0.0
	if not _bar.visible:
		return
	part = clampf(part, 0.02, 1.0)
	_fill.transform = Transform3D(Basis.from_scale(Vector3(BAR.x * part, 1, 1)), Vector3(BAR.x * (part - 1.0) / 2.0, 0, 0))
	_paint.albedo_color = color
