extends RefCounted
## Eigene Bestzeiten je Strecke: beste Runde und bestes Rennen je Rundenzahl.

const PATH := "user://rekorde.cfg"

static var _file: ConfigFile


static func _open() -> ConfigFile:
	if _file == null:
		_file = ConfigFile.new()
		_file.load(PATH)
	return _file


## 0, wenn es noch keine Zeit gibt.
static func best(track: String, kind := "runde") -> float:
	return float(_open().get_value(track, kind, 0.0))


## Trägt eine Zeit ein. true, wenn sie eine alte Bestzeit schlägt; die allererste zählt nicht als Rekord.
static func add(track: String, kind: String, seconds: float) -> bool:
	var before := best(track, kind)
	if before > 0.0 and seconds >= before:
		return false
	_open().set_value(track, kind, seconds)
	_open().save(PATH)
	return before > 0.0


static func text(seconds: float) -> String:
	var cents := roundi(seconds * 100.0)
	return "%d:%02d.%02d" % [cents / 6000, cents / 100 % 60, cents % 100]


## Bester Platz in einem Pokal, 0 = noch nie unter den ersten drei.
static func medal(cup: int) -> int:
	return int(_open().get_value("pokale", str(cup), 0))


static func add_medal(cup: int, place: int) -> void:
	var before := medal(cup)
	if place < 1 or place > 3 or (before > 0 and before <= place):
		return
	_open().set_value("pokale", str(cup), place)
	_open().save(PATH)
