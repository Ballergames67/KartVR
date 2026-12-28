class_name Characters
## Alle wählbaren Fahrer. Nur Optik, keine Werte.
## Neue Figur: models/driver_<id>.res ablegen und hier eintragen.

const ALL: Array[Dictionary] = [
	{id = "fuchs", name = "Funke", jaw = 0.42},
	{id = "baer", name = "Brummel", jaw = 0.22},
	{id = "hase", name = "Haken", jaw = 0.18},
	{id = "katze", name = "Mika", jaw = 0.20},
	{id = "wolf", name = "Frost", jaw = 0.42},
	{id = "panda", name = "Bambu", jaw = 0.18},
	{id = "loewe", name = "Leopold", jaw = 0.20},
	{id = "waschbaer", name = "Bandit", jaw = 0.26},
	{id = "affe", name = "Koko", jaw = 0.24},
	{id = "stier", name = "Toro", jaw = 0.20},
	{id = "einhorn", name = "Glitzer", jaw = 0.22},
	{id = "krokodil", name = "Schnapp", jaw = 0.42},
	{id = "frosch", name = "Quax", jaw = 0.22},
	{id = "hai", name = "Flosse", jaw = 0.38},
	{id = "drache", name = "Zünder", jaw = 0.42},
	{id = "trixi", name = "Trixi", jaw = 0.28},
	{id = "krake", name = "Kapitän Tinte", jaw = 0.25},
	{id = "pinguin", name = "Pingo", jaw = 0.30},
	{id = "eule", name = "Schuhu", jaw = 0.24},
	{id = "huhn", name = "Gockel", jaw = 0.30},
	{id = "lola", name = "Lola", jaw = 0.22},
	{id = "olaf", name = "Olaf", jaw = 0.20},
	{id = "kosmo", name = "Kosmo", jaw = 0.00},
	{id = "roboter", name = "Schraubi", jaw = 0.30},
	{id = "alien", name = "Zorp", jaw = 0.20},
	{id = "geist", name = "Schauer", jaw = 0.40},
	{id = "mumie", name = "Wickel", jaw = 0.32},
	{id = "kuerbis", name = "Kürbert", jaw = 0.00},
]

static var _heads: Dictionary[String, ArrayMesh] = {}


static func title(index: int) -> String:
	return ALL[index].name if index >= 0 and index < ALL.size() else "Zufall"


## Bewegter Fahrer. vehicle: 0 Kart, 1 Motorrad, -1 stehend (Menü, Siegertreppe).
## big nimmt die feinste Fassung (Menü).
static func driver(index: int, color: Color, vehicle := 0, big := false) -> DriverRig:
	var rig := DriverRig.new()
	rig.setup(index, color, vehicle, big)
	return rig


static func mesh(index: int, color: Color, level := "") -> ArrayMesh:
	var kind: String = "driver_" + ALL[posmod(index, ALL.size())].id
	return Props.tinted(Props.single(kind + level), color)


## Nur der Kopf, Ursprung zwischen den Augen, Blick nach -Z. Für Mitspieler und Bildchen.
static func head(index: int, color: Color) -> ArrayMesh:
	var key := "%d %s" % [index, color.to_html()]
	if not _heads.has(key):
		_heads[key] = Props.only_bones(mesh(index, color, "_mid"), [2, 5, 6], Vector3(0, -1.23, 0.1))
	return _heads[key]
