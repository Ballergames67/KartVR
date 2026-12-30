class_name Web
## Alles, was nur im Browser gilt: VR über WebXR. Auf der Brille und am PC tut diese Klasse nichts.
## Die Gegenseite in JavaScript steht in web/.


static func active() -> bool:
	return OS.has_feature("web")


## Läuft gerade eine VR-Sitzung im Browser?
static func in_vr() -> bool:
	if not active():
		return false
	var xr := XRServer.find_interface("WebXR")
	return xr != null and xr.is_initialized()
