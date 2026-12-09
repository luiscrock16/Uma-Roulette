extends MultiplayerPeerExtension
class_name WebSocketRelayPeer

# Adaptador MultiplayerPeerExtension sobre WebSocket para salas por código en Render.
# Permite que el creador de la sala sea peer_id=1 (autoridad/host) y funcione tanto en Web (itch.io) como Windows.

signal sala_creada(codigo: String)
signal sala_unida(codigo: String)
signal error_sala(mensaje: String)

var _ws := WebSocketPeer.new()
var _estado: ConnectionStatus = CONNECTION_DISCONNECTED
var _mi_id: int = 0
var _es_host: bool = false
var _target_peer: int = 0
var _transfer_channel: int = 0
var _transfer_mode: TransferMode = TRANSFER_MODE_RELIABLE
var _modo_solicitud: String = "" # "create" | "join"
var _codigo_objetivo: String = ""
var _cola_paquetes: Array[Dictionary] = [] # {"peer": int, "data": PackedByteArray}
var _handshake_enviado: bool = false

func crear_sala(url_ws: String) -> Error:
	_cerrar_interno()
	_modo_solicitud = "create"
	_codigo_objetivo = ""
	_estado = CONNECTION_CONNECTING
	return _ws.connect_to_url(url_ws)

func unirse_sala(url_ws: String, codigo: String) -> Error:
	_cerrar_interno()
	_modo_solicitud = "join"
	_codigo_objetivo = codigo.strip_edges().to_upper()
	_estado = CONNECTION_CONNECTING
	return _ws.connect_to_url(url_ws)

func _cerrar_interno():
	if _ws.get_ready_state() != WebSocketPeer.STATE_CLOSED:
		_ws.close()
	_cola_paquetes.clear()
	_mi_id = 0
	_es_host = false
	_handshake_enviado = false
	_estado = CONNECTION_DISCONNECTED

func _poll() -> void:
	if _estado == CONNECTION_DISCONNECTED:
		return
	_ws.poll()
	var st := _ws.get_ready_state()
	if st == WebSocketPeer.STATE_OPEN:
		if not _handshake_enviado:
			_handshake_enviado = true
			var req := {"cmd": _modo_solicitud}
			if _modo_solicitud == "join":
				req["code"] = _codigo_objetivo
			_ws.send_text(JSON.stringify(req))
		while _ws.get_available_packet_count() > 0:
			var pkt := _ws.get_packet()
			if _ws.was_string_packet():
				var txt := pkt.get_string_from_utf8()
				var parsed = JSON.parse_string(txt)
				if parsed is Dictionary:
					_procesar_control(parsed)
			else:
				if pkt.size() >= 4:
					var sender_id := pkt.decode_s32(0)
					var payload := pkt.slice(4)
					_cola_paquetes.append({"peer": sender_id, "data": payload})
	elif st == WebSocketPeer.STATE_CLOSED:
		var estaba_conectado := (_estado == CONNECTION_CONNECTED)
		_estado = CONNECTION_DISCONNECTED
		if not estaba_conectado:
			error_sala.emit("No se pudo conectar al servidor Render")

func _procesar_control(msg: Dictionary):
	var cmd := str(msg.get("cmd", ""))
	match cmd:
		"created":
			_mi_id = int(msg.get("peer_id", 1))
			_es_host = true
			_estado = CONNECTION_CONNECTED
			sala_creada.emit(str(msg.get("code", "")))
		"joined":
			_mi_id = int(msg.get("peer_id", 2))
			_es_host = false
			_estado = CONNECTION_CONNECTED
			sala_unida.emit(str(msg.get("code", "")))
			peer_connected.emit(1)
		"peer_connected":
			var pid := int(msg.get("peer_id", 0))
			if pid > 0 and pid != _mi_id:
				peer_connected.emit(pid)
		"peer_disconnected":
			var pid_d := int(msg.get("peer_id", 0))
			if pid_d > 0:
				peer_disconnected.emit(pid_d)
		"host_disconnected":
			_estado = CONNECTION_DISCONNECTED
			peer_disconnected.emit(1)
			_ws.close()
		"error":
			var txt_err := str(msg.get("msg", "Error de sala"))
			_estado = CONNECTION_DISCONNECTED
			_ws.close()
			error_sala.emit(txt_err)

func _get_available_packet_count() -> int:
	return _cola_paquetes.size()

func _get_packet_script() -> PackedByteArray:
	if _cola_paquetes.is_empty():
		return PackedByteArray()
	var item: Dictionary = _cola_paquetes.pop_front()
	return item["data"]

func _put_packet_script(p_buffer: PackedByteArray) -> Error:
	if _estado != CONNECTION_CONNECTED or _ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return ERR_UNCONFIGURED
	var header := PackedByteArray()
	header.resize(4)
	header.encode_s32(0, _target_peer)
	header.append_array(p_buffer)
	return _ws.send(header, WebSocketPeer.WRITE_MODE_BINARY)

func _get_packet_channel() -> int:
	return 0

func _get_packet_mode() -> TransferMode:
	return _transfer_mode

func _set_target_peer(p_peer: int) -> void:
	_target_peer = p_peer

func _get_packet_peer() -> int:
	if _cola_paquetes.is_empty():
		return 0
	return int(_cola_paquetes[0]["peer"])

func _is_server() -> bool:
	return _es_host

func _close() -> void:
	_cerrar_interno()

func _disconnect_peer(_p_peer: int, _p_force: bool) -> void:
	pass

func _get_unique_id() -> int:
	return _mi_id

func _set_transfer_channel(p_channel: int) -> void:
	_transfer_channel = p_channel

func _get_transfer_channel() -> int:
	return _transfer_channel

func _set_transfer_mode(p_mode: TransferMode) -> void:
	_transfer_mode = p_mode

func _get_transfer_mode() -> TransferMode:
	return _transfer_mode

func _get_connection_status() -> ConnectionStatus:
	return _estado

func _get_max_packet_size() -> int:
	return 65535
