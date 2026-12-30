class_name SettingsMenu
extends Node3D
## Alle Menüs auf einer Tafel im Raum: Hauptmenü, Streckenwahl, Garage, Lobby, Ergebnis, Einstellungen.
## Bedienen: mit der starken Hand zeigen, Trigger drücken. Pause: Menü-Taste. B und Y schließen die Tafel nur, im Rennen driften sie.
## Am Desktop: Maus oder Pfeiltasten und Enter; Adressen lassen sich auch tippen.
## Aussehen und Bewegung kommen aus UiKit, die 3D-Bühne vor der Tafel aus UiStage.

const SIZE := Vector2(1536, 960)
const PANEL := Vector2(1.6, 1.0)
const PAD := 56.0
## Einer davon steht auf dem Ladebild.
const TIPS: Array[String] = [
	"Daumenstick drücken: hupen",
	"B oder Y im Sprung: Trick. Die Landung gibt Schub",
	"Gas erst bei „Jetzt Gas!“ drücken: Raketenstart",
	"Vier Sekunden dicht hinter jemandem: Windschatten",
	"Im Drift leicht gegenlenken: länger halten, mehr Schub",
	"Du kannst zwei Items tragen, benutzt wird das vordere",
	"Regenbogen und Rakete machen dich unverwundbar",
	"Wer genau hinsieht, findet auf fast jeder Strecke eine Abkürzung",
	"Mit einem Turbo kommst du über so manche Lücke",
	"Die Schutzblase fängt genau einen Treffer ab",
	"Ab 150 ccm: vor engen Kurven bremsen oder driften",
	"Auch im Drift darfst du bremsen, dann wird der Bogen enger",
	"Gold in allen Pokalen schaltet neue Klassen frei"]
const AUTO_NEXT := 15.0
## Untere Knopfreihe
const FOOT := 822.0
const FOOT_HIGH := 96.0

enum Page { HOME, MODE, SETUP, SETTINGS, MULTI, KEYPAD, LOBBY, RESULTS, LOADING, TRACKS, GARAGE }
enum Mode { SINGLE, TEAM, CUP }

const MODE_NAMES: Array[String] = ["Einzelrennen", "Teamrennen", "Grand Prix"]
## Tiefer liegende Seiten kommen von rechts, der Rückweg von links.
const DEPTH: Dictionary[Page, int] = {Page.HOME: 0, Page.MODE: 1, Page.MULTI: 1, Page.KEYPAD: 2, Page.TRACKS: 2, Page.SETUP: 3, Page.LOBBY: 3,
	Page.GARAGE: 5, Page.SETTINGS: 5, Page.RESULTS: 6, Page.LOADING: 7}
## Farben der Klassen, siehe SpeedClass
const CLASS_COLORS: Array[Array] = [UiKit.GREEN, UiKit.BLUE, UiKit.ORANGE, UiKit.PURPLE, UiKit.RED]
## Platz der 3D-Bühne vor der Tafel, in Pixeln
const WINDOW := Rect2(1030, 180, 450, 610)
## Größe des Logos über dem Rahmen
const LOGO := 0.62

## Ein Knopf auf der Tafel.
class Entry:
	var text: String
	var rect: Rect2
	var action: Callable
	var box: UiShape

var race: Race
var is_open := false
var page := Page.HOME
var address := ""
var entries: Array[Entry] = []
var kit: UiKit
var stage: UiStage
var _selected := 0
var _trigger_down := true
var _toggle_down := false
var _auto_left := 0.0
var _shown_second := -1
var _laser: MeshInstance3D
var _spot: MeshInstance3D
var _screen: MeshInstance3D
var _view: SubViewport
var _logo: MeshInstance3D
var _built := false
var _built_page := Page.HOME
## Seite, zu der Garage und Einstellungen zurückführen
var _from := Page.HOME
var _shown_cup := 0
## Warum die angetippte Klasse noch gesperrt ist, und was der letzte Pokal freigeschaltet hat
var _class_hint := ""
var _unlocked := ""
var _next_label: Label
var _load_label: Label
## Kleine Lautsprecher an den Startplätzen der Lobby, Spieler -> Zeichen
var _talk_badges: Dictionary[int, UiShape] = {}
var _step := 0
## Knopf, der beim Öffnen einer Seite gewählt ist
var _first := 0


func setup(p_race: Race) -> void:
	race = p_race
	process_mode = PROCESS_MODE_ALWAYS
	_view = SubViewport.new()
	_view.size = Vector2i(SIZE)
	_view.transparent_bg = true
	_view.disable_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	kit = UiKit.new()
	add_child(kit)
	kit.setup(_view)
	var quad := QuadMesh.new()
	quad.size = PANEL
	_screen = Toon.instance(quad, self)
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.disable_fog = true
	paint.render_priority = 10
	paint.albedo_texture = _view.get_texture()
	_screen.material_override = paint
	Toon.instance(Props.mesh("rahmen"), self)
	_logo = Toon.instance(Props.mesh("logo"), self)
	_logo.position = Vector3(0, 0.62, 0.03)
	_logo.visible = false
	stage = UiStage.new()
	add_child(stage)
	_laser = Toon.instance(Toon.tube(0.003, 0.003, 1.0), self)
	_laser.material_override = Toon.glow(Color(1, 0.9, 0.3))
	_laser.top_level = true
	_spot = Toon.instance(Toon.ball(0.009), self)
	_spot.material_override = Toon.glow(Color(1, 0.95, 0.5))
	visible = false
	_laser.visible = false
	_shown_cup = Net.cup if Net.cup >= 0 else TrackList.cup_of(maxi(Net.choice, 0))
	Net.changed.connect(_on_net_changed)
	if Net.voice:
		Net.voice.talk_changed.connect(_show_talking)


func open() -> void:
	if race.started:
		_show(Page.LOBBY if Net.active else Page.HOME)
	else:
		Music.play("menue")
		_show(Page.LOBBY if Net.active else (Page.MULTI if Net.notice != "" else Page.HOME))


func open_results() -> void:
	_unlocked = ""
	_auto_left = AUTO_NEXT if Net.is_host() and Net.has_next_race() else 0.0
	_show(Page.RESULTS)


func show_loading(title: String) -> void:
	_show(Page.LOADING)
	var index := TrackList.ALL.find_custom(func(entry: Dictionary) -> bool: return entry.name == title)
	if index >= 0:
		_photo(kit.picture(Rect2(Vector2.ZERO, SIZE), "strecke_%d" % index, true, null, 34))
		kit.picture(Rect2(1200, 560, 300, 300), "pokal_%d" % TrackList.cup_of(index))
	kit.still = true
	kit.header("Gleich geht's los!", "", UiKit.ORANGE)
	kit.still = false
	var tip := UiShape.make(Rect2(PAD, 176, 760, 128), Color(UiKit.INK, 0.82), Color(UiKit.INK, 0.82), 26)
	kit.root.add_child(tip)
	kit.label(Rect2(28, 10, 200, 44), "Tipp", 34, UiKit.YELLOW, HORIZONTAL_ALIGNMENT_LEFT, tip, true)
	kit.label(Rect2(28, 50, 710, 70), TIPS.pick_random(), 31, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, tip)
	var band := UiShape.make(Rect2(-40, 730, 1180, 150), UiKit.INK, UiKit.INK, 14)
	band.skew = 46
	band.rim = 7
	kit.root.add_child(band)
	kit.label(Rect2(100, 8, 1000, 84), title, 72, UiKit.YELLOW, HORIZONTAL_ALIGNMENT_LEFT, band, true)
	_load_label = kit.label(Rect2(102, 88, 1000, 46), "%s  ·  %s" % [SpeedClass.title(Net.engine), TrackList.ALL[index].info] if index >= 0 else "wird geladen ...", 34, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, band)
	kit.refresh()


## Nur im Browser: Die Strecke kommt noch aus dem Netz, part geht von 0 bis 1.
func show_progress(part: float) -> void:
	var text := "Strecke wird geladen  ·  %d %%" % roundi(part * 100.0)
	if is_instance_valid(_load_label) and _load_label.text != text:
		_load_label.text = text
		kit.refresh()


func _show(p_page: Page) -> void:
	is_open = true
	visible = true
	race.kart.show_hud(false)
	race.kart.hands.visible = false
	race.kart.hands._put_back() # sonst fliegt das gehaltene Item nach der Pause irgendwohin
	_trigger_down = true
	# Im Mehrspieler läuft das Rennen weiter, die anderen können nicht warten.
	get_tree().paused = not Net.in_race and p_page != Page.RESULTS
	show_page(p_page)
	if p_page == Page.LOADING:
		scale = Vector3.ONE # Gleich steht das Bild still, da muss die Tafel schon offen sein.
		return
	# Die Tafel klappt auf.
	scale = Vector3(0.7, 0.02, 1)
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector3.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func close() -> void:
	is_open = false
	visible = false
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	race.kart.show_hud(true)
	race.kart.hands.visible = true
	_laser.visible = false
	stage.hide_all()
	Net.search(false)
	get_tree().paused = false


func show_page(p_page: Page) -> void:
	if p_page != page:
		_selected = -1
		_class_hint = ""
	if p_page == Page.MULTI and page != Page.MULTI:
		Net.search(true)
	elif page == Page.MULTI and p_page != Page.MULTI:
		Net.search(false)
	if p_page in [Page.GARAGE, Page.SETTINGS] and not page in [Page.GARAGE, Page.SETTINGS]:
		_from = page
	page = p_page
	_rebuild()


func _on_net_changed() -> void:
	if not is_open:
		return
	if Net.active and page in [Page.MULTI, Page.KEYPAD, Page.HOME]:
		show_page(Page.LOBBY)
	elif not Net.active and page == Page.LOBBY:
		show_page(Page.MULTI)
	elif page in [Page.MULTI, Page.KEYPAD, Page.LOBBY]:
		if page == Page.MULTI and not Net.active and not Net.connecting and not Net.searching:
			Net.search(true) # nach einem gescheiterten Beitritt weitersuchen
		_rebuild()


func _rebuild() -> void:
	# Dieselbe Seite mit neuen Werten: ohne Schwung, nur das Geänderte bewegt sich.
	var same := _built and _built_page == page
	kit.still = same
	var move := 0 if same or page == Page.LOADING else (1 if DEPTH[page] >= DEPTH[_built_page] else -1)
	entries.clear()
	_first = 0
	_next_label = null
	var look := _background()
	kit.page(look, move)
	_built = true
	_built_page = page
	_show_logo(page == Page.HOME)
	match page:
		Page.HOME: _build_home()
		Page.MODE: _build_mode()
		Page.TRACKS: _build_tracks()
		Page.SETUP: _build_setup()
		Page.GARAGE: _build_garage()
		Page.SETTINGS: _build_settings()
		Page.MULTI: _build_multi()
		Page.KEYPAD: _build_keypad()
		Page.LOBBY: _build_lobby()
		Page.RESULTS: _build_results()
	if not page in [Page.HOME, Page.GARAGE, Page.RESULTS]:
		stage.hide_all()
	kit.still = false
	if _selected < 0 or _selected >= entries.size():
		_selected = clampi(_first, 0, entries.size() - 1)
	_mark()


func _background() -> Array[Color]:
	match page:
		Page.MODE, Page.MULTI, Page.KEYPAD: return UiKit.LAGOON
		Page.TRACKS, Page.SETUP: return UiKit.cup_color(_shown_cup) if page == Page.TRACKS or Net.cup >= 0 or Net.choice >= 0 else UiKit.GRAPE
		Page.GARAGE: return UiKit.GRAPE
		Page.SETTINGS: return UiKit.SLATE
		Page.LOBBY: return UiKit.FOREST
		Page.RESULTS: return UiKit.GOLD
		Page.LOADING: return UiKit.SUNSET
	return UiKit.SKY


func _show_logo(on: bool) -> void:
	if on == _logo.visible:
		return
	_logo.visible = on
	if on:
		_logo.scale = Vector3.ONE * 0.05
		_logo.create_tween().tween_property(_logo, "scale", Vector3.ONE * LOGO, 0.7).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


# --- Seiten ---

func _build_home() -> void:
	var pause := race.started and not race.over
	if pause:
		kit.header("Pause", "%s  ·  %s" % [race.track.spec.name, SpeedClass.title(race.engine)], UiKit.ORANGE)
		_button(Rect2(PAD, 214, 920, 200), "Weiterfahren", close, UiKit.GREEN, 78)
		_button(Rect2(PAD, 446, 920, 130), "Neu starten", _restart, UiKit.BLUE, 52)
		_button(Rect2(PAD, 608, 920, 130), "Zum Hauptmenü", Net.quit_race, UiKit.RED, 52)
		_button(Rect2(PAD, FOOT, 920, FOOT_HIGH), "Einstellungen", show_page.bind(Page.SETTINGS), UiKit.GREY, 44)
	else:
		kit.header("Auf die Plätze!", "", UiKit.RED)
		_card(Rect2(PAD + 6, 196, 440, 560), "Solo", "Gegen Computergegner", "solo", show_page.bind(Page.MODE), UiKit.ORANGE)
		_card(Rect2(PAD + 480, 196, 440, 560), "Koop", "Zusammen online" if Web.active() else "Zusammen im WLAN", "koop", show_page.bind(Page.MULTI), UiKit.TEAL)
		_button(Rect2(PAD, FOOT, 920, FOOT_HIGH), "Einstellungen", show_page.bind(Page.SETTINGS), UiKit.GREY, 44)
	_own_driver(not pause)


## Rechts steht die eigene Figur mit Fahrzeug in 3D vor der Tafel.
func _own_driver(can_change := true) -> void:
	var box := kit.panel(WINDOW)
	kit.label(Rect2(16, 12, WINDOW.size.x - 32, 62), Characters.title(GameSettings.character), 50, UiKit.YELLOW, HORIZONTAL_ALIGNMENT_CENTER, box, true, 10)
	kit.label(Rect2(16, 70, WINDOW.size.x - 32, 40), "fährt %s" % KartModel.body_name(GameSettings.body).name, 32, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, box)
	stage.show_driver(GameSettings.body, GameSettings.character, race.kart.color)
	_place_stage(Vector2(WINDOW.get_center().x, WINDOW.end.y - 90), 0.12)
	if can_change:
		_button(Rect2(WINDOW.position.x, FOOT, WINDOW.size.x, FOOT_HIGH), "Fahrer wählen", show_page.bind(Page.GARAGE), UiKit.PINK, 44)


## Stellt die Bühne vor diese Stelle der Tafel.
func _place_stage(pixel: Vector2, size: float) -> void:
	stage.position = Vector3((pixel.x / SIZE.x - 0.5) * PANEL.x * 0.84, (0.5 - pixel.y / SIZE.y) * PANEL.y * 0.84 - 0.02, 0.26)
	stage.scale = Vector3.ONE * size


func _build_mode() -> void:
	kit.header("Wie willst du fahren?", "", UiKit.ORANGE)
	var infos: Array[String] = ["Jeder gegen jeden", "Rot gegen Blau", "Vier Strecken, ein Pokal"]
	for i in 3:
		_card(Rect2(PAD + 6 + i * 478, 210, 446, 550), MODE_NAMES[i], infos[i], ["rennen", "team", "pokal"][i], func() -> void:
			_set_mode(i)
			show_page(Page.TRACKS), [UiKit.ORANGE, UiKit.RED, UiKit.PURPLE][i])
	_back(Page.HOME)


func mode() -> Mode:
	return Mode.CUP if Net.cup >= 0 else (Mode.TEAM if Net.teams else Mode.SINGLE)


func _set_mode(p_mode: Mode) -> void:
	Net.cup = _shown_cup if p_mode == Mode.CUP else -1
	Net.teams = p_mode == Mode.TEAM
	Net.changed.emit()


## Oben die elf Pokale, darunter die vier Strecken des gewählten.
func _build_tracks() -> void:
	var cup := Net.cup >= 0
	kit.header("Pokal wählen" if cup else "Strecke wählen", "", UiKit.RED)
	_class_chips(Rect2(744, 46, SIZE.x - 744 - PAD, 84))
	var wide := (SIZE.x - PAD * 2 - 10 * 12.0) / 11.0
	for i in TrackList.CUPS.size():
		var tile := _tile(Rect2(PAD + i * (wide + 12), 178, wide, 128), "pokal_%d" % i, "", TrackList.CUPS[i].name, _pick_cup.bind(i), UiKit.cup_color(i), i == _shown_cup)
		var medal: int = Race.Records.medal(i, SpeedClass.ALL[Net.engine].id)
		if cup and medal > 0:
			kit.badge(Vector2(wide - 20, 22), 21, str(medal), _medal_colors(medal), tile)
	_first = _shown_cup
	var info: Dictionary = TrackList.CUPS[_shown_cup]
	var won: int = Race.Records.medal(_shown_cup, SpeedClass.ALL[Net.engine].id) if cup else 0
	kit.label(Rect2(PAD, 320, 700, 66), info.name if won == 0 else "%s  ·  %s" % [info.name, ["Gold", "Silber", "Bronze"][won - 1]], 52, UiKit.YELLOW, HORIZONTAL_ALIGNMENT_LEFT, null, true, 12)
	if _class_hint != "":
		kit.label(Rect2(660, 326, SIZE.x - 660 - PAD, 58), _class_hint, 32, UiKit.YELLOW, HORIZONTAL_ALIGNMENT_RIGHT, null, false, 8)
	else:
		kit.label(Rect2(780, 326, SIZE.x - 780 - PAD, 58), info.info, 36, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, null, false, 8)
	var random := TrackList.is_random_cup(_shown_cup)
	var size := Vector2((SIZE.x - PAD * 2 - 3 * 24.0) / 4.0, 392)
	for i in TrackList.CUP_SIZE:
		var track := _shown_cup * TrackList.CUP_SIZE + i
		var rect := Rect2(PAD + i * (size.x + 24), 400, size.x, size.y)
		var act := func() -> void:
			if not cup:
				Net.choice = -1 if random else track
			GameSettings.save_file()
			show_page(_after_tracks())
		if random:
			_tile(rect, "zufall", "Überraschung", "Zufall", act, UiKit.PURPLE)
		else:
			var tile := _tile(rect, "strecke_%d" % track, TrackList.title(track), TrackList.title(track), act, UiKit.cup_color(_shown_cup), not cup and Net.choice == track, true, 34)
			var plan := UiShape.make(Rect2(size.x - 142, 12, 130, 116), Color(UiKit.INK, 0.72), Color(UiKit.INK, 0.72), 18)
			tile.add_child(plan)
			kit.route(Rect2(Vector2.ZERO, plan.size), _corners(track), plan)
			_photo(tile.find_child("Bild", true, false))
			if cup:
				kit.badge(Vector2(34, 34), 30, str(i + 1), UiKit.GOLD, tile)
	_back(Page.LOBBY if Net.active else Page.MODE)
	if cup:
		_button(Rect2(700, FOOT, SIZE.x - 700 - PAD, FOOT_HIGH), "Diesen Pokal fahren", func() -> void: show_page(_after_tracks()), UiKit.GREEN, 50)
	else:
		_button(Rect2(1000, FOOT, SIZE.x - 1000 - PAD, FOOT_HIGH), "Zufällige Strecke", func() -> void:
			Net.choice = -1
			show_page(_after_tracks()), UiKit.PURPLE, 44)


## Die fünf Klassen nebeneinander. Gesperrte tragen ein Schloss und verraten beim Antippen, was noch fehlt.
func _class_chips(area: Rect2) -> void:
	var gap := 10.0
	var wide := (area.size.x - gap * (SpeedClass.ALL.size() - 1)) / SpeedClass.ALL.size()
	for i in SpeedClass.ALL.size():
		var open := SpeedClass.is_open(i)
		var act := func() -> void:
			_class_hint = "" if open else SpeedClass.hint(i)
			if open:
				Net.engine = i
				GameSettings.save_file()
				Net.send_lobby()
			_rebuild()
		var chip := _button(Rect2(area.position.x + i * (wide + gap), area.position.y, wide, area.size.y), SpeedClass.title(i), act,
			CLASS_COLORS[i] if i == Net.engine else UiKit.GREY if open else UiKit.SLATE, 29)
		if not open:
			_padlock(chip, Vector2(wide - 14, 8))


func _padlock(box: UiShape, at: Vector2) -> void:
	var bow := Line2D.new()
	for i in 9:
		bow.add_point(at + Vector2(-7.0 * cos(PI * i / 8.0), -9.0 * sin(PI * i / 8.0)))
	bow.width = 5
	bow.default_color = UiKit.CREAM
	box.add_child(bow)
	box.add_child(UiShape.make(Rect2(at - Vector2(12, 1), Vector2(24, 19)), UiKit.GOLD[0], UiKit.GOLD[1], 7))


## Fotos der Strecken stehen im Spiegel-Modus seitenverkehrt.
func _photo(picture: TextureRect) -> void:
	picture.flip_h = SpeedClass.is_mirrored(Net.engine)


## Die Pläne ebenso.
func _corners(track: int) -> Array:
	return TrackList.corners(track, SpeedClass.is_mirrored(Net.engine))


func _after_tracks() -> Page:
	Net.send_lobby()
	return Page.LOBBY if Net.active else Page.SETUP


func _pick_cup(index: int) -> void:
	_shown_cup = index
	if Net.cup >= 0:
		Net.cup = index
	_rebuild()


func _build_setup() -> void:
	kit.header(MODE_NAMES[mode()], "", UiKit.RED)
	_preview(Rect2(PAD, 190, 660, 590))
	_race_rows(Rect2(760, 190, SIZE.x - 760 - PAD, 590))
	_back(Page.TRACKS)
	_button(Rect2(PAD + 300, FOOT, 360, FOOT_HIGH), Characters.title(GameSettings.character), show_page.bind(Page.GARAGE), UiKit.PINK, 40, "fahrer_%d" % GameSettings.character)
	_button(Rect2(760, FOOT, SIZE.x - 760 - PAD, FOOT_HIGH), "Los geht's!", _start_alone, UiKit.GREEN, 62)
	_first = entries.size() - 1


## Bild der Strecke oder des Pokals, antippen führt zur Auswahl.
func _preview(area: Rect2) -> void:
	var colors := UiKit.cup_color(Net.cup if Net.cup >= 0 else (TrackList.cup_of(Net.choice) if Net.choice >= 0 else 10))
	if Net.cup < 0 and Net.choice >= 0:
		var photo := _tile(area, "strecke_%d" % Net.choice, "", TrackList.title(Net.choice), show_page.bind(Page.TRACKS), colors, false, true)
		_photo(photo.find_child("Bild", true, false))
		var record := Race.Records.best(TrackList.ALL[Net.choice].id, "runde", SpeedClass.ALL[Net.engine].id)
		_caption(photo, TrackList.title(Net.choice), TrackList.ALL[Net.choice].info + ("  ·  Beste Runde %s" % Race.Records.text(record) if record > 0.0 else ""))
		var plan := UiShape.make(Rect2(area.size.x - 226, 20, 206, 180), Color(UiKit.INK, 0.72), Color(UiKit.INK, 0.72), 24)
		photo.add_child(plan)
		kit.route(Rect2(Vector2.ZERO, plan.size), _corners(Net.choice), plan)
		return
	if Net.cup < 0:
		_caption(_tile(area, "zufall", "", "Zufall", show_page.bind(Page.TRACKS), colors), "Zufall", "Lass dich überraschen")
		return
	var box := _tile(area, "pokal_%d" % Net.cup, "", TrackList.CUPS[Net.cup].name, show_page.bind(Page.TRACKS), colors)
	var trophy := box.get_node("Bild") as Control
	trophy.size.y = 340
	trophy.pivot_offset = trophy.size / 2.0
	var random := TrackList.is_random_cup(Net.cup)
	for i in TrackList.CUP_SIZE:
		var place := Rect2(16 + i * 159, 334, 150, 96)
		var photo := kit.picture(place, "zufall" if random else "strecke_%d" % (Net.cup * TrackList.CUP_SIZE + i), not random, box, 0.0 if random else 16.0)
		if not random:
			_photo(photo)
		kit.badge(place.position + Vector2(20, 18), 19, str(i + 1), UiKit.GOLD, box)
		kit.label(Rect2(place.position + Vector2(-6, 97), Vector2(162, 32)), "Zufall" if random else TrackList.title(Net.cup * TrackList.CUP_SIZE + i), 19, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, box, false, 6)
	_caption(box, TrackList.CUPS[Net.cup].name, TrackList.CUPS[Net.cup].info)


## Die Strecken, um die es geht, nebeneinander mit Bild, Name und Plan: vier im Pokal, sonst eine. Antippen öffnet die Auswahl.
func _track_strip(area: Rect2, can_pick := true) -> void:
	var before := entries.size()
	if Net.cup < 0:
		var random := Net.choice < 0
		var colors := UiKit.PURPLE if random else UiKit.cup_color(TrackList.cup_of(Net.choice))
		var box := _tile(area, "zufall" if random else "strecke_%d" % Net.choice, "", TrackList.title(Net.choice), show_page.bind(Page.TRACKS), colors, false, not random)
		var band := UiShape.make(Rect2(0, area.size.y - 60, area.size.x, 60), UiKit.CREAM, Color("f2e8ff"), 18)
		box.add_child(band)
		kit.label(Rect2(20, 0, 330, 60), "Überraschung" if random else TrackList.title(Net.choice), 36, UiKit.INK, HORIZONTAL_ALIGNMENT_LEFT, band)
		kit.label(Rect2(350, 0, area.size.x - 370, 60), "Lass dich überraschen" if random else TrackList.ALL[Net.choice].info, 27, Color("5a4a80"), HORIZONTAL_ALIGNMENT_RIGHT, band)
		if not random:
			_photo(box.find_child("Bild", true, false))
			_plan(box, Net.choice, Vector2(112, 96))
	else:
		var random := TrackList.is_random_cup(Net.cup)
		var gap := 14.0
		var wide := (area.size.x - gap * (TrackList.CUP_SIZE - 1)) / TrackList.CUP_SIZE
		for i in TrackList.CUP_SIZE:
			var track := Net.cup * TrackList.CUP_SIZE + i
			var title := "Zufall" if random else TrackList.title(track)
			var box := _tile(Rect2(area.position + Vector2(i * (wide + gap), 0), Vector2(wide, area.size.y)), "zufall" if random else "strecke_%d" % track, title, title,
				show_page.bind(Page.TRACKS), UiKit.cup_color(Net.cup), false, not random, 23)
			kit.badge(Vector2(24, 24), 21, str(i + 1), UiKit.GOLD, box)
			if not random:
				_photo(box.find_child("Bild", true, false))
			if not random and area.size.y > 200:
				_plan(box, track, Vector2(84, 72))
	if not can_pick:
		entries.resize(before)


## Kleiner Streckenplan oben rechts auf einem Bild.
func _plan(box: UiShape, track: int, size: Vector2) -> void:
	var plan := UiShape.make(Rect2(box.size.x - size.x - 10, 10, size.x, size.y), Color(UiKit.INK, 0.72), Color(UiKit.INK, 0.72), 14)
	box.add_child(plan)
	kit.route(Rect2(Vector2.ZERO, plan.size), _corners(track), plan)


func _caption(box: UiShape, title: String, info: String) -> void:
	var strip := UiShape.make(Rect2(0, box.size.y - 124, box.size.x, 124), UiKit.CREAM, Color("f2e8ff"), 22)
	box.add_child(strip)
	kit.label(Rect2(26, 8, box.size.x - 52, 64), title, 50, UiKit.INK, HORIZONTAL_ALIGNMENT_LEFT, strip, true)
	kit.label(Rect2(28, 70, box.size.x - 56, 42), info, 30, Color("5a4a80"), HORIZONTAL_ALIGNMENT_LEFT, strip)


## Einstellbare Zeilen: gleich im Einzelspieler und beim Host.
func _race_rows(area: Rect2) -> void:
	var rows: Array[Array] = []
	var tracks := TrackList.ALL.size()
	if Net.cup >= 0:
		rows.append(["Pokal", TrackList.CUPS[Net.cup].name, func(step: int) -> void:
			Net.cup = posmod(Net.cup + step, TrackList.CUPS.size())
			_shown_cup = Net.cup])
		rows.append(["Wertung", "Teams" if Net.teams else "Jeder für sich", func(_step: int) -> void: Net.teams = not Net.teams])
	else:
		rows.append(["Strecke", TrackList.title(Net.choice), func(step: int) -> void:
			Net.choice = posmod(Net.choice + 1 + step, tracks + 1) - 1
			_shown_cup = TrackList.cup_of(maxi(Net.choice, 0))])
	if Net.teams:
		var least := maxi(1, maxi(Net.count_team(0), Net.count_team(1)))
		rows.append(["Teams", "%d gegen %d" % [Net.side_size(), Net.side_size()], func(step: int) -> void:
			Net.team_size = least + posmod(Net.side_size() - least + step, 7 - least)])
	else:
		rows.append(["Gegner", "%d Computer" % Net.bot_count(), func(step: int) -> void:
			Net.bots = posmod(Net.bot_count() + step, Net.MAX_PLAYERS - Net.players.size() + 1)])
	rows.append(["Klasse", SpeedClass.title(Net.engine), func(step: int) -> void: Net.engine = SpeedClass.step(Net.engine, step), CLASS_COLORS[Net.engine]])
	rows.append(["Stufe", Rival.LEVELS[Net.level].name, func(step: int) -> void: Net.level = posmod(Net.level + step, 3), [UiKit.GREEN, UiKit.ORANGE, UiKit.RED][Net.level]])
	rows.append(["Runden", str(Net.laps), func(step: int) -> void: Net.laps = posmod(Net.laps - 1 + step, 5) + 1])
	if not Net.active and Net.teams:
		rows.append(_team_row())
	_rows(area, rows)


func _team_row() -> Array:
	var team: int = Net.team_of.get(Net.my_id(), 0)
	return ["Team", Race.TEAM_NAMES[team], func(_step: int) -> void: Net.set_profile(GameSettings.body, GameSettings.character, 1 - team), UiKit.RED if team == 0 else UiKit.BLUE]


func _rows(area: Rect2, rows: Array[Array]) -> void:
	var gap := clampf(area.size.y / rows.size() * 0.18, 8.0, 20.0)
	var high := minf(102.0, (area.size.y - gap * (rows.size() - 1)) / rows.size())
	for i in rows.size():
		_choice(Rect2(area.position.x, area.position.y + i * (high + gap), area.size.x, high), rows[i][0], rows[i][1], rows[i][2],
			rows[i][3] if rows[i].size() > 3 else UiKit.SLATE)


## Steht das gewählte Feld schon da, geht es ohne Laden los.
func _start_alone() -> void:
	var same := Net.cup < 0 and Net.choice == Net.track_index and race.built == Race.signature() and not Net.teams
	if same and not race.started:
		close()
		race.begin()
	else:
		Net.start_race()


## Im Pokal dieselbe Strecke noch einmal, ohne Punkte zu verlieren.
func _restart() -> void:
	Net.autostart = true
	Net._reload()


## 28 Figuren, darunter neun Fahrzeuge, rechts dreht sich die Wahl in 3D.
func _build_garage() -> void:
	kit.header("Wer fährt?", "", UiKit.PINK)
	var step := Vector2(134, 118)
	_first = GameSettings.character
	for i in Characters.ALL.size():
		_tile(Rect2(Vector2(PAD, 176) + Vector2(i % 7, i / 7) * step, step - Vector2(16, 18)), "fahrer_%d" % i, "", Characters.title(i),
			_pick_look.bind(GameSettings.body, i), _portrait_color(i), i == GameSettings.character)
	for i in KartModel.body_count():
		_tile(Rect2(PAD + i * 104.2, 668, 90, 104), "fahrzeug_%d" % i, KartModel.body_name(i).name, KartModel.body_name(i).name,
			_pick_look.bind(i, GameSettings.character), UiKit.TEAL if KartModel.is_bike(i) else UiKit.ORANGE, i == GameSettings.body, false, 19)
	_own_driver(false)
	_button(Rect2(WINDOW.position.x, FOOT, WINDOW.size.x, FOOT_HIGH), "Fertig", show_page.bind(Page.HOME if _from == Page.LOBBY and not Net.active else _from), UiKit.GREEN, 54)
	_button(Rect2(PAD, FOOT, 440, FOOT_HIGH), "Überrasch mich", func() -> void:
		_pick_look(randi() % KartModel.body_count(), randi() % Characters.ALL.size()), UiKit.PURPLE, 44)


func _portrait_color(index: int) -> Array[Color]:
	return [UiKit.BLUE, UiKit.PINK, UiKit.GREEN, UiKit.ORANGE, UiKit.PURPLE, UiKit.TEAL, UiKit.RED][(index + index / 7 * 3) % 7]


func _pick_look(body: int, character: int) -> void:
	Net.set_profile(body, character, Net.team_of.get(Net.my_id(), 0))
	if not race.started:
		race.kart.number = KartModel.body_number(body)
		race.kart.use_vehicle(GameSettings.vehicle)
		race.kart.show_hud(false)
	_rebuild()


func _build_settings() -> void:
	kit.header("Einstellungen", "", UiKit.ORANGE)
	var rows: Array[Array] = [
		["Gegen Übelkeit", ["Aus", "Normal", "Stark"][GameSettings.comfort], func(step: int) -> void: GameSettings.comfort = posmod(GameSettings.comfort + step, 3), UiKit.TEAL],
		["Starke Hand", "Rechts" if GameSettings.strong_hand_right else "Links", func(_step: int) -> void: GameSettings.strong_hand_right = not GameSettings.strong_hand_right],
		["Lenkung", ["Ruhig", "Normal", "Direkt"][GameSettings.steering], func(step: int) -> void: GameSettings.steering = posmod(GameSettings.steering + step, 3)],
		["Werfen", "Mit Schwung" if GameSettings.swing_throw else "Nur zielen", func(_step: int) -> void: GameSettings.swing_throw = not GameSettings.swing_throw],
		["Zielhilfe", "An" if GameSettings.aim_help else "Aus", func(_step: int) -> void: GameSettings.aim_help = not GameSettings.aim_help],
		["Rückspiegel", "An" if GameSettings.mirror else "Aus", func(_step: int) -> void: GameSettings.mirror = not GameSettings.mirror],
		["Klassen", "Alle frei" if GameSettings.all_classes else "Mit Gold freispielen", func(_step: int) -> void:
			GameSettings.all_classes = not GameSettings.all_classes
			if Net.is_host():
				Net.engine = SpeedClass.allowed(Net.engine)],
		["Musik", ["Aus", "Leise", "Normal", "Laut"][GameSettings.music], func(step: int) -> void: GameSettings.music = posmod(GameSettings.music + step, 4)],
		["Geräusche", "An" if GameSettings.sound else "Aus", func(_step: int) -> void: GameSettings.sound = not GameSettings.sound],
	]
	if Web.active():
		rows.append(["Mikrofon", Voice.MODES[GameSettings.voice], func(step: int) -> void:
			GameSettings.voice = posmod(GameSettings.voice + step, 3)
			Voice.apply(), UiKit.GREEN])
		rows.append(["Stimmen", Voice.VOLUMES[GameSettings.voice_volume], func(step: int) -> void:
			GameSettings.voice_volume = posmod(GameSettings.voice_volume + step, 4)
			Voice.apply(), UiKit.GREEN])
	_rows(Rect2(PAD + 130, 176, SIZE.x - PAD * 2 - 260, 624) if rows.size() > 9 else Rect2(PAD + 130, 184, SIZE.x - PAD * 2 - 260, 600), rows)
	_button(Rect2(PAD, FOOT, 270, FOOT_HIGH), "Zurück", _leave_settings, UiKit.GREY, 44)
	_button(Rect2(860, FOOT, SIZE.x - 860 - PAD, FOOT_HIGH), "Sitz neu ausrichten", func() -> void: XRServer.center_on_hmd(XRServer.RESET_BUT_KEEP_TILT, true), UiKit.TEAL, 44)


func _leave_settings() -> void:
	show_page(Page.RESULTS if race.over else (Page.LOBBY if Net.active else Page.HOME))


func _build_multi() -> void:
	kit.header("Zusammen spielen", "", UiKit.TEAL)
	var wide := (SIZE.x - PAD * 2 - 40) / 2.0
	kit.panel(Rect2(PAD, 200, wide, 580))
	kit.label(Rect2(PAD + 30, 216, wide - 60, 56), "Offene Lobbys" if Web.active() else "Lobbys im selben WLAN", 42, UiKit.YELLOW, HORIZONTAL_ALIGNMENT_LEFT, null, false, 8)
	var shown := 0
	for ip: String in Net.lobbies:
		if shown < 3:
			_button(Rect2(PAD + 24, 296 + shown * 126, wide - 48, 104), "Mitfahren  %s  (%d/%d)" % [ip, Net.lobbies[ip][0], Net.MAX_PLAYERS], Net.join.bind(ip), UiKit.GREEN, 36)
			shown += 1
	if shown == 0:
		kit.picture(Rect2(PAD + wide / 2 - 130, 320, 260, 220), "koop").modulate = Color(1, 1, 1, 0.5)
		kit.label(Rect2(PAD + 30, 560, wide - 60, 56), "Gerade keine offen" if Web.active() else "Suche ...", 44, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	if Net.notice != "":
		kit.label(Rect2(PAD + 30, 700, wide - 60, 60), Net.notice, 36, UiKit.YELLOW, HORIZONTAL_ALIGNMENT_CENTER, null, false, 8)
	var left := PAD + wide + 40
	_card(Rect2(left, 200, wide - 6, 420), "Lobby eröffnen", "Die anderen treten dir bei", "koop", Net.host, UiKit.ORANGE)
	_button(Rect2(left, 664, wide - 6, 116), "Code eingeben" if Web.active() else "Adresse eingeben", show_page.bind(Page.KEYPAD), UiKit.BLUE, 48)
	_button(Rect2(PAD, FOOT, 270, FOOT_HIGH), "Zurück", func() -> void:
		Net.notice = ""
		if Net.connecting:
			Net.leave()
		show_page(Page.HOME), UiKit.GREY, 44)


func _build_keypad() -> void:
	if address == "" and not Web.active():
		address = GameSettings.last_address
	kit.header("Code der Lobby" if Web.active() else "Adresse des Hosts", "", UiKit.BLUE)
	kit.panel(Rect2(PAD, 184, SIZE.x - PAD * 2, 104))
	kit.label(Rect2(PAD, 184, SIZE.x - PAD * 2, 104), Net.notice if Net.notice != "" else (address if address != "" else "_"), 64, UiKit.YELLOW, HORIZONTAL_ALIGNMENT_CENTER, null, true)
	var wide := (SIZE.x - PAD * 2 - 40) / 3.0
	for row in 4:
		for i in 3:
			var key: String = ["123", "456", "789", ".0<"][row][i]
			if key == "." and Web.active():
				continue
			_button(Rect2(PAD + i * (wide + 20), 312 + row * 122, wide, 100), "Löschen" if key == "<" else key, _type_key.bind(key), UiKit.RED if key == "<" else UiKit.BLUE, 54)
	_back(Page.MULTI)
	_button(Rect2(790, FOOT, SIZE.x - 790 - PAD, FOOT_HIGH), "Beitreten", _join_address, UiKit.GREEN, 54)


func _build_lobby() -> void:
	var host := Net.is_host()
	kit.header("Lobby", "", UiKit.GREEN)
	kit.label(Rect2(560, 36, SIZE.x - 560 - PAD, 56), "%d von %d Fahrern" % [Net.players.size(), Net.MAX_PLAYERS], 46, UiKit.YELLOW, HORIZONTAL_ALIGNMENT_RIGHT, null, false, 10)
	kit.label(Rect2(560, 92, SIZE.x - 560 - PAD, 48), _lobby_address() if host else "Der Host wählt und startet das Rennen", 34, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, null, false, 8)

	# Links: zwölf Startplätze mit Porträt, darunter der eigene Fahrer und das Team.
	kit.panel(Rect2(PAD, 176, 580, 480))
	_talk_badges.clear()
	for i in Net.MAX_PLAYERS:
		var rect := Rect2(PAD + 20 + i % 4 * 138, 194 + i / 4 * 154, 124, 134)
		if i >= Net.players.size():
			var free := UiShape.make(rect, Color(1, 1, 1, 0.1), Color(1, 1, 1, 0.06), 20)
			kit.root.add_child(free)
			kit.label(Rect2(Vector2.ZERO, rect.size), "+", 60, Color(1, 1, 1, 0.3), HORIZONTAL_ALIGNMENT_CENTER, free, true)
			continue
		var id := Net.players[i]
		var color := Race._color(i, Net.team_of_player(id))
		var tile := kit.tile(rect, "fahrer_%d" % Net.character_of(id), "Du" if id == Net.my_id() else Net.player_name(id), [color.lightened(0.15), color.darkened(0.25)], id == Net.my_id(), false, 22)
		if Net.voice:
			_voice_tile(id, tile, rect)
	var half := Net.teams
	_button(Rect2(PAD, 684, 282 if half else 580, 100), Characters.title(GameSettings.character), show_page.bind(Page.GARAGE), UiKit.PINK, 40, "fahrer_%d" % GameSettings.character)
	if half:
		var team: int = Net.team_of.get(Net.my_id(), 0)
		_button(Rect2(PAD + 298, 684, 282, 100), "Team %s" % Race.TEAM_NAMES[team], func() -> void: Net.set_profile(GameSettings.body, GameSettings.character, 1 - team), UiKit.RED if team == 0 else UiKit.BLUE, 42)

	# Rechts: das Rennen.
	var right := Rect2(676, 176, SIZE.x - 676 - PAD, 608)
	if host:
		var wide := (right.size.x - 40) / 3.0
		for i in 3:
			_button(Rect2(right.position.x + i * (wide + 20), right.position.y, wide, 78), MODE_NAMES[i], func() -> void:
				_set_mode(i)
				Net.send_lobby(), UiKit.ORANGE if mode() == i else UiKit.GREY, 36)
		_track_strip(Rect2(right.position + Vector2(0, 94), Vector2(right.size.x, 140)))
		_race_rows(Rect2(right.position + Vector2(0, 250), right.size - Vector2(0, 250)))
	else:
		# Nur ansehen, der Host wählt.
		kit.panel(right)
		var title := TrackList.CUPS[Net.cup].name as String if Net.cup >= 0 else MODE_NAMES[mode()]
		if Net.cup >= 0:
			kit.picture(Rect2(right.position + Vector2(18, 12), Vector2(120, 120)), "pokal_%d" % Net.cup)
		var inset := 156.0 if Net.cup >= 0 else 28.0
		kit.label(Rect2(right.position + Vector2(inset, 14), Vector2(right.size.x - inset - 20, 66)), title, 54, UiKit.YELLOW, HORIZONTAL_ALIGNMENT_LEFT, null, true, 12)
		kit.label(Rect2(right.position + Vector2(inset, 80), Vector2(right.size.x - inset - 20, 48)), "%s  ·  %s  ·  %d Runden  ·  %d Computer%s" % [SpeedClass.title(Net.engine), Rival.LEVELS[Net.level].name, Net.laps, Net.bot_count(), "  ·  Teams" if Net.teams else ""],
			34, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, null, false, 8)
		_track_strip(Rect2(right.position + Vector2(20, 150), Vector2(right.size.x - 40, 370 if Net.cup >= 0 else 430)), false)
		if Net.cup >= 0:
			kit.label(Rect2(right.position + Vector2(20, 540), Vector2(right.size.x - 40, 50)), TrackList.CUPS[Net.cup].info, 34, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, null, false, 8)

	_button(Rect2(PAD, FOOT, 280, FOOT_HIGH), "Verlassen", Net.leave, UiKit.RED, 40)
	_button(Rect2(PAD + 300, FOOT, 280, FOOT_HIGH), "Einstellungen", show_page.bind(Page.SETTINGS), UiKit.GREY, 36)
	if race.started and not race.over:
		_button(Rect2(right.position.x, FOOT, 400, FOOT_HIGH), "Weiterfahren", close, UiKit.GREEN, 46)
		if host:
			_button(Rect2(right.position.x + 420, FOOT, right.size.x - 420, FOOT_HIGH), "Neues Rennen", Net.start_race, UiKit.ORANGE, 44)
	elif host and race.over and Net.cup_goes_on():
		_button(Rect2(right.position.x, FOOT, 400, FOOT_HIGH), "Neues Rennen", Net.start_race, UiKit.ORANGE, 44)
		_button(Rect2(right.position.x + 420, FOOT, right.size.x - 420, FOOT_HIGH), "Weiter im Pokal", Net.next_race, UiKit.GREEN, 46)
		_first = entries.size() - 1
	elif host:
		_button(Rect2(right.position.x, FOOT, right.size.x, FOOT_HIGH), "Rennen starten", Net.start_race, UiKit.GREEN, 60)
		_first = entries.size() - 1
	else:
		kit.label(Rect2(right.position.x, FOOT, right.size.x, FOOT_HIGH), "Warte auf den Host ...", 46, UiKit.YELLOW, HORIZONTAL_ALIGNMENT_CENTER, null, false, 10)


func _lobby_address() -> String:
	if Web.active():
		return "Code:  %s" % Net.lobby_code() if Net.lobby_code() != "" else "Lobby wird eröffnet ..."
	return "Adresse:  %s" % "   ".join(Net.my_addresses().slice(0, 2))


## Sprachchat in der Lobby: grüner Punkt, wer spricht. Antippen schaltet einen Mitspieler für einen selbst stumm.
func _voice_tile(id: int, tile: UiShape, rect: Rect2) -> void:
	var quiet := Voice.muted.has(id)
	_talk_badges[id] = kit.badge(Vector2(rect.size.x - 16, 16), 17, "×" if quiet else "♪", UiKit.RED if quiet else UiKit.GREEN, tile)
	_talk_badges[id].visible = quiet or id in Voice.talking
	if id != Net.my_id():
		_add_entry(rect, "%s stummschalten" % Net.player_name(id), func() -> void:
			Voice.toggle_mute(id)
			_rebuild(), tile)


func _show_talking() -> void:
	if not is_open or page != Page.LOBBY:
		return
	for id in _talk_badges:
		if is_instance_valid(_talk_badges[id]):
			_talk_badges[id].visible = Voice.muted.has(id) or id in Voice.talking
	kit.refresh()


func _build_results() -> void:
	var cup := Net.cup_running()
	var last := cup and not Net.has_next_race()
	var ids := Array(race.order)
	if cup:
		# Im Pokal zählt der Gesamtstand, bei Gleichstand das letzte Rennen.
		ids.sort_custom(func(a: int, b: int) -> bool:
			var x: int = Net.scores.get(a, 0)
			var y: int = Net.scores.get(b, 0)
			return x > y or (x == y and race.order.find(a) < race.order.find(b)))
	var title := "Ergebnis"
	var sub := race.track.spec.name as String
	if cup:
		title = "Pokal-Endstand" if last else "Zwischenstand"
		sub = "%s  ·  %s  ·  Rennen %d von %d" % [sub, SpeedClass.title(race.engine), Net.cup_index + 1, Net.cup_tracks.size()]
	if last and not race.teams:
		var closed := range(SpeedClass.ALL.size()).filter(func(i: int) -> bool: return not SpeedClass.is_open(i))
		Race.Records.add_medal(Net.cup_started, ids.find(race.kart.id) + 1, SpeedClass.ALL[race.engine].id)
		for i: int in closed:
			if SpeedClass.is_open(i):
				_unlocked += "%s ist jetzt frei!\n" % SpeedClass.title(i)
		if ids.find(race.kart.id) in [0, 1, 2]:
			title = ["Du gewinnst den Pokal!", "Silber im Pokal!", "Bronze im Pokal!"][ids.find(race.kart.id)]
		if _unlocked != "":
			title = _unlocked.get_slice("\n", 0) if _unlocked.count("\n") == 1 else "Spiegel und 200 ccm sind frei!"
	kit.header(title, "", UiKit.RED)
	if not race.lap_times.is_empty():
		var best := race.lap_times.min() as float
		sub += "\nBeste Runde %s%s" % [Race.Records.text(best), "  ·  Neue Bestzeit!" if race.new_record else ""]
	kit.label(Rect2(WINDOW.position.x - 80, 40, WINDOW.size.x + 80, 100), sub, 33, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, null, false, 9)

	var fresh := not kit.still
	var top := 172.0
	var wide := 930.0
	var gap := 9.0 if ids.size() < 10 else 7.0
	var high := minf(66.0, (788.0 - top) / maxf(ids.size(), 1.0) - gap)
	for i in ids.size():
		var racer := race.find_racer(ids[i])
		var mine: bool = ids[i] == race.kart.id
		var colors: Array[Color] = [UiKit.CREAM, Color("e8dcff")]
		if mine:
			colors = [Color("ffe66a"), UiKit.YELLOW]
		elif racer and racer.team >= 0:
			colors = [Race.TEAM_COLORS[racer.team].lightened(0.72), Race.TEAM_COLORS[racer.team].lightened(0.55)]
		var row := UiShape.make(Rect2(PAD, top + i * (high + gap), wide, high), colors[0], colors[1], high * 0.34)
		row.edge = 4
		row.shadow = Vector2(3, 5)
		kit.root.add_child(row)
		if fresh:
			# Der Letzte zuerst, der Sieger zum Schluss.
			kit.slide(row, Vector2(-1000, 0), (ids.size() - i) * 0.09 - i * 0.035)
		var medal := UiKit.SLATE
		if i < 3:
			medal = _medal_colors(i + 1)
		kit.badge(Vector2(high * 0.62, high / 2.0), high * 0.4, str(i + 1), medal, row)
		var character := _character(ids[i])
		if racer:
			kit.picture(Rect2(high * 1.2, -high * 0.12, high * 1.12, high * 1.12), "fahrer_%d" % character, false, row)
		kit.label(Rect2(high * 2.5, 0, 440, high), (racer.title if racer else "Ausgestiegen") + (" (du)" if mine else ""), roundi(high * 0.64), UiKit.INK, HORIZONTAL_ALIGNMENT_LEFT, row)
		var place := race.order.find(ids[i])
		var total: int = Net.scores.get(ids[i], 0)
		var points := kit.label(Rect2(wide - 190, 0, 168, high), "%d P" % (total if cup else Race.POINTS[place]), roundi(high * 0.6), UiKit.INK, HORIZONTAL_ALIGNMENT_RIGHT, row, true)
		if cup:
			kit.label(Rect2(wide - 300, 0, 110, high), "+%d" % Race.POINTS[place], roundi(high * 0.5), Color("1a8a3a"), HORIZONTAL_ALIGNMENT_RIGHT, row)
		if fresh:
			kit.count(points, "%d P", total - Race.POINTS[place] if cup else 0, total if cup else Race.POINTS[place], 0.5 + (ids.size() - i) * 0.09)

	# Rechts die ersten drei auf dem Treppchen.
	kit.panel(WINDOW)
	if race.teams:
		_team_result(ids, cup and not last)
	if fresh:
		var places := []
		for i in mini(3, ids.size()):
			var racer := race.find_racer(ids[i])
			if racer:
				places.append([_character(ids[i]), racer.color])
		stage.show_winners(places)
		_place_stage(Vector2(WINDOW.get_center().x, WINDOW.end.y - 50), 0.108)
	if last:
		var room := Rect2(170, 150, 110, 110) if race.teams else Rect2(125, 10, 200, 200)
		kit.picture(Rect2(WINDOW.position + room.position, room.size), "pokal_%d" % Net.cup)

	if Net.active:
		_button(Rect2(PAD, FOOT, 340, FOOT_HIGH), "Lobby", show_page.bind(Page.LOBBY), UiKit.BLUE, 46)
	else:
		_button(Rect2(PAD, FOOT, 340, FOOT_HIGH), "Hauptmenü", Net.quit_race, UiKit.BLUE, 46)
	var next := Rect2(PAD + 370, FOOT, SIZE.x - PAD * 2 - 370, FOOT_HIGH)
	if not Net.is_host():
		kit.label(next, "Gleich geht es weiter ..." if Net.has_next_race() else "Warte auf den Host ...", 46, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, null, false, 10)
	elif Net.has_next_race():
		_next_label = _button(next, _next_text(), Net.next_race, UiKit.GREEN, 50).get_child(0) as Label
	else:
		_button(next, "Neuer Pokal" if cup else "Nochmal fahren", Net.start_race, UiKit.GREEN, 56)
	_first = entries.size() - 1


func _medal_colors(place: int) -> Array[Color]:
	return [[Color("ffe06a"), Color("e8eef8"), Color("f0b07a")][place - 1], [Color("e89a10"), Color("94a2bc"), Color("a85a2a")][place - 1]]


## Punkte beider Teams über dem Treppchen.
func _team_result(ids: Array, still_racing: bool) -> void:
	var sum := [0, 0]
	for id: int in ids:
		var racer := race.find_racer(id)
		if racer:
			sum[racer.team] += Net.scores.get(id, 0)
	var colors := [UiKit.RED, UiKit.BLUE]
	for team in 2:
		var plate := UiShape.make(Rect2(WINDOW.position + Vector2(16 + team * 216, 16), Vector2(202, 76)), colors[team][0], colors[team][1], 18)
		plate.edge = 5
		plate.gloss = 0.8
		kit.root.add_child(plate)
		kit.label(Rect2(Vector2.ZERO, plate.size), "%s %d" % [Race.TEAM_NAMES[team], sum[team]], 42, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, plate, true, 10)
	var winner := "Gleichstand" if sum[0] == sum[1] else "%s %s!" % [Race.TEAM_NAMES[0 if sum[0] > sum[1] else 1], "führt" if still_racing else "gewinnt"]
	kit.label(Rect2(WINDOW.position + Vector2(10, 96), Vector2(WINDOW.size.x - 20, 56)), winner, 40, UiKit.YELLOW, HORIZONTAL_ALIGNMENT_CENTER, null, true, 12)


func _next_text() -> String:
	return "Weiter: %s  (%d)" % [TrackList.title(Net.cup_tracks[Net.cup_index + 1]), ceili(_auto_left)]


## Figur eines Fahrers, auch eines Computergegners.
func _character(id: int) -> int:
	if id in Net.players:
		return Net.character_of(id)
	var racer := race.find_racer(id)
	return racer.character if racer else 0


# --- Bausteine: zeichnen über UiKit und als bedienbar eintragen ---

func _back(to: Page) -> void:
	_button(Rect2(PAD, FOOT, 270, FOOT_HIGH), "Zurück", show_page.bind(to), UiKit.GREY, 44)


func _button(rect: Rect2, text: String, action: Callable, color: Array[Color], size := 42, icon := "") -> UiShape:
	return _add_entry(rect, text, action, kit.button(rect, text, color, size, icon))


func _card(rect: Rect2, title: String, info: String, picture: String, action: Callable, color: Array[Color]) -> void:
	_add_entry(rect, title, action, kit.card(rect, title, info, picture, color))


func _tile(rect: Rect2, picture: String, title: String, text: String, action: Callable, color: Array[Color], chosen := false, fill := false, size := 28) -> UiShape:
	return _add_entry(rect, text, action, kit.tile(rect, picture, title, color, chosen, fill, size))


## Zeile mit Pfeilen links und rechts. change bekommt -1 oder 1.
func _choice(rect: Rect2, title: String, value: String, change: Callable, color: Array[Color]) -> void:
	var act := func(step: int) -> void:
		change.call(step)
		GameSettings.save_file()
		Net.send_lobby()
		_step = step
		_rebuild()
		_step = 0
	var parts := kit.choice(rect, title, value, color)
	var first := entries.size()
	_add_entry(Rect2(parts[0].get_meta("platz"), parts[0].size), "<", act.bind(-1), parts[0])
	_add_entry(Rect2(parts[1].get_meta("platz"), parts[1].size), "%s:  %s" % [title, value], act.bind(1), parts[1])
	_add_entry(Rect2(parts[2].get_meta("platz"), parts[2].size), ">", act.bind(1), parts[2])
	# Nur der Wert dieser Zeile rutscht, der Rest bleibt ruhig.
	if _step != 0 and _selected >= first and _selected < first + 3:
		kit.swap(parts[1].get_node("Wert"), _step)


func _add_entry(rect: Rect2, text: String, action: Callable, box: UiShape) -> UiShape:
	var entry := Entry.new()
	entry.text = text
	entry.rect = rect
	entry.action = action
	entry.box = box
	entries.append(entry)
	return box


# --- Bedienung ---

func _type_key(key: String) -> void:
	Net.notice = ""
	if key == "<":
		address = address.left(-1)
	elif address.length() < (5 if Web.active() else 15) and not (key == "." and Web.active()):
		address += key
	_rebuild()


func _join_address() -> void:
	if Net.join(address):
		GameSettings.last_address = address
		GameSettings.save_file()


## Löst den Knopf an dieser Stelle aus.
func press(index: int) -> void:
	if index >= 0 and index < entries.size():
		Sounds.play(self, "click", -14.0)
		kit.press(entries[index].box)
		entries[index].action.call()


## Hebt den gewählten Knopf hervor.
func _mark() -> void:
	for i in entries.size():
		kit.focus(entries[i].box, i == _selected)
	kit.refresh()


func _move_selection(step: int) -> void:
	if not entries.is_empty():
		_selected = posmod(_selected + step, entries.size())
		_mark()


## Pfeiltasten: zum nächsten Knopf in dieser Richtung.
func _move(way: Vector2) -> void:
	if entries.is_empty():
		return
	var here := entries[_selected].rect.get_center()
	var best := -1
	var least := INF
	for i in entries.size():
		var off := entries[i].rect.get_center() - here
		var along := off.dot(way)
		if i != _selected and along > 8.0:
			var cost := along + absf(off.dot(way.orthogonal())) * 2.2
			if cost < least:
				least = cost
				best = i
	if best >= 0:
		_selected = best
		_mark()


func _process(delta: float) -> void:
	if race == null:
		return
	var kart := race.kart
	for hand in [kart.left_hand, kart.right_hand]:
		hand.visible = hand.get_has_tracking_data()
	# Im Browser gehört die Menü-Taste dem Browser, dort öffnet der linke Daumenstick das Menü.
	var toggle := kart.left_hand.is_button_pressed("menu_button") or (Web.in_vr() and Web.stick_pressed(kart.left_hand)) \
		or (is_open and (kart.left_hand.is_button_pressed("by_button") or kart.right_hand.is_button_pressed("by_button")))
	if toggle and not _toggle_down:
		_toggle()
	_toggle_down = toggle
	if not is_open:
		return
	if _auto_left > 0.0 and page == Page.RESULTS:
		_auto_left -= delta
		if _auto_left <= 0.0:
			Net.next_race()
			return
		if ceili(_auto_left) != _shown_second:
			_shown_second = ceili(_auto_left)
			if _next_label:
				_next_label.text = _next_text()
				kit.refresh()
	_point(kart.strong_hand())


func _toggle() -> void:
	if not race.started or race.over or page == Page.LOADING:
		return # Vor dem ersten Rennen und beim Ergebnis bleibt die Tafel stehen.
	if is_open:
		close()
	else:
		open()


func _point(hand: XRController3D) -> void:
	var aim := race.kart.hands.aim_node(hand)
	_laser.visible = aim.get_has_tracking_data()
	_spot.visible = _laser.visible
	if not _laser.visible:
		return
	var from := to_local(aim.global_position)
	var dir := global_basis.inverse() * -aim.global_basis.z
	var reach := -from.z / dir.z if dir.z < -0.01 else 1.5
	var hit := from + dir * reach
	var over := _entry_at(hit)
	if over >= 0 and over != _selected:
		_selected = over
		hand.trigger_haptic_pulse("haptic", 0.0, 0.2, 0.03, 0.0)
		_mark()

	_spot.position = hit + Vector3(0, 0, 0.004)
	var a := aim.global_position
	var b := to_global(hit)
	var turn := Basis(Quaternion(Vector3.UP, (b - a).normalized()))
	_laser.global_transform = Transform3D(turn.scaled_local(Vector3(1, a.distance_to(b), 1)), (a + b) / 2.0)

	var trigger := hand.get_float("trigger") > 0.6
	var clicked := trigger and not _trigger_down
	_trigger_down = trigger
	if clicked and over >= 0:
		press(over)


## Knopf an dieser Stelle der Tafel, sonst -1
func _entry_at(hit: Vector3) -> int:
	var pixel := Vector2(hit.x / PANEL.x + 0.5, 0.5 - hit.y / PANEL.y) * SIZE
	return entries.rfind_custom(func(entry: Entry) -> bool: return entry.rect.has_point(pixel))


## Maus und Finger am Bildschirm
func _unhandled_input(event: InputEvent) -> void:
	if not is_open or race == null or get_viewport().use_xr or not (event is InputEventMouseMotion or event is InputEventMouseButton):
		return
	var camera := get_viewport().get_camera_3d()
	var from := to_local(camera.project_ray_origin(event.position))
	var dir := global_basis.inverse() * camera.project_ray_normal(event.position)
	if dir.z > -0.01:
		return
	var over := _entry_at(from + dir * (-from.z / dir.z))
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if over >= 0 else Input.CURSOR_ARROW)
	if over < 0:
		return
	if over != _selected:
		_selected = over
		_mark()
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		press(over)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo or race == null:
		return
	if event.physical_keycode == KEY_ESCAPE:
		_toggle()
		return
	if not is_open:
		return
	var typed := char(event.unicode) if event.unicode > 0 else ""
	if page == Page.KEYPAD and typed != "" and typed in "0123456789.":
		_type_key(typed)
	elif page == Page.KEYPAD and event.physical_keycode == KEY_BACKSPACE:
		_type_key("<")
	elif event.physical_keycode in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]:
		_move({KEY_UP: Vector2.UP, KEY_DOWN: Vector2.DOWN, KEY_LEFT: Vector2.LEFT, KEY_RIGHT: Vector2.RIGHT}[event.physical_keycode])
	elif event.physical_keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		get_viewport().set_input_as_handled()
		press(_selected)
