extends SceneTree
## Prüft die Form der Strecken: Überschneidungen, Steigungen, Wasser. Mit suche=1 auch, wo Kunststücke hineinpassen.
## godot --headless --path . --xr-mode off -s tools/test/form.gd -- strecke=a,b [suche=1]

func _initialize() -> void:
	var args := {strecke = "", suche = "0"}
	for word in OS.get_cmdline_user_args():
		args[word.get_slice("=", 0)] = word.get_slice("=", 1)
	var list: Object = load("res://scripts/track_list.gd")
	for i in list.ALL.size():
		var id: String = list.ALL[i].id
		if args.strecke != "" and id not in args.strecke.split(","):
			continue
		var track: Node3D = load("res://scripts/track.gd").new()
		track.load_spec(i)
		print("PRUEF ", id, " ", describe(track), " ", check(track))
		if args.suche == "1":
			search(track, i, id)
		for cut in track.cuts:
			var close := 99.0
			for m in range(9, int(cut.length) - 9):
				var p: Vector3 = cut.points[m]
				for q: Vector3 in track.points:
					if absf(q.y - p.y) < 9.0:
						close = minf(close, Vector2(q.x - p.x, q.z - p.z).length())
			var fall := 0.0
			for m in int(cut.length):
				fall = maxf(fall, absf(cut.slope_at(m)))
			for at: float in [cut.from, cut.to]:
				if track.zones("tunnels").any(func(z: Vector2) -> bool: return at > z.x - 16.0 and at < z.y + 16.0):
					print("  KURZ am Tunnel %s %.4f" % [id, at / track.length])
			if close < track.wall + 1.5 or fall > 0.33:
				print("  KURZ eng %s %.3f Mitte bis Mitte %.1f (Bande %.1f) Steigung %.2f" % [id, cut.from / track.length, close, track.wall, fall])
		track.free()
	quit()


## Kleinster Höhenabstand sich überdeckender Teile, größte Steigung und tiefste Stelle über dem Wasser.
func check(track: Node3D, near := -1.0) -> String:
	var worst := INF
	var where := Vector2.ZERO
	var n: int = track.points.size()
	var cells := {}
	for i in range(0, n, 3):
		var p: Vector3 = track.points[i]
		var key := Vector2i(floori(p.x / 24.0), floori(p.z / 24.0))
		if not cells.has(key):
			cells[key] = []
		cells[key].append(i)
	for i in range(0, n, 3):
		var p: Vector3 = track.points[i]
		var key := Vector2i(floori(p.x / 24.0), floori(p.z / 24.0))
		for dx in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				for j: int in cells.get(key + Vector2i(dx, dz), []):
					var apart := mini(posmod(i - j, n), posmod(j - i, n))
					if j <= i or apart < 34:
						continue
					if track.loop_at(i * track.spacing) or track.loop_at(j * track.spacing):
						continue
					var q: Vector3 = track.points[j]
					var gap := Vector2(p.x - q.x, p.z - q.z).length()
					if gap > track._half[i] + track._half[j] + 1.0:
						continue
					# Gleich geneigte Lagen übereinander behalten ihren Abstand, gegeneinander geneigte verlieren ihn.
					var lean: Vector3 = track.frame_at(i * track.spacing).basis.x * sin(track.roll[i]) - track.frame_at(j * track.spacing).basis.x * sin(track.roll[j])
					var dy: float = absf(p.y - q.y) - lean.length() * track._half[i]
					if dy < worst:
						worst = dy
						where = Vector2(i, j) / n
	var steep := 0.0
	var at := 0.0
	var low := INF
	for i in range(0, n, 2):
		var here: float = i * track.spacing
		if track.loop_at(here) == null:
			var s: float = absf(track.slope_at(here))
			if s > steep:
				steep = s
				at = here / track.length
		if track.ride_at(here) == null:
			low = minf(low, track.points[i].y - track.spec.get("liquid_level", -INF))
	return "Abstand %s bei %.3f/%.3f  Steigung %.2f bei %.3f  Wasser %s" % ["-" if worst == INF else "%.1f" % worst, where.x, where.y, steep, at, "-" if low == INF else "%.1f" % low]


func score(track: Node3D) -> Array:
	var text := check(track)
	var gap := text.get_slice("Abstand ", 1).get_slice(" ", 0)
	return [INF if gap == "-" else float(gap), float(text.get_slice("Steigung ", 1).get_slice(" ", 0)), text]


func describe(track: Node3D) -> String:
	var low := INF
	var high := -INF
	var up := 0.0
	for i in track.points.size():
		low = minf(low, track.points[i].y)
		high = maxf(high, track.points[i].y)
		if track.loop_at(i * track.spacing) == null:
			up += maxf(0.0, track.points[(i + 1) % track.points.size()].y - track.points[i].y)
	var free := []
	for span: Vector2 in track.road_spans():
		free.append("%.3f-%.3f" % [span.x / track.length, span.y / track.length])
	return "Länge %d Höhe %.0f..%.0f Anstieg %.0f frei %s" % [track.length, low, high, up, " ".join(free)]


func search(track: Node3D, index: int, id: String) -> void:
	var before := score(track)
	var found := {}
	var length: float = track.length
	for step in range(3, 98):
		var at := step / 100.0
		var here: float = at * length
		var room: Vector2i = track._space_around(roundi(here / track.spacing))
		if track.blocks(here, 4.0):
			continue
		var curve := 0.0
		for k in range(-50, 51, 10):
			curve = maxf(curve, absf(track.bend_at(here + k)))
		var tries := []
		if curve < 0.02 and room.x > 40 and room.y > 40:
			tries.append(["loop", at, {side = 1.0}])
		if room.x + room.y > 90:
			for way: float in [1.0, -1.0]:
				tries.append(["helix", at, {side = way, turns = 1}])
				tries.append(["helix", at, {side = way, turns = 2}])
				tries.append(["helix", at, {side = way, turns = 1, rise = -9.5}])
				tries.append(["trichter", at, {side = way}])
				tries.append(["trichter", at, {side = way, turns = 2, radius = 46.0, inner = 15.0, rise = -17.0}])
		for wish: Array in tries:
			var trial: Node3D = load("res://scripts/track.gd").new()
			trial.load_spec(index, {stunts = [wish]})
			var result := score(trial)
			trial.free()
			var name_: String = wish[0] + str(wish[2].get("turns", "")) + ("ab" if wish[2].get("rise", 1.0) < 0.0 else "")
			if (result[0] >= 6.4 or result[0] >= before[0] - 0.1) and result[1] < 0.30:
				if not found.has(name_):
					found[name_] = []
				found[name_].append("%.2f%s(%.2f)" % [at, "" if wish[2].side > 0 else "L", result[1]])
	for kind: String in found:
		print("  SUCHE ", id, " ", kind, ": ", " ".join(found[kind]))
	var bends := []
	var start := -1
	for m in range(0, int(length), 4):
		var turn: bool = absf(track.bend_at(m)) > 0.016 and not track.blocks(m, 0.0)
		if turn and start < 0:
			start = m
		if not turn and start >= 0:
			if m - start > 26:
				bends.append("%.3f-%.3f(%dm, r%d)" % [start / length, m / length, m - start, 1.0 / absf(track.bend_at((start + m) / 2.0))])
			start = -1
	print("  SUCHE ", id, " kurven: ", " ".join(bends))
