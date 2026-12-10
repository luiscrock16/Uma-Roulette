extends Node

signal lista_jugadores_actualizada
signal mesas_actualizadas
signal partida_iniciada(mesa_id: int, config_partida: Dictionary)
signal secuencia_secuestro_iniciada(mesa_id: int)
signal conexion_estado_cambiado(conectado: bool, mensaje: String)
signal todos_listos_para_jugar
signal carga_jugadores_progreso(listos: int, total: int)

const PUERTO_DEFECTO: int = 7777
const URL_RELAY_DEFECTO: String = "wss://uma-roulette.onrender.com"
const RELAY_PEER_SCRIPT = preload("res://scripts/WebSocketRelayPeer.gd")

const CATALOGO_PERSONAJES = [
	{"nombre": "Oguri Cap", "color_primario": Color(0.35, 0.68, 0.88), "color_pelo": Color(0.75, 0.78, 0.84), "modelo_pmx": "res://assets/characters/oguri/Oguri Cap.pmx"},
	{"nombre": "Gold Ship", "color_primario": Color(0.92, 0.25, 0.28), "color_pelo": Color(0.85, 0.87, 0.92), "modelo_pmx": "res://assets/characters/gold Ship/Gold Ship.pmx"},
	{"nombre": "Manhattan Cafe", "color_primario": Color(0.32, 0.28, 0.42), "color_pelo": Color(0.18, 0.16, 0.22), "modelo_pmx": "res://assets/characters/Cafe/Manhattan Cafe.pmx"},
	{"nombre": "Agnes Tachyon", "color_primario": Color(0.30, 0.72, 0.65), "color_pelo": Color(0.55, 0.40, 0.30), "modelo_pmx": "res://assets/characters/tachyon/Agnes Tachyon.pmx"},
	{"nombre": "Seiun Sky", "color_primario": Color(0.38, 0.80, 0.78), "color_pelo": Color(0.56, 0.82, 0.80), "modelo_pmx": "res://assets/characters/seiun sky/Seiun Sky.pmx"}
]

var cache_modelos_personajes: Dictionary = {}
var _precarga_iniciada: bool = false

var nombre_local: String = "Entrenador"
var personaje_local_idx: int = 0
var mi_id_red: int = 1
var es_online: bool = false
var codigo_sala_actual: String = ""

# { id_jugador: {"nombre": String, "personaje_idx": int, "es_bot": bool, "mesa_id": int, "asiento": int} }
var jugadores: Dictionary = {}

# Definición fija de mesas en el Lobby 3D
# mesa_id -> {"modo": "1V1"|"4P", "max": int, "asientos": Array[int], "en_juego": bool}
var mesas: Dictionary = {}

# Datos de la partida activa al cambiar a mesa_ruleta.tscn
var partida_actual: Dictionary = {}
var despertar_desde_secuestro: bool = false
var _jugadores_cargados: Dictionary = {}
var _jugadores_esperados_carga: Array[int] = []
var _todos_cargaron_ya: bool = false

func _ready():
	_configurar_acciones_movimiento()
	_reiniciar_mesas()
	_registrar_jugador_local_offline()

	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	call_deferred("precargar_modelos_personajes_async")

func precargar_modelos_personajes_async():
	if _precarga_iniciada:
		return
	_precarga_iniciada = true
	await get_tree().process_frame
	for c in CATALOGO_PERSONAJES:
		var ruta := str(c.get("modelo_pmx", ""))
		if ruta != "" and not cache_modelos_personajes.has(ruta) and ResourceLoader.exists(ruta):
			var err := ResourceLoader.load_threaded_request(ruta)
			if err == OK:
				while ResourceLoader.load_threaded_get_status(ruta) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
					await get_tree().process_frame
				var res := ResourceLoader.load_threaded_get(ruta)
				if res:
					cache_modelos_personajes[ruta] = res
			else:
				cache_modelos_personajes[ruta] = ResourceLoader.load(ruta)
			await get_tree().process_frame

func _configurar_acciones_movimiento():
	var mapa = {
		"mover_arriba": [KEY_W, KEY_UP],
		"mover_abajo": [KEY_S, KEY_DOWN],
		"mover_izq": [KEY_A, KEY_LEFT],
		"mover_der": [KEY_D, KEY_RIGHT],
		"interactuar": [KEY_E, KEY_SPACE]
	}
	for accion in mapa.keys():
		if not InputMap.has_action(accion):
			InputMap.add_action(accion)
		for k in mapa[accion]:
			var existe = false
			for ev in InputMap.action_get_events(accion):
				if ev is InputEventKey and ev.physical_keycode == k:
					existe = true
					break
			if not existe:
				var ev_k = InputEventKey.new()
				ev_k.physical_keycode = k
				InputMap.action_add_event(accion, ev_k)

func _reiniciar_mesas():
	mesas = {
		0: {"titulo": "ZONA 1: CARA A CARA (1v1)", "modo": "1V1", "max": 2, "asientos": [-1, -1], "en_juego": false, "escenario": "SPICA"},
		1: {"titulo": "ZONA 2: CARA A CARA (1v1)", "modo": "1V1", "max": 2, "asientos": [-1, -1], "en_juego": false, "escenario": "SPICA"},
		2: {"titulo": "ZONA 3: TODOS CONTRA TODOS (4P)", "modo": "4P", "max": 4, "asientos": [-1, -1, -1, -1], "en_juego": false, "escenario": "SPICA"}
	}

func _registrar_jugador_local_offline():
	es_online = false
	mi_id_red = 1
	jugadores.clear()
	_reiniciar_mesas()
	jugadores[1] = {
		"nombre": nombre_local,
		"personaje_idx": personaje_local_idx,
		"es_bot": false,
		"mesa_id": -1,
		"asiento": -1,
		"listo": false
	}

func es_autoridad_lobby() -> bool:
	if not multiplayer.has_multiplayer_peer():
		return true
	return multiplayer.is_server()

func crear_sala(url_ws: String = URL_RELAY_DEFECTO) -> bool:
	desconectar_red()
	var relay = RELAY_PEER_SCRIPT.new()
	var err = relay.crear_sala(url_ws)
	if err != OK:
		conexion_estado_cambiado.emit(false, "Error iniciando conexión con Render")
		return false
	relay.sala_creada.connect(func(codigo: String):
		codigo_sala_actual = codigo
		mi_id_red = 1
		es_online = true
		jugadores.clear()
		_reiniciar_mesas()
		jugadores[1] = {
			"nombre": nombre_local,
			"personaje_idx": personaje_local_idx,
			"es_bot": false,
			"mesa_id": -1,
			"asiento": -1,
			"listo": false
		}
		conexion_estado_cambiado.emit(true, "Sala creada | Código: %s" % codigo)
		lista_jugadores_actualizada.emit()
		mesas_actualizadas.emit()
	)
	relay.error_sala.connect(func(msg: String):
		desconectar_red()
		conexion_estado_cambiado.emit(false, msg)
	)
	multiplayer.multiplayer_peer = relay
	es_online = true
	mi_id_red = 1
	conexion_estado_cambiado.emit(false, "Creando sala en Render...")
	return true

func unirse_a_sala(codigo_o_ip: String, url_ws: String = URL_RELAY_DEFECTO) -> bool:
	var entrada := codigo_o_ip.strip_edges()
	if entrada == "":
		conexion_estado_cambiado.emit(false, "Ingresa un código de sala o IP")
		return false
	if "." in entrada or entrada.to_lower() == "localhost":
		return unirse_partida_lan(entrada)

	desconectar_red()
	var codigo := entrada.to_upper()
	var relay = RELAY_PEER_SCRIPT.new()
	var err = relay.unirse_sala(url_ws, codigo)
	if err != OK:
		conexion_estado_cambiado.emit(false, "Error conectando al servidor Render")
		return false
	relay.sala_unida.connect(func(cod: String):
		codigo_sala_actual = cod
		mi_id_red = multiplayer.get_unique_id()
		es_online = true
		conexion_estado_cambiado.emit(true, "Conectado a sala %s" % cod)
		rpc_registrar_cliente.rpc_id(1, nombre_local, personaje_local_idx)
	)
	relay.error_sala.connect(func(msg: String):
		desconectar_red()
		conexion_estado_cambiado.emit(false, msg)
	)
	multiplayer.multiplayer_peer = relay
	es_online = true
	conexion_estado_cambiado.emit(false, "Uniéndose a sala %s..." % codigo)
	return true

func desconectar():
	desconectar_red()

func crear_partida_lan(puerto: int = PUERTO_DEFECTO) -> bool:
	desconectar_red()
	var peer = ENetMultiplayerPeer.new()
	var err = peer.create_server(puerto, 8)
	if err != OK:
		conexion_estado_cambiado.emit(false, "No se pudo abrir servidor en puerto %d" % puerto)
		return false
	multiplayer.multiplayer_peer = peer
	es_online = true
	mi_id_red = 1
	jugadores.clear()
	_reiniciar_mesas()
	jugadores[1] = {
		"nombre": nombre_local,
		"personaje_idx": personaje_local_idx,
		"es_bot": false,
		"mesa_id": -1,
		"asiento": -1,
		"listo": false
	}
	conexion_estado_cambiado.emit(true, "Sala LAN creada (Puerto %d)" % puerto)
	lista_jugadores_actualizada.emit()
	mesas_actualizadas.emit()
	return true

func unirse_partida_lan(ip: String, puerto: int = PUERTO_DEFECTO) -> bool:
	desconectar_red()
	var peer = ENetMultiplayerPeer.new()
	var err = peer.create_client(ip.strip_edges(), puerto)
	if err != OK:
		conexion_estado_cambiado.emit(false, "Error conectando a %s:%d" % [ip, puerto])
		return false
	multiplayer.multiplayer_peer = peer
	es_online = true
	conexion_estado_cambiado.emit(false, "Conectando a %s..." % ip)
	return true

func desconectar_red():
	codigo_sala_actual = ""
	if multiplayer.has_multiplayer_peer():
		multiplayer.multiplayer_peer = null
	_registrar_jugador_local_offline()
	lista_jugadores_actualizada.emit()
	mesas_actualizadas.emit()

func _on_connected_to_server():
	mi_id_red = multiplayer.get_unique_id()
	conexion_estado_cambiado.emit(true, "Conectado a la sala")
	rpc_registrar_cliente.rpc_id(1, nombre_local, personaje_local_idx)

func _on_connection_failed():
	desconectar_red()
	conexion_estado_cambiado.emit(false, "No se pudo conectar al anfitrion")

func _on_server_disconnected():
	desconectar_red()
	conexion_estado_cambiado.emit(false, "Desconectado del anfitrion")
	if get_tree().current_scene and get_tree().current_scene.scene_file_path != "res://escenas/lobby_menu.tscn":
		get_tree().change_scene_to_file("res://escenas/lobby_menu.tscn")

func _on_peer_connected(id: int):
	if es_autoridad_lobby():
		rpc_sincronizar_estado_lobby.rpc_id(id, jugadores, mesas)

func _on_peer_disconnected(id: int):
	if es_autoridad_lobby():
		_liberar_asiento_jugador(id)
		jugadores.erase(id)
		_jugadores_esperados_carga.erase(id)
		_jugadores_cargados.erase(id)
		_verificar_todos_cargados()
		_difundir_estado_lobby()

@rpc("any_peer", "reliable")
func rpc_registrar_cliente(nom: String, char_idx: int):
	if not es_autoridad_lobby(): return
	var sender_id = multiplayer.get_remote_sender_id()
	if sender_id <= 0: return
	jugadores[sender_id] = {
		"nombre": nom if nom.strip_edges() != "" else "Entrenador %d" % sender_id,
		"personaje_idx": clampi(char_idx, 0, CATALOGO_PERSONAJES.size() - 1),
		"es_bot": false,
		"mesa_id": -1,
		"asiento": -1,
		"listo": false
	}
	_difundir_estado_lobby()

func actualizar_perfil_local(nuevo_nombre: String, nuevo_char_idx: int):
	nombre_local = nuevo_nombre.strip_edges() if nuevo_nombre.strip_edges() != "" else "Entrenador"
	personaje_local_idx = clampi(nuevo_char_idx, 0, CATALOGO_PERSONAJES.size() - 1)
	if es_autoridad_lobby():
		if jugadores.has(mi_id_red):
			jugadores[mi_id_red]["nombre"] = nombre_local
			jugadores[mi_id_red]["personaje_idx"] = personaje_local_idx
		_difundir_estado_lobby()
	elif multiplayer.has_multiplayer_peer():
		rpc_actualizar_perfil.rpc_id(1, nombre_local, personaje_local_idx)

@rpc("any_peer", "reliable")
func rpc_actualizar_perfil(nom: String, char_idx: int):
	if not es_autoridad_lobby(): return
	var sender = multiplayer.get_remote_sender_id()
	if jugadores.has(sender):
		jugadores[sender]["nombre"] = nom
		jugadores[sender]["personaje_idx"] = clampi(char_idx, 0, CATALOGO_PERSONAJES.size() - 1)
		_difundir_estado_lobby()

func solicitar_sentarse_en_mesa(mesa_id: int):
	if es_autoridad_lobby():
		_procesar_sentarse_en_mesa(mi_id_red, mesa_id)
	else:
		rpc_solicitar_sentarse.rpc_id(1, mesa_id)

@rpc("any_peer", "reliable")
func rpc_solicitar_sentarse(mesa_id: int):
	if not es_autoridad_lobby(): return
	var sender = multiplayer.get_remote_sender_id()
	_procesar_sentarse_en_mesa(sender, mesa_id)

func _procesar_sentarse_en_mesa(id_jug: int, mesa_id: int):
	if not mesas.has(mesa_id) or not jugadores.has(id_jug): return
	var m = mesas[mesa_id]
	if m["en_juego"]: return
	if jugadores[id_jug]["mesa_id"] == mesa_id:
		_liberar_asiento_jugador(id_jug)
		_difundir_estado_lobby()
		return
	for i in range(m["asientos"].size()):
		if m["asientos"][i] == -1:
			_liberar_asiento_jugador(id_jug)
			m["asientos"][i] = id_jug
			jugadores[id_jug]["mesa_id"] = mesa_id
			jugadores[id_jug]["asiento"] = i
			jugadores[id_jug]["listo"] = false
			_difundir_estado_lobby()
			return

func solicitar_levantarse_mesa():
	if es_autoridad_lobby():
		_liberar_asiento_jugador(mi_id_red)
		_difundir_estado_lobby()
	else:
		rpc_solicitar_levantarse.rpc_id(1)

@rpc("any_peer", "reliable")
func rpc_solicitar_levantarse():
	if not es_autoridad_lobby(): return
	_liberar_asiento_jugador(multiplayer.get_remote_sender_id())
	_difundir_estado_lobby()

func _liberar_asiento_jugador(id_jug: int):
	if not jugadores.has(id_jug): return
	var m_id = jugadores[id_jug]["mesa_id"]
	if m_id >= 0 and mesas.has(m_id):
		var asientos: Array = mesas[m_id]["asientos"]
		for i in range(asientos.size()):
			if asientos[i] == id_jug:
				asientos[i] = -1
	jugadores[id_jug]["mesa_id"] = -1
	jugadores[id_jug]["asiento"] = -1
	jugadores[id_jug]["listo"] = false

func solicitar_marcar_listo(listo: bool):
	if es_autoridad_lobby():
		if jugadores.has(mi_id_red):
			jugadores[mi_id_red]["listo"] = listo
			_difundir_estado_lobby()
	else:
		rpc_marcar_listo.rpc_id(1, listo)

@rpc("any_peer", "reliable")
func rpc_marcar_listo(listo: bool):
	if not es_autoridad_lobby(): return
	var sender = multiplayer.get_remote_sender_id()
	if jugadores.has(sender):
		jugadores[sender]["listo"] = listo
		_difundir_estado_lobby()

func solicitar_secuencia_secuestro(mesa_id: int):
	if not es_autoridad_lobby(): return
	if multiplayer.has_multiplayer_peer():
		rpc_arrancar_secuestro.rpc(mesa_id)
	else:
		rpc_arrancar_secuestro(mesa_id)

@rpc("call_local", "reliable")
func rpc_arrancar_secuestro(mesa_id: int):
	secuencia_secuestro_iniciada.emit(mesa_id)

func solicitar_agregar_bot(mesa_id: int):
	if es_autoridad_lobby():
		_procesar_agregar_bot(mesa_id)
	else:
		rpc_agregar_bot.rpc_id(1, mesa_id)

@rpc("any_peer", "reliable")
func rpc_agregar_bot(mesa_id: int):
	if not es_autoridad_lobby(): return
	_procesar_agregar_bot(mesa_id)

func _procesar_agregar_bot(mesa_id: int):
	if not mesas.has(mesa_id): return
	var m = mesas[mesa_id]
	if m["en_juego"]: return
	for i in range(m["asientos"].size()):
		if m["asientos"][i] == -1:
			var bot_id = 9000 + mesa_id * 10 + i
			var char_idx = (mesa_id * 2 + i + 1) % CATALOGO_PERSONAJES.size()
			jugadores[bot_id] = {
				"nombre": "%s (Bot)" % CATALOGO_PERSONAJES[char_idx]["nombre"],
				"personaje_idx": char_idx,
				"es_bot": true,
				"mesa_id": mesa_id,
				"asiento": i,
				"listo": true
			}
			m["asientos"][i] = bot_id
			_difundir_estado_lobby()
			return

func solicitar_quitar_bot(mesa_id: int):
	if es_autoridad_lobby():
		_procesar_quitar_bot(mesa_id)
	else:
		rpc_quitar_bot.rpc_id(1, mesa_id)

@rpc("any_peer", "reliable")
func rpc_quitar_bot(mesa_id: int):
	if not es_autoridad_lobby(): return
	_procesar_quitar_bot(mesa_id)

func _procesar_quitar_bot(mesa_id: int):
	if not mesas.has(mesa_id): return
	var m = mesas[mesa_id]
	if m["en_juego"]: return
	for i in range(m["asientos"].size() - 1, -1, -1):
		var occ = m["asientos"][i]
		if occ >= 9000:
			m["asientos"][i] = -1
			jugadores.erase(occ)
			_difundir_estado_lobby()
			return

func solicitar_cambiar_escenario(mesa_id: int, escenario: String):
	if es_autoridad_lobby():
		_procesar_cambiar_escenario(mesa_id, escenario)
	else:
		rpc_cambiar_escenario.rpc_id(1, mesa_id, escenario)

@rpc("any_peer", "reliable")
func rpc_cambiar_escenario(mesa_id: int, escenario: String):
	if not es_autoridad_lobby(): return
	_procesar_cambiar_escenario(mesa_id, escenario)

func _procesar_cambiar_escenario(mesa_id: int, escenario: String):
	if not mesas.has(mesa_id): return
	if mesas[mesa_id]["en_juego"]: return
	mesas[mesa_id]["escenario"] = escenario if escenario in ["SPICA", "AGUAS_TURBIAS"] else "SPICA"
	_difundir_estado_lobby()

func solicitar_iniciar_mesa(mesa_id: int):
	if es_autoridad_lobby():
		_procesar_iniciar_mesa(mesa_id)
	else:
		rpc_iniciar_mesa.rpc_id(1, mesa_id)

@rpc("any_peer", "reliable")
func rpc_iniciar_mesa(mesa_id: int):
	if not es_autoridad_lobby(): return
	_procesar_iniciar_mesa(mesa_id)

func _procesar_iniciar_mesa(mesa_id: int):
	if not mesas.has(mesa_id): return
	var m = mesas[mesa_id]
	var participantes: Array = []
	for occ in m["asientos"]:
		if occ != -1 and jugadores.has(occ):
			participantes.append({
				"id": occ,
				"nombre": jugadores[occ]["nombre"],
				"personaje_idx": jugadores[occ]["personaje_idx"],
				"es_bot": jugadores[occ]["es_bot"]
			})
	if participantes.size() < 2:
		return
	m["en_juego"] = true
	_jugadores_cargados.clear()
	_jugadores_esperados_carga.clear()
	_todos_cargaron_ya = false
	for p in participantes:
		if not bool(p.get("es_bot", false)):
			_jugadores_esperados_carga.append(int(p["id"]))
	var cfg = {
		"mesa_id": mesa_id,
		"modo": m["modo"],
		"escenario": m.get("escenario", "SPICA"),
		"participantes": participantes
	}
	if multiplayer.has_multiplayer_peer():
		rpc_arrancar_mesa_clientes.rpc(cfg)
	else:
		rpc_arrancar_mesa_clientes(cfg)

@rpc("call_local", "reliable")
func rpc_arrancar_mesa_clientes(cfg: Dictionary):
	partida_actual = cfg
	despertar_desde_secuestro = true
	_todos_cargaron_ya = false
	var voy_a_jugar = false
	for p in cfg["participantes"]:
		if int(p["id"]) == mi_id_red:
			voy_a_jugar = true
			break
	if voy_a_jugar or not multiplayer.has_multiplayer_peer():
		get_tree().change_scene_to_file("res://escenas/mesa_ruleta.tscn")

func finalizar_partida_volver_lobby():
	if es_autoridad_lobby():
		# Limpiar bots de la mesa y liberar asientos
		var m_id = int(partida_actual.get("mesa_id", -1))
		if m_id >= 0 and mesas.has(m_id):
			mesas[m_id]["en_juego"] = false
			for i in range(mesas[m_id]["asientos"].size()):
				var occ = mesas[m_id]["asientos"][i]
				if occ >= 9000:
					jugadores.erase(occ)
				elif jugadores.has(occ):
					jugadores[occ]["mesa_id"] = -1
					jugadores[occ]["asiento"] = -1
				mesas[m_id]["asientos"][i] = -1
		_difundir_estado_lobby()
	get_tree().change_scene_to_file("res://escenas/lobby_menu.tscn")

func _difundir_estado_lobby():
	if multiplayer.has_multiplayer_peer():
		rpc_sincronizar_estado_lobby.rpc(jugadores, mesas)
	else:
		rpc_sincronizar_estado_lobby(jugadores, mesas)

@rpc("call_local", "reliable")
func rpc_sincronizar_estado_lobby(nuevos_jugadores: Dictionary, nuevas_mesas: Dictionary):
	jugadores = nuevos_jugadores.duplicate(true)
	mesas = nuevas_mesas.duplicate(true)
	lista_jugadores_actualizada.emit()
	mesas_actualizadas.emit()

func estan_todos_listos() -> bool:
	return _todos_cargaron_ya

func notificar_escena_mesa_cargada():
	if not multiplayer.has_multiplayer_peer():
		_todos_cargaron_ya = true
		todos_listos_para_jugar.emit()
		return
	if es_autoridad_lobby():
		_registrar_jugador_cargado(mi_id_red)
	else:
		rpc_confirmar_carga_completa.rpc_id(1)

@rpc("any_peer", "reliable")
func rpc_confirmar_carga_completa():
	if not es_autoridad_lobby(): return
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id <= 0:
		sender_id = mi_id_red
	_registrar_jugador_cargado(sender_id)

func _registrar_jugador_cargado(peer_id: int):
	if _todos_cargaron_ya:
		return
	_jugadores_cargados[peer_id] = true
	_verificar_todos_cargados()

func _verificar_todos_cargados():
	if _todos_cargaron_ya or _jugadores_esperados_carga.is_empty():
		return
	var listos := 0
	var total := _jugadores_esperados_carga.size()
	for pid in _jugadores_esperados_carga:
		if _jugadores_cargados.get(pid, false):
			listos += 1
	if multiplayer.has_multiplayer_peer():
		rpc_actualizar_progreso_carga.rpc(listos, total)
	else:
		carga_jugadores_progreso.emit(listos, total)
	if listos >= total:
		_todos_cargaron_ya = true
		if multiplayer.has_multiplayer_peer():
			rpc_todos_listos_para_jugar.rpc()
		else:
			todos_listos_para_jugar.emit()

@rpc("call_local", "reliable")
func rpc_actualizar_progreso_carga(listos: int, total: int):
	carga_jugadores_progreso.emit(listos, total)

@rpc("call_local", "reliable")
func rpc_todos_listos_para_jugar():
	_todos_cargaron_ya = true
	todos_listos_para_jugar.emit()
