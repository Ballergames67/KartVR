class_name SpeedClass
## Die Klassen wie in Mario Kart: Je mehr Kubik, desto schneller fahren alle, die Reifen halten aber kaum besser.
## Mit 50 ccm geht fast jede Kurve mit Vollgas, mit 200 ccm muss man bremsen oder driften.
## „Spiegel“ ist so schnell wie 150 ccm, dort sind alle Strecken seitenverkehrt.
## Wie klug die Gegner fahren, bestimmt weiter die Stufe (Rival.LEVELS).

## id: Kennung in der Datei der Bestzeiten, bei 100 ccm leer, weil es früher nur dieses Tempo gab.
## pace: Tempo im Vergleich zu 100 ccm. needs: Klassen, in denen erst alle zehn Pokale Gold brauchen.
const ALL: Array[Dictionary] = [
	{name = "50 ccm", id = "50", pace = 0.85, mirror = false, needs = []},
	{name = "100 ccm", id = "", pace = 1.0, mirror = false, needs = []},
	{name = "150 ccm", id = "150", pace = 1.18, mirror = false, needs = []},
	{name = "Spiegel", id = "spiegel", pace = 1.18, mirror = true, needs = [2]},
	{name = "200 ccm", id = "200", pace = 1.4, mirror = false, needs = [0, 1, 2]},
]
const STANDARD := 1
## Der Zufalls-Pokal zählt fürs Freispielen nicht mit.
const CUPS := 10
## Höchsttempo, von dem aus gerechnet wird
const BASE_TOP := 22.0
## So viel vom zusätzlichen Tempo gleicht der Halt der Reifen aus: 0 = gar nichts.
const GRIP := 0.5

## Klasse des laufenden Rennens. Die Wahl fürs nächste steht in Net.engine.
static var running := STANDARD


static func title(index: int) -> String:
	return ALL[index].name


static func is_mirrored(index: int) -> bool:
	return ALL[index].mirror


static func pace() -> float:
	return ALL[running].pace


## Schübe kommen auf das Höchsttempo obendrauf, statt mitzuwachsen. Sonst wäre eine Rakete mit 200 ccm nicht mehr zu sehen,
## und die Abstände zwischen Drift-Schub, Regenbogen, Sprungtempo und Turbo blieben nicht dieselben.
static func boosted(speed: float) -> float:
	return speed + BASE_TOP * (pace() - 1.0)


static func grip() -> float:
	return pow(pace(), GRIP)


# --- Freispielen ---

static func is_open(index: int) -> bool:
	return GameSettings.all_classes or gold(index) >= gold_needed(index)


static func gold_needed(index: int) -> int:
	return ALL[index].needs.size() * CUPS


## Goldpokale, die für diese Klasse schon zählen
static func gold(index: int) -> int:
	var sum := 0
	for engine: int in ALL[index].needs:
		for cup in CUPS:
			sum += int(Race.Records.medal(cup, ALL[engine].id) == 1)
	return sum


## Die gewählte Klasse, oder die normale, wenn sie noch gesperrt ist
static func allowed(index: int) -> int:
	return index if index >= 0 and index < ALL.size() and is_open(index) else STANDARD


## Nächste freie Klasse in dieser Richtung
static func step(index: int, way: int) -> int:
	for i in ALL.size():
		index = posmod(index + way, ALL.size())
		if is_open(index):
			break
	return index


static func hint(index: int) -> String:
	var names: Array = ALL[index].needs.map(title)
	var list: String = names[0] if names.size() == 1 else "50, 100 und 150 ccm"
	return "%s: erst Gold in allen Pokalen mit %s  (%d von %d)" % [title(index), list, gold(index), gold_needed(index)]
