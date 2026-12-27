class_name KartModel
## Fahrzeuge, Hände und Lenkrad. Die Modelle stammen aus models/<name>.res.
## Mitfahrer: create() liefert ein KartRig mit drehenden Rädern und bewegtem Fahrer.
## Eigenes Fahrzeug: own_rig(), dazu die drei Spiegelflächen.

const KARTS: Array[Dictionary] = [
	{id = "kart_flitzer", name = "Flitzer"}, {id = "kart_pfeil", name = "Pfeil"}, {id = "kart_bulli", name = "Bulli"},
	{id = "kart_hotrod", name = "Hot Rod"}, {id = "kart_komet", name = "Komet"}, {id = "kart_buggy", name = "Buggy"},
]
const BIKES: Array[Dictionary] = [
	{id = "bike_renner", name = "Renner"}, {id = "bike_roller", name = "Roller"}, {id = "bike_chopper", name = "Chopper"},
]
const SIDE := Vector3(0, 0, PI / 2)


## Karosserie zur Nummer: jede Startnummer bekommt eine andere.
static func body_id(number: int, vehicle := 0) -> String:
	return BIKES[posmod(number, BIKES.size())].id if vehicle == 1 else KARTS[posmod(number, KARTS.size())].id


## Alle Fahrzeuge in einer Reihe: 0 bis 5 Karts, 6 bis 8 Motorräder.
static func body_count() -> int:
	return KARTS.size() + BIKES.size()


static func body_name(body: int) -> Dictionary:
	return KARTS[body] if body < KARTS.size() else BIKES[body - KARTS.size()]


static func is_bike(body: int) -> bool:
	return body >= KARTS.size()


## Nummer innerhalb der eigenen Art, passend für create() und own_rig().
static func body_number(body: int) -> int:
	return body - KARTS.size() if is_bike(body) else body


## Mitfahrer. character -1 nimmt eine Figur passend zur Nummer.
static func create(parent: Node3D, color: Color, number: int, with_driver: bool, vehicle := 0, character := -1) -> KartRig:
	var rig := KartRig.new()
	parent.add_child(rig)
	rig.setup(body_id(number, vehicle), color, vehicle, (character if character >= 0 else number) if with_driver else -1)
	return rig


## Das Fahrzeug, in dem man selbst sitzt: feinste Fassung, ohne Lenkrad, mit Spiegeln.
static func own_rig(parent: Node3D, color: Color, number: int, vehicle := 0) -> KartRig:
	var rig := KartRig.new()
	parent.add_child(rig)
	rig.setup(body_id(number, vehicle), color, vehicle, -1, true)
	return rig


## Starres Modell ohne Lenkrad und Skelett.
static func build(color: Color, number: int, with_driver: bool, vehicle := 0) -> ArrayMesh:
	var mesh := Props.tinted(Props.single(body_id(number, vehicle)), color)
	return Props.only_bones(mesh, [0, 1, 2, 3, 4, 5, 6] + ([7] if with_driver else []))


static func torso(color: Color, character := 0) -> ArrayMesh:
	return Props.only_bones(Characters.mesh(character, color, "_mid"), [0, 1], Vector3(0, -0.03, 0.38))


## Kopf eines Mitspielers, Ursprung zwischen den Augen.
static func head(color: Color, number: int) -> ArrayMesh:
	return Characters.head(number, color)


## Offene Hand, Finger zeigen nach -Z. side ist -1 für links.
static func glove(side: float, color := Color(0.95, 0.25, 0.25)) -> ArrayMesh:
	return Props.tinted(Props.packed("hands", "glove_l" if side < 0.0 else "glove_r"), color)


## Geschlossene Hand um einen Griff, der entlang Y verläuft. Bündchen zeigt nach +Z.
static func fist(side: float, color := Color(0.95, 0.25, 0.25)) -> ArrayMesh:
	return Props.tinted(Props.packed("hands", "fist_l" if side < 0.0 else "fist_r"), color)


## Lenkrad in der x/y-Ebene, Drehachse +Z, Radius 0.17.
static func steering_wheel(color := Color(0.95, 0.25, 0.25)) -> ArrayMesh:
	return Props.tinted(Props.packed("hands", "steering_wheel"), color)


## Motorradlenker in der x/y-Ebene, +Y zeigt nach vorn, Griffe bei x = ±0.27.
static func handlebar(reach := 0.27, color := Color(0.95, 0.25, 0.25)) -> ArrayMesh:
	var mesh := Props.tinted(Props.packed("hands", "handlebar"), color)
	return mesh if is_equal_approx(reach, 0.27) else Toon.combine([[mesh, Toon.at(0, 0, 0, Vector3.ZERO, Vector3(reach / 0.27, 1, 1)), null]])


## Haltung ohne Brille: Blick nach vorn, Hände am Lenkrad.
static func default_limbs(vehicle := 0) -> Array:
	if vehicle == 1:
		return [Toon.at(0, 1.3, 0.2), Toon.at(-0.27, 0.9, -0.34), Toon.at(0.27, 0.9, -0.34)]
	return [Toon.at(0, 1.2, 0.3), Toon.at(-0.17, 0.76, -0.12), Toon.at(0.17, 0.76, -0.12)]
