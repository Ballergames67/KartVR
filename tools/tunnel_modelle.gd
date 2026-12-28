extends SceneTree
## Baut Portale (tor_*) und Rippen (rippe_*) der Tunnel: godot --headless --path . --xr-mode off -s tools/tunnel_modelle.gd -- ziel=<Ordner für Rohmodelle>
## Danach tools/verfeinern.gd mit nur=tunnel. Halbe Breite 11 m, Außenseite des Portals zeigt nach +Z.

const M := preload("res://tools/modellbau.gd")
const WOOD := Color("#7a5230")
const DARK := Color("#4a3222")
const IRON := Color("#4b4f57")
const STEEL := Color("#8d949c")
const GOLD := Color("#d8a63c")
const ROPE := Color("#b99b68")
const STONE := Color("#8f8b82")

var rng := RandomNumberGenerator.new()


func _initialize() -> void:
	var target := ""
	for word in OS.get_cmdline_user_args():
		if word.begins_with("ziel="):
			target = word.substr(5)
	var pack := ModelPack.new()
	for method in get_script().get_script_method_list():
		var name_: String = method.name
		if not (name_.begins_with("tor_") or name_.begins_with("rippe_") or name_.begins_with("pfeiler_")):
			continue
		for part in [["", 1.0], ["_lod", 0.4]]:
			M.detail = part[1]
			rng.seed = 11
			var b := M.new()
			call(name_, b)
			pack.meshes[name_ + part[0]] = b.mesh()
	ResourceSaver.save(pack, target.path_join("tunnel.res"), ResourceSaver.FLAG_COMPRESS)
	print("gebaut: ", pack.meshes.size())
	quit()


# --- Hilfen entlang des Querschnitts ---

func at(shape: String, t: float, out := 0.0, z := 0.0) -> Vector3:
	var p := Tunnels.outline(shape, t) + Tunnels.outward(shape, t) * out
	return Vector3(p.x, p.y, z)


func lean(shape: String, t: float) -> float:
	return Tunnels.outward(shape, t).angle()


func way(shape: String, t: float) -> Vector3:
	var o := Tunnels.outward(shape, t)
	return Vector3(o.x, o.y, 0)


## Bogen mit rechteckigem, weich gerundetem Querschnitt, der dem Tunnel folgt.
func band(b: M, shape: String, from: float, thick: float, deep: float, z: float, c: Color, skin: int, gloss := 0.0, wobble := 0.0, t0 := 0.0, t1 := 1.0, tint := Callable()) -> void:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.5
	b.grid(maxi(14, roundi(64 * (t1 - t0) * M.detail)), maxi(8, roundi(16 * M.detail)), func(u: float, v: float) -> Vector3:
		var a := TAU * u
		var sx := signf(cos(a)) * pow(absf(cos(a)), 0.35)
		var sz := signf(sin(a)) * pow(absf(sin(a)), 0.35)
		var t := lerpf(t0, t1, v)
		var p := at(shape, t, from + thick * (0.5 + 0.5 * sx), z + deep * 0.5 * sz)
		return p + Vector3(noise.get_noise_3dv(p), noise.get_noise_3dv(p + Vector3(9, 0, 0)), noise.get_noise_3dv(p + Vector3(0, 9, 0))) * wobble, c, skin, gloss, tint)


## Einzelne Steine oder Kästen entlang des Bogens.
func blocks(b: M, shape: String, count: int, from: float, thick: float, deep: float, z: float, tones: Array, skin: int, gloss := 0.0, fill := 0.94, jitter := 0.12) -> void:
	for i in count:
		var t := (i + 0.5) / count
		var tall := at(shape, float(i) / count, from).distance_to(at(shape, float(i + 1) / count, from))
		var more := rng.randf_range(0.0, jitter)
		b.box(at(shape, t, from + (thick + more) / 2.0, z), Vector3(thick + more, tall * fill, deep + rng.randf_range(0.0, jitter)), (tones[i % tones.size()] as Color).lightened(rng.randf_range(0.0, 0.1)), skin, gloss, Vector3(0, 0, lean(shape, t)), 0.1)


func beads(b: M, shape: String, count: int, out: float, z: float, size: float, tones: Array, gloss := -1.0, blink := 0.0) -> void:
	for i in count:
		if blink > 0.0:
			b.move(13, Vector3.ZERO, blink, 0.6, float(i) / 3.0)
		b.blob(at(shape, (i + 0.5) / count, out, z), Vector3.ONE * size, tones[i % tones.size()], M.LACK, gloss, 0.0, 0, 0.45)
	b.move(0)


func torch(b: M, p: Vector3, into: Vector3, tone := Color("#ff9a30")) -> void:
	b.rod(p, p + into * 0.7 + Vector3.UP * 0.5, 0.07, 0.09, IRON, M.METALL, 0.3, 8)
	var tip := p + into * 0.7 + Vector3.UP * 0.5
	b.lathe_at(tip, [Vector2(0.1, 0), Vector2(0.28, 0.25), Vector2(0.24, 0.32)], 10, IRON, M.METALL, 0.3)
	b.move(10, tip, 7.0, 0.16, p.x)
	b.blob(tip + Vector3.UP * 0.55, Vector3(0.22, 0.42, 0.22), tone, M.LACK, -1.0, 0.25, 3, 0.6)
	b.blob(tip + Vector3.UP * 0.45, Vector3(0.12, 0.26, 0.12), Color("#fff0a0"), M.LACK, -1.0, 0.1, 5, 0.4)
	b.move(0)


func lantern(b: M, p: Vector3, tone: Color, size := 1.0) -> void:
	b.move(6, p, 1.3, 0.1, p.x)
	b.rod(p, p + Vector3.DOWN * 0.6 * size, 0.03, 0.03, IRON, M.METALL, 0.2, 5)
	var q := p + Vector3.DOWN * 0.95 * size
	b.blob(q, Vector3(0.2, 0.28, 0.2) * size, tone, M.LACK, -1.0, 0.0, 0, 0.5)
	b.lathe_at(q + Vector3.UP * 0.26 * size, [Vector2(0.32, 0), Vector2(0.1, 0.2), Vector2(0, 0.24)], 8, IRON, M.METALL, 0.3, size)
	b.lathe_at(q - Vector3.UP * 0.36 * size, [Vector2(0.0, 0), Vector2(0.26, 0), Vector2(0.24, 0.1)], 8, IRON, M.METALL, 0.3, size)
	for i in 4:
		var d := Vector3(cos(i * PI / 2 + 0.7), 0, sin(i * PI / 2 + 0.7)) * 0.23 * size
		b.rod(q + d - Vector3.UP * 0.3 * size, q + d + Vector3.UP * 0.3 * size, 0.022, 0.022, IRON, M.METALL, 0.3, 4)
	b.move(0)


func cluster(b: M, p: Vector3, up: Vector3, tones: Array, size: float, count: int, skin := M.KRISTALL, gloss := 0.9) -> void:
	for i in count:
		var d := (up + Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 0.55).normalized()
		var long := size * rng.randf_range(0.5, 1.2)
		b.spike(p - d * 0.25, p + d * long, long * rng.randf_range(0.13, 0.2), tones[i % tones.size()], skin, gloss)


func leaves(b: M, p: Vector3, size: float, tones: Array, count := 5) -> void:
	for i in count:
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * size * 0.7
		b.blob(p + d, Vector3.ONE * size * rng.randf_range(0.45, 0.8), tones[i % tones.size()], M.LAUB, 0.0, 0.5, i + int(p.x * 3), 0.6)


func boulders(b: M, shape: String, count: int, tones: Array, skin: int, low := 1.0, high := 2.3, z := 0.4) -> void:
	for i in count:
		var t := (i + rng.randf_range(0.2, 0.8)) / count
		var s := rng.randf_range(low, high)
		b.blob(at(shape, t, s * 0.72 + 0.1, z + rng.randf_range(-0.5, 0.7)), Vector3(s, s * rng.randf_range(0.7, 1.0), s * 0.9), tones[i % tones.size()], skin, 0.0, 0.32, i * 7, 0.9)


# --- Hohler Baum ---

func tor_baum(b: M) -> void:
	var bark := Color("#5a4029")
	band(b, "rund", -0.1, 1.9, 1.6, 0.2, bark, M.HOLZ, 0.0, 1.1)
	for i in 16:
		var t := 0.02 + i / 15.0 * 0.96
		b.rod(at("rund", t, 0.8, 0.6), at("rund", t + rng.randf_range(-0.05, 0.05), 2.4, 1.4), 0.7, 0.3, bark.lightened(rng.randf() * 0.12), M.HOLZ, 0.0, 10, 0.2)
	for side: float in [-1, 1]:
		for i in 4:
			b.rod(Vector3(side * (11.5 + i * 0.4), 2.6 - i * 0.4, 0.8), Vector3(side * (13.5 + i * 1.3), -0.8, 2.5 + i * 1.2), 0.75, 0.25, bark, M.HOLZ, 0.0, 10, 0.2)
		for i in 4:
			var p := at("rund", 0.12 + i * 0.07 if side > 0 else 0.88 - i * 0.07, 0.4, 1.4)
			b.lathe_at(p, [Vector2(0.1, -0.1), Vector2(0.12, 0.35), Vector2(0.55, 0.4), Vector2(0.4, 0.72), Vector2(0, 0.85)], 12, Color("#ffb055"), M.LACK, -1.0, 1.0 + 0.3 * (i % 2))
	for i in 7:
		leaves(b, at("rund", 0.2 + i * 0.1, 2.4, 0.7), 1.3, [Color("#5f8a34"), Color("#c98a2c"), Color("#7fa03c")])


func rippe_baum(b: M) -> void:
	band(b, "rund", -0.3, 0.7, 0.8, 0.0, Color("#6b4c30"), M.HOLZ, 0.0, 0.8)
	b.rod(at("rund", 0.7, 0.2, -0.5), at("rund", 0.95, -0.2, 2.0), 0.35, 0.2, Color("#5a4029"), M.HOLZ, 0.0, 9, 0.2)
	for i in 6:
		var p := at("rund", 0.1 + i * 0.055 if i < 3 else 0.72 + i * 0.045, -0.1, rng.randf_range(-1, 1))
		b.lathe_at(p, [Vector2(0.07, -0.2), Vector2(0.09, 0.3), Vector2(0.45, 0.34), Vector2(0.3, 0.6), Vector2(0, 0.68)], 10, [Color("#6fe0c8"), Color("#ffb055")][i % 2], M.LACK, -1.0, 0.8 + 0.25 * (i % 3))


# --- Laubengang ---

func _trellis(b: M, z: float, thick: float) -> void:
	band(b, "bogen", 0.0, thick, thick, z, Color("#e8dfcc"), M.HOLZ, 0.2)


func _bloom(b: M, shape: String, count: int, z0: float, z1: float, tones: Array) -> void:
	for i in count:
		var t := clampf(0.06 + (rng.randi() % 9) * 0.11 + rng.randf_range(-0.018, 0.018), 0.02, 0.98)
		leaves(b, at(shape, t, rng.randf_range(0.0, 0.35), rng.randf_range(z0, z1)), 0.75, [Color("#4a8a38"), Color("#6aa848"), Color("#3c7430")], 3)
		b.blob(at(shape, t + 0.01, -0.15, rng.randf_range(z0, z1)), Vector3.ONE * rng.randf_range(0.22, 0.42), tones[i % tones.size()], M.LAUB, 0.0, 0.4, i, 0.5)


func tor_hecke(b: M) -> void:
	_trellis(b, 0.0, 0.5)
	_trellis(b, 0.9, 0.35)
	for side: float in [-1, 1]:
		b.box(Vector3(side * 11.5, 1.2, 0.4), Vector3(1.8, 3.2, 1.9), Color("#d9cfba"), M.FELS, 0.0)
		b.box(Vector3(side * 11.5, 2.95, 0.4), Vector3(2.2, 0.4, 2.3), Color("#efe7d6"), M.FELS, 0.0)
		leaves(b, Vector3(side * 11.5, 3.8, 0.4), 1.1, [Color("#4a8a38"), Color("#ff9cc4"), Color("#6aa848")], 7)
	_bloom(b, "bogen", 46, -0.4, 1.4, [Color("#ff8fbc"), Color("#fff0f6"), Color("#ffc94f")])


func rippe_hecke(b: M) -> void:
	_trellis(b, 0.0, 0.32)
	for i in 9:
		var t := 0.06 + i * 0.11
		b.rod(at("bogen", t, 0.2, -3.6), at("bogen", t, 0.2, 3.6), 0.09, 0.09, Color("#d8cdb6"), M.HOLZ, 0.1, 6)
	_bloom(b, "bogen", 40, -3.5, 3.5, [Color("#ff8fbc"), Color("#fff0f6"), Color("#ffc94f"), Color("#ff6f6f")])


# --- Grotte ---

func tor_grotte(b: M) -> void:
	var tones := [Color("#77796f"), Color("#8f8b7a"), Color("#64695f")]
	boulders(b, "bogen", 22, tones, M.FELS, 1.3, 2.7)
	boulders(b, "bogen", 14, [Color("#5f7d3c"), Color("#77796f")], M.MOOS, 0.6, 1.2, 1.5)
	for i in 9:
		var t := 0.22 + i * 0.07
		b.spike(at("bogen", t, 0.6, 0.6), at("bogen", t, 0.6, 0.8) + Vector3.DOWN * rng.randf_range(1.0, 2.2), 0.3, tones[i % 3], M.FELS, 0.0)
	for i in 5:
		var top := at("bogen", 0.25 + i * 0.12, 1.6, 2.3)
		b.move(6, top, 0.8, 0.05, i)
		for k in 4:
			b.blob(top + Vector3.DOWN * (0.4 + k * 0.6), Vector3(0.25, 0.4, 0.2), Color("#4f8a3c"), M.LAUB, 0.0, 0.4, k, 0.5)
		b.move(0)


func rippe_grotte(b: M) -> void:
	for i in 12:
		var t := rng.randf_range(0.2, 0.8)
		var p := at("bogen", t, 2.4, rng.randf_range(-4, 4))
		b.spike(p, p + Vector3.DOWN * rng.randf_range(2.8, 4.4), rng.randf_range(0.25, 0.5), Color("#85806f"), M.FELS, 0.2, 7)
	for side: float in [0.06, 0.94]:
		cluster(b, at("bogen", side, 0.8, rng.randf_range(-3, 3)), -way("bogen", side) + Vector3.UP, [Color("#4fe8d8"), Color("#38b8d0")], 1.5, 6, M.KRISTALL, -1.0)
		b.blob(at("bogen", side, 0.9, 1.0), Vector3(1.3, 0.9, 1.6), Color("#77796f"), M.FELS, 0.0, 0.35, 4)


# --- Schiffswrack ---

func tor_wrack(b: M) -> void:
	for i in 26:
		var t := (i + 0.5) / 26
		var long := rng.randf_range(0.6, 2.6)
		b.box(at("schiff", t, 0.7, long * 0.5), Vector3(0.28, 1.15, long + 1.0), [WOOD, DARK, Color("#8a6844")][i % 3], M.HOLZ, 0.0, Vector3(rng.randf_range(-0.06, 0.06), 0, lean("schiff", t)))
	band(b, "schiff", 0.0, 1.0, 1.0, -0.3, DARK, M.HOLZ, 0.0, 0.2)
	b.chain(at("schiff", 0.2, 1.0, 1.6), Vector3(13.5, 0.2, 3.0), 0.3, IRON)
	b.ring(Vector3(13.8, 1.4, 3.0), 0.5, 0.14, Vector3.BACK, IRON, M.METALL, 0.3)
	b.rod(Vector3(13.8, 1.0, 3.0), Vector3(13.8, -0.6, 3.0), 0.2, 0.2, IRON, M.METALL, 0.3)
	lantern(b, at("schiff", 0.3, -0.2, 0.6), Color("#ffc860"), 1.6)
	lantern(b, at("schiff", 0.7, -0.2, 0.6), Color("#ffc860"), 1.6)
	b.rod(at("schiff", 0.5, 1.4, 0.2), at("schiff", 0.5, 7.0, 3.4), 0.4, 0.16, WOOD, M.HOLZ, 0.0, 12, 0.05)
	b.move(9, at("schiff", 0.5, 6.0, 3.0), 2.0, 0.15)
	b.grid(10, 12, func(u: float, v: float) -> Vector3: return Vector3((u - 0.5) * 4.6, 14.8 - v * 3.4 - sin(u * PI) * 0.4, 3.1 + 0.35 * sin(u * 7.0 + v * 2.0)), Color("#2a2730"), M.STOFF)
	b.move(0)


func rippe_wrack(b: M) -> void:
	band(b, "schiff", -0.45, 0.75, 0.6, 0.0, Color("#5e4129"), M.HOLZ, 0.0, 0.15)
	lantern(b, at("schiff", 0.42, 0.0, 0.0), Color("#ffc860"), 1.3)
	b.rod(at("schiff", 0.12, 0.2, -1.0), at("schiff", 0.12, 0.2, 1.2), 0.5, 0.5, WOOD, M.HOLZ, 0.0, 14)
	for z: float in [-0.7, 0.9]:
		b.ring(at("schiff", 0.12, 0.2, z), 0.5, 0.05, Vector3.BACK, IRON, M.METALL, 0.3)


# --- Zirkuszelt und Basar ---

func _tent(b: M, tones: Array, pole: Color) -> void:
	band(b, "zelt", 0.0, 0.55, 0.7, 0.0, pole, M.HOLZ, 0.4)
	for i in 22:
		var t := (i + 0.5) / 22
		var o := way("zelt", t)
		b.move(6, at("zelt", t, 0.0, 0.5), 1.6, 0.08, i * 0.4)
		b.blob(at("zelt", t, -0.45, 0.55), Vector3(0.62, 0.62, 0.09), tones[i % tones.size()], M.STOFF, 0.0, 0.0, 0, 0.6)
		b.move(0)
		if i % 2 == 0:
			b.blob(at("zelt", t, 0.3, 0.55) + o * 0.1, Vector3.ONE * 0.17, GOLD, M.LACK, 0.7, 0.0, 0, 0.4)
	for side: float in [-1, 1]:
		b.rod(Vector3(side * 12.2, -0.5, 0.6), Vector3(side * 12.2, 8.6, 0.6), 0.34, 0.26, pole, M.HOLZ, 0.5, 14)
		b.blob(Vector3(side * 12.2, 8.9, 0.6), Vector3.ONE * 0.5, GOLD, M.LACK, 0.8)


func tor_zelt(b: M) -> void:
	_tent(b, [Color("#d23b30"), Color("#fff1d8")], Color("#f0e2c4"))
	beads(b, "zelt", 40, 0.75, 0.35, 0.16, [Color("#ffe27a"), Color("#fff6d0")], -1.0, 2.0)
	b.blob(at("zelt", 0.5, 1.7, 0.4), Vector3(1.6, 1.6, 0.35), Color("#f2be3c"), M.LACK, 0.7)
	for i in 5:
		var a := PI / 2 + TAU * i / 5
		b.spike(at("zelt", 0.5, 1.7, 0.7), at("zelt", 0.5, 1.7, 0.7) + Vector3(cos(a), sin(a), 0) * 1.35, 0.4, Color("#d23b30"), M.LACK, 0.7, 4)


func rippe_zelt(b: M) -> void:
	band(b, "zelt", -0.1, 0.3, 0.3, 0.0, Color("#f0e2c4"), M.HOLZ, 0.4)
	beads(b, "zelt", 30, -0.25, 0.0, 0.15, [Color("#ffe27a"), Color("#ff9a7a"), Color("#8fe0ff")], -1.0, 1.4)
	var top := at("zelt", 0.5, 0.0)
	b.rod(top, top + Vector3.DOWN * 1.6, 0.04, 0.04, IRON, M.METALL, 0.2, 5)
	b.move(2, top + Vector3.DOWN * 2.4, 0.8)
	b.blob(top + Vector3.DOWN * 2.4, Vector3.ONE * 0.85, Color("#cfd8e4"), M.METALL, 1.0, 0.0, 0, 1.0)
	b.move(0)


func tor_basar(b: M) -> void:
	_tent(b, [Color("#c8622c"), Color("#2f8a8c"), Color("#e8b440")], WOOD)
	for side: float in [-1, 1]:
		for i in 3:
			b.lathe_at(Vector3(side * (12.6 + i * 1.3), -0.4, 1.6 + i * 0.5), [Vector2(0.3, 0), Vector2(0.62, 0.6), Vector2(0.5, 1.2), Vector2(0.24, 1.5), Vector2(0.34, 1.75)], 16, [Color("#b0643a"), Color("#2f7f86"), Color("#d0a050")][i], M.LACK, 0.3, 1.0 + 0.2 * i)
	for i in 5:
		lantern(b, at("zelt", 0.3 + i * 0.1, -0.1, 0.3), [Color("#ffb040"), Color("#40d0d8"), Color("#ff6a5a")][i % 3], 1.5)


func rippe_basar(b: M) -> void:
	band(b, "zelt", -0.1, 0.35, 0.35, 0.0, WOOD, M.HOLZ, 0.1)
	for i in 5:
		lantern(b, at("zelt", 0.3 + i * 0.1, -0.1, sin(i * 4.0)), [Color("#ffb040"), Color("#40d0d8"), Color("#ff6a5a"), Color("#b070ff")][i % 4], 1.4)
	for t: float in [0.08, 0.92]:
		b.move(6, at("zelt", t + (0.12 if t < 0.5 else -0.12), -0.3), 0.7, 0.03)
		b.box(at("zelt", t, -0.3) + Vector3.UP * 1.2, Vector3(0.08, 3.4, 2.6), Color("#a8342e"), M.STOFF)
		b.box(at("zelt", t, -0.36) + Vector3.UP * 1.2, Vector3(0.08, 2.8, 2.0), Color("#e0b450"), M.STOFF)
		b.move(0)


# --- Tempel ---

func tor_tempel(b: M) -> void:
	var sand := Color("#c2a26a")
	band(b, "krag", 0.05, 1.4, 1.7, 0.1, sand.darkened(0.22), M.FELS)
	blocks(b, "krag", 26, 0.0, 1.7, 2.2, 0.2, [sand, sand.darkened(0.08), sand.lightened(0.06)], M.FELS)
	b.box(Vector3(0, 12.6, 0.2), Vector3(15.0, 1.5, 2.6), sand.lightened(0.05), M.FELS)
	b.box(Vector3(0, 13.7, 0.2), Vector3(17.0, 0.7, 3.2), sand.darkened(0.05), M.FELS)
	b.blob(Vector3(0, 12.6, 1.6), Vector3(1.1, 1.1, 0.35), GOLD, M.METALL, 0.8)
	for side: float in [-1, 1]:
		b.grid(6, 16, func(u: float, v: float) -> Vector3: return Vector3(side * (1.0 + u * 4.6), 12.75 + sin(u * PI) * 0.35 - v * 0.55 * (1.0 - u * 0.5), 1.62 + 0.08 * sin(v * PI)), GOLD, M.METALL, 0.7)
		# Wächter
		var x := side * 14.2
		b.box(Vector3(x, 0.4, 1.4), Vector3(3.4, 2.0, 3.6), sand.darkened(0.1), M.FELS)
		b.blob(Vector3(x, 2.5, 0.9), Vector3(1.3, 1.3, 1.7), sand, M.FELS, 0.0, 0.06, 1)
		b.blob(Vector3(x, 4.5, 1.6), Vector3(0.95, 1.15, 1.0), sand.lightened(0.05), M.FELS, 0.0, 0.05, 2)
		for ear: float in [-1, 1]:
			b.spike(Vector3(x + ear * 0.55, 5.2, 1.5), Vector3(x + ear * 0.7, 6.9, 1.3), 0.32, sand, M.FELS, 0.0, 5)
			b.blob(Vector3(x + ear * 0.36, 4.7, 2.5), Vector3(0.16, 0.1, 0.08), Color("#50e0ff"), M.LACK, -1.0, 0.0, 0, 0.4)
			b.box(Vector3(x + ear * 0.7, 1.7, 2.7), Vector3(0.7, 0.8, 1.4), sand, M.FELS)
		b.blob(Vector3(x, 4.2, 2.6), Vector3(0.45, 0.38, 0.7), sand.darkened(0.05), M.FELS)


func rippe_tempel(b: M) -> void:
	var sand := Color("#b99862")
	for side: float in [-1, 1]:
		b.lathe_at(Vector3(side * 10.6, -0.3, 0), [Vector2(0.95, 0), Vector2(0.95, 0.4), Vector2(0.68, 0.55), Vector2(0.6, 4.3), Vector2(0.95, 5.0), Vector2(0.98, 5.4)], 18, sand, M.FELS)
		for i in 4:
			b.ring(Vector3(side * 10.6, 0.8 + i * 1.0, 0), 0.66, 0.07, Vector3.UP, [GOLD, Color("#2f86a8")][i % 2], M.LACK, 0.4, 18)
		torch(b, Vector3(side * 9.95, 3.0, 0), Vector3(-side, 0, 0))
	b.box(at("krag", 0.5, 0.3), Vector3(8.4, 0.9, 1.4), sand.darkened(0.08), M.FELS)
	b.blob(at("krag", 0.5, -0.1, 0.72), Vector3(0.7, 0.5, 0.15), Color("#50e0ff"), M.LACK, -1.0, 0.0, 0, 0.6)


# --- Bergwerk ---

func _timber(b: M, thick: float, z: float) -> void:
	for side: float in [-1, 1]:
		b.rod(Vector3(side * 10.6, -0.5, z), Vector3(side * 9.7, 7.0, z), thick, thick * 0.92, WOOD.darkened(0.1), M.HOLZ, 0.0, 14, 0.06)
		b.rod(Vector3(side * 9.9, 4.6, z), Vector3(side * 6.4, 7.6, z), thick * 0.62, thick * 0.62, WOOD, M.HOLZ, 0.0, 10, 0.06)
		b.ring(Vector3(side * 9.75, 6.5, z), thick * 1.02, 0.07, Vector3(side * -0.12, 1, 0).normalized(), IRON, M.METALL, 0.3, 18)
	b.rod(Vector3(-11.0, 7.6, z), Vector3(11.0, 7.6, z), thick, thick, WOOD, M.HOLZ, 0.0, 14, 0.06)


func tor_stollen(b: M) -> void:
	boulders(b, "bogen", 20, [Color("#7d6a55"), Color("#8f7a62"), Color("#6d5c4b")], M.FELS, 1.2, 2.4, -0.4)
	_timber(b, 0.62, 0.8)
	_timber(b, 0.45, -0.8)
	b.box(Vector3(0, 9.5, 1.1), Vector3(9.0, 2.0, 0.3), Color("#8d6238"), M.HOLZ, 0.0, Vector3(0, 0, 0.03))
	for side: float in [-1, 1]:
		b.chain(Vector3(side * 3.8, 10.4, 1.1), Vector3(side * 3.8, 12.0, 0.6), 0.16, IRON)
		b.rod(Vector3(-side * 1.1, 8.8, 1.4), Vector3(side * 1.1, 10.2, 1.4), 0.09, 0.09, DARK, M.HOLZ, 0.0, 8)
		b.spike(Vector3(side * 1.1, 10.2, 1.4), Vector3(side * 0.2, 10.45, 1.4), 0.17, STEEL, M.METALL, 0.6, 4)
		b.spike(Vector3(side * 1.1, 10.2, 1.4), Vector3(side * 1.55, 9.3, 1.4), 0.17, STEEL, M.METALL, 0.6, 4)
		lantern(b, Vector3(side * 7.6, 7.1, 0.9), Color("#ffc45a"), 1.8)


func rippe_stollen(b: M) -> void:
	_timber(b, 0.42, 0.0)
	lantern(b, Vector3(-4.4, 7.3, 0.0), Color("#ffc45a"), 1.5)
	cluster(b, at("bogen", 0.07, 0.9, 2.4), Vector3(-0.8, 0.9, 0), [Color("#ffcf4a"), Color("#ffe08a")], 1.0, 5, M.LACK, 0.9)
	b.rod(Vector3(10.0, 0.2, -2.0), Vector3(10.0, 1.5, -2.0), 0.5, 0.5, WOOD, M.HOLZ, 0.0, 14)


# --- Eis ---

func tor_eis(b: M) -> void:
	boulders(b, "bogen", 20, [Color("#eaf6ff"), Color("#cfe8fa")], M.SCHNEE, 1.2, 2.3)
	for i in 26:
		var t := rng.randf_range(0.02, 0.98)
		cluster(b, at("bogen", t, 1.0, 1.2), way("bogen", t) + Vector3.BACK * 0.5, [Color("#8fd4ff"), Color("#c8eeff"), Color("#6cb8ee")], 2.0, 2)
	for i in 15:
		var t := 0.18 + i * 0.045
		b.spike(at("bogen", t, 0.5, 0.7), at("bogen", t, 0.5, 0.7) + Vector3.DOWN * rng.randf_range(0.9, 2.3), 0.22, Color("#bfe9ff"), M.KRISTALL, 0.9)


func rippe_eis(b: M) -> void:
	for i in 16:
		var t := rng.randf_range(0.18, 0.82)
		var p := at("bogen", t, 1.7, rng.randf_range(-4, 4))
		b.spike(p, p + Vector3.DOWN * rng.randf_range(2.2, 3.7), rng.randf_range(0.16, 0.32), Color("#c4ecff"), M.KRISTALL, 0.9)
	for t: float in [0.05, 0.95]:
		cluster(b, at("bogen", t, 0.9, rng.randf_range(-3, 3)), Vector3.UP - way("bogen", t) * 0.5, [Color("#7ad0ff"), Color("#a8e6ff")], 1.7, 6, M.KRISTALL, -1.0)


# --- Lavaröhre ---

func tor_lava(b: M) -> void:
	var tones := [Color("#39302f"), Color("#4b403d"), Color("#2c2627")]
	for i in 30:
		var t := (i + 0.5) / 30
		var o := way("rund", t)
		b.spike(at("rund", t, 0.1, 0.3), at("rund", t, 0.1, 0.3) + o * rng.randf_range(2.0, 4.6) + Vector3.BACK * rng.randf_range(-0.4, 1.4), rng.randf_range(0.8, 1.2), tones[i % 3], M.FELS, 0.15, 6)
	band(b, "rund", 0.05, 0.35, 0.3, 0.9, Color("#ff7a22"), M.LACK, -1.0, 0.35)
	for i in 7:
		var top := at("rund", 0.28 + i * 0.07, 0.4, 0.9)
		b.blob(top + Vector3.DOWN * 0.7, Vector3(0.14, rng.randf_range(0.5, 1.1), 0.14), Color("#ffa030"), M.LACK, -1.0, 0.1, i, 0.5)


func rippe_lava(b: M) -> void:
	for i in 14:
		var t := rng.randf_range(0.05, 0.95)
		b.spike(at("rund", t, 2.4, rng.randf_range(-4, 4)), at("rund", t, -0.5, rng.randf_range(-4, 4)), rng.randf_range(0.5, 0.9), Color("#3c3231"), M.FELS, 0.1, 6)
	for i in 5:
		var top := at("rund", rng.randf_range(0.3, 0.7), 0.9, rng.randf_range(-4, 4))
		b.move(10, top, 1.5, 0.2, i)
		b.blob(top + Vector3.DOWN * 0.9, Vector3(0.16, 1.0, 0.16), Color("#ff8a28"), M.LACK, -1.0, 0.1, i, 0.5)
		b.move(0)


# --- Gerippe ---

func _ribcage(b: M, z: float, thick: float) -> void:
	var bone := Color("#e2d7ba")
	for side in 2:
		var t0 := 0.0 if side == 0 else 1.0
		for i in 9:
			var a := lerpf(t0, 0.5, i / 9.0)
			var c := lerpf(t0, 0.5, (i + 1) / 9.0)
			var r := thick * lerpf(0.42, 1.0, sin(PI * (0.12 + 0.6 * i / 9.0)))
			b.rod(at("gotik", a, 0.2, z), at("gotik", c, 0.2, z), r, r * 1.04, bone.darkened(0.06 * (i % 2)), M.SCHNEE, 0.1, 12, 0.08)
	var top := at("gotik", 0.5, 0.4, z)
	b.blob(top, Vector3(1.0, 0.9, 1.3) * (thick / 0.5), bone, M.SCHNEE, 0.1, 0.12, 3)
	b.spike(top + Vector3.UP * 0.4, top + Vector3(0, 2.6, 0.7) * (thick / 0.5), 0.4, bone.lightened(0.05), M.SCHNEE, 0.1, 7)


func tor_knochen(b: M) -> void:
	_ribcage(b, 0.0, 0.8)
	var bone := Color("#e2d7ba")
	var h := Vector3(0, 14.6, 1.6)
	b.blob(h, Vector3(2.6, 2.0, 2.4), bone, M.SCHNEE, 0.1, 0.1, 8, 1.3)
	b.blob(h + Vector3(0, -0.7, 2.4), Vector3(1.7, 1.0, 2.2), bone, M.SCHNEE, 0.1, 0.1, 9)
	for side: float in [-1, 1]:
		b.blob(h + Vector3(side * 1.3, 0.3, 1.8), Vector3(0.62, 0.6, 0.5), Color("#241c1a"), M.FELS)
		b.blob(h + Vector3(side * 1.3, 0.3, 2.15), Vector3(0.2, 0.24, 0.2), Color("#ff8a28"), M.LACK, -1.0, 0.0, 0, 0.5)
		b.blob(h + Vector3(side * 0.5, -0.2, 4.35), Vector3(0.2, 0.26, 0.2), Color("#241c1a"), M.FELS, 0.0, 0.0, 0, 0.5)
		b.rod(h + Vector3(side * 1.8, 1.3, -0.4), h + Vector3(side * 4.2, 3.0, -1.6), 0.6, 0.35, bone.darkened(0.15), M.HOLZ, 0.0, 12, 0.08)
		b.spike(h + Vector3(side * 4.1, 2.95, -1.55), h + Vector3(side * 5.4, 5.4, -1.0), 0.36, bone.darkened(0.2), M.HOLZ, 0.0, 9)
		for i in 6:
			b.spike(h + Vector3(side * (1.45 - i * 0.1), -1.35, 1.2 + i * 0.55), h + Vector3(side * (1.5 - i * 0.1), -2.5, 1.3 + i * 0.55), 0.18, Color("#f4eeda"), M.LACK, 0.4, 6)


func rippe_knochen(b: M) -> void:
	_ribcage(b, 0.0, 0.5)
	b.rod(at("gotik", 0.5, 0.5, -2.5), at("gotik", 0.5, 0.5, 2.5), 0.42, 0.42, Color("#d6caa8"), M.SCHNEE, 0.1, 10, 0.2)


# --- Röhren ---

func tor_rohr(b: M) -> void:
	band(b, "sechs", 0.0, 1.5, 1.8, 0.2, Color("#6a7482"), M.METALL, 0.4)
	band(b, "sechs", 1.3, 0.6, 2.4, 0.2, Color("#e0a030"), M.LACK, 0.5)
	band(b, "sechs", -0.05, 0.2, 0.25, 1.1, Color("#ffd890"), M.LACK, -1.0)
	for i in 28:
		b.rod(at("sechs", (i + 0.5) / 28, 0.8, 1.0), at("sechs", (i + 0.5) / 28, 0.8, 1.32), 0.2, 0.17, STEEL, M.METALL, 0.6, 6)
	for side: float in [-1, 1]:
		b.rod(Vector3(side * 14.4, -0.5, 0.2), Vector3(side * 14.4, 8.8, 0.2), 0.42, 0.42, Color("#8a5a38"), M.METALL, 0.5, 14)
		b.rod(Vector3(side * 14.4, 8.8, 0.2), Vector3(side * 9.6, 10.6, 0.2), 0.42, 0.42, Color("#8a5a38"), M.METALL, 0.5, 14)
		b.ring(Vector3(side * 14.4, 3.0, 0.9), 0.75, 0.1, Vector3.BACK, Color("#c8342e"), M.LACK, 0.5, 20)
		b.move(13, Vector3.ZERO, 1.4, 0.7, side)
		b.blob(at("sechs", 0.35 if side > 0 else 0.65, 2.3, 0.4), Vector3.ONE * 0.42, Color("#ff8a30"), M.LACK, -1.0)
		b.move(0)


func rippe_rohr(b: M) -> void:
	band(b, "sechs", -0.25, 0.5, 0.7, 0.0, Color("#727c8a"), M.METALL, 0.4)
	for t: float in [0.3, 0.7]:
		b.box(at("sechs", t, -0.3), Vector3(0.18, 1.5, 0.5), Color("#ffe2a8"), M.LACK, -1.0, Vector3(0, 0, lean("sechs", t)))
	for t: float in [0.14, 0.2]:
		b.rod(at("sechs", t, -0.35, -4), at("sechs", t, -0.35, 4), 0.2, 0.2, Color("#9a6236") if t < 0.17 else Color("#5f7d86"), M.METALL, 0.5, 9)
	b.ring(at("sechs", 0.17, -0.7, 1.4), 0.42, 0.06, Vector3.RIGHT, Color("#c8342e"), M.LACK, 0.5, 16)


func tor_neon(b: M) -> void:
	band(b, "sechs", 0.0, 1.3, 1.4, 0.0, Color("#2b2344"), M.METALL, 0.6)
	for i in 3:
		band(b, "sechs", 0.1 + i * 0.45, 0.16, 0.2, 0.75 + i * 0.05, [Color("#ff3fae"), Color("#40e8ff"), Color("#a45cff")][i], M.LACK, -1.0)
	for side: float in [-1, 1]:
		b.box(Vector3(side * 13.8, 4.2, 0.4), Vector3(1.5, 9.0, 0.6), Color("#1c1730"), M.METALL, 0.5)
		for i in 5:
			b.move(13, Vector3.ZERO, 2.2, 0.8, i * 0.2)
			b.spike(Vector3(side * 13.8 - side * 0.5, 1.2 + i * 1.5, 0.8), Vector3(side * 13.8 + side * -1.1 + side * 1.7, 1.2 + i * 1.5, 0.8), 0.3, Color("#ff3fae") if i % 2 else Color("#40e8ff"), M.LACK, -1.0, 4)
		b.move(0)


func rippe_neon(b: M) -> void:
	band(b, "sechs", -0.12, 0.18, 0.18, 0.0, Color("#40e8ff"), M.LACK, -1.0)
	band(b, "sechs", -0.12, 0.18, 0.18, 0.5, Color("#ff3fae"), M.LACK, -1.0)
	band(b, "sechs", -0.05, 0.25, 0.9, 0.25, Color("#332a50"), M.METALL, 0.5)


# --- Burg ---

func tor_burg(b: M) -> void:
	var tones := [Color("#77737f"), Color("#8b8792"), Color("#6a6673")]
	blocks(b, "gotik", 30, 0.0, 1.5, 1.9, 0.2, tones, M.FELS)
	blocks(b, "gotik", 34, 1.5, 0.6, 1.2, 0.2, [Color("#55525e")], M.FELS)
	for side: float in [-1, 1]:
		b.lathe_at(Vector3(side * 15.0, -1.0, 0.2), [Vector2(2.4, 0), Vector2(2.1, 0.8), Vector2(2.0, 11.0), Vector2(2.5, 11.8), Vector2(2.5, 13.0), Vector2(2.1, 13.0)], 24, Color("#7d7985"), M.PFLASTER)
		b.lathe_at(Vector3(side * 15.0, 12.0, 0.2), [Vector2(2.9, 0), Vector2(1.2, 3.4), Vector2(0.0, 6.4)], 24, Color("#4a4468"), M.FELS)
		for i in 7:
			var a := TAU * i / 7
			b.box(Vector3(side * 15.0 + cos(a) * 2.35, 12.3, 0.2 + sin(a) * 2.35), Vector3(0.6, 0.9, 0.8), tones[i % 3], M.FELS, 0.0, Vector3(0, -a, 0))
		b.box(Vector3(side * 15.0, 7.5, 2.2), Vector3(0.7, 1.9, 0.3), Color("#ffce6a"), M.LACK, -1.0)
		torch(b, Vector3(side * 12.9, 4.2, 1.2), Vector3.BACK)
	b.blob(at("gotik", 0.5, 1.6, 1.4), Vector3(1.0, 1.2, 0.5), Color("#8b8792"), M.FELS, 0.0, 0.2, 4)


func rippe_burg(b: M) -> void:
	band(b, "gotik", -0.35, 0.7, 0.8, 0.0, Color("#6f6b78"), M.FELS)
	b.blob(at("gotik", 0.5, -0.4), Vector3(0.7, 0.5, 0.7), Color("#8b8792"), M.FELS)
	for t: float in [0.15, 0.85]:
		torch(b, at("gotik", t, -0.2), -way("gotik", t))
		var p := at("gotik", t, -0.1, 3.2)
		b.move(6, p + Vector3.UP * 1.6, 0.9, 0.05)
		b.box(p + Vector3.DOWN * 0.2, Vector3(0.08, 3.4, 1.7), Color("#6a2440"), M.STOFF)
		b.box(p + Vector3.DOWN * 0.2 - way("gotik", t) * 0.06, Vector3(0.08, 1.2, 0.8), GOLD, M.STOFF)
		b.move(0)


# --- Kristall ---

func tor_kristall(b: M) -> void:
	boulders(b, "bogen", 18, [Color("#574a78"), Color("#6b5c90")], M.FELS, 1.1, 2.1)
	for i in 24:
		var t := (i + 0.5) / 24
		cluster(b, at("bogen", t, 1.0, 0.9), way("bogen", t) + Vector3.BACK * 0.4, [Color("#b478ff"), Color("#7ad4ff"), Color("#ff8fe0")], rng.randf_range(2.0, 4.2), 3)


func rippe_kristall(b: M) -> void:
	for i in 7:
		var t := [0.04, 0.12, 0.3, 0.5, 0.68, 0.87, 0.96][i] as float
		cluster(b, at("bogen", t, 1.2, rng.randf_range(-3, 3)), -way("bogen", t), [[Color("#c890ff"), Color("#9a5cf0")], [Color("#7ae0ff"), Color("#48a8f0")], [Color("#ff9ae4"), Color("#e060c0")]][i % 3], 2.3, 6, M.KRISTALL, -1.0 if i % 3 == 0 else 0.9)


# --- Container ---

func tor_container(b: M) -> void:
	band(b, "kasten", 0.0, 0.9, 1.0, 0.0, Color("#e0a030"), M.METALL, 0.3)
	for i in 30:
		if i % 2:
			var t := (i + 0.5) / 30
			b.box(at("kasten", t, 0.45, 0.52), Vector3(0.95, 0.72, 0.06), Color("#22242a"), M.LACK, 0.3, Vector3(0, 0, lean("kasten", t)))
	for side: float in [-1, 1]:
		var x := side * 14.6
		b.box(Vector3(x, 1.2, 1.0), Vector3(5.0, 3.6, 6.0), Color("#2f7a4c") if side > 0 else Color("#b84a2c"), M.METALL, 0.2, Vector3.ZERO, 0.03)
		b.box(Vector3(x + 0.4, 4.9, 0.4), Vector3(5.0, 3.6, 6.0), Color("#d08a2c") if side > 0 else Color("#2c5f94"), M.METALL, 0.2, Vector3(0, side * 0.1, 0), 0.03)
		for i in 9:
			for y: float in [1.2, 4.9]:
				b.box(Vector3(x + (i - 4) * 0.54 + (0.4 if y > 2 else 0.0), y, 4.0 if y < 2 else 3.4), Vector3(0.2, 3.2, 0.14), Color("#00000000").lerp(Color("#50545c"), 1.0), M.METALL, 0.2, Vector3(0, 0.0 if y < 2 else side * 0.1, 0))
		b.move(13, Vector3.ZERO, 1.6, 0.8, side)
		b.blob(Vector3(side * 10.4, 9.6, 0.4), Vector3.ONE * 0.45, Color("#ffb020"), M.LACK, -1.0)
		b.move(0)


func rippe_container(b: M) -> void:
	band(b, "kasten", -0.3, 0.5, 0.6, 0.0, Color("#5a6470"), M.METALL, 0.3)
	for x: float in [-5.0, 5.0]:
		b.box(Vector3(x, 7.9, 0), Vector3(2.8, 0.16, 0.5), Color("#fff0c8"), M.LACK, -1.0)


# --- Süßes ---

func tor_zucker(b: M) -> void:
	band(b, "bogen", 0.0, 1.5, 1.5, 0.2, Color("#ffffff"), M.LACK, 0.9, 0.0, 0.0, 1.0,
		func(u: float, v: float) -> Color: return Color("#e8344c") if fmod(v * 22.0 + u, 1.0) < 0.5 else Color("#fff6f2"))
	for i in 18:
		b.blob(at("bogen", (i + 0.5) / 18, 1.9, 0.2), Vector3.ONE * 0.75, [Color("#ff8a3c"), Color("#58c8f0"), Color("#8fd850"), Color("#f7d23c"), Color("#c878e8")][i % 5], M.LACK, 0.9)
	for side: float in [-1, 1]:
		var p := Vector3(side * 14.6, 0, 1.0)
		b.rod(p - Vector3.UP * 0.5, p + Vector3.UP * 6.4, 0.24, 0.24, Color("#fff6f2"), M.LACK, 0.8, 12)
		for i in 5:
			b.ring(p + Vector3.UP * 8.2, 0.3 + i * 0.36, 0.24, Vector3.BACK, [Color("#ff5f9a"), Color("#fff2f6")][i % 2], M.LACK, 0.9, 30)
	b.grid(8, 40, func(u: float, v: float) -> Vector3:
		var t := 0.12 + u * 0.76
		var drip := 0.5 + 0.9 * absf(sin(u * 40.0)) * v
		return at("bogen", t, 1.9 - drip * v * 1.6, 0.98 + 0.25 * sin(v * PI)), Color("#fff4fa"), M.LACK, 0.9)


func rippe_zucker(b: M) -> void:
	band(b, "bogen", -0.3, 0.6, 0.6, 0.0, Color("#ffffff"), M.LACK, 0.9, 0.0, 0.0, 1.0,
		func(u: float, v: float) -> Color: return Color("#e8344c") if fmod(v * 26.0 + u, 1.0) < 0.5 else Color("#fff6f2"))
	for i in 12:
		b.blob(at("bogen", (i + 0.5) / 12, -0.1, 3.0 if i % 2 else -3.0), Vector3(0.5, 0.5, 0.5), [Color("#ffb03c"), Color("#58c8f0"), Color("#8fd850"), Color("#c878e8")][i % 4], M.LACK, -1.0 if i % 3 == 0 else 0.9, 0.0, 0, 0.7)


# --- Bauklötze ---

func tor_klotz(b: M) -> void:
	var tones := [Color("#d8392e"), Color("#2f77c8"), Color("#f0be2c"), Color("#3f9c4a"), Color("#e8e0cc")]
	for side: float in [-1, 1]:
		for i in 3:
			b.box(Vector3(side * 12.4, 0.75 + i * 2.1 - 0.5, 0.3), Vector3(2.6, 2.0, 2.6), tones[(i + (1 if side > 0 else 3)) % 5], M.HOLZ, 0.4, Vector3(0, rng.randf_range(-0.08, 0.08), 0))
		b.rod(Vector3(side * 12.4, 5.9, 0.3), Vector3(side * 12.4, 9.6, 0.3), 1.0, 1.0, tones[2], M.HOLZ, 0.4, 24)
		b.lathe_at(Vector3(side * 12.4, 11.9, 0.3), [Vector2(1.7, 0), Vector2(0.0, 2.8)], 24, tones[0], M.HOLZ, 0.4)
	b.box(Vector3(0, 10.9, 0.3), Vector3(27.5, 2.0, 2.6), tones[3], M.HOLZ, 0.4)
	b.box(Vector3(-4.6, 13.0, 0.3), Vector3(2.4, 2.2, 2.4), tones[1], M.HOLZ, 0.4, Vector3(0, 0.2, 0))
	b.box(Vector3(0, 13.0, 0.3), Vector3(2.4, 2.2, 2.4), tones[0], M.HOLZ, 0.4, Vector3(0, -0.15, 0))
	b.box(Vector3(4.6, 13.0, 0.3), Vector3(2.4, 2.2, 2.4), tones[2], M.HOLZ, 0.4, Vector3(0, 0.1, 0))
	b.spike(Vector3(0, 14.1, 0.3), Vector3(0, 16.6, 0.3), 1.7, tones[1], M.HOLZ, 0.4, 4)


func rippe_klotz(b: M) -> void:
	var tones := [Color("#d8392e"), Color("#2f77c8"), Color("#f0be2c"), Color("#3f9c4a")]
	for side: float in [-1, 1]:
		b.box(Vector3(side * 10.9, 2.1, 0), Vector3(0.8, 4.9, 1.6), tones[0], M.HOLZ, 0.4)
		b.box(Vector3(side * 9.7, 4.6, 0), Vector3(3.2, 0.8, 1.6), tones[1], M.HOLZ, 0.4)
		b.box(Vector3(side * 8.2, 6.2, 0), Vector3(0.8, 2.4, 1.6), tones[2], M.HOLZ, 0.4)
		b.box(Vector3(side * 6.9, 7.4, 0), Vector3(3.2, 0.8, 1.6), tones[3], M.HOLZ, 0.4)
		b.box(Vector3(side * 5.4, 8.8, 0), Vector3(0.8, 2.0, 1.6), tones[0], M.HOLZ, 0.4)
	b.box(Vector3(0, 9.7, 0), Vector3(11.4, 0.8, 1.6), tones[1], M.HOLZ, 0.4)
	for i in 3:
		b.blob(Vector3(-3 + i * 3, 9.2, 0), Vector3.ONE * 0.35, Color("#fff0c0"), M.LACK, -1.0, 0.0, 0, 0.6)


# --- Frühstück ---

func tor_brot(b: M) -> void:
	var crust := Color("#b8702e")
	band(b, "rund", 0.0, 2.2, 1.6, 0.1, crust, M.SAND, 0.15, 0.7)
	band(b, "rund", 0.3, 1.2, 0.5, 0.85, Color("#f2dca8"), M.SAND, 0.0, 0.35)
	for i in 60:
		var t := rng.randf_range(0.06, 0.94)
		b.blob(at("rund", t, rng.randf_range(1.3, 2.3), rng.randf_range(-0.2, 0.8)), Vector3(0.17, 0.1, 0.1), Color("#fff2d0") if i % 3 else Color("#3a2c22"), M.LACK, 0.2, 0.0, 0, 0.35)
	for i in 7:
		var p := at("rund", 0.27 + i * 0.075, 0.9, 1.1)
		b.blob(p + Vector3.DOWN * rng.randf_range(0.2, 1.0), Vector3(0.45, rng.randf_range(0.8, 1.6), 0.3), Color("#e8a020"), M.LACK, 0.95, 0.1, i, 0.8)


func rippe_brot(b: M) -> void:
	for i in 12:
		var t := rng.randf_range(0.05, 0.95)
		b.ring(at("rund", t, 0.25, rng.randf_range(-4, 4)), rng.randf_range(0.4, 0.9), 0.2, way("rund", t), Color("#dcb878"), M.SAND, 0.0, 16)
	for i in 5:
		var p := at("rund", 0.3 + i * 0.1, 0.3, rng.randf_range(-3, 3))
		b.blob(p + Vector3.DOWN * 0.5, Vector3(0.3, 0.9, 0.3), Color("#ffb52a"), M.LACK, -1.0 if i % 2 else 0.95, 0.1, i, 0.6)


# --- Bücher ---

func _book(b: M, p: Vector3, size: Vector3, turn: Vector3, tone: Color) -> void:
	var before := b.place
	b.place = before * Transform3D(Basis.from_euler(turn), p)
	b.box(Vector3.ZERO, size * Vector3(0.94, 0.84, 0.94), Color("#efe2c0"), M.STOFF, 0.0, Vector3.ZERO, 0.02)
	for s: float in [-1, 1]:
		b.box(Vector3(0, s * size.y * 0.46, 0), Vector3(size.x, size.y * 0.1, size.z), tone, M.FELL, 0.3, Vector3.ZERO, 0.02)
	b.box(Vector3(0, 0, size.z * 0.49), Vector3(size.x, size.y, size.z * 0.06), tone, M.FELL, 0.3, Vector3.ZERO, 0.05)
	for s: float in [-0.3, 0.3]:
		b.box(Vector3(s * size.x, 0, size.z * 0.52), Vector3(size.x * 0.05, size.y * 1.02, size.z * 0.05), GOLD, M.METALL, 0.7)
	b.place = before


func tor_buch(b: M) -> void:
	var tones := [Color("#8c2c30"), Color("#2c4a7c"), Color("#2f6a48"), Color("#7a4a86"), Color("#b07830")]
	for side: float in [-1, 1]:
		var y := -0.4
		for i in 7:
			var tall := rng.randf_range(1.1, 1.6)
			_book(b, Vector3(side * (13.2 + rng.randf_range(-0.3, 0.3)), y + tall / 2, 0.2), Vector3(4.2, tall, 3.0), Vector3(0, rng.randf_range(-0.12, 0.12), 0), tones[(i + (2 if side > 0 else 0)) % 5])
			y += tall
	_book(b, Vector3(0, 10.4, 0.2), Vector3(30.0, 1.9, 3.4), Vector3.ZERO, tones[0])
	_book(b, Vector3(-3, 12.2, 0.2), Vector3(13.0, 1.6, 3.0), Vector3(0, 0.06, 0.0), tones[1])
	for side: float in [-1, 1]:
		b.rod(Vector3(side * 8.6, 11.3, 1.0), Vector3(side * 8.6, 12.6, 1.0), 0.36, 0.34, Color("#f0e6cc"), M.LACK, 0.4, 12)
		b.move(10, Vector3(side * 8.6, 12.7, 1.0), 6.0, 0.15)
		b.blob(Vector3(side * 8.6, 13.1, 1.0), Vector3(0.18, 0.42, 0.18), Color("#ffb040"), M.LACK, -1.0, 0.1, 0, 0.5)
		b.move(0)


func rippe_buch(b: M) -> void:
	var tones := [Color("#8c2c30"), Color("#2c4a7c"), Color("#2f6a48"), Color("#7a4a86"), Color("#b07830"), Color("#c8b48c")]
	for side: float in [-1, 1]:
		b.box(Vector3(side * 10.8, 3.6, 0), Vector3(0.7, 8.0, 0.4), Color("#5a3420"), M.HOLZ, 0.2)
		for shelf in 3:
			b.box(Vector3(side * 10.7, 0.6 + shelf * 2.4, 0), Vector3(0.8, 0.16, 6.8), Color("#5a3420"), M.HOLZ, 0.2)
			var z := -3.2
			while z < 3.1:
				var w := rng.randf_range(0.28, 0.6)
				var h := rng.randf_range(1.4, 2.0)
				b.box(Vector3(side * 10.7, 0.7 + shelf * 2.4 + h / 2, z + w / 2), Vector3(0.7, h, w * 0.94), tones[rng.randi() % 6], M.FELL, 0.3, Vector3.ZERO, 0.08)
				z += w
	lantern(b, Vector3(0, 8.4, 0), Color("#ffd078"), 1.8)


# --- Glasröhre ---

func tor_glas(b: M) -> void:
	band(b, "bogen", 0.0, 1.0, 1.1, 0.0, Color("#dfe8f2"), M.LACK, 0.9)
	band(b, "bogen", 0.2, 0.5, 0.3, 0.55, Color("#58e0ff"), M.LACK, -1.0)
	beads(b, "bogen", 16, 1.15, 0.0, 0.32, [GOLD], 0.9)
	for side: float in [-1, 1]:
		b.lathe_at(Vector3(side * 12.0, -0.6, 0), [Vector2(1.5, 0), Vector2(1.5, 0.8), Vector2(0.9, 1.3), Vector2(0.75, 2.6), Vector2(0, 2.9)], 20, Color("#cfd8e6"), M.LACK, 0.8)
		b.blob(Vector3(side * 12.0, 3.0, 0), Vector3.ONE * 0.75, Color("#8fecff"), M.LACK, -1.0)


func rippe_glas(b: M) -> void:
	band(b, "bogen", -0.05, 0.36, 0.42, 0.0, Color("#dfe8f2"), M.LACK, 0.9)
	band(b, "bogen", -0.16, 0.12, 0.14, 0.0, Color("#58e0ff"), M.LACK, -1.0)
	for i in 5:
		var t := 0.1 + i * 0.2
		b.rod(at("bogen", t, 0.12, -3.6), at("bogen", t, 0.12, 3.6), 0.09, 0.09, Color("#c8d2e0"), M.LACK, 0.8, 6)


# --- Pfeiler unter Brücken und Wendeln: Oberkante im Ursprung, 30 m tief ---

func pfeiler_stein(b: M) -> void:
	var stone := Color("#8d8880")
	b.box(Vector3(0, -0.4, 0), Vector3(2.4, 0.8, 2.4), stone.lightened(0.08), M.FELS)
	b.lathe_at(Vector3(0, -30, 0), [Vector2(1.5, 0), Vector2(1.0, 14), Vector2(0.86, 28.2), Vector2(1.25, 29.3)], 20, stone, M.PFLASTER)
	for y: float in [-2.6, -9.0, -16.0]:
		b.ring(Vector3(0, y, 0), 0.95, 0.16, Vector3.UP, stone.darkened(0.12), M.FELS, 0.0, 20)


func pfeiler_holz(b: M) -> void:
	for x: float in [-0.7, 0.7]:
		b.rod(Vector3(x * 1.6, -30, 0), Vector3(x, 0, 0), 0.34, 0.28, WOOD, M.HOLZ, 0.0, 12, 0.05)
	for i in 7:
		var y := -1.0 - i * 4.0
		b.rod(Vector3(-1.1, y, 0), Vector3(1.1, y, 0), 0.17, 0.17, DARK, M.HOLZ, 0.0, 9, 0.05)
		b.rod(Vector3(-0.8, y - 0.3, 0.1), Vector3(0.9, y - 3.7, 0.1), 0.13, 0.13, WOOD.lightened(0.06), M.HOLZ, 0.0, 8, 0.05)
		b.ring(Vector3(0.75, y, 0), 0.32, 0.05, Vector3.UP, ROPE, M.STOFF, 0.0, 12)


func pfeiler_stahl(b: M) -> void:
	b.box(Vector3(0, -0.3, 0), Vector3(2.2, 0.6, 1.4), STEEL, M.METALL, 0.4)
	for x: float in [-0.65, 0.65]:
		b.box(Vector3(x, -15, 0), Vector3(0.36, 30, 0.7), Color("#5c6672"), M.METALL, 0.3)
	for i in 8:
		var y := -1.2 - i * 3.6
		b.rod(Vector3(-0.6, y, 0), Vector3(0.6, y - 3.2, 0), 0.1, 0.1, Color("#727c88"), M.METALL, 0.4, 7)
		b.rod(Vector3(0.6, y, 0), Vector3(-0.6, y - 3.2, 0), 0.1, 0.1, Color("#727c88"), M.METALL, 0.4, 7)
	b.blob(Vector3(0, -0.9, 0.75), Vector3(0.3, 0.16, 0.12), Color("#ffd890"), M.LACK, -1.0, 0.0, 0, 0.5)


func pfeiler_bunt(b: M) -> void:
	b.grid(90, maxi(8, roundi(18 * M.detail)), func(u: float, v: float) -> Vector3: return Vector3(cos(u * TAU) * 0.75, -v * 30.0, sin(u * TAU) * 0.75), Color.WHITE, M.LACK, 0.9,
		func(u: float, v: float) -> Color: return Color("#e8344c") if fmod(v * 14.0 + u, 1.0) < 0.5 else Color("#fff6f2"))
	b.blob(Vector3(0, -0.3, 0), Vector3(1.3, 0.6, 1.3), Color("#fff4fa"), M.LACK, 0.9)
