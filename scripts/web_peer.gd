class_name WebPeer
extends MultiplayerPeerExtension
## Ersatz für ENet im Browser. Die Pakete laufen über WebRTC direkt zwischen den Browsern, siehe web/kartnetz.js.
## Für den Rest des Spiels ändert sich nichts: dieselben RPCs, der Host hat die 1.

## Fünfstelliger Code der Lobby, leer, solange der Server noch nicht geantwortet hat
var code := ""
## Grund, wenn die Verbindung nicht zustande kommt oder abreißt
var why := ""
var _status := CONNECTION_CONNECTING
var _id := 0
var _target := 0
var _mode := TRANSFER_MODE_RELIABLE
var _refusing := false
## Angekommene Pakete eines Bildes am Stück: Absender i32, Art u8, Länge u32, Inhalt
var _in := PackedByteArray()
var _at := 0
var _count := 0


static func create_host(version: int) -> WebPeer:
	var peer := WebPeer.new()
	peer._id = 1
	peer._status = CONNECTION_CONNECTED
	Web.js("KartNetz").host(version, false)
	return peer


static func create_guest(p_code: String, version: int) -> WebPeer:
	var peer := WebPeer.new()
	Web.js("KartNetz").join(p_code, version)
	return peer


## Nachricht vom Server, verteilt von Net.
func hear(event: Dictionary) -> void:
	match event.t:
		"joined":
			_id = int(event.id)
			code = event.code
			_status = CONNECTION_CONNECTED
			# Der Host zuletzt: Sobald er da ist, meldet sich das Spiel bei ihm an.
			var ids: Array = event.peers
			ids.reverse()
			for id: float in ids:
				peer_connected.emit(int(id))
		"peer": peer_connected.emit(int(event.id))
		"left": peer_disconnected.emit(int(event.id))
		"closed", "error":
			why = event.get("why", "Verbindung zum Server verloren" if _id == 1 else "Der Host ist weg")
			_status = CONNECTION_DISCONNECTED


func _poll() -> void:
	# Erst wer kommt und geht, dann die Pakete: Von Unbekannten nähme Godot keine an.
	Net.hear_server()
	if _status == CONNECTION_DISCONNECTED or _count > 0:
		return
	var data: JavaScriptObject = Web.js("KartNetz").takePackets()
	if data == null:
		return
	_in = JavaScriptBridge.js_buffer_to_packed_byte_array(data)
	_at = 0
	var at := 0
	while at < _in.size():
		at += 9 + _in.decode_u32(at + 5)
		_count += 1


func _get_packet_script() -> PackedByteArray:
	var from := _at + 9
	_at = from + _in.decode_u32(_at + 5)
	_count -= 1
	return _in.slice(from, _at)


func _put_packet_script(data: PackedByteArray) -> Error:
	if _status != CONNECTION_CONNECTED:
		return ERR_UNCONFIGURED
	Web.js("KartNetz").send(_target, _mode, Marshalls.raw_to_base64(data))
	return OK


func _close() -> void:
	if _status != CONNECTION_DISCONNECTED:
		Web.js("KartNetz").leave()
	_status = CONNECTION_DISCONNECTED
	_in.clear()
	_count = 0


func _get_available_packet_count() -> int: return _count
func _get_packet_peer() -> int: return _in.decode_s32(_at) if _count > 0 else 0
func _get_packet_mode() -> TransferMode: return _in[_at + 4] as TransferMode if _count > 0 else TRANSFER_MODE_RELIABLE
func _get_packet_channel() -> int: return 0
func _get_max_packet_size() -> int: return 200000
func _get_unique_id() -> int: return _id
func _get_connection_status() -> ConnectionStatus: return _status
func _is_server() -> bool: return _id == 1
func _is_server_relay_supported() -> bool: return false
func _is_refusing_new_connections() -> bool: return _refusing
func _set_refuse_new_connections(on: bool) -> void: _refusing = on
func _set_target_peer(id: int) -> void: _target = id
func _set_transfer_channel(_channel: int) -> void: pass
func _get_transfer_channel() -> int: return 0
func _set_transfer_mode(mode: TransferMode) -> void: _mode = mode
func _get_transfer_mode() -> TransferMode: return _mode
func _disconnect_peer(_peer: int, _force: bool) -> void: pass
