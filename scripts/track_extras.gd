class_name TrackExtras
## Passagen (Flugzeug, U-Boot, Jetski) und zusätzliche Deko je Strecke, ergänzt TrackList und TrackLooks.
## rides: [Art, von, bis, {Extras}], von und bis als Anteil der Runde. Extras sind Eigenschaften von Ride:
## sea = im Meer der Strecke, open = Tauchen ohne Wasseroberfläche, depth = Tiefe der Schlucht, world = Deko aus RideWorld.
## grow: macht den Grundriss größer, damit Passagen Platz haben.

const P := Ride.PLANE
const S := Ride.SUB
const J := Ride.JET

const ALL: Dictionary[String, Dictionary] = {
	sonnenwiese = {grow = 1.35, rides = [[P, 0.22, 0.375, {world = "wiese"}], [J, 0.68, 0.835, {world = "teich"}]]},
	kirschhain = {rides = [[P, 0.17, 0.33, {world = "himmel"}], [J, 0.575, 0.71, {world = "koi"}], [S, 0.769, 0.941, {world = "koi"}]]},
	herbstwald = {rides = [[P, 0.12, 0.27, {world = "wald"}], [J, 0.665, 0.8, {world = "teich"}]]},
	tulpenmuehlen = {rides = [[P, 0.17, 0.33, {world = "wiese"}], [J, 0.425, 0.56, {world = "teich", sea = true}], [S, 0.768, 0.911, {world = "see", sea = true}]]},
	palmenbucht = {grow = 1.42, rides = [[J, 0.14, 0.275, {world = "meer", sea = true}], [S, 0.328, 0.461, {world = "riff", sea = true}], [P, 0.775, 0.9, {world = "inseln"}]]},
	korallenriff = {rides = [[S, 0.07, 0.23, {world = "riff", open = true}], [S, 0.31, 0.43, {world = "wrack", open = true}], [S, 0.62, 0.78, {world = "atlantis", open = true}]]},
	piratenbucht = {rides = [[P, 0.21, 0.37, {world = "inseln"}], [J, 0.635, 0.77, {world = "meer", sea = true}], [S, 0.821, 0.957, {world = "wrack", sea = true}]]},
	klippen = {rides = [[P, 0.06, 0.18, {world = "inseln", depth = 34.0}], [P, 0.37, 0.5, {world = "himmel", depth = 26.0}], [J, 0.6, 0.72, {world = "teich"}]]},
	oasenbasar = {rides = [[P, 0.14, 0.29, {world = "wueste"}], [S, 0.457, 0.622, {world = "see"}], [J, 0.68, 0.805, {world = "oase"}]]},
	pharaonengrab = {rides = [[P, 0.3, 0.425, {world = "wueste"}], [S, 0.564, 0.695, {world = "atlantis"}], [J, 0.745, 0.85, {world = "oase"}]]},
	kaktuscanyon = {rides = [[P, 0.16, 0.31, {world = "wueste", depth = 34.0}], [P, 0.565, 0.67, {world = "wueste", depth = 30.0}], [J, 0.745, 0.87, {world = "schlucht"}]]},
	goldmine = {rides = [[P, 0.065, 0.175, {world = "hoehle", depth = 32.0}], [S, 0.517, 0.665, {world = "hoehle"}], [J, 0.75, 0.86, {world = "schlucht"}]]},
	frostgipfel = {grow = 1.25, rides = [[P, 0.17, 0.32, {world = "eis", depth = 30.0}], [J, 0.8, 0.93, {world = "eis"}]]},
	gletscher = {rides = [[P, 0.15, 0.27, {world = "eis", depth = 34.0}], [P, 0.415, 0.525, {world = "eis", depth = 30.0}], [S, 0.628, 0.771, {world = "eis"}]]},
	polarlicht = {rides = [[P, 0.13, 0.28, {world = "eis"}], [J, 0.605, 0.735, {world = "eis", sea = true}], [S, 0.783, 0.921, {world = "eis"}]]},
	winterdorf = {rides = [[P, 0.1, 0.24, {world = "winter"}], [J, 0.405, 0.53, {world = "eis"}], [S, 0.711, 0.882, {world = "eis"}]]},
	vulkanschlund = {grow = 1.5, rides = [[P, 0.4, 0.54, {world = "lava", depth = 26.0}], [J, 0.715, 0.87, {world = "lava"}]]},
	drachenhort = {rides = [[P, 0.1, 0.23, {world = "drachen", depth = 28.0}], [P, 0.515, 0.64, {world = "drachen", depth = 30.0}], [J, 0.705, 0.82, {world = "lava"}]]},
	schmiede = {rides = [[P, 0.075, 0.19, {world = "lava"}], [J, 0.66, 0.785, {world = "lava"}]]},
	aschewald = {rides = [[P, 0.1, 0.24, {world = "lava"}], [J, 0.605, 0.73, {world = "lava"}], [S, 0.784, 0.939, {world = "hoehle"}]]},
	adlerhorst = {rides = [[P, 0.14, 0.265, {world = "himmel", depth = 40.0}], [J, 0.77, 0.89, {world = "wolken"}]]},
	wolkenkloster = {rides = [[P, 0.19, 0.32, {world = "himmel", depth = 34.0}], [P, 0.56, 0.675, {world = "himmel", depth = 32.0}], [J, 0.755, 0.87, {world = "wolken"}]]},
	kristallhoehle = {rides = [[S, 0.193, 0.348, {world = "kristall"}], [P, 0.46, 0.59, {world = "kristall"}], [J, 0.8, 0.925, {world = "kristall"}]]},
	wasserfall = {rides = [[P, 0.15, 0.29, {world = "himmel", depth = 28.0}], [P, 0.585, 0.7, {world = "dschungel", depth = 28.0}], [J, 0.77, 0.88, {world = "schlucht"}]]},
	neonstadt = {grow = 1.3, points = [Vector4(0, 0, 75, 0), Vector4(0, 0, -60, 24), Vector4(110, 0, -60, 24), Vector4(110, 0, -120, 26), Vector4(185, 0, -120, 36),
			Vector4(185, 0, 10, 36), Vector4(45, 9, 10, 0), Vector4(-45, 9, 10, 0), Vector4(-130, 0, 10, 26), Vector4(-130, 0, 75, 26),
			Vector4(-70, 0, 75, 26), Vector4(-70, 0, 145, 28), Vector4(0, 0, 145, 28)],
		rides = [[P, 0.265, 0.405, {world = "neon", depth = 20.0}], [J, 0.735, 0.865, {world = "neon"}]]},
	containerhafen = {rides = [[P, 0.42, 0.54, {world = "hafen"}], [J, 0.605, 0.73, {world = "meer", sea = true}], [S, 0.785, 0.934, {world = "wrack", sea = true}]]},
	hochhausdaecher = {rides = [[P, 0.155, 0.29, {world = "stadt", depth = 36.0}], [P, 0.42, 0.545, {world = "stadt", depth = 32.0}], [J, 0.745, 0.86, {world = "pool"}]]},
	rummelplatz = {grow = 1.16, rides = [[S, 0.053, 0.166, {world = "aquarium"}], [P, 0.56, 0.69, {world = "party"}], [J, 0.775, 0.9, {world = "pool"}]]},
	dschungeltempel = {grow = 1.42, rides = [[P, 0.28, 0.42, {world = "dschungel"}], [S, 0.546, 0.675, {world = "atlantis"}], [J, 0.79, 0.91, {world = "dschungel"}]]},
	pilzwald = {grow = 1.12, rides = [[P, 0.42, 0.56, {world = "pilze"}], [S, 0.609, 0.742, {world = "pilze"}], [J, 0.8, 0.92, {world = "pilze"}]]},
	dinotal = {rides = [[P, 0.14, 0.28, {world = "dino"}], [J, 0.68, 0.8, {world = "dschungel"}], [S, 0.847, 0.961, {world = "urmeer"}]]},
	geisterschloss = {rides = [[P, 0.065, 0.175, {world = "geister"}], [P, 0.42, 0.56, {world = "geister", depth = 30.0}], [S, 0.684, 0.835, {world = "geister"}]]},
	bonbontal = {grow = 1.48, rides = [[P, 0.24, 0.39, {world = "bonbon"}], [J, 0.62, 0.76, {world = "bonbon"}], [S, 0.821, 0.949, {world = "bonbon"}]]},
	spielzeugkiste = {rides = [[S, 0.073, 0.238, {world = "aquarium"}], [P, 0.53, 0.67, {world = "spielzeug"}], [J, 0.74, 0.86, {world = "pool"}]]},
	fruehstueck = {rides = [[S, 0.072, 0.213, {world = "saft"}], [P, 0.27, 0.42, {world = "tisch"}], [J, 0.685, 0.82, {world = "milch"}]]},
	bibliothek = {rides = [[P, 0.37, 0.5, {world = "buecher"}], [J, 0.63, 0.755, {world = "tinte"}], [S, 0.82, 0.958, {world = "aquarium"}]]},
	sternenbahn = {rides = [[J, 0.215, 0.345, {world = "sterne"}], [P, 0.53, 0.665, {world = "sterne"}]]},
	mondbasis = {rides = [[P, 0.13, 0.27, {world = "mond"}], [J, 0.665, 0.8, {world = "mond"}]]},
	saturnringe = {rides = [[P, 0.37, 0.49, {world = "sterne"}], [P, 0.64, 0.76, {world = "sterne"}], [J, 0.83, 0.955, {world = "sterne"}]]},
	galaxie = {rides = [[P, 0.065, 0.19, {world = "sterne"}], [J, 0.36, 0.475, {world = "sterne"}], [P, 0.64, 0.77, {world = "sterne"}]]},
}


static func of(id: String) -> Dictionary:
	return ALL.get(id, {})
