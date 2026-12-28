extends Node
## Helfer für probe.gd: Ein geübter Testfahrer nimmt jede Abkürzung mit und ohne Turbo und vergleicht die Zeit mit der Strecke.

var kart: Kart
var race: Race
var tree: SceneTree


func _gas(on: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_W
	event.keycode = KEY_W
	event.pressed = on
	Input.parse_input_event(event)


func _steer(way: float) -> void:
	var c: float = SteeringWheel.CURVE[GameSettings.steering]
	kart.steering_wheel._smooth = signf(way) * (pow(minf(absf(way), 1.0), 1.0 / c) * (1.0 - SteeringWheel.DEAD_ZONE) + SteeringWheel.DEAD_ZONE)


func _start(offset: float, lane: float) -> void:
	kart.cut = null
	kart.fall_left = 0.0
	kart.boost_left = 0.0
	kart.spin_left = 0.0
	kart.distance = offset
	kart._back_on_track()
	kart.global_position += kart.global_basis.x * lane
	kart._ride = kart.global_position.y
	kart.lateral = lane
	kart.speed = 21.0


## Zeit bis hinter den Ausgang, -1 = abgestürzt, -2 = nicht getroffen
func _try(cut: Cut, entry: float, turbo: bool) -> float:
	_start(cut.from - 42.0, cut.side * 1.0)
	var t0 := race.race_time
	var inside := false
	var boosted := false
	while race.race_time - t0 < 16.0:
		await tree.process_frame
		kart.safe_left = 1.0
		if kart.fall_left > 0.0:
			return -1.0
		if kart.cut:
			inside = true
			if turbo and not boosted and kart.cut_s > (cut.gap_from() - 22.0 if cut.kind == Cut.LEAP else 2.0):
				boosted = true
				kart.boost(1.6)
		elif not inside and kart.distance > cut.from + 14.0:
			return -2.0
		if kart.distance > cut.to + 12.0:
			return race.race_time - t0
		_gas(inside or kart.speed < entry)
		var goal: Vector3
		var look := clampf(kart.speed * 0.4, 3.5, 9.0)
		if kart.cut:
			goal = cut._at(kart.cut_s + look)
			if cut.length - kart.cut_s < look:
				goal = race.track.frame_at(cut.to + look) * Vector3(cut.side * 2.0, 0, 0)
		elif inside:
			goal = race.track.frame_at(kart.distance + look + 3.0) * Vector3(cut.side * 2.0, 0, 0)
		else:
			# Auf einen Punkt vor der Öffnung zielen, der beim Näherkommen in sie hineinwandert
			var line := cut.frame_at(2.5)
			var far := line.origin.distance_to(kart.global_position)
			if cut.from - kart.distance < 30.0:
				goal = line * Vector3(0, 0, far * 0.42 - 1.0)
			else:
				goal = race.track.frame_at(kart.distance + look + 2.0).origin
		goal -= kart.global_position
		_steer(clampf(angle_difference(kart.yaw, atan2(-goal.x, -goal.z)) * 4.0, -1.0, 1.0))
	return -3.0


func _along(cut: Cut, turbo: bool) -> float:
	_start(cut.from - 42.0, 0.0)
	_gas(true)
	var t0 := race.race_time
	var boosted := false
	while race.race_time - t0 < 30.0 and kart.distance < cut.to + 12.0:
		kart.auto_left = 1.0
		if turbo and not boosted and kart.distance > cut.from:
			boosted = true
			kart.boost(1.6)
		await tree.process_frame
	kart.auto_left = 0.0
	return race.race_time - t0


func run(probe: Node, p_race: Race, id: String) -> void:
	race = p_race
	kart = race.kart
	tree = probe.get_tree()
	for r in race.racers.duplicate():
		if r != kart:
			race.racers.erase(r)
			r.queue_free()
	race.hazards.spots.clear()
	race.countdown = 0.1
	Engine.time_scale = 4.0
	Engine.max_fps = 240
	while race.countdown > 0.0:
		await tree.process_frame
	if probe.args.get("suche", "0") == "1":
		await _search(id)
		Engine.time_scale = 1.0
		return
	for cut in race.track.cuts:
		var out := ""
		for turbo: bool in [false, true]:
			var normal := await _along(cut, turbo)
			var parts := []
			for entry: float in [22.0, 17.0, 12.0]:
				var t := await _try(cut, entry, turbo)
				parts.append({-1.0: "Sturz", -2.0: "verfehlt", -3.0: "hängt"}.get(t, "%+.1f" % (t - normal)))
			out += " | %s Strecke %.1f s, Weg %s" % ["Turbo" if turbo else "ohne", normal, " ".join(parts)]
		print("FAHRT %s %.3f %s %d m%s" % [id, cut.from / race.track.length, cut.kind, cut.length, out])
	Engine.time_scale = 1.0


## Sucht Stellen für Abkürzungen: wie viel Weg sie sparen und ob dazwischen alles frei ist.
func _candidates(track: Track) -> Array:
	var length: float = track.length
	var found := []
	var tunnels: Array = track.zones("tunnels")
	var n: int = track.points.size()
	var good := func(at: float, side: float) -> bool:
		if track.blocks(at, 8.0) or tunnels.any(func(z: Vector2) -> bool: return at > z.x - 16.0 and at < z.y + 16.0) or track.is_open(at, side) or track.wall_at(at) < track.wall - 0.1:
			return false
		if at < 60.0 or at > length - 60.0:
			return false
		for spot in track.hazard_spots:
			if absf(spot.offset - at) < 20.0:
				return false
		return true
	var spots := []
	var a := 60.0
	while a < length - 60.0:
		spots.append(a)
		a += 5.0
	for side: float in [-1.0, 1.0]:
		for i in spots.size():
			if not good.call(spots[i], side):
				continue
			var fa: Transform3D = track.frame_at(spots[i])
			var pa: Vector3 = fa * Vector3(side * track.wall, 0, 0)
			for j in range(i + 7, mini(i + 56, spots.size())):
				var fb: Transform3D = track.frame_at(spots[j])
				var pb: Vector3 = fb * Vector3(side * track.wall, 0, 0)
				var way := (pb - pa) * Vector3(1, 0, 1)
				var long := way.length()
				var save: float = spots[j] - spots[i] - long
				if save < 10.0 or save > 66.0 or long < 22.0 or absf(pb.y - pa.y) > long * 0.26:
					continue
				var u := way / long
				# Winkel beim Verlassen und Auffahren, und der Weg muss nach innen führen
				var ca: float = u.dot(-fa.basis.z)
				var cb: float = u.dot(-fb.basis.z)
				if ca < 0.4 or cb < 0.4 or ca > 0.985 or cb > 0.98 or u.dot(fa.basis.x) * side < 0.2 or u.dot(fb.basis.x) * side > -0.17:
					continue
				if not good.call(spots[j], side):
					continue
				var free := true
				var m := 7.0
				while m < long - 7.0 and free:
					var p := pa + u * m
					for k in range(0, n, 4):
						var q: Vector3 = track.points[k]
						if absf(q.x - p.x) < 16.0 and absf(q.z - p.z) < 16.0 and Vector2(q.x - p.x, q.z - p.z).length() < track.wall + 1.6 + minf(m, long - m) * 0.12:
							free = false
							break
					m += 5.0
				if free:
					found.append([save - long * 0.12, spots[i] / length, spots[j] / length, side, save, long, pb.y - pa.y])
	found.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	var taken := []
	for c: Array in found:
		if taken.size() < 12 and not taken.any(func(t: Array) -> bool: return absf(c[1] - t[1]) * length < 14.0 and absf(c[2] - t[2]) * length < 22.0):
			taken.append(c)
	return taken


## suche=1: probiert alle Kandidaten einer Strecke durch und nennt die guten.
func _search(id: String) -> void:
	var track := race.track
	for c: Array in _candidates(track):
		if Time.get_ticks_msec() > 62000:
			return
		var cut := Cut.make(track, c[1] * track.length, c[2] * track.length, c[3], Cut.LEDGE)
		var steep := 0.0
		for m in int(cut.length):
			steep = maxf(steep, absf(cut.slope_at(m)))
		if steep > 0.36:
			continue
		track.cuts = [cut]
		var normal := await _along(cut, false)
		var plain := [await _try(cut, 22.0, false), await _try(cut, 17.0, false)]
		if maxf(plain[0], plain[1]) < 0.0:
			continue
		cut.kind = Cut.LEAP
		var fast := await _along(cut, true)
		var leap := [await _try(cut, 22.0, true), await _try(cut, 17.0, true)]
		var show := func(t: float, than: float) -> String: return "nein" if t < 0.0 else "%+.1f" % (t - than)
		print("FAHRT KURZ %s .%04d .%04d %d lang %d | steg %s %s | sprung %s %s" % [id, roundi(c[1] * 10000), roundi(c[2] * 10000), c[3], cut.length, show.call(plain[0], normal), show.call(plain[1], normal), show.call(leap[0], fast), show.call(leap[1], fast)])
