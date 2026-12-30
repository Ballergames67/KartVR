class_name Web
## Alles, was nur im Browser gilt: Dateien nachladen, Brille über WebXR. Die JavaScript-Seite liegt in web/.

## Hier landen nachgeladene Modelle und Lieder, siehe web/pakete.mjs.
const FOLDER := "/tmp/kartvr/"
static var _objects: Dictionary[String, JavaScriptObject] = {}


static func active() -> bool:
	return OS.has_feature("web")


## Läuft gerade eine VR-Sitzung im Browser?
static var _session := false
static func in_vr() -> bool:
	return _session


## Objekt aus der Webseite: KartLader, KartNetz oder KartStimme
static func js(name: String) -> JavaScriptObject:
	if not _objects.has(name):
		_objects[name] = JavaScriptBridge.get_interface(name)
	return _objects[name]


# --- Nachladen ---

## Wo eine Datei wirklich liegt: im Spiel selbst oder nachgeladen. inside zum Beispiel "models/baum_ozean.res"
static func file(inside: String) -> String:
	var path := "res://" + inside
	if not active() or ResourceLoader.exists(path):
		return path
	if not FileAccess.file_exists(FOLDER + inside):
		_store(inside, js("KartLader").now(inside))
	return FOLDER + inside


static func _store(inside: String, data: JavaScriptObject) -> void:
	if data == null:
		push_error("Nicht zu laden: " + inside)
		return
	DirAccess.make_dir_recursive_absolute((FOLDER + inside).get_base_dir())
	var out := FileAccess.open(FOLDER + inside, FileAccess.WRITE)
	out.store_buffer(JavaScriptBridge.js_buffer_to_packed_byte_array(data))
	out.close()


## Was für diese Strecke noch fehlt
static func _needs(track: int) -> PackedStringArray:
	var id: String = TrackList.ALL[track].id
	var names := (js("KartLader").needs(id) as String).split(",", false)
	var song := "music/%s.res" % Music.song_of(id)
	if not ResourceLoader.exists("res://" + song):
		names.append(song)
	return names


static func has_track(track: int) -> bool:
	return not active() or Array(_needs(track)).all(func(name: String) -> bool: return FileAccess.file_exists(FOLDER + name))


## Lädt die Dateien einer Strecke. progress bekommt 0 bis 1. false, wenn der Server nicht zu erreichen ist.
static func fetch_track(track: int, progress: Callable) -> bool:
	var names := _needs(track)
	var missing := Array(names).filter(func(name: String) -> bool: return not FileAccess.file_exists(FOLDER + name))
	if missing.is_empty():
		return true
	var loader := js("KartLader")
	loader.start(",".join(missing))
	while true:
		var name: String = loader.next()
		if name == ".":
			break
		if name != "":
			_store(name, loader.data())
			continue
		if loader.failed():
			return false
		progress.call(loader.progress())
		await (Engine.get_main_loop() as SceneTree).process_frame
	progress.call(1.0)
	_clean(names)
	return true


## Dateien anderer Strecken wegwerfen, der Browser hat sie noch im Zwischenspeicher.
static func _clean(keep: PackedStringArray) -> void:
	for folder: String in ["models", "music"]:
		for name in DirAccess.get_files_at(FOLDER + folder):
			if not folder + "/" + name in keep:
				DirAccess.remove_absolute(FOLDER + folder + "/" + name)


# --- Brille ---

## Daumenstick: heißt bei OpenXR und WebXR verschieden.
static func stick(hand: XRController3D) -> Vector2:
	return hand.get_vector2("thumbstick" if in_vr() else "primary")


static func stick_pressed(hand: XRController3D) -> bool:
	return hand.is_button_pressed("thumbstick_click" if in_vr() else "primary_click")


## Meldet den Knopf „In VR spielen“ auf der Webseite an. Der Browser verlangt, dass die Sitzung direkt im Klick beginnt.
static func setup_vr(net: Node) -> void:
	var xr: Variant = XRServer.find_interface("WebXR")
	if xr == null:
		return
	xr.session_started.connect(func() -> void:
		_session = true
		net.headset_changed.emit(true))
	xr.session_ended.connect(func() -> void:
		_session = false
		net.headset_changed.emit(false))
	xr.session_failed.connect(func(why: String) -> void: js("KartSeite").say("VR geht hier nicht: " + why))
	_enter = JavaScriptBridge.create_callback(func(_args: Array) -> void:
		if xr.is_initialized():
			return
		xr.session_mode = "immersive-vr"
		xr.requested_reference_space_types = "local"
		xr.required_features = "local"
		if not xr.initialize():
			js("KartSeite").say("VR geht hier nicht"))
	js("KartSeite").enterVr = _enter
static var _enter: JavaScriptObject
