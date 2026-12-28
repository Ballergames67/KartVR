class_name TrackShapes
## Form der Strecken in der Höhe: Hügel und Senken, Tunnel, Loopings, Wendeln, Trichter und Steilkurven.
## Ergänzt TrackList. Alle Lagen sind Anteile der Runde, wie sie ohne die eingefügten Elemente wäre.
## hills: [Lage, halbe Länge in Metern, Höhe], negativ = Senke
## tunnels: [von, bis, Bauart aus Tunnels.THEMES]
## stunts: [Art, Lage, {Extras}] mit loop, helix, trichter und steil ([steil, von, bis, {angle}])

const ALL: Dictionary[String, Dictionary] = {
	sonnenwiese = {
		tunnel = "baum",
		tunnels = [[0.535, 0.565]],
		hills = [[0.09, 60.0, 10.0], [0.16, 45.0, -5.0], [0.46, 60.0, 11.0], [0.55, 50.0, -6.0], [0.63, 55.0, 9.0], [0.91, 50.0, 7.0]],
	},
	kirschhain = {
		tunnel = "hecke",
		tunnels = [[0.08, 0.115]],
		hills = [[0.06, 45.0, 7.0], [0.13, 45.0, -6.0], [0.37, 45.0, 6.0], [0.44, 55.0, 10.0], [0.51, 50.0, -6.0], [0.74, 35.0, 5.0]],
	},
	herbstwald = {
		tunnel = "baum",
		tunnels = [[0.385, 0.41]],
		hills = [[0.06, 50.0, 8.0], [0.32, 50.0, 9.0], [0.40, 50.0, -6.0], [0.47, 55.0, 10.0], [0.56, 60.0, -7.0], [0.87, 55.0, 8.0], [0.93, 50.0, -5.0]],
		stunts = [["steil", 0.565, 0.607]],
	},
	tulpenmuehlen = {
		tunnel = "hecke",
		tunnels = [[0.36, 0.395]],
		hills = [[0.06, 60.0, 9.0], [0.13, 45.0, 7.0], [0.38, 55.0, 9.0], [0.60, 60.0, 10.0], [0.68, 50.0, 8.0], [0.95, 40.0, 5.0]],
	},
	palmenbucht = {
		tunnel = "grotte",
		tunnels = [[0.62, 0.66]],
		hills = [[0.08, 55.0, 9.0], [0.30, 40.0, 6.0], [0.51, 55.0, 9.0], [0.58, 45.0, 7.0], [0.70, 60.0, 11.0]],
	},
	korallenriff = {
		tunnel = "glas",
		tunnels = [[0.459, 0.559]],
		hills = [[0.05, 40.0, 6.0], [0.27, 45.0, 8.0], [0.60, 40.0, 6.0]],
		stunts = [["trichter", 0.90, {side = -1.0}]],
	},
	piratenbucht = {
		tunnel = "wrack",
		tunnels = [[0.495, 0.522]],
		hills = [[0.08, 60.0, 9.0], [0.16, 50.0, -4.0], [0.41, 50.0, 8.0], [0.49, 45.0, 6.0], [0.57, 55.0, 9.0]],
	},
	klippen = {
		tunnel = "grotte",
		tunnels = [[0.32, 0.352]],
		hills = [[0.22, 50.0, 8.0], [0.28, 45.0, -8.0], [0.55, 50.0, 9.0], [0.78, 55.0, 10.0], [0.85, 50.0, -7.0], [0.92, 55.0, 8.0]],
	},
	oasenbasar = {
		tunnel = "basar",
		tunnels = [[0.36, 0.39]],
		hills = [[0.08, 60.0, 9.0], [0.33, 45.0, 7.0], [0.40, 50.0, -6.0], [0.65, 35.0, 5.0], [0.86, 55.0, 10.0], [0.93, 45.0, -5.0]],
	},
	pharaonengrab = {
		tunnel = "tempel",
		tunnels = [[0.462, 0.553]],
		hills = [[0.07, 50.0, 8.0], [0.15, 50.0, -6.0], [0.22, 50.0, 8.0], [0.72, 35.0, 5.0], [0.90, 50.0, 8.0]],
	},
	kaktuscanyon = {
		tunnel = "stollen",
		tunnels = [[0.36, 0.392]],
		hills = [[0.07, 70.0, 12.0], [0.13, 45.0, -5.0], [0.34, 50.0, 9.0], [0.41, 50.0, -8.0], [0.52, 50.0, 6.0], [0.71, 40.0, 6.0], [0.92, 45.0, -5.0]],
	},
	goldmine = {
		tunnel = "stollen",
		tunnels = [[0.199, 0.241], [0.676, 0.72]],
		hills = [[0.28, 45.0, 8.0], [0.34, 45.0, -7.0], [0.42, 50.0, 9.0], [0.48, 45.0, -6.0]],
		stunts = [["helix", 0.91, {side = 1.0}], ["steil", 0.358, 0.388]],
	},
	frostgipfel = {
		tunnel = "eis",
		tunnels = [[0.60, 0.628]],
		hills = [[0.07, 60.0, 10.0], [0.13, 45.0, -6.0], [0.36, 45.0, 8.0], [0.75, 50.0, 8.0]],
		stunts = [["steil", 0.408, 0.472], ["steil", 0.517, 0.583]],
	},
	gletscher = {
		tunnel = "eis",
		tunnels = [[0.33, 0.37]],
		hills = [[0.07, 60.0, 11.0], [0.30, 40.0, 6.0], [0.81, 50.0, 9.0], [0.88, 50.0, -8.0], [0.94, 45.0, 6.0]],
		stunts = [["steil", 0.546, 0.594]],
	},
	polarlicht = {
		tunnel = "eis",
		tunnels = [[0.43, 0.462]],
		hills = [[0.07, 60.0, 10.0], [0.33, 50.0, 9.0], [0.40, 50.0, -4.0], [0.51, 60.0, 11.0], [0.76, 35.0, 5.0]],
	},
	winterdorf = {
		tunnel = "stollen",
		tunnels = [[0.35, 0.385]],
		hills = [[0.05, 40.0, 6.0], [0.29, 50.0, 9.0], [0.58, 50.0, 9.0], [0.65, 50.0, -6.0], [0.93, 45.0, 7.0]],
	},
	vulkanschlund = {
		tunnel = "lava",
		hills = [[0.07, 50.0, 8.0], [0.14, 45.0, 6.0]],
		stunts = [["trichter", 0.62, {side = 1.0}]],
	},
	drachenhort = {
		tunnel = "knochen",
		tunnels = [[0.416, 0.483]],
		hills = [[0.27, 45.0, 8.0], [0.36, 50.0, -6.0], [0.67, 40.0, 6.0], [0.87, 50.0, 9.0], [0.93, 45.0, -5.0]],
		stunts = [["helix", 0.31, {side = 1.0}]],
	},
	schmiede = {
		tunnel = "rohr",
		tunnels = [[0.231, 0.268], [0.593, 0.631]],
		hills = [[0.33, 50.0, 9.0], [0.41, 50.0, -6.0], [0.55, 45.0, 7.0], [0.84, 50.0, 8.0], [0.91, 45.0, -5.0]],
		stunts = [["steil", 0.472, 0.503]],
	},
	aschewald = {
		tunnel = "lava",
		tunnels = [[0.33, 0.365]],
		hills = [[0.05, 45.0, 7.0], [0.28, 45.0, 8.0], [0.42, 50.0, 9.0], [0.49, 50.0, -7.0]],
	},
	adlerhorst = {
		tunnel = "grotte",
		tunnels = [[0.385, 0.42]],
		hills = [[0.08, 60.0, 9.0], [0.32, 50.0, 9.0], [0.55, 50.0, 8.0], [0.70, 50.0, -8.0]],
		stunts = [["helix", 0.62, {side = -1.0, rise = -9.5}], ["steil", 0.474, 0.505]],
	},
	wolkenkloster = {
		tunnel = "burg",
		tunnels = [[0.43, 0.462]],
		hills = [[0.35, 45.0, 8.0], [0.50, 50.0, -7.0], [0.71, 40.0, 7.0], [0.92, 50.0, 8.0]],
		stunts = [["helix", 0.11, {side = 1.0}]],
	},
	kristallhoehle = {
		tunnel = "kristall",
		tunnels = [[0.15, 0.181], [0.367, 0.405], [0.608, 0.651]],
		hills = [[0.06, 50.0, 9.0], [0.12, 45.0, -7.0], [0.70, 50.0, 8.0]],
		stunts = [["steil", 0.731, 0.769]],
	},
	wasserfall = {
		tunnel = "grotte",
		tunnels = [[0.35, 0.385]],
		hills = [[0.07, 60.0, 10.0], [0.42, 45.0, -5.0], [0.52, 50.0, 6.0], [0.73, 45.0, 7.0]],
	},
	neonstadt = {
		tunnel = "neon",
		tunnels = [[0.47, 0.51]],
		hills = [[0.17, 60.0, 10.0], [0.69, 50.0, 9.0]],
		stunts = [["loop", 0.58, {side = 1.0}], ["steil", 0.918, 0.960]],
	},
	containerhafen = {
		tunnel = "container",
		tunnels = [[0.146, 0.177]],
		hills = [[0.07, 50.0, 9.0], [0.23, 45.0, 7.0], [0.39, 45.0, 7.0], [0.57, 45.0, 6.0]],
		stunts = [["steil", 0.314, 0.336]],
	},
	hochhausdaecher = {
		tunnel = "rohr",
		tunnels = [[0.36, 0.39]],
		hills = [[0.33, 45.0, 8.0], [0.57, 45.0, -6.0], [0.71, 45.0, 9.0], [0.92, 50.0, 8.0]],
		stunts = [["helix", 0.10, {side = 1.0}], ["steil", 0.626, 0.667]],
	},
	rummelplatz = {
		tunnel = "zelt",
		tunnels = [[0.38, 0.41]],
		hills = [[0.25, 45.0, -5.0], [0.30, 45.0, 9.0], [0.36, 45.0, -5.0], [0.44, 45.0, 8.0], [0.73, 45.0, 8.0]],
		stunts = [["loop", 0.50, {side = 1.0}]],
	},
	dschungeltempel = {
		tunnel = "tempel",
		hills = [[0.06, 50.0, 8.0], [0.13, 50.0, -3.0], [0.22, 50.0, 8.0], [0.47, 50.0, 9.0], [0.73, 45.0, 8.0]],
	},
	pilzwald = {
		tunnel = "baum",
		tunnels = [[0.335, 0.375]],
		hills = [[0.07, 50.0, 8.0], [0.15, 50.0, -6.0], [0.585, 35.0, 5.0], [0.77, 35.0, 5.0]],
		stunts = [["helix", 0.25, {side = 1.0, turns = 2}]],
	},
	dinotal = {
		tunnel = "knochen",
		tunnels = [[0.49, 0.52]],
		hills = [[0.07, 55.0, 10.0], [0.32, 50.0, 9.0], [0.45, 45.0, -5.0], [0.56, 50.0, 9.0]],
		stunts = [["steil", 0.377, 0.419]],
	},
	geisterschloss = {
		tunnel = "burg",
		tunnels = [[0.21, 0.251], [0.594, 0.634]],
		hills = [[0.28, 40.0, 5.0], [0.88, 50.0, 8.0], [0.94, 45.0, -5.0]],
		stunts = [["helix", 0.32, {side = 1.0}]],
	},
	bonbontal = {
		tunnel = "zucker",
		tunnels = [[0.43, 0.456]],
		hills = [[0.08, 50.0, 9.0], [0.15, 50.0, -4.0], [0.20, 45.0, 6.0], [0.79, 35.0, 5.0]],
		stunts = [["trichter", 0.52, {side = 1.0}]],
	},
	spielzeugkiste = {
		tunnel = "klotz",
		tunnels = [[0.33, 0.36]],
		hills = [[0.28, 50.0, 9.0], [0.70, 45.0, 8.0], [0.90, 45.0, -5.0]],
		stunts = [["loop", 0.41, {side = 1.0}]],
	},
	fruehstueck = {
		tunnel = "brot",
		tunnels = [[0.47, 0.50]],
		hills = [[0.24, 35.0, 6.0], [0.87, 50.0, 9.0], [0.94, 45.0, -5.0]],
		stunts = [["trichter", 0.59, {side = 1.0}]],
	},
	bibliothek = {
		tunnel = "buch",
		tunnels = [[0.311, 0.345]],
		hills = [[0.07, 50.0, 8.0], [0.55, 50.0, 9.0], [0.61, 45.0, -5.0], [0.785, 35.0, 5.0]],
		stunts = [["helix", 0.17, {side = 1.0}]],
	},
	sternenbahn = {
		tunnel = "glas",
		tunnels = [[0.80, 0.835]],
		hills = [[0.07, 45.0, 9.0], [0.15, 45.0, -6.0], [0.71, 50.0, 9.0], [0.77, 45.0, -7.0]],
		stunts = [["loop", 0.43, {side = 1.0}], ["steil", 0.886, 0.962]],
	},
	mondbasis = {
		tunnel = "rohr",
		tunnels = [[0.565, 0.594]],
		hills = [[0.07, 60.0, 11.0], [0.32, 50.0, 8.0], [0.37, 45.0, -7.0], [0.49, 50.0, 9.0], [0.85, 50.0, 8.0]],
		stunts = [["steil", 0.405, 0.441]],
	},
	saturnringe = {
		tunnel = "glas",
		tunnels = [[0.06, 0.09]],
		hills = [[0.33, 60.0, 9.0], [0.62, 50.0, -8.0], [0.79, 50.0, 9.0]],
		stunts = [["trichter", 0.15, {side = 1.0}]],
	},
	galaxie = {
		tunnel = "glas",
		tunnels = [[0.86, 0.888]],
		hills = [[0.22, 50.0, 9.0], [0.30, 60.0, -9.0], [0.82, 50.0, 9.0], [0.93, 50.0, -8.0]],
		stunts = [["trichter", 0.58, {side = 1.0}]],
	},
}


static func of(id: String) -> Dictionary:
	return ALL.get(id, {})
