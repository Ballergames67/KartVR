class_name TrackList
## Alle Strecken, je vier hintereinander bilden einen Pokal. Farben, Himmel und Deko kommen aus TrackLooks.
## points: Ecken als (x, Höhe, z, Kurvenradius), der erste Punkt ist die Startlinie auf einer Geraden.
## road/wall: halbe Straßenbreite und Abstand der Bande. pads: (Anteil der Runde, Meter rechts). rows: Itemboxen.
## bridges/tunnels: [von, bis] als Anteil der Runde oder [Rechteck in x/z, Mindesthöhe].
## drops: Abgrund ohne Bande [von, bis, Seite], Seite 1 = rechts, -1 = links, 0 = beide.
## scatter: [Modell, Anzahl, Abstand von, bis, Größe von, bis].
## marks: Einzelstücke [Modell, x, z, Größe, Drehung in Grad, Höhe über Boden].

const ALL: Array[Dictionary] = [
	{
		id = "sonnenwiese", name = "Sonnenwiese", info = "Sanfte Hügel, ideal zum Einsteigen",
		points = [Vector4(0, 0, 40, 0), Vector4(0, 2, -110, 45), Vector4(120, 9, -130, 45), Vector4(130, 8, -40, 30),
			Vector4(60, 4, -20, 25), Vector4(70, 3, 50, 25), Vector4(170, 4, 40, 40), Vector4(170, 1, 140, 45), Vector4(0, 0, 140, 50)],
		road = 6.0, wall = 10.5, style = 0,
		colors = [Color(0.31, 0.32, 0.4), Color(0.25, 0.26, 0.34), Color(1, 0.97, 0.85), Color(0.95, 0.15, 0.15), Color(1, 1, 1),
			Color(0.36, 0.76, 0.26), Color(0.42, 0.82, 0.3)],
		ground = [Color(0.3, 0.68, 0.22), Color(0.62, 0.86, 0.32)], hills = 11.0, rim = 40.0,
		sky = [Color(0.12, 0.45, 0.95), Color(0.68, 0.9, 1), Color(0.55, 0.8, 0.6), Color(1, 0.96, 0.75)],
		light = [Color(1, 0.95, 0.84), 1.15, Color(0.72, 0.82, 1), 0.55, Vector3(-48, 35, 0)], fog = 0.0016,
		barrier = "tire", gate = "tire",
		pads = [Vector2(0.11, -2.5), Vector2(0.52, 2.5), Vector2(0.86, 0)], rows = [0.16, 0.36, 0.6, 0.78],
		scatter = [["oak", 70, 4, 50, 0.9, 1.5], ["birch", 40, 4, 45, 0.9, 1.3], ["bush", 70, 1.5, 25, 0.8, 1.4],
			["sunflower", 90, 1.0, 9, 0.8, 1.2], ["hay", 16, 3, 22, 0.9, 1.1], ["grass", 220, 0.8, 12, 0.8, 1.4], ["rock", 20, 3, 50, 0.7, 1.4]],
		marks = [["windmill", 100, -75, 1.3, 200, 0], ["windmill", -45, -40, 1.0, 100, 0], ["windmill", 215, 95, 1.2, -80, 0],
			["barn", 112, 88, 1.2, 10, 0], ["balloon", 40, -60, 1.0, 0, 34], ["balloon", 140, 0, 1.2, 0, 42], ["balloon", -50, 90, 0.9, 0, 30],
			["stand", -21, 85, 1.0, 90, 0]],
		clouds = 20,
	},
	{
		id = "kirschhain", name = "Kirschblütenhain", info = "Schwungvolle Bögen unter Blütenblättern",
		points = [Vector4(0, 8.3, -33, 0), Vector4(0, 10.1, -160, 60), Vector4(120, 22.8, -253, 60), Vector4(253, 27.8, -173, 60), Vector4(213, 17.7, -40, 47),
			Vector4(306, 12.7, 67, 51), Vector4(240, 5.1, 200, 60), Vector4(107, 12.7, 146, 47), Vector4(0, 5.1, 200, 53)],
		road = 6.0, wall = 10.0,
		pads = [Vector2(0.12, 0), Vector2(0.252, -2.5), Vector2(0.692, 2.5), Vector2(0.876, 0)], rows = [0.138, 0.284, 0.502, 0.724, 0.924],
	},
	{
		id = "herbstwald", name = "Herbstwald", info = "Buntes Laub und eine lange Haarnadel",
		points = [Vector4(0, 3.6, -8, 0), Vector4(0, 5.8, -121, 49), Vector4(-85, 15.6, -219, 49), Vector4(-206, 25.3, -194, 49), Vector4(-219, 27.2, -73, 46),
			Vector4(-121, 19.5, -24, 36), Vector4(-134, 15.6, 73, 41), Vector4(-255, 11.7, 109, 44), Vector4(-243, 5.8, 231, 51), Vector4(-73, 1.9, 243, 55),
			Vector4(0, 0, 182, 43)],
		road = 6.0, wall = 10.0,
		pads = [Vector2(0.105, 0), Vector2(0.289, -2.5), Vector2(0.706, 2.5), Vector2(0.894, 0)], rows = [0.124, 0.315, 0.529, 0.724, 0.924],
	},
	{
		id = "tulpenmuehlen", name = "Tulpenmühlen", info = "Flach, schnell und schnurgerade über den Deich",
		points = [Vector4(0, 2.1, -55, 0), Vector4(0, 2.1, -184, 40), Vector4(138, 2.1, -195, 46), Vector4(184, 4.2, -69, 41), Vector4(264, 6.3, -103, 39),
			Vector4(241, 4.2, -241, 44), Vector4(368, 2.1, -218, 48), Vector4(345, 2.1, 69, 52), Vector4(230, 6.3, 23, 41), Vector4(172, 4.2, 149, 44),
			Vector4(0, 2.1, 161, 48)],
		road = 7.0, wall = 11.0,
		pads = [Vector2(0.027, 0), Vector2(0.187, -2.9), Vector2(0.53, 2.9), Vector2(0.703, 0), Vector2(0.953, -2.9)], rows = [0.117, 0.315, 0.473, 0.567, 0.788, 0.937],
	},
	{
		id = "palmenbucht", name = "Palmenbucht", info = "Breite Küstenstraße mit Holzbrücke übers Meer",
		points = [Vector4(20, 2, 0, 0), Vector4(150, 2, -10, 60), Vector4(230, 2.5, 90, 60), Vector4(185, 2, 195, 50),
			Vector4(105, 2, 140, 40), Vector4(35, 5, 190, 45), Vector4(-60, 10, 195, 50), Vector4(-135, 3, 110, 50), Vector4(-105, 2, 5, 45)],
		road = 7.5, wall = 12.0, style = 1,
		colors = [Color(0.86, 0.62, 0.38), Color(0.72, 0.48, 0.28), Color(1, 1, 1), Color(0.1, 0.65, 0.85), Color(1, 1, 1),
			Color(0.98, 0.87, 0.6), Color(0.95, 0.82, 0.54)],
		ground = [Color(0.99, 0.88, 0.62), Color(0.45, 0.78, 0.35)], hills = 5.0, rim = 0.0, island = 34.0,
		liquid = [Color(0.02, 0.5, 0.75), Color(0.15, 0.85, 0.88), Color(1, 1, 1)], liquid_level = 0.0,
		sky = [Color(0.05, 0.5, 0.98), Color(0.75, 0.96, 1), Color(0.3, 0.8, 0.9), Color(1, 0.98, 0.8)],
		light = [Color(1, 0.96, 0.85), 1.2, Color(0.75, 0.9, 1), 0.6, Vector3(-58, -40, 0)], fog = 0.0013,
		barrier = "rope", gate = "surf",
		bridges = [[Rect2(-125, 135, 215, 90), 2.6]],
		pads = [Vector2(0.12, 0), Vector2(0.55, -3), Vector2(0.62, 3), Vector2(0.9, 0)], rows = [0.17, 0.33, 0.5, 0.74],
		scatter = [["palm", 85, 2.5, 26, 0.9, 1.4], ["parasol", 40, 2.5, 18, 0.9, 1.1], ["shell", 60, 1.0, 16, 0.7, 1.5],
			["fern", 60, 1.5, 22, 0.7, 1.2], ["rock", 26, 6, 32, 0.6, 1.4], ["castle", 14, 2.5, 14, 0.8, 1.2]],
		marks = [["lighthouse", 265, 140, 1.5, 0, 0], ["hut", 60, -30, 1.2, 180, 0], ["hut", 84, -32, 1.1, 170, 0], ["hut", 187, 70, 1.2, 120, 0],
			["boat", 40, 90, 1.3, 40, 0], ["boat", -20, 60, 1.0, 110, 0], ["boat", -70, 260, 1.6, 200, 0], ["boat", 90, 60, 0.9, 300, 0],
			["boat", 300, 20, 1.5, 80, 0], ["stand", 0, -25, 1.0, 0, 0]],
		clouds = 14,
	},
	{
		id = "korallenriff", name = "Korallenriff", info = "Auf dem Meeresgrund durch bunte Korallen",
		points = [Vector4(22, 6.1, -33, 0), Vector4(27, 6.1, -147, 51), Vector4(147, 16.2, -227, 53), Vector4(200, 10.1, -107, 40), Vector4(321, 18.2, -147, 48),
			Vector4(414, 28.3, -27, 56), Vector4(307, 18.2, 67, 45), Vector4(347, 10.1, 200, 51), Vector4(187, 6.1, 240, 56), Vector4(120, 14.2, 120, 45),
			Vector4(13, 6.1, 187, 51)],
		road = 7.0, wall = 11.0,
		pads = [Vector2(0.1, 0), Vector2(0.357, -2.9), Vector2(0.643, 2.9), Vector2(0.94, 0)], rows = [0.124, 0.293, 0.556, 0.755, 0.924],
		tunnels = [[0.459, 0.559]],
	},
	{
		id = "piratenbucht", name = "Piratenbucht", info = "Um die Bucht, vorbei an alten Schiffen",
		points = [Vector4(-15, 5.5, -71, 0), Vector4(-24, 5.5, -158, 49), Vector4(85, 13.9, -255, 51), Vector4(243, 25, -243, 53), Vector4(328, 33.3, -134, 51),
			Vector4(279, 22.2, 0, 44), Vector4(377, 11.1, 109, 49), Vector4(291, 5.5, 231, 53), Vector4(146, 5.5, 219, 46), Vector4(121, 8.3, 85, 39),
			Vector4(0, 5.5, 73, 41)],
		road = 7.0, wall = 11.0,
		pads = [Vector2(0.076, 0), Vector2(0.186, -2.9), Vector2(0.389, 2.9), Vector2(0.582, 0), Vector2(0.955, -2.9)], rows = [0.103, 0.293, 0.423, 0.603, 0.775, 0.937],
	},
	{
		id = "klippen", name = "Leuchtturmklippen", info = "Hoch über dem Meer, ohne Zaun an der Kante",
		points = [Vector4(0, 33.6, -163, 0), Vector4(0, 36.3, -267, 51), Vector4(80, 45.3, -347, 48), Vector4(174, 49.9, -280, 48), Vector4(120, 40.8, -147, 45),
			Vector4(187, 36.3, -53, 45), Vector4(134, 29.5, 67, 48), Vector4(227, 20.4, 160, 53), Vector4(147, 18.1, 294, 56), Vector4(13, 20.4, 280, 53),
			Vector4(-67, 24.9, 134, 56), Vector4(0, 29.5, 0, 60)],
		road = 7.0, wall = 10.5,
		pads = [Vector2(0.081, 0), Vector2(0.232, -2.9), Vector2(0.716, 2.9), Vector2(0.829, 0), Vector2(0.952, -2.9)], rows = [0.099, 0.261, 0.41, 0.581, 0.77, 0.937],
		drops = [[0.818, 0.876, 1], [0.033, 0.103, -1], [0.375, 0.488, 1]],
	},
	{
		id = "oasenbasar", name = "Oasenbasar", info = "Zwischen Ständen und Zelten um die Oase",
		points = [Vector4(-23, 3.5, -74, 0), Vector4(0, 4.6, -160, 49), Vector4(160, 9.2, -184, 52), Vector4(209, 16, -61, 47), Vector4(98, 18.3, -37, 39),
			Vector4(110, 13.7, 61, 42), Vector4(233, 9.2, 74, 47), Vector4(245, 4.6, 196, 49), Vector4(74, 2.3, 221, 54), Vector4(-74, 2.3, 172, 49),
			Vector4(-49, 2.3, 25, 49)],
		road = 6.5, wall = 10.5,
		pads = [Vector2(0.1, 0), Vector2(0.619, -2.7), Vector2(0.742, 2.7), Vector2(0.865, 0)], rows = [0.124, 0.369, 0.529, 0.724, 0.938],
	},
	{
		id = "pharaonengrab", name = "Pharaonengrab", info = "Rechte Winkel und ein Gang durch die Pyramide",
		points = [Vector4(0, 5.1, -116, 0), Vector4(0, 6.9, -214, 31), Vector4(107, 11.5, -214, 31), Vector4(107, 16.1, -107, 31), Vector4(226, 20.7, -107, 31),
			Vector4(226, 25.3, -250, 31), Vector4(345, 23, -250, 33), Vector4(345, 9.2, 24, 33), Vector4(238, 6.9, 24, 31), Vector4(238, 4.6, 131, 31),
			Vector4(107, 2.3, 131, 31), Vector4(107, 2.3, 36, 31), Vector4(0, 2.3, 36, 33)],
		road = 6.5, wall = 10.0,
		pads = [Vector2(0.137, 0), Vector2(0.273, -2.7), Vector2(0.463, 2.7), Vector2(0.733, 0), Vector2(0.953, -2.7)], rows = [0.094, 0.288, 0.446, 0.617, 0.757, 0.937],
		tunnels = [[0.462, 0.553]],
	},
	{
		id = "kaktuscanyon", name = "Kaktuscanyon", info = "Große Acht mit Brücke über die Schlucht",
		points = [Vector4(45, 5.7, -28, 0), Vector4(200, 7, -106, 71), Vector4(318, 15.7, -82, 65), Vector4(341, 24.5, 47, 65), Vector4(223, 28, 106, 71),
			Vector4(-200, 24.5, -106, 71), Vector4(-318, 17.5, -82, 65), Vector4(-341, 7, 47, 65), Vector4(-223, 3.5, 106, 71)],
		road = 7.0, wall = 10.5,
		pads = [Vector2(0.121, 0), Vector2(0.345, -2.9), Vector2(0.457, 2.9), Vector2(0.842, 0), Vector2(0.954, -2.9)], rows = [0.076, 0.284, 0.437, 0.576, 0.784, 0.937],
		bridges = [[0.443, 0.496]],
		drops = [[0.202, 0.297, -1], [0.361, 0.427, 0], [0.496, 0.562, 0], [0.633, 0.718, 1]],
	},
	{
		id = "goldmine", name = "Goldgräbermine", info = "Schienen, Stollen und eine Spirale bergab",
		points = [Vector4(0, 25.9, -21, 0), Vector4(0, 30.2, -102, 41), Vector4(68, 36.7, -170, 38), Vector4(170, 41, -147, 41), Vector4(181, 34.5, -45, 38),
			Vector4(102, 28, 0, 34), Vector4(113, 21.6, 90, 36), Vector4(215, 15.1, 113, 38), Vector4(271, 10.8, 23, 38), Vector4(362, 8.6, 68, 41),
			Vector4(328, 6.5, 192, 48), Vector4(192, 6.5, 226, 48), Vector4(45, 10.8, 192, 50), Vector4(0, 19.4, 102, 43)],
		road = 6.0, wall = 9.5,
		pads = [Vector2(0.069, 0), Vector2(0.203, -2.5), Vector2(0.386, 2.5), Vector2(0.683, 0), Vector2(0.869, -2.5)], rows = [0.09, 0.284, 0.41, 0.603, 0.77, 0.937],
		tunnels = [[0.199, 0.241], [0.676, 0.72]],
	},
	{
		id = "frostgipfel", name = "Frostgipfel", info = "Langer Anstieg, dann Serpentinen ins Tal",
		points = [Vector4(0, 0, 40, 0), Vector4(0, 5, -150, 45), Vector4(150, 30, -150, 35), Vector4(150, 34, -90, 20),
			Vector4(60, 27, -90, 20), Vector4(60, 25, -46, 20), Vector4(150, 18, -46, 20), Vector4(150, 16, -2, 20),
			Vector4(60, 10, -2, 20), Vector4(60, 8, 42, 20), Vector4(150, 3, 42, 20), Vector4(150, 1, 115, 35), Vector4(0, 0, 115, 35)],
		road = 6.0, wall = 9.5, style = 2,
		colors = [Color(0.86, 0.93, 1), Color(0.64, 0.8, 0.96), Color(1, 1, 1), Color(0.15, 0.4, 0.9), Color(1, 1, 1),
			Color(0.95, 0.97, 1), Color(0.9, 0.94, 1)],
		ground = [Color(0.93, 0.96, 1), Color(0.78, 0.88, 1)], hills = 16.0, rim = 70.0,
		sky = [Color(0.25, 0.4, 0.85), Color(1, 0.8, 0.75), Color(0.85, 0.88, 1), Color(1, 0.88, 0.7)],
		light = [Color(1, 0.87, 0.76), 1.05, Color(0.68, 0.76, 1), 0.65, Vector3(-28, 60, 0)], fog = 0.0028,
		barrier = "snow", gate = "ice",
		pads = [Vector2(0.09, 0), Vector2(0.24, -2.5), Vector2(0.88, 2)], rows = [0.13, 0.3, 0.52, 0.72, 0.92],
		scatter = [["snowpine", 170, 3, 60, 0.9, 1.9], ["snowman", 18, 2, 12, 0.8, 1.2], ["icicle", 40, 2.5, 40, 0.7, 1.7],
			["snowrock", 40, 2, 45, 0.7, 1.6], ["drift", 80, 1.0, 20, 0.8, 1.6]],
		marks = [["cabin", 105, 85, 1.4, 180, 0], ["cabin", 125, 78, 1.1, 200, 0], ["cabin", -28, -20, 1.2, 90, 0], ["igloo", 28, 70, 1.5, 0, 0],
			["igloo", 100, 18, 1.1, 60, 0], ["peak", 250, -210, 3.2, 0, 0], ["peak", -140, -150, 2.6, 40, 0], ["peak", 90, -310, 3.6, 90, 0]],
		flakes = [Color(1, 1, 1), Vector3(0.6, -1.6, 0.3), 0.05, 260], clouds = 8,
	},
	{
		id = "gletscher", name = "Gletscherspalte", info = "Blaues Eis, tiefe Spalten, kein Geländer",
		points = [Vector4(0, 13.3, -102, 0), Vector4(0, 16.1, -179, 54), Vector4(-77, 26.2, -294, 51), Vector4(-218, 36.3, -282, 54), Vector4(-192, 42.4, -141, 46),
			Vector4(-294, 36.3, -51, 46), Vector4(-230, 28.2, 77, 44), Vector4(-333, 18.2, 179, 49), Vector4(-205, 10.1, 282, 56), Vector4(-77, 6.1, 218, 49),
			Vector4(-102, 6.1, 77, 46), Vector4(0, 8.1, 38, 46)],
		road = 7.0, wall = 10.5,
		pads = [Vector2(0.077, 0), Vector2(0.254, -2.9), Vector2(0.42, 2.9), Vector2(0.694, 0), Vector2(0.957, -2.9)], rows = [0.103, 0.27, 0.437, 0.608, 0.793, 0.941],
		drops = [[0.167, 0.244, 1], [0.334, 0.37, 0], [0.42, 0.519, 1]],
	},
	{
		id = "polarlicht", name = "Polarlichtsee", info = "Über den gefrorenen See unter grünem Himmel",
		points = [Vector4(-10, 4.1, -143, 0), Vector4(0, 4.1, -209, 52), Vector4(136, 6.1, -283, 57), Vector4(283, 10.1, -234, 57), Vector4(296, 14.2, -99, 49),
			Vector4(197, 12.2, -12, 44), Vector4(308, 8.1, 74, 49), Vector4(283, 4.1, 222, 57), Vector4(136, 2, 271, 57), Vector4(-12, 2, 209, 52),
			Vector4(62, 4.1, 74, 47), Vector4(-25, 4.1, -49, 49)],
		road = 8.0, wall = 12.0,
		pads = [Vector2(0.055, 0), Vector2(0.168, -3.4), Vector2(0.503, 3.4), Vector2(0.687, 0), Vector2(0.874, -3.4)], rows = [0.103, 0.27, 0.437, 0.603, 0.797, 0.914],
	},
	{
		id = "winterdorf", name = "Lebkuchendorf", info = "Verschneite Gassen mit Lichterketten",
		points = [Vector4(-21, 4.7, -80, 0), Vector4(0, 6, -138, 43), Vector4(100, 12, -201, 45), Vector4(201, 18, -138, 40), Vector4(188, 21, -25, 35),
			Vector4(301, 18, 0, 40), Vector4(313, 12, 125, 43), Vector4(188, 9, 163, 40), Vector4(113, 12, 75, 35), Vector4(25, 6, 163, 40),
			Vector4(-75, 3, 113, 43), Vector4(-50, 3, 0, 45)],
		road = 6.0, wall = 9.5,
		pads = [Vector2(0.072, 0), Vector2(0.252, -2.5), Vector2(0.424, 2.5), Vector2(0.951, 0)], rows = [0.106, 0.351, 0.533, 0.724, 0.915],
	},
	{
		id = "vulkanschlund", name = "Vulkanschlund", info = "Kurz, eng und mitten durch den Lavatunnel",
		points = [Vector4(0, 5, 30, 0), Vector4(0, 5, -50, 25), Vector4(60, 7, -90, 24), Vector4(55, 11, -165, 28),
			Vector4(155, 15, -165, 32), Vector4(195, 11, -90, 25), Vector4(130, 7, -45, 22), Vector4(175, 5, 25, 24),
			Vector4(110, 5, 90, 30), Vector4(0, 5, 90, 32)],
		road = 5.5, wall = 9.0, style = 3,
		colors = [Color(0.23, 0.2, 0.25), Color(0.3, 0.26, 0.31), Color(1, 0.42, 0.05), Color(0.95, 0.4, 0.05), Color(0.16, 0.13, 0.17),
			Color(0.36, 0.28, 0.34), Color(0.4, 0.31, 0.37)],
		ground = [Color(0.34, 0.27, 0.33), Color(0.2, 0.17, 0.25)], hills = 7.0, rim = 45.0, island = 30.0,
		liquid = [Color(0.85, 0.14, 0.01), Color(1, 0.45, 0.03), Color(1, 0.9, 0.3)], liquid_level = 1.0, liquid_speed = 0.35,
		sky = [Color(0.1, 0.06, 0.2), Color(0.95, 0.4, 0.16), Color(0.5, 0.1, 0.03), Color(1, 0.6, 0.2)],
		light = [Color(1, 0.8, 0.62), 1.15, Color(0.72, 0.6, 0.85), 0.75, Vector3(-40, 150, 0)], fog = 0.0016, fog_color = Color(0.42, 0.16, 0.2),
		barrier = "basalt", gate = "bone",
		tunnels = [[Rect2(75, -180, 60, 30), 0.0]],
		pads = [Vector2(0.06, 0), Vector2(0.42, 0), Vector2(0.8, -2)], rows = [0.12, 0.31, 0.55, 0.76],
		scatter = [["spike", 110, 2.5, 45, 0.7, 2.0], ["lavarock", 70, 2, 40, 0.7, 1.7], ["deadtree", 40, 3, 26, 0.9, 1.5],
			["bones", 16, 2, 14, 0.8, 1.4], ["ember", 60, 1.0, 14, 0.7, 1.4]],
		marks = [["volcano", 115, -108, 1.0, 0, 0], ["volcano", 330, -120, 2.4, 50, 0], ["volcano", -190, -60, 2.0, 120, 0], ["skull", -26, -20, 1.6, 60, 0],
			["skull", 65, 45, 2.0, 200, 0]],
		flakes = [Color(1, 0.55, 0.1), Vector3(0.5, 1.3, 0.2), 0.035, 200], clouds = 0,
	},
	{
		id = "drachenhort", name = "Drachenhort", info = "Rund um das Nest des schlafenden Drachen",
		points = [Vector4(0, 8.3, -102, 0), Vector4(0, 9.8, -184, 44), Vector4(80, 17.6, -252, 44), Vector4(172, 25.5, -184, 39), Vector4(115, 31.3, -80, 37),
			Vector4(207, 35.3, -23, 39), Vector4(310, 39.2, -103, 41), Vector4(390, 33.3, -11, 46), Vector4(333, 23.5, 103, 44), Vector4(218, 15.7, 126, 44),
			Vector4(138, 9.8, 218, 46), Vector4(0, 5.9, 207, 48), Vector4(-69, 3.9, 103, 44), Vector4(0, 5.9, 23, 44)],
		road = 6.5, wall = 10.0,
		pads = [Vector2(0.065, 0), Vector2(0.332, -2.7), Vector2(0.565, 2.7), Vector2(0.719, 0), Vector2(0.929, -2.7)], rows = [0.081, 0.284, 0.432, 0.59, 0.752, 0.946],
		tunnels = [[0.416, 0.483]],
	},
	{
		id = "schmiede", name = "Zwergenschmiede", info = "Enge Hallen zwischen Amboss und Glut",
		points = [Vector4(0, 4.8, -41, 0), Vector4(0, 4.8, -120, 36), Vector4(60, 7.2, -180, 36), Vector4(180, 11.9, -180, 38), Vector4(240, 16.7, -120, 36),
			Vector4(240, 19.1, -24, 34), Vector4(144, 19.1, 0, 31), Vector4(144, 14.3, 84, 31), Vector4(264, 9.5, 108, 36), Vector4(252, 7.2, 216, 38),
			Vector4(96, 4.8, 228, 38), Vector4(72, 4.8, 132, 31), Vector4(0, 4.8, 96, 36)],
		road = 6.0, wall = 9.0,
		pads = [Vector2(0.152, 0), Vector2(0.504, -2.5), Vector2(0.684, 2.5), Vector2(0.949, 0)], rows = [0.097, 0.32, 0.524, 0.724, 0.929],
		tunnels = [[0.231, 0.268], [0.593, 0.631]],
	},
	{
		id = "aschewald", name = "Aschewald", info = "Verkohlte Bäume und glimmende Glut",
		points = [Vector4(0, 5.9, -45, 0), Vector4(0, 6.8, -172, 46), Vector4(-103, 15.9, -217, 46), Vector4(-183, 22.7, -149, 41), Vector4(-126, 18.2, -57, 37),
			Vector4(-229, 25, 11, 39), Vector4(-321, 29.6, -46, 41), Vector4(-378, 22.7, 57, 46), Vector4(-298, 13.6, 160, 46), Vector4(-160, 9.1, 126, 41),
			Vector4(-80, 4.5, 206, 43), Vector4(0, 4.5, 149, 43)],
		road = 6.5, wall = 10.0,
		pads = [Vector2(0.105, 0), Vector2(0.322, -2.7), Vector2(0.652, 2.7), Vector2(0.891, 0)], rows = [0.124, 0.342, 0.497, 0.751, 0.924],
	},
	{
		id = "adlerhorst", name = "Adlerhorst", info = "Steil hinauf, dann Kehren über dem Abgrund",
		points = [Vector4(0, 5.4, -28, 0), Vector4(0, 8.5, -137, 46), Vector4(68, 18.1, -228, 46), Vector4(205, 27.7, -239, 43), Vector4(262, 33, -148, 34),
			Vector4(125, 36.2, -114, 27), Vector4(125, 33, -52, 27), Vector4(262, 27.7, -46, 32), Vector4(284, 22.3, 46, 32), Vector4(148, 18.1, 61, 27),
			Vector4(148, 14.9, 121, 27), Vector4(284, 9.6, 137, 36), Vector4(273, 5.3, 239, 41), Vector4(102, 1.1, 250, 52), Vector4(0, 0, 159, 50)],
		road = 6.5, wall = 10.0,
		pads = [Vector2(0.024, 0), Vector2(0.15, -2.7), Vector2(0.285, 2.7), Vector2(0.755, 0), Vector2(0.92, -2.7)], rows = [0.089, 0.231, 0.388, 0.517, 0.633, 0.789, 0.946],
		drops = [[0.153, 0.238, -1], [0.277, 0.314, 0], [0.386, 0.418, -1], [0.506, 0.538, 0]],
	},
	{
		id = "wolkenkloster", name = "Wolkenkloster", info = "Schwebende Inseln weit über den Wolken",
		points = [Vector4(0, 6, -120, 0), Vector4(0, 6, -176, 47), Vector4(103, 12, -220, 47), Vector4(147, 21, -337, 47), Vector4(264, 27, -337, 47),
			Vector4(308, 30, -220, 44), Vector4(425, 36, -176, 47), Vector4(425, 30, -44, 47), Vector4(308, 24, 0, 44), Vector4(264, 15, 117, 47),
			Vector4(147, 9, 117, 47), Vector4(103, 6, 0, 44), Vector4(0, 6, -44, 47)],
		road = 6.5, wall = 9.5,
		pads = [Vector2(0.061, 0), Vector2(0.386, -2.7), Vector2(0.564, 2.7), Vector2(0.814, 0)], rows = [0.142, 0.324, 0.502, 0.742, 0.915],
		drops = [[0.059, 0.091, 0], [0.214, 0.264, -1], [0.389, 0.425, 0], [0.561, 0.597, 0], [0.723, 0.772, -1]],
	},
	{
		id = "kristallhoehle", name = "Kristallhöhle", info = "Funkelnde Gänge tief unter dem Berg",
		points = [Vector4(0, 8.3, -73, 0), Vector4(0, 7.1, -172, 48), Vector4(106, 2.4, -172, 45), Vector4(145, 0, -79, 40), Vector4(238, 4.7, -132, 42),
			Vector4(330, 14.2, -53, 48), Vector4(278, 21.3, 53, 42), Vector4(357, 28.4, 145, 48), Vector4(251, 33.2, 238, 50), Vector4(159, 26.1, 145, 42),
			Vector4(66, 19, 225, 48), Vector4(-40, 11.8, 159, 50), Vector4(0, 9.5, 26, 53)],
		road = 6.5, wall = 10.0,
		pads = [Vector2(0.279, 0), Vector2(0.438, -2.7), Vector2(0.772, 2.7), Vector2(0.949, 0)], rows = [0.102, 0.302, 0.542, 0.711, 0.906],
		tunnels = [[0.15, 0.181], [0.367, 0.405], [0.608, 0.651]],
	},
	{
		id = "wasserfall", name = "Wasserfallschlucht", info = "Unter dem Wasserfall durch und oben drüber",
		points = [Vector4(0, 6.3, -73, 0), Vector4(0, 7.3, -213, 52), Vector4(118, 14.6, -272, 54), Vector4(237, 24.3, -201, 52), Vector4(201, 31.6, -71, 47),
			Vector4(71, 34, -24, 50), Vector4(-95, 31.6, 24, 50), Vector4(-201, 24.3, 95, 50), Vector4(-177, 14.6, 213, 54), Vector4(-47, 7.3, 237, 52),
			Vector4(0, 4.9, 130, 52)],
		road = 7.0, wall = 10.5,
		pads = [Vector2(0.027, 0), Vector2(0.2, -2.9), Vector2(0.373, 2.9), Vector2(0.487, 0), Vector2(0.913, -2.9)], rows = [0.126, 0.297, 0.423, 0.603, 0.752, 0.937],
		bridges = [[0.462, 0.513]],
		drops = [[0.373, 0.415, 1]],
	},
	{
		id = "neonstadt", name = "Neonstadt", info = "Rechte Winkel und eine Brücke über die eigene Strecke",
		points = [Vector4(0, 0, 75, 0), Vector4(0, 0, -60, 18), Vector4(110, 0, -60, 18), Vector4(110, 0, -120, 18), Vector4(185, 0, -120, 18),
			Vector4(185, 0, 10, 20), Vector4(45, 9, 10, 0), Vector4(-45, 9, 10, 0), Vector4(-130, 0, 10, 18), Vector4(-130, 0, 75, 18),
			Vector4(-70, 0, 75, 18), Vector4(-70, 0, 145, 18), Vector4(0, 0, 145, 20)],
		road = 6.5, wall = 9.5, style = 4,
		colors = [Color(0.1, 0.1, 0.19), Color(0.25, 0.2, 0.5), Color(0.15, 0.95, 1), Color(1, 0.15, 0.65), Color(0.2, 0.1, 0.45),
			Color(0.17, 0.17, 0.28), Color(0.2, 0.2, 0.32)],
		ground = [Color(0.12, 0.12, 0.2), Color(0.14, 0.13, 0.23)], hills = 0.0, rim = 0.0,
		sky = [Color(0.02, 0.02, 0.1), Color(0.35, 0.1, 0.45), Color(0.08, 0.05, 0.16), Color(1, 0.95, 0.85)], stars = 0.7,
		light = [Color(0.72, 0.75, 1), 0.7, Color(0.62, 0.5, 0.95), 0.75, Vector3(-50, 200, 0)], fog = 0.0022,
		barrier = "neon", gate = "neon", bridges = [[Rect2(-75, 0, 150, 20), 1.5]],
		pads = [Vector2(0.07, -2.5), Vector2(0.33, 2), Vector2(0.47, 0), Vector2(0.9, 0)], rows = [0.1, 0.27, 0.42, 0.62, 0.82],
		scatter = [["tower", 150, 9, 130, 0.8, 1.7], ["lamp", 80, 1.4, 1.9, 1.0, 1.0], ["sign", 42, 3, 8, 0.8, 1.2], ["planter", 50, 1.8, 5, 0.9, 1.1]],
		marks = [["wheel", 60, -25, 1.0, 90, 0], ["spire", -62, -70, 1.6, 0, 0], ["spire", 250, -40, 2.0, 0, 0], ["spire", 60, 110, 1.4, 0, 0],
			["blimp", 60, 60, 1.2, 30, 48], ["blimp", -100, -40, 1.0, 140, 55], ["stand", 21, 120, 1.0, -90, 0]],
		clouds = 0,
	},
	{
		id = "containerhafen", name = "Containerhafen", info = "Zickzack zwischen Kränen und Containern",
		points = [Vector4(0, 0, -95, 0), Vector4(0, 0, -197, 33), Vector4(59, 0, -256, 33), Vector4(158, 2.4, -256, 32), Vector4(158, 7.2, -138, 30),
			Vector4(79, 9.6, -98, 28), Vector4(79, 9.6, -20, 28), Vector4(177, 7.2, 0, 32), Vector4(256, 4.8, -59, 32), Vector4(325, 2.4, 0, 32),
			Vector4(325, 0, 118, 35), Vector4(227, 0, 158, 35), Vector4(128, 0, 98, 32), Vector4(0, 0, 98, 35)],
		road = 7.0, wall = 10.5,
		pads = [Vector2(0.214, 0), Vector2(0.39, -2.9), Vector2(0.583, 2.9), Vector2(0.734, 0), Vector2(0.921, -2.9)], rows = [0.103, 0.293, 0.414, 0.603, 0.77, 0.937],
		tunnels = [[0.146, 0.177]],
	},
	{
		id = "hochhausdaecher", name = "Hochhausdächer", info = "Von Dach zu Dach über den Lichtern der Stadt",
		points = [Vector4(-9, 6, -99, 0), Vector4(0, 6, -183, 45), Vector4(92, 15, -275, 45), Vector4(223, 24, -275, 42), Vector4(223, 30, -144, 39),
			Vector4(340, 24, -79, 42), Vector4(340, 18, 52, 42), Vector4(236, 15, 118, 39), Vector4(236, 9, 236, 42), Vector4(79, 6, 236, 42),
			Vector4(79, 6, 118, 37), Vector4(-26, 6, 52, 45)],
		road = 7.0, wall = 10.0,
		pads = [Vector2(0.086, 0), Vector2(0.252, -2.9), Vector2(0.514, 2.9), Vector2(0.839, 0), Vector2(0.952, -2.9)], rows = [0.103, 0.27, 0.437, 0.603, 0.779, 0.937],
		drops = [[0.173, 0.209, 0], [0.339, 0.38, 0], [0.432, 0.464, 0], [0.598, 0.627, 0], [0.678, 0.716, -1]],
	},
	{
		id = "rummelplatz", name = "Rummelplatz", info = "Durch die Spirale und oben wieder hinaus",
		points = [Vector4(0, 2.1, -55, 0), Vector4(0, 2.1, -134, 33), Vector4(92, 2.1, -167, 35), Vector4(176, 4.2, -117, 33), Vector4(184, 6.2, 0, 33),
			Vector4(100, 10.4, 59, 30), Vector4(42, 16.6, -17, 28), Vector4(92, 22.8, -79, 28), Vector4(267, 18.7, -75, 35), Vector4(326, 10.4, 17, 37),
			Vector4(276, 6.2, 117, 37), Vector4(150, 2.1, 142, 37), Vector4(33, 2.1, 125, 35), Vector4(0, 2.1, 50, 32)],
		road = 7.0, wall = 10.5,
		pads = [Vector2(0.069, 0), Vector2(0.203, -2.9), Vector2(0.476, 2.9), Vector2(0.652, 0), Vector2(0.81, -2.9)], rows = [0.09, 0.288, 0.414, 0.603, 0.77, 0.946],
		bridges = [[0.472, 0.523]],
	},
	{
		id = "dschungeltempel", name = "Dschungeltempel", info = "Slalom durchs Dickicht und durch die Ruine",
		points = [Vector4(0, 3, 0, 0), Vector4(55, 3, 0, 24), Vector4(95, 5, -60, 22), Vector4(150, 6, -50, 22), Vector4(185, 7, 15, 24),
			Vector4(245, 8, 5, 24), Vector4(275, 6, -75, 28), Vector4(235, 9, -145, 30), Vector4(155, 11, -140, 26), Vector4(110, 11, -115, 28),
			Vector4(45, 8, -160, 28), Vector4(-60, 4, -140, 36), Vector4(-95, 3, -65, 34), Vector4(-85, 3, 0, 28)],
		road = 5.5, wall = 9.5, style = 5,
		colors = [Color(0.62, 0.58, 0.46), Color(0.5, 0.5, 0.4), Color(0.28, 0.4, 0.2), Color(0.45, 0.3, 0.16), Color(0.85, 0.7, 0.35),
			Color(0.24, 0.52, 0.2), Color(0.28, 0.57, 0.22)],
		ground = [Color(0.18, 0.44, 0.18), Color(0.34, 0.6, 0.24)], hills = 13.0, rim = 45.0,
		sky = [Color(0.15, 0.55, 0.6), Color(0.88, 0.97, 0.7), Color(0.3, 0.55, 0.3), Color(1, 0.97, 0.7)],
		light = [Color(1, 0.95, 0.7), 1.05, Color(0.62, 0.85, 0.66), 0.6, Vector3(-62, 20, 0)], fog = 0.0045,
		barrier = "log", gate = "totem",
		tunnels = [[Rect2(165, -165, 55, 45), 0.0]], bridges = [[Rect2(-45, -185, 75, 60), 4.4]],
		pads = [Vector2(0.03, 0), Vector2(0.5, 0), Vector2(0.72, 0)], rows = [0.1, 0.26, 0.43, 0.63, 0.86],
		scatter = [["jungletree", 150, 4, 55, 0.9, 1.7], ["fern", 170, 1.0, 22, 0.8, 1.7], ["bigflower", 60, 1.5, 16, 0.8, 1.4],
			["ruin", 36, 2.5, 22, 0.8, 1.4], ["mossrock", 40, 2, 30, 0.8, 1.8], ["mushroom", 50, 1.0, 14, 0.7, 1.5]],
		marks = [["temple", 192, -90, 1.5, 20, 0], ["temple", 10, -80, 1.8, 0, 0], ["totem", 30, -26, 1.6, 180, 0], ["totem", 122, 5, 1.8, 200, 0],
			["totem", -60, -35, 1.5, 120, 0]],
		flakes = [Color(1, 0.95, 0.4), Vector3(0.1, 0.1, 0.1), 0.04, 110], clouds = 6,
	},
	{
		id = "pilzwald", name = "Pilzwald", info = "Slalom zwischen haushohen Leuchtpilzen",
		points = [Vector4(5, 7.8, -60, 0), Vector4(0, 9, -141, 44), Vector4(77, 17.9, -231, 44), Vector4(167, 23.9, -167, 39), Vector4(257, 32.8, -244, 44),
			Vector4(360, 38.8, -167, 44), Vector4(296, 29.8, -64, 39), Vector4(373, 23.9, 39, 44), Vector4(270, 17.9, 116, 44), Vector4(180, 14.9, 26, 39),
			Vector4(103, 9, 129, 41), Vector4(13, 6, 77, 44)],
		road = 6.0, wall = 9.5,
		pads = [Vector2(0.081, 0), Vector2(0.242, -2.5), Vector2(0.5, 2.5), Vector2(0.946, 0)], rows = [0.106, 0.342, 0.524, 0.697, 0.929],
		tunnels = [[0.335, 0.375]],
	},
	{
		id = "dinotal", name = "Dinotal", info = "Weite Kurven im Schatten der Riesen",
		points = [Vector4(0, 7.6, -119, 0), Vector4(0, 8.4, -217, 50), Vector4(98, 16.9, -282, 50), Vector4(195, 25.3, -217, 46), Vector4(163, 21.1, -98, 41),
			Vector4(250, 16.9, -33, 41), Vector4(347, 25.3, -98, 46), Vector4(412, 31.7, 0, 50), Vector4(358, 23.2, 119, 46), Vector4(239, 14.8, 98, 43),
			Vector4(184, 8.4, 195, 46), Vector4(43, 4.2, 206, 50), Vector4(-65, 4.2, 130, 48), Vector4(0, 6.3, 22, 48)],
		road = 7.0, wall = 11.0,
		pads = [Vector2(0.078, 0), Vector2(0.219, -2.9), Vector2(0.484, 2.9), Vector2(0.703, 0), Vector2(0.956, -2.9)], rows = [0.099, 0.297, 0.437, 0.581, 0.788, 0.937],
	},
	{
		id = "geisterschloss", name = "Geisterschloss", info = "Spitze Kehren und ein Tor in die Gruft",
		points = [Vector4(16, 7.6, -43, 0), Vector4(0, 8.4, -137, 36), Vector4(53, 16.8, -221, 32), Vector4(121, 21, -221, 29), Vector4(126, 25.2, -74, 27),
			Vector4(195, 27.3, -74, 27), Vector4(200, 33.6, -221, 27), Vector4(273, 35.7, -221, 32), Vector4(305, 25.2, -63, 38), Vector4(242, 16.8, 63, 38),
			Vector4(263, 10.5, 158, 40), Vector4(126, 6.3, 179, 44), Vector4(42, 6.3, 116, 38)],
		road = 6.0, wall = 9.5,
		pads = [Vector2(0.081, 0), Vector2(0.204, -2.5), Vector2(0.331, 2.5), Vector2(0.951, 0)], rows = [0.111, 0.347, 0.524, 0.688, 0.924],
		tunnels = [[0.21, 0.251], [0.594, 0.634]],
	},
	{
		id = "bonbontal", name = "Bonbontal", info = "Drei große Schleifen über Achterbahnhügel",
		points = [Vector4(25, 4, 125, 0), Vector4(80, 4, 125, 36), Vector4(45, 6, 25, 26), Vector4(150, 9, 15, 38), Vector4(100, 13, -125, 48),
			Vector4(0, 9, -42, 30), Vector4(-75, 7, -135, 40), Vector4(-155, 5, -20, 46), Vector4(-42, 5, 25, 26), Vector4(-85, 4, 125, 36)],
		road = 7.0, wall = 11.0, style = 6, waves = [1.3, 11],
		colors = [Color(1, 0.72, 0.84), Color(1, 0.86, 0.92), Color(0.45, 0.85, 1), Color(0.95, 0.12, 0.25), Color(1, 1, 1),
			Color(0.72, 0.95, 0.8), Color(0.8, 0.98, 0.86)],
		ground = [Color(0.66, 0.92, 0.76), Color(1, 0.8, 0.88)], hills = 14.0, rim = 40.0,
		sky = [Color(0.6, 0.5, 1), Color(1, 0.85, 0.95), Color(0.9, 0.95, 0.9), Color(1, 1, 0.85)],
		light = [Color(1, 0.94, 0.92), 1.1, Color(0.9, 0.82, 1), 0.6, Vector3(-50, -30, 0)], fog = 0.0016,
		barrier = "candy", gate = "cane",
		pads = [Vector2(0.2, 0), Vector2(0.48, -3), Vector2(0.77, 3)], rows = [0.12, 0.3, 0.53, 0.7, 0.9],
		scatter = [["lollipop", 95, 2.5, 40, 0.9, 1.8], ["canestick", 55, 2, 30, 0.9, 1.6], ["gumdrop", 120, 1.2, 28, 0.7, 1.7],
			["cupcake", 26, 5, 35, 1.0, 2.0], ["icecream", 24, 5, 35, 1.0, 1.8], ["donut", 26, 3, 24, 0.9, 1.6]],
		marks = [["cake", 0, 72, 1.5, 0, 0], ["cake", 92, -50, 1.3, 40, 0], ["cake", -100, -60, 1.6, 80, 0], ["stand", 0, 147, 1.0, 180, 0]],
		clouds = 22, cloud_color = Color(1, 0.86, 0.94),
	},
	{
		id = "spielzeugkiste", name = "Spielzeugkiste", info = "Sanduhr aus Bauklötzen mit großer Brücke",
		points = [Vector4(25, 4.3, 32, 0), Vector4(109, 4.3, 139, 50), Vector4(60, 6.4, 228, 48), Vector4(-60, 12.8, 228, 48), Vector4(-109, 21.3, 139, 50),
			Vector4(109, 21.3, -139, 50), Vector4(60, 12.8, -228, 48), Vector4(-60, 6.4, -228, 48), Vector4(-109, 4.3, -139, 50)],
		road = 7.0, wall = 10.5,
		pads = [Vector2(0.2, 0), Vector2(0.369, -2.9), Vector2(0.481, 2.9), Vector2(0.946, 0)], rows = [0.138, 0.297, 0.524, 0.724, 0.924],
		bridges = [[0.44, 0.498]],
	},
	{
		id = "fruehstueck", name = "Frühstückstisch", info = "Um Teller und Tassen, vorbei am Marmeladenglas",
		points = [Vector4(-5, 4.1, -37, 0), Vector4(0, 5.1, -113, 45), Vector4(76, 7.7, -202, 50), Vector4(189, 12.8, -202, 50), Vector4(252, 17.9, -113, 43),
			Vector4(366, 20.5, -113, 50), Vector4(429, 15.3, -13, 53), Vector4(366, 10.2, 88, 48), Vector4(239, 7.7, 76, 43), Vector4(189, 5.1, 164, 45),
			Vector4(50, 2.6, 176, 53), Vector4(-13, 2.6, 88, 48)],
		road = 7.0, wall = 10.5,
		pads = [Vector2(0.167, 0), Vector2(0.587, -2.9), Vector2(0.753, 2.9), Vector2(0.95, 0)], rows = [0.111, 0.338, 0.524, 0.693, 0.933],
	},
	{
		id = "bibliothek", name = "Zauberbibliothek", info = "Lange Gänge zwischen riesigen Regalen",
		points = [Vector4(0, 3.7, -83, 0), Vector4(0, 4.6, -212, 30), Vector4(78, 6.9, -212, 30), Vector4(78, 13.8, -33, 30), Vector4(156, 16.1, -33, 30),
			Vector4(156, 23, -212, 30), Vector4(234, 25.3, -212, 30), Vector4(234, 18.4, -33, 30), Vector4(323, 16.1, -33, 33), Vector4(323, 6.9, 134, 40),
			Vector4(0, 2.3, 134, 40)],
		road = 6.0, wall = 9.0,
		pads = [Vector2(0.164, 0), Vector2(0.315, -2.5), Vector2(0.463, 2.5), Vector2(0.704, 0), Vector2(0.9, -2.5)], rows = [0.148, 0.297, 0.446, 0.603, 0.77, 0.937],
		tunnels = [[0.311, 0.345]],
	},
	{
		id = "sternenbahn", name = "Sternenbahn", info = "Schwebende Regenbogenstraße mit Schleife im All",
		points = [Vector4(0, 0, 60, 0), Vector4(0, 0, -80, 42), Vector4(165, 3, -80, 42), Vector4(165, 7, 15, 38), Vector4(75, 12, 15, 38),
			Vector4(75, 20, -80, 0), Vector4(75, 22, -185, 40), Vector4(-60, 18, -185, 42), Vector4(-60, 13, -75, 26), Vector4(-120, 9, -45, 26),
			Vector4(-120, 5, 30, 26), Vector4(-60, 3, 60, 26), Vector4(-60, 1, 135, 30), Vector4(0, 0, 135, 28)],
		road = 7.0, wall = 9.0, style = 7,
		colors = [Color(0.4, 0.3, 0.9), Color(0.6, 0.4, 1), Color(1, 1, 1), Color(1, 0.85, 0.3), Color(0.5, 0.9, 1),
			Color(0.2, 0.14, 0.42), Color(0.26, 0.18, 0.5)],
		sky = [Color(0.03, 0.01, 0.12), Color(0.12, 0.04, 0.3), Color(0.03, 0.01, 0.1), Color(1, 0.95, 0.7)], stars = 1.0,
		nebula = Color(0.35, 0.12, 0.5),
		light = [Color(1, 0.95, 0.9), 0.95, Color(0.68, 0.6, 1), 0.75, Vector3(-35, 70, 0)], fog = 0.0, space = true,
		barrier = "star", gate = "star",
		pads = [Vector2(0.08, 0), Vector2(0.3, 2.5), Vector2(0.46, -2.5), Vector2(0.75, 0)], rows = [0.11, 0.26, 0.42, 0.6, 0.84],
		scatter = [["asteroid", 90, 8, 90, 0.8, 3.0], ["spacecrystal", 60, 5, 60, 0.8, 1.8], ["starlet", 90, 4, 50, 0.7, 1.6]],
		marks = [["planet", 330, -260, 5.0, 20, 40], ["ringplanet", -260, -60, 4.0, 0, 50], ["planet2", 30, -20, 0.9, 0, -30], ["ringplanet", 120, 210, 2.0, 60, -10],
			["rocket", 115, -35, 1.6, 30, 8], ["rocket", -30, -120, 1.5, 200, 20], ["station", -20, -260, 2.0, 40, 45]],
		flakes = [Color(0.8, 0.85, 1), Vector3(0.05, 0.05, 0.05), 0.03, 140], clouds = 0,
	},
	{
		id = "mondbasis", name = "Mondbasis", info = "Krater, Kuppeln und weite Sprünge",
		points = [Vector4(0, 2.6, -34, 0), Vector4(0, 3, -167, 43), Vector4(-108, 7, -216, 45), Vector4(-216, 11, -177, 43), Vector4(-255, 13, -69, 41),
			Vector4(-177, 10, 0, 35), Vector4(-88, 7, -59, 33), Vector4(-59, 8, 29, 33), Vector4(-137, 11, 98, 37), Vector4(-265, 9, 88, 41),
			Vector4(-285, 5, 196, 43), Vector4(-147, 3, 236, 45), Vector4(0, 2, 187, 45)],
		road = 7.0, wall = 11.0, waves = [1.4, 9],
		pads = [Vector2(0.026, 0), Vector2(0.245, -2.9), Vector2(0.555, 2.9), Vector2(0.71, 0), Vector2(0.89, -2.9)], rows = [0.112, 0.27, 0.392, 0.581, 0.788, 0.937],
		tunnels = [[0.565, 0.594]],
	},
	{
		id = "saturnringe", name = "Saturnringe", info = "Zweimal rund um den Planeten, einmal darüber",
		points = [Vector4(-182, 20.4, 11, 0), Vector4(-182, 22.3, 73, 85), Vector4(-73, 26.7, 182, 85), Vector4(73, 26.7, 182, 73), Vector4(95, 17.8, -24, 67),
			Vector4(0, 11.1, -100, 67), Vector4(-95, 6.7, -24, 67), Vector4(-73, 4.5, 75, 61), Vector4(24, 2.2, 95, 73), Vector4(182, 2.2, 75, 73),
			Vector4(182, 6.7, -73, 85), Vector4(73, 8.9, -182, 85), Vector4(-73, 13.4, -182, 85), Vector4(-182, 17.8, -73, 85)],
		road = 7.5, wall = 10.0,
		pads = [Vector2(0.063, 0), Vector2(0.255, -3.1), Vector2(0.555, 3.1), Vector2(0.729, 0), Vector2(0.895, -3.1)], rows = [0.089, 0.24, 0.334, 0.517, 0.665, 0.816, 0.923],
		bridges = [[0.223, 0.265]],
		drops = [[0.892, 0.936, 1], [0.06, 0.104, 1], [0.322, 0.346, 0], [0.446, 0.469, 0], [0.642, 0.675, 1]],
	},
	{
		id = "galaxie", name = "Galaxienwirbel", info = "Fünf Sternenarme und bodenlose Lücken",
		points = [Vector4(209, 7.7, 18, 0), Vector4(309, 6, -76, 51), Vector4(129, 9, -93, 48), Vector4(24, 18, -317, 51), Vector4(-49, 24, -151, 48),
			Vector4(-294, 33, -120, 51), Vector4(-159, 36, 0, 48), Vector4(-205, 30, 243, 51), Vector4(-49, 21, 151, 48), Vector4(167, 15, 270, 51),
			Vector4(129, 9, 93, 48)],
		road = 7.5, wall = 10.0,
		pads = [Vector2(0.174, 0), Vector2(0.394, -3.1), Vector2(0.574, 3.1), Vector2(0.771, 0), Vector2(0.888, -3.1)], rows = [0.093, 0.222, 0.374, 0.513, 0.62, 0.803, 0.964],
		drops = [[0.075, 0.116, 0], [0.281, 0.314, 0], [0.478, 0.511, 0], [0.675, 0.709, 0]],
	},
]

## Pokale für den Grand Prix: vier Strecken in der Reihenfolge oben, der letzte Pokal lost sie aus.
const CUPS: Array[Dictionary] = [
	{name = "Sonnen-Pokal", info = "Wiesen und Wälder"},
	{name = "Wellen-Pokal", info = "Strand, Riff und Klippen"},
	{name = "Wüsten-Pokal", info = "Sand, Gräber und Gold"},
	{name = "Frost-Pokal", info = "Eis, Schnee und Polarlicht"},
	{name = "Feuer-Pokal", info = "Lava, Drachen und Glut"},
	{name = "Gipfel-Pokal", info = "Hoch hinaus und tief hinab"},
	{name = "Stadt-Pokal", info = "Neon, Hafen und Rummel"},
	{name = "Abenteuer-Pokal", info = "Dschungel, Dinos und Geister"},
	{name = "Traum-Pokal", info = "Riesiges Spielzeug und Süßes"},
	{name = "Sternen-Pokal", info = "Weltraum ohne Geländer"},
	{name = "Zufalls-Pokal", info = "Vier Strecken quer durch alle Welten"},
]
const CUP_SIZE := 4


static func title(index: int) -> String:
	return ALL[index].name if index >= 0 and index < ALL.size() else "Zufall"


## Verlauf und Aussehen zusammen.
static func spec(index: int, mirrored := false) -> Dictionary:
	var entry := ALL[index]
	var whole := entry.merged(TrackLooks.look(entry.id), true).merged(TrackExtras.of(entry.id), true).merged(_shape(entry.id), true)
	whole = _grown(whole, whole.get("grow", 1.0))
	return _mirrored(whole) if mirrored else whole


## Ecken für den Plan im Menü
static func corners(index: int, mirrored := false) -> Array:
	return ALL[index].points.map(_flip_corner) if mirrored else ALL[index].points


static func _flip_corner(c: Vector4) -> Vector4:
	return Vector4(-c.x, c.y, c.z, c.w)


## Vertauscht links und rechts. Modelle und Schriften bleiben, wie sie sind, nur ihre Plätze wechseln die Seite.
static func _mirrored(spec_: Dictionary) -> Dictionary:
	spec_.points = spec_.points.map(_flip_corner)
	spec_.pads = spec_.pads.map(func(pad: Vector2) -> Vector2: return Vector2(pad.x, -pad.y))
	# In diesen Listen steht die Seite an dritter Stelle.
	for key: String in ["drops", "cuts"]:
		spec_[key] = spec_.get(key, []).map(func(entry: Array) -> Array:
			var moved := entry.duplicate()
			moved[2] = -moved[2]
			return moved)
	spec_.marks = spec_.get("marks", []).map(func(mark: Array) -> Array:
		var moved := mark.duplicate()
		moved[1] = -moved[1]
		moved[4] = -moved[4]
		return moved)
	for key: String in ["bridges", "tunnels"]:
		spec_[key] = spec_.get(key, []).map(func(zone: Array) -> Array:
			return [Rect2(Vector2(-zone[0].end.x, zone[0].position.y), zone[0].size), zone[1]] if zone[0] is Rect2 else zone)
	# Loopings, Wendeln und Trichter gehen ohne Angabe nach rechts, Steilkurven richten sich nach der Straße.
	spec_.stunts = spec_.get("stunts", []).map(func(stunt: Array) -> Array:
		if stunt[0] == Stunt.BANK:
			return stunt
		var extras: Dictionary = stunt[2] if stunt.size() > 2 else {}
		return [stunt[0], stunt[1], extras.merged({side = -extras.get("side", 1.0)}, true)])
	spec_.light = spec_.light.duplicate()
	spec_.light[4] *= Vector3(1, -1, 1)
	return spec_


## Tunnel aus TrackShapes kommen zu denen der Strecke dazu.
static func _shape(id: String) -> Dictionary:
	var shape := TrackShapes.of(id).duplicate(true)
	if shape.has("hills"):
		shape.hills_at = shape.hills
		shape.erase("hills")
	return shape


## Macht den Grundriss größer, damit Passagen Platz haben. Breite und Höhe der Straße bleiben.
static func _grown(spec_: Dictionary, by: float) -> Dictionary:
	if is_equal_approx(by, 1.0):
		return spec_
	spec_.points = spec_.points.map(func(c: Vector4) -> Vector4: return Vector4(c.x * by, c.y, c.z * by, c.w * by))
	spec_.marks = spec_.get("marks", []).map(func(mark: Array) -> Array:
		var moved := mark.duplicate()
		moved[1] *= by
		moved[2] *= by
		return moved)
	for key: String in ["bridges", "tunnels"]:
		spec_[key] = spec_.get(key, []).map(func(zone: Array) -> Array:
			return [Rect2(zone[0].position * by, zone[0].size * by), zone[1]] if zone[0] is Rect2 else zone)
	return spec_


static func find(id: String) -> int:
	for i in ALL.size():
		if ALL[i].id == id:
			return i
	return 0


static func is_random_cup(index: int) -> bool:
	return index * CUP_SIZE >= ALL.size()


static func cup_tracks(index: int) -> Array[int]:
	var tracks: Array[int] = []
	if is_random_cup(index):
		tracks.assign(range(ALL.size()))
		tracks.shuffle()
		tracks.resize(CUP_SIZE)
	else:
		tracks.assign(range(index * CUP_SIZE, (index + 1) * CUP_SIZE))
	return tracks


## Pokal, zu dem eine Strecke gehört.
static func cup_of(track: int) -> int:
	return track / CUP_SIZE
