class_name RideWorld
extends Node3D
## Alles, was zu den Passagen gehört: Portale, Ringe, Rampen, Wasserbecken, Schluchten, Bögen und Deko.
## Unter Wasser ändert sich dazu das Licht. Aussehen je Thema in WATERS, ARCHES und WORLDS.

## Wasser: [tief, hell, Schaum, Muster in liquid.gdshader, Farbe unter Wasser]
const WATERS: Dictionary[String, Array] = {
	blau = [Color("#0a63b8"), Color("#2fc6ea"), Color("#ffffff"), 0, Color("#1f8fce")],
	tuerkis = [Color("#0a8a9e"), Color("#4fe3d2"), Color("#ffffff"), 0, Color("#23a9b8")],
	teich = [Color("#16757a"), Color("#5fd0a0"), Color("#f4ffee"), 0, Color("#2a9a8c")],
	eis = [Color("#2b73c4"), Color("#a5e6ff"), Color("#ffffff"), 0, Color("#4fa3e0")],
	lava = [Color("#c42a06"), Color("#ff7a12"), Color("#ffe45c"), 1, Color("#c43a10")],
	wolken = [Color("#a9c8ee"), Color("#e3f0ff"), Color("#ffffff"), 2, Color("#c5dcf5")],
	sterne = [Color("#3b1c8c"), Color("#a357ff"), Color("#ffe88a"), 2, Color("#3a1f80")],
	geister = [Color("#1c5a3a"), Color("#6fe07a"), Color("#dcffc4"), 0, Color("#2a7a4e")],
	pilze = [Color("#1c4a8c"), Color("#4fd6ff"), Color("#d6b0ff"), 0, Color("#2c63b0")],
	neon = [Color("#2a1470"), Color("#e23cc8"), Color("#7ff6ff"), 0, Color("#4a22a8")],
	bonbon = [Color("#e0508f"), Color("#ffa3cf"), Color("#ffffff"), 0, Color("#e874ac")],
	saft = [Color("#ea7a08"), Color("#ffc13a"), Color("#fff6c8"), 0, Color("#f29a24")],
	milch = [Color("#e2d9cc"), Color("#fffaf0"), Color("#ffffff"), 0, Color("#e8dfd2")],
	tinte = [Color("#1a1c6e"), Color("#5a56d8"), Color("#ffd98a"), 0, Color("#2c2e94")],
	mond = [Color("#1d5f7a"), Color("#6ff2e0"), Color("#f0fffb"), 0, Color("#2a8296")],
}

## Bögen über der Passage: [Farben, leuchtet, Form]
const ARCHES: Dictionary[String, Array] = {
	stein = [["#a89a8c", "#8f8379", "#bcae9c", "#79c457"], false, "fels"], sand = [["#e0a468", "#cf8a4f", "#f0bd80", "#d99658"], false, "fels"],
	eis = [["#bfe8ff", "#8fd0f8", "#e8f8ff", "#a8dcff"], false, "kristall"], lava = [["#3b3240", "#2c2632", "#ff7a22", "#4a3f50"], false, "fels"],
	kristall = [["#b06bff", "#5fc4ff", "#ff7ad9", "#6ff0c8"], true, "kristall"], wolke = [["#ffffff", "#eaf3ff", "#fff2e2", "#dfeaff"], false, "wolke"],
	koralle = [["#ff7f6e", "#ff9ec4", "#ffb35c", "#c47aff"], false, "koralle"], tempel = [["#d9cfae", "#c4b88f", "#e8dfc0", "#7fb05a"], false, "tempel"],
	neon = [["#2c2750", "#ff3cb4", "#2c2750", "#3cf0ff"], true, "neon"], bonbon = [["#ff6fae", "#ffffff", "#ffd35c", "#7fdcff"], false, "bonbon"],
	block = [["#ff5a5a", "#ffd23c", "#4aa8ff", "#5fd86a"], false, "block"], stern = [["#ffd95c", "#b38aff", "#7fe4ff", "#ff9ae0"], true, "stern"],
	gold = [["#ffc83a", "#e6a21c", "#fff0b0", "#d98f1a"], false, "gold"], holz = [["#a9703f", "#8d5a30", "#c08850", "#7a4d2b"], false, "holz"],
	spuk = [["#4c4468", "#5d5480", "#7fe07a", "#3b3452"], false, "fels"], mond = [["#c9ccd8", "#a9adbd", "#e2e4ec", "#6ff2e0"], false, "fels"],
	pilz = [["#e8504a", "#ffffff", "#8a5cff", "#4fd6ff"], false, "pilz"], party = [["#ff4f8f", "#ffd23c", "#3cc8ff", "#7fe05a"], false, "ball"],
}

## Deko je Thema, jeweils [Modell, Anzahl, Größe von, bis].
## sky = schwebt neben dem Flug, low = in der Schlucht, bank = am Ufer, swim = auf dem Wasser neben der Bahn,
## bed = am Grund, fauna = schwimmt oder fliegt mit [Modell, Anzahl, Größe]
const WORLDS: Dictionary[String, Dictionary] = {
	wiese = {water = "blau", arch = "stein", sky = [["himmelsinsel1", 3, 0.8, 1.4], ["himmelsinsel3", 3, 0.8, 1.4], ["balloon", 5, 0.9, 1.3], ["cloud", 9, 0.7, 1.3]], low = [["oak", 14, 0.9, 1.4], ["bush", 18, 0.9, 1.5]]},
	teich = {water = "teich", arch = "stein", bank = [["schilf", 46, 1.0, 1.8], ["moosstein", 10, 0.7, 1.2], ["frosch", 8, 1.0, 1.6]], swim = [["seerosen", 26, 0.45, 0.95], ["gummiente", 5, 0.8, 1.3]], fauna = [["delfin", 3, 1.0]]},
	koi = {water = "tuerkis", arch = "holz", bank = [["azalee", 20, 0.9, 1.4], ["bambus", 14, 0.9, 1.3], ["steinlaterne", 14, 1.2, 1.6]], swim = [["seerosen", 30, 0.45, 0.95]],
		bed = [["seetang", 34, 0.8, 1.5], ["moosstein", 14, 0.7, 1.2], ["steinlaterne", 10, 1.4, 1.8]], fauna = [["fische_gelb", 3, 1.1], ["fische_rosa", 2, 1.0], ["schildkroete", 2, 1.0]]},
	himmel = {water = "tuerkis", arch = "stein", sky = [["himmelsinsel1", 4, 0.9, 1.6], ["himmelsinsel2", 4, 0.8, 1.4], ["himmelsinsel3", 2, 0.9, 1.3], ["cloud", 12, 0.7, 1.5], ["cloud2", 8, 0.7, 1.3], ["gleitschirm", 2, 0.8, 1.0]], low = [["moosstein", 16, 1.0, 2.2]]},
	wald = {water = "blau", arch = "holz", sky = [["himmelsinsel2", 6, 0.8, 1.5], ["balloon", 4, 0.8, 1.2], ["cloud", 8, 0.6, 1.2]], low = [["ahorn_rot", 16, 0.9, 1.5], ["ahorn_gelb", 14, 0.9, 1.5]]},
	see = {water = "blau", arch = "tempel", bank = [["schilf", 40, 1.0, 1.7]], bed = [["seetang", 40, 0.9, 1.8], ["riesenmuschel", 6, 0.7, 1.1], ["truhe_gross", 3, 0.6, 0.8], ["moosstein", 12, 0.7, 1.3]],
		fauna = [["fische_gelb", 3, 1.1], ["fische_blau", 3, 1.1], ["schildkroete", 2, 1.1], ["rochen", 2, 1.0]]},
	meer = {water = "tuerkis", arch = "stein", swim = [["boat", 8, 0.9, 1.4], ["felsnadel_wasser", 7, 0.5, 1.0], ["boje_gross", 6, 1.0, 1.5]], fauna = [["delfin", 6, 1.2]]},
	riff = {water = "tuerkis", arch = "koralle", bed = [["krake_gross", 2, 0.5, 0.7], ["koralle_rot", 26, 0.9, 1.8], ["koralle_lila", 26, 0.9, 1.8], ["roehrenschwamm", 16, 0.9, 1.6], ["faecherkoralle", 22, 1.0, 1.9], ["seetang", 34, 0.9, 1.9], ["riesenmuschel", 6, 0.8, 1.2]],
		fauna = [["clownfische", 5, 1.0], ["seepferdchen", 4, 1.1], ["fische_gelb", 4, 1.2], ["fische_blau", 3, 1.2], ["fische_rosa", 3, 1.2], ["qualle", 5, 0.9], ["schildkroete", 3, 1.2], ["wal", 1, 1.3], ["rochen", 2, 1.2]]},
	wrack = {water = "blau", arch = "stein", bed = [["uboot_wrack", 2, 0.6, 0.8], ["seetang", 40, 1.0, 2.0], ["truhe_gross", 5, 0.6, 0.9], ["koralle_lila", 18, 0.8, 1.5], ["wrack", 2, 1.1, 1.4], ["riesenmuschel", 6, 0.8, 1.2]],
		fauna = [["hai", 4, 1.1], ["fische_blau", 4, 1.2], ["qualle", 4, 0.9], ["rochen", 3, 1.2]]},
	atlantis = {water = "tuerkis", arch = "tempel", bed = [["saeulen_versunken", 6, 0.6, 0.9], ["atlantis", 2, 1.0, 1.3], ["koralle_rot", 18, 0.8, 1.5], ["seetang", 30, 0.9, 1.7], ["truhe_gross", 3, 0.6, 0.8]],
		fauna = [["seepferdchen", 3, 1.2], ["fische_gelb", 4, 1.2], ["schildkroete", 3, 1.2], ["rochen", 3, 1.2], ["delfin", 3, 1.2]]},
	inseln = {water = "tuerkis", arch = "stein", sky = [["himmelsinsel2", 3, 0.8, 1.4], ["himmelsinsel3", 3, 0.8, 1.4], ["cloud", 12, 0.7, 1.4], ["gleitschirm", 2, 0.8, 1.0], ["balloon", 3, 0.9, 1.2]], low = [["palm", 14, 0.9, 1.4]]},
	wueste = {water = "tuerkis", arch = "sand", sky = [["teppichflieger", 8, 1.2, 1.8], ["felsinsel", 6, 0.8, 1.5], ["balloon", 3, 0.9, 1.2]], low = [["kaktus", 26, 1.0, 2.0], ["rotfels", 12, 1.0, 2.0]]},
	oase = {water = "tuerkis", arch = "sand", bank = [["palm", 14, 0.8, 1.2], ["farn", 22, 0.9, 1.5], ["kruege", 8, 0.9, 1.3]], swim = [["seerosen", 18, 0.45, 0.95]], fauna = [["delfin", 3, 1.0]]},
	schlucht = {water = "blau", arch = "sand", bank = [["moosstein", 16, 0.8, 1.6], ["kaktus", 12, 0.8, 1.4], ["schilf", 26, 1.0, 1.5]], swim = [["felsnadel_wasser", 4, 0.3, 0.5]], fauna = [["delfin", 3, 1.0]]},
	hoehle = {water = "teich", arch = "kristall", sky = [["felsinsel", 7, 0.8, 1.6], ["kristall_blau", 14, 1.0, 2.0]], low = [["kristall_lila", 18, 1.2, 2.6], ["goldfels", 14, 1.0, 1.8]], bank = [["goldfels", 12, 0.7, 1.2]],
		bed = [["kristall_blau", 20, 0.7, 1.4], ["kristall_gruen", 16, 0.7, 1.4], ["goldfels", 14, 0.7, 1.2], ["truhe_gross", 4, 0.6, 0.8], ["lore", 6, 1.0, 1.4]], fauna = [["qualle", 6, 1.0], ["fische_blau", 3, 1.1]]},
	eis = {water = "eis", arch = "eis", sky = [["eisinsel", 8, 0.8, 1.6], ["cloud", 10, 0.7, 1.3]], low = [["eiszacken", 26, 1.2, 2.6], ["schneetanne", 14, 0.9, 1.4]], bank = [["eiszacken", 20, 0.6, 1.2], ["pinguine", 7, 0.9, 1.2], ["schneefels", 10, 0.6, 1.0]],
		swim = [["eisscholle", 10, 0.5, 0.9]], bed = [["eiszacken", 26, 0.7, 1.5], ["eisblock", 12, 0.6, 1.1], ["seetang", 16, 0.8, 1.4]], fauna = [["wal", 1, 1.2], ["pinguine_schwimmen", 5, 1.2], ["fische_blau", 4, 1.2], ["qualle", 3, 1.0]]},
	winter = {water = "eis", arch = "bonbon", sky = [["eisinsel", 6, 0.8, 1.4], ["balloon", 4, 0.8, 1.2], ["cloud", 10, 0.7, 1.3]], low = [["schneetanne", 24, 0.9, 1.6], ["zuckerstange", 16, 1.2, 2.2]]},
	lava = {water = "lava", arch = "lava", sky = [["lavainsel", 8, 0.8, 1.6]], low = [["basaltsaeulen", 24, 1.0, 2.2], ["glutfels", 12, 1.0, 1.8]], bank = [["basaltsaeulen", 18, 0.6, 1.2], ["glutfels", 12, 0.6, 1.1], ["salamander", 6, 1.2, 1.8]], swim = [["felsnadel_lava", 6, 0.5, 0.9]]},
	drachen = {water = "lava", arch = "spuk", sky = [["lavainsel", 8, 0.8, 1.6], ["cloud", 6, 0.6, 1.1]], low = [["dornbusch", 20, 1.0, 1.8], ["drachenknochen", 14, 1.0, 2.0], ["goldhaufen", 10, 1.0, 1.8]]},
	wolken = {water = "wolken", arch = "wolke", bank = [["cloud", 16, 0.25, 0.5], ["wolkenbaum", 12, 0.6, 1.0]], swim = [["cloud", 8, 0.2, 0.35]]},
	kristall = {water = "pilze", arch = "kristall", sky = [["kristall_lila", 18, 1.2, 2.6], ["kristall_blau", 18, 1.2, 2.6], ["felsinsel", 5, 0.8, 1.4]], low = [["kristall_pink", 20, 1.4, 3.0], ["tropfstein", 14, 1.2, 2.2]],
		bank = [["kristall_gruen", 18, 0.6, 1.3], ["leuchtpilz_blau", 12, 0.8, 1.4]], bed = [["kristall_lila", 18, 0.7, 1.5], ["kristall_pink", 18, 0.7, 1.5], ["leuchtpilz_blau", 12, 0.9, 1.4]], fauna = [["qualle", 8, 1.1], ["fische_rosa", 3, 1.1]]},
	dschungel = {water = "teich", arch = "tempel", sky = [["himmelsinsel1", 6, 0.8, 1.5], ["papagei", 8, 1.4, 2.0], ["cloud", 6, 0.6, 1.1]], low = [["bananenstaude", 22, 1.0, 1.8], ["riesenblume", 20, 1.0, 1.8]], bank = [["farn", 26, 1.0, 1.7], ["riesenblume", 14, 0.8, 1.2], ["tiki", 8, 1.0, 1.4]],
		swim = [["seerosen", 24, 0.45, 0.95]], fauna = [["delfin", 3, 1.0]]},
	neon = {water = "neon", arch = "neon", sky = [["flugautos", 3, 0.8, 1.0], ["hologramm", 7, 0.9, 1.4]], low = [["neonhaus3", 8, 0.8, 1.1], ["neonpalme", 14, 0.9, 1.3]], bank = [["neonpalme", 14, 0.7, 1.0], ["neonlaterne", 14, 0.8, 1.0]], swim = [["hologramm", 5, 0.5, 0.7]]},
	hafen = {water = "blau", arch = "block", sky = [["containerflug", 9, 0.8, 1.2], ["balloon", 4, 0.9, 1.2], ["cloud", 8, 0.7, 1.2]], low = [["containerstapel", 12, 0.9, 1.3]]},
	stadt = {water = "neon", arch = "neon", sky = [["luftballons", 2, 0.8, 1.0], ["containerflug", 5, 0.7, 1.0], ["cloud", 8, 0.6, 1.1], ["balloon", 4, 0.9, 1.2]]},
	pool = {water = "tuerkis", arch = "party", bank = [["sonnenliege", 14, 0.9, 1.2], ["parasol", 12, 0.8, 1.1]], swim = [["gummiente", 14, 0.9, 1.8]], fauna = [["delfin", 4, 1.0]]},
	aquarium = {water = "blau", arch = "koralle", bank = [["farn", 16, 0.9, 1.4]], bed = [["koralle_rot", 18, 0.8, 1.5], ["seetang", 26, 0.9, 1.6], ["riesenmuschel", 5, 0.8, 1.1], ["truhe_gross", 3, 0.6, 0.8], ["murmeln", 14, 1.0, 1.8]],
		fauna = [["clownfische", 3, 0.9], ["seepferdchen", 3, 1.0], ["fische_gelb", 4, 1.2], ["fische_rosa", 4, 1.2], ["hai", 2, 1.0], ["schildkroete", 2, 1.1], ["rochen", 2, 1.1]]},
	party = {water = "neon", arch = "party", sky = [["luftballons", 4, 0.7, 1.0], ["balloon", 6, 0.8, 1.2], ["zuckerwatte", 10, 1.4, 2.4], ["cloud", 6, 0.6, 1.1]], low = [["zuckerwatte", 16, 1.2, 2.4], ["losbude", 8, 0.9, 1.2]]},
	pilze = {water = "pilze", arch = "pilz", sky = [["himmelsinsel1", 5, 0.8, 1.4], ["riesenpilz_lila", 7, 0.5, 0.9]], low = [["riesenpilz_rot", 12, 0.7, 1.3], ["riesenpilz_blau", 12, 0.7, 1.3], ["gluehfarn", 20, 1.0, 2.0]], bank = [["schirmling", 18, 0.8, 1.3], ["gluehfarn", 20, 0.9, 1.5]],
		swim = [["seerosen", 18, 0.45, 0.95]], bed = [["leuchtpilz_blau", 18, 0.9, 1.7], ["seetang", 26, 0.9, 1.7], ["schirmling", 16, 0.9, 1.4]], fauna = [["qualle", 7, 1.0], ["fische_rosa", 4, 1.1]]},
	dino = {water = "teich", arch = "stein", sky = [["flugsaurier", 3, 0.7, 0.9], ["himmelsinsel1", 5, 0.9, 1.6], ["cloud", 6, 0.6, 1.1]], low = [["urfarn", 18, 0.9, 1.6], ["araukarie", 8, 0.9, 1.3], ["langhals", 3, 1.0, 1.3]]},
	urmeer = {water = "teich", arch = "stein", bank = [["urfarn", 14, 0.6, 1.0]], bed = [["saurierrippe", 10, 0.8, 1.3], ["seetang", 34, 1.0, 2.0], ["dino_ei", 8, 0.7, 1.1], ["koralle_rot", 14, 0.8, 1.5]], fauna = [["hai", 4, 1.3], ["rochen", 3, 1.4], ["schildkroete", 3, 1.4], ["qualle", 4, 1.1]]},
	geister = {water = "geister", arch = "spuk", sky = [["gespenst", 12, 1.2, 2.2], ["felsinsel", 6, 0.8, 1.4], ["fledermaeuse", 3, 0.8, 1.0]], low = [["spukbaum", 18, 1.0, 1.7], ["grabstein", 20, 1.0, 1.8]], bank = [["grabstein", 12, 0.8, 1.2], ["geisterkuerbis", 12, 1.0, 1.6]],
		bed = [["grabstein", 18, 0.9, 1.4], ["seetang", 28, 0.9, 1.7], ["truhe_gross", 3, 0.6, 0.8], ["geisterkuerbis", 12, 0.9, 1.4]], fauna = [["gespenst", 7, 1.2], ["qualle", 5, 1.0], ["rochen", 2, 1.2]]},
	bonbon = {water = "bonbon", arch = "bonbon", sky = [["cloud", 10, 0.7, 1.3], ["zuckerwatte", 10, 1.4, 2.6], ["donutflug", 8, 1.0, 2.0]], low = [["lolli_rot", 18, 1.0, 2.0], ["zuckerbaum", 14, 1.0, 1.8]], bank = [["gummibaer", 16, 0.8, 1.3], ["lolli_blau", 14, 0.7, 1.1], ["marshmallow", 12, 0.7, 1.1]],
		swim = [["marshmallow", 12, 0.7, 1.2]], bed = [["bonbons", 20, 0.9, 1.6], ["lolli_blau", 14, 0.8, 1.2], ["gummibaer", 18, 0.9, 1.6]], fauna = [["fische_rosa", 5, 1.2], ["gummibaer", 6, 1.2], ["qualle", 4, 1.0]]},
	spielzeug = {water = "blau", arch = "block", sky = [["papierflieger", 3, 0.8, 1.0], ["klotzinsel", 9, 0.8, 1.6], ["cloud", 8, 0.6, 1.1], ["balloon", 4, 0.8, 1.2]], low = [["klotzturm", 20, 1.4, 2.8], ["teddy", 12, 1.6, 3.0]]},
	saft = {water = "saft", arch = "bonbon", bank = [["erdbeeren", 12, 0.8, 1.3], ["zuckerwuerfel", 12, 0.8, 1.2]], bed = [["zuckerwuerfel", 18, 0.8, 1.4], ["erdbeeren", 14, 0.8, 1.4], ["blaubeeren", 16, 0.9, 1.6]], fauna = [["fische_gelb", 5, 1.2], ["erdbeeren", 5, 0.9], ["qualle", 3, 1.0]]},
	tisch = {water = "milch", arch = "gold", sky = [["donutflug", 8, 1.2, 2.2], ["zuckerwuerfel", 14, 1.0, 1.8], ["cloud", 6, 0.6, 1.1], ["croissant", 8, 1.6, 2.6]], low = [["zuckerwuerfel", 16, 1.2, 2.4], ["erdbeeren", 14, 1.2, 2.2]]},
	milch = {water = "milch", arch = "gold", bank = [["erdbeeren", 14, 0.8, 1.3], ["croissant", 8, 1.0, 1.6], ["zuckerwuerfel", 14, 0.8, 1.2]], swim = [["donutflug", 9, 0.9, 1.4], ["erdbeeren", 8, 0.8, 1.2]], fauna = [["delfin", 3, 1.0]]},
	buecher = {water = "tinte", arch = "holz", sky = [["fliegende_buecher", 5, 0.8, 1.1], ["buchinsel", 9, 0.8, 1.5], ["papierflieger", 3, 0.7, 0.9]], low = [["buchstapel", 24, 1.4, 3.0], ["kerze", 12, 1.4, 2.4]]},
	tinte = {water = "tinte", arch = "gold", bank = [["kerze", 14, 0.9, 1.3], ["buchstapel", 16, 0.8, 1.3], ["tintenfass", 8, 0.7, 1.0]], swim = [["papierboot", 14, 0.8, 1.4]], fauna = [["delfin", 3, 1.0]]},
	sterne = {water = "sterne", arch = "stern", sky = [["miniplanet", 16, 1.2, 3.0], ["lachstern", 22, 1.2, 2.4], ["sternschnuppe", 12, 1.4, 2.4], ["sterneninsel", 8, 1.0, 1.8]], bank = [["lachstern", 14, 0.9, 1.5]], fauna = [["sternenwal", 1, 1.1], ["nebelqualle", 5, 1.2]]},
	mond = {water = "mond", arch = "mond", sky = [["mondinsel", 8, 0.8, 1.6], ["ufos", 2, 0.7, 0.9], ["satelliten", 2, 0.8, 1.0]], low = [["mondfels", 20, 1.2, 2.6], ["mondkristall", 24, 1.4, 2.8]], bank = [["mondkristall", 22, 0.7, 1.4], ["alien", 8, 1.0, 1.4]], swim = [["mondkristall", 8, 0.7, 1.1]]},
}

## Diese Modelle schwimmen mit der Nase nach vorn an der Strecke entlang, der Rest treibt nur.
const SWIMMERS: Array[String] = ["delfin", "hai", "rochen", "wal", "sternenwal", "schildkroete", "fische_gelb", "fische_blau", "fische_rosa", "pinguine_schwimmen"]
## Diese Modelle können auch an den Wänden eines Tauchbeckens wachsen.
const CLINGERS: Array[String] = ["koralle_rot", "koralle_lila", "faecherkoralle", "roehrenschwamm", "seetang", "kristall_blau", "kristall_gruen", "kristall_lila", "kristall_pink",
	"eiszacken", "leuchtpilz_blau", "schirmling", "bonbons", "gummibaer", "lolli_blau", "erdbeeren", "blaubeeren", "moosstein"]
const FOG_UNDER := 0.03
const FAR_UNDER := 140.0

var track: Track
var scenery: Scenery
var kart: Kart
## Dinge, die man unter Wasser nicht sehen soll (Schneeflocken und Ähnliches)
var dry: Array[Node3D] = []
## Wasser der ganzen Strecke. In einem eigenen Tauchbecken würde es den Grund verdecken.
var sea_plane: MeshInstance3D
var _rng := RandomNumberGenerator.new()
var _hoops: Dictionary[Ride, MultiMesh] = {}
var _pulses: Array[Array] = []
## [Node, Passage, Art, Tempo, Versatz, seitlich, Höhe, Größe]
var _movers: Array[Array] = []
var _clock := 0.0
var _under := 0.0
var _env: Environment
var _dry_look: Array = []
var _plankton: MultiMeshInstance3D
var _muffle: AudioEffectLowPassFilter


# --- Form der Becken, auch das Gelände richtet sich danach (Scenery) ---

static func edge(ride: Ride, s: float) -> float:
	return minf(s, ride.length() - s)


## Halbe Breite des Wassers: breiter als die Fahrspur, damit neben ihr Platz für Deko ist.
static func wide_at(track_: Track, ride: Ride, s: float) -> float:
	return track_.wall_at(ride.from + s) + 1.2 + 5.0 * smoothstep(6.0, 40.0, edge(ride, s))


static func bed_at(track_: Track, ride: Ride, s: float) -> float:
	if ride.mode == Ride.JET:
		return ride.level - 3.0
	var calm := Vector2(6.0, 42.0) if ride.open else Vector2(4.0, 34.0)
	return track_.height_at(ride.from + s) - 0.45 - 4.9 * smoothstep(calm.x, calm.y, edge(ride, s))


static func bank_at(track_: Track, ride: Ride, s: float) -> float:
	return maxf(ride.level + 1.4, track_.height_at(ride.from + s) - 0.3)


static func water_of(track_: Track, ride: Ride) -> Array:
	var look: Array = WATERS[WORLDS.get(ride.world, WORLDS.see).water]
	if ride.sea:
		var own: Array = track_.spec.liquid
		return [own[0], own[1], own[2], track_.spec.get("liquid_style", 0), look[4]]
	return look


# --- Aufbau ---

func build(p_track: Track, p_scenery: Scenery) -> void:
	track = p_track
	scenery = p_scenery
	_rng.seed = 11
	for ride in track.rides:
		var world: Dictionary = WORLDS.get(ride.world, WORLDS.see)
		_portal(ride, ride.from, ["", "tor_flug", "tor_boot", "tor_jet"][ride.mode], Ride.COLORS[ride.mode])
		_portal(ride, ride.to, "tor_rad", Ride.COLORS[Ride.CAR])
		match ride.mode:
			Ride.PLANE:
				_build_flight(ride, world)
			Ride.SUB:
				_build_dive(ride, world)
			Ride.JET:
				_build_jet(ride, world)
		_arches(ride, world.arch)
		for wish: Array in world.get("fauna", []):
			if ride.mode != Ride.PLANE:
				_fauna(ride, wish)
	RideModels.forget()


func _portal(ride: Ride, at: float, kind: String, color: Color) -> void:
	var frame := track.frame_at(at)
	var gate := Toon.instance(Props.mesh(kind), self, frame)
	gate.visibility_range_end = 32.0
	gate = Toon.instance(Props.mesh(kind, 0.4), self, frame)
	gate.visibility_range_begin = 32.0
	gate.visibility_range_end = 330.0
	var film := MeshInstance3D.new()
	var disc := QuadMesh.new()
	disc.size = Vector2(9.9, 6.4)
	film.mesh = disc
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/portal.gdshader")
	paint.set_shader_parameter("tint", color)
	paint.render_priority = 5
	film.material_override = paint
	film.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	film.visibility_range_end = 220.0
	film.transform = frame * Toon.at(0, 3.1, 0)
	add_child(film)


func _build_flight(ride: Ride, world: Dictionary) -> void:
	_place_hoops(ride, "ring_flug")
	var space: bool = track.spec.get("space", false)
	for wish: Array in world.get("sky", []):
		_float_around(ride, wish)
	if space:
		return
	for wish: Array in world.get("low", []):
		_in_gorge(ride, wish)
	# Ein Fluss auf dem Grund der Schlucht, außer das Meer steht schon darüber.
	var lowest := INF
	for s in range(0, int(ride.length()), 12):
		lowest = minf(lowest, track.height_at(ride.from + s) - ride.depth)
	if lowest < track.spec.get("liquid_level", -1000.0) + 1.0:
		return
	var row := func(s: float) -> Array:
		var y := track.height_at(ride.from + s) - ride.depth + 0.9
		var half := (6.5 + sin(s * 0.09) * 1.8) * smoothstep(0.0, 30.0, edge(ride, s)) + 0.05
		var middle := sin(s * 0.05) * 3.0
		return [Vector3(middle - half, y, 0.0), Vector3(middle, y, half), Vector3(middle + half, y, 0.0)]
	_strip(ride, 0.0, ride.length(), 5.0, row, _water_paint(ride, true))


func _build_dive(ride: Ride, world: Dictionary) -> void:
	_place_hoops(ride, "ring_boot")
	var water := water_of(track, ride)
	_bed(ride, water)
	if not ride.open and not ride.sea:
		_banks(ride)
		_surface(ride)
		for wish: Array in world.get("bank", []):
			_on_bank(ride, wish)
		_on_walls(ride, world)
	for wish: Array in world.get("bed", []):
		_on_bed(ride, wish)
	if not ride.open:
		_light_shafts(ride)


func _build_jet(ride: Ride, world: Dictionary) -> void:
	var space: bool = track.spec.get("space", false)
	if space:
		_star_river(ride)
	elif not ride.sea:
		_banks(ride)
		_surface(ride)
	if not ride.sea:
		for wish: Array in world.get("bank", []):
			if space:
				_float_around(ride, wish)
			else:
				_on_bank(ride, wish)
	for wish: Array in world.get("swim", []):
		_on_water(ride, wish)
	_buoys(ride)
	for ramp in ride.ramps:
		var tilt := Basis(Vector3.RIGHT, atan(track.slope_at(ramp.x + 3.5))) if space else Basis.IDENTITY
		Toon.instance(Props.mesh("rampe_jet"), self, track.frame_at(ramp.x) * Transform3D(tilt, Vector3(ramp.y, -0.1, -Ride.RAMP.x / 2.0))).visibility_range_end = 260.0
	for pad in ride.pads:
		Toon.instance(RideModels.mesh("floss", Color("#38c6ff")), self, track.frame_at(pad.x) * Transform3D(Basis(Vector3.RIGHT, atan(track.slope_at(pad.x))), Vector3(pad.y, -0.05, 0))).visibility_range_end = 260.0


# --- Ringe ---

func _place_hoops(ride: Ride, kind: String) -> void:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = Props.mesh(kind)
	multi.instance_count = ride.rings.size()
	_hoops[ride] = multi
	for i in ride.rings.size():
		multi.set_instance_transform(i, _hoop_place(ride, i, 1.0))
	var node := MultiMeshInstance3D.new()
	node.multimesh = multi
	node.visibility_range_end = 400.0
	add_child(node)


func _hoop_place(ride: Ride, i: int, size: float) -> Transform3D:
	var ring := ride.rings[i]
	# Die Mitte der Ringe liegt auf Höhe des Fahrers, nicht der Räder.
	return track.frame_at(ring.x) * Toon.at(ring.y, ring.z + 0.85, 0, Vector3.ZERO, Vector3.ONE * size)


## Ein getroffener Ring federt kurz auf.
func pulse(ride: Ride, index: int) -> void:
	if index < ride.rings.size():
		_pulses.append([ride, index, 0.0])


# --- Bögen zum Durchfliegen, Durchfahren und Durchtauchen ---

func _arches(ride: Ride, style: String) -> void:
	var radius: float = [0.0, 17.5, 14.5, 15.0][ride.mode]
	var leg: float = [0.0, minf(ride.depth, 26.0), 7.0, 5.0][ride.mode]
	if track.spec.get("space", false):
		leg = 0.0
	var middle: float = [0.0, -1.0, -1.0, 0.0][ride.mode]
	var places: Array[Transform3D] = []
	var count := clampi(int(ride.length() / 65.0), 2, 3)
	for i in count:
		var at := lerpf(ride.from + 52.0, ride.to - 56.0, float(i) / (count - 1))
		places.append(track.frame_at(at) * Toon.at(0, middle, 0, Vector3(0, PI if i % 2 else 0.0, 0)))
	Toon.scatter(self, RideModels.arch(ARCHES[style], radius, leg, 0.55), RideModels.arch(ARCHES[style], radius, leg, 0.3), places, [], 40.0, 60.0, 420.0)


# --- Verteilen ---

## Modell aus einem Paket oder aus RideModels.
func shape(kind: String, fine := true) -> Mesh:
	return Props.mesh(kind, 1.0 if fine else 0.4) if Props.packs_have(kind) or not RideModels.has(kind) else RideModels.mesh(kind, Color.WHITE, 1.0 if fine else 0.45)


func _spread(kind: String, places: Array[Transform3D], near_end := 24.0, far_end := 260.0) -> void:
	if places.is_empty():
		return
	var near := shape(kind)
	var far := shape(kind, false)
	var tall := near.get_aabb().size.y * places[0].basis.get_scale().y
	Toon.scatter(self, near, far if far != near else null, places, [], 60.0, near_end, far_end if tall > 3.5 else minf(far_end, 130.0))


func reach(kind: String) -> float:
	if Props.packs_have(kind):
		return Props.reach(kind)
	var box := shape(kind).get_aabb()
	return maxf(maxf(absf(box.position.x), absf(box.end.x)), maxf(absf(box.position.z), absf(box.end.z)))


func _turned(size: float) -> Basis:
	return Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * size)


## Schwebt neben, über und unter der Flugbahn, nie darin.
func _float_around(ride: Ride, wish: Array) -> void:
	var places: Array[Transform3D] = []
	var girth := reach(wish[0])
	var tall := shape(wish[0]).get_aabb()
	for i: int in wish[1]:
		var at := lerpf(ride.from + 8.0, ride.to - 8.0, (i + _rng.randf()) / wish[1])
		var size := _rng.randf_range(wish[2], wish[3])
		var side := -1.0 if (i % 2 == 0) != (_rng.randf() < 0.15) else 1.0
		var out := maxf(track.wall_at(at), ride.half * 0.8) + girth * size + 3.0 + _rng.randf() * 15.0
		var place := track.frame_at(at) * Vector3(side * out, _rng.randf_range(-9.0, 9.0), 0)
		if not track.spec.get("space", false):
			place.y = maxf(place.y, scenery.ground_height(place.x, place.z) + 1.5 - tall.position.y * size)
			place.y = maxf(place.y, track.spec.get("liquid_level", -1000.0) + 1.0 - tall.position.y * size)
		places.append(Transform3D(_turned(size), place))
	_spread(wish[0], places, 40.0, 420.0)


## Auf Grund und Hängen der Schlucht.
func _in_gorge(ride: Ride, wish: Array) -> void:
	var places: Array[Transform3D] = []
	for i: int in wish[1]:
		var at := lerpf(ride.from + 14.0, ride.to - 14.0, (i + _rng.randf()) / wish[1])
		var side := -1.0 if _rng.randf() < 0.5 else 1.0
		var place := track.frame_at(at) * Vector3(side * _rng.randf_range(10.5, 30.0), 0, 0)
		place.y = scenery.ground_height(place.x, place.z) - 0.25
		if place.y < track.spec.get("liquid_level", -1000.0) + 0.3 or place.y > track.height_at(at) - 9.0 and absf(track.locate_near(place, at).lateral) < 20.0:
			continue
		places.append(Transform3D(_turned(_rng.randf_range(wish[2], wish[3])), place))
	_spread(wish[0], places, 40.0)


func _on_bank(ride: Ride, wish: Array) -> void:
	var places: Array[Transform3D] = []
	var girth := reach(wish[0])
	for i: int in wish[1]:
		var s := lerpf(10.0, ride.length() - 10.0, (i + _rng.randf()) / wish[1])
		var size := _rng.randf_range(wish[2], wish[3])
		var side := -1.0 if _rng.randf() < 0.5 else 1.0
		var out := wide_at(track, ride, s) + 3.6 + girth * size * 0.6 + _rng.randf() * 4.5
		var place := track.frame_at(ride.from + s) * Vector3(side * out, 0, 0)
		place.y = bank_at(track, ride, s) - 0.05
		var look := track.frame_at(ride.from + s).basis.x * side
		var turn := Basis.looking_at(-look).scaled(Vector3.ONE * size) if Props.packs_have(wish[0]) and Props.faces(wish[0]) else _turned(size)
		places.append(Transform3D(turn, place))
	_spread(wish[0], places)


## Auf dem Wasser zwischen Bojen und Ufer, im Meer auch weiter draußen.
func _on_water(ride: Ride, wish: Array) -> void:
	var places: Array[Transform3D] = []
	var girth := reach(wish[0])
	for i: int in wish[1]:
		var s := lerpf(12.0, ride.length() - 12.0, (i + _rng.randf()) / wish[1])
		var size := _rng.randf_range(wish[2], wish[3])
		var side := -1.0 if _rng.randf() < 0.5 else 1.0
		var inner := track.wall_at(ride.from + s) + 0.9 + girth * size
		var outer := inner + 16.0 if ride.sea else maxf(inner, wide_at(track, ride, s) - girth * size * 0.6)
		var place := track.frame_at(ride.from + s) * Vector3(side * _rng.randf_range(inner, outer), 0, 0)
		if ride.sea and scenery.ground_height(place.x, place.z) > ride.level - 1.0:
			continue
		if not track.spec.get("space", false):
			place.y = ride.level + 0.02
		places.append(Transform3D(_turned(size), place))
	_spread(wish[0], places, 26.0)


## Am Meeresgrund: Kleines auch unter der Bahn, Großes nur daneben.
func _on_bed(ride: Ride, wish: Array) -> void:
	var places: Array[Transform3D] = []
	var girth := reach(wish[0])
	var tall := shape(wish[0]).get_aabb().end.y
	var count := roundi(float(wish[1]) * (1.6 if tall < 3.0 else 1.0))
	for i in count:
		var s := lerpf(15.0, ride.length() - 16.0, (i + _rng.randf()) / count)
		var size := _rng.randf_range(wish[2], wish[3])
		var side := -1.0 if _rng.randf() < 0.5 else 1.0
		var wide := wide_at(track, ride, s)
		var out := _rng.randf_range(1.0, wide - 0.5)
		if tall * size > 2.0:
			out = maxf(track.wall_at(ride.from + s) - 0.6 + girth * size * 0.7, wide - 1.5) + _rng.randf() * (6.0 if ride.sea or ride.open else 0.5)
		if absf(edge(ride, s)) < 40.0:
			out = maxf(out, track.wall_at(ride.from + s) + 0.8)
		var place := track.frame_at(ride.from + s) * Vector3(side * out, 0, 0)
		place.y = bed_at(track, ride, s) + (0.6 if out > wide - 3.0 else 0.0) - 0.15
		if (ride.sea or ride.open) and out > wide:
			place.y = maxf(minf(place.y, scenery.ground_height(place.x, place.z)), place.y - 5.0)
		places.append(Transform3D(_turned(size), place))
	_spread(wish[0], places, 17.0, 110.0 if ride.open else 85.0)


## Bewuchs an den Seitenwänden, dicht an dicht und zur Bahn geneigt.
func _on_walls(ride: Ride, world: Dictionary) -> void:
	var kinds: Array[String] = []
	for wish: Array in world.get("bed", []) + [["koralle_rot"], ["koralle_lila"], ["faecherkoralle"]]:
		if wish[0] in CLINGERS and wish[0] not in kinds and kinds.size() < 4:
			kinds.append(wish[0])
	for kind in kinds:
		var places: Array[Transform3D] = []
		var tall := shape(kind).get_aabb().size.y
		var count := roundi(ride.length() / 5.0)
		for i in count:
			var s := lerpf(12.0, ride.length() - 12.0, (i + _rng.randf()) / count)
			var side := -1.0 if _rng.randf() < 0.5 else 1.0
			var foot := bed_at(track, ride, s) + 0.7
			var high := pow(_rng.randf(), 1.4)
			var spot := track.frame_at(ride.from + s) * Vector3(side * (wide_at(track, ride, s) + lerpf(0.2, 1.5, high)), 0, 0)
			spot.y = lerpf(foot, minf(lerpf(bank_at(track, ride, s), foot, 0.55), ride.level - 0.5), high)
			var inward := track.frame_at(ride.from + s).basis.x * -side
			var up := (Vector3.UP + inward * _rng.randf_range(0.7, 1.5)).normalized()
			var turned := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, _rng.randf() * TAU)
			places.append(Transform3D(turned.scaled(Vector3.ONE * _rng.randf_range(0.9, 1.9) * minf(1.0, 2.2 / tall)), spot - up * 0.15))
		_spread(kind, places, 15.0, 80.0)


func _buoys(ride: Ride) -> void:
	var sets: Array[Array] = [[], []]
	var count := int(ride.length() / 9.0)
	for i in range(1, count):
		var at := ride.from + ride.length() * i / count
		for side: float in [-1.0, 1.0]:
			sets[i % 2].append(track.frame_at(at) * Toon.at(side * (track.wall_at(at) + 0.35), -0.12, 0))
	for k in 2:
		var places: Array[Transform3D] = []
		places.assign(sets[k])
		Toon.scatter(self, RideModels.mesh("boje_meer", [Color("#ff4f5e"), Color("#ffc22e")][k]), null, places, [], 60.0, 90.0, 240.0)


# --- Tiere ---

func _fauna(ride: Ride, wish: Array) -> void:
	for i: int in wish[1]:
		var kind: String = wish[0]
		var node := Node3D.new()
		add_child(node)
		var near := Toon.instance(shape(kind), node)
		near.layers = RearView.MAIN_ONLY
		var far := shape(kind, false)
		if far != near.mesh:
			near.visibility_range_end = 15.0
			var distant := Toon.instance(far, node)
			distant.visibility_range_begin = 15.0
			distant.visibility_range_end = 120.0
			distant.layers = RearView.MAIN_ONLY
		else:
			near.visibility_range_end = 120.0
		# Drehpunkt in die Mitte des Tiers
		var sink := 0.0 if kind in ["wal", "sternenwal"] else near.mesh.get_aabb().get_center().y
		for shape: MeshInstance3D in node.get_children():
			shape.position.y = -sink
			shape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var side := -1.0 if i % 2 == 0 else 1.0
		var girth := reach(kind) * float(wish[2])
		var out := track.wall_at((ride.from + ride.to) / 2.0) + minf(girth * 0.6, 5.0)
		if ride.mode == Ride.JET:
			out = ride.half + 2.6
		var high := _rng.randf_range(-3.0, 3.0)
		if kind in ["wal", "sternenwal"]:
			# Der Wal zieht hoch über einen hinweg.
			out = 6.0
			high = 5.6 if ride.mode == Ride.SUB else 9.0
		var swims := kind in SWIMMERS
		_movers.append([node, ride, swims, _rng.randf_range(2.5, 5.5) * (1.0 if _rng.randf() < 0.7 else -1.0), (i + _rng.randf()) / wish[1], side * out, high, float(wish[2])])


func _move_fauna(eye: Vector3) -> void:
	for mover in _movers:
		var ride: Ride = mover[1]
		var node: Node3D = mover[0]
		var middle := track.frame_at((ride.from + ride.to) / 2.0).origin
		node.visible = eye.distance_to(middle) < ride.length() * 0.5 + 90.0
		if not node.visible:
			continue
		var room := ride.length() - 84.0
		var s := 42.0 + fposmod(float(mover[4]) * room + (_clock * float(mover[3]) if mover[2] else 0.0), room)
		var phase := _clock * 0.8 + float(mover[4]) * 20.0
		var frame := track.frame_at(ride.from + s)
		var size: float = mover[7]
		if ride.mode == Ride.JET and not track.spec.get("space", false):
			# Springt im Bogen neben der Bahn aus dem Wasser.
			var turn := fposmod(phase * 0.55, 1.0)
			var jump := sin(turn * PI)
			var place := frame * Vector3(float(mover[5]), 0, 3.5 - turn * 7.0)
			place.y = ride.level - 1.4 + jump * 4.2
			node.transform = Transform3D((frame.basis * Basis(Vector3.RIGHT, cos(turn * PI) * 0.95)).scaled(Vector3.ONE * size), place)
			node.visible = jump > 0.1
			continue
		var spot := frame * Vector3(float(mover[5]) + sin(phase * 0.6) * 0.8, float(mover[6]) + sin(phase) * 0.5, 0)
		var look := frame.basis
		if mover[2] and float(mover[3]) < 0.0:
			look = look * Basis(Vector3.UP, PI)
		elif not mover[2]:
			look = look * Basis(Vector3.UP, phase * 0.3)
		node.transform = Transform3D((look * Basis(Vector3.UP, sin(phase * 1.7) * 0.12)).scaled(Vector3.ONE * size), spot)


# --- Flächen ---

## Zieht Punktreihen an der Passage entlang. row(s) liefert Punkte (Meter rechts, Welthöhe, Wert für UV.x) oder [Punkt, Farbe].
func _strip(ride: Ride, from: float, to: float, step: float, row: Callable, material: Material) -> MeshInstance3D:
	var points := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var count := maxi(1, roundi((to - from) / step))
	var width := 0
	for i in count + 1:
		var s := lerpf(from, to, float(i) / count)
		var frame := track.frame_at(ride.from + s)
		var line: Array = row.call(s)
		width = line.size()
		for entry: Variant in line:
			var p: Vector3 = entry[0] if entry is Array else entry
			var place := frame.origin + frame.basis.x * p.x
			place.y = p.y
			points.append(place)
			uvs.append(Vector2(p.z, s))
			colors.append(entry[1] if entry is Array else Color.WHITE)
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for i in count + 1:
		for k in width:
			var along := points[mini(i + 1, count) * width + k] - points[maxi(i - 1, 0) * width + k]
			var across := points[i * width + mini(k + 1, width - 1)] - points[i * width + maxi(k - 1, 0)]
			normals.append(across.cross(along).normalized())
	for i in count:
		for k in width - 1:
			var a := i * width + k
			for v: int in [a, a + width, a + 1, a + 1, a + width, a + width + 1]:
				indices.append(v)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var node := Toon.instance(mesh, self)
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


func _water_paint(ride: Ride, shore: bool) -> ShaderMaterial:
	var water := water_of(track, ride)
	var paint := ShaderMaterial.new()
	paint.shader = Toon.styled(preload("res://shaders/liquid.gdshader"), water[3])
	paint.set_shader_parameter("deep", water[0])
	paint.set_shader_parameter("bright", water[1])
	paint.set_shader_parameter("foam", water[2])
	paint.set_shader_parameter("sky", track.spec.sky[1])
	paint.set_shader_parameter("shore", 1.0 if shore else 0.0)
	return paint


func _surface(ride: Ride) -> void:
	var row := func(s: float) -> Array:
		var half := wide_at(track, ride, s) + 3.0
		return [Vector3(-half, ride.level, 0.0), Vector3(-half + 5.0, ride.level, 5.0), Vector3(half - 5.0, ride.level, 5.0), Vector3(half, ride.level, 0.0)]
	_strip(ride, 0.0, ride.length(), 4.0, row, _water_paint(ride, true))


## Ufer: schließt an das Gelände an, dessen Raster zu grob für ein sauberes Becken ist.
func _banks(ride: Ride) -> void:
	var sand: Color = (track.spec.ground[0] as Color).lerp(Color("#f2dfae"), 0.55)
	var half_row := func(s: float, side: float) -> Array:
		var wide := wide_at(track, ride, s)
		var bank := bank_at(track, ride, s)
		var foot := bed_at(track, ride, s) + 0.7
		var line := []
		for spot: Array in [[14.0, bank - 1.1, false], [9.0, bank + 0.12, false], [4.4, bank, false], [2.9, lerpf(bank, minf(foot, bank), 0.22), true], [1.5, minf(lerpf(bank, foot, 0.55), ride.level - 0.5 if foot < ride.level else foot + 0.1), true], [0.2, foot, true]]:
			var frame := track.frame_at(ride.from + s)
			var place := frame * Vector3(side * (wide + float(spot[0])), 0, 0)
			line.append([Vector3(side * (wide + float(spot[0])), spot[1], 0.0), sand if spot[2] else scenery.ground_color(place.x, place.z)])
		return line
	_strip(ride, 0.0, ride.length(), 3.0, func(s: float) -> Array: return half_row.call(s, -1.0), scenery.ground_paint)
	_strip(ride, 0.0, ride.length(), 3.0, func(s: float) -> Array:
		var line: Array = half_row.call(s, 1.0)
		line.reverse()
		return line, scenery.ground_paint)
	for side: float in [-1.0, 1.0]:
		_cap(ride, 0.0, half_row.call(0.0, side), side, 1.0)
		_cap(ride, ride.length(), half_row.call(ride.length(), side), side, -1.0)


## Senkrechte Wand, die das Ufer am Portal zur Straße hin abschließt.
func _cap(ride: Ride, s: float, line: Array, side: float, way: float) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var frame := track.frame_at(ride.from + s)
	tool.set_normal(frame.basis.z * way)
	for i in line.size() - 1:
		var a: Vector3 = line[i][0]
		var b: Vector3 = line[i + 1][0]
		var corners: Array[Vector3] = [Vector3(a.x, a.y, 0), Vector3(b.x, b.y, 0), Vector3(b.x, ride.level - 9.0, 0), Vector3(a.x, ride.level - 9.0, 0)]
		var order: Array[int] = [0, 1, 2, 0, 2, 3]
		if side * way > 0.0:
			order.reverse()
		for k in order:
			var place := frame.origin + frame.basis.x * corners[k].x
			place.y = corners[k].y
			tool.set_color((line[i][1] as Color).darkened(0.12))
			tool.add_vertex(place)
	Toon.instance(tool.commit(), self).material_override = scenery.ground_paint


## Grund mit tanzendem Lichtnetz. Im Meer ein Rücken, der seitlich im Gelände versinkt.
func _bed(ride: Ride, water: Array) -> void:
	var paint := ShaderMaterial.new()
	paint.shader = Toon.styled(preload("res://shaders/ground.gdshader"), 4)
	paint.set_shader_parameter("accent", (water[2] as Color).lerp(water[1], 0.3))
	paint.set_shader_parameter("rock", (water[4] as Color).darkened(0.3))
	var sand := Color("#f0dba6").lerp(water[1], 0.22)
	var dark := sand.lerp(water[4], 0.45)
	var free := ride.sea or ride.open
	var row := func(s: float) -> Array:
		var wide := wide_at(track, ride, s)
		var bed := bed_at(track, ride, s)
		var wave := sin(s * 0.13) * 0.18
		var line := [[Vector3(-wide * 0.55, bed - 0.1 + wave, 0), sand], [Vector3(0, bed - 0.05 - wave, 0), sand.lightened(0.08)], [Vector3(wide * 0.55, bed - 0.1 + wave, 0), sand]]
		if free:
			line.push_front([Vector3(-wide - 1.0, bed + 0.35, 0), dark])
			line.push_front([Vector3(-wide - 11.0, bed - 7.0, 0), dark])
			line.append([Vector3(wide + 1.0, bed + 0.35, 0), dark])
			line.append([Vector3(wide + 11.0, bed - 7.0, 0), dark])
		else:
			# An den Wänden hoch bis knapp unter die Wasserlinie, damit das Lichtnetz auch dort tanzt
			var top := maxf(minf(ride.level - 0.4, bank_at(track, ride, s) - 0.6), bed + 0.3)
			for wall: Array in [[-0.6, 0.12], [0.5, 0.45], [2.0, 1.0]]:
				var tone := dark.lerp(sand, float(wall[1]) * 0.6)
				line.push_front([Vector3(-wide - float(wall[0]) + 0.35, lerpf(bed + 0.1, top, wall[1]), 0), tone])
				line.append([Vector3(wide + float(wall[0]) - 0.35, lerpf(bed + 0.1, top, wall[1]), 0), tone])
		return line
	_strip(ride, 0.0, ride.length(), 3.0, row, paint)


## Im All: ein Band aus Sternenstaub, das der Bahn folgt.
func _star_river(ride: Ride) -> void:
	var row := func(s: float) -> Array:
		var half := track.wall_at(ride.from + s) + 2.5
		var y := track.height_at(ride.from + s) - 0.1
		return [Vector3(-half, y + 0.5, 0), Vector3(-half + 2.5, y, 5.0), Vector3(half - 2.5, y, 5.0), Vector3(half, y + 0.5, 0)]
	var paint := _water_paint(ride, true)
	_strip(ride, 0.0, ride.length(), 3.0, row, paint)


## Schräge Lichtbahnen von der Oberfläche herab.
func _light_shafts(ride: Ride) -> void:
	var places: Array[Transform3D] = []
	var s := 48.0
	while s < ride.length() - 48.0:
		var frame := track.frame_at(ride.from + s)
		var place := frame * Vector3(_rng.randf_range(-9.0, 9.0), 0, 0)
		place.y = ride.level - 5.6
		places.append(Transform3D(Basis.from_euler(Vector3(0.25, _rng.randf() * TAU, 0.2)).scaled(Vector3(_rng.randf_range(0.8, 1.7), 1, _rng.randf_range(0.8, 1.7))), place))
		s += 17.0
	if places.is_empty():
		return
	var cone := CylinderMesh.new()
	cone.top_radius = 0.7
	cone.bottom_radius = 1.7
	cone.height = 11.0
	cone.radial_segments = 10
	cone.rings = 0
	cone.cap_top = false
	cone.cap_bottom = false
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/light_shaft.gdshader")
	paint.set_shader_parameter("tint", (water_of(track, ride)[2] as Color))
	cone.material = paint
	Toon.scatter(self, cone, null, places, [], 60.0, 60.0, 60.0)


# --- Laufend ---

func _process(delta: float) -> void:
	_clock += delta
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	_move_fauna(camera.global_position)
	for i in range(_pulses.size() - 1, -1, -1):
		var beat := _pulses[i]
		beat[2] += delta
		var t: float = beat[2]
		_hoops[beat[0]].set_instance_transform(beat[1], _hoop_place(beat[0], beat[1], 1.0 + 0.45 * sin(minf(t * 9.0, PI)) + 0.12 * sin(t * 24.0) * exp(-t * 5.0)))
		if t > 1.2:
			_hoops[beat[0]].set_instance_transform(beat[1], _hoop_place(beat[0], beat[1], 1.0))
			_pulses.remove_at(i)
	if kart:
		_dive(camera, delta)


## Unter Wasser: eigene Farbe, kurze Sicht, gedämpfter Ton. Weit Entferntes wird dann gar nicht erst gezeichnet.
func _dive(camera: Camera3D, delta: float) -> void:
	var ride := track.ride_at(kart.distance)
	var wet := ride != null and ride.mode == Ride.SUB and not ride.open and camera.global_position.y < ride.level - 0.05
	if not wet and _under <= 0.0:
		return
	if _dry_look.is_empty():
		_env = ($"../../WorldEnvironment" as WorldEnvironment).environment
		var sun: DirectionalLight3D = $"../../Sun"
		_dry_look = [_env.fog_enabled, _env.fog_light_color, _env.fog_density, _env.ambient_light_color, _env.ambient_light_energy, sun.light_energy, camera.far]
	if wet and _under <= 0.0:
		kart.on_dive(true)
	var before := _under
	_under = move_toward(_under, 1.0 if wet else 0.0, delta / 0.18)
	if ride:
		_show_under(water_of(track, ride)[4], camera)
		if sea_plane:
			sea_plane.visible = ride.sea or not wet
	else:
		_show_under(_env.fog_light_color, camera)
		if sea_plane:
			sea_plane.visible = true
	if before > 0.0 and _under <= 0.0:
		kart.on_dive(false)


func _show_under(color: Color, camera: Camera3D) -> void:
	var sun: DirectionalLight3D = $"../../Sun"
	var deep := _under > 0.0
	_env.fog_enabled = deep or _dry_look[0]
	_env.fog_light_color = color if deep else _dry_look[1]
	_env.fog_density = lerpf(_dry_look[2], FOG_UNDER, _under)
	_env.fog_sky_affect = _under
	_env.ambient_light_color = (_dry_look[3] as Color).lerp(color.lerp(Color.WHITE, 0.55), _under)
	_env.ambient_light_energy = lerpf(_dry_look[4], 0.85, _under)
	sun.light_energy = lerpf(_dry_look[5], minf(_dry_look[5], 0.75), _under)
	camera.far = FAR_UNDER if _under >= 1.0 else float(_dry_look[6])
	for node in dry:
		node.visible = not deep
	if _plankton == null:
		_plankton = scenery.floaters(Color(1, 1, 1), Vector3(0.15, 0.55, 0.1), 0.045, 90)
	_plankton.visible = deep
	_muffled(deep)


## Dämpft alle Töne unter Wasser.
func _muffled(on: bool) -> void:
	if on and _muffle == null:
		_muffle = AudioEffectLowPassFilter.new()
		_muffle.cutoff_hz = 900.0
		AudioServer.add_bus_effect(0, _muffle)
	elif not on and _muffle:
		_remove_muffle()


func _remove_muffle() -> void:
	for i in range(AudioServer.get_bus_effect_count(0) - 1, -1, -1):
		if AudioServer.get_bus_effect(0, i) == _muffle:
			AudioServer.remove_bus_effect(0, i)
	_muffle = null


func _exit_tree() -> void:
	if _muffle:
		_remove_muffle()
