extends Control

@onready var edit_nombre: LineEdit = $PanelPrincipal/Margin/VBox/HBoxPerfil/EditNombre
@onready var color_char: ColorRect = $PanelPrincipal/Margin/VBox/HBoxPerfil/ColorChar
@onready var lbl_personaje: Label = $PanelPrincipal/Margin/VBox/HBoxPerfil/LblPersonaje
@onready var btn_char_prev: Button = $PanelPrincipal/Margin/VBox/HBoxPerfil/BtnPrevChar
@onready var btn_char_next: Button = $PanelPrincipal/Margin/VBox/HBoxPerfil/BtnNextChar

@onready var edit_ip: LineEdit = $PanelPrincipal/Margin/VBox/HBoxRed/EditIP
@onready var btn_crear_sala: Button = $PanelPrincipal/Margin/VBox/HBoxRed/BtnCrearSala
@onready var btn_unirse: Button = $PanelPrincipal/Margin/VBox/HBoxRed/BtnUnirse
@onready var btn_desconectar: Button = $PanelPrincipal/Margin/VBox/HBoxRed/BtnDesconectar
@onready var lbl_estado_red: Label = $PanelPrincipal/Margin/VBox/LblEstadoRed

@onready var btn_modo: Button = $PanelPrincipal/Margin/VBox/HBoxOpciones/BtnModo
@onready var btn_escenario: Button = $PanelPrincipal/Margin/VBox/HBoxOpciones/BtnEscenario
@onready var lbl_desc_escenario: Label = $PanelPrincipal/Margin/VBox/LblDescEscenario
@onready var lbl_asientos: Label = $PanelPrincipal/Margin/VBox/PanelSala/Margin/LblAsientos
@onready var btn_add_bot: Button = $PanelPrincipal/Margin/VBox/HBoxBots/BtnAddBot
@onready var btn_rem_bot: Button = $PanelPrincipal/Margin/VBox/HBoxBots/BtnRemBot
@onready var btn_iniciar: Button = $PanelPrincipal/Margin/VBox/BtnIniciar

var _mesa_seleccionada: int = 0

func _ready():
	edit_nombre.text = Network.nombre_local
	edit_nombre.text_changed.connect(func(txt: String):
		Network.actualizar_perfil_local(txt, Network.personaje_local_idx)
	)
	btn_char_prev.pressed.connect(func():
		var idx := (Network.personaje_local_idx - 1 + Network.CATALOGO_PERSONAJES.size()) % Network.CATALOGO_PERSONAJES.size()
		Network.actualizar_perfil_local(edit_nombre.text, idx)
		_actualizar_perfil_ui()
	)
	btn_char_next.pressed.connect(func():
		var idx := (Network.personaje_local_idx + 1) % Network.CATALOGO_PERSONAJES.size()
		Network.actualizar_perfil_local(edit_nombre.text, idx)
		_actualizar_perfil_ui()
	)

	edit_ip.placeholder_text = "Código de sala (ej: K7M2P) o IP"
	btn_crear_sala.pressed.connect(func(): Network.crear_sala())
	btn_unirse.pressed.connect(func(): Network.unirse_a_sala(edit_ip.text.strip_edges()))
	btn_desconectar.pressed.connect(func():
		Network.desconectar()
		call_deferred("_asegurar_asiento_en_mesa")
	)

	var btn_copiar := Button.new()
	btn_copiar.name = "BtnCopiarCodigo"
	btn_copiar.text = "COPIAR CÓDIGO"
	btn_copiar.visible = false
	btn_copiar.pressed.connect(func():
		if Network.codigo_sala_actual != "":
			DisplayServer.clipboard_set(Network.codigo_sala_actual)
			lbl_estado_red.text = "Código copiado: %s" % Network.codigo_sala_actual
	)
	btn_crear_sala.get_parent().add_child(btn_copiar)

	btn_modo.pressed.connect(_on_btn_modo_pressed)
	btn_escenario.pressed.connect(_on_btn_escenario_pressed)

	var btn_graficos := Button.new()
	btn_graficos.name = "BtnGraficos"
	btn_graficos.custom_minimum_size = Vector2(240, 0)
	btn_graficos.text = "Gráficos: Optimizado (Sprites)" if Network.modo_graficos_ligero else "Gráficos: Completo (Chibis 3D)"
	btn_graficos.pressed.connect(func():
		Network.modo_graficos_ligero = not Network.modo_graficos_ligero
		btn_graficos.text = "Gráficos: Optimizado (Sprites)" if Network.modo_graficos_ligero else "Gráficos: Completo (Chibis 3D)"
	)
	btn_escenario.get_parent().add_child(btn_graficos)
	btn_add_bot.pressed.connect(func(): Network.solicitar_agregar_bot(_mesa_seleccionada))
	btn_rem_bot.pressed.connect(func(): Network.solicitar_quitar_bot(_mesa_seleccionada))
	btn_iniciar.pressed.connect(_on_btn_iniciar_pressed)

	Network.lista_jugadores_actualizada.connect(_refrescar_ui)
	Network.mesas_actualizadas.connect(_refrescar_ui)
	Network.conexion_estado_cambiado.connect(func(ok: bool, msg: String):
		lbl_estado_red.text = msg
		var btn_c = btn_crear_sala.get_parent().get_node_or_null("BtnCopiarCodigo")
		if btn_c:
			btn_c.visible = ok and Network.codigo_sala_actual != ""
		if ok or not Network.es_online:
			call_deferred("_asegurar_asiento_en_mesa")
	)

	_actualizar_perfil_ui()
	_asegurar_asiento_en_mesa()
	_refrescar_ui()

func _asegurar_asiento_en_mesa():
	var mi_info: Dictionary = Network.jugadores.get(Network.mi_id_red, {})
	var m_actual := int(mi_info.get("mesa_id", -1))
	if m_actual < 0:
		Network.solicitar_sentarse_en_mesa(_mesa_seleccionada)
	else:
		_mesa_seleccionada = m_actual

func _actualizar_perfil_ui():
	var c: Dictionary = Network.CATALOGO_PERSONAJES[Network.personaje_local_idx]
	lbl_personaje.text = str(c["nombre"])
	color_char.color = c["color_primario"]

func _on_btn_modo_pressed():
	var siguiente := 2 if _mesa_seleccionada != 2 else 0
	_mesa_seleccionada = siguiente
	var mi_info: Dictionary = Network.jugadores.get(Network.mi_id_red, {})
	if int(mi_info.get("mesa_id", -1)) != _mesa_seleccionada:
		Network.solicitar_sentarse_en_mesa(_mesa_seleccionada)

func _on_btn_escenario_pressed():
	if not Network.mesas.has(_mesa_seleccionada):
		return
	var actual := str(Network.mesas[_mesa_seleccionada].get("escenario", "SPICA"))
	var sig := "AGUAS_TURBIAS" if actual == "SPICA" else "SPICA"
	Network.solicitar_cambiar_escenario(_mesa_seleccionada, sig)

func _on_btn_iniciar_pressed():
	if not Network.mesas.has(_mesa_seleccionada):
		return
	var m: Dictionary = Network.mesas[_mesa_seleccionada]
	var total := _contar_ocupados(m)
	if total < 2:
		return

	if not Network.es_online:
		Network.solicitar_marcar_listo(true)
		Network.solicitar_iniciar_mesa(_mesa_seleccionada)
		return

	var yo_listo := bool(Network.jugadores.get(Network.mi_id_red, {}).get("listo", false))
	Network.solicitar_marcar_listo(not yo_listo)

func _contar_ocupados(m: Dictionary) -> int:
	var n := 0
	for occ in m.get("asientos", []):
		if occ != -1 and Network.jugadores.has(occ):
			n += 1
	return n

func _refrescar_ui():
	var mi_info: Dictionary = Network.jugadores.get(Network.mi_id_red, {})
	var m_mi := int(mi_info.get("mesa_id", -1))
	if m_mi >= 0:
		_mesa_seleccionada = m_mi

	var m: Dictionary = Network.mesas.get(_mesa_seleccionada, {})
	if m.is_empty():
		return

	var modo := str(m.get("modo", "1V1"))
	btn_modo.text = "Modo: 4 Jugadores (Todos contra Todos)" if modo == "4P" else "Modo: 1v1 (2 Jugadores)"

	var esc := str(m.get("escenario", "SPICA"))
	if esc == "AGUAS_TURBIAS":
		btn_escenario.text = "Escenario: Muelle de Aguas Turbias"
		lbl_desc_escenario.text = "Escopeta Destino  |  Objeto unico: Arpon de Aguas Turbias  |  Ejecucion de Pyke (<2 vidas)"
	else:
		btn_escenario.text = "Escenario: Habitacion Equipo Spica"
		lbl_desc_escenario.text = "Escopeta Academia Tracen  |  Objeto unico: Herradura de la Suerte (Escudo)"

	var es_host := Network.es_autoridad_lobby()
	btn_escenario.disabled = not es_host
	btn_add_bot.disabled = not es_host
	btn_rem_bot.disabled = not es_host

	var lineas: Array[String] = []
	var ocupados := 0
	var listos := 0
	for occ in m.get("asientos", []):
		if occ != -1 and Network.jugadores.has(occ):
			var j: Dictionary = Network.jugadores[occ]
			var listo := bool(j.get("listo", false))
			var c_nom := str(Network.CATALOGO_PERSONAJES[int(j.get("personaje_idx", 0))]["nombre"])
			var tag := "[LISTO]" if listo else "[ESPERANDO]"
			lineas.append("- %s (%s)  %s" % [j["nombre"], c_nom, tag])
			ocupados += 1
			if listo:
				listos += 1
		else:
			lineas.append("- (Espacio libre)")
	lbl_asientos.text = "\n".join(lineas)

	var yo_listo := bool(mi_info.get("listo", false))
	if not Network.es_online:
		btn_iniciar.text = "INICIAR PARTIDA"
		btn_iniciar.disabled = (ocupados < 2)
	else:
		btn_iniciar.text = "CANCELAR LISTO" if yo_listo else "MARCAR LISTO"
		btn_iniciar.disabled = (ocupados < 2)
		if es_host and ocupados >= 2 and listos == ocupados and not bool(m.get("en_juego", false)):
			Network.solicitar_iniciar_mesa(_mesa_seleccionada)
