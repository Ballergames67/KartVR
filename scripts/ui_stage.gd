class_name UiStage
extends Node3D
## Kleine 3D-Bühne neben der Menütafel: Drehteller mit gewähltem Fahrzeug und Fahrer, beim Ergebnis das Siegertreppchen.
## Läuft auch, wenn das Spiel angehalten ist.

const SIZE := 0.3

var _plate: Node3D
var _steps: Node3D
var _rig: KartRig
var _bits: Bits
var _clock := 0.0
var _shown := ""
var _next_bits := 0.0
var _party := 0.0


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	scale = Vector3.ONE * SIZE
	visible = false


## Fahrzeug 0 bis 8 und Figur auf dem Drehteller. Bei neuer Wahl ploppt sie auf und jubelt.
func show_driver(body: int, character: int, color: Color) -> void:
	visible = true
	_party = 0.0
	_free_steps()
	if _plate == null:
		_plate = Node3D.new()
		add_child(_plate)
		Toon.instance(Props.mesh("buehne"), _plate)
	_plate.visible = true
	var key := "%d %d %s" % [body, character, color.to_html()]
	if key == _shown:
		return
	_shown = key
	if _rig:
		_rig.queue_free()
	_rig = KartRig.new()
	_plate.add_child(_rig)
	_rig.setup(KartModel.body_name(body).id, color, int(KartModel.is_bike(body)), character, false)
	_rig.position.y = 0.24
	_rig.scale = Vector3.ONE * 0.3
	var tween := create_tween()
	tween.tween_property(_rig, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if _rig.driver:
		_rig.driver.cheer()
	_make_bits()
	_burst(Vector3(0, 0.6, 0), 14, 3.4, 2.6, 0.13, 0.9, 0.5)


## places: bis zu drei [Figur, Farbe], der Sieger zuerst.
func show_winners(places: Array) -> void:
	visible = true
	_shown = ""
	if _plate:
		_plate.visible = false
	_free_steps()
	_steps = Node3D.new()
	add_child(_steps)
	Toon.instance(Props.mesh("treppchen"), _steps)
	for i in mini(places.size(), 3):
		var driver := DriverRig.new()
		_steps.add_child(driver)
		driver.setup(places[i][0], places[i][1], -1, true)
		driver.rotation.y = PI + [0.0, -0.25, 0.25][i]
		var goal: Vector3 = [Vector3(0, 1.03, 0), Vector3(-1.25, 0.71, 0), Vector3(1.25, 0.49, 0)][i]
		driver.position = goal + Vector3(0, 2.6, 0)
		var tween := create_tween()
		tween.tween_interval(0.25 + (2 - i) * 0.3)
		tween.tween_property(driver, "position", goal, 0.55).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		tween.tween_callback(driver.win if i == 0 else driver.cheer)
	_party = 9.0
	_make_bits()


func hide_all() -> void:
	visible = false
	_party = 0.0


func _free_steps() -> void:
	if _steps:
		_steps.queue_free()
		_steps = null


func _make_bits() -> void:
	if _bits == null:
		_bits = Bits.make("bit_stern", 60, self)
		_bits.gravity = 4.0 * SIZE


## Die Teilchen leben im Raum der Welt, deshalb hier umrechnen.
func _burst(from: Vector3, amount: int, speed: float, up: float, size: float, life: float, radius: float) -> void:
	var colors := [Color("ffd22e"), Color("ff5a7a"), Color("4ac8ff"), Color("6ee84a"), Color("b47aff")]
	colors.shuffle()
	_bits.burst(to_global(from), amount, speed * SIZE, up * SIZE, size * SIZE, life, colors, radius * SIZE)


func _process(delta: float) -> void:
	if not visible:
		return
	_clock += delta
	if _plate and _plate.visible:
		_plate.rotation.y = PI + 0.5 + sin(_clock * 0.35) * 0.9
	if _party > 0.0:
		_party -= delta
		_next_bits -= delta
		if _next_bits <= 0.0:
			_next_bits = 0.12
			_burst(Vector3(randf_range(-2.0, 2.0), 4.2, randf_range(-0.4, 0.6)), 2, 0.6, 0.2, 0.12, 2.4, 0.3)
