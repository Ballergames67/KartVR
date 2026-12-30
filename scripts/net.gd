extends Node
## Mehrspieler über Godots eingebautes Netzwerk (ENet, UDP), im Browser über WebRTC (siehe WebPeer).
## Der Host entscheidet über Itemboxen, Treffer, Bots und Platzierung.
## Jeder Spieler steuert sein eigenes Kart selbst, damit sich VR ohne Verzögerung anfühlt.
## Im Einzelspieler laufen dieselben Aufrufe, nur ohne Mitspieler.

signal changed
## Nur im Browser: VR-Sitzung begonnen (true) oder beendet
signal headset_changed(on: bool)

const PORT := 24565
const FIND_PORT := 24566
const MAX_PLAYERS := 12
## Erhöhen, wenn sich Nachrichten ändern: verschiedene Stände passen dann nicht zusammen.
const VERSION := 9
const SEND_RATE := 24.0

var active := false
var connecting := false
var in_race := false
var laps := 3
## Geladene Strecke und die Wahl fürs nächste Rennen (-1 = Zufall).
var track_index := 0
var choice := 0
## Computergegner: gewünschte Zahl und Stufe (0 leicht, 1 mittel, 2 schwer).
var bots := 7
var level := 1
## Klasse fürs nächste Rennen, siehe SpeedClass.ALL
var engine := SpeedClass.STANDARD
## Klasse, mit der der laufende Pokal begonnen hat
var cup_engine := SpeedClass.STANDARD
## Teamrennen Rot (0) gegen Blau (1), team_size ist die gewünschte Größe je Team.
var teams := false
var team_size := 6
## Gewählter Pokal (-1 = einzelnes Rennen), seine Strecken und die laufende Nummer.
var cup := -1
var cup_tracks: Array[int] = []
var cup_index := 0
var cup_started := -1 # welcher Pokal gerade läuft, der Zufalls-Pokal mischt bei jeder Abfrage neu
## Punkte im laufenden Pokal, Fahrer-ID -> Punkte
var scores: Dictionary[int, int] = {}
var team_of: Dictionary[int, int] = {}
var vehicles: Dictionary[int, int] = {}
## Aussehen je Spieler: Fahrzeug 0 bis 8 und Figur
var bodies: Dictionary[int, int] = {}
var characters: Dictionary[int, int] = {}
## Einzelrennen sofort starten statt erst das Menü zu zeigen.
var autostart := false
var notice := ""
## Peer-IDs in Reihenfolge des Beitritts, der Host (1) zuerst.
var players: Array[int] = [1]
## Gefundene Lobbys: Adresse im WLAN oder im Browser der Code -> [Spielerzahl, zuletzt gesehen]
var lobbies: Dictionary[String, Array] = {}
var race: Race
var race_number := 0

## Startfeld des Rennens, wie es beim Start feststand: Spieler, und je Computergegner sein Team
var grid: Array[int] = [1]
var grid_bots: Array[int] = []
var _loading := false
var _ready_peers: Array[int] = []
var _ready_wait := 0.0
var _connect_wait := 0.0
var _send_wait := 0.0
var _find_wait := 0.0
var _finder: PacketPeerUDP
var _announcer: PacketPeerUDP
var voice: Voice
var _told_info := ""
## Wird gerade nach Lobbys gesucht?
var searching := false


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	GameSettings.load_file()
	track_index = maxi(choice, 0)
	if Web.active():
		if not Web.has_track(track_index):
			track_index = 0 # Die erste Strecke liegt im Grundpaket, die gewählte lädt mit dem Start.
		voice = Voice.new()
		add_child(voice)
		Web.setup_vr(self)
	multiplayer.connected_to_server.connect(func() -> void: _hello.rpc_id(1, VERSION, GameSettings.body, GameSettings.character))
	multiplayer.connection_failed.connect(func() -> void: leave(_why("Verbindung fehlgeschlagen")))
	multiplayer.server_disconnected.connect(func() -> void: leave(_why("Verbindung zum Host verloren")))
	multiplayer.peer_disconnected.connect(_on_peer_left)
	# Beim Laden oder bei kurz abgesetzter Brille antwortet ein Gerät einige Sekunden nicht. Das ist noch kein Abbruch.
	multiplayer.peer_connected.connect(func(id: int) -> void:
		if not Web.active() and (multiplayer.is_server() or id == 1):
			(multiplayer.multiplayer_peer as ENetMultiplayerPeer).get_peer(id).set_timeout(0, 20000, 30000))


func is_host() -> bool:
	return not active or multiplayer.is_server()


func my_id() -> int:
	return multiplayer.get_unique_id() if active else 1


func player_name(id: int) -> String:
	return "Spieler %d" % (players.find(id) + 1)


## Mitspieler gehen vor, der Rest wird mit Computergegnern aufgefüllt. In Teams sind beide Seiten gleich groß.
func bot_count() -> int:
	if teams:
		return maxi(0, side_size() * 2 - players.size())
	return mini(bots, MAX_PLAYERS - players.size())


## Tatsächliche Teamgröße: mindestens so groß wie das vollere Team.
func side_size() -> int:
	return clampi(maxi(team_size, maxi(count_team(0), count_team(1))), 1, 6)


func count_team(team: int) -> int:
	return players.filter(func(id: int) -> bool: return team_of.get(id, 0) == team).size()


func team_of_player(id: int) -> int:
	return team_of.get(id, 0) if teams else -1


## Computergegner füllen abwechselnd das kleinere Team auf, auf jedem Gerät gleich.
func bot_team(slot: int) -> int:
	if not teams:
		return -1
	var sizes := [count_team(0), count_team(1)]
	var team := 0
	for i in slot + 1:
		team = i % 2 if sizes[0] == sizes[1] else (0 if sizes[0] < sizes[1] else 1)
		sizes[team] += 1
	return team


func vehicle_of(id: int) -> int:
	return GameSettings.vehicle if id == my_id() else vehicles.get(id, 0)


func body_of(id: int) -> int:
	return GameSettings.body if id == my_id() else bodies.get(id, 0)


func character_of(id: int) -> int:
	return GameSettings.character if id == my_id() else characters.get(id, 0)


## Eigenes Aussehen und Team ändern. Der Host verteilt es an alle.
func set_profile(body: int, character: int, team: int) -> void:
	GameSettings.body = body
	GameSettings.character = character
	GameSettings.vehicle = int(KartModel.is_bike(body))
	GameSettings.save_file()
	if active and not multiplayer.is_server():
		_profile.rpc_id(1, body, character, team)
		return
	_apply_profile(my_id(), body, character, team)


@rpc("any_peer", "reliable")
func _profile(body: int, character: int, team: int) -> void:
	if multiplayer.is_server():
		_apply_profile(multiplayer.get_remote_sender_id(), body, character, team)


func _apply_profile(id: int, body: int, character: int, team: int) -> void:
	if id not in players:
		return
	_store_look(id, body, character)
	team = clampi(team, 0, 1)
	if team_of.get(id, 0) != team and count_team(team) < 6:
		team_of[id] = team
	send_lobby()
	changed.emit()


func _store_look(id: int, body: int, character: int) -> void:
	bodies[id] = clampi(body, 0, KartModel.body_count() - 1)
	characters[id] = clampi(character, 0, Characters.ALL.size() - 1)
	vehicles[id] = int(KartModel.is_bike(bodies[id]))


# --- Lobby ---

func host() -> bool:
	search(false)
	if Web.active():
		_open_lobby(WebPeer.create_host(VERSION))
		return true
	# Ein paar Plätze mehr, damit Überzählige eine Absage bekommen statt Schweigen.
	var peer := ENetMultiplayerPeer.new()
	if peer.create_server(PORT, MAX_PLAYERS + 3) != OK:
		notice = "Lobby geht nicht auf: Port %d ist belegt" % PORT
		changed.emit()
		return false
	_open_lobby(peer)
	_announcer = PacketPeerUDP.new()
	_announcer.set_broadcast_enabled(true)
	return true


func _open_lobby(peer: MultiplayerPeer) -> void:
	multiplayer.multiplayer_peer = peer
	active = true
	in_race = false
	players = [1]
	team_of = {1: 0}
	_store_look(1, GameSettings.body, GameSettings.character)
	scores.clear()
	notice = ""
	changed.emit()


func join(address: String) -> bool:
	search(false)
	if Web.active():
		if address.length() != 5 or not address.is_valid_int():
			notice = "Der Code hat fünf Ziffern"
			changed.emit()
			return false
		return _knock(WebPeer.create_guest(address, VERSION))
	var peer := ENetMultiplayerPeer.new()
	if not address.is_valid_ip_address() or peer.create_client(address, PORT) != OK:
		notice = "Ungültige Adresse"
		changed.emit()
		return false
	return _knock(peer)


func _knock(peer: MultiplayerPeer) -> bool:
	multiplayer.multiplayer_peer = peer
	connecting = true
	_connect_wait = 8.0 if not Web.active() else 15.0
	notice = "Verbinde ..."
	changed.emit()
	return true


func leave(reason := "") -> void:
	var was_racing := in_race
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	_announcer = null
	active = false
	connecting = false
	in_race = false
	players = [1]
	team_of = {1: 0}
	scores.clear()
	cup_tracks.clear()
	engine = SpeedClass.allowed(engine)
	notice = reason
	if was_racing:
		_reload()
	changed.emit()


func search(on: bool) -> void:
	lobbies.clear()
	searching = on
	if Web.active():
		Web.js("KartNetz").watch(on, VERSION)
		return
	if _finder:
		_finder.close()
	_finder = null
	if on:
		_finder = PacketPeerUDP.new()
		if _finder.bind(FIND_PORT) != OK:
			_finder = null
			searching = false


## Grund für einen Abbruch, den im Browser der Server nennt
func _why(otherwise: String) -> String:
	var peer := multiplayer.multiplayer_peer as WebPeer
	return peer.why if peer and peer.why != "" else otherwise


## Code der eigenen Lobby im Browser
func lobby_code() -> String:
	var peer := multiplayer.multiplayer_peer as WebPeer
	return peer.code if peer else ""


## Nur im Browser: Nachrichten des Servers abholen.
func hear_server() -> void:
	var text: Variant = Web.js("KartNetz").takeEvents()
	if text == null or text == "":
		return
	for event: Dictionary in JSON.parse_string(text):
		if event.t == "lobbies":
			lobbies.clear()
			for lobby: Dictionary in event.list:
				if lobby.open:
					lobbies[lobby.code] = [int(lobby.count), Time.get_ticks_msec()]
			changed.emit()
			continue
		var peer := multiplayer.multiplayer_peer as WebPeer
		if peer:
			peer.hear(event)
			if event.t == "joined":
				changed.emit()


## Adressen dieses Geräts, zum Vorlesen für Mitspieler.
func my_addresses() -> PackedStringArray:
	var found := PackedStringArray()
	for address in IP.get_local_addresses():
		if address.count(".") == 3 and not address.begins_with("127.") and not address.begins_with("169.254."):
			found.append(address)
	return found


@rpc("any_peer", "reliable")
func _hello(version: int, body := 0, character := 0) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	var reason := ""
	if version != VERSION:
		reason = "Ihr habt verschiedene Spielversionen"
	elif in_race and not (race and race.over):
		reason = "Das Rennen läuft schon"
	elif players.size() >= MAX_PLAYERS:
		reason = "Die Lobby ist voll"
	if reason != "":
		_refuse.rpc_id(id, reason)
		return
	if id not in players:
		team_of[id] = 0 if count_team(0) <= count_team(1) else 1
		_store_look(id, body, character)
		players.append(id)
	send_lobby()
	changed.emit()


## Alles, was für ein Rennen auf jedem Gerät gleich sein muss.
func _config() -> Dictionary:
	return {players = players, choice = choice, bots = bots, level = level, engine = engine, laps = laps, teams = teams, team_size = team_size,
		cup = cup, cup_tracks = cup_tracks, cup_index = cup_index, cup_started = cup_started, scores = scores, team_of = team_of, vehicles = vehicles, bodies = bodies, characters = characters}


func _apply(config: Dictionary) -> void:
	if multiplayer.is_server():
		return # Beim Host steht es schon.
	players.assign(config.players)
	choice = clampi(config.choice, -1, TrackList.ALL.size() - 1)
	bots = clampi(config.bots, 0, MAX_PLAYERS - 1)
	level = clampi(config.level, 0, 2)
	engine = clampi(config.engine, 0, SpeedClass.ALL.size() - 1) # Der Host hat sie frei, dann dürfen alle mit.
	laps = clampi(config.laps, 1, 5)
	teams = config.teams
	team_size = clampi(config.team_size, 1, 6)
	cup = clampi(config.cup, -1, TrackList.CUPS.size() - 1)
	cup_tracks.assign(config.cup_tracks)
	cup_index = config.cup_index
	cup_started = clampi(config.get("cup_started", cup), -1, TrackList.CUPS.size() - 1)
	scores.assign(config.scores)
	team_of.assign(config.team_of)
	vehicles.assign(config.vehicles)
	bodies.assign(config.bodies)
	characters.assign(config.characters)


## Schickt allen Spielerliste und Rennwahl.
func send_lobby() -> void:
	if active and multiplayer.is_server():
		_lobby.rpc(_config())


@rpc("reliable")
func _refuse(reason: String) -> void:
	leave(reason)


@rpc("reliable")
func _lobby(config: Dictionary) -> void:
	_apply(config)
	active = true
	connecting = false
	notice = ""
	changed.emit()


func _on_peer_left(id: int) -> void:
	if id not in players:
		return
	if race and in_race:
		race.say("%s ist weg" % player_name(id))
		race.remove_racer(id)
	players.erase(id)
	if is_host():
		_ready_peers.erase(id)
		send_lobby()
		if in_race and race and race.waiting:
			_check_ready()
	changed.emit()


# --- Rennen ---

func start_race() -> void:
	if not is_host():
		return
	scores.clear()
	cup_index = 0
	cup_started = cup
	cup_engine = engine
	cup_tracks.clear()
	var next := choice
	if cup >= 0:
		cup_tracks = TrackList.cup_tracks(cup)
		next = cup_tracks[0]
	elif next < 0:
		# Zufall, aber nie zweimal dieselbe hintereinander.
		next = (track_index + randi_range(1, TrackList.ALL.size() - 1)) % TrackList.ALL.size()
	_launch(next)


func cup_running() -> bool:
	return not cup_tracks.is_empty()


func has_next_race() -> bool:
	return cup_index + 1 < cup_tracks.size()


## Nächstes Rennen im Pokal, sonst dasselbe noch einmal.
func next_race() -> void:
	if not is_host():
		return
	if has_next_race():
		cup_index += 1
		engine = cup_engine # Ein Pokal läuft von Anfang bis Ende in einer Klasse.
		_launch(cup_tracks[cup_index])
	else:
		start_race()


## Passt der laufende Pokal noch zur Auswahl in der Lobby?
func cup_goes_on() -> bool:
	return has_next_race() and cup >= 0 and cup == cup_started and engine == cup_engine


## Hält das Startfeld fest. Wer beim Laden geht, ändert es nicht mehr, sonst stünden auf jedem Gerät andere Gegner.
func fix_grid() -> void:
	grid.assign(players)
	grid_bots.assign(range(bot_count()).map(bot_team))


func _launch(track: int) -> void:
	if active:
		_begin.rpc(race_number + 1, track, _config())
	else:
		track_index = track
		autostart = true
		_reload()


## Einzelspieler: Rennen oder Pokal beenden und zurück ins Hauptmenü.
func quit_race() -> void:
	scores.clear()
	cup_tracks.clear()
	cup_index = 0
	autostart = false
	_reload()


@rpc("reliable", "call_local")
func _begin(number: int, track: int, config: Dictionary) -> void:
	race_number = number
	_apply(config)
	fix_grid()
	track_index = clampi(track, 0, TrackList.ALL.size() - 1)
	in_race = true
	_ready_peers.clear()
	_ready_wait = 40.0
	_reload()


func _reload() -> void:
	if _loading:
		return
	_loading = true
	var old := race
	race = null
	if is_instance_valid(old):
		# Ein paar Bilder Zeit, damit man den Ladehinweis noch sieht.
		old.menu.show_loading(TrackList.title(track_index))
		for i in 4:
			await get_tree().process_frame
	if Web.active():
		var show := func(part: float) -> void:
			if is_instance_valid(old):
				old.menu.show_progress(part)
		if not await Web.fetch_track(track_index, show):
			track_index = TrackList.find(old.track.spec.id) if is_instance_valid(old) else 0
			autostart = false
			if active:
				leave("Die Strecke ließ sich nicht laden")
			else:
				notice = "Die Strecke ließ sich nicht laden"
	get_tree().paused = false
	get_tree().reload_current_scene.call_deferred()


## Der Host schickt die Reihenfolge im Ziel, jedes Gerät rechnet die Punkte gleich aus.
func end_race(order: PackedInt32Array) -> void:
	_end.rpc(race_number, order)


@rpc("reliable", "call_local")
func _end(number: int, order: PackedInt32Array) -> void:
	if race == null or number != race_number or race.over:
		return
	for i in order.size():
		scores[order[i]] = scores.get(order[i], 0) + Race.POINTS[mini(i, Race.POINTS.size() - 1)]
	race.finish_race(order)


## Meldet, dass die Strecke geladen ist. Der Host startet, sobald alle so weit sind.
func race_loaded(p_race: Race) -> void:
	race = p_race
	_loading = false
	if Web.active() and not active:
		var invited: String = Web.js("KartSeite").invite()
		if invited != "":
			join(invited)
	if in_race:
		_loaded.rpc_id(1, race_number)


@rpc("any_peer", "reliable", "call_local")
func _loaded(number: int) -> void:
	if not is_host() or number != race_number:
		return
	_ready_peers.append(multiplayer.get_remote_sender_id())
	if race and not race.waiting: # Nachzügler: Das Rennen läuft schon, er darf sofort los.
		_go.rpc_id(multiplayer.get_remote_sender_id(), race_number, race.countdown, race.race_time)
	_check_ready()


func _check_ready() -> void:
	if race and race.waiting and (_ready_wait <= 0.0 or players.all(func(id: int) -> bool: return id in _ready_peers)):
		_go.rpc(race_number, race.countdown, race.race_time)


@rpc("reliable", "call_local")
func _go(number: int, countdown: float, race_time: float) -> void:
	if race and number == race_number and race.waiting:
		race.waiting = false
		race.countdown = countdown
		race.race_time = race_time
		if countdown <= 0.0: # Nachzügler
			race.say("LOS!", 1.0)


# --- Während des Rennens ---

func throw_item(id: int, type: int, from: Vector3, velocity: Vector3, shot: String) -> void:
	_throw.rpc(race_number, id, type, from, velocity, shot)


@rpc("any_peer", "reliable", "call_local")
func _throw(number: int, id: int, type: int, from: Vector3, velocity: Vector3, shot: String) -> void:
	if _valid(number, id) and Items.is_shot(type):
		race.spawn_shot(id, type, from, velocity, shot)


## Items, die in der Welt etwas hinterlassen: Gewitterwolke und Ölspur
func release_item(id: int, type: int) -> void:
	_release.rpc(race_number, id, type)


@rpc("any_peer", "reliable", "call_local")
func _release(number: int, id: int, type: int) -> void:
	if _valid(number, id):
		race.show_release(id, type)


## Magnet: Der Host sucht das Opfer aus, dessen Gerät gibt das Item her, dann erfahren es alle.
func ask_theft(thief: int) -> void:
	_ask_theft.rpc_id(1, race_number, thief)


@rpc("any_peer", "reliable", "call_local")
func _ask_theft(number: int, thief: int) -> void:
	if not is_host() or not _valid(number, thief):
		return
	var victim := race.pick_victim(thief)
	if victim:
		_hand_over.rpc_id(victim.id if victim.id > 0 else 1, race_number, victim.id, thief)
	else:
		_stolen.rpc(race_number, thief, thief, Items.NONE, 0)


@rpc("reliable", "call_local")
func _hand_over(number: int, victim: int, thief: int) -> void:
	if race == null or number != race_number:
		return
	var racer := race.find_racer(victim)
	var type := racer.item if racer else Items.NONE
	var uses := racer.item_uses if racer else 0
	if type != Items.NONE:
		race.lose_item(racer)
	_stolen.rpc(race_number, victim, thief, type, uses)


@rpc("any_peer", "reliable", "call_local")
func _stolen(number: int, victim: int, thief: int, type: int, uses: int) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if race and number == race_number and (sender == 1 or sender == victim) and (type == Items.NONE or Items.is_known(type)):
		race.show_theft(victim, thief, type, uses)


## Hupen: hört jeder in der Nähe.
func honk(id: int) -> void:
	_honk.rpc(race_number, id)


@rpc("any_peer", "unreliable", "call_local")
func _honk(number: int, id: int) -> void:
	if _valid(number, id):
		var racer := race.find_racer(id)
		if racer:
			racer.honk()


func hit(victim: int, thrower: int, type: int) -> void:
	_hit.rpc(race_number, victim, thrower, type)


@rpc("reliable", "call_local")
func _hit(number: int, victim: int, thrower: int, type: int) -> void:
	if race and number == race_number:
		race.apply_hit(victim, thrower, type)


func end_shot(shot: String, where: Vector3, explode: bool) -> void:
	_end_shot.rpc(race_number, shot, where, explode)


@rpc("reliable", "call_local")
func _end_shot(number: int, shot: String, where: Vector3, explode: bool) -> void:
	if race and number == race_number:
		race.remove_shot(shot, where, explode)


func box_taken(index: int) -> void:
	_box.rpc(race_number, index)


@rpc("reliable", "call_local")
func _box(number: int, index: int) -> void:
	if race and number == race_number and index < race.boxes.size():
		race.boxes[index].take()


func give_item(id: int, type: int) -> void:
	_give.rpc_id(id, race_number, type)


@rpc("reliable", "call_local")
func _give(number: int, type: int) -> void:
	if race and number == race_number:
		race.kart.hands.receive(type)


func finish(id: int, place: int) -> void:
	_finish.rpc(race_number, id, place)


@rpc("reliable", "call_local")
func _finish(number: int, id: int, place: int) -> void:
	if race and number == race_number:
		race.apply_finish(id, place)


@rpc("any_peer", "unreliable_ordered")
func _state(number: int, id: int, state: PackedFloat32Array) -> void:
	if _valid(number, id):
		var racer := race.find_racer(id) as RemoteRacer
		if racer:
			racer.receive(state)


## Alle Bots in einem Paket, das spart viel Funkverkehr.
@rpc("unreliable_ordered")
func _bots(number: int, ids: PackedInt32Array, states: PackedFloat32Array) -> void:
	if race == null or number != race_number or states.size() != ids.size() * Racer.STATE_SIZE:
		return
	for i in ids.size():
		var racer := race.find_racer(ids[i]) as RemoteRacer
		if racer and ids[i] < 0:
			racer.receive(states.slice(i * Racer.STATE_SIZE, (i + 1) * Racer.STATE_SIZE))


## Jeder darf nur für sich selbst sprechen, der Host zusätzlich für die Bots (negative IDs).
func _valid(number: int, id: int) -> bool:
	if race == null or number != race_number:
		return false
	var sender := multiplayer.get_remote_sender_id()
	return sender == id or (sender == 1 and id < 0)


func _process(delta: float) -> void:
	if connecting:
		_connect_wait -= delta
		if _connect_wait <= 0.0:
			leave("Keine Antwort vom Host")
	_find(delta)
	if not active or not in_race or race == null:
		return
	if race.waiting:
		_ready_wait -= delta
		if is_host() and _ready_wait <= 0.0:
			_check_ready()
	_send_wait -= delta
	if _send_wait <= 0.0:
		_send_wait = 1.0 / SEND_RATE
		_state.rpc(race_number, race.kart.id, race.kart.make_state())
		var ids := PackedInt32Array()
		var states := PackedFloat32Array()
		for racer in race.racers:
			if racer is Rival:
				ids.append(racer.id)
				states.append_array(racer.make_state())
		if not ids.is_empty():
			_bots.rpc(race_number, ids, states)


## Host ruft im WLAN aus, dass es die Lobby gibt, alle anderen hören zu.
func _find(delta: float) -> void:
	if Web.active():
		_find_web()
		return
	_find_wait -= delta
	if _announcer and _find_wait <= 0.0 and not (in_race and race and not race.over):
		var targets := {"255.255.255.255": true}
		for address in my_addresses():
			targets[address.get_slice(".", 0) + "." + address.get_slice(".", 1) + "." + address.get_slice(".", 2) + ".255"] = true
		for target: String in targets:
			_announcer.set_dest_address(target, FIND_PORT)
			_announcer.put_packet(("KARTVR %d %d" % [VERSION, players.size()]).to_utf8_buffer())
	if _finder:
		while _finder.get_available_packet_count() > 0:
			var parts := _finder.get_packet().get_string_from_utf8().split(" ")
			if parts.size() == 3 and parts[0] == "KARTVR" and lobbies.size() < 20:
				lobbies[_finder.get_packet_ip()] = [parts[2].to_int(), Time.get_ticks_msec()]
		for address: String in lobbies.keys():
			if Time.get_ticks_msec() - lobbies[address][1] > 4000:
				lobbies.erase(address)
	if _find_wait <= 0.0:
		_find_wait = 1.0
		if _finder:
			changed.emit()


## Im Browser führt der Server die Liste. Der Host sagt ihm, wie voll es ist, alle laden die gewählte Strecke schon vor.
func _find_web() -> void:
	hear_server()
	if not active or lobby_code() == "":
		if _told_info != "":
			Web.js("KartSeite").showCode("")
		_told_info = ""
		return
	var open := players.size() < MAX_PLAYERS and not (in_race and not (race and race.over))
	var info := "%d %s %d %d" % [players.size(), open, choice, cup]
	if info == _told_info:
		return
	Web.js("KartSeite").showCode(lobby_code() if open else "")
	_told_info = info
	if is_host():
		Web.js("KartNetz").info(players.size(), open)
	if open and (choice >= 0 or cup >= 0) and not TrackList.is_random_cup(cup):
		Web.js("KartLader").lookAhead(TrackList.ALL[cup * TrackList.CUP_SIZE if cup >= 0 else choice].id)
