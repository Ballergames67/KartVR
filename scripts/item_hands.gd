class_name ItemHands
extends Node3D
## Items mit den Händen: Item aus dem Halter neben dem Lenkrad greifen (Grip) und werfen.
## Mit Schwung loslassen wirft dorthin, wohin die Hand sich bewegt, in jede Richtung.
## Bei ruhiger Hand zeigt ein Bogen, wohin es fliegt; Loslassen wirft genau dorthin.
## Was nicht geworfen wird, wirkt beim Loslassen. Benutzen lässt sich nur das vordere Item, das zweite rückt nach.

const ROULETTE_TIME := 1.4
const HOLDER := Vector3(0.42, 0.84, -0.22)
## Beim Motorrad weiter außen, damit der Lenkergriff frei bleibt.
const HOLDER_BIKE := Vector3(0.53, 0.94, -0.2)
const REACH := 0.25
## Der zweite Platz: kleiner und weiter außen
const SECOND := Vector3(0.19, -0.02, -0.12)
const SECOND_SIZE := 0.62
const DOTS := 24
## Ab diesem Tempo (m/s) zählt eine Handbewegung als Wurf.
const SWING_START := 1.1
## Aus Handtempo wird Wurftempo. In VR wirft man vorsichtiger als in echt.
const SWING_POWER := 4.6
const SWING_MIN := 7.0
const SWING_MAX := 30.0
## Über so viele Sekunden wird die Handbewegung gemittelt.
const SWING_WINDOW := 0.09
const HELP_ANGLE := 14.0
const HELP_RANGE := 45.0
## Der Boxhandschuh sucht sich sein Ziel großzügiger, dafür nur in der Nähe.
const PUNCH_ANGLE := 45.0

var kart: Kart
var holding_hand: XRController3D
## Restzeit des Item-Roulettes je Platz
var _roulette: Array[float] = [0.0, 0.0]
var _shown: Array[int] = [Items.NONE, Items.NONE]
## Gezeigte Nutzungen je Platz, der Dreifach-Turbo verliert mit jeder eine Rakete.
var _shown_uses: Array[int] = [0, 0]
## Federt kurz nach, wenn sich das Item im Halter ändert.
var _pop := 0.0
var _icon: MeshInstance3D
var _icon_next: MeshInstance3D
var _holder_next: MeshInstance3D
var _dots: MultiMeshInstance3D
var _target: MeshInstance3D
var _grip_down: Dictionary[XRController3D, bool] = {}
## Letzte Handpositionen relativ zum Kart: [Zeit, Position]
var _path: Array[Array] = []
var _clock := 0.0
var _near := false

@onready var holder: MeshInstance3D = $Holder
@onready var label: Label3D = $Holder/Label


func setup(p_kart: Kart) -> void:
	label.font = UiKit.text_font()
	kart = p_kart
	holder.mesh = Toon.combine([
		[Toon.ring(0.085, 0.115), Toon.at(0, -0.09, 0), Color(1, 0.8, 0.1)],
		[Toon.ring(0.07, 0.085), Toon.at(0, -0.085, 0), Toon.lit(Color(0.3, 0.9, 1))],
		[Toon.pill(0.025, 0.4), Toon.at(0, -0.28, 0), Color(0.3, 0.3, 0.4)]])
	_icon = MeshInstance3D.new()
	add_child(_icon)
	_icon_next = MeshInstance3D.new()
	add_child(_icon_next)
	_holder_next = Toon.instance(holder.mesh, self)

	var dot := Toon.ball(0.07)
	dot.radial_segments = 8
	dot.rings = 4
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = dot
	multi.instance_count = DOTS
	_dots = MultiMeshInstance3D.new()
	_dots.multimesh = multi
	_dots.material_override = Toon.glow(Color(1, 0.95, 0.3))
	_dots.top_level = true
	_dots.custom_aabb = AABB(Vector3.ONE * -1000, Vector3.ONE * 2000)
	add_child(_dots)
	_dots.global_transform = Transform3D.IDENTITY
	_target = Toon.instance(Toon.ring(0.8, 1.05), self)
	_target.material_override = Toon.glow(Color(1, 0.3, 0.2))
	_target.top_level = true
	_show_aim(false)


## Startet das Item-Roulette auf dem freien Platz. false, wenn beide belegt sind.
## Geklautes (uses > 0) ist sofort bereit.
func receive(type: int, uses := 0) -> bool:
	var slot := 0 if kart.item == Items.NONE else 1
	if not kart.give(type, uses):
		return false
	_roulette[slot] = ROULETTE_TIME if uses == 0 else 0.0
	Sounds.play(self, "item")
	return true


func ready_item() -> int:
	return kart.item if _roulette[0] <= 0.0 else Items.NONE


func update(delta: float) -> void:
	_clock += delta
	var side := 1.0 if GameSettings.strong_hand_right else -1.0
	holder.position = (HOLDER_BIKE if kart.vehicle == 1 else HOLDER) * Vector3(side, 1, 1)
	_holder_next.position = holder.position + SECOND * Vector3(side, 1, 1)
	_holder_next.scale = Vector3.ONE * SECOND_SIZE
	_icon_next.position = _holder_next.position + Vector3.UP * 0.012 * sin(_clock * 3.0 + 1.0)
	_icon_next.basis = Basis(Vector3.UP, _clock * 2.0).scaled(Vector3.ONE * 0.17 * SECOND_SIZE)
	_update_roulette(delta)
	if holding_hand and not holding_hand.get_has_tracking_data():
		_put_back()
	if holding_hand:
		_update_held()
	else:
		_icon.position = holder.position + Vector3.UP * 0.02 * sin(_clock * 3.0)
		_icon.basis = Basis(Vector3.UP, _clock * 2.0).scaled(Vector3.ONE * 0.17 * (1.2 if _near else 1.0) * (1.0 + 0.45 * _pop * _pop * sin(_pop * 9.0)))
		_try_grab()
	for hand in [kart.left_hand, kart.right_hand]:
		_grip_down[hand] = hand.get_float("grip") > 0.6


func _update_roulette(delta: float) -> void:
	_pop = maxf(_pop - delta * 3.0, 0.0)
	_roll(0, kart.item, kart.item_uses, _icon, delta)
	_roll(1, kart.item_next, kart.item_next_uses, _icon_next, delta)
	var text := Items.title(ready_item())
	if kart.item == Items.TRIPLE and text != "":
		text += "  x%d" % kart.item_uses
	if label.text != text:
		label.text = text


func _roll(slot: int, type: int, uses: int, icon: MeshInstance3D, delta: float) -> void:
	if type != Items.NONE and _roulette[slot] > 0.0:
		_roulette[slot] -= delta
		if _roulette[slot] > 0.0:
			_show_icon(slot, icon, int(_roulette[slot] * 12.0) % Items.NAMES.size(), 0)
			return
		kart.strong_hand().trigger_haptic_pulse("haptic", 0.0, 0.6 if slot == 0 else 0.3, 0.1, 0.0)
		Sounds.play(self, "ready")
	_show_icon(slot, icon, type, uses)


func _show_icon(slot: int, icon: MeshInstance3D, type: int, uses: int) -> void:
	if type == _shown[slot] and uses == _shown_uses[slot]:
		return
	if slot == 0 and uses > 0:
		_pop = 1.0
	_shown[slot] = type
	_shown_uses[slot] = uses
	icon.visible = type != Items.NONE
	if type != Items.NONE:
		icon.mesh = Items.mesh(type, uses)


func _try_grab() -> void:
	var was_near := _near
	_near = false
	if ready_item() == Items.NONE:
		return
	for hand: XRController3D in [kart.strong_hand(), kart.left_hand, kart.right_hand]:
		if not hand.get_has_tracking_data() or kart.steering_wheel.is_held_by(hand):
			continue
		if to_local(hand.global_position).distance_to(holder.position) > REACH:
			continue
		_near = true
		if not was_near:
			# Spürbar machen, dass man jetzt zugreifen kann.
			hand.trigger_haptic_pulse("haptic", 0.0, 0.25, 0.04, 0.0)
		if hand.get_float("grip") > 0.6 and not _grip_down.get(hand, false):
			holding_hand = hand
			_path.clear()
			hand.trigger_haptic_pulse("haptic", 0.0, 0.7, 0.08, 0.0)
			return


func _update_held() -> void:
	# Bewegung relativ zum Kart, sonst würde das Fahrtempo mitzählen.
	var pos := to_local(holding_hand.global_position)
	_path.append([_clock, pos])
	while _path.size() > 2 and _clock - _path[0][0] > SWING_WINDOW:
		_path.pop_front()
	_icon.transform = Transform3D((global_basis.inverse() * holding_hand.global_basis).orthonormalized().scaled(Vector3.ONE * 0.17), pos)
	_icon.position += _icon.basis.orthonormalized() * Vector3(0, 0, -0.07)
	# Der Trigger bleibt Gas bzw. Bremse, geworfen wird nur durch Loslassen.
	var release := holding_hand.get_float("grip") < 0.35

	if not Items.is_throwable(kart.item):
		if release:
			_use()
		return

	var swing := hand_velocity()
	var swinging := GameSettings.swing_throw and swing.length() > SWING_START
	var throw: Vector3
	if swinging:
		throw = _swing_velocity(kart.global_basis * swing)
	else:
		throw = Items.throw_velocity(-aim_node(holding_hand).global_basis.z, kart, Items.power(kart.item))
	if kart.item == Items.GLOVE:
		throw = _help_aim(throw.normalized(), PUNCH_ANGLE, ItemShot.PUNCH_RANGE + 2.0)
		swinging = true # keine Wurfbahn, der Schlag geht geradeaus
	var free := kart.cut == null and kart.race.can_drive(kart)
	_show_aim(not swinging and free)
	if not swinging and free:
		_update_aim(holding_hand.global_position, throw)
	if release and not free and (kart.item != Items.GLOVE or kart.cut == null):
		_put_back() # Auf der Abkürzung landete es auf der Hauptstrecke, vor dem Start und nach dem Ziel wird nicht geworfen.
	elif release:
		kart.race.throw_item(kart, kart.item, holding_hand.global_position, throw)
		holding_hand.trigger_haptic_pulse("haptic", 0.0, 0.8, 0.1, 0.0)
		_clear()


## Tempo der Hand relativ zum Kart, gemittelt über die letzten Augenblicke.
func hand_velocity() -> Vector3:
	if _path.size() < 2:
		return Vector3.ZERO
	var time: float = _path[-1][0] - _path[0][0]
	if time < 0.02:
		return Vector3.ZERO
	var mean: Vector3 = (_path[-1][1] - _path[0][1]) / time
	# Man lässt meist kurz nach dem schnellsten Punkt los: dessen Tempo zählt.
	var peak := mean.length()
	for i in range(2, _path.size()):
		peak = maxf(peak, _path[i][1].distance_to(_path[i - 2][1]) / maxf(_path[i][0] - _path[i - 2][0], 0.001))
	return mean.normalized() * minf(peak, mean.length() * 1.5)


func _swing_velocity(swing: Vector3) -> Vector3:
	var power := clampf(swing.length() * SWING_POWER, SWING_MIN, SWING_MAX)
	var dir := swing.normalized()
	if GameSettings.aim_help:
		dir = _help_aim(dir)
	return Items.throw_velocity(dir, kart, power / Items.THROW_SPEED * Items.power(kart.item))


## Dreht den Wurf ein Stück zum Gegner, der am nächsten an der Wurfrichtung liegt.
func _help_aim(dir: Vector3, help_angle := HELP_ANGLE, reach := HELP_RANGE) -> Vector3:
	var flat := Vector2(dir.x, dir.z)
	if flat.length() < 0.2:
		return dir
	var best := 0.0
	var best_angle := deg_to_rad(help_angle)
	for other in kart.race.racers:
		var to := other.global_position - kart.global_position
		if other == kart or kart.race.same_team(kart, other) or to.length() > reach or absf(to.y) > 5.0:
			continue
		var angle := flat.angle_to(Vector2(to.x, to.z))
		if absf(angle) < absf(best_angle):
			best_angle = angle
			best = angle
	return dir.rotated(Vector3.UP, -best * (0.75 if reach == HELP_RANGE else 1.0))


func aim_node(hand: XRController3D) -> XRController3D:
	return $"../XROrigin3D/RightAim" if hand == kart.right_hand else $"../XROrigin3D/LeftAim"


## Zeichnet die Wurfbahn mit derselben Rechnung wie der echte Wurf.
func _update_aim(from: Vector3, throw: Vector3) -> void:
	var pos := from
	var hint := kart.distance
	var done := false
	for i in DOTS:
		if not done:
			for half in 2:
				var state := ItemShot.fly(kart.race.track, pos, throw, hint, 0.03)
				pos = state[0]
				throw = state[1]
				hint = state[2].offset
				var ground := ItemShot.floor_at(kart.race.track, state[2], kart.height) + 0.15
				if pos.y <= ground:
					pos.y = ground
					done = true
					break
		_dots.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, pos))
	_target.global_transform = Transform3D(Basis.IDENTITY, pos)


func _show_aim(on: bool) -> void:
	_dots.visible = on
	_target.visible = on


## Controller verloren: Item zurück in den Halter statt irgendwohin werfen.
func _put_back() -> void:
	holding_hand = null
	_show_aim(false)


func _clear() -> void:
	holding_hand = null
	_show_aim(false)
	var last := kart.item_uses <= 1
	kart.spend()
	if last:
		_move_up()


## Der zweite Platz rückt nach vorn, auch mitten im Roulette.
func _move_up() -> void:
	_roulette = [_roulette[1], 0.0]


## Ein Magnet hat das vordere Item geklaut.
func lose() -> void:
	holding_hand = null
	_show_aim(false)
	kart.drop_item()
	_move_up()


## Sofort wirkendes Item benutzen. Geht es gerade nicht, liegt es wieder im Halter.
func _use() -> void:
	if kart.race.can_drive(kart) and Items.use(kart.item, kart):
		_clear()
	else:
		_put_back()


## Desktop-Test ohne Brille: Leertaste wirft nach vorne, X nach hinten.
func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo or holding_hand or ready_item() == Items.NONE:
		return
	if event.physical_keycode not in [KEY_SPACE, KEY_X]:
		return
	if Items.is_throwable(kart.item):
		if kart.cut or not kart.race.can_drive(kart):
			return
		var dir := kart.forward() * (-1.0 if event.physical_keycode == KEY_X else 1.0) + Vector3.UP * 0.25
		kart.race.throw_item(kart, kart.item, kart.global_position + Vector3.UP, Items.throw_velocity(dir.normalized(), kart, Items.power(kart.item)))
		_clear()
	else:
		_use()
