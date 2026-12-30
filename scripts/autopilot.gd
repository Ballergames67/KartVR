class_name Autopilot
## Fährt das eigene Kart sauber die Strecke entlang, für GPS und Rakete.
## Das Fahrzeug zielt immer auf einen Punkt ein Stück weiter vorn in der gewählten Spur.

## Gierwinkel zum Zielpunkt
static func aim(kart: Kart) -> float:
	var reach := clampf(absf(kart.speed) * 0.45, 7.0, 18.0)
	# Der gerade Weg zum Zielpunkt schneidet Kurven an, in schnellen Klassen stärker. Das Mehr kommt nach außen dazu.
	var usual := reach / maxf(SpeedClass.pace(), 1.0)
	var out := kart.race.track.bend_at(kart.distance + reach) * (reach * reach - usual * usual) / 2.0
	var goal: Vector3 = kart.race.track.frame_at(kart.distance + reach) * Vector3(lane(kart, reach) + out, 0, 0)
	var way := goal - kart.global_position
	return atan2(-way.x, -way.z)


## Meter rechts der Mitte: innen durch die Kurve, an Langsamen, Öl und Dynamit vorbei.
static func lane(kart: Kart, reach: float) -> float:
	var track := kart.race.track
	var limit := maxf(minf(track.road - 1.6, track.wall_at(kart.distance + reach) - 1.6), 0.5)
	var best := clampf(-track.bend_at(kart.distance + reach) * 55.0, -limit, limit)
	if kart.rocket_left > 0.0:
		return best   # die Rakete räumt aus dem Weg, was sie trifft
	for other in kart.race.racers:
		var ahead := other.distance - kart.distance
		if other != kart and ahead > 0.0 and ahead < 14.0 and other.speed < kart.speed + 1.0:
			best = _around(best, other.lateral, 2.3, limit)
	for spot in kart.race.dangers_on_road(kart, 26.0):
		best = _around(best, spot.x, spot.y, limit)
	return kart.race.hazards.free_lane(kart, best, limit, 1.0) if track.ride_at(kart.distance + reach) == null else best


static func _around(at: float, blocked: float, wide: float, limit: float) -> float:
	if absf(at - blocked) >= wide:
		return at
	var side := 1.0 if at >= blocked else -1.0
	if absf(blocked + side * wide) > limit:
		side = -side
	return clampf(blocked + side * wide, -limit, limit)


## So schnell darf es sein, damit die Sicht in der Kurve ruhig mitkommt. limit: schnellste Drehung in Radiant pro Sekunde.
static func top_speed(kart: Kart, limit: float) -> float:
	var sharpest := 0.001
	var look := clampf(absf(kart.speed) * 0.7, 10.0, 34.0)
	for i in 6:
		sharpest = maxf(sharpest, absf(kart.race.track.bend_at(kart.distance + look * i / 5.0)))
	return maxf(12.0, limit * 1.15 / sharpest)
