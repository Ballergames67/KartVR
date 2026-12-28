extends SceneTree
## Bausatz für alle Bäume, Büsche und größeren Pflanzen. Schreibt je Strecke eine fertige Packung models/baum_<strecke>.res:
##   godot --headless --path . --xr-mode off -s tools/baum_modelle.gd -- [nur=herbstwald,sonnenwiese]
## Oberfläche und Verdeckung legt der Bausatz selbst an, tools/verfeinern.gd ist hier nicht nötig.
##
## Ein Baum besteht aus:
## - rohr(): Stamm und Äste mit Wurzelansatz und Rindenrillen
## - krone(): Laubballen, dunkler Kern, darauf viele kleine Blätter. Sie zeigen nach außen und sind deshalb nur einseitig,
##   die Normalen kommen aus der Kronenform, damit das Laub wie ein Volumen beleuchtet wird.
## - nadelbaum(): Quirle aus überhängenden Zweigen mit Nadelbüscheln, auf Wunsch mit Schnee
## - wedel(): gefiederte, gebogene Blätter für Palmen und Farne
## Die Fernfassung (_lod) entsteht aus demselben Aufruf mit ferne = true: gleiche Form, weniger und größere Blätter.

const M := preload("res://tools/modellbau.gd")

const PACKUNGEN := {
	herbstwald = ["ahorn_rot", "ahorn_gelb", "busch_herbst"],
	sonnenwiese = ["oak", "birch", "bush", "sunflower", "grass"],
	kirschhain = ["kirsche", "bambus", "azalee"],
	frostgipfel = ["schneetanne", "schneetanne2"],
	adlerhorst = ["bergtanne", "edelweiss", "enzian"],
	polarlicht = ["nachttanne", "leuchtblume"],
	winterdorf = ["weihnachtsbaum"],
	palmenbucht = ["palm", "palm2", "strandgras"],
	wasserfall = ["weide", "farn", "schilf"],
	dschungeltempel = ["urwaldriese", "bananenstaude", "riesenblume", "fleischfresser"],
	dinotal = ["urfarn", "araukarie"],
	tulpenmuehlen = ["pappel", "tulpen_rot", "tulpen_gelb", "tulpen_pink", "tulpen_lila", "riesentulpe_rot", "riesentulpe_gelb", "riesentulpe_pink"],
	goldmine = ["kiefer"],
	wolkenkloster = ["wolkenbaum"],
	klippen = ["windbaum", "ginster", "heide"],
	aschewald = ["aschebaum", "aschebaum2", "feuerblume"],
	geisterschloss = ["spukbaum"],
	drachenhort = ["dornbusch"],
	bonbontal = ["zuckerbaum"],
	neonstadt = ["neonpalme"],
	pilzwald = ["gluehfarn"],
	kaktuscanyon = ["kaktus", "kugelkaktus", "steppengras", "rollbusch"],
	korallenriff = ["seetang"],
	hochhausdaecher = ["dachgarten"],
}
## Wie stark ein Modell im Wind schwankt, sonst 0.022.
const WIND := {bergtanne = 0.012, schneetanne = 0.012, schneetanne2 = 0.012, nachttanne = 0.012, weihnachtsbaum = 0.01, bambus = 0.03, farn = 0.04, aschebaum = 0.005, aschebaum2 = 0.005,
	spukbaum = 0.006, dornbusch = 0.0, neonpalme = 0.0, gluehfarn = 0.0, sunflower = 0.04, grass = 0.04, schilf = 0.04, heide = 0.02, strandgras = 0.05, steppengras = 0.03, leuchtblume = 0.03, edelweiss = 0.04, enzian = 0.04,
	feuerblume = 0.03, tulpen_rot = 0.05, tulpen_gelb = 0.05, tulpen_pink = 0.05, tulpen_lila = 0.05, riesentulpe_rot = 0.02, riesentulpe_gelb = 0.02, riesentulpe_pink = 0.02, seetang = 0.05,
	kaktus = 0.0, kugelkaktus = 0.0, rollbusch = 0.0, riesenblume = 0.0, fleischfresser = 0.0, dachgarten = 0.0}

const RINDE := Color("#6b4a33")
const LAUB := 3.0
## Blätter nehmen die faserige Oberfläche: feine Adern, und sie ist rau genug, dass der Himmel sich am Kronenrand nicht grau spiegelt.
const BLATTWERK := 6.0
const HOLZ := 2.0

var P := PackedVector3Array()
var N := PackedVector3Array()
var C := PackedColorArray()
var U := PackedVector2Array()
var I := PackedInt32Array()
var zug_a := PackedFloat32Array()
var zug_b := PackedFloat32Array()
var bewegt := false
## Bewegung für das, was danach gebaut wird, siehe M.move().
var zug := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var ferne := false
## Enden der Zweige beim Nadelbaum, dort hängt der Schmuck.
var enden_zweige: Array[Vector3] = []
var rng := RandomNumberGenerator.new()
var rausch := FastNoiseLite.new()


func _initialize() -> void:
	var nur: Array = []
	for word in OS.get_cmdline_user_args():
		if word.begins_with("nur="):
			nur = Array(word.substr(4).split(","))
	rausch.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	rausch.fractal_octaves = 2
	for strecke: String in PACKUNGEN:
		if not nur.is_empty() and not strecke in nur:
			continue
		var pack := ModelPack.new()
		var line := ""
		for kind: String in PACKUNGEN[strecke]:
			for fern in [false, true]:
				var mesh := baue(kind, fern)
				pack.meshes[kind + ("_lod" if fern else "")] = mesh
				line += "%s%d" % [" / " if fern else "  %s " % kind, mesh.surface_get_array_index_len(0) / 3]
			var box := pack.meshes[kind].get_aabb()
			line += " (%.1f %.1f %.1f)" % [box.size.x, box.end.y, box.size.z]
		pack.set_meta("fein", 1)
		var failed := ResourceSaver.save(pack, "res://models/baum_%s.res" % strecke, ResourceSaver.FLAG_COMPRESS)
		print(strecke, ":", line, " FEHLER" if failed else "")
	quit()


func baue(kind: String, fern: bool) -> ArrayMesh:
	for a in [P, N, C, U, I, zug_a, zug_b]:
		a.clear()
	bewegt = false
	zug = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	ferne = fern
	enden_zweige.clear()
	rng.seed = hash(kind)
	rausch.seed = hash(kind) % 9999
	M.detail = 0.4 if fern else 1.0
	call("b_" + kind)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = P
	arrays[Mesh.ARRAY_NORMAL] = N
	arrays[Mesh.ARRAY_COLOR] = C
	arrays[Mesh.ARRAY_TEX_UV] = U
	arrays[Mesh.ARRAY_INDEX] = I
	var flags := Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES
	if bewegt:
		arrays[Mesh.ARRAY_CUSTOM0] = zug_a
		arrays[Mesh.ARRAY_CUSTOM1] = zug_b
		flags = Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
	m.resource_name = kind + ("_lod" if fern else "")
	m.set_meta("sway", WIND.get(kind, 0.022))
	m.set_meta("face", false)
	m.set_meta("float", false)
	m.set_meta("anim", bewegt)
	return m


# --- Grundbausteine ---

func pkt(p: Vector3, n: Vector3, c: Color, haut: float, dunkel := 0.0) -> int:
	P.append(p)
	N.append(n.normalized())
	C.append(Color(minf(c.r, 1.0), minf(c.g, 1.0), minf(c.b, 1.0), c.a))
	U.append(Vector2(haut + 1.0, clampf(dunkel, 0.0, 0.9)))
	zug_a.append_array(PackedFloat32Array(zug.slice(0, 4)))
	zug_b.append_array(PackedFloat32Array(zug.slice(4, 8)))
	return P.size() - 1


## Dreieck, dessen Vorderseite nach vorn schaut.
func eck(a: int, b: int, c: int, vorn: Vector3) -> void:
	if (P[c] - P[a]).cross(P[b] - P[a]).dot(vorn) < 0.0:
		I.append_array([a, c, b])
	else:
		I.append_array([a, b, c])


func ton(c: Color, hell: float) -> Color:
	return Color(c.r * hell, c.g * hell, c.b * hell, c.a)


func zufall(von: float, bis: float) -> float:
	return rng.randf_range(von, bis)


## Teile aus dem Modellbau übernehmen, mit fester Verdeckung.
func dazu(b: M, dunkel := 0.1) -> void:
	var start := P.size()
	for i in b.points.size():
		pkt(b.points[i], b.normals[i], b.colors[i], b.uvs[i].x - 1.0, dunkel + maxf(-b.normals[i].y, 0.0) * 0.25)
	for t in range(0, b.corners.size(), 3):
		eck(start + b.corners[t], start + b.corners[t + 1], start + b.corners[t + 2], b.normals[b.corners[t]] + b.normals[b.corners[t + 1]] + b.normals[b.corners[t + 2]])


## Blatt als gefaltete Raute (zwei Dreiecke). weg = Mittelrippe mit Länge, oben = wohin die Blattfläche zeigt, n = weiche Normale.
func blatt(fuss: Vector3, weg: Vector3, oben: Vector3, breit: float, n: Vector3, c: Color, dunkel := 0.0, beide := false, haut := LAUB, falte := 0.3, bauch := 0.42) -> void:
	var quer := weg.cross(oben).normalized() * breit
	var mitte := fuss + weg * bauch + oben.normalized() * breit * falte
	var a := pkt(fuss, n, ton(c, 0.62), haut, dunkel + 0.3)
	var l := pkt(mitte + quer, n + quer.normalized() * 0.35, c, haut, dunkel)
	var s := pkt(fuss + weg, n, ton(c, 1.14), haut, dunkel * 0.6)
	var r := pkt(mitte - quer, n - quer.normalized() * 0.35, ton(c, 0.93), haut, dunkel)
	eck(a, l, s, oben)
	eck(a, s, r, oben)
	if beide:
		_rueck([a, l, s, r], oben)


## Spitzes Blatt oder Nadel aus einem Dreieck.
func spitze(fuss: Vector3, weg: Vector3, oben: Vector3, breit: float, n: Vector3, c: Color, dunkel := 0.0, beide := false, haut := LAUB) -> void:
	var quer := weg.cross(oben).normalized() * breit
	var a := pkt(fuss + quer, n + quer.normalized() * 0.2, ton(c, 0.72), haut, dunkel + 0.22)
	var b := pkt(fuss - quer, n - quer.normalized() * 0.2, ton(c, 0.66), haut, dunkel + 0.22)
	var s := pkt(fuss + weg, n, ton(c, 1.14), haut, dunkel * 0.6)
	eck(a, b, s, oben)
	if beide:
		_rueck([a, b, s], oben)


## Rückseite eines Blattes: eigene Ecken, deren Normale zum Betrachter zeigt, sonst spiegelt sich der Himmel grau darin.
## Etwas heller und gelber, weil Licht durchscheint.
func _rueck(vorn: Array, oben: Vector3) -> void:
	var neu := PackedInt32Array()
	for i: int in vorn:
		var c := C[i]
		neu.append(pkt(P[i], N[i] * 0.25 - oben.normalized() * 0.9, Color(c.r * 1.12, c.g * 1.08, c.b * 0.88, c.a), U[i].x - 1.0, U[i].y * 0.6))
	eck(neu[0], neu[1], neu[2], -oben)
	if neu.size() > 3:
		eck(neu[0], neu[2], neu[3], -oben)


## Weiche Kurve durch vier Stützpunkte (Bezier). fuss > 1 legt mehr Ringe nach unten, dort sitzen die Wurzeln.
static func kurve(a: Vector3, b: Vector3, c: Vector3, d: Vector3, teile: int, fuss := 1.0) -> PackedVector3Array:
	var weg := PackedVector3Array()
	for i in teile + 1:
		weg.append(a.bezier_interpolate(b, c, d, pow(float(i) / teile, fuss)))
	return weg


## Stamm oder Ast entlang weg, unten dick, oben duenn. wahl:
##  seiten, farbe, hell (Grate), haut, rillen (Tiefe), wurzeln (Zahl), ansatz (wie weit die Wurzeln ausladen), fusshoehe, drehung,
##  moos (Farbe, wächst auf einer Seite), ringe (Abstand der Palmringe), flecken (Farbe, Birke), gamma (Verjüngung)
func rohr(weg: PackedVector3Array, dick: float, duenn: float, wahl := {}) -> void:
	var seiten: int = wahl.get("seiten", 12)
	if ferne:
		seiten = clampi(seiten / 2, 3, 6)
	var reihen := weg.size()
	var farbe: Color = wahl.get("farbe", RINDE)
	var hell: Color = wahl.get("hell", farbe.lightened(0.22))
	var haut: float = wahl.get("haut", HOLZ)
	var rillen: float = 0.0 if ferne else wahl.get("rillen", 0.09)
	var wurzeln: int = wahl.get("wurzeln", 0)
	var ansatz: float = wahl.get("ansatz", 1.9)
	var fusshoch: float = wahl.get("fusshoehe", 0.55)
	var dreh: float = wahl.get("drehung", 0.25)
	var schatten: float = wahl.get("schatten", 0.0)
	var phase := zufall(0.0, TAU)
	var vorher := (weg[1] - weg[0]).normalized()
	var u := vorher.cross(Vector3.FORWARD if absf(vorher.z) < 0.8 else Vector3.RIGHT).normalized()
	var start := P.size()
	var orte := PackedVector3Array()
	var farben := PackedColorArray()
	var dunkel := PackedFloat32Array()
	for r in reihen:
		var t := float(r) / (reihen - 1)
		var d := (weg[mini(r + 1, reihen - 1)] - weg[maxi(r - 1, 0)]).normalized()
		u = (u - d * u.dot(d)).normalized()
		var v := d.cross(u)
		var radius := lerpf(dick, duenn, pow(t, wahl.get("gamma", 0.85)))
		if wahl.has("ringe"):
			radius *= 1.0 + wahl.get("ringtiefe", 0.17) * (1.0 if r % 2 == 1 else -0.35)
		if wahl.has("kuppe"):
			var rest := weg[r].distance_to(weg[-1])
			if rest < wahl.kuppe:
				radius *= sqrt(maxf(1.0 - pow(1.0 - rest / wahl.kuppe, 2.0), 0.0004))
		if wahl.has("kugelig"):
			radius *= sqrt(maxf(1.0 - pow(absf((weg[r].y - weg[0].y) / (weg[-1].y - weg[0].y) * 1.7 - 0.7), 2.4), 0.0004))
		var hoch := maxf(weg[r].y - maxf(weg[0].y, 0.0), 0.0)
		for k in seiten:
			var a := TAU * k / seiten + hoch * dreh
			var grat := rausch.get_noise_3d(cos(a) * 30.0, sin(a) * 30.0, hoch * 14.0)
			var zacke := (1.0 if k % 2 == 0 else -1.0) * (0.55 + grat * 0.9)
			var rr := radius * (1.0 + rillen * zacke)
			if wurzeln > 0:
				var lappen := pow(0.5 + 0.5 * cos(a * wurzeln + phase + sin(a + phase) * 0.8), 2.2)
				rr += dick * ansatz * exp(-maxf(hoch, 0.0) / fusshoch * 2.6) * (0.16 + 0.84 * lappen)
			orte.append(weg[r] + (u * cos(a) + v * sin(a)) * rr)
			var f := farbe.lerp(hell, clampf(0.45 + zacke * 0.5 + grat * 0.5, 0.0, 1.0)) if not ferne else farbe.lerp(hell, 0.4)
			if wahl.has("ringe"):
				f = farbe if r % 2 == 0 else hell
			if wahl.has("moos"):
				var moos := clampf(0.9 - hoch / 1.6 + cos(a - phase) * 0.55 + grat * 0.7, 0.0, 1.0)
				f = f.lerp(wahl.moos, moos * 0.8)
			if wahl.has("flecken"):
				var band := rausch.get_noise_3d(cos(a) * 22.0, hoch * 85.0, sin(a) * 22.0)
				f = f.lerp(wahl.flecken, smoothstep(0.12, 0.3, band) * 0.92)
				if hoch < 0.5:
					f = f.lerp(wahl.flecken, (0.5 - hoch) * 1.3)
			farben.append(f)
			dunkel.append(clampf(schatten + (0.3 if zacke < 0.0 else 0.0) + 0.45 * exp(-maxf(hoch, 0.0) * 2.2) * float(wurzeln > 0) + wahl.get("oben_dunkel", 0.0) * t, 0.0, 0.85))
	for r in reihen:
		for k in seiten:
			var links := orte[r * seiten + (k + seiten - 1) % seiten]
			var rechts := orte[r * seiten + (k + 1) % seiten]
			var tief := orte[maxi(r - 1, 0) * seiten + k]
			var hoehe := orte[mini(r + 1, reihen - 1) * seiten + k]
			var n := (rechts - links).cross(hoehe - tief)
			var raus := orte[r * seiten + k] - weg[r]
			if n.dot(raus) < 0.0:
				n = -n
			pkt(orte[r * seiten + k], n if n.length_squared() > 1e-14 else raus, farben[r * seiten + k], haut, dunkel[r * seiten + k])
	for r in reihen - 1:
		for k in seiten:
			var a := start + r * seiten + k
			var b := start + r * seiten + (k + 1) % seiten
			var raus := P[a] + P[b] - weg[r] * 2.0
			eck(a, b, a + seiten, raus)
			eck(b, b + seiten, a + seiten, raus)


## Verrauschter Ballen als dunkler Kern einer Krone.
func kern(mitte: Vector3, gross: Vector3, unten: Color, oben: Color, spalten: int, zeilen: int, dunkel: float, bunt := []) -> void:
	var start := P.size()
	for r in zeilen + 1:
		var b := PI * (float(r) / zeilen - 0.5)
		for k in spalten:
			var a := TAU * (k + 0.5 * (r % 2)) / spalten
			var d := Vector3(cos(a) * cos(b), sin(b), sin(a) * cos(b))
			var p := mitte + d * gross * (1.0 + 0.2 * rausch.get_noise_3dv((mitte + d * gross) * 60.0) + (zufall(-0.06, 0.06) if not ferne else zufall(-0.12, 0.12)))
			var c := unten.lerp(oben, clampf(d.y * 0.6 + 0.45, 0.0, 1.0))
			if not bunt.is_empty():
				c = c.lerp(bunt[rng.randi() % bunt.size()], 0.35)
			pkt(p, d / gross + Vector3(zufall(-0.3, 0.3), zufall(-0.3, 0.3), zufall(-0.3, 0.3)), ton(c, zufall(0.8, 1.15)), float(M.MOOS), dunkel + 0.3 * maxf(-d.y, 0.0) + zufall(-0.08, 0.12))
	for r in zeilen:
		for k in spalten:
			var a := start + r * spalten + k
			var b := start + r * spalten + (k + 1) % spalten
			var raus := P[a] + P[b + spalten] - mitte * 2.0
			var schief := r % 2 == 1
			if r > 0:
				eck(a, b, (b if schief else a) + spalten, raus)
			if r < zeilen - 1:
				eck((a if schief else b), a + spalten, b + spalten, raus)


## Laubkrone aus Ballen [Mitte, Halbmesser]. wahl:
##  farben, tupfer, tupfer_anteil, kern (Farbe), dichte (Büschel je m²), lang, breit, haengen, sperrig (wie weit Blätter abstehen),
##  luecken (0..0.4), art ("blatt", "nadel", "bluete"), blaetter (je Büschel), kern_gross
func krone(ballen: Array, wahl: Dictionary) -> void:
	var farben: Array = wahl.farben
	var tupfer: Array = wahl.get("tupfer", [])
	var anteil: float = wahl.get("tupfer_anteil", 0.08)
	var dichte: float = wahl.get("dichte", 11.0)
	var lang: float = wahl.get("lang", 0.34)
	var breit: float = wahl.get("breit", 0.1)
	var haengen: float = wahl.get("haengen", 0.25)
	var sperrig: float = wahl.get("sperrig", 0.45)
	var luecken: float = wahl.get("luecken", 0.08)
	var art: String = wahl.get("art", "blatt")
	var stueck: int = wahl.get("blaetter", 3)
	var faecher: float = wahl.get("faecher", 1.0)
	var hochstehend: bool = wahl.get("hoch", false)
	var tiefe: float = wahl.get("tiefe", 0.85)
	var wind: Vector3 = wahl.get("wind", Vector3.ZERO)
	var kern_farbe: Color = wahl.kern
	var kern_gross: float = wahl.get("kern_gross", 0.6)
	var haut: float = wahl.get("haut", BLATTWERK)
	if ferne:
		dichte *= wahl.get("fern_dichte", 0.42)
		lang *= wahl.get("fern_lang", 1.4)
		breit *= wahl.get("fern_breit", 2.1)
		stueck = 2
		luecken *= 0.6
		sperrig *= 0.75
		kern_gross = lerpf(kern_gross, 1.0, 0.55)
	var tief := Vector3.INF
	var hoch := -Vector3.INF
	for b: Array in ballen:
		tief = tief.min(b[0] - b[1])
		hoch = hoch.max(b[0] + b[1])
	var mitte := (tief + hoch) * 0.5
	var halb := (hoch - tief) * 0.5
	for b: Array in ballen:
		var r: Vector3 = b[1]
		if wahl.get("mit_kern", true):
			var gross := maxf(r.x, maxf(r.y, r.z))
			var spalten := clampi(roundi(gross * 8.0), 6, 8) if not ferne else 5
			kern(b[0], r * kern_gross, kern_farbe.lerp(farben[0], 0.15 if not ferne else 0.6), kern_farbe.lerp(farben[1], 0.45 if not ferne else 1.0), spalten, 5 if not ferne else 3, 0.38 if not ferne else 0.08, [] if not ferne else farben)
		var flaeche := 4.0 * PI * pow((pow(r.x * r.z, 1.6) + pow(r.x * r.y, 1.6) + pow(r.y * r.z, 1.6)) / 3.0, 1.0 / 1.6)
		var zahl := maxi(4, roundi(flaeche * dichte))
		var versatz := rng.randf() * TAU
		for i in zahl:
			var y := 1.0 - (i + 0.5) * 2.0 / zahl
			var w := i * 2.39996 + versatz + zufall(-0.3, 0.3)
			var d := Vector3(cos(w) * sqrt(1.0 - y * y), y, sin(w) * sqrt(1.0 - y * y))
			var wulst := rausch.get_noise_3dv((b[0] + d * r) * 60.0)
			var p: Vector3 = b[0] + d * r * (1.0 + 0.2 * wulst)
			var enge := 0.0
			var weg_ := false
			for o: Array in ballen:
				if o != b:
					var q: float = ((p - o[0]) / (o[1] as Vector3)).length()
					if q < 0.84:
						weg_ = true
						break
					enge = maxf(enge, 1.0 - (q - 0.84) / 0.5)
			if weg_ or p.y < 0.03 or rausch.get_noise_3dv(p * 210.0 + Vector3.ONE * 40.0) < luecken * 2.0 - 0.72 or (d.y < -0.45 and rng.randf() < wahl.get("unten_duenn", 0.35)):
				continue
			var n_ballen := (d / r).normalized()
			var n := (n_ballen * 0.62 + ((p - mitte) / halb).normalized() * 0.38 + Vector3(zufall(-0.16, 0.16), zufall(-0.1, 0.16), zufall(-0.16, 0.16))).normalized()
			var hell := clampf(0.5 + n_ballen.y * 0.3 + (p.y - mitte.y) / halb.y * 0.2 + wulst * 0.35 - enge * 0.3, 0.05, 1.0)
			var dunkel := tiefe * clampf(enge * 0.45 + maxf(-n_ballen.y, 0.0) * 0.55 + maxf(-(p.y - mitte.y) / halb.y, 0.0) * 0.15 - wulst * 0.25, 0.0, 0.8)
			var grund: Color = farben[mini(int(hell * farben.size() * 0.999), farben.size() - 1)].lerp(farben[rng.randi() % farben.size()], 0.35)
			if not tupfer.is_empty() and rng.randf() < anteil * (0.5 if ferne else 1.0):
				grund = tupfer[rng.randi() % tupfer.size()]
			grund = ton(grund, (lerpf(1.0 - 0.38 * tiefe, 1.12, hell) if not ferne else lerpf(0.8, 1.05, hell)) * zufall(0.88, 1.1))
			var t1 := n_ballen.cross(Vector3.UP if absf(n_ballen.y) < 0.95 else Vector3.RIGHT).normalized()
			var t2 := t1.cross(n_ballen)
			# Blätter liegen wie Schindeln übereinander: an der Seite hängen sie nach unten, oben zeigen sie in alle Richtungen.
			if (t2.y > 0.0) != hochstehend:
				t2 = -t2
			var facher := faecher * lerpf(0.42, 1.0, smoothstep(0.55, 0.97, absf(n_ballen.y)))
			for k in stueck:
				var a := PI * 0.5 + PI * facher * ((k + zufall(0.1, 0.9)) / stueck * 2.0 - 1.0)
				var raus := sperrig * zufall(-0.35, 1.0)
				var weg: Vector3 = (t1 * cos(a) + t2 * sin(a) + wind + n_ballen * raus + Vector3.DOWN * haengen * (1.0 - absf(n_ballen.y) * 0.7)).normalized() * lang * zufall(0.7, 1.25)
				var oben := (n_ballen - weg.normalized() * n_ballen.dot(weg.normalized())).normalized()
				var fuss := p + (t1 * cos(a) + t2 * sin(a)) * lang * 0.1 + n_ballen * lang * zufall(-0.12, 0.12)
				var farbe := ton(grund, zufall(0.9, 1.12))
				var nn := n * 0.62 + oben * 0.38 + Vector3.UP * 0.08
				if ferne or art == "nadel":
					spitze(fuss, weg, oben, breit * (1.0 if ferne else 0.5), nn, farbe, dunkel, false, haut)
				elif art == "bluete":
					bluete(p + weg * 0.7 + n_ballen * zufall(0.0, 0.06), (n_ballen + weg.normalized() * 0.5).normalized(), breit * zufall(0.8, 1.25), n, farbe, dunkel)
				else:
					blatt(fuss, weg, oben, breit * zufall(0.8, 1.2), nn, farbe, dunkel, false, haut)


## Blüte mit fünf Blättern, Mitte tiefer und dunkler.
func bluete(mitte: Vector3, achse: Vector3, gross: float, n: Vector3, c: Color, dunkel := 0.0, herz := Color(0, 0, 0, 0)) -> void:
	var t1 := achse.cross(Vector3.UP if absf(achse.y) < 0.9 else Vector3.RIGHT).normalized()
	var t2 := achse.cross(t1)
	var m := pkt(mitte - achse * gross * 0.25, n, ton(c, 0.72) if herz.a == 0.0 else herz, LAUB, dunkel + 0.2)
	var dreh := rng.randf() * TAU
	var rand := PackedInt32Array()
	for k in 5:
		var a := dreh + TAU * k / 5
		var d := t1 * cos(a) + t2 * sin(a)
		rand.append(pkt(mitte + d * gross + achse * gross * zufall(0.0, 0.2), n + d * 0.3, ton(c, zufall(0.94, 1.1)), LAUB, dunkel))
	for k in 5:
		eck(m, rand[k], rand[(k + 1) % 5], achse)


## Äste vom Stamm zu den Ballen: geschwungen, enden im Laub.
func aeste(von: Vector3, richtung: Vector3, ballen: Array, dick: float, wahl: Dictionary) -> void:
	for b: Array in ballen:
		var ziel: Vector3 = b[0]
		var weit := von.distance_to(ziel)
		# In der Ferne verdeckt das Laub die oberen Äste.
		if weit < 0.35 or ferne and weit > 2.3:
			continue
		var w := wahl.duplicate()
		w.seiten = 6
		w.erase("wurzeln")
		w.schatten = 0.3
		rohr(kurve(von - richtung * dick, von + richtung * weit * 0.45, ziel.lerp(von, 0.35) + Vector3.UP * weit * 0.05, ziel, 4 if not ferne else 1), dick * clampf(weit * 0.4, 0.45, 0.85), dick * 0.2, w)


## Ballen rund um den Stamm.
func ring(zahl: int, hoehe: float, abstand: float, gross: Vector3, streu := 0.16, dreh := 0.0) -> Array:
	var ballen := []
	for i in zahl:
		var a := dreh + TAU * (i + zufall(-0.12, 0.12)) / zahl
		ballen.append([Vector3(cos(a) * abstand * zufall(1.0 - streu, 1.0 + streu), hoehe + gross.y * zufall(-streu, streu) * 1.6, sin(a) * abstand * zufall(1.0 - streu, 1.0 + streu)), gross * zufall(1.0 - streu, 1.0 + streu)])
	return ballen


## Laubbaum: Stamm, Äste in jeden Ballen, Krone.
func laubbaum(stamm: PackedVector3Array, dick: float, duenn: float, ballen: Array, holz: Dictionary, laub: Dictionary) -> void:
	rohr(stamm, dick, duenn, holz)
	var oben := stamm[-1]
	aeste(oben, (oben - stamm[-2]).normalized(), ballen, duenn, holz)
	krone(ballen, laub)


## Tanne: Quirle aus überhängenden Zweigen. wahl: farben [innen, außen, Spitze], schnee (0..1), lagen, unterste, haengen, dicht, stamm
func nadelbaum(hoch: float, weit: float, wahl: Dictionary) -> void:
	var farben: Array = wahl.farben
	var schnee: float = wahl.get("schnee", 0.0)
	var lagen: int = wahl.get("lagen", 13)
	var unterste: float = wahl.get("unterste", 0.75)
	var haengen: float = wahl.get("haengen", 0.78)
	var weiss: Color = wahl.get("weiss", Color("#f4f8ff"))
	var haut: float = wahl.get("haut", BLATTWERK)
	if ferne:
		lagen = 10
	var weg := kurve(Vector3(0, -0.12, 0), Vector3(0, hoch * 0.3, 0), Vector3(0, hoch * 0.6, 0), Vector3(0, hoch * 0.96, 0), 9 if not ferne else 3)
	rohr(weg, weit * 0.085 + 0.05, 0.025, {seiten = 11, farbe = wahl.get("stamm", Color("#4a3426")), wurzeln = 5, ansatz = 0.9, fusshoehe = 0.4, schatten = 0.2})
	# Dunkler Kern, gestuft wie die Quirle.
	var seiten := 9 if not ferne else 6
	var start := P.size()
	var stufen := 9 if not ferne else 6
	for r in stufen + 1:
		var t := float(r) / stufen
		var breite := weit * pow(1.0 - t, 0.9) * ((0.34 if r % 2 == 0 else 0.2) if not ferne else 0.22) + 0.015
		for k in seiten:
			var a := TAU * (k + 0.5 * (r % 2)) / seiten
			var d := Vector3(cos(a), 0, sin(a))
			pkt(Vector3(0, lerpf(unterste + 0.05, hoch * 0.98, t), 0) + d * breite * zufall(0.85, 1.15), d + Vector3.UP * 0.3, farben[0].lerp(farben[1], 0.25 if not ferne else 0.6), haut, 0.45)
	for r in stufen:
		for k in seiten:
			var a := start + r * seiten + k
			var b := start + r * seiten + (k + 1) % seiten
			var raus := (P[a] + P[b]) * Vector3(1, 0, 1)
			eck(a, b, (b if r % 2 == 1 else a) + seiten, raus)
			eck((a if r % 2 == 1 else b), a + seiten, b + seiten, raus)
	var boden := pkt(Vector3(0, unterste + 0.25, 0), Vector3.DOWN, ton(farben[0], 0.4), haut, 0.8)
	for k in seiten:
		eck(boden, start + k, start + (k + 1) % seiten, Vector3.DOWN)
	for i in lagen:
		var t := float(i) / (lagen - 1)
		var f := 1.0 - pow(1.0 - t, 1.3)
		var y := lerpf(unterste + haengen * weit * 0.55, hoch * 0.955, f)
		var lang := weit * pow(1.0 - f, 0.8) * zufall(0.93, 1.05) + 0.18
		var zahl := roundi(lerpf(wahl.get("aeste", 11), 4.0, pow(t, 0.8)))
		if ferne:
			zahl = roundi(lerpf(8.0, 5.0, t))
		for k in zahl:
			var a := i * 2.39996 + TAU * (k + zufall(-0.16, 0.16)) / zahl
			var flach := Vector3(cos(a), 0, sin(a))
			_zweig(Vector3(0, y + zufall(-0.09, 0.09), 0), flach, lang * zufall(0.84, 1.1), haengen * lerpf(1.0, 0.6 if not ferne else 1.0, t), farben, schnee, weiss, haut, wahl.get("fuelle", 1.0))
	# Wipfel
	for k in 4:
		var a := TAU * k / 4
		var d := Vector3(cos(a), 0, sin(a))
		spitze(Vector3(0, hoch * 0.93, 0) + d * 0.02, Vector3(0, hoch * 0.07, 0) + d * 0.03, d, 0.05, d + Vector3.UP * 0.5, farben[1].lerp(weiss, schnee * 0.6), 0.0, true, haut)


func _zweig(von: Vector3, flach: Vector3, lang: float, haengen: float, farben: Array, schnee: float, weiss: Color, haut: float, fuelle := 1.0) -> void:
	var quer := flach.cross(Vector3.UP)
	var ort := func(s: float) -> Vector3:
		return von + flach * lang * s * (1.0 - 0.06 * s) + Vector3.UP * lang * (0.22 * s * (1.0 - s) - haengen * pow(s, 1.5) + 0.13 * pow(s, 4.0))
	enden_zweige.append(ort.call(0.92))
	var frisch := zufall(0.86, 1.14)
	var weich := (Vector3.UP * 0.75 + flach * 0.6).normalized()
	if ferne:
		var ende: Vector3 = ort.call(1.0)
		var anfang: Vector3 = ort.call(0.12)
		var haupt := (ende - anfang) * 1.12
		var auf := quer.cross(haupt).normalized()
		if auf.y < 0.0:
			auf = -auf
		var c: Color = ton(farben[1], frisch)
		var erste := P.size()
		blatt(anfang, haupt, auf, lang * 0.2 + 0.09, weich, c, 0.15, true, haut, -0.25, 0.5)
		# Innen dunkel, zur Spitze hin hell, auch auf der Rückseite.
		for i in range(erste, P.size()):
			var t := clampf((P[i] - anfang).length() / haupt.length(), 0.0, 1.0)
			C[i] = Color(C[i].lerp(C[i] * 0.55, 1.0 - t).lerp(farben[2], t * t * 0.6), C[i].a)
		for seite: float in [-1.0, 1.0]:
			spitze(anfang + haupt * 0.26, (haupt.normalized() * 0.62 + quer * seite * 0.66 + Vector3.DOWN * 0.18).normalized() * (lang * 0.5 + 0.16), auf + quer * seite * 0.3, lang * 0.11 + 0.07, weich + quer * seite * 0.4, ton(c, 0.86), 0.24, true, haut)
			spitze(anfang + haupt * 0.55, (haupt.normalized() * 0.72 + quer * seite * 0.6 + Vector3.DOWN * 0.1).normalized() * (lang * 0.36 + 0.1), auf + quer * seite * 0.3, lang * 0.09 + 0.05, weich + quer * seite * 0.4, ton(c, 1.08), 0.06, false, haut)
		if schnee > 0.0:
			blatt(anfang + haupt * 0.06 + auf * (0.07 + lang * 0.05), haupt * 0.78, auf, (lang * 0.17 + 0.05) * schnee, weich + Vector3.UP * 0.4, weiss, 0.0, false, float(M.SCHNEE), -0.2, 0.55)
		return
	var paare := clampi(ceili(lang * 4.3) + 1, 3, 9)
	for i in paare:
		var s := lerpf(0.2, 0.93, (i + zufall(-0.2, 0.2)) / (paare - 1.0))
		var p: Vector3 = ort.call(s)
		var vor: Vector3 = (ort.call(minf(s + 0.06, 1.0)) - ort.call(s - 0.06)).normalized()
		var auf := quer.cross(vor).normalized()
		if auf.y < 0.0:
			auf = -auf
		var zl := (0.16 + lang * 0.24) * (1.12 - 0.62 * s) * lerpf(1.0, fuelle, 0.6)
		for seite: float in [-1.0, 1.0]:
			var weg := (vor * 0.72 + quer * seite * 0.72 + Vector3.DOWN * zufall(0.1, 0.42)).normalized() * zl * zufall(0.8, 1.2)
			var oben := (auf + quer * seite * 0.35).normalized()
			var c: Color = farben[1].lerp(farben[2], clampf(s * 0.8 + zufall(-0.25, 0.3), 0.0, 1.0))
			c = ton(c, frisch * lerpf(0.72, 1.08, s))
			var n := weich + quer * seite * 0.45
			var dunkel := 0.42 * (1.0 - s)
			blatt(p, weg, oben, zl * 0.2, n, c, dunkel, false, haut, 0.2, 0.36)
			spitze(p + Vector3.DOWN * 0.03, weg * 0.92, -oben, zl * 0.2, Vector3.DOWN * 0.8 + flach * 0.5, ton(farben[0], 0.8), 0.45, false, haut)
			if schnee > 0.0 and rng.randf() < schnee * 0.75:
				blatt(p + auf * 0.045, weg * 0.68, oben, zl * 0.17, n + Vector3.UP * 0.7, weiss, 0.0, false, float(M.SCHNEE), 0.55, 0.5)
	var letzte: Vector3 = ort.call(0.86)
	var spitz: Vector3 = ort.call(1.0) - letzte
	blatt(letzte, spitz * 1.5 + Vector3.UP * 0.02, quer.cross(spitz) if quer.cross(spitz).y > 0.0 else -quer.cross(spitz), 0.05 + lang * 0.03, weich, ton(farben[2], frisch), 0.0, true, haut)
	# Schnee liegt als Polster auf der Rippe.
	if schnee > 0.0:
		var stuecke := 2 if lang < 0.8 else 4
		for i in stuecke:
			var s0 := lerpf(0.1, 0.8, float(i) / stuecke)
			var a: Vector3 = ort.call(s0)
			var b: Vector3 = ort.call(minf(s0 + 0.95 / stuecke, 0.97))
			var auf := quer.cross(b - a).normalized()
			if auf.y < 0.0:
				auf = -auf
			blatt(a + auf * 0.05, b - a, auf, (0.07 + lang * 0.075) * lerpf(1.1, 0.6, s0) * schnee, weich + Vector3.UP * 0.6, weiss, 0.0, false, float(M.SCHNEE), 0.5, 0.5)


## Gefiedertes, gebogenes Blatt. steig = Winkel am Ansatz, fall = um wie viel es sich bis zur Spitze neigt (Bogenmaß).
## farben [innen, außen], wahl: paare, fieder (Länge), breit, haengen, vor (Fiedern nach vorn geneigt), rippe (Farbe), rippe_dick, haut, v (V-Stellung)
func wedel(von: Vector3, flach: Vector3, lang: float, steig: float, fall: float, farben: Array, wahl := {}) -> void:
	var paare: int = wahl.get("paare", 16)
	var fieder: float = wahl.get("fieder", 0.55)
	var breit: float = wahl.get("breit", 0.05)
	var haengen: float = wahl.get("haengen", 0.35)
	var vor: float = wahl.get("vor", 0.55)
	var haut: float = wahl.get("haut", BLATTWERK)
	var offen: float = wahl.get("v", 0.25)
	if ferne:
		paare = wahl.get("fern_paare", 5)
	var quer := flach.cross(Vector3.UP).normalized()
	var schritte := paare * 2 if not ferne else paare
	var orte := PackedVector3Array([von])
	var wege := PackedVector3Array()
	for i in schritte + 1:
		var w := steig - fall * pow(float(i) / schritte, 1.25)
		var d := flach * cos(w) + Vector3.UP * sin(w)
		wege.append(d)
		orte.append(orte[-1] + d * lang / schritte)
	if not ferne:
		var rippe := PackedVector3Array()
		for i in 7:
			rippe.append(orte[roundi(i / 6.0 * schritte)])
		rohr(rippe, wahl.get("rippe_dick", 0.035), 0.008, {seiten = 4, farbe = wahl.get("rippe", ton(farben[0], 1.2)), rillen = 0.0, haut = haut, drehung = 0.0})
	var frisch := zufall(0.86, 1.12)
	if ferne:
		for i in paare:
			var t := (i + 0.5) / paare
			var d := wege[i]
			var auf := quer.cross(d)
			if auf.y < 0.0 and absf(d.y) < 0.95:
				auf = -auf
			var laenge := fieder * pow(sin(PI * lerpf(0.18, 0.93, pow(t, 0.85))), 0.75) * 1.1
			var c: Color = ton(farben[0].lerp(farben[1], t), frisch)
			for seite: float in [-1.0, 1.0]:
				var hin := (quer * seite + d * vor * lerpf(0.8, 1.7, t) + auf * offen + Vector3.DOWN * haengen).normalized() * laenge
				var spitz := orte[i].lerp(orte[i + 1], 0.55) + hin
				var n := auf * 0.8 + quer * seite * 0.45
				var a := pkt(orte[i], n, ton(c, 0.75), haut, 0.2 * (1.0 - t))
				var b := pkt(orte[i + 1], n, ton(c, 0.8), haut, 0.2 * (1.0 - t))
				var e := pkt(spitz, n, ton(c, 1.1), haut, 0.0)
				eck(a, b, e, auf)
				_rueck([a, b, e], auf)
				# Zwischen zwei Spitzen bleibt nur eine Kerbe offen, sonst zerfällt der Wedel aus der Ferne.
				if i < paare - 1:
					var kerbe := pkt(orte[i + 1].lerp(orte[i + 2], 0.45) + hin * 0.62, n, ton(c, 0.95), haut, 0.1)
					eck(b, kerbe, e, auf)
					_rueck([b, kerbe, e], auf)
		return
	for i in paare:
		var t := (i + 0.6) / paare
		var j := roundi(t * schritte)
		var p := orte[j]
		var d := wege[mini(j, wege.size() - 1)]
		var auf := quer.cross(d)
		if auf.dot(Vector3.UP * 0.5 - flach * 0.2 + Vector3.UP) < 0.0:
			auf = -auf
		var laenge := fieder * pow(sin(PI * lerpf(0.16, 0.93, pow(t, 0.85))), 0.75)
		var c: Color = ton(farben[0].lerp(farben[1], clampf(t * 1.1 + zufall(-0.12, 0.12), 0.0, 1.0)), frisch)
		for seite: float in [-1.0, 1.0]:
			var weg := (quer * seite + d * vor * lerpf(0.8, 1.7, t) + auf * offen + Vector3.DOWN * haengen * zufall(0.7, 1.3)).normalized() * laenge * zufall(0.88, 1.1)
			var oben := (auf - weg.normalized() * auf.dot(weg.normalized())).normalized()
			var n := auf * 0.8 + quer * seite * 0.45 + Vector3.UP * 0.25
			var dunkel := 0.35 * (1.0 - t)
			blatt(p, weg, oben, breit, n, ton(c, zufall(0.9, 1.1)), dunkel, true, haut, 0.35, 0.36)
	blatt(orte[-3], (orte[-1] - orte[-3]).normalized() * fieder * 0.5, quer.cross(wege[-1]) if quer.cross(wege[-1]).y > 0.0 else -quer.cross(wege[-1]), breit, Vector3.UP, ton(farben[1], frisch), 0.0, true, haut)


## Kahles, knorriges Geäst: teilt sich stufe-mal.
func geaest(von: Vector3, richtung: Vector3, lang: float, dick: float, stufe: int, wahl: Dictionary, knorrig := 0.35, enden: Array = []) -> void:
	var teile := (4 if stufe > 1 else 3) if not ferne else 2
	var weg := PackedVector3Array([von])
	var d := richtung.normalized()
	for i in teile:
		weg.append(weg[-1] + d * lang / teile)
		d = (d + Vector3(zufall(-1, 1), zufall(-0.5, 0.9), zufall(-1, 1)) * knorrig).normalized()
	var w := wahl.duplicate()
	w.seiten = [3, 4, 5, 7, 9][clampi(stufe, 0, 4)] if not ferne else 6
	w.erase("wurzeln")
	w.erase("moos")
	rohr(weg, dick, dick * (0.55 if stufe > (0 if not ferne else 1) else 0.12), w)
	enden.append([weg[-1], d, stufe])
	if stufe <= (0 if not ferne else 1):
		return
	var achse := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
	var dreh := rng.randf() * TAU
	var kinder := 3 if stufe > 1 or rng.randf() < 0.4 else 2
	for k in kinder:
		var winkel := zufall(0.38, 0.85) if k > 0 else zufall(0.05, 0.3)
		var kind := d.rotated(achse.rotated(d, dreh + TAU * k / kinder), winkel)
		var ab: Vector3 = weg[-1] if k < 2 else weg[-2]
		geaest(ab - kind * dick * 0.3, kind, lang * zufall(0.6, 0.82), dick * (0.56 if k > 0 else 0.62), stufe - 1, wahl, knorrig, enden)


# --- Laubbäume ---

func b_ahorn_rot() -> void:
	var stamm := kurve(Vector3(0, -0.24, 0), Vector3(0.12, 0.7, 0.05), Vector3(-0.22, 1.3, -0.08), Vector3(0.02, 2.05, 0), 10 if not ferne else 4, 1.6)
	var ballen := ring(5, 3.0, 1.45, Vector3(1.12, 0.82, 1.12)) + ring(3, 4.15, 0.75, Vector3(1.05, 0.8, 1.05), 0.14, 0.5) + [[Vector3(0.05, 5.0, 0), Vector3(0.82, 0.72, 0.82)]]
	laubbaum(stamm, 0.27, 0.17, ballen, {farbe = Color("#4d3528"), wurzeln = 5, moos = Color("#6d7038"), seiten = 14},
		{farben = [Color("#8a1f1a"), Color("#b8301f"), Color("#d4481f"), Color("#e8662a")], tupfer = [Color("#f0a030"), Color("#6a1420"), Color("#f4c050")], tupfer_anteil = 0.13, kern = Color("#5a1614"), lang = 0.29, breit = 0.095, dichte = 17.0})


func b_ahorn_gelb() -> void:
	var stamm := kurve(Vector3(0, -0.2, 0), Vector3(-0.1, 0.8, 0), Vector3(0.2, 1.4, 0.1), Vector3(-0.03, 2.2, 0.05), 10 if not ferne else 4, 1.6)
	var ballen := ring(4, 3.1, 1.15, Vector3(1.0, 0.86, 1.0), 0.16, 0.4) + ring(3, 4.3, 0.75, Vector3(0.95, 0.85, 0.95), 0.14, 0.0) + [[Vector3(-0.05, 5.4, 0.05), Vector3(0.78, 0.84, 0.78)]]
	laubbaum(stamm, 0.25, 0.15, ballen, {farbe = Color("#54402f"), wurzeln = 5, moos = Color("#73753a"), seiten = 14},
		{farben = [Color("#a8641a"), Color("#d08a1e"), Color("#eaae2c"), Color("#f6cc4a")], tupfer = [Color("#e07020"), Color("#c0482a"), Color("#a8b040")], tupfer_anteil = 0.14, kern = Color("#6a3e14"), lang = 0.28, breit = 0.092, dichte = 18.5})


func b_busch_herbst() -> void:
	var ballen := [[Vector3(0, 0.62, 0), Vector3(0.68, 0.58, 0.66)]] + ring(4, 0.42, 0.58, Vector3(0.48, 0.42, 0.48), 0.18)
	_buschholz(5, Color("#54402f"))
	krone(ballen, {farben = [Color("#8a2a1a"), Color("#b8401e"), Color("#d8641f"), Color("#e8892c")], tupfer = [Color("#f2b840"), Color("#701828"), Color("#8a8a34")], tupfer_anteil = 0.16, kern = Color("#4e1a14"), lang = 0.165, breit = 0.052, dichte = 52.0, sperrig = 0.6, haengen = 0.1})
	_beeren(ballen, 9, 0.045, Color("#d02434"))


## Ein paar kurze Triebe am Boden, damit der Busch nicht schwebt.
func _buschholz(zahl: int, farbe: Color, hoch := 0.5) -> void:
	for i: int in zahl if not ferne else 0:
		var a := TAU * i / zahl
		var d := Vector3(cos(a), 0, sin(a))
		rohr(kurve(d * 0.08 - Vector3.UP * 0.1, d * 0.12 + Vector3.UP * hoch * 0.4, d * 0.3 + Vector3.UP * hoch * 0.7, d * 0.42 + Vector3.UP * hoch, 3), 0.045, 0.018, {seiten = 5, farbe = farbe, schatten = 0.4})


func _beeren(ballen: Array, zahl: int, gross: float, farbe: Color) -> void:
	if ferne:
		return
	var b := M.new()
	for i in zahl:
		var o: Array = ballen[i % ballen.size()]
		var a := i * 2.4
		var d := Vector3(cos(a), zufall(-0.1, 0.7), sin(a)).normalized()
		b.blob(o[0] + d * o[1] * 1.04, Vector3.ONE * gross, farbe, M.LACK, 0.7, 0.0, 0, 0.34)
	dazu(b)


func b_oak() -> void:
	var stamm := kurve(Vector3(0, -0.22, 0), Vector3(-0.08, 0.6, 0.1), Vector3(0.16, 1.1, 0), Vector3(0, 1.75, 0.02), 10 if not ferne else 4, 1.6)
	var ballen := ring(6, 2.75, 1.5, Vector3(1.05, 0.84, 1.05)) + ring(4, 3.85, 0.95, Vector3(1.0, 0.8, 1.0), 0.16, 0.6) + [[Vector3(0, 4.75, 0), Vector3(0.92, 0.76, 0.92)]]
	laubbaum(stamm, 0.33, 0.22, ballen, {farbe = Color("#5a4634"), wurzeln = 6, moos = Color("#5c7a34"), seiten = 16, rillen = 0.12},
		{farben = [Color("#266e26"), Color("#388c2a"), Color("#54a834"), Color("#7cc044")], tupfer = [Color("#a4d052"), Color("#c8d464")], tupfer_anteil = 0.08, kern = Color("#1c5220"), lang = 0.28, breit = 0.092, dichte = 15.5})


func b_birch() -> void:
	var stamm := kurve(Vector3(0, -0.1, 0), Vector3(0.12, 1.8, 0.05), Vector3(-0.16, 3.6, -0.05), Vector3(0.05, 5.7, 0), 18 if not ferne else 5, 1.2)
	var ballen := ring(3, 3.0, 0.62, Vector3(0.62, 0.66, 0.62), 0.16) + ring(3, 4.0, 0.55, Vector3(0.64, 0.7, 0.64), 0.16, 1.0) + ring(2, 5.0, 0.32, Vector3(0.55, 0.62, 0.55), 0.14, 0.4) + [[Vector3(0.03, 5.85, 0), Vector3(0.42, 0.6, 0.42)]]
	rohr(stamm, 0.15, 0.035, {seiten = 12, farbe = Color("#d8d4c8"), hell = Color("#f4f1e8"), rillen = 0.03, wurzeln = 4, ansatz = 0.55, fusshoehe = 0.3, flecken = Color("#2c2724"), haut = 5.0})
	for b: Array in ballen:
		var y: float = b[0].y - 0.75
		aeste(Vector3(0, y, 0), Vector3.UP, [b], 0.055, {farbe = Color("#8a8078"), rillen = 0.0})
	krone(ballen, {farben = [Color("#478426"), Color("#66a42e"), Color("#8cbe3c"), Color("#b0d454")], tupfer = [Color("#d8d858"), Color("#c8e070")], tupfer_anteil = 0.12, kern = Color("#2a4e1c"), kern_gross = 0.45, lang = 0.21, breit = 0.07, dichte = 29.0, haengen = 0.75, luecken = 0.14})


func b_bush() -> void:
	var ballen := [[Vector3(0, 0.74, 0), Vector3(0.74, 0.66, 0.72)]] + ring(5, 0.46, 0.66, Vector3(0.5, 0.46, 0.5), 0.18)
	_buschholz(5, Color("#5a4634"))
	krone(ballen, {farben = [Color("#246a26"), Color("#36882c"), Color("#52a434"), Color("#78bc42")], tupfer = [Color("#9ccc54")], tupfer_anteil = 0.08, kern = Color("#123816"), lang = 0.16, breit = 0.054, dichte = 50.0, sperrig = 0.6, haengen = 0.05})


# --- Nadelbäume ---

func b_schneetanne() -> void:
	nadelbaum(8.0, 2.15, {farben = [Color("#0c2c26"), Color("#1c5a48"), Color("#4a8a70")], schnee = 0.85, lagen = 14, unterste = 0.8})
	_schneefuss(1.0)


func b_schneetanne2() -> void:
	nadelbaum(5.75, 1.95, {farben = [Color("#0c2c26"), Color("#1a5442"), Color("#40806a")], schnee = 1.0, lagen = 11, unterste = 0.55, haengen = 0.85})
	_schneefuss(0.95)


## Flacher Schneehügel am Stammfuß.
func _schneefuss(weit: float, c := Color("#eef3fc")) -> void:
	var b := M.new()
	b.blob(Vector3(0, -0.05, 0), Vector3(weit, 0.2, weit), c, M.SCHNEE, 0.0, 0.25, 3, 0.6)
	dazu(b, 0.12)


func b_bergtanne() -> void:
	nadelbaum(7.35, 1.95, {farben = [Color("#123a1c"), Color("#2a6a30"), Color("#68a044")], lagen = 16, unterste = 0.75, aeste = 12, fuelle = 1.35})


func b_nachttanne() -> void:
	nadelbaum(7.1, 2.25, {farben = [Color("#0a1e30"), Color("#1c5262"), Color("#3c8a98")], schnee = 0.7, weiss = Color("#c8cfe8"), lagen = 13, unterste = 0.75})
	_schmuck(14, 0.06, [Color("#8af0e0"), Color("#f0a0f0"), Color("#fff0a0")], true)


func b_weihnachtsbaum() -> void:
	nadelbaum(6.6, 2.45, {farben = [Color("#0a3018"), Color("#1c6a34"), Color("#4a9a50")], lagen = 12, unterste = 0.6, haengen = 0.7, fuelle = 1.25})
	_schneefuss(1.1)
	_schmuck(26, 0.1, [Color("#d8283a"), Color("#e8b030"), Color("#3a78d8"), Color("#c83a9a"), Color("#e8e4dc")])
	_schmuck(22, 0.055, [Color("#ffd870"), Color("#ff8a70"), Color("#8ad8ff"), Color("#a8ff9a")], true)
	# Stern
	var spitz := Vector3(0, 6.95, 0)
	for seite: float in [-1.0, 1.0]:
		var herz := pkt(spitz + Vector3(0, 0, 0.12 * seite), Vector3(0, 0, seite), M.shade(Color("#ffe27a"), -1.0), float(M.LACK))
		var rand := PackedInt32Array()
		for k in 10:
			var a := PI * 0.5 + TAU * k / 10
			var r := 0.42 if k % 2 == 0 else 0.18
			rand.append(pkt(spitz + Vector3(cos(a), sin(a), 0) * r, Vector3(cos(a) * 0.3, sin(a) * 0.3, seite), M.shade(Color("#ffc83a"), -1.0), float(M.LACK)))
		for k in 10:
			eck(herz, rand[k], rand[(k + 1) % 10], Vector3(0, 0, seite))


## Blüten auf den Ballen verteilen.
func blueten(ballen: Array, zahl: int, gross: float, farben: Array, herz := Color(0, 0, 0, 0), auf := 1.05) -> void:
	if ferne:
		zahl = zahl / 4
		gross *= 1.35
	var summe := 0.0
	for b: Array in ballen:
		summe += b[1].length_squared()
	for b: Array in ballen:
		for i in ceili(zahl * b[1].length_squared() / summe):
			var d := Vector3(zufall(-1, 1), zufall(-0.45, 1), zufall(-1, 1)).normalized()
			var p: Vector3 = b[0] + d * b[1] * auf * zufall(0.96, 1.08)
			if p.y < 0.05 or ballen.any(func(o: Array) -> bool: return o != b and ((p - o[0]) / (o[1] as Vector3)).length() < 0.95):
				continue
			var n: Vector3 = (d / b[1]).normalized()
			var c := ton(farben[rng.randi() % farben.size()], zufall(0.88, 1.08))
			if ferne:
				var quer := n.cross(Vector3(zufall(-1, 1), zufall(-1, 1), zufall(-1, 1))).normalized()
				blatt(p - quer * gross, quer * gross * 2.0, n, gross * 0.85, n, c, 0.0, false, BLATTWERK, 0.1, 0.5)
			else:
				bluete(p, (n + Vector3(zufall(-0.4, 0.4), zufall(-0.1, 0.5), zufall(-0.4, 0.4))).normalized(), gross * zufall(0.75, 1.2), n, c, 0.0, herz)


## Kleine Kugel: Beeren, Christbaumkugeln, Lichter. a = 0 in der Farbe leuchtet.
func kugel(mitte: Vector3, r: float, c: Color, haut := float(M.LACK), spalten := 7, zeilen := 5) -> void:
	if ferne:
		spalten = 4
		zeilen = 3
	var start := P.size()
	for z in zeilen + 1:
		var b := PI * (float(z) / zeilen - 0.5)
		for k in spalten:
			var a := TAU * (k + 0.5 * (z % 2)) / spalten
			var d := Vector3(cos(a) * cos(b), sin(b), sin(a) * cos(b))
			pkt(mitte + d * r, d, c, haut, 0.12 * maxf(-d.y, 0.0))
	for z in zeilen:
		for k in spalten:
			var a := start + z * spalten + k
			var b := start + z * spalten + (k + 1) % spalten
			var raus := P[a] + P[b + spalten] - mitte * 2.0
			var schief := z % 2 == 1
			if z > 0:
				eck(a, b, (b if schief else a) + spalten, raus)
			if z < zeilen - 1:
				eck((a if schief else b), a + spalten, b + spalten, raus)


# --- Kirschhain ---

func b_kirsche() -> void:
	var stamm := kurve(Vector3(0, -0.22, 0), Vector3(0.62, 0.75, 0.12), Vector3(-0.5, 1.25, -0.1), Vector3(0.02, 1.95, 0), 11 if not ferne else 4, 1.5)
	var ballen := ring(5, 2.75, 1.6, Vector3(0.98, 0.56, 0.92), 0.14, 0.3) + ring(3, 3.5, 0.85, Vector3(1.05, 0.6, 1.0), 0.14, 0.9) + [[Vector3(0.05, 4.2, 0), Vector3(0.95, 0.6, 0.9)]]
	laubbaum(stamm, 0.27, 0.16, ballen, {farbe = Color("#4a322c"), hell = Color("#7a564a"), wurzeln = 5, seiten = 14, rillen = 0.13, drehung = 0.9},
		{farben = [Color("#e46c98"), Color("#f58fb4"), Color("#ffb0cc"), Color("#ffd6e6")], tupfer = [Color("#fff0f4"), Color("#f078a2"), Color("#fff0f4"), Color("#b0cc70")], tupfer_anteil = 0.16, kern = Color("#ee7ea6"), lang = 0.19, breit = 0.085, dichte = 19.0, sperrig = 0.6, haengen = 0.12, tiefe = 0.25, fern_dichte = 0.5, fern_breit = 1.9})
	blueten(ballen, 220, 0.1, [Color("#ffdce8"), Color("#ffc4d8"), Color("#fff4f6")], Color("#d84a7c"))


func b_azalee() -> void:
	var ballen := [[Vector3(0, 0.55, 0), Vector3(0.6, 0.52, 0.58)]] + ring(5, 0.36, 0.55, Vector3(0.42, 0.36, 0.42), 0.16)
	_buschholz(4, Color("#5a4634"), 0.4)
	krone(ballen, {farben = [Color("#20602c"), Color("#35803a"), Color("#549c42"), Color("#7cb850")], kern = Color("#16401e"), lang = 0.14, breit = 0.046, dichte = 48.0, sperrig = 0.6, haengen = 0.05})
	blueten(ballen, 150, 0.075, [Color("#e84a90"), Color("#f474ac"), Color("#d8347c"), Color("#ffa4c8")], Color("#8a1450"), 1.08)


func b_bambus() -> void:
	var halme := 8
	for i in halme:
		var a := i * 2.39996
		var fuss := Vector3(cos(a), 0, sin(a)) * (0.14 + 0.28 * sqrt(float(i)))
		var hoch := zufall(3.7, 5.0) * (1.05 if i == 0 else 1.0)
		var neig := Vector3(cos(a), 0, sin(a)) * zufall(0.1, 0.4)
		var weg := kurve(fuss - Vector3.UP * 0.1, fuss + Vector3.UP * hoch * 0.35, fuss + neig * 0.4 + Vector3.UP * hoch * 0.7, fuss + neig * 1.5 + Vector3.UP * hoch, 18 if not ferne else 3)
		var gruen := Color("#3f7a24").lerp(Color("#80a83a"), zufall(0.0, 0.9))
		rohr(weg, 0.075, 0.026, {seiten = 7, farbe = gruen, hell = gruen.lightened(0.25), ringe = 1, ringtiefe = 0.13, rillen = 0.0, haut = BLATTWERK, drehung = 0.0})
		var stellen := 9 if not ferne else 4
		for k in stellen:
			var t := lerpf(0.34, 1.0, (k + zufall(0.0, 0.5)) / stellen)
			var p := weg[mini(int(t * (weg.size() - 1)), weg.size() - 2)].lerp(weg[mini(int(t * (weg.size() - 1)) + 1, weg.size() - 1)], fmod(t * (weg.size() - 1), 1.0))
			var w := rng.randf() * TAU
			var d := Vector3(cos(w), 0.35, sin(w)).normalized()
			var ast := p + d * zufall(0.16, 0.42)
			if not ferne:
				spitze(p, ast - p, Vector3.UP, 0.01, Vector3.UP, gruen, 0.2, true)
			for j: int in 7 if not ferne else 3:
				var b := w + zufall(-1.3, 1.3)
				var weg_ := (Vector3(cos(b), zufall(-0.75, 0.15), sin(b))).normalized() * zufall(0.38, 0.66) * (1.0 if not ferne else 1.3)
				var c := Color("#3a7a24").lerp(Color("#8cbc44"), rng.randf())
				blatt(p.lerp(ast, zufall(0.35, 1.0)), weg_, Vector3.UP + d * 0.4, 0.05 if not ferne else 0.09, Vector3.UP * 0.7 + d * 0.6, c, 0.05, true, BLATTWERK, 0.35, 0.35)


# --- Weitere Nadelbäume ---

func _schmuck(zahl: int, gross: float, farben: Array, leuchtet := false) -> void:
	if ferne:
		zahl = zahl / 2
		gross *= 1.25
	for i in zahl:
		var p := enden_zweige[(i * 7 + 3) % enden_zweige.size()] + Vector3.DOWN * gross * 1.1
		var c: Color = farben[i % farben.size()]
		if leuchtet and not ferne:
			bewegt = true
			zug = [p.x, p.y, p.z, 13.0, 1.6, 0.0, i * 1.7, 0.0]
		kugel(p, gross * zufall(0.85, 1.15), Color(c, 0.0) if leuchtet else M.shade(c, 0.9))
	zug = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]


# --- Palmen und Farne ---

func _palme(fuss_kurve: PackedVector3Array, dick: float, zahl: int, lang: float, farben: Array, nuesse: int) -> void:
	rohr(fuss_kurve, dick, dick * 0.62, {seiten = 11, farbe = Color("#5e4630"), hell = Color("#a08660"), ringe = 1, ringtiefe = 0.16, rillen = 0.04, wurzeln = 7, ansatz = 0.7, fusshoehe = 0.35})
	var kopf := fuss_kurve[-1]
	# Trockene Wedel hängen unter der Krone.
	for i: int in 4 if not ferne else 0:
		var a := i * 2.1 + 0.6
		wedel(kopf - Vector3.UP * 0.1, Vector3(cos(a), 0, sin(a)), lang * 0.55, -0.6, 0.9, [Color("#6a4a28"), Color("#a8844a")], {paare = 9, fieder = 0.3, breit = 0.028, haengen = 0.9})
	if ferne:
		zahl = roundi(zahl * 0.75)
	for i in zahl:
		var a := i * 2.39996
		var t := (i + 0.5) / zahl
		wedel(kopf + Vector3.UP * 0.08, Vector3(cos(a), 0, sin(a)), lang * zufall(0.88, 1.08), lerpf(0.1, 1.15, t), lerpf(1.45, 2.1, t), farben, {paare = 20, fieder = 0.66, breit = 0.045, haengen = 0.5, v = 0.12, rippe_dick = 0.032, rippe = Color("#7a8a3a"), fern_paare = 6})
	for i in nuesse:
		var a := TAU * i / nuesse + 0.4
		kugel(kopf + Vector3(cos(a) * 0.2, -0.16 - 0.06 * (i % 2), sin(a) * 0.2), 0.13, Color("#5a3a20") if i % 3 else Color("#7a8a34"), HOLZ, 8, 6)


func b_palm() -> void:
	_palme(kurve(Vector3(0, -0.19, 0), Vector3(-0.15, 2.2, 0), Vector3(0.5, 4.3, 0), Vector3(1.2, 5.55, 0), 38 if not ferne else 5, 1.1), 0.2, 13, 2.75, [Color("#1c7424"), Color("#6cc02c")], 5)


func b_palm2() -> void:
	_palme(kurve(Vector3(0, -0.17, 0), Vector3(0.12, 1.4, 0), Vector3(-0.3, 2.9, 0), Vector3(-0.75, 3.85, 0), 28 if not ferne else 4, 1.1), 0.21, 12, 2.45, [Color("#277e28"), Color("#88cc34")], 4)


func b_farn() -> void:
	for i: int in 13 if not ferne else 7:
		var a := i * 2.39996
		var t := float(i % 13) / 13.0
		wedel(Vector3(cos(a), 0, sin(a)) * 0.04 - Vector3.UP * 0.05, Vector3(cos(a), 0, sin(a)), 1.25 * zufall(0.85, 1.08), lerpf(0.55, 1.25, t), lerpf(1.1, 1.9, t), [Color("#1f5e26"), Color("#6aac3e")], {paare = 13, fieder = 0.3, breit = 0.036, haengen = 0.12, vor = 0.4, v = 0.05, rippe_dick = 0.016, fern_paare = 4})
	# Junge Triebe, noch eingerollt.
	for i: int in 3 if not ferne else 0:
		var d := Vector3(cos(i * 2.1 + 0.5), 0, sin(i * 2.1 + 0.5))
		var weg := PackedVector3Array([d * 0.05])
		for k in 9:
			var w := 1.45 + k * k * 0.075
			weg.append(weg[-1] + (d * cos(w) + Vector3.UP * sin(w)) * lerpf(0.13, 0.03, k / 9.0))
		rohr(weg, 0.02, 0.01, {seiten = 4, farbe = Color("#6a9a3a"), rillen = 0.0, haut = BLATTWERK})


func b_gluehfarn() -> void:
	for i: int in 12 if not ferne else 7:
		var a := i * 2.39996
		var t := float(i % 12) / 12.0
		wedel(Vector3(cos(a), 0, sin(a)) * 0.04 - Vector3.UP * 0.08, Vector3(cos(a), 0, sin(a)), 1.2 * zufall(0.85, 1.05), lerpf(0.45, 1.15, t), lerpf(1.1, 1.8, t), [Color("#0c4a5a"), Color("#3cc8ae")], {paare = 13, fieder = 0.3, breit = 0.038, haengen = 0.12, vor = 0.4, v = 0.05, rippe = Color(0.35, 0.95, 0.8, 0.0), rippe_dick = 0.013, fern_paare = 4})
	for i in 4:
		var d := Vector3(cos(i * 1.6), 0, sin(i * 1.6))
		var hoch := 0.72 + 0.1 * (i % 3)
		rohr(kurve(Vector3.ZERO, Vector3.UP * hoch * 0.5 + d * 0.05, Vector3.UP * hoch * 1.05 + d * 0.15, Vector3.UP * hoch + d * 0.45, 5 if not ferne else 2), 0.016, 0.01, {seiten = 4, farbe = Color("#1f7a78"), rillen = 0.0, haut = BLATTWERK})
		kugel(Vector3.UP * (hoch - 0.05) + d * 0.46, 0.085, Color(1.0, 0.92, 0.55, 0.0), 0.0, 8, 6)
		for k: int in 5 if not ferne else 0:
			var w := TAU * k / 5
			var e := Vector3(cos(w), 0, sin(w))
			blatt(Vector3.UP * (hoch + 0.04) + d * 0.46, e * 0.1 + Vector3.DOWN * 0.07, e + Vector3.UP, 0.035, e + Vector3.UP, Color("#2a8a80"), 0.0, true, BLATTWERK)


func b_urfarn() -> void:
	var stamm := kurve(Vector3(0, -0.03, 0), Vector3(-0.1, 1.0, 0), Vector3(0.15, 2.0, 0), Vector3(0.05, 2.85, 0), 26 if not ferne else 4)
	rohr(stamm, 0.24, 0.17, {seiten = 12, farbe = Color("#3a281a"), hell = Color("#7a5c3a"), ringe = 1, ringtiefe = 0.12, rillen = 0.12, wurzeln = 6, ansatz = 0.7, fusshoehe = 0.4, moos = Color("#5a7a34")})
	var kopf := stamm[-1]
	for i: int in 15 if not ferne else 10:
		var a := i * 2.39996
		var t := fmod(i * 0.37, 1.0)
		wedel(kopf, Vector3(cos(a), 0, sin(a)), 2.65 * zufall(0.88, 1.05), lerpf(0.25, 1.15, t), lerpf(1.3, 1.9, t), [Color("#1a5a26"), Color("#66a83c")], {paare = 20, fieder = 0.62, breit = 0.062, haengen = 0.2, vor = 0.35, v = 0.08, rippe = Color("#4a3a22"), rippe_dick = 0.03, fern_paare = 6})
	for i: int in 4 if not ferne else 0:
		var d := Vector3(cos(i * 1.7 + 0.5), 0, sin(i * 1.7 + 0.5))
		var weg := PackedVector3Array([kopf + d * 0.08])
		for k in 10:
			var w := 1.4 + k * k * 0.07
			weg.append(weg[-1] + (d * cos(w) + Vector3.UP * sin(w)) * lerpf(0.26, 0.06, k / 10.0))
		rohr(weg, 0.04, 0.02, {seiten = 5, farbe = Color("#7a9a3a"), rillen = 0.0, haut = BLATTWERK})


func b_bananenstaude() -> void:
	var stamm := kurve(Vector3(0, -0.13, 0), Vector3(0.06, 0.5, 0), Vector3(-0.05, 1.0, 0), Vector3(0.03, 1.6, 0), 11 if not ferne else 3)
	rohr(stamm, 0.16, 0.1, {seiten = 11, farbe = Color("#5a6a30"), hell = Color("#a0a858"), rillen = 0.08, wurzeln = 5, ansatz = 0.4, haut = BLATTWERK, drehung = 0.8})
	for i: int in 10 if not ferne else 7:
		var a := i * 2.39996
		var t := fmod(i * 0.37 + 0.1, 1.0)
		var flach := Vector3(cos(a), 0, sin(a))
		var fuss := stamm[-1] - Vector3.UP * 0.08
		var steig := lerpf(0.75, 1.4, t)
		var ansatz := fuss + (flach * cos(steig) + Vector3.UP * sin(steig)) * 0.22
		rohr(PackedVector3Array([fuss, ansatz]), 0.045, 0.03, {seiten = 5, farbe = Color("#8aa84a"), rillen = 0.0, haut = BLATTWERK})
		var gruen: Color = Color("#2c7e28").lerp(Color("#4a9a30"), rng.randf())
		flaeche(ansatz, flach, 1.65 * zufall(0.88, 1.05), 0.33, steig, lerpf(1.55, 2.0, t), 0.32, gruen, ton(gruen, 1.35).lerp(Color("#a8cc4c"), 0.35), {reihen = 9, spalten = 4, fern_reihen = 4, wellen = 0.07, ansatz = 0.1, bauch = 0.75, zipfel = 0.16})
	# Bananen in Kränzen, darunter die Blüte.
	var d := Vector3(0.75, 0, 0.2).normalized()
	var haken := kurve(stamm[-1], stamm[-1] + d * 0.35 + Vector3.UP * 0.12, stamm[-1] + d * 0.5 - Vector3.UP * 0.15, stamm[-1] + d * 0.45 - Vector3.UP * 0.75, 6 if not ferne else 2)
	rohr(haken, 0.03, 0.02, {seiten = 5, farbe = Color("#7a8a3a"), rillen = 0.0, haut = BLATTWERK})
	for lage: int in 3 if not ferne else 1:
		var mitte := stamm[-1] + d * 0.46 - Vector3.UP * (0.24 + 0.15 * lage)
		for k in 7:
			var w := TAU * k / 7 + lage * 0.4
			var e := Vector3(cos(w), 0, sin(w))
			rohr(kurve(mitte + e * 0.03, mitte + e * 0.13 - Vector3.UP * 0.03, mitte + e * 0.15 + Vector3.UP * 0.06, mitte + e * 0.12 + Vector3.UP * 0.15, 3), 0.028, 0.012, {seiten = 5, farbe = Color("#e8c030"), hell = Color("#f4dc58"), rillen = 0.0, haut = 5.0})
	kugel(haken[-1] - Vector3.UP * 0.06, 0.1, Color("#8a2450"), BLATTWERK, 7, 6)


func b_neonpalme() -> void:
	var stamm := kurve(Vector3(0, 0.1, 0), Vector3(0.1, 1.3, 0), Vector3(-0.15, 2.4, 0), Vector3(0.1, 3.45, 0), 14 if not ferne else 4)
	rohr(stamm, 0.095, 0.075, {seiten = 9, farbe = Color(0.95, 0.22, 0.72, 0.0), hell = Color(1.0, 0.45, 0.85, 0.0), rillen = 0.0, haut = 0.0, drehung = 0.0})
	var b := M.new()
	b.lathe([Vector2(0, 0.0), Vector2(0.58, 0.0), Vector2(0.62, 0.08), Vector2(0.6, 0.26), Vector2(0.46, 0.34), Vector2(0.2, 0.36), Vector2(0, 0.36)], 20, Color("#1c1c4a"), M.METALL, 0.6)
	for k: int in 5 if not ferne else 3:
		var t := (k + 0.6) / 5.0
		var p := stamm[int(t * (stamm.size() - 1))]
		b.ring(p, 0.135, 0.03, Vector3.UP, Color("#ffd84a"), M.LACK, -1.0, 14)
	b.ring(Vector3(0, 0.3, 0), 0.52, 0.025, Vector3.UP, Color("#38e0ff"), M.LACK, -1.0, 20)
	dazu(b, 0.0)
	for i: int in 9 if not ferne else 7:
		var a := TAU * i / (9.0 if not ferne else 7.0)
		var gruen := Color(0.3, 0.95, 0.55, 0.0)
		wedel(stamm[-1], Vector3(cos(a), 0, sin(a)), 2.3, 0.95 if i % 2 else 0.6, 2.0, [gruen, Color(0.35, 0.85, 0.95, 0.0) if i % 2 else Color(0.55, 1.0, 0.5, 0.0)], {paare = 11, fieder = 0.5, breit = 0.018, haengen = 0.6, v = 0.0, rippe = gruen, rippe_dick = 0.035, haut = 0.0, fern_paare = 5})
	kugel(stamm[-1], 0.16, Color(1.0, 0.75, 0.3, 0.0), 0.0, 9, 6)


# --- Wasserfall, Dschungel, Dinotal ---

func b_weide() -> void:
	var stamm := kurve(Vector3(0, -0.24, 0), Vector3(-0.25, 0.9, 0.1), Vector3(0.35, 1.8, 0), Vector3(0.0, 2.9, 0), 11 if not ferne else 4, 1.5)
	var ballen := ring(5, 4.1, 1.25, Vector3(1.05, 0.72, 1.05), 0.12) + [[Vector3(0, 4.75, 0), Vector3(1.15, 0.72, 1.15)]]
	laubbaum(stamm, 0.36, 0.22, ballen, {farbe = Color("#4e4234"), hell = Color("#7e6c54"), wurzeln = 6, moos = Color("#5c7e38"), seiten = 14, rillen = 0.13, drehung = 0.5},
		{farben = [Color("#2a6a2a"), Color("#48903a"), Color("#74ae48"), Color("#a0c85c")], kern = Color("#2a6428"), lang = 0.36, breit = 0.062, dichte = 16.0, haengen = 0.9, faecher = 0.8, tiefe = 0.6})
	# Hängende Ruten mit schmalen Blättern.
	var ruten := 58 if not ferne else 26
	for i in ruten:
		var a := i * 2.39996
		var ab := sqrt(zufall(0.25, 1.0)) * 2.15
		var d := Vector3(cos(a), 0, sin(a))
		var oben := Vector3(0, 4.75 - ab * ab * 0.17, 0) + d * ab
		var unten := zufall(0.75, 2.0)
		var stuecke := 15 if not ferne else 3
		var c := Color("#3e8634").lerp(Color("#84b84a"), rng.randf())
		var p := oben
		for k in stuecke:
			var t := float(k) / stuecke
			var q := Vector3(0, lerpf(oben.y, unten, (k + 1.0) / stuecke), 0) + d * (ab + 0.62 * sqrt((k + 1.0) / stuecke))
			var quer := d.cross(Vector3.UP) * (1.0 if k % 2 else -1.0)
			var n := d * 0.9 + Vector3.UP * 0.35
			if ferne:
				blatt(p, (q - p) * 1.15, d, 0.12 * (1.1 - 0.5 * t), n, ton(c, 0.95), 0.12 * (1.0 - t), true, BLATTWERK, 0.2, 0.5)
			else:
				blatt(p, (q - p) * 1.25 + quer * zufall(0.04, 0.13) + d * zufall(-0.03, 0.08), d + quer * 0.3, 0.043, n + quer * 0.3, ton(c, zufall(0.85, 1.12)), 0.22 * (1.0 - t), true, BLATTWERK, 0.3, 0.45)
			p = q


## Liane: hängt durch, mit kleinen Blättern.
func _liane(von: Vector3, lang: float, farbe: Color) -> void:
	var weg := kurve(von, von + Vector3(zufall(-0.3, 0.3), -lang * 0.3, zufall(-0.3, 0.3)), von + Vector3(zufall(-0.4, 0.4), -lang * 0.7, zufall(-0.4, 0.4)), von - Vector3.UP * lang, 6 if not ferne else 2)
	rohr(weg, 0.03, 0.015, {seiten = 4 if not ferne else 6, farbe = Color("#5a5a30"), rillen = 0.0})
	for k: int in 12 if not ferne else 4:
		var t := (k + 0.5) / (12.0 if not ferne else 4.0)
		var a := k * 2.4
		var d := Vector3(cos(a), 0, sin(a))
		blatt(weg[int(t * (weg.size() - 1))].lerp(weg[mini(int(t * (weg.size() - 1)) + 1, weg.size() - 1)], fmod(t * (weg.size() - 1), 1.0)), (d * 0.7 + Vector3.DOWN * 0.7) * (0.24 if not ferne else 0.4), d + Vector3.UP * 0.5, 0.07 if not ferne else 0.13, d + Vector3.UP * 0.4, ton(farbe, zufall(0.8, 1.15)), 0.1, true, BLATTWERK)


func b_urwaldriese() -> void:
	var stamm := kurve(Vector3(0, -0.3, 0), Vector3(0.2, 2.2, 0), Vector3(-0.25, 4.4, 0.1), Vector3(0.0, 6.6, 0), 15 if not ferne else 5, 1.7)
	var ballen := ring(7, 8.2, 2.75, Vector3(1.45, 0.85, 1.45), 0.12) + ring(4, 9.35, 1.35, Vector3(1.5, 0.95, 1.5), 0.12, 0.5) + [[Vector3(0, 10.2, 0), Vector3(1.35, 0.85, 1.35)]]
	laubbaum(stamm, 0.52, 0.36, ballen, {farbe = Color("#4a3a2a"), hell = Color("#7c6446"), wurzeln = 7, ansatz = 2.6, fusshoehe = 2.3, moos = Color("#4e7a30"), seiten = 21, rillen = 0.1},
		{farben = [Color("#1c5a22"), Color("#2f7a2a"), Color("#4a9a34"), Color("#74b844")], tupfer = [Color("#a0cc54"), Color("#c8583a")], tupfer_anteil = 0.05, kern = Color("#1e5426"), lang = 0.46, breit = 0.15, dichte = 6.6, tiefe = 0.55, fern_dichte = 0.36, fern_lang = 1.5, fern_breit = 2.1})
	for i: int in 9 if not ferne else 5:
		var a := i * 2.39996
		var ab := zufall(1.4, 3.6)
		_liane(Vector3(cos(a) * ab, 7.9, sin(a) * ab), zufall(2.2, 4.6), Color("#5a9a3a"))


func b_araukarie() -> void:
	var stamm := kurve(Vector3(0, -0.25, 0), Vector3(0.08, 2.4, 0), Vector3(-0.1, 5.0, 0), Vector3(0.0, 8.0, 0), 16 if not ferne else 5, 1.4)
	var holz := {farbe = Color("#4a3a30"), hell = Color("#7a6250"), wurzeln = 6, seiten = 14, rillen = 0.12, ansatz = 1.4}
	rohr(stamm, 0.3, 0.1, holz)
	var ballen := []
	for stufe: Array in [[8, 5.55, 2.1, 0.0], [7, 6.4, 1.65, 0.4], [6, 7.2, 1.15, 0.1], [4, 7.9, 0.62, 0.5]]:
		var kranz := ring(stufe[0], stufe[1], stufe[2], Vector3(0.68, 0.33, 0.68), 0.1, stufe[3])
		if not ferne or stufe[1] < 7.0:
			for b: Array in kranz:
				var d: Vector3 = (b[0] * Vector3(1, 0, 1)).normalized()
				var w := holz.duplicate()
				w.seiten = 5
				w.erase("wurzeln")
				rohr(kurve(Vector3(0, stufe[1] - 0.75, 0), d * stufe[2] * 0.5 + Vector3.UP * (stufe[1] - 0.85), d * stufe[2] * 0.9 + Vector3.UP * (stufe[1] - 0.6), b[0], 4 if not ferne else 2), 0.07, 0.03, w)
		ballen.append_array(kranz)
	ballen.append([Vector3(0, 8.35, 0), Vector3(0.6, 0.36, 0.6)])
	krone(ballen, {farben = [Color("#1c4e26"), Color("#2e6e30"), Color("#4c8c3c"), Color("#7aac4c")], kern = Color("#245a2c"), tiefe = 0.45, kern_gross = 0.66, art = "nadel", lang = 0.27, breit = 0.075, dichte = 14.0, blaetter = 5, sperrig = 1.0, haengen = -0.35, hoch = true, unten_duenn = 0.6, fern_dichte = 0.2, fern_lang = 1.7, fern_breit = 2.7})


# --- Weitere Laubbäume und Büsche ---

func b_pappel() -> void:
	var stamm := kurve(Vector3(0, -0.13, 0), Vector3(0.05, 2.4, 0), Vector3(-0.05, 4.8, 0), Vector3(0, 7.0, 0), 13 if not ferne else 4, 1.5)
	rohr(stamm, 0.17, 0.04, {farbe = Color("#5c5044"), hell = Color("#8c7e6c"), wurzeln = 5, seiten = 11, ansatz = 1.2})
	var ballen := []
	for i in 9:
		var t := i / 8.0
		var dick := lerpf(0.72, 0.36, pow(t, 1.6)) * (0.85 if i == 0 else 1.0)
		var a := i * 2.39996
		ballen.append([Vector3(cos(a) * 0.17 * (1.0 - t * 0.6), lerpf(1.6, 7.25, t), sin(a) * 0.17 * (1.0 - t * 0.6)), Vector3(dick, 0.72, dick)])
	krone(ballen, {farben = [Color("#256a28"), Color("#3f8a30"), Color("#64a63a"), Color("#94c44e")], tupfer = [Color("#c0d860")], tupfer_anteil = 0.06, kern = Color("#1a4a20"), lang = 0.25, breit = 0.075, dichte = 27.2, haengen = -0.7, hoch = true, faecher = 0.7, sperrig = 0.5})


func b_kiefer() -> void:
	var stamm := kurve(Vector3(0, -0.14, 0), Vector3(-0.22, 1.8, 0), Vector3(0.25, 3.6, 0.05), Vector3(0.05, 5.4, 0), 14 if not ferne else 5, 1.4)
	var holz := {farbe = Color("#6e3f26"), hell = Color("#b0683c"), wurzeln = 5, seiten = 13, rillen = 0.13, ansatz = 1.3}
	rohr(stamm, 0.24, 0.1, holz)
	var ballen := [[Vector3(0.05, 6.15, 0), Vector3(0.8, 0.42, 0.75)], [Vector3(-0.45, 5.6, 0.35), Vector3(0.7, 0.36, 0.7)], [Vector3(0.6, 5.35, -0.3), Vector3(0.75, 0.34, 0.7)], [Vector3(-0.85, 4.45, -0.35), Vector3(0.75, 0.34, 0.72)], [Vector3(1.15, 3.95, 0.3), Vector3(0.82, 0.34, 0.75)], [Vector3(-0.35, 4.0, 0.95), Vector3(0.66, 0.3, 0.62)], [Vector3(0.1, 4.75, -0.95), Vector3(0.68, 0.3, 0.62)]]
	for b: Array in ballen:
		aeste(Vector3(0.03, minf(b[0].y - 0.55, 5.2), 0), Vector3(b[0].x, 0.8, b[0].z).normalized(), [b], 0.075, holz)
	krone(ballen, {farben = [Color("#1f5030"), Color("#33703a"), Color("#548e44"), Color("#82ac54")], kern = Color("#265c38"), tiefe = 0.5, kern_gross = 0.62, art = "nadel", lang = 0.26, breit = 0.05, dichte = 30.0, blaetter = 7, sperrig = 1.3, haengen = -0.4, hoch = true, unten_duenn = 0.45, fern_dichte = 0.26, fern_lang = 1.5, fern_breit = 2.4})


func b_wolkenbaum() -> void:
	var stamm := kurve(Vector3(0, -0.19, 0), Vector3(1.0, 1.0, 0.1), Vector3(-1.05, 2.0, -0.1), Vector3(0.35, 3.6, 0), 15 if not ferne else 6, 1.2)
	var holz := {farbe = Color("#54402e"), hell = Color("#8a6a4c"), wurzeln = 6, seiten = 13, rillen = 0.14, drehung = 1.2, ansatz = 1.5}
	rohr(stamm, 0.29, 0.13, holz)
	var ballen := [[Vector3(0.4, 4.0, 0), Vector3(1.2, 0.5, 0.95)], [Vector3(-0.2, 4.15, 0.2), Vector3(0.7, 0.36, 0.7)], [Vector3(-1.35, 3.1, 0.05), Vector3(0.95, 0.4, 0.8)], [Vector3(1.45, 2.55, 0), Vector3(0.95, 0.38, 0.8)], [Vector3(-0.8, 1.85, 0.2), Vector3(0.52, 0.25, 0.45)]]
	aeste(stamm[-1], Vector3(0.3, 1, 0).normalized(), [ballen[0]], 0.12, holz)
	aeste(Vector3(-0.12, 2.75, 0), Vector3(-0.8, 0.5, 0).normalized(), [ballen[2]], 0.12, holz)
	aeste(Vector3(0.15, 1.75, 0), Vector3(0.8, 0.5, 0).normalized(), [ballen[3]], 0.13, holz)
	aeste(Vector3(0.1, 1.4, 0), Vector3(-0.8, 0.4, 0).normalized(), [ballen[4]], 0.08, holz)
	krone(ballen, {farben = [Color("#155a44"), Color("#217a54"), Color("#3c9a5e"), Color("#74bc74")], tupfer = [Color("#a8d888"), Color("#f0b8d0")], tupfer_anteil = 0.06, kern = Color("#1c6048"), tiefe = 0.5, kern_gross = 0.66, art = "nadel", lang = 0.2, breit = 0.056, dichte = 34.0, blaetter = 6, sperrig = 1.3, haengen = -0.3, hoch = true, unten_duenn = 0.55, fern_dichte = 0.3, fern_lang = 1.5, fern_breit = 1.8})


func b_windbaum() -> void:
	var stamm := kurve(Vector3(0, -0.17, 0), Vector3(0.05, 1.3, 0), Vector3(0.6, 2.3, 0), Vector3(1.75, 2.75, 0), 13 if not ferne else 5, 1.3)
	var ballen := [[Vector3(1.6, 3.05, 0.1), Vector3(0.85, 0.5, 0.8)], [Vector3(2.35, 3.3, -0.2), Vector3(1.0, 0.52, 0.85)], [Vector3(2.5, 2.95, 0.4), Vector3(0.95, 0.42, 0.6)], [Vector3(3.3, 3.3, 0.05), Vector3(0.85, 0.38, 0.65)], [Vector3(3.9, 3.2, 0.0), Vector3(0.5, 0.24, 0.4)]]
	laubbaum(stamm, 0.28, 0.15, ballen, {farbe = Color("#5c5248"), hell = Color("#948674"), wurzeln = 6, seiten = 13, rillen = 0.14, drehung = 0.8},
		{farben = [Color("#255a34"), Color("#3a7840"), Color("#5e964c"), Color("#8cb45e")], tupfer = [Color("#b8c86c")], tupfer_anteil = 0.06, kern = Color("#1a4228"), lang = 0.25, breit = 0.07, dichte = 32.0, haengen = 0.05, sperrig = 0.55, wind = Vector3(0.9, 0.05, 0)})


func b_ginster() -> void:
	var ballen := [[Vector3(0.05, 0.72, 0), Vector3(0.62, 0.6, 0.6)]] + ring(5, 0.44, 0.62, Vector3(0.48, 0.42, 0.48), 0.18)
	_buschholz(5, Color("#4a4a2c"))
	krone(ballen, {farben = [Color("#2a5424"), Color("#40702c"), Color("#5e8a34"), Color("#80a640")], kern = Color("#1c3c1a"), art = "nadel", lang = 0.2, breit = 0.045, dichte = 42.0, blaetter = 5, sperrig = 1.4, haengen = -0.3, hoch = true})
	blueten(ballen, 230, 0.06, [Color("#ffd21e"), Color("#ffe450"), Color("#f4b412")], Color("#c87a10"), 1.12)


# --- Kahle und seltsame Bäume ---

func b_aschebaum() -> void:
	_kahl(5.4, 0.34, 0.3, {farbe = Color("#201c20"), hell = Color("#4c464a"), wurzeln = 5, seiten = 13, rillen = 0.16, ansatz = 1.9}, 0, Color("#ff7a20"))


func b_aschebaum2() -> void:
	var enden := _kahl(4.5, 0.32, 0.4, {farbe = Color("#241e1e"), hell = Color("#544a48"), wurzeln = 6, seiten = 13, rillen = 0.16, ansatz = 1.8}, 1, Color("#ff5a14"))
	# Letzte Blätter glimmen noch.
	for i: int in 90 if not ferne else 22:
		var e: Array = enden[i % enden.size()]
		var d := Vector3(zufall(-1, 1), zufall(-0.6, 0.6), zufall(-1, 1)).normalized()
		var c: Color = [Color("#ff7a1e"), Color("#ffb03a"), Color("#e8401a")][i % 3]
		blatt(e[0] + d * 0.07, d * (0.17 if not ferne else 0.3) + Vector3.DOWN * 0.06, Vector3.UP + d * 0.3, 0.055 if not ferne else 0.1, d + Vector3.UP, Color(c, 0.0) if i % 2 else c, 0.0, true, BLATTWERK)


## Kahler Baum: Stamm, der sich in Geäst auflöst. Liefert die Zweigenden.
func _kahl(hoch: float, dick: float, knorrig: float, holz: Dictionary, seite: int, kind_glut := Color(0, 0, 0, 0)) -> Array:
	var enden := []
	var oben := Vector3(0.12 if seite else -0.08, hoch * 0.45, 0.05)
	var stamm := kurve(Vector3(0, -0.35, 0), Vector3(-0.2, hoch * 0.15, 0.1), Vector3(0.28, hoch * 0.3, -0.1), oben, 11 if not ferne else 4, 1.5)
	rohr(stamm, dick, dick * 0.62, holz)
	if kind_glut.a > 0.0:
		# Glühende Risse in der Rinde, im Zickzack.
		for i: int in 7 if not ferne else 3:
			var a := i * 2.39996 + 0.4
			var p := lerpf(0.3, 0.78, fmod(i * 0.37, 1.0)) * (stamm.size() - 1)
			for k: int in 5 if not ferne else 2:
				var j := clampf(p + k * (0.42 if not ferne else 0.5), 0.0, stamm.size() - 1.01)
				var mitte := stamm[int(j)].lerp(stamm[int(j) + 1], fmod(j, 1.0))
				var d := Vector3(cos(a + sin(k * 2.0) * 0.12), 0, sin(a + sin(k * 2.0) * 0.12))
				var r := lerpf(dick, dick * 0.62, pow(j / (stamm.size() - 1), 0.85)) * 1.13
				var weiter := Vector3.UP * hoch * 0.05 + Vector3(-d.z, 0, d.x) * (0.05 if k % 2 else -0.05)
				blatt(mitte + d * r, weiter, d, 0.032 * (1.2 - 0.15 * k), d, Color(kind_glut, 0.0), 0.0, false, 0.0, 0.1, 0.5)
	var w := holz.duplicate()
	for i: int in 4 if not ferne else 3:
		var a := TAU * i / (4.0 if not ferne else 3.0) + seite
		geaest(oben - Vector3.UP * 0.1, Vector3(cos(a) * 0.75, 1.0, sin(a) * 0.75), hoch * 0.24, dick * 0.44, 3 if not ferne else 2, w, knorrig, enden)
	geaest(stamm[int(stamm.size() * 0.72)], Vector3(1.0, 0.6, 0.2 - seite), hoch * 0.24, dick * 0.36, 2, w, knorrig, enden)
	return enden


func b_spukbaum() -> void:
	_kahl(5.6, 0.4, 0.62, {farbe = Color("#231d2a"), hell = Color("#544a5c"), wurzeln = 6, seiten = 15, rillen = 0.17, ansatz = 2.0, drehung = 1.3, moos = Color("#3c4a34")}, 0)
	# Ein Gesicht im Stamm: glühende Augen und ein gezackter Mund.
	var schwarz := Color("#08060a")
	for seite: float in [-1.0, 1.0]:
		var auge := Vector3(0.15 * seite, 1.62, 0.36)
		var n := Vector3(0.35 * seite, 0.1, 1.0)
		blatt(auge + Vector3(-0.13 * seite, -0.07, 0.02), Vector3(0.27 * seite, 0.16, -0.03), n, 0.085, n, schwarz, 0.4, false, 0.0, 0.0, 0.5)
		blatt(auge + Vector3(-0.09 * seite, -0.05, 0.045), Vector3(0.19 * seite, 0.11, -0.02), n, 0.045, n, Color(1.0, 0.68, 0.12, 0.0), 0.0, false, 0.0, 0.2, 0.5)
	for k in 5:
		var x := (k - 2) * 0.085
		var n := Vector3(x, 0, 1)
		blatt(Vector3(x, 1.37 - 0.05 * absf(k - 2.0) + 0.04, 0.4 - x * x), Vector3(0.0, -0.17, 0.02), n, 0.05, n, Color(0.95, 0.5, 0.08, 0.0) if k % 2 == 0 else schwarz, 0.0, false, 0.0, 0.0, 0.4)


func b_dornbusch() -> void:
	for i: int in 9 if not ferne else 6:
		var a := i * 2.39996
		var d := Vector3(cos(a), 0, sin(a))
		var weit := zufall(0.9, 1.5)
		var hoch := zufall(0.9, 1.75)
		var weg := kurve(d * 0.08 - Vector3.UP * 0.08, d * weit * 0.1 + Vector3.UP * hoch, d * weit * 0.75 + Vector3.UP * hoch * 1.25, d * weit + Vector3.UP * zufall(0.05, 0.5), 9 if not ferne else 4)
		rohr(weg, 0.085, 0.014, {seiten = 7, farbe = Color("#2a1e24"), hell = Color("#5a4048"), rillen = 0.15, haut = HOLZ, schatten = 0.1})
		for k: int in 14 if not ferne else 4:
			var t := (k + 0.7) / (14.5 if not ferne else 4.5) * (weg.size() - 1)
			var p := weg[int(t)].lerp(weg[mini(int(t) + 1, weg.size() - 1)], fmod(t, 1.0))
			var vor := (weg[mini(int(t) + 1, weg.size() - 1)] - weg[int(t)]).normalized()
			var raus := vor.cross(Vector3(cos(k * 2.4), sin(k * 2.4), sin(k * 1.3))).normalized()
			for dreh in 2:
				spitze(p, raus * zufall(0.13, 0.22) + vor * 0.04, vor if dreh == 0 else vor.cross(raus), 0.022 if not ferne else 0.03, raus, Color("#8a7468"), 0.0, true, HOLZ)
			if k % 2 == 0:
				blatt(p, (raus * -1.0 + vor * 0.6 + Vector3.DOWN * 0.2).normalized() * zufall(0.14, 0.24), Vector3.UP + raus * 0.3, 0.05 if not ferne else 0.08, Vector3.UP + raus * -0.4, [Color("#7a2450"), Color("#a03a5c"), Color("#5a5a34")][(k / 2 + i) % 3], 0.05, true, BLATTWERK)


func b_zuckerbaum() -> void:
	var stamm := kurve(Vector3(0, 0, 0), Vector3(0, 0.7, 0), Vector3(0, 1.4, 0), Vector3(0, 2.3, 0), 22 if not ferne else 5)
	var start := P.size()
	rohr(stamm, 0.15, 0.13, {seiten = 16, farbe = Color.WHITE, hell = Color.WHITE, rillen = 0.0, haut = 0.0, drehung = 4.0 if not ferne else 1.0})
	var seiten := 16 if not ferne else 6
	for i in range(start, P.size()):
		C[i] = M.shade(Color("#f8f2f0") if (i - start) % (seiten / 2) < seiten / 4 else Color("#e8405c"), 0.7)
	var ballen := [[Vector3(0, 3.35, 0), Vector3(1.15, 0.95, 1.05), Color("#f48cc8")], [Vector3(0.62, 3.95, -0.1), Vector3(0.72, 0.62, 0.7), Color("#f8a4d4")], [Vector3(-0.55, 4.0, 0.15), Vector3(0.75, 0.66, 0.72), Color("#f07cbe")], [Vector3(-1.0, 2.8, 0.2), Vector3(0.62, 0.52, 0.6), Color("#f8e08c")], [Vector3(1.0, 2.75, 0.1), Vector3(0.6, 0.5, 0.56), Color("#8ccef4")], [Vector3(0.1, 2.75, -0.8), Vector3(0.6, 0.5, 0.56), Color("#b4e8a4")]]
	for b: Array in ballen:
		var farbe: Color = b[2]
		var kugeln := M.new()
		kugeln.blob(b[0], b[1] * 0.94, farbe, M.FELL, 0.0, 0.34, ballen.find(b) + 3, 0.62 if not ferne else 1.1, func(_u: float, v: float) -> Color: return ton(farbe, lerpf(0.82, 1.08, v)))
		dazu(kugeln, 0.05)
		# Watte: kleine Bäusche brechen die Umrisse auf.
		for k: int in 6 if not ferne else 0:
			var d := Vector3(cos(k * 2.4 + 0.7), zufall(-0.5, 0.9), sin(k * 2.4 + 0.7)).normalized()
			var bausch := M.new()
			var c: Color = farbe.lightened(zufall(0.0, 0.3))
			bausch.blob(b[0] + d * b[1] * 0.8, b[1] * zufall(0.34, 0.48), c, M.FELL, 0.0, 0.4, k + 9, 0.4, func(_u: float, v: float) -> Color: return ton(c, lerpf(0.86, 1.06, v)))
			dazu(bausch, 0.0)
		for k: int in 7 if not ferne else 0:
			var d := Vector3(cos(k * 2.4), zufall(-0.4, 0.9), sin(k * 2.4)).normalized()
			kugel(b[0] + d * b[1] * 1.02, 0.055, M.shade([Color("#ff5a7a"), Color("#5ac8ff"), Color("#ffd84a"), Color("#8ae06a")][k % 4], 0.9), 0.0, 6, 4)


# --- Gräser, Blumen und andere größere Pflanzen ---

## Gebogener Halm, von beiden Seiten sichtbar.
func halm(fuss: Vector3, flach: Vector3, lang: float, steig: float, fall: float, breit: float, unten: Color, oben: Color) -> void:
	var teile := 3 if not ferne else 1
	var quer := flach.cross(Vector3.UP).normalized()
	var p := fuss
	var links := PackedInt32Array()
	var rechts := PackedInt32Array()
	var n := (Vector3.UP * 0.8 + flach * 0.45).normalized()
	for i in teile + 1:
		var t := float(i) / teile
		var w := steig - fall * t * t
		var c := unten.lerp(oben, t)
		var b := breit * (1.0 - t) * (1.0 + 0.6 * t)
		if i == teile:
			links.append(pkt(p, n, c, BLATTWERK, 0.0))
			break
		links.append(pkt(p - quer * b, n - quer * 0.3, c, BLATTWERK, 0.5 * (1.0 - t)))
		rechts.append(pkt(p + quer * b, n + quer * 0.3, ton(c, 0.88), BLATTWERK, 0.5 * (1.0 - t)))
		p += (flach * cos(w) + Vector3.UP * sin(w)) * lang / teile
	var vorn := Vector3.UP + flach * 0.01
	for i in teile:
		for richtung: float in [1.0, -1.0]:
			eck(links[i], rechts[i], links[i + 1], vorn * richtung)
			if i < teile - 1:
				eck(rechts[i], rechts[i + 1], links[i + 1], vorn * richtung)


func bueschel(mitte: Vector3, zahl: int, weit: float, lang: float, breit: float, farben: Array) -> void:
	if ferne:
		zahl = maxi(5, zahl * 2 / 5)
		breit *= 2.0
	for i in zahl:
		var a := i * 2.39996
		var ab := sqrt((i + 0.5) / zahl)
		var d := Vector3(cos(a), 0, sin(a))
		halm(mitte + d * weit * ab, d, lang * zufall(0.65, 1.1), lerpf(1.5, 1.05, ab) + zufall(-0.1, 0.1), zufall(0.3, 1.1), breit * zufall(0.8, 1.2), farben[0], (farben[1] as Color).lerp(farben[2], rng.randf()))


## Große gewölbte Blattfläche (Blütenblatt, Tulpenblatt, Tang). steig und fall wie beim Wedel, woelb hebt die Ränder.
func flaeche(von: Vector3, flach: Vector3, lang: float, breit: float, steig: float, fall: float, woelb: float, innen: Color, aussen: Color, wahl := {}) -> void:
	var reihen: int = wahl.get("reihen", 6) if not ferne else wahl.get("fern_reihen", 2)
	var spalten: int = wahl.get("spalten", 4) if not ferne else 2
	var haut: float = wahl.get("haut", BLATTWERK)
	var wellen: float = wahl.get("wellen", 0.0)
	var flecken: Color = wahl.get("flecken", Color(0, 0, 0, 0))
	var quer := flach.cross(Vector3.UP).normalized()
	var p := von
	var orte := PackedInt32Array()
	var hinten := PackedInt32Array()
	for r in reihen + 1:
		var t := float(r) / reihen
		var w := steig - fall * pow(t, 1.2)
		var d := flach * cos(w) + Vector3.UP * sin(w)
		var auf := quer.cross(d)
		var b := breit * pow(sin(PI * lerpf(wahl.get("ansatz", 0.12), 0.985, pow(t, wahl.get("bauch", 0.9)))), 0.7)
		for k in spalten + 1:
			var s := 2.0 * k / spalten - 1.0
			var q := p + quer * s * b + auf * (woelb * b * s * s + wellen * b * sin(t * 11.0 + s * 1.6 + von.x * 9.0))
			if absf(s) > 0.9 and r > 0 and r < reihen:
				q += d * float(wahl.get("zipfel", 0.0)) * b * (1.4 if (r + int(s > 0.0)) % 2 else -0.9) - quer * s * float(wahl.get("zipfel", 0.0)) * b * (1.0 if (r + int(s > 0.0)) % 2 else 0.0)
			var n := auf - quer * s * woelb * 1.4
			var c := innen.lerp(aussen, t)
			c = ton(c, 1.0 - 0.14 * (1.0 - absf(s)) if absf(s) < 0.01 else 1.0)
			if flecken.a > 0.0 and (r + k * 2) % 3 == 0 and r > 0 and r < reihen:
				c = flecken
			orte.append(pkt(q, n, c, haut, 0.4 * (1.0 - t) * (1.0 - t)))
			hinten.append(pkt(q, -n * 0.7 + Vector3.UP * 0.6, ton(c, 1.08), haut, 0.25 * (1.0 - t)))
		p += d * lang / reihen + quer * cos(t * 9.0 + von.x * 40.0) * float(wahl.get("schlingern", 0.0)) * lang / reihen
	for r in reihen:
		for k in spalten:
			var a := r * (spalten + 1) + k
			var oben := N[orte[a]] + N[orte[a + spalten + 2]]
			for ecken: Array in [[a, a + 1, a + spalten + 1], [a + 1, a + spalten + 2, a + spalten + 1]]:
				eck(orte[ecken[0]], orte[ecken[1]], orte[ecken[2]], oben)
				eck(hinten[ecken[0]], hinten[ecken[1]], hinten[ecken[2]], -oben)


## Blütenkopf auf einem Stiel: Kränze aus gewölbten Blütenblättern. offen = 0 geschlossen bis 1 flach.
func blume(mitte: Vector3, achse: Vector3, kraenze: Array, haut := BLATTWERK) -> void:
	# Erst aufrecht bauen, dann in die Richtung der Achse kippen.
	var start := P.size()
	for kranz: Dictionary in kraenze:
		var zahl: int = kranz.zahl if not ferne else maxi(4, kranz.zahl / 2 + 1)
		for i in zahl:
			var a: float = TAU * (i + float(kranz.get("versatz", 0.0))) / zahl
			flaeche(Vector3(cos(a), 0, sin(a)) * kranz.get("innen_r", 0.01) + Vector3.UP * kranz.get("hoehe", 0.0), Vector3(cos(a), 0, sin(a)), kranz.lang * zufall(0.92, 1.06), kranz.breit * (1.0 if not ferne else 1.5), kranz.steig + zufall(-0.08, 0.08), kranz.fall, kranz.get("woelb", 0.35), kranz.farben[0], kranz.farben[1], {reihen = kranz.get("reihen", 3), spalten = 2, haut = haut, fern_reihen = 1 if kranz.get("reihen", 3) < 4 else 2, bauch = kranz.get("bauch", 0.9)})
	var seite := achse.normalized().cross(Vector3.BACK if absf(achse.normalized().z) < 0.9 else Vector3.RIGHT).normalized()
	var dreh := Basis(seite, achse.normalized(), seite.cross(achse.normalized()))
	for i in range(start, P.size()):
		P[i] = mitte + dreh * P[i]
		N[i] = (dreh * N[i] + Vector3.UP * 0.45).normalized()


## Brett oder Erde als Kiste. Fern ohne Fasen und ohne Boden, nah mit dem Baukasten.
func kiste(b: RefCounted, mitte: Vector3, gross: Vector3, farbe: Color, haut: float, fase := 0.0) -> void:
	if not ferne:
		b.box(mitte, gross, farbe, haut, 0.0, Vector3.ZERO, fase)
		return
	for achse in 3:
		for vz: float in [-1.0, 1.0]:
			if achse == 1 and vz < 0.0:
				continue
			var n := Vector3.ZERO
			n[achse] = vz
			var u := Vector3.ZERO
			u[(achse + 1) % 3] = 1.0
			var v := n.cross(u)
			var ecken := PackedInt32Array()
			for e: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				ecken.append(pkt(mitte + (n + u * e.x + v * e.y) * gross * 0.5, n, farbe, haut, 0.1))
			eck(ecken[0], ecken[1], ecken[2], n)
			eck(ecken[0], ecken[2], ecken[3], n)


func stiel(von: Vector3, bis: Vector3, dick: float, farbe: Color, bogen := 0.12, seiten := 5) -> void:
	var weg := kurve(von, von + Vector3.UP * (bis.y - von.y) * 0.4, bis - Vector3.UP * (bis.y - von.y) * 0.35 + (bis - von) * Vector3(bogen, 0, bogen), bis, 5 if not ferne else 1)
	rohr(weg, dick, dick * 0.75, {seiten = seiten, farbe = farbe, rillen = 0.0, haut = BLATTWERK, schatten = 0.1})


func b_sunflower() -> void:
	for blume_: Array in [[Vector3(0, 0, 0), Vector3(0.02, 1.5, 0.08), 0.36, 0.0], [Vector3(-0.38, 0, 0.1), Vector3(-0.44, 1.02, 0.18), 0.28, 1.0], [Vector3(0.42, 0, -0.08), Vector3(0.5, 1.22, 0.02), 0.31, 2.0]]:
		var kopf: Vector3 = blume_[1]
		var gross: float = blume_[2]
		var achse := Vector3(sin(blume_[3] * 1.3) * 0.35, 0.55, 1.0).normalized()
		stiel(blume_[0], kopf - achse * 0.04, 0.03, Color("#4a7a2c"), 0.0, 6)
		blume(kopf, achse, [{zahl = 15, lang = gross, breit = 0.055, steig = 0.12, fall = 0.4, farben = [Color("#e88a08"), Color("#ffc810")], innen_r = 0.1, reihen = 2}, {zahl = 13, lang = gross * 0.85, breit = 0.055, steig = 0.5, fall = 0.4, farben = [Color("#d88408"), Color("#ffc81c")], innen_r = 0.09, versatz = 0.5, hoehe = 0.015, reihen = 2}])
		var b := M.new()
		b.place = Transform3D(Basis(Quaternion(Vector3.UP, achse)), kopf + achse * 0.005)
		b.blob(Vector3.ZERO, Vector3(0.145, 0.055, 0.145) * (gross / 0.32), Color("#4a2a14"), M.MOOS, 0.0, 0.1, 2, 0.55, func(_u: float, v: float) -> Color: return Color("#5c9434") if v < 0.42 else Color("#7a4a1c").lerp(Color("#3a2010"), smoothstep(0.6, 0.9, v)))
		dazu(b, 0.0)
		for k: int in 4 if not ferne else 2:
			var a: float = k * 2.2 + blume_[3]
			var p: Vector3 = (blume_[0] as Vector3).lerp(kopf, 0.2 + 0.17 * k)
			flaeche(p, Vector3(cos(a), 0, sin(a)), 0.36 - 0.04 * k, 0.12, 0.6, 1.3, 0.25, Color("#3a7a28"), Color("#6aac3c"), {reihen = 3, spalten = 2, fern_reihen = 1})


func b_grass() -> void:
	bueschel(Vector3.ZERO, 34, 0.2, 0.44, 0.017, [Color("#2c6a22"), Color("#58a034"), Color("#94c850")])
	for i in 3:
		var a := i * 2.2 + 0.5
		var fuss := Vector3(cos(a), 0, sin(a)) * 0.14
		var kopf := fuss * 1.8 + Vector3.UP * (0.3 + 0.05 * i)
		if not ferne:
			halm(fuss, Vector3(cos(a), 0, sin(a)), 0.32, 1.3, 0.1, 0.006, Color("#3a7a2a"), Color("#5a9a3a"))
		var c: Color = [Color("#ffffff"), Color("#ffd94a"), Color("#b48cf0")][i]
		for k: int in 7 if not ferne else 2:
			var w := TAU * k / 7
			var d := Vector3(cos(w), 0.25, sin(w)) if not ferne else Vector3(cos(k * PI), 0.0, sin(k * PI))
			blatt(kopf, d * 0.062, Vector3.UP, 0.019 if not ferne else 0.05, Vector3.UP, c, 0.0, not ferne, BLATTWERK, 0.2, 0.62)
		if not ferne:
			kugel(kopf + Vector3.UP * 0.012, 0.018, Color("#f0a820") if i != 1 else Color("#c87a14"), BLATTWERK, 5, 3)


func b_strandgras() -> void:
	var b := M.new()
	b.blob(Vector3(0, -0.06, 0), Vector3(0.85, 0.2, 0.82), Color("#e2cc98"), M.SAND, 0.0, 0.14, 4, 0.75 if not ferne else 1.0)
	dazu(b, 0.02)
	bueschel(Vector3(0, 0.08, 0), 40, 0.3, 0.72, 0.017, [Color("#6a7a38"), Color("#93a850"), Color("#d0c878")])
	bueschel(Vector3(0.36, 0.04, 0.22), 14, 0.12, 0.45, 0.014, [Color("#6a7a38"), Color("#93a850"), Color("#d0c878")])


func b_steppengras() -> void:
	bueschel(Vector3.ZERO, 46, 0.17, 0.66, 0.012, [Color("#7a5a28"), Color("#c09848"), Color("#e8cc80")])
	# Rispen
	for i: int in 7 if not ferne else 0:
		var a := i * 2.39996
		var d := Vector3(cos(a), 0, sin(a))
		var p := d * 0.2 + Vector3.UP * zufall(0.5, 0.62)
		halm(d * 0.06, d, 0.62, 1.4, 0.35, 0.005, Color("#a07a38"), Color("#d8b868"))
		for k in 5:
			blatt(p - Vector3.UP * k * 0.035, (d * zufall(0.2, 1.0) + Vector3(zufall(-0.6, 0.6), 0.7, zufall(-0.6, 0.6))) * 0.06, d + Vector3.UP, 0.011, d + Vector3.UP, Color("#f0dc9c"), 0.0, true)


func b_schilf() -> void:
	bueschel(Vector3.ZERO, 30, 0.42, 1.5, 0.028, [Color("#2f5e22"), Color("#5c9238"), Color("#a4b85c")])
	for i: int in 6 if not ferne else 4:
		var a := i * 2.39996 + 0.4
		var fuss := Vector3(cos(a), 0, sin(a)) * (0.1 + 0.075 * i)
		var hoch := 1.95 - 0.13 * ((i * 2) % 5)
		var kopf := fuss * 1.35 + Vector3.UP * hoch
		stiel(fuss, kopf, 0.014, Color("#6a8a3a"), 0.0, 4)
		rohr(PackedVector3Array([kopf - Vector3.UP * 0.4, kopf - Vector3.UP * 0.385, kopf - Vector3.UP * 0.22, kopf - Vector3.UP * 0.07, kopf - Vector3.UP * 0.045]) if not ferne else PackedVector3Array([kopf - Vector3.UP * 0.4, kopf - Vector3.UP * 0.05]), 0.044, 0.04, {seiten = 7, farbe = Color("#6a3c1a"), hell = Color("#8a5426"), rillen = 0.0, haut = float(M.FELL), kuppe = 0.04 if not ferne else 0.0001})
		spitze(kopf - Vector3.UP * 0.06, Vector3.UP * 0.16, Vector3.BACK, 0.009, Vector3.BACK, Color("#b08a4a"), 0.0, true)


func b_heide() -> void:
	for busch: Array in [[Vector3(-0.35, 0, 0.1), 0.32, 0.46, 0], [Vector3(0.38, 0, 0.12), 0.34, 0.54, 1], [Vector3(0.02, 0, -0.14), 0.28, 0.42, 2]]:
		var triebe := 19 if not ferne else 11
		for i in triebe:
			var a := i * 2.39996
			var ab := sqrt((i + 0.5) / triebe)
			var d := Vector3(cos(a), 0, sin(a))
			var fuss: Vector3 = busch[0] + d * ab * busch[1] * 0.45
			var weg := (d * ab * 0.55 + Vector3.UP).normalized() * float(busch[2]) * zufall(0.75, 1.1)
			var c: Color = [Color("#b04a96"), Color("#8a4ac0"), Color("#d070a8")][busch[3]]
			c = ton(c, zufall(0.8, 1.2))
			if ferne:
				spitze(fuss, weg * 0.8, d, 0.05, d + Vector3.UP * 0.6, Color("#4c6a34"), 0.3, true)
				blatt(fuss + weg * 0.35, weg * 0.75, d + Vector3.UP * 0.3, 0.05, d + Vector3.UP * 0.6, c, 0.1, true, BLATTWERK, 0.2, 0.6)
				continue
			spitze(fuss, weg, d, 0.012, d + Vector3.UP * 0.5, Color("#4c6a34"), 0.3, true)
			for k in 9:
				var t := lerpf(0.3, 1.0, k / 8.0)
				var w := k * 2.4 + i
				var e := Vector3(cos(w), 0.5, sin(w))
				blatt(fuss + weg * t, e * lerpf(0.09, 0.045, t), Vector3.UP * 0.4 + e, 0.03, e + Vector3.UP * 0.4, Color("#5a7a3a") if k < 2 else ton(c, lerpf(0.75, 1.25, t)), 0.25 * (1.0 - t))


func _blumengruppe(koepfe: Array, stiel_farbe: Color, stiel_dick: float, kopf_bau: Callable) -> void:
	for i in koepfe.size():
		var fuss := Vector3(koepfe[i][0], 0, koepfe[i][1])
		var kopf := Vector3(koepfe[i][2], koepfe[i][3], koepfe[i][4])
		stiel(fuss, kopf, stiel_dick, stiel_farbe)
		kopf_bau.call(kopf, (kopf - fuss + Vector3.UP * 1.2).normalized(), i)
		if not ferne:
			for k in 3:
				var a := i * 1.9 + k * 2.1
				flaeche(fuss, Vector3(cos(a), 0, sin(a)), 0.3, 0.05, 1.2, 1.2, 0.3, ton(stiel_farbe, 0.9), ton(stiel_farbe, 1.5), {reihen = 3, spalten = 2})


func b_feuerblume() -> void:
	_blumengruppe([[0, 0, 0.0, 1.1, 0.02], [-0.25, 0.05, -0.45, 0.85, 0.12], [0.25, 0.1, 0.5, 0.75, 0.2], [0.05, -0.25, 0.1, 0.72, -0.45]], Color("#2a2024"), 0.028, func(p: Vector3, achse: Vector3, i: int) -> void:
		var g := 1.0 - 0.09 * i
		blume(p, achse, [{zahl = 6, lang = 0.36 * g, breit = 0.12, steig = 0.35, fall = 0.75, farben = [Color(1.0, 0.75, 0.2, 0.0), Color(0.85, 0.16, 0.04, 0.0)], reihen = 3}, {zahl = 5, lang = 0.26 * g, breit = 0.09, steig = 1.0, fall = 0.7, farben = [Color(1.0, 0.9, 0.4, 0.0), Color(0.98, 0.42, 0.06, 0.0)], versatz = 0.5, reihen = 3}], 0.0)
		for k: int in 5 if not ferne else 0:
			var a := TAU * k / 5
			spitze(p, achse * 0.15 + Vector3(cos(a), 0, sin(a)) * 0.05, Vector3(cos(a), 0, sin(a)), 0.012, Vector3.UP, Color(1.0, 0.95, 0.6, 0.0), 0.0, true, 0.0))


func b_leuchtblume() -> void:
	var toene := [[Color(0.35, 0.95, 0.8, 0.0), Color(0.75, 1.0, 0.95, 0.0)], [Color(0.85, 0.5, 0.95, 0.0), Color(1.0, 0.82, 1.0, 0.0)], [Color(0.45, 0.55, 1.0, 0.0), Color(0.8, 0.88, 1.0, 0.0)], [Color(0.4, 0.8, 1.0, 0.0), Color(0.85, 0.97, 1.0, 0.0)]]
	_blumengruppe([[0, 0, 0.0, 1.0, 0.02], [-0.2, 0.05, -0.42, 0.78, 0.1], [0.22, 0.1, 0.46, 0.7, 0.15], [0.05, -0.22, 0.12, 0.66, -0.42]], Color("#1f5a6a"), 0.02, func(p: Vector3, achse: Vector3, i: int) -> void:
		blume(p, achse, [{zahl = 6, lang = 0.27, breit = 0.085, steig = 0.45, fall = 0.8, farben = toene[i], reihen = 3}, {zahl = 5, lang = 0.17, breit = 0.06, steig = 1.05, fall = 0.7, farben = [toene[i][1], toene[i][0]], versatz = 0.5, reihen = 2}], 0.0)
		kugel(p + achse * 0.05, 0.035, Color(1.0, 0.97, 0.8, 0.0), 0.0, 6, 4))


func b_edelweiss() -> void:
	_blumengruppe([[0, 0, 0.0, 0.7, 0.02], [-0.16, 0.08, -0.36, 0.5, 0.18], [0.18, 0.08, 0.4, 0.46, 0.16], [0.05, -0.14, 0.12, 0.56, -0.28]], Color("#5c8a44"), 0.014, func(p: Vector3, achse: Vector3, i: int) -> void:
		var g := 1.0 - 0.07 * i
		blume(p, achse, [{zahl = 9, lang = 0.23 * g, breit = 0.042, steig = 0.15, fall = 0.55, farben = [Color("#dfe4d4"), Color("#ffffff")], reihen = 2}, {zahl = 7, lang = 0.15 * g, breit = 0.036, steig = 0.45, fall = 0.6, farben = [Color("#e8ead8"), Color("#ffffff")], versatz = 0.5, hoehe = 0.01, reihen = 2}], 5.0)
		for k: int in 6 if not ferne else 1:
			var a := TAU * k / 5
			kugel(p + achse * 0.025 + (Vector3(cos(a), 0, sin(a)) * 0.034 if k < 5 else Vector3.ZERO), 0.02 if not ferne else 0.05, Color("#e8c848"), BLATTWERK, 5, 3))


func b_enzian() -> void:
	_blumengruppe([[0, 0, 0.0, 0.42, 0.0], [-0.12, 0.08, -0.28, 0.34, 0.14], [0.14, 0.06, 0.3, 0.32, 0.12], [0.02, -0.14, 0.06, 0.28, -0.28]], Color("#3a6a34"), 0.016, func(p: Vector3, achse: Vector3, i: int) -> void:
		var g := 1.0 - 0.08 * i
		var tief := Color("#1c34a8")
		blume(p, achse, [{zahl = 5, lang = 0.42 * g, breit = 0.1, steig = 1.5, fall = 1.25, farben = [tief, Color("#4a78f4")], reihen = 5, innen_r = 0.035, woelb = 0.5, bauch = 0.75}, {zahl = 5, lang = 0.36 * g, breit = 0.085, steig = 1.45, fall = 0.75, farben = [ton(tief, 0.8), Color("#2c50d0")], versatz = 0.5, reihen = 4, innen_r = 0.03, woelb = 0.5}])
		for k: int in 3 if not ferne else 0:
			spitze(p + achse * 0.1, achse * 0.22 + Vector3(cos(k * 2.1), 0, sin(k * 2.1)) * 0.03, Vector3(cos(k * 2.1), 0, sin(k * 2.1)), 0.008, Vector3.UP, Color("#f4f0c0"), 0.0, true))


func _tulpen(farben: Array) -> void:
	var b := M.new()
	kiste(b, Vector3(0, 0.06, 0), Vector3(2.8, 0.16, 1.5), Color("#4a3226"), float(M.SAND), 0.3)
	for seite: float in [-1.0, 1.0]:
		kiste(b, Vector3(0, 0.09, 0.76 * seite), Vector3(2.92, 0.2, 0.08), Color("#8a5c36"), float(M.HOLZ), 0.3)
		kiste(b, Vector3(1.43 * seite, 0.09, 0), Vector3(0.08, 0.2, 1.5), Color("#7c5230"), float(M.HOLZ), 0.3)
	dazu(b, 0.05)
	var reihen := 4
	var je := 9 if not ferne else 6
	for r: int in reihen if not ferne else 3:
		for i in je:
			var fuss := Vector3(lerpf(-1.25, 1.25, (i + 0.5 * (r % 2)) / (je - 0.5)) + zufall(-0.06, 0.06), 0.13, lerpf(-0.56, 0.56, r / (3.0 if not ferne else 2.0)) + zufall(-0.06, 0.06))
			var kopf := fuss + Vector3(zufall(-0.06, 0.06), zufall(0.36, 0.5), zufall(-0.06, 0.06))
			var c: Color = (farben[0] as Color).lerp(farben[1], rng.randf())
			if ferne:
				spitze(fuss, kopf - fuss, Vector3.BACK, 0.02, Vector3.UP + Vector3.BACK, Color("#4a8a38"), 0.1, true)
				for k in 2:
					var d := Vector3(cos(k * PI * 0.5 + r), 0, sin(k * PI * 0.5 + r))
					blatt(kopf - Vector3.UP * 0.02, Vector3.UP * 0.2, d, 0.075, Vector3.UP + d * 0.5, c, 0.0, true, BLATTWERK, 0.0, 0.45)
				continue
			halm(fuss, Vector3(kopf.x - fuss.x, 0, kopf.z - fuss.z).normalized(), kopf.y - fuss.y + 0.03, 1.5, 0.1, 0.012, Color("#3c7a30"), Color("#6aa844"))
			for k in 6:
				var a := TAU * k / 6 + r
				var d := Vector3(cos(a), 0, sin(a))
				var gross := 1.0 if k % 2 else 0.93
				blatt(kopf + d * 0.012, Vector3.UP * 0.185 * gross + d * 0.03, d, 0.054, d + Vector3.UP * 0.35, ton(c, zufall(0.9, 1.1)), 0.05, true, BLATTWERK, 0.75, 0.42)
			for k in 2:
				var a := rng.randf() * TAU
				halm(fuss, Vector3(cos(a), 0, sin(a)), zufall(0.26, 0.36), 1.35, 0.8, 0.026, Color("#2f6e30"), Color("#74b04c"))


func b_tulpen_rot() -> void: _tulpen([Color("#c81c28"), Color("#f04a38")])
func b_tulpen_gelb() -> void: _tulpen([Color("#eab414"), Color("#ffdc3c")])
func b_tulpen_pink() -> void: _tulpen([Color("#e04a94"), Color("#ff9cc8")])
func b_tulpen_lila() -> void: _tulpen([Color("#6c2cb4"), Color("#a868e0")])


func _riesentulpe(tief: Color, hell: Color) -> void:
	var weg := kurve(Vector3(0, -0.08, 0), Vector3(0.12, 1.0, 0), Vector3(-0.12, 2.1, 0), Vector3(0.02, 3.0, 0), 10 if not ferne else 3)
	rohr(weg, 0.11, 0.08, {seiten = 10, farbe = Color("#3c7a34"), hell = Color("#6aa84a"), rillen = 0.05, haut = BLATTWERK})
	var kopf := weg[-1]
	for lage in 2:
		for i in 3:
			var a := TAU * (i + 0.5 * lage) / 3
			var d := Vector3(cos(a), 0, sin(a))
			flaeche(kopf + d * 0.05, d, 1.42 - 0.08 * lage, 0.5, 0.42, -1.6, 0.5, tief, hell, {reihen = 8, spalten = 6, fern_reihen = 3, bauch = 0.8, ansatz = 0.15})
	for i: int in 6 if not ferne else 0:
		var d := Vector3(cos(i * TAU / 6), 0, sin(i * TAU / 6))
		rohr(kurve(kopf, kopf + d * 0.08 + Vector3.UP * 0.2, kopf + d * 0.14 + Vector3.UP * 0.4, kopf + d * 0.16 + Vector3.UP * 0.62, 3), 0.018, 0.014, {seiten = 4, farbe = Color("#e8d890"), rillen = 0.0, haut = BLATTWERK})
		kugel(kopf + d * 0.165 + Vector3.UP * 0.66, 0.04, Color("#3a2430"), BLATTWERK, 5, 4)
	for i in 4:
		var a := i * 1.7 + 0.4
		flaeche(Vector3(cos(a), 0, sin(a)) * 0.07, Vector3(cos(a), 0, sin(a)), 1.5 - 0.12 * i, 0.2, 1.35, 1.15, 0.6, Color("#2c6c30"), Color("#78b450"), {reihen = 7, spalten = 4, fern_reihen = 3, wellen = 0.08})


func b_riesentulpe_rot() -> void: _riesentulpe(Color("#d01c30"), Color("#ff5c48"))
func b_riesentulpe_gelb() -> void: _riesentulpe(Color("#f4a814"), Color("#ffe654"))
func b_riesentulpe_pink() -> void: _riesentulpe(Color("#dc4498"), Color("#ffacd8"))


func b_seetang() -> void:
	for i: int in 9 if not ferne else 6:
		var a := i * 2.39996
		var d := Vector3(cos(a), 0, sin(a))
		var lang := lerpf(4.4, 2.0, i / 9.0) * zufall(0.92, 1.05)
		flaeche(d * (0.08 + 0.05 * i), d, lang, 0.13, 1.5 + zufall(-0.06, 0.06), zufall(0.05, 0.5), 0.15, Color("#0e6a44"), Color("#8ce070"), {reihen = 15, spalten = 2, fern_reihen = 3, schlingern = 0.32, wellen = 0.75 if not ferne else 0.3, ansatz = 0.2, bauch = 0.7})


func _stacheln(weg: PackedVector3Array, dick: float, rippen: int, abstand: float, lang: float, drehung: float) -> void:
	if ferne:
		return
	for r in range(1, weg.size() - 1):
		var d := (weg[r + 1] - weg[r - 1]).normalized()
		var u := d.cross(Vector3.FORWARD if absf(d.z) < 0.8 else Vector3.RIGHT).normalized()
		var v := d.cross(u)
		for k in rippen:
			if (k + r) % 2:
				continue
			var a := TAU * k / rippen + drehung
			var raus := u * cos(a) + v * sin(a)
			for s in 2:
				spitze(weg[r] + raus * dick, (raus + d * (0.7 if s else -0.5) + d.cross(raus) * zufall(-0.6, 0.6)).normalized() * lang, d, lang * 0.06, raus, Color("#f0e4c0"), 0.0, true, 0.0)


func b_kaktus() -> void:
	var gruen := {farbe = Color("#24602e"), hell = Color("#5a9c4c"), rillen = 0.13, drehung = 0.0, haut = BLATTWERK, kuppe = 0.3}
	var stamm := kurve(Vector3(0, -0.12, 0), Vector3(0.03, 1.1, 0), Vector3(-0.03, 2.2, 0), Vector3(0, 3.3, 0), 17 if not ferne else 5, 0.7)
	if ferne:
		stamm = PackedVector3Array([Vector3(0, -0.12, 0), Vector3(0, 1.7, 0), Vector3(0, 3.02, 0), Vector3(0, 3.2, 0), Vector3(0, 3.3, 0)])
	var w := gruen.duplicate()
	w.seiten = 26
	rohr(stamm, 0.34, 0.3, w)
	_stacheln(stamm, 0.36, 13, 0.2, 0.09, 0.0)
	for arm: Array in [[Vector3(0.2, 1.15, 0), Vector3(1.05, 1.0, 0.04), Vector3(0.9, 1.5, 0.05), Vector3(0.93, 2.45, 0.05)], [Vector3(-0.2, 0.85, 0), Vector3(-1.05, 0.7, -0.02), Vector3(-0.92, 1.2, 0), Vector3(-0.94, 2.2, -0.03)], [Vector3(0, 1.75, 0.2), Vector3(0.1, 1.6, 0.62), Vector3(0.08, 1.9, 0.52), Vector3(0.08, 2.4, 0.5)]]:
		var weg := kurve(arm[0], arm[1], arm[2], arm[3], 12 if not ferne else 4)
		if ferne:
			weg = PackedVector3Array([arm[0], (arm[0] as Vector3).lerp(arm[1], 0.75), (arm[2] as Vector3).lerp(arm[1], 0.35), arm[3] - Vector3.UP * 0.12, arm[3]])
		var g := gruen.duplicate()
		g.seiten = 18
		g.kuppe = 0.18
		var dick := 0.19 if arm[0].z == 0.0 else 0.13
		rohr(weg, dick, dick * 0.95, g)
		_stacheln(weg, dick * 1.06, 9, 0.2, 0.07, 0.0)
		blume(weg[-1] - Vector3.UP * 0.02, Vector3.UP, [{zahl = 6, lang = 0.15, breit = 0.045, steig = 1.1, fall = 0.8, farben = [Color("#ffd860"), Color("#e83a8c")], reihen = 2}])
	for i: int in 3 if not ferne else 1:
		var d := Vector3(cos(i * 2.1), 0, sin(i * 2.1)) * (0.1 if not ferne else 0.0)
		blume(stamm[-1] + d - Vector3.UP * 0.03, Vector3.UP + d * 2.0, [{zahl = 7, lang = 0.2, breit = 0.055, steig = 1.1, fall = 0.85, farben = [Color("#ffd860"), Color("#f04a9c")], reihen = 2}])


func b_kugelkaktus() -> void:
	for stueck: Array in [[Vector3(0, -0.05, 0), 0.46, 0.8], [Vector3(0.68, -0.04, 0.2), 0.31, 0.5], [Vector3(-0.42, -0.04, 0.38), 0.25, 0.4]]:
		var hoch: float = stueck[2]
		var fuss: Vector3 = stueck[0]
		var weg := PackedVector3Array()
		var reihen := 11
		for r in reihen + 1:
			if not ferne or r in [0, 3, 6, 9, 10, 11]:
				weg.append(fuss + Vector3.UP * hoch * r / reihen)
		rohr(weg, stueck[1] * 1.02, stueck[1] * 0.98, {seiten = 28 if stueck[1] > 0.4 else 22, farbe = Color("#205a2c"), hell = Color("#6aac54"), rillen = 0.13, drehung = 0.0, haut = BLATTWERK, kugelig = true})
		if not ferne:
			var rippen := 14 if stueck[1] > 0.4 else 11
			for r in range(2, reihen):
				var t := float(r) / reihen
				var rr: float = stueck[1] * sqrt(maxf(1.0 - pow(absf(t * 1.7 - 0.7), 2.4), 0.0)) * 1.06
				for k in rippen:
					var a := TAU * k / rippen
					# Rippen liegen auf den geraden Ecken des Rohrs.
					var raus := Vector3.UP.cross(Vector3.FORWARD) * cos(a) + Vector3.UP.cross(Vector3.UP.cross(Vector3.FORWARD)) * sin(a)
					for s in 2:
						spitze(weg[r] + raus * rr, (raus + Vector3(zufall(-0.5, 0.5), zufall(-0.1, 0.9), zufall(-0.5, 0.5))).normalized() * 0.085, Vector3.UP, 0.0055, raus, Color("#fbf2d4"), 0.0, true, 0.0)
		blume(fuss + Vector3.UP * hoch * 0.96, Vector3.UP, [{zahl = 9, lang = stueck[1] * 0.42, breit = stueck[1] * 0.11, steig = 0.8, fall = 0.7, farben = [Color("#f08020"), Color("#ffd84a")], reihen = 2}, {zahl = 6, lang = stueck[1] * 0.28, breit = stueck[1] * 0.09, steig = 1.3, fall = 0.6, farben = [Color("#e86014"), Color("#ffc030")], versatz = 0.5, reihen = 2}])


func b_riesenblume() -> void:
	for i: int in 7 if not ferne else 5:
		var a := TAU * (i + 0.3) / (7.0 if not ferne else 5.0)
		flaeche(Vector3(cos(a), 0, sin(a)) * 0.12 + Vector3.UP * 0.04, Vector3(cos(a), 0, sin(a)), 1.12, 0.32, 0.45, 0.85, 0.2, Color("#1c5a26"), Color("#5a9c40"), {reihen = 6, spalten = 4, wellen = 0.06})
	for i in 5:
		var a := TAU * i / 5
		flaeche(Vector3(cos(a), 0, sin(a)) * 0.2 + Vector3.UP * 0.2, Vector3(cos(a), 0, sin(a)), 1.02, 0.5, 1.12, 1.75, 0.22, Color("#8a1420"), Color("#ec5a48"), {reihen = 8, spalten = 6, wellen = 0.05, flecken = Color("#ffc8a4"), bauch = 0.8, ansatz = 0.2})
	var b := M.new()
	b.lathe([Vector2(0.18, 0.12), Vector2(0.36, 0.2), Vector2(0.44, 0.34), Vector2(0.42, 0.46), Vector2(0.33, 0.52), Vector2(0.27, 0.48), Vector2(0.24, 0.36), Vector2(0.0, 0.26)], 26, Color("#c8503c"), M.FELL, 0.25, 0.05, func(_u: float, v: float) -> Color: return Color("#b83428").lerp(Color("#f4a070"), smoothstep(0.35, 0.6, v)) if v < 0.75 else Color("#5a0c18"))
	dazu(b, 0.05)
	for i: int in 9 if not ferne else 3:
		var a := i * 2.39996
		var d := Vector3(cos(a), 0, sin(a)) * 0.05 * sqrt(float(i))
		rohr(kurve(d + Vector3.UP * 0.26, d * 1.2 + Vector3.UP * 0.4, d * 1.5 + Vector3.UP * 0.55, d * 2.0 + Vector3.UP * (0.72 + 0.05 * (i % 3)), 3), 0.022, 0.014, {seiten = 5, farbe = Color("#f0c070"), rillen = 0.0, haut = BLATTWERK})
		kugel(d * 2.0 + Vector3.UP * (0.75 + 0.05 * (i % 3)), 0.045, Color("#ffe27a"), BLATTWERK, 6, 4)


func b_fleischfresser() -> void:
	for i: int in 7 if not ferne else 5:
		var a := TAU * i / (7.0 if not ferne else 5.0)
		flaeche(Vector3(cos(a), 0, sin(a)) * 0.05, Vector3(cos(a), 0, sin(a)), 0.86, 0.19, 0.8, 1.2, 0.3, Color("#2a6426"), Color("#7ab044"), {reihen = 6, spalten = 4, wellen = 0.07})
	var weg := kurve(Vector3(0, -0.07, 0), Vector3(0.05, 0.6, -0.4), Vector3(0, 1.1, -0.45), Vector3(0, 1.55, -0.12), 11 if not ferne else 3)
	rohr(weg, 0.085, 0.07, {seiten = 9, farbe = Color("#3a6a28"), hell = Color("#7aa844"), rillen = 0.08, haut = BLATTWERK})
	for k: int in 7 if not ferne else 0:
		var p := weg[1 + k]
		spitze(p, Vector3(cos(k * 2.4) * 0.13, 0.05, sin(k * 2.4) * 0.13), Vector3.UP, 0.022, Vector3.UP, Color("#a8b858"), 0.0, true)
	# Kopf: zwei Schalen, die obere schnappt. Das Maul zeigt nach vorn (+z).
	var gelenk := Vector3(0, 1.72, -0.3)
	for oben in [false, true]:
		if oben:
			bewegt = true
			zug = [gelenk.x, gelenk.y, gelenk.z, 4.0, 2.2, 0.16, 0.0, 0.0]
		var vz := 1.0 if oben else -1.0
		var kippen := Basis(Vector3.RIGHT, -0.42 if oben else 0.22)
		var ort: Callable = func(u: float, v: float, dicke: float) -> Vector3:
			var a := TAU * u
			var b := PI * 0.5 * v
			return gelenk + kippen * Vector3(cos(a) * cos(b) * 0.46 * dicke, vz * sin(b) * 0.4 * dicke, 0.46 + sin(a) * cos(b) * 0.55 * dicke)
		var spalten := 18 if not ferne else 8
		var zeilen := 6 if not ferne else 2
		for schale in 2:
			var start := P.size()
			var dicke := 1.0 if schale == 0 else 0.88
			for r in zeilen + 1:
				for k in spalten:
					var v := float(r) / zeilen
					var p: Vector3 = ort.call(float(k) / spalten, v, dicke)
					var raus: Vector3 = p - (gelenk + kippen * Vector3(0, 0, 0.46))
					var c := Color("#3f8a30").lerp(Color("#8cc84c"), 1.0 - v) if schale == 0 else Color("#e0405a").lerp(Color("#7a1030"), v)
					if schale == 0 and r > 0 and (k * 5 + r * 3) % 7 == 0:
						c = Color("#b83a5c")
					pkt(p, raus if schale == 0 else -raus, c if schale == 0 else M.shade(c, 0.5), BLATTWERK if schale == 0 else 0.0, 0.0 if schale == 0 else 0.35 * v)
			for r in zeilen:
				for k in spalten:
					var a := start + r * spalten + k
					var b := start + r * spalten + (k + 1) % spalten
					var vorn := N[a] + N[b + spalten]
					eck(a, b, a + spalten, vorn)
					eck(b, b + spalten, a + spalten, vorn)
		# Lippe und Zähne
		var zaehne := 15 if not ferne else 6
		var lippe := PackedVector3Array()
		for k: int in 25 if not ferne else 9:
			lippe.append(ort.call(k / (24.0 if not ferne else 8.0), 0.0, 0.97))
		rohr(lippe, 0.045, 0.045, {seiten = 6, farbe = Color("#d8486a"), hell = Color("#f08098"), rillen = 0.0, haut = BLATTWERK, drehung = 0.0})
		for k in zaehne:
			var u := (k + 0.5) / zaehne * 0.92 - 0.21
			var p: Vector3 = ort.call(u, 0.0, 0.97)
			var innen: Vector3 = (gelenk + kippen * Vector3(0, 0, 0.46) - p).normalized()
			var spitz: Vector3 = kippen * Vector3(0, -vz, 0) * (0.2 if k % 2 else 0.14) + innen * 0.02
			for seite in 3:
				var d := spitz.cross(innen).normalized().rotated(spitz.normalized(), TAU * seite / 3)
				spitze(p + d * 0.018, spitz - d * 0.018, d, 0.034, d, Color("#fff8e4"), 0.0, false, 0.0)
	zug = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]


func b_dachgarten() -> void:
	var b := M.new()
	for i in 4:
		kiste(b, Vector3(0, 0.07 + 0.125 * i, 0.68), Vector3(2.8, 0.115, 0.07), Color("#8a5c38").lightened(0.06 * (i % 2)), float(M.HOLZ), 0.3)
		kiste(b, Vector3(0, 0.07 + 0.125 * i, -0.68), Vector3(2.8, 0.115, 0.07), Color("#8a5c38").darkened(0.06 * (i % 2)), float(M.HOLZ), 0.3)
		for seite: float in [-1.0, 1.0]:
			kiste(b, Vector3(1.37 * seite, 0.07 + 0.125 * i, 0), Vector3(0.07, 0.115, 1.36), Color("#7c5030"), float(M.HOLZ), 0.3)
	for x: float in [-1.37, 1.37]:
		for z: float in [-0.68, 0.68]:
			kiste(b, Vector3(x, 0.28, z), Vector3(0.12, 0.6, 0.12), Color("#5c3a24"), float(M.HOLZ), 0.3)
	kiste(b, Vector3(0, 0.44, 0), Vector3(2.7, 0.08, 1.32), Color("#3c2a1e"), float(M.SAND), 0.3)
	dazu(b, 0.05)
	var laub := {farben = [Color("#246a2a"), Color("#36882e"), Color("#54a438"), Color("#7cbc48")], kern = Color("#184a20"), lang = 0.13, breit = 0.045, dichte = 60.0, sperrig = 0.5, haengen = 0.0, fern_dichte = 0.3}
	for kugel_: Array in [[Vector3(-0.85, 0.98, 0), 0.45], [Vector3(0.88, 1.05, 0), 0.5]]:
		krone([[kugel_[0], Vector3.ONE * kugel_[1]]], laub)
	var mitte := [[Vector3(0, 0.62, 0.1), Vector3(0.42, 0.28, 0.36)]]
	krone(mitte, laub)
	blueten(mitte, 60, 0.07, [Color("#ff7aa8"), Color("#ffd040"), Color("#ffffff")], Color("#e8a020"), 1.1)
	bueschel(Vector3(-0.3, 0.46, -0.4), 14, 0.14, 0.5, 0.016, [Color("#3a6e2c"), Color("#6aa040"), Color("#a8c860")])
	bueschel(Vector3(0.35, 0.46, -0.42), 12, 0.12, 0.45, 0.016, [Color("#3a6e2c"), Color("#6aa040"), Color("#a8c860")])


## Steppenläufer: verschlungene dürre Zweige, die als Ganzes rollen (Art 12, Drehpunkt in der Mitte).
func b_rollbusch() -> void:
	bewegt = true
	zug = [0.0, 0.6, 0.0, 12.0, 0.6, 2.2, 0.0, 0.0]
	var mitte := Vector3(0, 0.6, 0)
	for i: int in 30 if not ferne else 13:
		var y := 1.0 - (i + 0.5) * 2.0 / (30.0 if not ferne else 13.0)
		var achse := Vector3(cos(i * 2.39996) * sqrt(1.0 - y * y), y, sin(i * 2.39996) * sqrt(1.0 - y * y))
		var u := achse.cross(Vector3.UP if absf(achse.y) < 0.9 else Vector3.RIGHT).normalized()
		var v := achse.cross(u)
		var weit := zufall(0.36, 0.54)
		var neben := achse * zufall(-0.22, 0.22)
		var weg := PackedVector3Array()
		var teile := 9 if not ferne else 5
		var von := rng.randf() * TAU
		var bogen := zufall(2.6, 4.4)
		for k in teile + 1:
			var a := von + bogen * k / teile
			weg.append(mitte + neben + (u * cos(a) + v * sin(a)) * weit * (1.0 + (zufall(-0.07, 0.07) if not ferne else 0.0)))
		var c := Color("#7a5426").lerp(Color("#c89a54"), rng.randf())
		rohr(weg, 0.017 if not ferne else 0.024, 0.006 if not ferne else 0.012, {seiten = 4, farbe = c, hell = c.lightened(0.25), rillen = 0.0, drehung = 0.0, schatten = 0.15 * (1.0 - weit)})
		for k: int in 6 if not ferne else 1:
			var p := weg[1 + k]
			var raus := (p - mitte).normalized()
			var hin := (raus * zufall(0.1, 0.8) + (weg[2 + k] - p).normalized() * 0.8 + achse * zufall(-0.9, 0.9)).normalized()
			spitze(p, hin * zufall(0.1, 0.2), raus, 0.009 if not ferne else 0.018, raus, c.lightened(zufall(0.05, 0.35)), 0.0, true, BLATTWERK)
	zug = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
