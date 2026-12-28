extends SceneTree
## Baut die Rohmodelle der Gefahren: godot --headless --path . --xr-mode off -s tools/gefahren_modelle.gd -- ziel=<Ordner für Rohmodelle>
## Danach tools/verfeinern.gd mit nur=gefahren.

const M := preload("res://tools/modellbau.gd")
const WOOD := Color("#7a5230")
const DARK := Color("#4a3222")
const STEEL := Color("#8d949c")
const IRON := Color("#4b4f57")
const GOLD := Color("#d8a63c")
const ROPE := Color("#b99b68")


func _initialize() -> void:
	var target := ""
	for word in OS.get_cmdline_user_args():
		if word.begins_with("ziel="):
			target = word.substr(5)
	var pack := ModelPack.new()
	for method in get_script().get_script_method_list():
		var name_: String = method.name
		if not name_.begins_with("m_"):
			continue
		for part in [["", 1.0], ["_lod", 0.4]]:
			M.detail = part[1]
			var b := M.new()
			call(name_, b)
			pack.meshes[name_.substr(2) + part[0]] = b.mesh()
	ResourceSaver.save(pack, target.path_join("gefahren.res"), ResourceSaver.FLAG_COMPRESS)
	print("gebaut: ", pack.meshes.size())
	quit()


# --- Rollendes, Mitte im Ursprung, Halbmesser 1 ---

func m_heurolle(b: M) -> void:
	var straw := Color("#c9a24a")
	b.place = Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(1.0, 0, 0))
	b.lathe([Vector2(0, 0), Vector2(0.94, 0), Vector2(1.0, 0.08), Vector2(1.0, 1.92), Vector2(0.94, 2.0), Vector2(0, 2.0)], 40, straw, M.LAUB, 0.0, 0.05,
		func(u: float, v: float) -> Color: return straw.darkened(0.18 * absf(sin(v * 23.0 + sin(u * 31.0)))))
	b.place = Transform3D.IDENTITY
	for side in [-1.0, 1.0]:
		for i in 5:
			b.ring(Vector3(side * 1.0, 0, 0), 0.17 + i * 0.17, 0.055, Vector3.RIGHT, straw.lightened(0.12 * (i % 2)), M.LAUB)
		b.ring(Vector3(side * 0.5, 0, 0), 1.0, 0.035, Vector3.RIGHT, ROPE.darkened(0.25), M.STOFF, 0.0, 40)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in 90:
		var a := rng.randf() * TAU
		var at := Vector3(rng.randf_range(-0.98, 0.98), cos(a), sin(a)) * Vector3(1, 0.98, 0.98)
		b.spike(at, at + Vector3(rng.randf_range(-0.2, 0.2), cos(a) * 0.12, sin(a) * 0.12) + Vector3(0, -sin(a), cos(a)) * 0.14, 0.014, straw.lightened(0.2), M.LAUB, 0.0, 3)


func m_baumstamm(b: M) -> void:
	b.place = Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(2.4, 0, 0))
	b.lathe([Vector2(0.92, 0.0), Vector2(1.0, 0.1), Vector2(0.96, 2.4), Vector2(1.02, 4.7), Vector2(0.94, 4.8)], 34, DARK.lightened(0.05), M.HOLZ, 0.0, 0.1)
	b.place = Transform3D.IDENTITY
	for side in [-1.0, 1.0]:
		b.place = Transform3D(Basis(Vector3.BACK, -PI / 2 * side), Vector3(2.37 * side, 0, 0))
		b.lathe([Vector2(0.95, 0.0), Vector2(0.9, 0.05), Vector2(0.0, 0.06)], 30, Color("#c79a62"), M.HOLZ, 0.0, 0.03)
		for i in 5:
			b.ring(Vector3(0, 0.055, 0), 0.14 + i * 0.16, 0.022, Vector3.UP, Color("#8f6338"), M.HOLZ, 0.0, 30)
	b.place = Transform3D.IDENTITY
	for i in 4:
		var a := i * 2.1
		var way := Vector3(0.25 if i % 2 else -0.3, cos(a), sin(a))
		b.rod(Vector3(-1.6 + i * 1.05, 0, 0) + way * 0.7, Vector3(-1.6 + i * 1.05, 0, 0) + way * 1.35, 0.2, 0.13, DARK, M.HOLZ, 0.0, 10, 0.1)
	for i in 7:
		var a := 0.5 + i * 0.35
		b.blob(Vector3(-2.0 + i * 0.6, cos(a) * 0.93, sin(a) * 0.93), Vector3(0.42, 0.12, 0.3), Color("#5f7a34"), M.MOOS, 0.0, 0.3, i, 0.6)


func m_schneeball(b: M) -> void:
	b.blob(Vector3.ZERO, Vector3.ONE, Color("#eef4fb"), M.SCHNEE, 0.1, 0.09, 4, 1.7)
	for i in 9:
		var d := Vector3(sin(i * 2.4), cos(i * 1.7), sin(i * 0.9 + 1.0)).normalized()
		b.blob(d * 0.86, Vector3.ONE * (0.2 + 0.05 * (i % 3)), Color("#dfe9f6"), M.SCHNEE, 0.1, 0.25, i, 0.6)
	b.rod(Vector3(0.2, 0.8, 0.2), Vector3(0.55, 1.35, 0.5), 0.05, 0.02, DARK, M.HOLZ, 0.0, 7, 0.1)
	b.rod(Vector3(0.42, 1.12, 0.38), Vector3(0.7, 1.2, 0.2), 0.025, 0.01, DARK, M.HOLZ, 0.0, 6)
	# Ein mitgerissener Ski
	b.box(Vector3(-0.72, -0.2, 0.62), Vector3(0.12, 0.05, 1.5), Color("#c8342e"), M.LACK, 0.7, Vector3(0.4, 0.8, 0.9))


func m_felskugel(b: M) -> void:
	var stone := Color("#8c8068")
	b.blob(Vector3.ZERO, Vector3.ONE * 0.98, stone, M.FELS, 0.0, 0.05, 2, 1.8, func(u: float, v: float) -> Color: return stone.lerp(Color("#5f7040"), 0.6 * smoothstep(0.3, 0.8, sin(u * 11.0 + v * 7.0))))
	b.ring(Vector3.ZERO, 0.97, 0.09, Vector3.RIGHT, stone.lightened(0.14), M.FELS, 0.0, 40, Vector3(1, 2.2, 1))
	for i in 12:
		var a := TAU * i / 12
		b.box(Vector3(0, cos(a), sin(a)) * 1.03, Vector3(0.24, 0.16, 0.16), GOLD.darkened(0.15), M.METALL, 0.5, Vector3(-a, 0, 0))
	for side in [-1.0, 1.0]:
		b.ring(Vector3(side * 0.8, 0, 0), 0.42, 0.07, Vector3.RIGHT, stone.darkened(0.2), M.FELS)
		b.blob(Vector3(side * 0.93, 0, 0), Vector3(0.14, 0.24, 0.24), GOLD, M.METALL, 0.6, 0.0, 0, 0.7)
		for i in 6:
			var a := TAU * i / 6
			b.box(Vector3(side * 0.72, cos(a) * 0.62, sin(a) * 0.62), Vector3(0.12, 0.14, 0.26), stone.darkened(0.25), M.FELS, 0.0, Vector3(-a, 0, 0))


func m_donutrolle(b: M) -> void:
	b.ring(Vector3.ZERO, 0.66, 0.36, Vector3.RIGHT, Color("#c98f4e"), M.SAND, 0.0, 44)
	for side in [-1.0, 1.0]:
		b.inside = side < 0.0
		b.grid(8, 44, func(u: float, v: float) -> Vector3:
			var a := TAU * u
			var c := lerpf(-1.25, 1.25, v) + 0.12 * sin(a * 7.0) * (v - 0.5)
			var r := 0.66 + sin(c) * 0.385
			return Vector3(side * cos(c) * 0.385, cos(a) * r, sin(a) * r), Color("#e86a9c") if side > 0 else Color("#7a4326"), M.SCHNEE, 0.75)
		b.inside = false
		var tones := [Color("#ffe14d"), Color("#59c8ef"), Color("#ffffff"), Color("#7fd05a")]
		for i in 34:
			var a := i * 2.4
			var r := 0.5 + fmod(i * 0.37, 0.36)
			var at := Vector3(side * (0.33 + 0.06 * sin((r - 0.48) / 0.36 * PI)), cos(a) * r, sin(a) * r)
			b.rod(at, at + Vector3(0.02 * side, sin(i * 3.0), cos(i * 3.0)) * 0.1, 0.022, 0.022, tones[i % 4], M.LACK, 0.6, 6)


# --- Pendel: Aufhängung im Ursprung, hängt nach unten, 7 m lang ---

func _hanging(b: M, chain: bool, gap: float, to: float) -> void:
	for side in [-1.0, 1.0]:
		var a := Vector3(0, 0, side * gap)
		if chain:
			b.chain(a, a + Vector3.UP * to, 0.13, IRON)
		else:
			b.rod(a, a + Vector3.UP * to, 0.07, 0.07, ROPE, M.STOFF, 0.0, 9, 0.12)


func m_pendel_balken(b: M) -> void:
	_hanging(b, false, 1.2, -6.1)
	b.rod(Vector3(-2.2, -6.5, 0), Vector3(2.2, -6.5, 0), 0.55, 0.55, Color("#8c5a34"), M.HOLZ, 0.0, 30, 0.04)
	for x: float in [-2.05, -1.0, 1.0, 2.05]:
		b.ring(Vector3(x, -6.5, 0), 0.56, 0.07, Vector3.RIGHT, GOLD if absf(x) > 2 else ROPE, M.METALL if absf(x) > 2 else M.STOFF, 0.5 if absf(x) > 2 else 0.0, 30)
	for side in [-1.0, 1.0]:
		b.blob(Vector3(side * 2.25, -6.5, 0), Vector3(0.2, 0.5, 0.5), GOLD, M.METALL, 0.6)
		b.rod(Vector3(-side * 0.2, -6.1, side * 1.2), Vector3(side * 0.9, -6.35, side * 0.4), 0.06, 0.06, ROPE, M.STOFF, 0.0, 8)


func m_pendel_axt(b: M) -> void:
	b.rod(Vector3.ZERO, Vector3(0, -5.6, 0), 0.14, 0.16, Color("#6d4a2c"), M.HOLZ, 0.0, 16)
	for i in 5:
		b.ring(Vector3(0, -0.9 - i * 1.05, 0), 0.16, 0.05, Vector3.UP, GOLD, M.METALL, 0.6, 18)
	for side in [-1.0, 1.0]:
		b.inside = side > 0.0
		b.grid(12, 22, func(u: float, v: float) -> Vector3:
			var a := lerpf(-1.05, 1.05, u)
			var r := lerpf(0.15, 1.75, v)
			var thin := lerpf(0.16, 0.012, pow(v, 0.8))
			return Vector3(side * cos(a * (0.55 + v * 0.45)) * r, -5.9 - sin(a * (0.55 + v * 0.45)) * r, thin), STEEL, M.METALL, 0.6)
		b.inside = side < 0.0
		b.grid(12, 22, func(u: float, v: float) -> Vector3:
			var a := lerpf(-1.05, 1.05, u)
			var r := lerpf(0.15, 1.75, v)
			var thin := lerpf(0.16, 0.012, pow(v, 0.8))
			return Vector3(side * cos(a * (0.55 + v * 0.45)) * r, -5.9 - sin(a * (0.55 + v * 0.45)) * r, -thin), STEEL, M.METALL, 0.6)
	b.inside = false
	b.blob(Vector3(0, -5.9, 0), Vector3(0.34, 0.5, 0.3), GOLD, M.METALL, 0.6)
	b.spike(Vector3(0, -6.3, 0), Vector3(0, -7.0, 0), 0.16, GOLD, M.METALL, 0.6, 8)
	b.blob(Vector3(0, -5.9, 0.27), Vector3(0.14, 0.2, 0.08), Color("#2f7fc4"), M.KRISTALL, 0.9, 0.0, 0, 0.6)


func m_pendel_anker(b: M) -> void:
	b.chain(Vector3.ZERO, Vector3(0, -3.4, 0), 0.2, IRON)
	var rust := Color("#5c5450")
	b.ring(Vector3(0, -3.7, 0), 0.32, 0.09, Vector3.BACK, rust, M.METALL, 0.3)
	b.rod(Vector3(0, -3.95, 0), Vector3(0, -6.9, 0), 0.17, 0.24, rust, M.METALL, 0.2, 16)
	b.rod(Vector3(0, -4.4, -1.1), Vector3(0, -4.4, 1.1), 0.12, 0.12, WOOD, M.HOLZ, 0.0, 12)
	for side in [-1.0, 1.0]:
		var last := Vector3(0, -6.9, 0)
		for i in 7:
			var a := (i + 1) / 7.0 * 1.25
			var next := Vector3(side * sin(a) * 1.75, -6.9 + (1.0 - cos(a)) * 1.6, 0)
			b.rod(last, next, 0.25 - i * 0.015, 0.24 - i * 0.015, rust, M.METALL, 0.2, 14)
			last = next
		b.spike(last - Vector3(side * 0.5, 0.1, 0), last + Vector3(side * 0.12, 0.7, 0), 0.4, rust.lightened(0.1), M.METALL, 0.3, 5)
	for i in 9:
		b.blob(Vector3(sin(i * 2.0) * 0.24, -4.6 - i * 0.26, cos(i * 2.0) * 0.24), Vector3.ONE * 0.09, Color("#c9c2ad"), M.SAND, 0.0, 0.3, i, 0.5)
	b.rod(Vector3(0.1, -4.7, 0.25), Vector3(0.6, -6.2, 0.35), 0.08, 0.03, Color("#4d6b3a"), M.MOOS, 0.0, 7, 0.3)


func m_pendel_glocke(b: M) -> void:
	_hanging(b, true, 0.25, -3.6)
	var bronze := Color("#9a7434")
	b.place = Transform3D(Basis.IDENTITY, Vector3(0, -7.0, 0))
	b.lathe([Vector2(1.5, 0.0), Vector2(1.56, 0.12), Vector2(1.42, 0.4), Vector2(1.18, 1.2), Vector2(1.08, 2.2), Vector2(0.92, 2.75), Vector2(0.45, 3.05), Vector2(0.0, 3.1)], 44, bronze, M.METALL, 0.55)
	b.lathe([Vector2(0.0, 2.9), Vector2(0.85, 2.6), Vector2(1.0, 1.2), Vector2(1.36, 0.1), Vector2(1.5, 0.0)], 36, bronze.darkened(0.5), M.METALL, 0.2)
	for y: float in [0.45, 0.62, 1.9, 2.05]:
		b.ring(Vector3(0, y, 0), 1.44 - y * 0.18 - (0.06 if y > 1 else 0.0), 0.045, Vector3.UP, bronze.lightened(0.15), M.METALL, 0.6, 44)
	for i in 12:
		var a := TAU * i / 12
		b.blob(Vector3(cos(a) * 1.16, 1.3, sin(a) * 1.16), Vector3(0.1, 0.22, 0.1), GOLD, M.METALL, 0.6, 0.0, 0, 0.5)
	b.rod(Vector3(0, 2.6, 0), Vector3(0, 0.2, 0), 0.07, 0.09, IRON, M.METALL, 0.3)
	b.blob(Vector3(0, 0.05, 0), Vector3.ONE * 0.3, IRON, M.METALL, 0.4)
	b.ring(Vector3(0, 3.25, 0), 0.24, 0.08, Vector3.BACK, bronze, M.METALL, 0.5)


func m_pendel_birne(b: M) -> void:
	b.chain(Vector3.ZERO, Vector3(0, -5.0, 0), 0.17, IRON)
	b.rod(Vector3(0, -5.0, 0), Vector3(0, -5.5, 0), 0.24, 0.42, Color("#d9a520"), M.METALL, 0.4)
	b.blob(Vector3(0, -6.4, 0), Vector3.ONE * 1.12, Color("#3d4148"), M.METALL, 0.35, 0.03, 5, 1.6)
	b.ring(Vector3(0, -6.4, 0), 1.1, 0.07, Vector3.UP, Color("#d9a520"), M.METALL, 0.4, 40)
	for i in 10:
		var a := TAU * i / 10
		b.blob(Vector3(cos(a) * 1.13, -6.4, sin(a) * 1.13), Vector3.ONE * 0.09, STEEL, M.METALL, 0.5, 0.0, 0, 0.5)


func m_pendel_container(b: M) -> void:
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			b.chain(Vector3(x * 0.2, 0, z * 0.2), Vector3(x * 1.15, -4.7, z * 1.8), 0.1, IRON)
	var c := Color("#b5482c")
	b.box(Vector3(0, -5.95, 0), Vector3(2.3, 2.3, 4.6), c, M.METALL, 0.2, Vector3.ZERO, 0.03)
	for side in [-1.0, 1.0]:
		for i in 14:
			b.box(Vector3(side * 1.17, -5.95, -2.05 + i * 0.315), Vector3(0.08, 2.0, 0.15), c.lightened(0.06), M.METALL, 0.2, Vector3.ZERO, 0.2)
		for i in 6:
			b.box(Vector3(-0.9 + i * 0.36, -5.95, side * 2.32), Vector3(0.17, 2.0, 0.07), c.lightened(0.06), M.METALL, 0.2, Vector3.ZERO, 0.2)
		for y in [-4.8, -7.1]:
			b.box(Vector3(side * 1.15, y, 0), Vector3(0.18, 0.18, 4.75), c.darkened(0.3), M.METALL, 0.3)
			for z in [-1.0, 1.0]:
				b.box(Vector3(side * 1.15, y, z * 2.3), Vector3(0.26, 0.26, 0.26), STEEL.darkened(0.2), M.METALL, 0.4)


## Tor, an dem Pendel und Stampfer hängen. Breite 2 (wird auf die Straße gestreckt), Höhe 9.
func _gantry(b: M, style: int) -> void:
	var beam: Color = [WOOD, Color("#8f8775"), IRON, Color("#5a2f2a")][style]
	var trim: Color = [ROPE, GOLD, Color("#d9a520"), GOLD][style]
	var skin: int = [M.HOLZ, M.FELS, M.METALL, M.HOLZ][style]
	for side in [-1.0, 1.0]:
		var x: float = side * 1.0
		b.box(Vector3(x, 0.35, 0), Vector3(0.24, 0.9, 2.4), beam.darkened(0.2), M.FELS if style != 2 else M.METALL, 0.0, Vector3.ZERO, 0.08)
		for z in [-1.0, 1.0]:
			b.rod(Vector3(x, 0.5, z * 0.95), Vector3(x * 0.985, 9.0, z * 0.28), 0.055 if style != 2 else 0.04, 0.045, beam, skin, 0.0, 12, 0.03)
		for i in 5:
			var y := 1.6 + i * 1.5
			var w := lerpf(0.9, 0.34, i / 4.6)
			b.box(Vector3(x, y, 0), Vector3(0.05, 0.22, w * 2.0), beam.lightened(0.08), skin, 0.0, Vector3.ZERO, 0.1)
			if style == 2 and i < 4:
				b.rod(Vector3(x, y, -w), Vector3(x, y + 1.5, w * 0.85), 0.02, 0.02, trim, M.METALL, 0.3, 7)
		b.box(Vector3(x, 9.0, 0), Vector3(0.16, 0.7, 0.95), trim, M.METALL, 0.5, Vector3.ZERO, 0.15)
	b.box(Vector3(0, 9.1, 0), Vector3(2.12, 0.5, 0.6), beam, skin, 0.0, Vector3.ZERO, 0.1)
	b.box(Vector3(0, 9.42, 0), Vector3(2.24, 0.16, 0.8), trim if style in [1, 3] else beam.lightened(0.1), M.METALL if style == 1 else skin, 0.3 if style == 1 else 0.0)
	b.rod(Vector3(0, 8.95, -0.5), Vector3(0, 8.95, 0.5), 0.045, 0.045, IRON, M.METALL, 0.5, 18)
	for i in 8:
		b.box(Vector3(-0.87 + i * 0.249, 9.1, 0), Vector3(0.018, 0.56, 0.68), trim, M.METALL if style != 0 else M.STOFF, 0.3 if style != 0 else 0.0)


func m_geruest_holz(b: M) -> void: _gantry(b, 0)
func m_geruest_stein(b: M) -> void: _gantry(b, 1)
func m_geruest_stahl(b: M) -> void: _gantry(b, 2)
func m_geruest_tempel(b: M) -> void: _gantry(b, 3)


# --- Stampfer: Unterseite bei y = 0, Schaft nach oben ---

func m_hammer(b: M) -> void:
	b.rod(Vector3(0, 1.9, 0), Vector3(0, 9.0, 0), 0.3, 0.26, IRON, M.METALL, 0.3, 18)
	for i in 5:
		b.ring(Vector3(0, 2.4 + i * 1.1, 0), 0.3, 0.07, Vector3.UP, GOLD, M.METALL, 0.5, 20)
	b.box(Vector3(0, 1.0, 0), Vector3(3.2, 1.9, 2.0), Color("#565b63"), M.METALL, 0.3, Vector3.ZERO, 0.1)
	b.box(Vector3(0, 1.0, 0), Vector3(1.0, 2.1, 2.2), GOLD.darkened(0.2), M.METALL, 0.5, Vector3.ZERO, 0.08)
	for side in [-1.0, 1.0]:
		b.box(Vector3(side * 1.45, 1.0, 0), Vector3(0.35, 2.05, 2.15), Color("#3c4047"), M.METALL, 0.4, Vector3.ZERO, 0.12)
		for z in [-1.0, 1.0]:
			b.blob(Vector3(side * 0.3, 1.7, z * 1.1), Vector3.ONE * 0.1, STEEL, M.METALL, 0.6, 0.0, 0, 0.5)
			b.blob(Vector3(side * 0.3, 0.35, z * 1.1), Vector3.ONE * 0.1, STEEL, M.METALL, 0.6, 0.0, 0, 0.5)
			b.box(Vector3(side * 0.95, 1.0, z * 1.01), Vector3(0.6, 0.14, 0.05), Color("#ff8a2a"), M.LACK, -1.0, Vector3(0, 0, side * 0.6))
			b.box(Vector3(side * 0.95, 1.35, z * 1.01), Vector3(0.6, 0.14, 0.05), Color("#ff8a2a"), M.LACK, -1.0, Vector3(0, 0, -side * 0.6))


func m_steinfaust(b: M) -> void:
	var stone := Color("#87806c")
	b.box(Vector3(0, 5.6, 0), Vector3(1.7, 7.0, 1.7), stone.darkened(0.1), M.FELS, 0.0, Vector3.ZERO, 0.08)
	for i in 4:
		b.box(Vector3(0, 2.6 + i * 1.7, 0), Vector3(1.95, 0.3, 1.95), GOLD.darkened(0.2) if i % 2 == 0 else stone.lightened(0.1), M.METALL if i % 2 == 0 else M.FELS, 0.4 if i % 2 == 0 else 0.0)
	b.box(Vector3(0, 1.2, 0), Vector3(2.7, 2.2, 2.3), stone, M.FELS, 0.0, Vector3.ZERO, 0.2)
	for i in 4:
		for y in 2:
			b.blob(Vector3(-0.98 + i * 0.655, 0.55 + y * 0.85, 1.1), Vector3(0.36, 0.46, 0.42), stone.lightened(0.06), M.FELS, 0.0, 0.08, i + y * 4)
		b.blob(Vector3(-0.98 + i * 0.655, 0.12, 0.55), Vector3(0.34, 0.22, 0.6), stone, M.FELS, 0.0, 0.08, i)
	b.blob(Vector3(1.35, 1.0, 0.5), Vector3(0.45, 0.4, 0.9), stone.lightened(0.04), M.FELS, 0.0, 0.08, 9)
	for i in 6:
		b.blob(Vector3(sin(i * 2.0) * 0.95, 2.5 + i * 0.9, cos(i * 2.0) * 0.95), Vector3(0.4, 0.3, 0.4), Color("#5d7337"), M.MOOS, 0.0, 0.4, i, 0.7)


# --- Schlote und Säulen ---

func _vent(b: M, rock: Color, inner: Color, skin: int, glow: bool) -> void:
	b.lathe([Vector2(1.75, -0.15), Vector2(1.55, 0.06), Vector2(1.2, 0.22), Vector2(0.98, 0.3), Vector2(0.8, 0.2), Vector2(0.7, 0.02)], 38, rock, skin, 0.0, 0.2)
	b.lathe([Vector2(0.78, 0.1), Vector2(0.4, 0.12), Vector2(0.0, 0.1)], 26, inner, M.LACK, -1.0 if glow else 0.6)
	for i in 11:
		var a := TAU * i / 11 + sin(i * 5.0) * 0.2
		b.blob(Vector3(cos(a), 0.05, sin(a)) * Vector3(1.55 + 0.2 * sin(i * 3.0), 1, 1.55 + 0.2 * sin(i * 3.0)), Vector3(0.24, 0.17, 0.2) * (0.8 + 0.5 * fmod(i * 0.618, 1.0)), rock.darkened(0.12), skin, 0.0, 0.3, i, 0.6)
	if glow:
		for i in 7:
			var a := TAU * i / 7 + 0.2
			b.rod(Vector3(cos(a) * 0.95, 0.27, sin(a) * 0.95), Vector3(cos(a + 0.2) * 1.6, 0.06, sin(a + 0.2) * 1.6), 0.035, 0.02, inner, M.LACK, -1.0, 6, 0.3)


func m_schlot_lava(b: M) -> void: _vent(b, Color("#3b3134"), Color("#ff7a1e"), M.FELS, true)
func m_schlot_wasser(b: M) -> void: _vent(b, Color("#8d8a7a"), Color("#7fc4d8"), M.FELS, false)
func m_schlot_schoko(b: M) -> void: _vent(b, Color("#d9a566"), Color("#5a2d18"), M.SAND, false)


func m_schlot_spore(b: M) -> void:
	b.lathe([Vector2(0.5, -0.1), Vector2(0.62, 0.05), Vector2(1.25, 0.12), Vector2(1.6, 0.32), Vector2(1.45, 0.62), Vector2(0.95, 0.8), Vector2(0.5, 0.78), Vector2(0.34, 0.55)], 40, Color("#8a4f9e"), M.MOOS, 0.2, 0.12,
		func(u: float, v: float) -> Color: return Color("#8a4f9e").lerp(Color("#e7c8ee"), 0.8 if fmod(u * 13.0 + v * 5.0, 1.0) < 0.25 and v > 0.4 else 0.0))
	b.lathe([Vector2(0.4, 0.62), Vector2(0.0, 0.5)], 20, Color("#c9ff7a"), M.LACK, -1.0)
	for i in 6:
		var a := TAU * i / 6
		b.rod(Vector3(cos(a) * 1.7, -0.05, sin(a) * 1.7), Vector3(cos(a) * 1.8, 0.4, sin(a) * 1.8), 0.07, 0.05, Color("#e5d8c0"), M.MOOS)
		b.blob(Vector3(cos(a) * 1.8, 0.45, sin(a) * 1.8), Vector3(0.22, 0.13, 0.22), Color("#b06cc4"), M.MOOS, 0.3, 0.0, 0, 0.6)


## Säule aus dem Schlot, 6 m hoch, Fuß im Ursprung. Der Shader lässt die Ballen aufsteigen.
func _column(b: M, tones: Array, gloss: float, skin: int) -> void:
	b.move(9, Vector3.ZERO, 7.0, 0.05)
	b.lathe([Vector2(0.6, 0), Vector2(0.5, 1.2), Vector2(0.55, 3.0), Vector2(0.8, 4.4), Vector2(1.25, 5.2), Vector2(1.3, 5.7), Vector2(0.7, 6.1), Vector2(0, 6.2)], 26, tones[0], skin, gloss, 0.25, func(u: float, v: float) -> Color: return (tones[0] as Color).lerp(tones[1], 0.5 + 0.5 * sin(u * 19.0 + v * 9.0)))
	for i in 26:
		var a := i * 2.4
		var y := fmod(i * 0.618, 1.0)
		b.move(11, Vector3(cos(a) * (0.5 + 0.5 * y), 0.6 + y * 3.0, sin(a) * (0.5 + 0.5 * y)), 5.0 + i % 3, 3.4, i * 0.9)
		b.blob(Vector3(cos(a) * (0.5 + 0.5 * y), 0.6 + y * 3.0, sin(a) * (0.5 + 0.5 * y)), Vector3.ONE * (0.14 + 0.13 * fmod(i * 0.37, 1.0)), tones[i % tones.size()], skin, gloss, 0.3, i, 0.5)


func m_saeule_lava(b: M) -> void: _column(b, [Color("#ff6a14"), Color("#ffc43a"), Color("#4a2620")], -1.0, M.LACK)
func m_saeule_wasser(b: M) -> void: _column(b, [Color("#a9dcea"), Color("#eefaff"), Color("#cfeef6")], 0.8, M.SCHNEE)
func m_saeule_schoko(b: M) -> void: _column(b, [Color("#5e2f18"), Color("#8a4c28"), Color("#f3e2cf")], 0.8, M.SCHNEE)
func m_saeule_spore(b: M) -> void: _column(b, [Color("#a8d860"), Color("#e8ffb0"), Color("#8a4f9e")], 0.1, M.MOOS)


func m_feuerwirbel(b: M) -> void:
	for i in 9:
		var y := i * 0.62
		var r := 0.35 + i * 0.17
		b.move(2, Vector3(sin(i * 0.7) * 0.18, 0, cos(i * 0.9) * 0.18), -7.0 + i * 0.4)
		b.ring(Vector3(sin(i * 0.7) * 0.18, y + 0.3, cos(i * 0.9) * 0.18), r, 0.2 + i * 0.02, Vector3(0.12 * sin(i), 1, 0.12 * cos(i)).normalized(), [Color("#ffcf4a"), Color("#ff8a1e"), Color("#e8450f")][i % 3], M.LACK, -1.0, 28, Vector3(1, 1.6, 1),
			func(u: float, _v: float) -> Color: return ([Color("#ffcf4a"), Color("#ff8a1e"), Color("#e8450f")][i % 3] as Color).darkened(0.55 * absf(sin(u * 9.0))))
		for k in 3:
			var a := TAU * k / 3 + i
			var out := Vector3(cos(a), 0, sin(a))
			b.spike(out * r + Vector3.UP * (y + 0.3), out * (r + 0.35) + Vector3(-out.z, 1.2, out.x) * 0.55 + Vector3.UP * y, 0.13, Color("#ffb52e"), M.LACK, -1.0, 4)
	b.move(2, Vector3.ZERO, -4.0)
	for i in 16:
		var a := i * 2.4
		b.blob(Vector3(cos(a) * (1.0 + i * 0.06), 0.3 + i * 0.33, sin(a) * (1.0 + i * 0.06)), Vector3.ONE * 0.12, Color("#33272a"), M.FELS, 0.0, 0.4, i, 0.4)


## Waagerechter Flammenstoß, 1 lang in x (wird gestreckt).
func m_flammenstoss(b: M) -> void:
	for i in 14:
		var t := (i + 0.5) / 14.0
		b.move(10, Vector3(t, 0, 0), 11.0 + i % 4, 0.22, i * 1.3)
		b.blob(Vector3(t, 0.25 * sin(i * 2.0) * t, 0.3 * cos(i * 2.6) * t), Vector3(0.075, 0.25 + 0.85 * t, 0.25 + 0.85 * t), [Color("#fff0a0"), Color("#ffb52e"), Color("#ff7418"), Color("#d83a10")][mini(int(t * 4.0), 3)], M.LACK, -1.0, 0.35, i, 0.8)


# --- Einzelstücke ---

func m_laserpfosten(b: M) -> void:
	b.lathe([Vector2(0.55, 0), Vector2(0.5, 0.25), Vector2(0.28, 0.4), Vector2(0.24, 2.6), Vector2(0.34, 2.75), Vector2(0.3, 3.0), Vector2(0, 3.05)], 8, Color("#2c2a4a"), M.METALL, 0.5)
	for y: float in [0.7, 1.35, 2.0]:
		b.move(13, Vector3.ZERO, 4.0, 0, y)
		b.ring(Vector3(0, y + 0.18, 0), 0.27, 0.04, Vector3.UP, Color("#39f0ff"), M.LACK, -1.0, 16)
		b.move(0)
		b.blob(Vector3(0, y, 0), Vector3(0.3, 0.13, 0.3), Color("#ff2f8e"), M.LACK, -1.0, 0.0, 0, 0.7)
	b.box(Vector3(0, 3.2, 0), Vector3(0.7, 0.24, 0.4), Color("#ffd83a"), M.LACK, -1.0)


## Strahl, 1 lang in x.
func m_laserstrahl(b: M) -> void:
	for y: float in [0.7, 1.35, 2.0]:
		b.rod(Vector3(0, y, 0), Vector3(1, y, 0), 0.055, 0.055, Color("#ff9ad0"), M.LACK, -1.0, 8)
		b.ring(Vector3(0.5, y, 0), 0.09, 0.035, Vector3.RIGHT, Color("#ff2f8e"), M.LACK, -1.0, 12, Vector3(1, 11.0, 1))


## Drehkreuz vom Rummel: Nabe im Ursprung, drei Arme von 1 Länge (werden gestreckt).
func m_drehkreuz(b: M) -> void:
	b.lathe([Vector2(1.1, 0), Vector2(1.0, 0.3), Vector2(0.55, 0.45), Vector2(0.45, 2.0), Vector2(0.75, 2.3), Vector2(0.7, 2.7), Vector2(0.2, 3.3), Vector2(0, 3.5)], 30, Color("#c22f3a"), M.LACK, 0.7, 0.0,
		func(u: float, v: float) -> Color: return Color("#c22f3a") if int(u * 10.0) % 2 == 0 or v > 0.9 else Color("#f3e6c8"))
	for i in 12:
		var a := TAU * i / 12
		b.move(13, Vector3.ZERO, 5.0, 0, i * PI)
		b.blob(Vector3(cos(a) * 0.76, 2.5, sin(a) * 0.76), Vector3.ONE * 0.09, Color("#ffe27a"), M.LACK, -1.0, 0.0, 0, 0.4)
	b.move(0)
	b.blob(Vector3(0, 3.6, 0), Vector3.ONE * 0.22, GOLD, M.METALL, 0.8)


## Arm mit Gondel, Länge 5 entlang x.
func m_gondelarm(b: M) -> void:
	b.rod(Vector3(0.4, 2.2, 0), Vector3(4.2, 1.7, 0), 0.16, 0.12, Color("#f3e6c8"), M.LACK, 0.5)
	b.rod(Vector3(0.4, 1.5, 0), Vector3(4.2, 1.6, 0), 0.08, 0.08, GOLD, M.METALL, 0.6)
	b.place = Transform3D(Basis.IDENTITY, Vector3(4.6, 0.25, 0))
	b.lathe([Vector2(0.2, 0.0), Vector2(0.7, 0.1), Vector2(0.95, 0.5), Vector2(1.0, 0.95), Vector2(0.92, 1.0), Vector2(0.85, 0.6), Vector2(0.0, 0.35)], 32, Color("#2f7ec2"), M.LACK, 0.8, 0.0,
		func(u: float, _v: float) -> Color: return Color("#2f7ec2") if int(u * 12.0) % 2 == 0 else Color("#f6cf4a"))
	b.rod(Vector3(0, 0.3, 0), Vector3(0, 2.3, 0), 0.07, 0.07, GOLD, M.METALL, 0.6)
	b.lathe([Vector2(1.15, 1.9), Vector2(1.1, 2.0), Vector2(0.0, 2.7)], 24, Color("#c22f3a"), M.STOFF, 0.0, 0.0, func(u: float, _v: float) -> Color: return Color("#c22f3a") if int(u * 12.0) % 2 == 0 else Color("#f3e6c8"))
	b.blob(Vector3(0, 2.75, 0), Vector3.ONE * 0.13, GOLD, M.METALL, 0.7, 0.0, 0, 0.5)


## Zacken, die aus dem Boden stoßen. Oberkante bei 2.6 m.
func _spikes(b: M, tones: Array, gloss: float) -> void:
	for i in 15:
		var a := i * 2.4
		var r := sqrt(i / 15.0) * 1.35
		var foot := Vector3(cos(a) * r, -0.6, sin(a) * r)
		b.spike(foot, foot + Vector3(cos(a) * r * 0.45, 3.2 - r * 1.35 + 0.3 * sin(i * 4.0), sin(a) * r * 0.45), 0.36 - r * 0.1, tones[i % tones.size()], M.KRISTALL, gloss, 5 + i % 2)


func m_stachel_eis(b: M) -> void: _spikes(b, [Color("#bfe6fb"), Color("#8fc8ee"), Color("#e8f8ff")], 0.7)
func m_stachel_kristall(b: M) -> void: _spikes(b, [Color("#b06cf0"), Color("#6fd0f5"), Color("#f07ac8")], 0.8)


func m_riss(b: M) -> void:
	b.lathe([Vector2(1.7, 0.02), Vector2(1.5, 0.1), Vector2(1.25, 0.05), Vector2(0, 0.03)], 26, Color("#5c6a80"), M.FELS, 0.0, 0.35)
	for i in 8:
		var a := TAU * i / 8 + sin(i * 3.0) * 0.3
		b.rod(Vector3(cos(a) * 0.3, 0.06, sin(a) * 0.3), Vector3(cos(a + 0.2) * 1.9, 0.03, sin(a + 0.2) * 1.9), 0.07, 0.02, Color("#26304a"), M.FELS, 0.0, 6, 0.4)


func m_toast_riese(b: M) -> void:
	var crust := Color("#8c5326")
	b.box(Vector3(0, 1.0, 0), Vector3(2.4, 2.2, 0.5), crust, M.SAND, 0.0, Vector3.ZERO, 0.25)
	for side in [-1.0, 1.0]:
		b.blob(Vector3(side * 0.62, 2.1, 0), Vector3(0.68, 0.52, 0.25), crust, M.SAND, 0.0, 0.05, 1)
		b.box(Vector3(0, 1.02, side * 0.06), Vector3(2.12, 1.95, 0.5), Color("#dfb06a"), M.SAND, 0.0, Vector3.ZERO, 0.2)
		b.blob(Vector3(side * 0.55, 2.05, 0), Vector3(0.55, 0.4, 0.29), Color("#dfb06a"), M.SAND, 0.0, 0.05, 2)
	b.blob(Vector3(0.15, 1.35, 0.3), Vector3(0.5, 0.34, 0.09), Color("#f4d24a"), M.SCHNEE, 0.7, 0.15, 3)


func m_toaster(b: M) -> void:
	for z in [-1.0, 1.0]:
		b.box(Vector3(0, 0.08, z * 0.62), Vector3(3.3, 0.34, 0.5), Color("#c9ced4"), M.METALL, 0.9, Vector3.ZERO, 0.4)
	for x in [-1.0, 1.0]:
		b.box(Vector3(x * 1.5, 0.08, 0), Vector3(0.45, 0.36, 1.7), Color("#c0392f"), M.LACK, 0.8, Vector3.ZERO, 0.4)
	b.box(Vector3(0, 0.01, 0), Vector3(2.7, 0.06, 0.8), Color("#ff7a2a"), M.LACK, -1.0)
	for i in 7:
		b.rod(Vector3(-1.2 + i * 0.4, 0.06, -0.4), Vector3(-1.2 + i * 0.4, 0.06, 0.4), 0.03, 0.03, IRON, M.METALL, 0.3, 6)


func m_meteor(b: M) -> void:
	b.blob(Vector3.ZERO, Vector3(1.0, 0.92, 1.05), Color("#4a4048"), M.FELS, 0.0, 0.28, 6, 1.6)
	for i in 10:
		var d := Vector3(sin(i * 2.4), cos(i * 1.7), sin(i * 0.9 + 1.0)).normalized()
		var side := d.cross(Vector3.UP).normalized()
		b.rod(d * 0.98 - side * 0.3, d * 1.0 + side * 0.32 + Vector3.UP * 0.1, 0.05, 0.03, Color("#ff8a2e"), M.LACK, -1.0, 6, 0.3)
	for i in 9:
		var a := TAU * i / 9
		b.spike(Vector3(cos(a) * 0.75, 0.4, sin(a) * 0.75), Vector3(cos(a) * 0.45, 2.2 + 0.7 * sin(i * 3.0), sin(a) * 0.45), 0.3, Color("#ff9a34") if i % 2 else Color("#ffd05a"), M.LACK, -1.0, 5)


func m_kokosnuss(b: M) -> void:
	for i in 3:
		var a := TAU * i / 3
		var at := Vector3(cos(a) * 0.55, 0.05 * i, sin(a) * 0.55)
		b.blob(at, Vector3(0.52, 0.6, 0.52), Color("#6b4526"), M.FELL, 0.1, 0.05, i, 1.0)
		for k in 3:
			var e := TAU * k / 3
			b.blob(at + Vector3(cos(e) * 0.14, 0.54, sin(e) * 0.14), Vector3(0.07, 0.05, 0.07), Color("#2a1a10"), M.FELL, 0.0, 0.0, 0, 0.4)
	for i in 5:
		var a := TAU * i / 5
		b.spike(Vector3(0, 0.6, 0), Vector3(cos(a) * 1.1, 0.95, sin(a) * 1.1), 0.12, Color("#5f8a3a"), M.LAUB, 0.0, 4)


func m_eiszapfen(b: M) -> void:
	for i in 7:
		var a := i * 2.4
		var r := 0.42 * sqrt(i / 7.0) * 1.6
		b.spike(Vector3(cos(a) * r, 1.6, sin(a) * r), Vector3(cos(a) * r * 0.7, -0.9 + r * 1.2, sin(a) * r * 0.7), 0.34 - r * 0.15, Color("#cdeafa") if i % 2 else Color("#a5d5f2"), M.KRISTALL, 0.8, 7)
	b.blob(Vector3(0, 1.65, 0), Vector3(1.0, 0.3, 1.0), Color("#eef6fc"), M.SCHNEE, 0.1, 0.25, 2)


func m_buch_riese(b: M) -> void:
	var leather := Color("#7a2a24")
	for side in [-1.0, 1.0]:
		b.box(Vector3(0, side * 0.33, 0), Vector3(2.2, 0.1, 2.9), leather, M.FELL, 0.25, Vector3.ZERO, 0.3)
		for z in [-1.0, 1.0]:
			b.box(Vector3(0.92, side * 0.35, z * 1.25), Vector3(0.4, 0.13, 0.42), GOLD, M.METALL, 0.7, Vector3.ZERO, 0.3)
		b.ring(Vector3(0, side * 0.39, 0), 0.5, 0.035, Vector3.UP, GOLD, M.METALL, 0.7)
		b.box(Vector3(0, side * 0.39, 0), Vector3(0.36, 0.05, 0.36), GOLD, M.METALL, 0.7, Vector3(0, PI / 4, 0))
	b.box(Vector3(0.06, 0, 0), Vector3(1.98, 0.58, 2.7), Color("#e9dcba"), M.STOFF, 0.0, Vector3.ZERO, 0.05)
	for i in 9:
		b.box(Vector3(0.08, -0.24 + i * 0.06, 0), Vector3(2.0, 0.012, 2.73), Color("#b7a57c"), M.STOFF)
	b.rod(Vector3(-1.05, 0, -1.45), Vector3(-1.05, 0, 1.45), 0.38, 0.38, leather.darkened(0.15), M.FELL, 0.25, 20)
	for z: float in [-0.9, -0.3, 0.3, 0.9]:
		b.ring(Vector3(-1.05, 0, z), 0.38, 0.045, Vector3.BACK, GOLD, M.METALL, 0.7)
	b.box(Vector3(0.3, -0.1, 1.6), Vector3(0.22, 0.02, 0.8), Color("#c23a30"), M.STOFF)


func m_stern_fallend(b: M) -> void:
	b.grid(6, 40, func(u: float, v: float) -> Vector3:
		var a := TAU * u
		var r := 1.0 if int(roundf(u * 40)) % 8 == 0 else lerpf(1.0, 0.5, sin(fmod(u * 5.0, 1.0) * PI))
		var c := PI * (v - 0.5)
		return Vector3(sin(a) * r * cos(c), cos(a) * r * cos(c), sin(c) * 0.32), Color("#ffd447"), M.LACK, 0.8)
	b.ring(Vector3.ZERO, 0.3, 0.05, Vector3.BACK, Color("#fff4b8"), M.LACK, -1.0)
	for i in 7:
		b.spike(Vector3(0.5 * sin(i * 2.4), 0.7, 0.3 * cos(i * 2.4)), Vector3(0.35 * sin(i * 2.4), 3.0 + 0.8 * sin(i * 3.0), 0.2 * cos(i * 2.4)), 0.16, [Color("#7fe0ff"), Color("#ff9ae0"), Color("#fff08a")][i % 3], M.LACK, -1.0, 4)


## Wo gleich etwas einschlägt oder zuschlägt.
func m_warnring(b: M) -> void:
	b.ring(Vector3(0, 0.06, 0), 1.0, 0.05, Vector3.UP, Color("#ff5a2a"), M.LACK, -1.0, 40, Vector3(1, 0.5, 1))
	for i in 4:
		var a := TAU * i / 4
		b.box(Vector3(cos(a) * 0.8, 0.06, sin(a) * 0.8), Vector3(0.36, 0.04, 0.08), Color("#ffb43a"), M.LACK, -1.0, Vector3(0, -a, 0))


## Durchlass neben der Straße, aus dem Rollendes und Laufendes kommt. Öffnung zeigt nach -x.
func _gateway(b: M, frame: Color, trim: Color, skin: int, gloss := 0.0) -> void:
	for i in 11:
		var a := PI * i / 10.0
		var at := Vector3(0, 0.6 + sin(a) * 2.6, cos(a) * 2.6)
		b.box(at, Vector3(1.5, 0.85, 0.75), frame.darkened(0.1 * (i % 2)), skin, gloss, Vector3(-a, 0, 0), 0.12)
	for z in [-1.0, 1.0]:
		b.box(Vector3(0, 0.3, z * 2.6), Vector3(1.7, 1.0, 0.95), frame.darkened(0.15), skin, gloss)
	b.inside = true
	b.grid(8, 20, func(u: float, v: float) -> Vector3:
		var a := PI * u
		return Vector3(0.7 + v * 1.2, 0.3 + sin(a) * 2.35 * (1.0 - v * 0.25), cos(a) * 2.3 * (1.0 - v * 0.25)), Color("#17120f"), M.FELS)
	b.inside = false
	b.box(Vector3(1.7, 1.2, 0), Vector3(0.2, 3.2, 4.4), Color("#0d0a09"), M.STOFF)
	b.box(Vector3(-0.1, 3.55, 0), Vector3(1.75, 0.5, 1.0), trim, M.METALL, 0.5, Vector3.ZERO, 0.2)
	for i in 6:
		b.blob(Vector3(0.3 * sin(i * 2.0), 0.15, -3.2 + i * 0.12 + (6.2 if i % 2 else 0.0)), Vector3(0.5, 0.4, 0.45), frame.darkened(0.2), skin, gloss, 0.3, i, 0.7)


func m_durchlass_stein(b: M) -> void: _gateway(b, Color("#857b6a"), GOLD, M.FELS)
func m_durchlass_holz(b: M) -> void: _gateway(b, WOOD, IRON, M.HOLZ)
func m_durchlass_eis(b: M) -> void: _gateway(b, Color("#b9dcf2"), Color("#e8f6ff"), M.KRISTALL, 0.5)
func m_durchlass_metall(b: M) -> void: _gateway(b, Color("#6a707c"), Color("#d9a520"), M.METALL, 0.3)
func m_durchlass_bunt(b: M) -> void: _gateway(b, Color("#e48ab4"), Color("#fff2dc"), M.SCHNEE, 0.6)


## Windsack am Mast, weht nach +x.
func m_windsack(b: M) -> void:
	b.rod(Vector3.ZERO, Vector3(0, 4.6, 0), 0.09, 0.06, Color("#d9dde2"), M.METALL, 0.5, 12)
	b.blob(Vector3(0, 4.68, 0), Vector3.ONE * 0.12, GOLD, M.METALL, 0.7, 0.0, 0, 0.5)
	b.lathe([Vector2(0.45, 0), Vector2(0.4, 0.16), Vector2(0.12, 0.3), Vector2(0, 0.3)], 16, Color("#8d8a82"), M.FELS)
	b.place = Transform3D(Basis(Vector3.BACK, -PI / 2), Vector3(0.05, 4.3, 0))
	b.move(6, Vector3(0, 4.3, 0), 7.0, 0.07)
	b.lathe([Vector2(0.36, 0.0), Vector2(0.38, 0.1), Vector2(0.31, 0.9), Vector2(0.25, 1.7), Vector2(0.17, 2.4), Vector2(0.12, 2.42), Vector2(0.2, 1.7), Vector2(0.33, 0.1)], 22, Color("#e2562b"), M.STOFF, 0.0, 0.08,
		func(_u: float, v: float) -> Color: return Color("#e2562b") if int(v * 9.0) % 2 == 0 else Color("#f3eee2"))
