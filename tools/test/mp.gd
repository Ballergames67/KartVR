extends Node
# Läuft als Autoload-Ersatz außerhalb der Szene, damit Net die Szene neu laden darf
var host := false
var log_ := PackedStringArray()
func say(t: String) -> void: print("[%s] %s" % ["Host" if host else "Gast", t])
func secs(t: float) -> void: await get_tree().create_timer(t).timeout
func _ready() -> void:
	host = OS.get_cmdline_user_args()[0] == "host"
	GameSettings.sound = false; GameSettings.music = 0
	if get_parent() == get_tree().root and get_tree().current_scene == self:
		var n = Node.new(); n.set_script(get_script()); get_tree().root.add_child.call_deferred(n)
		get_tree().change_scene_to_file.call_deferred("res://scenes/main.tscn")
		return
	await secs(1.0)
	Net.bots = 3; Net.choice = 0; Net.laps = 5; Net.level = 1; Net.engine = 3 if host else 0; Net.cup = -1; Net.teams = false
	if host: say("Lobby %s" % Net.host())
	else: await secs(1.0); Net.join("127.0.0.1")
	var n := 0
	while Net.players.size() < 2:
		await secs(0.1); n += 1
		if n > 150: get_tree().quit(); return
	if host: await secs(0.5); Net.start_race()
	while Net.race == null or not Net.in_race or Net.race.waiting or Net.race.countdown > 0.5: await secs(0.1)
	var race = Net.race
	var k = race.kart
	var other = race.racers.filter(func(r): return r.id > 0 and r != k)[0]
	say("Rennen läuft, Fahrer %d, Klasse %s, gespiegelt %s, zweite Ecke x %.0f" % [race.racers.size(), SpeedClass.title(race.engine), race.track.mirrored, race.track.spec.points[2].x])
	for r in race.racers: if r is Rival: r.skill = r.skill.duplicate(); r.skill.item = Vector2(999, 999)
	if host:
		k.item = Items.CLOUD; k.item_uses = 1; await secs(1.5)
		say("Magnet des Gasts: mein Item jetzt %s" % Items.title(k.item)); await secs(1.0)
		say("Gast hat Regenbogen: %.1f" % other.rainbow_left); await secs(2.0)
		say("Gast sichtbar als Rakete: %.1f, Modell aus %s" % [other.rocket_left, not other._model.visible]); await secs(1.5)
		say("Öl des Gasts bei mir: %d" % race.oils.size())
		race.release_item(k, Items.CLOUD); await secs(1.9); say("Abstand %.1f, Kegel %s" % [other.global_position.distance_to(k.global_position), [other.distance, k.distance, other.fall_left, other.rocket_left, other.rainbow_left, other.shield_left]]); await secs(0.7); say("Gast klein: %.1f Größe %.2f" % [other.shrink_left, other._size])
		await secs(2.0)
	else:
		await secs(0.7); say("sehe Item des Hosts: %s" % Items.title(other.item))
		k.item = Items.MAGNET; k.item_uses = 1; k.hands._use(); await secs(0.8); say("geklaut: %s" % Items.title(k.item))
		k.item = -1; Items.use(Items.RAINBOW, k); await secs(1.8)
		k.rainbow_left = 0; Items.use(Items.ROCKET, k); k.rocket_left = 2.0; await secs(1.8)
		Items.use(Items.OIL, k); await secs(1.5)
		k.distance = other.distance + 3; k.global_transform = race.track.frame_at(k.distance); k.lateral = 0
		k.rocket_left = 0; k.speed = 0.0; await secs(1.0); say("Lage %s" % [[k.distance, k.speed, other.distance, k.global_position, other.global_position]]); await secs(1.4); say("vom Blitz: %.1f, world_scale %.2f" % [k.shrink_left, XRServer.world_scale]); await secs(1.0)
	get_tree().quit()
