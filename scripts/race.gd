class_name Race
extends Node3D
## Rennleitung: VR-Start, Countdown, Platzierung, Items, Treffer und Ziel.
## Im Mehrspieler entscheidet der Host, siehe net.gd.

const Records := preload("res://scripts/records.gd")
const BOXES := 5     ## Itemboxen nebeneinander
const COLORS: Array[Color] = [
	Color(0.95, 0.15, 0.2), Color(0.2, 0.55, 1.0), Color(0.25, 0.8, 0.35),
	Color(1.0, 0.6, 0.1), Color(0.75, 0.35, 1.0), Color(1.0, 0.45, 0.75),
	Color(0.1, 0.8, 0.8), Color(1.0, 0.85, 0.15), Color(0.55, 0.35, 0.22), Color(0.6, 0.9, 0.2), Color(0.3, 0.3, 0.42), Color(0.9, 0.9, 0.95)]

## Punkte nach Platz, für Teamwertung und Grand Prix.
const POINTS: Array[int] = [15, 12, 10, 9, 8, 7, 6, 5, 4, 3, 2, 1]
const TEAM_NAMES: Array[String] = ["Rot", "Blau"]
const TEAM_COLORS: Array[Color] = [Color(0.95, 0.13, 0.17), Color(0.13, 0.42, 1.0)]
## So lange dürfen die Letzten nach dem ersten Zieleinlauf eines Spielers noch fahren.
const LAST_CALL := 60.0

@onready var track: Track = $Track
@onready var kart: Kart = $Kart
@onready var menu: SettingsMenu = $Kart/Menu

var world: RideWorld
var hazards: Hazards
var racers: Array[Racer] = []
var boxes: Array[ItemBox] = []
var shots: Dictionary[String, ItemShot] = {}
var oils: Array[OilTrail] = []
## Wartet, bis alle Mitspieler geladen haben.
var waiting := false
var countdown := 3.99
var _beat := 4
var _place := 0
var race_time := 0.0
## Fortschritt des vordersten Menschen, danach richten sich die Computergegner.
var lead_distance := 0.0
## Wie weit die einzelnen Mitspieler sind, für die Gegner, die sich nicht am Vordersten ausrichten
var human_ways: Array[float] = []
var _finished := 0
var _message_left := 0.0
var _shot_count := 0
var _slow_time := 0.0
var _frame_sum := 0.0
var _frame_time := 0.0
var _frame_low := 999.0
## Vom Spiel selbst abgeschaltet, gilt nur für dieses Rennen.
var _mirror_off := false
var _thinned := false
## Auswahl, mit der das Feld aufgestellt wurde.
var built := ""
## Klasse dieses Rennens, siehe SpeedClass
var engine := SpeedClass.STANDARD
var laps := 3
var teams := false
## true, sobald man wirklich losfahren will. Davor steht die Szene nur als Hintergrund hinter dem Menü.
var started := false
var over := false
## Reihenfolge im Ziel (Fahrer-IDs), sobald das Rennen vorbei ist.
var order := PackedInt32Array()
var time_left := LAST_CALL
var _end_wait := 0.0
var _last_lap := false
## Zeiten der eigenen Runden, und ob es neue Bestzeiten waren
var lap_times: Array[float] = []
var new_record := false
var _known := false # Gab es für diese Strecke schon vor dem Rennen eine beste Runde?
var _lap_start := 0.0
var _lap_record := false
var _status_wait := 0.0


## Noch vor der Strecke, die sich danach richtet.
func _enter_tree() -> void:
	engine = Net.engine
	SpeedClass.running = engine


func _ready() -> void:
	_start_xr()
	$Scenery.build(track)
	world = $Scenery.world
	world.kart = kart
	_place_item_boxes()
	_line_up()
	hazards = Hazards.new()
	add_child(hazards)
	hazards.build(self, $Scenery)
	waiting = Net.in_race
	menu.setup(self)
	Net.headset_changed.connect(_on_headset)
	if Net.in_race or Net.autostart:
		begin()
	else:
		menu.open()
	Net.autostart = false
	Net.race_loaded(self)


## Ab hier zählt es: Countdown und Streckenmusik.
func begin() -> void:
	started = true
	kart.show_hud(true)
	Music.play(Music.song_of(track.spec.id))


## Fasst alles zusammen, was das Startfeld bestimmt.
static func signature() -> String:
	return str([Net.track_index, Net.bot_count(), Net.level, Net.engine, Net.laps, Net.teams, Net.players])


## Bots vorn, Spieler dahinter.
func _line_up() -> void:
	if not Net.in_race:
		Net.fix_grid()
	var bots := Net.grid_bots.size()
	built = signature()
	laps = Net.laps
	teams = Net.teams
	for slot in bots + Net.grid.size():
		var start := -6.0 - slot * 3.2
		var side := track.road * (-0.45 if slot % 2 == 0 else 0.45)
		var player := slot - bots
		var number := player if player >= 0 else Net.grid.size() + slot
		var racer: Racer
		if player >= 0 and Net.grid[player] == Net.my_id():
			racer = kart
		elif player < 0 and Net.is_host():
			racer = Rival.new()
		else:
			racer = RemoteRacer.new()
		racer.id = Net.grid[player] if player >= 0 else -1 - slot
		racer.team = Net.team_of_player(racer.id) if player >= 0 else Net.grid_bots[slot]
		racer.vehicle = Net.vehicle_of(racer.id) if player >= 0 else int(number % 3 == 1)
		racer.title = "Spieler %d" % (player + 1) if player >= 0 else ""
		var color := _color(number, racer.team)
		racer.color = color
		racer.character = Net.character_of(racer.id) if player >= 0 else _bot_character(slot)
		if player < 0:
			racer.title = Characters.title(racer.character)
		if racer == kart:
			kart.number = KartModel.body_number(GameSettings.body)
		if racer != kart:
			add_child(racer)
		racer.setup(self, start, side)
		if racer is Rival:
			racer.setup_rival(slot, bots, color, number)
		elif racer is RemoteRacer:
			racer.setup_model(color, KartModel.body_number(Net.body_of(racer.id)) if player >= 0 else number, player >= 0)
		racers.append(racer)
	# Wer während des Ladens gegangen ist, fährt nicht mit. Das Feld bleibt so bei allen gleich.
	for id in Net.grid:
		if id not in Net.players:
			remove_racer(id)


## Computergegner bekommen Figuren, die noch keiner fährt, auf jedem Gerät dieselben.
func _bot_character(slot: int) -> int:
	var taken := Net.grid.map(Net.character_of)
	var free := range(Characters.ALL.size()).filter(func(i: int) -> bool: return i not in taken)
	# Im Pokal bleiben es über alle Rennen dieselben, sonst passen die Punkte nicht zu den Namen.
	var start: int = Net.cup_tracks[0] if Net.cup_running() else Net.track_index
	return free[(slot * 17 + start * 3) % free.size()]


## Im Team fahren alle in ihrer Teamfarbe, leicht abgestuft.
static func _color(number: int, team: int) -> Color:
	if team < 0:
		return COLORS[number % COLORS.size()]
	var shade := (number / 2 % 3 - 1) * 0.16
	return TEAM_COLORS[team].lightened(shade) if shade >= 0.0 else TEAM_COLORS[team].darkened(-shade)


func same_team(a: Racer, b: Racer) -> bool:
	return a.team >= 0 and a.team == b.team


## Nur im Browser: „In VR spielen“ geklickt oder die Sitzung beendet.
func _on_headset(on: bool) -> void:
	get_viewport().use_xr = on
	kart.use_camera()
	if on:
		return
	_on_look_away()
	# Nach der Sitzung hat das Bild keine Größe mehr und bliebe schwarz, bis man das Fenster zieht.
	var view := get_viewport().get_viewport_rid()
	var size := get_window().size
	RenderingServer.viewport_set_size(view, size.x, size.y + 1)
	await get_tree().process_frame
	RenderingServer.viewport_set_size(view, size.x, size.y)


func _start_xr() -> void:
	var xr := XRServer.find_interface("OpenXR")
	if Web.in_vr():
		get_viewport().use_xr = true
	elif xr and xr.is_initialized():
		# Die Brille gibt den Takt vor, V-Sync würde bremsen.
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		get_viewport().use_xr = true
		# Ohne diese Zeile bleibt die Schärfeabstufung zum Rand (Foveation) wirkungslos.
		get_viewport().vrs_mode = Viewport.VRS_XR
		if not xr.session_begun.is_connected(_set_refresh_rate):
			xr.session_begun.connect(_set_refresh_rate)
			xr.session_focussed.connect(_set_refresh_rate)
			xr.session_visible.connect(_on_look_away)
		_set_refresh_rate()
	else:
		print("Keine VR-Brille gefunden: Desktop-Testmodus.")
		kart.get_node("DesktopCamera").make_current()


## Quest-Menü offen oder Brille abgesetzt: Allein hält das Rennen an, sonst führe das Kart ohne Fahrer weiter.
func _on_look_away() -> void:
	if started and not over and not Net.in_race and not menu.is_open and kart.finish_place == 0:
		menu.open()


## Höchste Bildrate der Brille bis zur Wunschrate, dazu der dauerhaft erlaubte hohe Takt.
func _set_refresh_rate() -> void:
	# Ohne Typangabe: Die Klasse OpenXRInterface fehlt im Browser, das Skript ließe sich dort sonst nicht laden.
	var xr: Variant = XRServer.find_interface("OpenXR")
	xr.set_cpu_level(ClassDB.class_get_integer_constant("OpenXRInterface", "PERF_SETTINGS_LEVEL_SUSTAINED_LOW"))
	xr.set_gpu_level(ClassDB.class_get_integer_constant("OpenXRInterface", "PERF_SETTINGS_LEVEL_SUSTAINED_HIGH"))
	var rates: Array = xr.get_available_display_refresh_rates()
	var best := 0.0
	for rate: float in rates:
		if rate <= GameSettings.refresh_rate + 0.5:
			best = maxf(best, rate)
	if best > 0.0:
		xr.set_display_refresh_rate(best)
	print("Bildrate: möglich ", rates, ", gewählt ", best, ", aktuell ", xr.get_display_refresh_rate())


func _refresh_rate() -> float:
	var xr: Variant = XRServer.find_interface("WebXR" if Web.in_vr() else "OpenXR")
	return xr.get_display_refresh_rate() if xr else 0.0


## Kommt die Brille nicht hinterher, geht zuerst der Rückspiegel aus. Reicht das nicht,
## sind gleichmäßige 72 Bilder angenehmer als ruckelnde 90.
func _watch_frame_rate(delta: float) -> void:
	if not get_viewport().use_xr or race_time < 3.0 or over:
		return
	var rate := maxf(_refresh_rate(), 72.0)
	var frames := Engine.get_frames_per_second()
	_frame_sum += frames * delta
	_frame_time += delta
	_frame_low = minf(_frame_low, frames)
	_slow_time = maxf(0.0, _slow_time + (delta if frames < rate - 6.0 else -delta))
	if _slow_time < 4.0:
		return
	_slow_time = 0.0
	if not _thinned:
		print("Bildrate zu niedrig, weniger Deko: ", frames)
		_thinned = true
		$Scenery.thin_out()
	elif kart.rear.active:
		print("Bildrate zu niedrig, Rückspiegel aus: ", frames)
		_mirror_off = true
		kart.show_hud(true)
	elif rate > 73.0 and not Web.in_vr():
		print("Bildrate zu niedrig, wechsle auf 72: ", frames)
		GameSettings.refresh_rate = 72.0
		_set_refresh_rate()


## Merkt sich je Rennen, wie flüssig es lief. So lässt sich nach einem Playtest nachsehen, welche Strecke zu schwer ist.
func _note_frame_rate() -> void:
	if _frame_time < 5.0:
		return
	# Der eigene Ordner der App im gemeinsamen Speicher ist per Kabel lesbar, user:// auf der Brille nicht.
	var folder := OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS, false) if OS.has_feature("android") else "user://"
	DirAccess.make_dir_recursive_absolute(folder)
	var path := folder.path_join("bildrate.txt")
	var file := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	if file == null:
		return
	file.seek_end()
	var line := "%s  %s  Fahrer %d  Takt %d  Schnitt %.1f  Tiefstwert %d  Spiegel %s" % [Time.get_datetime_string_from_system(), track.spec.name, racers.size(),
		_refresh_rate(), _frame_sum / _frame_time, _frame_low, "aus" if _mirror_off or not GameSettings.mirror else "an"]
	file.store_line(line)
	print("Bildrate: ", line)


func _process(delta: float) -> void:
	_watch_frame_rate(delta)
	if not started:
		return
	lead_distance = -INF
	human_ways.clear()
	for racer in racers:
		if racer.id > 0 and (racer.finish_place == 0 or lead_distance == -INF):
			lead_distance = maxf(lead_distance, racer.distance)
			human_ways.append(racer.distance)
	_message_left -= delta
	if waiting:
		say("Warte auf Mitspieler ...", 0.5)
	elif countdown > 0.0:
		countdown -= delta
		# Losfahren darf man schon beim „LOS!“, ab da läuft auch die Uhr.
		race_time = maxf(0.0, 1.0 - countdown)
		if int(countdown) < _beat:
			_beat = int(countdown)
			say((str(int(countdown)) + ("\nJetzt Gas!" if int(countdown) == 1 else "")) if countdown >= 1.0 else "LOS!", 1.0)
			Sounds.play(self, "beep" if countdown >= 1.0 else "go")
	else:
		race_time += delta
	_push_apart(delta)
	_check_contacts()
	if Net.is_host() and not over:
		for racer in racers:
			if racer.finish_place == 0 and racer.known_distance() >= laps * track.length:
				_finished += 1
				Net.finish(racer.id, _finished)
	_check_end(delta)
	_time_laps()
	if not _last_lap and laps > 1 and kart.lap() == laps and kart.finish_place == 0:
		_last_lap = true
		say("LETZTE RUNDE!\n%s" % _lap_note(), 2.4)
		Sounds.play(self, "finish", -10.0)
		Music.hurry(true)
	if _message_left <= 0.0:
		kart.hud.clear()
	_status_wait -= delta
	if _status_wait <= 0.0:
		_status_wait = 0.1
		_show_status()


## Stoppt die eigenen Runden und merkt sich die Bestzeiten.
func _time_laps() -> void:
	if countdown > 0.0 or over or lap_times.size() >= laps or kart.lap() <= lap_times.size() + 1:
		return
	var kind: String = SpeedClass.ALL[engine].id
	if lap_times.is_empty():
		_known = Records.best(track.spec.id, "runde", kind) > 0.0
	var seconds := race_time - _lap_start
	_lap_start = race_time
	lap_times.append(seconds)
	_lap_record = Records.add(track.spec.id, "runde", seconds, kind) and _known
	new_record = new_record or _lap_record
	if lap_times.size() == laps:
		new_record = Records.add(track.spec.id, "rennen%d" % laps, race_time, kind) or new_record
	elif lap_times.size() + 1 < laps:
		say("%s\n%s" % ["REKORD!" if _lap_record else "Runde %d" % kart.lap(), _lap_note()], 2.0)


## Zeit der letzten Runde
func _lap_note() -> String:
	return "" if lap_times.is_empty() else Records.text(lap_times[-1]) + ("  Bestzeit!" if _lap_record else "")


func _show_status() -> void:
	var extra: Array[String] = []
	if teams:
		var points := team_points()
		extra.append("Rot %d : %d Blau" % [points[0], points[1]])
	if Net.cup_running():
		extra.append("Rennen %d von %d" % [Net.cup_index + 1, Net.cup_tracks.size()])
	var place := place_of(kart)
	if place != _place:
		kart.on_place(place < _place)
		_place = place
	kart.hud.update(place, racers.size(), mini(kart.lap(), laps), laps, race_time, "   ".join(extra))


## Punkte beider Teams nach der aktuellen Reihenfolge.
func team_points() -> Array[int]:
	var sum: Array[int] = [0, 0]
	for racer in racers:
		if racer.team >= 0:
			sum[racer.team] += POINTS[mini(place_of(racer) - 1, POINTS.size() - 1)]
	return sum


## Vorbei ist es, wenn alle Menschen im Ziel sind oder die Zeit für die Letzten um ist.
func _check_end(delta: float) -> void:
	if over:
		return
	var humans := racers.filter(func(r: Racer) -> bool: return r.id > 0)
	if not humans.any(func(r: Racer) -> bool: return r.finish_place > 0):
		return
	time_left -= delta
	if humans.all(func(r: Racer) -> bool: return r.finish_place > 0):
		_end_wait += delta
	elif kart.finish_place > 0:
		say("ZIEL!  Platz %d\nWarte auf die anderen ... %d" % [kart.finish_place, maxi(0, ceili(time_left))], 0.5)
	elif time_left < 30.0 and _message_left <= 0.0:
		say("Noch %d Sekunden" % maxi(0, ceili(time_left)), 0.3)
	if Net.is_host() and (_end_wait > 3.0 or time_left <= 0.0):
		var list := racers.duplicate()
		list.sort_custom(func(a: Racer, b: Racer) -> bool:
			if a.finish_place > 0 and b.finish_place > 0:
				return a.finish_place < b.finish_place
			return a.finish_place > 0 or (b.finish_place == 0 and a.distance > b.distance))
		Net.end_race(PackedInt32Array(list.map(func(r: Racer) -> int: return r.id)))


func finish_race(p_order: PackedInt32Array) -> void:
	over = true
	order = p_order
	_note_frame_rate()
	for i in order.size():
		var racer := find_racer(order[i])
		if racer:
			racer.finish_place = i + 1
	kart.hud.clear()
	menu.open_results()


func can_drive(racer: Racer) -> bool:
	return not waiting and countdown < 1.0 and racer.finish_place == 0


func say(text: String, seconds := 1.5) -> void:
	kart.hud.say(text)
	_message_left = seconds


func find_racer(id: int) -> Racer:
	for racer in racers:
		if racer.id == id:
			return racer
	return null


func remove_racer(id: int) -> void:
	var racer := find_racer(id)
	if racer and racer != kart:
		racers.erase(racer)
		if racer.finish_place > 0: # Wer nach ihm ankam, rückt auf.
			_finished = maxi(_finished - 1, 0)
			for other in racers:
				if other.finish_place > racer.finish_place:
					other.finish_place -= 1
		racer.queue_free()


func place_of(racer: Racer) -> int:
	if racer.finish_place > 0:
		return racer.finish_place
	var place := 1
	for other in racers:
		if other != racer and (other.finish_place > 0 or other.distance > racer.distance):
			place += 1
	return place


## Nächster Fahrer vor oder hinter from, null wenn keiner da ist.
func next_racer(from: Racer, behind: bool, only_foes := false) -> Racer:
	var best: Racer
	var best_gap := INF
	for other in racers:
		if only_foes and same_team(from, other):
			continue
		var gap := (other.distance - from.distance) * (-1.0 if behind else 1.0)
		if other != from and gap > 0.0 and gap < best_gap:
			best_gap = gap
			best = other
	return best


## Der nächste Gegner im Umkreis, egal in welcher Richtung.
func nearest_foe(from: Racer, reach: float) -> Racer:
	var best: Racer
	for other in racers:
		var gap := other.global_position.distance_to(from.global_position)
		if other != from and gap < reach and not same_team(from, other):
			reach = gap
			best = other
	return best


## Nur der Host verteilt Items.
func give_item(racer: Racer) -> void:
	var type := Items.roll(place_of(racer), racers.size())
	if racer.id > 0:
		Net.give_item(racer.id, type)
	else:
		racer.give(type)


## Der Führende unter denen, die noch fahren. null, wenn alle im Ziel sind.
func first_racer() -> Racer:
	var best: Racer
	for racer in racers:
		if racer.finish_place == 0 and (best == null or racer.distance > best.distance):
			best = racer
	return best


## Wer eine Rakete oder einen Regenbogenfahrer berührt, bleibt kurz stehen. Entscheidet der Host.
func _check_contacts() -> void:
	if not Net.is_host():
		return
	for racer in racers:
		if not racer.untouchable():
			continue
		for other in racers:
			if other != racer and not same_team(racer, other) and not other.untouchable() and other.spin_left <= 0.0 and other.safe_left <= 0.0 \
					and other.global_position.distance_to(racer.global_position) < 2.1:
				Net.hit(other.id, racer.id, Items.ROCKET if racer.rocket_left > 0.0 else Items.RAINBOW)


# --- Wolke, Öl, Magnet ---

func release_item(racer: Racer, type: int) -> void:
	Net.release_item(racer.id, type)


func show_release(id: int, type: int) -> void:
	var racer := find_racer(id)
	if racer == null:
		return
	var close := racer.global_position.distance_to(kart.global_position) < 40.0
	if type == Items.CLOUD:
		var cloud := StormCloud.new()
		add_child(cloud)
		cloud.start(self, racer)
		if close:
			Sounds.play(self, "storm", -10.0)
	elif type == Items.OIL:
		var oil := OilTrail.new()
		oils.append(oil)
		oil.tree_exited.connect(func() -> void: oils.erase(oil))
		add_child(oil)
		oil.start(self, racer)
		if close:
			Sounds.play(self, "splash", -14.0)


## Fährt gerade durch fremdes Öl?
func is_oily(racer: Racer) -> bool:
	return oils.any(func(oil: OilTrail) -> bool: return oil.catches(racer))


## Was vor dem Fahrer auf der Straße liegt: Meter rechts der Mitte und nötiger Abstand.
func dangers_on_road(racer: Racer, reach: float) -> Array[Vector2]:
	var found: Array[Vector2] = []
	for oil in oils:
		found.append_array(oil.spots_ahead(racer, reach))
	for shot: ItemShot in shots.values():
		if shot.type == Items.DYNAMITE and shot.landed and fposmod(shot.offset - racer.distance, track.length) < reach:
			found.append(Vector2(shot.lateral, 5.0))
	return found


## Wem der Magnet etwas wegnehmen könnte
func _with_items(thief: Racer) -> Array[Racer]:
	return racers.filter(func(r: Racer) -> bool: return r != thief and r.item != Items.NONE and r.finish_place == 0 and not same_team(thief, r))


## false, wenn gerade niemand ein Item trägt. Dann bleibt der Magnet.
func steal_item(thief: Racer) -> bool:
	if _with_items(thief).is_empty():
		if thief == kart:
			say("Niemand hat\nein Item", 1.2)
		return false
	# Erst im nächsten Schritt, dann ist der Magnet schon weg und sein Platz frei.
	Net.ask_theft.call_deferred(thief.id)
	return true


func pick_victim(thief_id: int) -> Racer:
	var thief := find_racer(thief_id)
	var holders := _with_items(thief) if thief else []
	return holders.pick_random() if not holders.is_empty() else null


func lose_item(racer: Racer) -> void:
	if racer == kart:
		kart.hands.lose()
	else:
		racer.drop_item()


func show_theft(victim_id: int, thief_id: int, type: int, uses: int) -> void:
	var victim := find_racer(victim_id)
	var thief := find_racer(thief_id)
	if victim == null or thief == null:
		return
	if type == Items.NONE:
		if thief == kart:
			say("Nichts erwischt", 1.2)
		return
	var beam := PullBeam.new()
	add_child(beam)
	beam.start(thief, victim, type)
	if thief == kart:
		kart.hands.receive(type, uses)
		say("GEKLAUT!\n%s von %s" % [Items.title(type), victim.title], 1.5)
		Sounds.play(self, "pull", -10.0)
	else:
		thief.give(type, uses)
		if victim == kart:
			say("BEKLAUT!\n%s ist weg" % Items.title(type), 1.5)
			Sounds.play(self, "pull", -10.0)
			kart.rumble(0.5, 0.3)


func throw_item(racer: Racer, type: int, from: Vector3, velocity: Vector3) -> void:
	_shot_count += 1
	Net.throw_item(racer.id, type, from, velocity, "%d:%d" % [racer.id, _shot_count])


func spawn_shot(id: int, type: int, from: Vector3, velocity: Vector3, shot_id: String) -> void:
	var racer := find_racer(id)
	if racer == null or shots.has(shot_id):
		return
	var shot := ItemShot.new()
	shot.shot_id = shot_id
	shots[shot_id] = shot
	shot.tree_exited.connect(func() -> void: shots.erase(shot_id))
	add_child(shot)
	shot.launch(self, racer, type, from, velocity)
	if racer.global_position.distance_to(kart.global_position) < 40.0:
		Sounds.play(self, "throw", -8.0 if racer == kart else -18.0)


func remove_shot(shot_id: String, where: Vector3, explode: bool) -> void:
	if explode:
		if where.distance_to(kart.global_position) < 60.0:
			Sounds.play(self, "boom", -4.0 - where.distance_to(kart.global_position) * 0.3)
	if shots.has(shot_id):
		shots[shot_id].pop(where)


func apply_hit(victim_id: int, thrower_id: int, type: int) -> void:
	var victim := find_racer(victim_id)
	if victim == null:
		return
	if type == Items.CLOUD:
		StormCloud.strike(self, victim)
	if victim.shield_left > 0.0 and victim == kart and not kart.untouchable():
		say("Abgewehrt!", 1.0)
		Sounds.play(self, "item")
	var thrower := find_racer(thrower_id)
	if not victim.take_hit(type, thrower):
		return
	if victim == kart:
		say("GETROFFEN!\n%s" % Items.title(type), 1.3)
		Sounds.play(self, {Items.FROST: "ice", Items.WHIRL: "whirl", Items.GLOVE: "punch", Items.CLOUD: "thunder"}.get(type, "hit"))
	elif thrower_id == kart.id:
		say("Treffer!\n%s" % victim.title)
		Sounds.play(self, "ready")


func apply_finish(id: int, place: int) -> void:
	var racer := find_racer(id)
	if racer == null:
		return
	racer.finish_place = place
	if racer == kart:
		say("ZIEL!\nPlatz %d von %d" % [place, racers.size()], 9999.0)
		Music.hurry(false)
		Sounds.play(self, "finish")
		var show: Node3D = preload("res://scripts/fireworks.gd").new()
		show.race = self
		show.shots = 11 if place <= 3 else 4
		add_child(show)


func on_boost_pad(racer: Racer) -> bool:
	if racer.mode != Ride.CAR:
		return false
	for pad: Vector2 in track.spec.pads:
		var along := fposmod(racer.distance, track.length) - pad.x * track.length
		if absf(along) < 2.2 and absf(racer.lateral - pad.y) < 1.9:
			return true
	return false


## Karts schieben sich seitlich auseinander, statt ineinander zu stecken.
## Fremde Karts bewegt nur ihr eigenes Gerät.
func _push_apart(delta: float) -> void:
	for racer in racers:
		if racer is RemoteRacer:
			continue
		for other in racers:
			if other == racer or racer.global_position.distance_to(other.global_position) > 1.7:
				continue
			var side := 1.0 if racer.lateral > other.lateral or (racer.lateral == other.lateral and racer.id > other.id) else -1.0
			var push := side * 4.0 * delta
			var limit := maxf(track.road, absf(racer.lateral)) if racer.mode == Ride.CAR else track.wall_at(racer.distance) - 0.8
			racer.lateral = clampf(racer.lateral + push, -limit, limit)
			if racer == kart:
				kart.global_position += track.frame_at(kart.distance).basis.x * push
				kart.rumble(0.3, 0.05)


func _place_item_boxes() -> void:
	var mesh := ItemBox.shared_mesh(track.spec.get("box", "standard"))
	for row: float in track.spec.rows:
		for i in BOXES:
			var item_box := ItemBox.new()
			item_box.index = boxes.size()
			boxes.append(item_box)
			add_child(item_box)
			item_box.setup(self, mesh)
			var spot := box_spot(row, i)
			item_box.global_transform = track.frame_at(row * track.length).translated_local(Vector3(spot.x, spot.y, 0))


## Lage einer Box: Meter rechts der Mitte und Höhe. In der Luft und unter Wasser hängen sie im Bogen verteilt.
func box_spot(row: float, i: int) -> Vector2:
	var at := row * track.length
	var side := (float(i) / (BOXES - 1) - 0.5) * 2.0
	if track.ride_at(at) == null:
		return Vector2(side * (minf(track.road, track.wall_at(at)) - 1.4), 0.0)
	var room := track.room_at(at)
	var way := cos(side * PI)
	return Vector2(side * (track.wall_at(at) - 2.4), way * 0.75 * (room.y if way > 0.0 else room.x))


## Nächste freie Box einer Reihe, sonst otherwise.
func nearest_box(row: float, otherwise: Vector2) -> Vector2:
	var best := otherwise
	var best_gap := INF
	var first: int = track.spec.rows.find(row) * BOXES
	for i in BOXES:
		var spot := box_spot(row, i)
		var gap := spot.distance_to(otherwise)
		if boxes[first + i].visible and gap < best_gap:
			best_gap = gap
			best = spot
	return best
