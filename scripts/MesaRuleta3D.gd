extends Node3D

@onready var camara: Camera3D = $Camera3D
@onready var pivote_arma: Node3D = $MesaCentral/PivoteArma
@onready var boca_arma: Marker3D = $MesaCentral/PivoteArma/BocaArma
@onready var contenedor_jugadores: Node3D = $ContenedorJugadores
@onready var contenedor_cargas: Node3D = $MesaCentral/ContenedorCargas
@onready var contenedor_objetos_mesa: Node3D = $MesaCentral/ContenedorObjetosMesa
@onready var contenedor_tapete_lineas: Node3D = $MesaCentral/ContenedorTapeteLineas
@onready var contenedor_particulas: Node3D = $ContenedorParticulas
@onready var marcador_vidas_3d: Label3D = $MesaCentral/MarcadorVidas/LabelVidas3D
var habitacion_spica: Node3D = null
@onready var world_env_mesa: WorldEnvironment = $WorldEnvironment
@onready var dir_light_mesa: DirectionalLight3D = $DirectionalLight3D
@onready var luz_mesa_nodo: OmniLight3D = $LuzMesa

# HUD mínimo y limpio (estilo diegético)
@onready var lbl_turno_top: Label = $HUD/LblTurnoTop
@onready var lbl_sub_top: Label = $HUD/LblSubTop
@onready var lbl_obj_titulo: Label = $HUD/LblObjTitulo
@onready var lbl_obj_desc: Label = $HUD/LblObjDesc
@onready var hbox_objetivos: HBoxContainer = $HUD/HBoxObjetivos
@onready var hbox_confirmar_obj: HBoxContainer = $HUD/HBoxConfirmarObjeto
@onready var btn_usar_obj: Button = $HUD/HBoxConfirmarObjeto/BtnUsarObjeto
@onready var btn_cancelar_obj: Button = $HUD/HBoxConfirmarObjeto/BtnCancelarObjeto
@onready var panel_fin: PanelContainer = $HUD/PanelFin
@onready var lbl_ganador: Label = $HUD/PanelFin/VBox/LblGanador
@onready var btn_volver_lobby: Button = $HUD/PanelFin/VBox/BtnVolverLobby
@onready var cortina_despertar: ColorRect = $HUD/CortinaDespertar
@onready var flash_disparo: ColorRect = $HUD/FlashDisparo

const ESCENA_CHIBI = preload("res://escenas/personaje_chibi_3d.tscn")
const ESCOPETA_3D_SCRIPT = preload("res://scripts/EscopetaTematica3D.gd")
const ESCOPETA_DESTINO_SCRIPT = preload("res://scripts/EscopetaDestino3D.gd")
const OBJETOS_3D_SCRIPT = preload("res://scripts/ObjetosUsables3D.gd")
const RUEDA_GESTOS_SCRIPT = preload("res://scripts/RuedaGestosUI.gd")
const MENU_PAUSA_SCRIPT = preload("res://scripts/MenuPausaUI.gd")

const SFX_CATALOGO := {
	"disparo_cargado": "res://assets/sfx/disparo_cargado.ogg",
	"disparo_vacio": "res://assets/sfx/disparo_vacio.ogg",
	"bala_cargar": "res://assets/sfx/bala_cargar.ogg",
	"recarga": "res://assets/sfx/recarga_escopeta.mp3",
	"casquillo": "res://assets/sfx/casquillo_cae.ogg",
	"colocar": "res://assets/sfx/objeto_colocar.wav",
	"LUPA": "res://assets/sfx/lupa_cristal.ogg",
	"PRESION": "res://assets/sfx/presion_acoplar.ogg",
	"ZANAHORIA": "res://assets/sfx/zanahoria_comer.ogg",
	"REFRESCO": "res://assets/sfx/refresco_abrir.ogg",
	"SALTAR": "res://assets/sfx/cadenas.ogg",
	"TELEFONO": "res://assets/sfx/telefono_tomar.ogg",
	"TELEFONO_COLGAR": "res://assets/sfx/telefono_colgar.ogg",
	"INVERSOR": "res://assets/sfx/inversor_dj.ogg",
	"HERRADURA": "res://assets/sfx/herradura_escudo.ogg",
	"ARPON": "res://assets/sfx/arpon_marcar.wav",
}

var _cache_sfx: Dictionary = {}
var _mesh_part_disparo: SphereMesh = null
var _mat_part_cargada: StandardMaterial3D = null
var _mat_part_amarilla: StandardMaterial3D = null
var _mesh_part_humo: SphereMesh = null
var _mat_part_humo: StandardMaterial3D = null
var _luz_disparo_reusable: OmniLight3D = null
var _tablas_vidas_3d: Dictionary = {} # pid -> Array[MeshInstance3D] (pips de vida)
var _mat_vida_activa: StandardMaterial3D = null
var _mat_vida_perdida: StandardMaterial3D = null
var _pool_part_cargada: CPUParticles3D = null
var _pool_part_amarilla: CPUParticles3D = null
var _pool_part_humo: CPUParticles3D = null
var _capa_carga: CanvasLayer = null
var _barra_carga: ProgressBar = null
var _lbl_carga_estado: Label = null

func _precargar_sfx():
	for k in SFX_CATALOGO.keys():
		var ruta: String = SFX_CATALOGO[k]
		if ResourceLoader.exists(ruta):
			_cache_sfx[k] = load(ruta) as AudioStream

func _reproducir_sfx(clave: String, pitch_min: float = 0.94, pitch_max: float = 1.06, vol_db: float = 0.0):
	var stream: AudioStream = _cache_sfx.get(clave)
	if not stream:
		var ruta: String = SFX_CATALOGO.get(clave, "")
		if ruta == "" or not ResourceLoader.exists(ruta):
			return
		stream = load(ruta) as AudioStream
		if stream:
			_cache_sfx[clave] = stream
	if not stream:
		return
	var asp := AudioStreamPlayer.new()
	asp.stream = stream
	asp.pitch_scale = randf_range(pitch_min, pitch_max)
	asp.volume_db = vol_db
	if AudioServer.get_bus_index("SFX") >= 0: asp.bus = "SFX"
	add_child(asp)
	asp.finished.connect(asp.queue_free)
	asp.play()
const MAX_VIDAS: int = 5
const VIDAS_INICIALES: int = 5
const TOTAL_SLOTS: int = 8

const INFO_OBJETOS = {
	"LUPA": {"titulo": "BOLA DE ADIVINACION", "desc": "REVELA EN SU INTERIOR SI LA BALA ACTUAL ESTA CARGADA", "color": Color(0.35, 0.85, 1.0)},
	"PRESION": {"titulo": "AMPLIFICADOR DE CANON", "desc": "SE ACOPLA AL CANON PARA QUE EL PROXIMO DISPARO QUITE 2 VIDAS", "color": Color(1.0, 0.35, 0.35)},
	"ZANAHORIA": {"titulo": "PASTEL DE ZANAHORIA", "desc": "RECUPERA +1 VIDA CON ENERGIA DE ACADEMIA", "color": Color(1.0, 0.62, 0.18)},
	"REFRESCO": {"titulo": "BOTELLA DE REFRESCO", "desc": "EXPULSA LA BALA ACTUAL MOSTRANDO CUAL ERA SIN DISPARAR", "color": Color(0.30, 0.92, 0.55)},
	"SALTAR": {"titulo": "CADENAS DE RETENCION", "desc": "INMOVILIZA LAS MANOS DEL RIVAL IMPIDIENDOLE ACTUAR 2 TURNOS", "color": Color(0.88, 0.48, 1.0)},
	"TELEFONO": {"titulo": "TELEFONO SECRETO", "desc": "REVELA UNA BALA ALEATORIA DE LAS QUE QUEDAN EN LA RECAMARA", "color": Color(0.28, 0.90, 0.92)},
	"INVERSOR": {"titulo": "INVERSOR DE POLARIDAD", "desc": "GIRA LOS PLATOS PARA CAMBIAR LA POLARIDAD DE LA BALA ACTUAL", "color": Color(0.68, 0.42, 1.0)},
	"HERRADURA": {"titulo": "HERRADURA DE LA SUERTE", "desc": "OTORGA UN ESCUDO QUE BLOQUEA POR COMPLETO EL PROXIMO DISPARO CARGADO", "color": Color(1.0, 0.84, 0.25)},
	"ARPON": {"titulo": "ARPON DE AGUAS TURBIAS", "desc": "MARCA AL RIVAL CON LA X DE PYKE: EL PROXIMO DISPARO CARGADO HACE +1 DE DANO", "color": Color(0.16, 0.94, 0.68)}
}

var escenario_actual: String = "SPICA"

var participantes: Array = []
var estado_jugadores: Dictionary = {} # id -> {nombre, personaje_idx, es_bot, vidas, slots: Array[String], pendientes: Array[String], saltado: bool}
var avatares: Dictionary = {}
var labels_objetivo_avatar: Dictionary = {}
var posiciones_asientos: Dictionary = {}
var posiciones_slots_mesa: Dictionary = {} # pid -> Array[Vector3] (8 slots)
var posiciones_bandeja_cargas: Array[Vector3] = []

var orden_turnos: Array[int] = []
var idx_turno: int = 0
var ronda_actual: int = 1
var recamara: Array[String] = []
var multiplicador_dano: int = 1
var partida_terminada: bool = false
var esperando_animacion: bool = false
var ia_sabe_carga_actual: String = ""

# Cámara 1ª persona y selección 3D
var modo_juego: String = "1V1"
var mi_id_asiento: int = 1
var modo_espectador: bool = false
var camara_bloqueada_disparo: bool = false
var yaw_base_camara: float = 0.0
var yaw_offset: float = 0.0
var pitch_offset: float = -0.34
var arma_seleccionada: bool = false
var slot_seleccionado: int = -1
var nodo_hover_actual: Node3D = null
var nodos_interactivos_3d: Array[Dictionary] = []
var _cuerpos_eliminados: Array[Dictionary] = []
var _rueda_gestos: Control = null
var _menu_pausa: Control = null
var _gesto_seq: Dictionary = {}
var _senalar_restante_local: float = 0.0
var _senalar_sync_acc: float = 0.0

const TIEMPO_LIMITE_TURNO: float = 20.0
var _tiempo_turno_restante: float = -1.0
var _turno_timeout_disparado: bool = false
var _lbl_timer_turno: Label = null
var _lbl_telefono_aviso: Label = null
var _btn_gestos_hud: Button = null
var _btn_pausa_hud: Button = null
var _es_tactil: bool = false

const OBJETOS_CON_OBJETIVO := ["SALTAR", "ARPON"]

func _ready():
	if OS.has_feature("web") or OS.has_feature("android") or OS.has_feature("ios"):
		get_viewport().scaling_3d_scale = 0.80
		get_viewport().msaa_3d = Viewport.MSAA_DISABLED
	panel_fin.visible = false
	hbox_objetivos.visible = false
	hbox_confirmar_obj.visible = false

	btn_volver_lobby.pressed.connect(func(): Network.finalizar_partida_volver_lobby())
	btn_usar_obj.pressed.connect(_on_btn_usar_objeto_pressed)
	btn_cancelar_obj.pressed.connect(_on_btn_cancelar_objeto_pressed)
	_configurar_ui_confirmacion_objetos()

	_rueda_gestos = RUEDA_GESTOS_SCRIPT.new()
	$HUD.add_child(_rueda_gestos)
	_rueda_gestos.gesto_seleccionado.connect(_enviar_gesto_jugador)
	_rueda_gestos.expresion_seleccionada.connect(_enviar_expresion_jugador)

	MENU_PAUSA_SCRIPT.asegurar_buses_audio()
	_menu_pausa = MENU_PAUSA_SCRIPT.new()
	$HUD.add_child(_menu_pausa)

	_lbl_timer_turno = Label.new()
	_lbl_timer_turno.name = "LblTimerTurno"
	_lbl_timer_turno.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_lbl_timer_turno.offset_top = 86.0
	_lbl_timer_turno.offset_bottom = 114.0
	_lbl_timer_turno.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_timer_turno.add_theme_font_size_override("font_size", 20)
	_lbl_timer_turno.add_theme_constant_override("outline_size", 5)
	_lbl_timer_turno.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_lbl_timer_turno.visible = false
	$HUD.add_child(_lbl_timer_turno)

	_lbl_telefono_aviso = Label.new()
	_lbl_telefono_aviso.name = "LblTelefonoAviso"
	_lbl_telefono_aviso.set_anchors_preset(Control.PRESET_HCENTER_WIDE)
	_lbl_telefono_aviso.anchor_top = 0.62
	_lbl_telefono_aviso.anchor_bottom = 0.62
	_lbl_telefono_aviso.offset_top = -30.0
	_lbl_telefono_aviso.offset_bottom = 30.0
	_lbl_telefono_aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_telefono_aviso.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl_telefono_aviso.add_theme_font_size_override("font_size", 40)
	_lbl_telefono_aviso.add_theme_constant_override("outline_size", 8)
	_lbl_telefono_aviso.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
	_lbl_telefono_aviso.visible = false
	$HUD.add_child(_lbl_telefono_aviso)

	_es_tactil = DisplayServer.is_touchscreen_available() or OS.has_feature("android") or OS.has_feature("ios")
	_crear_botones_tactiles_hud()

	_inicializar_secuencia_carga()

func _crear_botones_tactiles_hud():
	var hbox_top_der := HBoxContainer.new()
	hbox_top_der.name = "HBoxControlesRapidos"
	hbox_top_der.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	hbox_top_der.anchor_left = 1.0
	hbox_top_der.anchor_right = 1.0
	hbox_top_der.anchor_top = 0.0
	hbox_top_der.anchor_bottom = 0.0
	hbox_top_der.offset_left = -210.0
	hbox_top_der.offset_right = -14.0
	hbox_top_der.offset_top = 14.0
	hbox_top_der.offset_bottom = 54.0
	hbox_top_der.add_theme_constant_override("separation", 8)
	$HUD.add_child(hbox_top_der)

	_btn_gestos_hud = Button.new()
	_btn_gestos_hud.text = "GESTOS"
	_btn_gestos_hud.custom_minimum_size = Vector2(92, 38)
	_btn_gestos_hud.pressed.connect(func():
		if not partida_terminada and not modo_espectador and _rueda_gestos:
			_rueda_gestos.alternar()
	)
	hbox_top_der.add_child(_btn_gestos_hud)

	_btn_pausa_hud = Button.new()
	_btn_pausa_hud.text = "AUDIO"
	_btn_pausa_hud.custom_minimum_size = Vector2(92, 38)
	_btn_pausa_hud.pressed.connect(func():
		if _rueda_gestos and _rueda_gestos.visible:
			_rueda_gestos.cerrar()
		if _menu_pausa:
			_menu_pausa.alternar()
	)
	hbox_top_der.add_child(_btn_pausa_hud)

func _crear_pantalla_carga():
	_capa_carga = CanvasLayer.new()
	_capa_carga.layer = 100
	add_child(_capa_carga)

	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.03, 0.04, 0.06, 1.0)
	_capa_carga.add_child(bg)

	if ResourceLoader.exists("res://assets/ui/boot_splash.png"):
		var tex_bg := TextureRect.new()
		tex_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tex_bg.texture = load("res://assets/ui/boot_splash.png") as Texture2D
		tex_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tex_bg.modulate = Color(1.0, 1.0, 1.0, 0.24)
		_capa_carga.add_child(tex_bg)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(460, 140)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -230.0
	panel.offset_right = 230.0
	panel.offset_top = -70.0
	panel.offset_bottom = 70.0
	_capa_carga.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	panel.add_child(margin)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	margin.add_child(vb)

	var lbl_tit := Label.new()
	lbl_tit.text = "CARGANDO PARTIDA..."
	lbl_tit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_tit.add_theme_font_size_override("font_size", 22)
	vb.add_child(lbl_tit)

	_barra_carga = ProgressBar.new()
	_barra_carga.min_value = 0.0
	_barra_carga.max_value = 100.0
	_barra_carga.value = 0.0
	_barra_carga.custom_minimum_size = Vector2(0, 26)
	vb.add_child(_barra_carga)

	_lbl_carga_estado = Label.new()
	_lbl_carga_estado.text = "Iniciando..."
	_lbl_carga_estado.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_carga_estado.modulate = Color(0.82, 0.90, 0.98)
	vb.add_child(_lbl_carga_estado)

func _actualizar_progreso_carga(pct: float, texto: String):
	if _barra_carga:
		_barra_carga.value = pct
	if _lbl_carga_estado:
		_lbl_carga_estado.text = texto

func _inicializar_secuencia_carga():
	esperando_animacion = true
	_crear_pantalla_carga()
	_actualizar_progreso_carga(5.0, "Precargando efectos de sonido...")
	await get_tree().process_frame

	_precargar_sfx()
	_actualizar_progreso_carga(18.0, "Cargando escenario...")
	await get_tree().process_frame

	_cargar_escenario_actual()
	await get_tree().process_frame

	_actualizar_progreso_carga(30.0, "Preparando participantes...")
	_cargar_participantes()
	await _colocar_participantes_en_mesa()

	_actualizar_progreso_carga(72.0, "Preparando escopeta y mesa...")
	_construir_arma_festiva()
	_construir_tapete_y_slots()
	_construir_tablas_vidas_por_jugador()
	_configurar_camara_primera_persona()
	_actualizar_marcador_vidas_3d()
	await get_tree().process_frame

	_actualizar_progreso_carga(82.0, "Precalentando objetos y efectos...")
	await _precalentar_particulas_y_shaders()

	if multiplayer.has_multiplayer_peer():
		_actualizar_progreso_carga(95.0, "Esperando a los demás jugadores...")
		var cb_prog := func(listos: int, total: int):
			_actualizar_progreso_carga(95.0, "Esperando a los demás jugadores (%d/%d)..." % [listos, total])
		Network.carga_jugadores_progreso.connect(cb_prog)
		Network.notificar_escena_mesa_cargada()
		if not Network.estan_todos_listos():
			await Network.todos_listos_para_jugar
		if Network.carga_jugadores_progreso.is_connected(cb_prog):
			Network.carga_jugadores_progreso.disconnect(cb_prog)

	_actualizar_progreso_carga(100.0, "¡Listo!")
	await get_tree().process_frame
	_limpiar_texto_inferior()

	if is_instance_valid(_capa_carga):
		_capa_carga.queue_free()
		_capa_carga = null

	if Network.despertar_desde_secuestro:
		Network.despertar_desde_secuestro = false
		await _secuencia_despertar_spica()
	else:
		cortina_despertar.visible = false
		esperando_animacion = false

	if Network.es_autoridad_lobby():
		_iniciar_nueva_ronda_host()

func _precalentar_particulas_y_shaders():
	_mesh_part_disparo = SphereMesh.new()
	_mesh_part_disparo.radius = 0.08
	_mesh_part_disparo.height = 0.16
	_mat_part_cargada = StandardMaterial3D.new()
	_mat_part_cargada.albedo_color = Color(0.92, 0.22, 0.25)
	_mat_part_amarilla = StandardMaterial3D.new()
	_mat_part_amarilla.albedo_color = Color(1.0, 0.85, 0.25)

	_mesh_part_humo = SphereMesh.new()
	_mesh_part_humo.radius = 0.055
	_mesh_part_humo.height = 0.11
	_mat_part_humo = StandardMaterial3D.new()
	_mat_part_humo.albedo_color = Color(0.84, 0.84, 0.86, 0.45)
	_mat_part_humo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mesh_part_humo.material = _mat_part_humo

	# Pool reutilizable de partículas de disparo y humo (0 instanciaciones al disparar)
	var sm_carg := _mesh_part_disparo.duplicate() as SphereMesh
	sm_carg.material = _mat_part_cargada
	_pool_part_cargada = CPUParticles3D.new()
	_pool_part_cargada.position = Vector3(0, -40, 0)
	_pool_part_cargada.amount = 32
	_pool_part_cargada.lifetime = 0.75
	_pool_part_cargada.one_shot = true
	_pool_part_cargada.explosiveness = 0.92
	_pool_part_cargada.spread = 24.0
	_pool_part_cargada.initial_velocity_min = 4.5
	_pool_part_cargada.initial_velocity_max = 8.5
	_pool_part_cargada.mesh = sm_carg
	contenedor_particulas.add_child(_pool_part_cargada)
	_pool_part_cargada.emitting = true

	var sm_amar := _mesh_part_disparo.duplicate() as SphereMesh
	sm_amar.material = _mat_part_amarilla
	_pool_part_amarilla = CPUParticles3D.new()
	_pool_part_amarilla.position = Vector3(0, -40, 0)
	_pool_part_amarilla.amount = 32
	_pool_part_amarilla.lifetime = 0.75
	_pool_part_amarilla.one_shot = true
	_pool_part_amarilla.explosiveness = 0.92
	_pool_part_amarilla.spread = 24.0
	_pool_part_amarilla.initial_velocity_min = 4.5
	_pool_part_amarilla.initial_velocity_max = 8.5
	_pool_part_amarilla.mesh = sm_amar
	contenedor_particulas.add_child(_pool_part_amarilla)
	_pool_part_amarilla.emitting = true

	_pool_part_humo = CPUParticles3D.new()
	_pool_part_humo.position = Vector3(0, -40, 0)
	_pool_part_humo.amount = 16
	_pool_part_humo.lifetime = 0.70
	_pool_part_humo.one_shot = true
	_pool_part_humo.explosiveness = 0.7
	_pool_part_humo.spread = 28.0
	_pool_part_humo.initial_velocity_min = 0.5
	_pool_part_humo.initial_velocity_max = 1.2
	_pool_part_humo.gravity = Vector3(0, 0.75, 0)
	_pool_part_humo.mesh = _mesh_part_humo
	contenedor_particulas.add_child(_pool_part_humo)
	_pool_part_humo.emitting = true

	_luz_disparo_reusable = OmniLight3D.new()
	_luz_disparo_reusable.light_color = Color(1.0, 0.88, 0.55)
	_luz_disparo_reusable.light_energy = 0.0
	_luz_disparo_reusable.omni_range = 10.5
	contenedor_particulas.add_child(_luz_disparo_reusable)
	await get_tree().process_frame

	# Precalentar todos los objetos usables uno por uno para evitar tirones en Ronda 2+
	var tipos_pre := ["LUPA", "PRESION", "ZANAHORIA", "REFRESCO", "SALTAR", "TELEFONO", "INVERSOR", "HERRADURA", "ARPON"]
	for idx_o in range(tipos_pre.size()):
		var obj_pre := OBJETOS_3D_SCRIPT.crear_objeto(tipos_pre[idx_o])
		obj_pre.position = Vector3(0, -35, 0)
		obj_pre.scale = Vector3.ONE * 0.05
		contenedor_particulas.add_child(obj_pre)
		_actualizar_progreso_carga(85.0 + float(idx_o + 1), "Precalentando objetos (%d/%d)..." % [idx_o + 1, tipos_pre.size()])
		await get_tree().process_frame
		obj_pre.queue_free()

func _iniciar_con_despertar():
	await _secuencia_despertar_spica()
	if Network.es_autoridad_lobby():
		_iniciar_nueva_ronda_host()

func _secuencia_despertar_spica():
	esperando_animacion = true
	cortina_despertar.visible = true
	cortina_despertar.color = Color(0, 0, 0, 1.0)
	lbl_turno_top.text = "..."
	lbl_sub_top.text = "¿DONDE ESTAMOS...?"

	for av in avatares.values():
		if is_instance_valid(av):
			av.establecer_expresion("sorpresa")

	# Abrir los ojos lentamente con parpadeo suave
	var tw := create_tween()
	tw.tween_property(cortina_despertar, "color:a", 0.42, 0.65).set_trans(Tween.TRANS_SINE)
	tw.tween_property(cortina_despertar, "color:a", 0.78, 0.22).set_trans(Tween.TRANS_SINE)
	tw.tween_property(cortina_despertar, "color:a", 0.0, 0.90).set_trans(Tween.TRANS_SINE)
	await tw.finished
	cortina_despertar.visible = false

	# Voltear a los alrededores para ver la habitación del Equipo Spica
	var tw_cam := create_tween()
	tw_cam.tween_method(func(y: float):
		yaw_offset = y
		pitch_offset = -0.10
		_aplicar_rotacion_camara()
	, 0.0, 0.95, 0.75).set_trans(Tween.TRANS_SINE)
	tw_cam.tween_method(func(y: float):
		yaw_offset = y
		pitch_offset = -0.10
		_aplicar_rotacion_camara()
	, 0.95, -0.95, 1.15).set_trans(Tween.TRANS_SINE)
	tw_cam.tween_method(func(t_v: float):
		yaw_offset = lerpf(-0.95, 0.0, t_v)
		pitch_offset = lerpf(-0.10, -0.34, t_v)
		_aplicar_rotacion_camara()
	, 0.0, 1.0, 0.70).set_trans(Tween.TRANS_SINE)
	await tw_cam.finished

	for av in avatares.values():
		if is_instance_valid(av):
			av.establecer_expresion("normal")
	esperando_animacion = false
	camara_bloqueada_disparo = false

func _cargar_escenario_actual():
	escenario_actual = str(Network.partida_actual.get("escenario", "SPICA"))
	if is_instance_valid(habitacion_spica):
		habitacion_spica.queue_free()
		habitacion_spica = null

	if escenario_actual == "AGUAS_TURBIAS":
		var escena_muelle := load("res://escenas/muelle_aguas_turbias.tscn") as PackedScene
		if escena_muelle:
			var muelle := escena_muelle.instantiate()
			add_child(muelle)
			habitacion_spica = muelle
		var borde_mi := get_node_or_null("MesaCentral/BordeMadera") as MeshInstance3D
		if borde_mi:
			var mb := StandardMaterial3D.new()
			mb.albedo_color = Color(0.22, 0.14, 0.09)
			mb.roughness = 0.72
			borde_mi.material_override = mb
		var tapete_mi := get_node_or_null("MesaCentral/TapeteVerde") as MeshInstance3D
		if tapete_mi:
			var mt := StandardMaterial3D.new()
			mt.albedo_color = Color(0.11, 0.24, 0.20)
			mt.roughness = 0.88
			tapete_mi.material_override = mt
		if is_instance_valid(habitacion_spica) and habitacion_spica.has_method("establecer_fase_iluminacion"):
			habitacion_spica.establecer_fase_iluminacion(0, world_env_mesa, dir_light_mesa, luz_mesa_nodo, false)
	else:
		var escena_spica := load("res://escenas/habitacion_spica.tscn") as PackedScene
		if escena_spica:
			var spica := escena_spica.instantiate()
			add_child(spica)
			habitacion_spica = spica
		if is_instance_valid(habitacion_spica) and habitacion_spica.has_method("establecer_fase_iluminacion"):
			habitacion_spica.establecer_fase_iluminacion(0, world_env_mesa, dir_light_mesa, luz_mesa_nodo, false)

func _cargar_participantes():
	var cfg = Network.partida_actual
	modo_juego = str(cfg.get("modo", "1V1"))
	participantes = cfg.get("participantes", [])
	if participantes.is_empty():
		modo_juego = "1V1"
		participantes = [
			{"id": 1, "nombre": "Oguri Cap", "personaje_idx": 0, "es_bot": false},
			{"id": 9001, "nombre": "Gold Ship (Bot)", "personaje_idx": 1, "es_bot": true}
		]

	if participantes.size() > 2:
		modo_juego = "4P"

	orden_turnos.clear()
	estado_jugadores.clear()
	for p in participantes:
		var pid = int(p["id"])
		orden_turnos.append(pid)
		var slots_vacios: Array = []
		slots_vacios.resize(TOTAL_SLOTS)
		slots_vacios.fill("")
		estado_jugadores[pid] = {
			"nombre": p["nombre"],
			"personaje_idx": int(p["personaje_idx"]),
			"es_bot": bool(p["es_bot"]),
			"vidas": VIDAS_INICIALES,
			"slots": slots_vacios,
			"pendientes": [],
			"turnos_bloqueados": 0,
			"escudo_herradura": false,
			"marcado_pyke": false
		}

	mi_id_asiento = Network.mi_id_red if estado_jugadores.has(Network.mi_id_red) else orden_turnos[0]

func _construir_arma_festiva():
	for c in pivote_arma.get_children():
		if c != boca_arma:
			c.queue_free()

	var escopeta = ESCOPETA_DESTINO_SCRIPT.new() if escenario_actual == "AGUAS_TURBIAS" else ESCOPETA_3D_SCRIPT.new()
	escopeta.name = "EscopetaTematica"
	pivote_arma.add_child(escopeta)
	if boca_arma:
		boca_arma.position = Vector3(0, 0.046, 0.73)

func _colocar_participantes_en_mesa():
	for c in contenedor_jugadores.get_children():
		c.queue_free()
	avatares.clear()
	labels_objetivo_avatar.clear()
	posiciones_asientos.clear()

	var n = orden_turnos.size()
	var dist_asiento := 1.72
	for i in range(n):
		var pid = orden_turnos[i]
		var ang: float = (PI * 0.5) if i == 0 else (-PI * 0.5)
		if n > 2:
			ang = (PI * 0.5) + (TAU / float(n)) * float(i)
		var pos := Vector3(cos(ang) * dist_asiento, 0.80, sin(ang) * dist_asiento)
		var rot_y := atan2(-pos.x, -pos.z)
		posiciones_asientos[pid] = {"pos": pos, "rot_y": rot_y}
		if pid == mi_id_asiento or pid == Network.mi_id_red:
			continue

		var av = ESCENA_CHIBI.instantiate()
		if not Network.modo_graficos_ligero:
			av.set_script(load("res://scripts/PersonajeChibi3D_Full.gd"))
		av.name = "Chibi_%d" % pid
		contenedor_jugadores.add_child(av)
		av.position = pos
		var info = estado_jugadores[pid]
		av.configurar(pid, info["nombre"], info["personaje_idx"], false)
		av.modelo_raiz.rotation.y = rot_y
		av.establecer_sentado(true)
		if av.label_nombre:
			av.label_nombre.visible = false
		var lbl_nom := Label3D.new()
		lbl_nom.name = "NombreObjetivo"
		lbl_nom.text = info["nombre"]
		lbl_nom.position = Vector3(0, 0.72, 0)
		lbl_nom.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl_nom.no_depth_test = true
		lbl_nom.font_size = 34
		lbl_nom.outline_size = 8
		lbl_nom.modulate = Color(1.0, 0.96, 0.78)
		lbl_nom.visible = false
		av.add_child(lbl_nom)
		labels_objetivo_avatar[pid] = lbl_nom
		avatares[pid] = av
		_actualizar_progreso_carga(30.0 + (float(i + 1) / maxf(1.0, float(n))) * 40.0, "Cargando a %s..." % info["nombre"])
		await get_tree().process_frame

	_actualizar_etiquetas_3d()

func _construir_tapete_y_slots():
	for c in contenedor_tapete_lineas.get_children():
		c.queue_free()
	posiciones_slots_mesa.clear()
	posiciones_bandeja_cargas.clear()

	var mat_linea := StandardMaterial3D.new()
	mat_linea.albedo_color = Color(0.86, 0.92, 0.86, 0.65)
	mat_linea.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_linea.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	# 1. Bandeja de 8 ranuras para las cargas al lado derecho del centro
	var mat_bandeja := StandardMaterial3D.new()
	mat_bandeja.albedo_color = Color(0.22, 0.18, 0.16)
	var base_bandeja := MeshInstance3D.new()
	var m_band := BoxMesh.new()
	m_band.size = Vector3(0.92, 0.025, 0.24)
	base_bandeja.mesh = m_band
	base_bandeja.position = Vector3(0.68, 0.99, 0.02)
	base_bandeja.material_override = mat_bandeja
	contenedor_tapete_lineas.add_child(base_bandeja)

	for i in range(8):
		var rx = 0.68 + (float(i) - 3.5) * 0.105
		var p_ranura = Vector3(rx, 1.03, 0.02)
		posiciones_bandeja_cargas.append(p_ranura)
		_crear_marco_cuadro_tapete(Vector3(rx, 1.005, 0.02), 0.085, 0.18, 0.0, mat_linea)

	# 2. 8 Slots por jugador (4 a su izquierda y 4 a su derecha en cuadrícula 2x2)
	for pid in orden_turnos:
		var pos_asiento: Vector3 = posiciones_asientos[pid]["pos"]
		var dir_centro := Vector3(-pos_asiento.x, 0, -pos_asiento.z).normalized()
		var dir_lat := Vector3(-dir_centro.z, 0, dir_centro.x).normalized()
		var yaw_slot := atan2(dir_centro.x, dir_centro.z)

		var lista_slots: Array[Vector3] = []
		for lado in [-1.0, 1.0]:
			for fila in range(2):
				for col in range(2):
					var dist_adelante: float = 0.82 + float(fila) * 0.23
					var dist_lateral: float = float(lado) * (0.42 + float(col) * 0.23)
					var p_slot: Vector3 = Vector3(pos_asiento.x, 0.0, pos_asiento.z) + dir_centro * dist_adelante + dir_lat * dist_lateral
					p_slot.y = 0.99
					lista_slots.append(p_slot)
					_crear_marco_cuadro_tapete(p_slot, 0.19, 0.19, yaw_slot, mat_linea)
		posiciones_slots_mesa[pid] = lista_slots

func _crear_marco_cuadro_tapete(centro: Vector3, ancho: float, largo: float, yaw: float, mat: Material):
	var nodo := Node3D.new()
	nodo.position = centro
	nodo.rotation.y = yaw
	contenedor_tapete_lineas.add_child(nodo)

	var grosor := 0.014
	var lados = [
		{"pos": Vector3(0, 0, -largo * 0.5), "size": Vector3(ancho, 0.005, grosor)},
		{"pos": Vector3(0, 0, largo * 0.5), "size": Vector3(ancho, 0.005, grosor)},
		{"pos": Vector3(-ancho * 0.5, 0, 0), "size": Vector3(grosor, 0.005, largo)},
		{"pos": Vector3(ancho * 0.5, 0, 0), "size": Vector3(grosor, 0.005, largo)}
	]
	for l in lados:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = l["size"]
		mi.mesh = bm
		mi.position = l["pos"]
		mi.material_override = mat
		nodo.add_child(mi)

func _configurar_camara_primera_persona():
	if not posiciones_asientos.has(mi_id_asiento): return
	if avatares.has(mi_id_asiento) and is_instance_valid(avatares[mi_id_asiento]):
		avatares[mi_id_asiento].visible = false
	var seat = posiciones_asientos[mi_id_asiento]
	var pos_asiento: Vector3 = seat["pos"]
	camara.position = Vector3(pos_asiento.x, 1.66, pos_asiento.z)
	yaw_base_camara = atan2(-pos_asiento.x, -pos_asiento.z) + PI
	yaw_offset = 0.0
	pitch_offset = -0.34
	_aplicar_rotacion_camara()

func _aplicar_rotacion_camara():
	if not camara: return
	camara.rotation = Vector3(pitch_offset, yaw_base_camara + yaw_offset, 0.0)

func _configurar_ui_confirmacion_objetos():
	# Reubicar BtnUsarObjeto más abajo del centro de la pantalla y dejar CANCELAR centrado abajo
	if btn_usar_obj and hbox_confirmar_obj:
		var hud := hbox_confirmar_obj.get_parent()
		if hud and btn_usar_obj.get_parent() == hbox_confirmar_obj:
			hbox_confirmar_obj.remove_child(btn_usar_obj)
			hud.add_child(btn_usar_obj)
		btn_usar_obj.set_anchors_preset(Control.PRESET_CENTER)
		btn_usar_obj.anchor_left = 0.5
		btn_usar_obj.anchor_right = 0.5
		btn_usar_obj.anchor_top = 0.68
		btn_usar_obj.anchor_bottom = 0.68
		btn_usar_obj.offset_left = -95.0
		btn_usar_obj.offset_right = 95.0
		btn_usar_obj.offset_top = -22.0
		btn_usar_obj.offset_bottom = 22.0
		btn_usar_obj.visible = false

func _activar_vista_espectador():
	modo_espectador = true
	_limpiar_seleccion_actual()
	if camara:
		camara.position = Vector3(0.0, 2.75, 2.95)
		yaw_base_camara = 0.0
		yaw_offset = 0.0
		pitch_offset = -0.62
		_aplicar_rotacion_camara()
	lbl_sub_top.text = "MODO ESPECTADOR"

func _process(delta: float):
	for item_el in _cuerpos_eliminados:
		var av_el = item_el.get("av")
		var rb_el = item_el.get("rb")
		if is_instance_valid(av_el) and is_instance_valid(rb_el):
			av_el.global_position = rb_el.global_position - Vector3(0, 0.42, 0)
			av_el.modelo_raiz.rotation = rb_el.rotation

	# Mantener las cadenas siguiendo las muñecas de los jugadores atados
	for pid_c in avatares.keys():
		var av_c = avatares[pid_c]
		if is_instance_valid(av_c):
			var aro = av_c.get_node_or_null("AroCuerda")
			if aro:
				aro.global_position = av_c.global_position + av_c.obtener_centro_munecas_local()

	if not partida_terminada and not camara_bloqueada_disparo:
		var limite_yaw := 1.15 if modo_juego == "4P" else 0.72
		var vp := get_viewport()
		var vp_size := vp.get_visible_rect().size
		if not _es_tactil and vp_size.x > 1.0 and not (vp.gui_get_hovered_control() is BaseButton) and not (_menu_pausa and _menu_pausa.visible) and not (_rueda_gestos and _rueda_gestos.visible):
			var mpos := vp.get_mouse_position()
			var nx := clampf((mpos.x / vp_size.x) * 2.0 - 1.0, -1.0, 1.0)
			var target_yaw := -nx * limite_yaw
			yaw_offset = lerpf(yaw_offset, target_yaw, clampf(delta * 6.0, 0.0, 1.0))
			_aplicar_rotacion_camara()

		var giro := Input.get_axis("mover_der", "mover_izq")
		if abs(giro) > 0.05:
			yaw_offset = clampf(yaw_offset + giro * delta * 2.1, -limite_yaw, limite_yaw)
			_aplicar_rotacion_camara()

	if _senalar_restante_local > 0.0:
		_senalar_restante_local -= delta
		_senalar_sync_acc += delta
		if _senalar_sync_acc >= 0.10:
			_senalar_sync_acc = 0.0
			var yaw_ap := yaw_base_camara + yaw_offset
			if multiplayer.has_multiplayer_peer():
				rpc_actualizar_gesto_senalar.rpc(mi_id_asiento, yaw_ap)
			else:
				rpc_actualizar_gesto_senalar(mi_id_asiento, yaw_ap)

	if not partida_terminada and not esperando_animacion and _tiempo_turno_restante > 0.0:
		_tiempo_turno_restante = maxf(0.0, _tiempo_turno_restante - delta)
		if _lbl_timer_turno:
			_lbl_timer_turno.visible = true
			_lbl_timer_turno.text = "TIEMPO: %ds" % int(ceil(_tiempo_turno_restante))
			_lbl_timer_turno.modulate = Color(1.0, 0.30, 0.30) if _tiempo_turno_restante <= 5.0 else Color(0.95, 0.96, 1.0)
		if _tiempo_turno_restante <= 0.0 and not _turno_timeout_disparado:
			_turno_timeout_disparado = true
			if Network.es_autoridad_lobby():
				_ejecutar_accion_aleatoria_timeout()
	elif _lbl_timer_turno:
		_lbl_timer_turno.visible = false

	_actualizar_hover_3d()

func _input(event: InputEvent):
	if partida_terminada or camara_bloqueada_disparo: return
	if _menu_pausa and _menu_pausa.visible: return
	if _rueda_gestos and _rueda_gestos.visible: return
	if (event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)) or event is InputEventScreenDrag:
		if event is InputEventScreenDrag:
			_es_tactil = true
		var limite_yaw := 1.15 if modo_juego == "4P" else 0.72
		yaw_offset = clampf(yaw_offset - event.relative.x * 0.0045, -limite_yaw, limite_yaw)
		_aplicar_rotacion_camara()

func _unhandled_input(event: InputEvent):
	if habitacion_spica and habitacion_spica.has_method("asegurar_bgm_desbloqueado"):
		if (event is InputEventMouseButton and event.pressed) or (event is InputEventKey and event.pressed):
			habitacion_spica.asegurar_bgm_desbloqueado()
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if _rueda_gestos and _rueda_gestos.visible:
			_rueda_gestos.cerrar()
		elif _menu_pausa:
			_menu_pausa.alternar()
		return
	if partida_terminada: return
	if _menu_pausa and _menu_pausa.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_G:
		if not modo_espectador and _rueda_gestos:
			_rueda_gestos.alternar()
		return
	if esperando_animacion: return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if _rueda_gestos and _rueda_gestos.visible:
			return
		if get_viewport().gui_get_hovered_control() is BaseButton:
			return
		_intentar_clic_en_mesa(event.position)

func _enviar_gesto_jugador(id_gesto: String):
	if partida_terminada or modo_espectador:
		return
	var yaw_cam := yaw_base_camara + yaw_offset
	if id_gesto == "sentado_gesto_senalar":
		_senalar_restante_local = 2.4
		_senalar_sync_acc = 0.0
	else:
		_senalar_restante_local = 0.0
	if multiplayer.has_multiplayer_peer():
		rpc_reproducir_gesto.rpc(mi_id_asiento, id_gesto, yaw_cam)
	else:
		rpc_reproducir_gesto(mi_id_asiento, id_gesto, yaw_cam)

func _enviar_expresion_jugador(id_expr: String):
	if partida_terminada or modo_espectador:
		return
	if multiplayer.has_multiplayer_peer():
		rpc_reproducir_expresion.rpc(mi_id_asiento, id_expr)
	else:
		rpc_reproducir_expresion(mi_id_asiento, id_expr)

@rpc("any_peer", "call_local", "unreliable")
func rpc_reproducir_expresion(pid: int, id_expr: String):
	if not estado_jugadores.has(pid) or int(estado_jugadores[pid].get("vidas", 0)) <= 0:
		return
	var av = avatares.get(pid)
	if av and is_instance_valid(av) and av.has_method("establecer_expresion_temporal"):
		av.establecer_expresion_temporal(id_expr, 3.0)

@rpc("any_peer", "call_local", "unreliable")
func rpc_actualizar_gesto_senalar(pid: int, yaw_cam: float):
	if pid == mi_id_asiento or not estado_jugadores.has(pid):
		return
	var av = avatares.get(pid)
	if av and is_instance_valid(av) and av.modelo_raiz:
		av.modelo_raiz.rotation.y = yaw_cam + PI

@rpc("any_peer", "call_local", "unreliable")
func rpc_reproducir_gesto(pid: int, id_gesto: String, yaw_cam: float):
	if not estado_jugadores.has(pid) or int(estado_jugadores[pid].get("vidas", 0)) <= 0:
		return
	var seq := int(_gesto_seq.get(pid, 0)) + 1
	_gesto_seq[pid] = seq
	var av = avatares.get(pid)
	if pid == mi_id_asiento or not (av and is_instance_valid(av)):
		return
	var rot_orig := float(posiciones_asientos.get(pid, {}).get("rot_y", 0.0))
	if id_gesto == "sentado_gesto_senalar":
		var tw_g := create_tween()
		tw_g.tween_property(av.modelo_raiz, "rotation:y", yaw_cam + PI, 0.20).set_trans(Tween.TRANS_SINE)
	av.establecer_animacion(id_gesto)
	get_tree().create_timer(2.4).timeout.connect(func():
		if int(_gesto_seq.get(pid, 0)) != seq or partida_terminada:
			return
		if is_instance_valid(av):
			av.establecer_animacion("sentado_idle")
			if av.modelo_raiz:
				var tw_r := create_tween()
				tw_r.tween_property(av.modelo_raiz, "rotation:y", rot_orig, 0.25).set_trans(Tween.TRANS_SINE)
	)

func _actualizar_hover_3d():
	var pid_activo = orden_turnos[idx_turno % orden_turnos.size()] if not orden_turnos.is_empty() else -1
	var estoy_colocando = not estado_jugadores.get(mi_id_asiento, {}).get("pendientes", []).is_empty()
	var es_mi_turno = (pid_activo == mi_id_asiento) and not estado_jugadores.get(pid_activo, {}).get("es_bot", false)

	if (not es_mi_turno and not estoy_colocando) or esperando_animacion or partida_terminada:
		if nodo_hover_actual and is_instance_valid(nodo_hover_actual):
			nodo_hover_actual.scale = Vector3.ONE
			nodo_hover_actual = null
		for lbl in labels_objetivo_avatar.values():
			if is_instance_valid(lbl): lbl.visible = false
		return

	if get_viewport().gui_get_hovered_control() is BaseButton:
		return

	# Mostrar nombres en medio de los personajes cuando el arma está seleccionada
	for pid_l in labels_objetivo_avatar.keys():
		var lbl_n: Label3D = labels_objetivo_avatar[pid_l]
		if is_instance_valid(lbl_n):
			var vivo: bool = int(estado_jugadores.get(pid_l, {}).get("vidas", 0)) > 0
			lbl_n.visible = arma_seleccionada and vivo
			lbl_n.modulate = Color(1.0, 0.96, 0.78)

	var mouse_pos = get_viewport().get_mouse_position()
	var origen = camara.project_ray_origin(mouse_pos)
	var dir = camara.project_ray_normal(mouse_pos)
	var espacio = get_world_3d().direct_space_state
	var query = PhysicsRayQueryParameters3D.create(origen, origen + dir * 12.0)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var res = espacio.intersect_ray(query)

	var encontrado: Dictionary = {}
	if not res.is_empty():
		var col = res["collider"]
		for item in nodos_interactivos_3d:
			if item["area"] == col:
				encontrado = item
				break

	if nodo_hover_actual and is_instance_valid(nodo_hover_actual) and (encontrado.is_empty() or nodo_hover_actual != encontrado["visual"]):
		nodo_hover_actual.scale = Vector3.ONE
		nodo_hover_actual = null

	if not encontrado.is_empty():
		var vis: Node3D = encontrado["visual"]
		if vis and is_instance_valid(vis) and encontrado["tipo"] != "OBJETIVO_JUGADOR":
			vis.scale = Vector3.ONE * 1.15
			nodo_hover_actual = vis
		if encontrado["tipo"] == "OBJETIVO_JUGADOR":
			var pid_h := int(encontrado["valor"])
			var tipo_sel := _obtener_tipo_objeto_seleccionado()
			if labels_objetivo_avatar.has(pid_h) and is_instance_valid(labels_objetivo_avatar[pid_h]):
				if arma_seleccionada:
					labels_objetivo_avatar[pid_h].visible = true
					labels_objetivo_avatar[pid_h].modulate = Color(1.0, 0.35, 0.30)
				elif tipo_sel in OBJETOS_CON_OBJETIVO:
					labels_objetivo_avatar[pid_h].visible = true
					labels_objetivo_avatar[pid_h].modulate = Color(0.35, 0.95, 1.0)
			if arma_seleccionada:
				lbl_obj_titulo.text = "DISPARAR A %s" % estado_jugadores[pid_h]["nombre"].to_upper()
				lbl_obj_desc.text = "HAZ CLIC SOBRE EL PERSONAJE PARA DISPARAR"
			elif tipo_sel == "SALTAR":
				lbl_obj_titulo.text = "ATAR A %s" % estado_jugadores[pid_h]["nombre"].to_upper()
				lbl_obj_desc.text = "CLIC SOBRE EL PERSONAJE PARA BLOQUEAR SUS TURNOS"
			elif tipo_sel == "ARPON":
				lbl_obj_titulo.text = "MARCAR A %s" % estado_jugadores[pid_h]["nombre"].to_upper()
				lbl_obj_desc.text = "CLIC SOBRE EL PERSONAJE PARA MARCARLO (+1 DANO)"
		elif encontrado["tipo"] == "ARMA" and arma_seleccionada:
			lbl_obj_titulo.text = "DISPARARTE A TI MISMO"
			lbl_obj_desc.text = "CLIC EN LA ESCOPETA PARA DISPARARTE (VACIA = SIGUES)"
		elif slot_seleccionado == -1 and not arma_seleccionada and not estoy_colocando:
			lbl_obj_titulo.text = encontrado["titulo"]
			lbl_obj_desc.text = encontrado["desc"]
	else:
		if slot_seleccionado == -1 and not arma_seleccionada and not estoy_colocando:
			_limpiar_texto_inferior()
		elif arma_seleccionada:
			lbl_obj_titulo.text = "ESCOPETA EN MANO"
			lbl_obj_desc.text = "HAZ CLIC SOBRE UN PERSONAJE O EN LA ESCOPETA (TI MISMO)"

func _intentar_clic_en_mesa(mouse_pos: Vector2):
	var origen = camara.project_ray_origin(mouse_pos)
	var dir = camara.project_ray_normal(mouse_pos)
	var espacio = get_world_3d().direct_space_state
	var query = PhysicsRayQueryParameters3D.create(origen, origen + dir * 12.0)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var res = espacio.intersect_ray(query)
	if res.is_empty(): return

	var col = res["collider"]
	var pendientes: Array = estado_jugadores[mi_id_asiento].get("pendientes", [])
	if not pendientes.is_empty():
		for item in nodos_interactivos_3d:
			if item["area"] == col and item["tipo"] == "SLOT_VACIO":
				_solicitar_colocar_objeto(mi_id_asiento, int(item["valor"]))
				return
		return

	var pid_activo = orden_turnos[idx_turno % orden_turnos.size()] if not orden_turnos.is_empty() else -1
	if pid_activo != mi_id_asiento or estado_jugadores[pid_activo]["es_bot"]:
		return

	for item in nodos_interactivos_3d:
		if item["area"] == col:
			var tipo_sel_c := _obtener_tipo_objeto_seleccionado()
			if item["tipo"] == "OBJETIVO_JUGADOR":
				if arma_seleccionada:
					_solicitar_disparo(pid_activo, int(item["valor"]))
				elif tipo_sel_c in OBJETOS_CON_OBJETIVO:
					var s_obj := slot_seleccionado
					_on_btn_cancelar_objeto_pressed()
					_solicitar_usar_objeto(mi_id_asiento, s_obj, int(item["valor"]))
			elif item["tipo"] == "OBJETO":
				_seleccionar_objeto_slot(int(item["valor"]))
			elif item["tipo"] == "ARMA":
				if arma_seleccionada:
					_solicitar_disparo(pid_activo, pid_activo)
				else:
					_alternar_seleccion_arma(pid_activo)
			return

func _obtener_tipo_objeto_seleccionado() -> String:
	if slot_seleccionado < 0 or not estado_jugadores.has(mi_id_asiento):
		return ""
	var slots: Array = estado_jugadores[mi_id_asiento].get("slots", [])
	if slot_seleccionado >= slots.size():
		return ""
	return str(slots[slot_seleccionado])

func _seleccionar_objeto_slot(idx_slot: int):
	var tipo_obj = str(estado_jugadores[mi_id_asiento]["slots"][idx_slot])
	if tipo_obj == "": return
	arma_seleccionada = false
	hbox_objetivos.visible = false
	slot_seleccionado = idx_slot
	var info_o = INFO_OBJETOS.get(tipo_obj, {"titulo": tipo_obj, "desc": ""})
	lbl_obj_titulo.text = info_o["titulo"]
	lbl_obj_desc.text = info_o["desc"]
	hbox_confirmar_obj.visible = true
	if btn_usar_obj:
		btn_usar_obj.visible = false

	if tipo_obj in OBJETOS_CON_OBJETIVO:
		lbl_obj_desc.text = "HAZ CLIC SOBRE EL PERSONAJE OBJETIVO"
	else:
		if btn_usar_obj:
			btn_usar_obj.text = "USAR %s" % info_o["titulo"]
			btn_usar_obj.visible = true

func _on_btn_usar_objeto_pressed():
	if slot_seleccionado >= 0:
		var s = slot_seleccionado
		_on_btn_cancelar_objeto_pressed()
		_solicitar_usar_objeto(mi_id_asiento, s)

func _limpiar_seleccion_actual():
	slot_seleccionado = -1
	arma_seleccionada = false
	if hbox_confirmar_obj:
		hbox_confirmar_obj.visible = false
	if hbox_objetivos:
		hbox_objetivos.visible = false
	if btn_usar_obj:
		btn_usar_obj.visible = false
	_limpiar_texto_inferior()

func _on_btn_cancelar_objeto_pressed():
	_limpiar_seleccion_actual()

func _alternar_seleccion_arma(_pid_activo: int):
	var estaba := arma_seleccionada
	_limpiar_seleccion_actual()
	arma_seleccionada = not estaba
	if arma_seleccionada:
		lbl_obj_titulo.text = "ESCOPETA EN MANO"
		lbl_obj_desc.text = "HAZ CLIC SOBRE UN PERSONAJE O EN LA ESCOPETA (TI MISMO)"

func _limpiar_texto_inferior():
	lbl_obj_titulo.text = ""
	lbl_obj_desc.text = ""

func _reconstruir_interactivos_3d():
	for c in contenedor_objetos_mesa.get_children():
		c.queue_free()
	nodos_interactivos_3d.clear()

	# 1. Área interactiva sobre la Escopeta central
	var area_arma := Area3D.new()
	var col_arma := CollisionShape3D.new()
	var box_arma := BoxShape3D.new()
	box_arma.size = Vector3(0.42, 0.35, 1.30)
	col_arma.shape = box_arma
	area_arma.add_child(col_arma)
	area_arma.position = pivote_arma.position
	contenedor_objetos_mesa.add_child(area_arma)
	nodos_interactivos_3d.append({
		"area": area_arma,
		"visual": pivote_arma,
		"tipo": "ARMA",
		"valor": 0,
		"titulo": "ESCOPETA FESTIVA",
		"desc": "HAZ CLIC PARA TOMARLA Y ELEGIR OBJETIVO EN LA MESA"
	})

	# 1b. Áreas interactivas sobre cada personaje rival vivo para dispararle con clic directo
	for pid_r in orden_turnos:
		if pid_r == mi_id_asiento: continue
		if int(estado_jugadores.get(pid_r, {}).get("vidas", 0)) <= 0: continue
		if not posiciones_asientos.has(pid_r): continue
		var area_p := Area3D.new()
		var col_p := CollisionShape3D.new()
		var cap_p := CapsuleShape3D.new()
		cap_p.radius = 0.42
		cap_p.height = 1.25
		col_p.shape = cap_p
		area_p.add_child(col_p)
		area_p.position = posiciones_asientos[pid_r]["pos"] + Vector3(0, 0.70, 0)
		contenedor_objetos_mesa.add_child(area_p)
		var av_r = avatares.get(pid_r)
		nodos_interactivos_3d.append({
			"area": area_p,
			"visual": av_r.modelo_raiz if av_r else area_p,
			"tipo": "OBJETIVO_JUGADOR",
			"valor": pid_r,
			"titulo": estado_jugadores[pid_r]["nombre"].to_upper(),
			"desc": "DISPARAR A %s" % estado_jugadores[pid_r]["nombre"].to_upper()
		})

	# 2. Dibujar los objetos colocados en los 8 slots de cada jugador
	var pendientes_local: Array = estado_jugadores[mi_id_asiento].get("pendientes", [])
	for pid in orden_turnos:
		var slots: Array = estado_jugadores[pid]["slots"]
		var coords: Array = posiciones_slots_mesa.get(pid, [])
		for i in range(mini(slots.size(), coords.size())):
			var tipo_obj = str(slots[i])
			var pos_slot: Vector3 = coords[i]
			if tipo_obj != "":
				var info_o = INFO_OBJETOS.get(tipo_obj, {"titulo": tipo_obj, "desc": "", "color": Color.WHITE})
				var nodo_obj: Node3D = OBJETOS_3D_SCRIPT.crear_objeto(tipo_obj)
				nodo_obj.position = pos_slot + Vector3(0, 0.005, 0)
				if posiciones_asientos.has(pid):
					nodo_obj.rotation.y = float(posiciones_asientos[pid]["rot_y"])
				contenedor_objetos_mesa.add_child(nodo_obj)

				if pid == mi_id_asiento and pendientes_local.is_empty():
					var area_o := Area3D.new()
					var col_o := CollisionShape3D.new()
					var sph_o := SphereShape3D.new()
					sph_o.radius = 0.14
					col_o.shape = sph_o
					area_o.add_child(col_o)
					nodo_obj.add_child(area_o)
					nodos_interactivos_3d.append({
						"area": area_o,
						"visual": nodo_obj,
						"tipo": "OBJETO",
						"valor": i,
						"titulo": info_o["titulo"],
						"desc": info_o["desc"]
					})
			elif pid == mi_id_asiento and not pendientes_local.is_empty():
				# Mostrar marcador verde brillante en los slots vacíos donde puedes colocar tu objeto
				var nodo_vacio := Node3D.new()
				nodo_vacio.position = pos_slot + Vector3(0, 0.02, 0)
				contenedor_objetos_mesa.add_child(nodo_vacio)

				var mesh_v := MeshInstance3D.new()
				var box_v := BoxMesh.new()
				box_v.size = Vector3(0.15, 0.02, 0.15)
				mesh_v.mesh = box_v
				var mat_v := StandardMaterial3D.new()
				mat_v.albedo_color = Color(0.3, 1.0, 0.5, 0.55)
				mat_v.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				mat_v.emission_enabled = true
				mat_v.emission = Color(0.3, 1.0, 0.5) * 0.4
				mesh_v.material_override = mat_v
				nodo_vacio.add_child(mesh_v)

				var area_v := Area3D.new()
				var col_v := CollisionShape3D.new()
				var sph_v := SphereShape3D.new()
				sph_v.radius = 0.13
				col_v.shape = sph_v
				area_v.add_child(col_v)
				nodo_vacio.add_child(area_v)
				nodos_interactivos_3d.append({
					"area": area_v,
					"visual": nodo_vacio,
					"tipo": "SLOT_VACIO",
					"valor": i,
					"titulo": "SLOT %d VACIO" % (i + 1),
					"desc": "CLIC AQUI PARA COLOCAR TU OBJETO"
				})

func _actualizar_etiquetas_3d():
	for pid in orden_turnos:
		var av = avatares.get(pid)
		var st = estado_jugadores.get(pid, {})
		var vidas = int(st.get("vidas", 0))
		if av and is_instance_valid(av):
			av.establecer_texto_extra("[FUERA]" if vidas <= 0 else "")
		if escenario_actual == "AGUAS_TURBIAS" and habitacion_spica and habitacion_spica.has_method("actualizar_marca_jugador"):
			var pos_a: Vector3 = posiciones_asientos.get(pid, {}).get("pos", Vector3.ZERO)
			habitacion_spica.actualizar_marca_jugador(pid, pos_a, vidas > 0 and vidas <= 3, vidas <= 2)

func _construir_tablas_vidas_por_jugador():
	_tablas_vidas_3d.clear()
	if marcador_vidas_3d:
		marcador_vidas_3d.visible = false
		var p_marc := marcador_vidas_3d.get_parent()
		if p_marc and p_marc is Node3D:
			p_marc.visible = false

	_mat_vida_activa = StandardMaterial3D.new()
	_mat_vida_activa.albedo_color = Color(0.98, 0.18, 0.24)
	_mat_vida_activa.emission_enabled = true
	_mat_vida_activa.emission = Color(0.98, 0.16, 0.22) * 1.45

	_mat_vida_perdida = StandardMaterial3D.new()
	_mat_vida_perdida.albedo_color = Color(0.16, 0.16, 0.18)
	_mat_vida_perdida.roughness = 0.85

	var mat_base := StandardMaterial3D.new()
	mat_base.albedo_color = Color(0.11, 0.09, 0.08)
	mat_base.roughness = 0.72
	var mat_borde := StandardMaterial3D.new()
	mat_borde.albedo_color = Color(0.42, 0.34, 0.22)
	mat_borde.metallic = 0.45
	mat_borde.roughness = 0.4

	var mesh_pip := BoxMesh.new()
	mesh_pip.size = Vector3(0.036, 0.044, 0.014)
	var mesh_tabla := BoxMesh.new()
	mesh_tabla.size = Vector3(0.32, 0.095, 0.022)
	var mesh_marco := BoxMesh.new()
	mesh_marco.size = Vector3(0.34, 0.115, 0.016)

	for pid in orden_turnos:
		var seat: Dictionary = posiciones_asientos.get(pid, {})
		if seat.is_empty():
			continue
		var pos_a: Vector3 = seat["pos"]
		var rot_y: float = float(seat["rot_y"])
		var dir_centro := Vector3(-pos_a.x, 0.0, -pos_a.z).normalized()

		var cont := Node3D.new()
		cont.name = "TablaVidas_%d" % pid
		cont.position = Vector3(pos_a.x, 1.035, pos_a.z) + dir_centro * 0.56
		cont.rotation = Vector3(-0.42, rot_y, 0.0)
		contenedor_tapete_lineas.add_child(cont)

		var marco := MeshInstance3D.new()
		marco.mesh = mesh_marco
		marco.position.z = -0.004
		marco.material_override = mat_borde
		cont.add_child(marco)

		var base := MeshInstance3D.new()
		base.mesh = mesh_tabla
		base.material_override = mat_base
		cont.add_child(base)

		var pips: Array[MeshInstance3D] = []
		for i in range(MAX_VIDAS):
			var pip := MeshInstance3D.new()
			pip.mesh = mesh_pip
			pip.position = Vector3((float(i) - 2.0) * 0.056, 0.0, 0.012)
			pip.material_override = _mat_vida_activa
			cont.add_child(pip)
			pips.append(pip)
		_tablas_vidas_3d[pid] = pips

func _actualizar_marcador_vidas_3d():
	for pid in orden_turnos:
		var st = estado_jugadores.get(pid, {})
		var v := int(st.get("vidas", 0))
		var pips: Array = _tablas_vidas_3d.get(pid, [])
		for i in range(pips.size()):
			var pip: MeshInstance3D = pips[i]
			if is_instance_valid(pip):
				pip.material_override = _mat_vida_activa if i < v else _mat_vida_perdida

func _iniciar_nueva_ronda_host():
	if not Network.es_autoridad_lobby() or partida_terminada: return

	var total = randi_range(4, 7)
	var cant_no_cargadas = maxi(1, int(floor(float(total) / 2.0)))
	var cant_cargadas = total - cant_no_cargadas
	var lista_cargas: Array[String] = []
	for _i in range(cant_cargadas):
		lista_cargas.append("CARGADA")
	for _i in range(cant_no_cargadas):
		lista_cargas.append("NO_CARGADA")

	# Objetos SOLO a partir de la Ronda 2 (hasta llenar los 8 slots), incluyendo objeto único del escenario
	var pool_obj = ["LUPA", "PRESION", "ZANAHORIA", "REFRESCO", "SALTAR", "TELEFONO", "INVERSOR"]
	if escenario_actual == "AGUAS_TURBIAS":
		pool_obj.append("ARPON")
	else:
		pool_obj.append("HERRADURA")
	var nuevos_pendientes: Dictionary = {}
	for pid in orden_turnos:
		var st = estado_jugadores[pid]
		var arr: Array = []
		if ronda_actual >= 2 and st["vidas"] > 0:
			var libres := 0
			for s in st["slots"]:
				if s == "": libres += 1
			var cant_dar = mini(2, libres)
			for _k in range(cant_dar):
				arr.append(pool_obj[randi() % pool_obj.size()])
		nuevos_pendientes[pid] = arr

	var resumen_cargas := lista_cargas.duplicate()
	lista_cargas.shuffle()

	if multiplayer.has_multiplayer_peer():
		rpc_sincronizar_nueva_ronda.rpc(ronda_actual, resumen_cargas, lista_cargas, nuevos_pendientes, idx_turno)
	else:
		rpc_sincronizar_nueva_ronda(ronda_actual, resumen_cargas, lista_cargas, nuevos_pendientes, idx_turno)

@rpc("call_local", "reliable")
func rpc_sincronizar_nueva_ronda(num_ronda: int, resumen_visible: Array, tambor_mezclado: Array, dict_pendientes: Dictionary, turno_ini: int):
	ronda_actual = num_ronda
	if habitacion_spica and habitacion_spica.has_method("establecer_fase_iluminacion"):
		habitacion_spica.establecer_fase_iluminacion(num_ronda - 1, world_env_mesa, dir_light_mesa, luz_mesa_nodo, num_ronda > 1)
	var copia_tambor := tambor_mezclado.duplicate()
	recamara.clear()
	for c in copia_tambor:
		recamara.append(str(c))
	multiplicador_dano = 1
	ia_sabe_carga_actual = ""
	idx_turno = turno_ini
	arma_seleccionada = false
	slot_seleccionado = -1
	hbox_objetivos.visible = false
	hbox_confirmar_obj.visible = false

	for pid_k in dict_pendientes.keys():
		var pid = int(pid_k)
		if estado_jugadores.has(pid):
			estado_jugadores[pid]["pendientes"] = dict_pendientes[pid_k].duplicate()
			# Bots colocan sus objetos automáticamente en sus slots libres
			if estado_jugadores[pid]["es_bot"] and Network.es_autoridad_lobby():
				_auto_colocar_pendientes_bot(pid)

	await _mostrar_y_recargar_cargas(resumen_visible)
	_preparar_turno_actual()

func _auto_colocar_pendientes_bot(pid_bot: int):
	var st = estado_jugadores[pid_bot]
	while not st["pendientes"].is_empty():
		var obj = st["pendientes"].pop_front()
		var libres: Array[int] = []
		for i in range(TOTAL_SLOTS):
			if st["slots"][i] == "": libres.append(i)
		if libres.is_empty(): break
		var elegido = libres[randi() % libres.size()]
		st["slots"][elegido] = obj

func _mostrar_y_recargar_cargas(resumen_visible: Array):
	esperando_animacion = true
	for c in contenedor_cargas.get_children():
		c.queue_free()

	var n_cargadas := 0
	var n_no_cargadas := 0
	for c in resumen_visible:
		if str(c) == "CARGADA":
			n_cargadas += 1
		else:
			n_no_cargadas += 1

	lbl_turno_top.text = "RONDA %d - BALAS EN MESA" % ronda_actual
	lbl_sub_top.text = "%d CARGADAS | %d NO CARGADAS" % [n_cargadas, n_no_cargadas]
	lbl_obj_titulo.text = "IDENTIFICA LAS BALAS"
	lbl_obj_desc.text = "%d CARGADAS (ROJAS) Y %d NO CARGADAS (GRISES)" % [n_cargadas, n_no_cargadas]

	# 1. Colocar balas visibles dentro de la bandeja marcada en la mesa
	var balas_nodos: Array[Node3D] = []
	for i in range(mini(resumen_visible.size(), posiciones_bandeja_cargas.size())):
		var tipo = str(resumen_visible[i])
		var bala := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.026
		cyl.bottom_radius = 0.026
		cyl.height = 0.13
		bala.mesh = cyl
		bala.rotation_degrees.x = 90.0
		var mat := StandardMaterial3D.new()
		if tipo == "CARGADA":
			mat.albedo_color = Color(0.92, 0.20, 0.24)
		else:
			mat.albedo_color = Color(0.55, 0.62, 0.72)
		mat.emission_enabled = true
		mat.emission = mat.albedo_color * 0.45
		bala.material_override = mat
		contenedor_cargas.add_child(bala)
		bala.global_position = posiciones_bandeja_cargas[i]
		balas_nodos.append(bala)

	# 2. Subir ligeramente la cámara y enfocar las balas en la bandeja
	camara_bloqueada_disparo = true
	var cam_pos_ini := camara.position
	var cam_rot_ini := camara.rotation
	var dir_a_mesa := (Vector3(0.0, 0.0, 0.0) - Vector3(cam_pos_ini.x, 0.0, cam_pos_ini.z)).normalized()
	var pos_enfoque_cam := cam_pos_ini + dir_a_mesa * 0.35 + Vector3(0.0, 0.44, 0.0)
	var objetivo_bandeja := Vector3(0.68, 1.02, 0.02)
	var dir_look := (objetivo_bandeja - pos_enfoque_cam).normalized()
	var basis_look := Transform3D().looking_at(dir_look, Vector3.UP).basis
	var rot_enfoque := basis_look.get_euler()

	var tw_cam_ida = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw_cam_ida.tween_property(camara, "position", pos_enfoque_cam, 0.65)
	tw_cam_ida.tween_property(camara, "rotation", rot_enfoque, 0.65)
	await tw_cam_ida.finished

	# Pausa amplia para que el jugador identifique cuántas balas cargadas y no cargadas hay
	await get_tree().create_timer(4.5).timeout

	# 3. Animar las balas entrando una a una en la escopeta
	lbl_turno_top.text = "RECARGANDO ESCOPETA..."
	var pos_escopeta = pivote_arma.global_position + Vector3(0, 0.08, 0)
	for b in balas_nodos:
		if not is_instance_valid(b): continue
		var tw_b = create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw_b.tween_property(b, "global_position", pos_escopeta, 0.14)
		tw_b.tween_property(b, "scale", Vector3(0.2, 0.2, 0.2), 0.14)

		var tw_gun = create_tween().set_trans(Tween.TRANS_SINE)
		tw_gun.tween_property(pivote_arma, "rotation_degrees:x", -10.0, 0.07)
		tw_gun.tween_property(pivote_arma, "rotation_degrees:x", 0.0, 0.07)
		await tw_b.finished
		_reproducir_sfx("bala_cargar", 0.94, 1.08, -1.5)
		b.queue_free()

	# 4. Dejar la escopeta en el centro y devolver la cámara a la vista inicial
	_reproducir_sfx("recarga", 0.96, 1.05, -11.0)
	var tw_vuelta = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw_vuelta.tween_property(pivote_arma, "rotation:y", 0.35, 0.55)
	tw_vuelta.tween_property(camara, "position", cam_pos_ini, 0.60)
	tw_vuelta.tween_property(camara, "rotation", cam_rot_ini, 0.60)
	await tw_vuelta.finished
	camara_bloqueada_disparo = false
	_limpiar_texto_inferior()
	esperando_animacion = false
	camara_bloqueada_disparo = false

func _preparar_turno_actual():
	if partida_terminada: return
	_limpiar_seleccion_actual()
	if recamara.is_empty():
		if Network.es_autoridad_lobby():
			ronda_actual += 1
			_iniciar_nueva_ronda_host()
		return
	if not partida_terminada and not orden_turnos.is_empty():
		var p_act = orden_turnos[idx_turno % orden_turnos.size()]
		if not estado_jugadores[p_act]["es_bot"]:
			_tiempo_turno_restante = TIEMPO_LIMITE_TURNO
			_turno_timeout_disparado = false

	for _i in range(orden_turnos.size()):
		var pid_cand = orden_turnos[idx_turno % orden_turnos.size()]
		var st_cand = estado_jugadores[pid_cand]
		if st_cand["vidas"] <= 0:
			idx_turno = (idx_turno + 1) % orden_turnos.size()
			continue
		if int(st_cand.get("turnos_bloqueados", 0)) > 0:
			st_cand["turnos_bloqueados"] = int(st_cand["turnos_bloqueados"]) - 1
			var rest = int(st_cand["turnos_bloqueados"])
			lbl_sub_top.text = "%s ATADA CON LA CUERDA! (LE QUEDA %d TURNO BLOQUEADO)" % [st_cand["nombre"].to_upper(), rest]
			if rest <= 0:
				_quitar_visual_cuerda_avatar(pid_cand)
			idx_turno = (idx_turno + 1) % orden_turnos.size()
			continue
		break

	var pid_activo = orden_turnos[idx_turno % orden_turnos.size()]
	var st_activo = estado_jugadores[pid_activo]
	arma_seleccionada = false
	slot_seleccionado = -1
	hbox_objetivos.visible = false
	hbox_confirmar_obj.visible = false
	_reconstruir_interactivos_3d()
	_apuntar_arma_a(pid_activo)

	var pendientes_local: Array = estado_jugadores[mi_id_asiento].get("pendientes", [])
	if not pendientes_local.is_empty():
		var prox_obj = str(pendientes_local[0])
		var info_o = INFO_OBJETOS.get(prox_obj, {"titulo": prox_obj, "desc": ""})
		lbl_turno_top.text = "COLOCA TUS OBJETOS (%d)" % pendientes_local.size()
		lbl_sub_top.text = "HAZ CLIC EN CUALQUIER SLOT VERDE DE TU LADO DE LA MESA"
		lbl_obj_titulo.text = "POR COLOCAR: %s" % info_o["titulo"]
		lbl_obj_desc.text = info_o["desc"]
		return

	var es_mi_turno = (pid_activo == mi_id_asiento) and not st_activo["es_bot"]
	if not st_activo["es_bot"]:
		_tiempo_turno_restante = TIEMPO_LIMITE_TURNO
		_turno_timeout_disparado = false
	else:
		_tiempo_turno_restante = -1.0

	if es_mi_turno:
		lbl_turno_top.text = "ES TU TURNO"
		lbl_sub_top.text = ""
		_limpiar_texto_inferior()
	else:
		lbl_turno_top.text = "TURNO DE %s" % st_activo["nombre"].to_upper()
		lbl_sub_top.text = ""
		_limpiar_texto_inferior()
		if st_activo["es_bot"] and Network.es_autoridad_lobby():
			_ejecutar_turno_bot(pid_activo)

func _ejecutar_accion_aleatoria_timeout():
	if partida_terminada or recamara.is_empty():
		return
	var pid_activo = orden_turnos[idx_turno % orden_turnos.size()]
	var st_act = estado_jugadores.get(pid_activo, {})
	if st_act.is_empty() or st_act["vidas"] <= 0 or st_act["es_bot"]:
		return
	# Colocar automáticamente objetos pendientes si quedaron sin colocar
	for p_id in orden_turnos:
		var st_p = estado_jugadores[p_id]
		while not st_p["pendientes"].is_empty():
			var libres := []
			for i in range(TOTAL_SLOTS):
				if st_p["slots"][i] == "":
					libres.append(i)
			if libres.is_empty():
				break
			_procesar_colocar_objeto(p_id, libres[0])
	# Elegir aleatoriamente entre disparar a otro jugador vivo o resistir (dispararse a sí mismo)
	var candidatos: Array[int] = []
	for p_id in orden_turnos:
		if int(estado_jugadores[p_id].get("vidas", 0)) > 0:
			candidatos.append(p_id)
	if candidatos.is_empty():
		return
	var objetivo: int = candidatos[randi() % candidatos.size()]
	_procesar_disparo_host(pid_activo, objetivo)

func _solicitar_colocar_objeto(pid: int, idx_slot: int):
	if Network.es_autoridad_lobby():
		_procesar_colocar_objeto(pid, idx_slot)
	else:
		rpc_colocar_objeto_slot.rpc_id(1, idx_slot)

@rpc("any_peer", "reliable")
func rpc_colocar_objeto_slot(idx_slot: int):
	if not Network.es_autoridad_lobby(): return
	_procesar_colocar_objeto(multiplayer.get_remote_sender_id(), idx_slot)

func _procesar_colocar_objeto(pid: int, idx_slot: int):
	var st = estado_jugadores.get(pid)
	if not st or st["pendientes"].is_empty(): return
	if idx_slot < 0 or idx_slot >= TOTAL_SLOTS or st["slots"][idx_slot] != "": return
	var obj = st["pendientes"].pop_front()
	st["slots"][idx_slot] = obj
	if multiplayer.has_multiplayer_peer():
		rpc_sync_slot_colocado.rpc(pid, idx_slot, obj, st["pendientes"])
	else:
		rpc_sync_slot_colocado(pid, idx_slot, obj, st["pendientes"])

@rpc("call_local", "reliable")
func rpc_sync_slot_colocado(pid: int, idx_slot: int, obj: String, pendientes_act: Array):
	estado_jugadores[pid]["slots"][idx_slot] = obj
	estado_jugadores[pid]["pendientes"] = pendientes_act.duplicate()
	_reproducir_sfx("colocar", 0.92, 1.08, -3.0)
	_preparar_turno_actual()

func _poblar_botones_objetivos(pid_activo: int):
	for c in hbox_objetivos.get_children():
		c.queue_free()

	var btn_yo := Button.new()
	btn_yo.text = "DISPARARME A MI MISMO"
	btn_yo.pressed.connect(func(): _solicitar_disparo(pid_activo, pid_activo))
	hbox_objetivos.add_child(btn_yo)

	for pid in orden_turnos:
		if pid == pid_activo: continue
		if estado_jugadores[pid]["vidas"] > 0:
			var btn_r := Button.new()
			btn_r.text = "DISPARAR A %s" % estado_jugadores[pid]["nombre"].to_upper()
			var capt_dest = pid
			btn_r.pressed.connect(func(): _solicitar_disparo(pid_activo, capt_dest))
			hbox_objetivos.add_child(btn_r)

func _solicitar_usar_objeto(pid: int, idx_slot: int, pid_objetivo: int = -1):
	if esperando_animacion or partida_terminada: return
	if Network.es_autoridad_lobby():
		_procesar_usar_objeto(pid, idx_slot, pid_objetivo)
	else:
		rpc_solicitar_objeto.rpc_id(1, idx_slot, pid_objetivo)

@rpc("any_peer", "reliable")
func rpc_solicitar_objeto(idx_slot: int, pid_objetivo: int = -1):
	if not Network.es_autoridad_lobby(): return
	var sender = multiplayer.get_remote_sender_id()
	var pid_activo = orden_turnos[idx_turno % orden_turnos.size()]
	if sender == pid_activo:
		_procesar_usar_objeto(sender, idx_slot, pid_objetivo)

func _procesar_usar_objeto(pid: int, idx_slot: int, pid_objetivo: int = -1):
	var st = estado_jugadores[pid]
	if idx_slot < 0 or idx_slot >= TOTAL_SLOTS: return
	var tipo_obj = str(st["slots"][idx_slot])
	if tipo_obj == "": return
	st["slots"][idx_slot] = ""

	var extra_info := ""
	match tipo_obj:
		"LUPA":
			extra_info = recamara[0] if recamara.size() > 0 else "NO_CARGADA"
			ia_sabe_carga_actual = extra_info
		"PRESION":
			multiplicador_dano = 2
		"ZANAHORIA":
			st["vidas"] = mini(MAX_VIDAS, int(st["vidas"]) + 1)
		"REFRESCO":
			if recamara.size() > 0:
				extra_info = str(recamara.pop_front())
			ia_sabe_carga_actual = ""
		"SALTAR":
			if pid_objetivo > 0 and pid_objetivo != pid and estado_jugadores.has(pid_objetivo) and estado_jugadores[pid_objetivo]["vidas"] > 0:
				estado_jugadores[pid_objetivo]["turnos_bloqueados"] = int(estado_jugadores[pid_objetivo].get("turnos_bloqueados", 0)) + 2
				extra_info = str(pid_objetivo)
			else:
				for off in range(1, orden_turnos.size()):
					var p_sig = orden_turnos[(idx_turno + off) % orden_turnos.size()]
					if estado_jugadores[p_sig]["vidas"] > 0:
						estado_jugadores[p_sig]["turnos_bloqueados"] = int(estado_jugadores[p_sig].get("turnos_bloqueados", 0)) + 2
						extra_info = str(p_sig)
						break
		"TELEFONO":
			if recamara.size() > 0:
				var idx_b := randi() % recamara.size()
				extra_info = "%d|%s" % [idx_b, str(recamara[idx_b])]
		"INVERSOR":
			if recamara.size() > 0:
				recamara[0] = "NO_CARGADA" if recamara[0] == "CARGADA" else "CARGADA"
				if ia_sabe_carga_actual != "":
					ia_sabe_carga_actual = recamara[0]
				extra_info = recamara[0]
		"HERRADURA":
			st["escudo_herradura"] = true
		"ARPON":
			if pid_objetivo > 0 and pid_objetivo != pid and estado_jugadores.has(pid_objetivo) and estado_jugadores[pid_objetivo]["vidas"] > 0:
				estado_jugadores[pid_objetivo]["marcado_pyke"] = true
				extra_info = str(pid_objetivo)
			else:
				for off in range(1, orden_turnos.size()):
					var p_sig = orden_turnos[(idx_turno + off) % orden_turnos.size()]
					if estado_jugadores[p_sig]["vidas"] > 0:
						estado_jugadores[p_sig]["marcado_pyke"] = true
						extra_info = str(p_sig)
						break

	if multiplayer.has_multiplayer_peer():
		rpc_aplicar_objeto.rpc(pid, tipo_obj, idx_slot, extra_info, int(st["vidas"]), recamara.duplicate())
	else:
		rpc_aplicar_objeto(pid, tipo_obj, idx_slot, extra_info, int(st["vidas"]), recamara.duplicate())

@rpc("call_local", "reliable")
func rpc_aplicar_objeto(pid: int, tipo_obj: String, idx_slot: int, extra_info: String, nuevas_vidas: int, nueva_recamara: Array):
	esperando_animacion = true
	_tiempo_turno_restante = -1.0
	_limpiar_seleccion_actual()
	estado_jugadores[pid]["slots"][idx_slot] = ""
	estado_jugadores[pid]["vidas"] = nuevas_vidas
	var copia_recamara := nueva_recamara.duplicate()
	recamara.clear()
	for c in copia_recamara:
		recamara.append(str(c))
	_reconstruir_interactivos_3d()

	lbl_sub_top.text = ""
	match tipo_obj:
		"LUPA":
			_reproducir_sfx("LUPA", 0.96, 1.06, -1.0)
			await _animar_objeto_lupa(pid, extra_info)
		"PRESION":
			_reproducir_sfx("PRESION", 0.92, 1.02, -1.0)
			multiplicador_dano = 2
			await _animar_objeto_presion(pid)
		"ZANAHORIA":
			_reproducir_sfx("ZANAHORIA", 0.95, 1.08, -2.0)
			await _animar_objeto_zanahoria(pid)
		"REFRESCO":
			_reproducir_sfx("REFRESCO", 0.94, 1.05, -2.0)
			await _animar_objeto_refresco(pid, extra_info)
		"SALTAR":
			_reproducir_sfx("SALTAR", 0.90, 1.04, -2.0)
			var id_atado = int(extra_info)
			await _animar_objeto_cuerda(id_atado)
		"TELEFONO":
			_reproducir_sfx("TELEFONO", 0.97, 1.03, -2.0)
			if pid == mi_id_asiento and not estado_jugadores[pid]["es_bot"]:
				var partes := extra_info.split("|")
				var idx_b := int(partes[0]) if partes.size() >= 1 else 0
				var tipo_b := str(partes[1]) if partes.size() >= 2 else "NO_CARGADA"
				var ordinales := ["Primera", "Segunda", "Tercera", "Cuarta", "Quinta", "Sexta", "Séptima", "Octava"]
				var nom_ord: String = ordinales[clampi(idx_b, 0, ordinales.size() - 1)]
				_mostrar_aviso_telefono_animado(nom_ord, tipo_b)
			await _animar_objeto_telefono(pid)
		"INVERSOR":
			_reproducir_sfx("INVERSOR", 0.95, 1.06, -2.0)
			await _animar_objeto_inversor(pid)
		"HERRADURA":
			_reproducir_sfx("HERRADURA", 0.94, 1.04, -1.0)
			estado_jugadores[pid]["escudo_herradura"] = true
			await _animar_objeto_herradura(pid)
		"ARPON":
			_reproducir_sfx("ARPON", 0.90, 1.02, -1.0)
			var id_marcado := int(extra_info)
			if estado_jugadores.has(id_marcado):
				estado_jugadores[id_marcado]["marcado_pyke"] = true
			await _animar_objeto_arpon(pid, id_marcado)

	_actualizar_etiquetas_3d()
	_actualizar_marcador_vidas_3d()
	esperando_animacion = false
	camara_bloqueada_disparo = false

	# Solo pasar a la siguiente ronda si ya se acabaron TODAS las balas de la escopeta
	if recamara.is_empty():
		if Network.es_autoridad_lobby():
			ronda_actual += 1
			_iniciar_nueva_ronda_host()
		return
	if not partida_terminada and not orden_turnos.is_empty():
		var p_act = orden_turnos[idx_turno % orden_turnos.size()]
		if not estado_jugadores[p_act]["es_bot"]:
			_tiempo_turno_restante = TIEMPO_LIMITE_TURNO
			_turno_timeout_disparado = false

	# Mantener el turno activo para poder usar más objetos o disparar
	var pid_activo = orden_turnos[idx_turno % orden_turnos.size()]
	if pid_activo == mi_id_asiento and not estado_jugadores[pid_activo]["es_bot"]:
		lbl_turno_top.text = "ES TU TURNO"
	_reconstruir_interactivos_3d()

func _animar_objeto_lupa(pid: int, tipo_bala: String):
	var av = avatares.get(pid)
	if av and is_instance_valid(av) and pid != mi_id_asiento:
		av.establecer_animacion("sentado_bola_adivinar")
	var pos_asiento: Vector3 = posiciones_asientos.get(pid, {}).get("pos", Vector3(0, 0.8, 1.7))
	var dir_centro := Vector3(-pos_asiento.x, 0, -pos_asiento.z).normalized()
	var mostrar_secreto := tipo_bala if (pid == mi_id_asiento and not estado_jugadores[pid]["es_bot"]) else ""
	var bola := OBJETOS_3D_SCRIPT.crear_objeto("LUPA", mostrar_secreto)
	contenedor_particulas.add_child(bola)
	bola.global_position = pos_asiento + dir_centro * 0.40 + Vector3(0, 0.16, 0)
	bola.scale = Vector3.ONE * 1.12

	var tw := create_tween()
	tw.tween_property(bola, "global_position:y", pos_asiento.y + 0.25, 0.45).set_trans(Tween.TRANS_SINE)
	tw.tween_interval(1.5)
	await tw.finished
	if is_instance_valid(bola):
		bola.queue_free()
	if av and is_instance_valid(av) and pid != mi_id_asiento:
		av.establecer_animacion("sentado_idle")

func _animar_objeto_refresco(pid: int, tipo_bala: String):
	var av = avatares.get(pid)
	if av and is_instance_valid(av) and pid != mi_id_asiento:
		av.establecer_animacion("sentado_refresco")
	var pos_orig = pivote_arma.position
	var rot_orig = pivote_arma.rotation

	var pos_asiento: Vector3 = posiciones_asientos.get(pid, {}).get("pos", Vector3(0, 0.8, 1.7))
	var dir_centro := Vector3(-pos_asiento.x, 0, -pos_asiento.z).normalized()
	var lata := OBJETOS_3D_SCRIPT.crear_objeto("REFRESCO")
	contenedor_particulas.add_child(lata)
	lata.global_position = pos_asiento + dir_centro * 0.42 + Vector3(0, 0.28, 0)
	var tw_lata := create_tween()
	tw_lata.tween_property(lata, "global_position", pos_asiento + dir_centro * 0.22 + Vector3(0, 0.62, 0), 0.55)
	tw_lata.parallel().tween_property(lata, "rotation_degrees:x", -35.0, 0.55)
	tw_lata.tween_interval(0.75)
	await tw_lata.finished
	if is_instance_valid(lata):
		lata.queue_free()

	var tw_up = create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw_up.tween_property(pivote_arma, "position:y", 1.24, 0.25)
	tw_up.tween_property(pivote_arma, "rotation_degrees:z", 42.0, 0.25)
	await tw_up.finished

	var bala_exp := _crear_visual_carga(tipo_bala)
	contenedor_particulas.add_child(bala_exp)
	bala_exp.global_position = pivote_arma.global_position + Vector3(0.05, 0.12, 0)

	var tw_exp = create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw_exp.tween_property(bala_exp, "global_position", Vector3(0.32, 1.02, 0.25), 0.45)
	tw_exp.tween_property(bala_exp, "rotation_degrees", Vector3(90, 45, 70), 0.45)
	await tw_exp.finished

	await get_tree().create_timer(0.9).timeout
	if is_instance_valid(bala_exp):
		bala_exp.queue_free()

	var tw_down = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE)
	tw_down.tween_property(pivote_arma, "position", pos_orig, 0.30)
	tw_down.tween_property(pivote_arma, "rotation", rot_orig, 0.30)
	await tw_down.finished
	if av and is_instance_valid(av) and pid != mi_id_asiento:
		av.establecer_animacion("sentado_idle")

func _animar_objeto_cuerda(pid_objetivo: int):
	var av = avatares.get(pid_objetivo)
	if not av or not is_instance_valid(av):
		await get_tree().create_timer(0.6).timeout
		return
	_quitar_visual_cuerda_avatar(pid_objetivo)
	if pid_objetivo != mi_id_asiento:
		av.establecer_animacion("sentado_cadenas_atado")
	var cadenas := OBJETOS_3D_SCRIPT.crear_objeto("SALTAR")
	cadenas.name = "AroCuerda"
	cadenas.scale = Vector3(0.1, 0.1, 0.1)
	av.add_child(cadenas)
	cadenas.global_position = av.global_position + av.obtener_centro_munecas_local()
	var tw = create_tween().set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(cadenas, "scale", Vector3.ONE * 1.35, 0.6)
	await tw.finished

func _quitar_visual_cuerda_avatar(pid_objetivo: int):
	var av = avatares.get(pid_objetivo)
	if av and is_instance_valid(av):
		var aro = av.get_node_or_null("AroCuerda")
		if aro:
			aro.queue_free()
		if pid_objetivo != mi_id_asiento and int(estado_jugadores.get(pid_objetivo, {}).get("vidas", 0)) > 0:
			av.establecer_animacion("sentado_cadenas_soltar")
			get_tree().create_timer(2.2).timeout.connect(func():
				if is_instance_valid(av) and int(estado_jugadores.get(pid_objetivo, {}).get("vidas", 0)) > 0:
					av.establecer_animacion("sentado_idle")
			)

func _animar_objeto_zanahoria(pid: int):
	var av = avatares.get(pid)
	var pos_dest = av.global_position + Vector3(0, 0.8, 0) if av and is_instance_valid(av) else Vector3(0, 1.3, 1.2)
	var part := CPUParticles3D.new()
	part.position = pos_dest
	part.amount = 24
	part.lifetime = 0.8
	part.one_shot = true
	part.explosiveness = 0.85
	part.spread = 180.0
	part.initial_velocity_min = 1.5
	part.initial_velocity_max = 3.2
	var m := SphereMesh.new()
	m.radius = 0.05
	m.height = 0.10
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.35, 1.0, 0.55)
	mat.emission_enabled = true
	mat.emission = Color(0.35, 1.0, 0.55) * 0.6
	m.material = mat
	part.mesh = m
	contenedor_particulas.add_child(part)
	part.emitting = true
	var pos_asiento: Vector3 = posiciones_asientos.get(pid, {}).get("pos", Vector3(0, 0.8, 1.7))
	var dir_centro := Vector3(-pos_asiento.x, 0, -pos_asiento.z).normalized()
	var dir_lat := Vector3(-dir_centro.z, 0, dir_centro.x).normalized()
	var plato := OBJETOS_3D_SCRIPT.crear_objeto("ZANAHORIA")
	contenedor_particulas.add_child(plato)
	plato.global_position = pos_asiento + dir_centro * 0.34 + dir_lat * 0.10 + Vector3(0, 0.36, 0)
	if av and is_instance_valid(av) and pid != mi_id_asiento:
		av.establecer_animacion("sentado_comer")
		await get_tree().create_timer(1.85).timeout
		if is_instance_valid(av):
			av.establecer_animacion("sentado_idle")
	else:
		await get_tree().create_timer(1.1).timeout
	if is_instance_valid(plato):
		plato.queue_free()
	if is_instance_valid(part):
		part.queue_free()

func _mostrar_aviso_telefono_animado(nom_ord: String, tipo_b: String):
	if not _lbl_telefono_aviso:
		return
	_lbl_telefono_aviso.pivot_offset = _lbl_telefono_aviso.size * 0.5
	_lbl_telefono_aviso.text = "%s bala..." % nom_ord
	_lbl_telefono_aviso.modulate = Color(0.86, 0.96, 1.0, 0.0)
	_lbl_telefono_aviso.scale = Vector2(0.88, 0.88)
	_lbl_telefono_aviso.visible = true

	var tw1 := create_tween().set_parallel(true)
	tw1.tween_property(_lbl_telefono_aviso, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_SINE)
	tw1.tween_property(_lbl_telefono_aviso, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tw1.finished

	await get_tree().create_timer(0.75).timeout
	if not is_instance_valid(_lbl_telefono_aviso):
		return

	var es_cargada := (tipo_b == "CARGADA")
	_lbl_telefono_aviso.text = "¡Cargada!" if es_cargada else "¡Vacía!"
	_lbl_telefono_aviso.modulate = Color(1.0, 0.26, 0.30, 1.0) if es_cargada else Color(0.64, 0.86, 1.0, 1.0)
	_lbl_telefono_aviso.scale = Vector2(1.32, 1.32)

	var tw2 := create_tween()
	tw2.tween_property(_lbl_telefono_aviso, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw2.tween_interval(1.05)
	tw2.tween_property(_lbl_telefono_aviso, "modulate:a", 0.0, 0.32).set_trans(Tween.TRANS_SINE)
	await tw2.finished
	if is_instance_valid(_lbl_telefono_aviso):
		_lbl_telefono_aviso.visible = false
		_lbl_telefono_aviso.scale = Vector2.ONE

func _animar_objeto_telefono(pid: int):
	var av = avatares.get(pid)
	var pos_asiento: Vector3 = posiciones_asientos.get(pid, {}).get("pos", Vector3(0, 0.8, 1.7))
	var dir_centro := Vector3(-pos_asiento.x, 0, -pos_asiento.z).normalized()
	var tel := OBJETOS_3D_SCRIPT.crear_objeto("TELEFONO")
	contenedor_particulas.add_child(tel)
	tel.global_position = pos_asiento + dir_centro * 0.52 + Vector3(0, 0.20, 0)
	tel.scale = Vector3.ONE * 1.55
	if posiciones_asientos.has(pid):
		tel.rotation.y = float(posiciones_asientos[pid]["rot_y"])

	var auricular = tel.get_node_or_null("Auricular")
	if av and is_instance_valid(av) and pid != mi_id_asiento:
		av.establecer_animacion("sentado_telefono")
	if auricular:
		var dir_lat_t := Vector3(-dir_centro.z, 0, dir_centro.x).normalized()
		var pos_oreja := pos_asiento - dir_lat_t * 0.25 + dir_centro * 0.14 + Vector3(0, 0.62, 0)
		var tw_a := create_tween().set_parallel(true)
		tw_a.tween_property(auricular, "global_position", pos_oreja, 0.45).set_trans(Tween.TRANS_SINE)
		tw_a.tween_property(auricular, "rotation_degrees", Vector3(12, 18, 92), 0.45).set_trans(Tween.TRANS_SINE)
		await tw_a.finished
		await get_tree().create_timer(1.1).timeout
	else:
		await get_tree().create_timer(1.4).timeout

	_reproducir_sfx("TELEFONO_COLGAR", 0.96, 1.04, -2.0)
	if is_instance_valid(tel):
		tel.queue_free()
	if av and is_instance_valid(av) and pid != mi_id_asiento:
		av.establecer_animacion("sentado_idle")

func _animar_objeto_inversor(pid: int):
	var av = avatares.get(pid)
	var pos_asiento: Vector3 = posiciones_asientos.get(pid, {}).get("pos", Vector3(0, 0.8, 1.7))
	var dir_centro := Vector3(-pos_asiento.x, 0, -pos_asiento.z).normalized()
	var dj := OBJETOS_3D_SCRIPT.crear_objeto("INVERSOR")
	contenedor_particulas.add_child(dj)
	dj.global_position = pos_asiento + dir_centro * 0.38 + Vector3(0, 0.34, 0)
	dj.scale = Vector3.ONE * 1.25
	if posiciones_asientos.has(pid):
		dj.rotation.y = float(posiciones_asientos[pid]["rot_y"])

	if av and is_instance_valid(av) and pid != mi_id_asiento:
		av.establecer_animacion("sentado_inversor_dj")

	var plato_l = dj.get_node_or_null("PlatoIzq")
	var plato_r = dj.get_node_or_null("PlatoDer")
	var tw := create_tween().set_parallel(true)
	if plato_l:
		tw.tween_property(plato_l, "rotation_degrees:y", 720.0, 1.1).set_trans(Tween.TRANS_CUBIC)
	if plato_r:
		tw.tween_property(plato_r, "rotation_degrees:y", -720.0, 1.1).set_trans(Tween.TRANS_CUBIC)
	await tw.finished

	var chispa := CPUParticles3D.new()
	chispa.position = pivote_arma.position + Vector3(0, 0.08, 0)
	chispa.amount = 24
	chispa.lifetime = 0.50
	chispa.one_shot = true
	chispa.explosiveness = 0.9
	chispa.spread = 180.0
	chispa.initial_velocity_min = 1.2
	chispa.initial_velocity_max = 2.6
	var m := SphereMesh.new()
	m.radius = 0.036
	m.height = 0.072
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.68, 0.42, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(0.68, 0.42, 1.0) * 1.2
	m.material = mat
	chispa.mesh = m
	contenedor_particulas.add_child(chispa)
	chispa.emitting = true

	if is_instance_valid(dj):
		dj.queue_free()
	if av and is_instance_valid(av) and pid != mi_id_asiento:
		av.establecer_animacion("sentado_idle")
	get_tree().create_timer(0.6).timeout.connect(chispa.queue_free)

func _animar_objeto_presion(pid: int):
	var prev = pivote_arma.get_node_or_null("AnilloPresionArma")
	if prev: prev.queue_free()

	var av = avatares.get(pid)
	if av and is_instance_valid(av) and pid != mi_id_asiento:
		av.establecer_animacion("sentado_acoplar_gadget")

	var pos_orig := pivote_arma.position
	var rot_orig := pivote_arma.rotation
	var pos_asiento: Vector3 = posiciones_asientos.get(pid, {}).get("pos", Vector3(0, 0.8, 1.7))
	var dir_centro := Vector3(-pos_asiento.x, 0, -pos_asiento.z).normalized()
	var dir_lat := Vector3(-dir_centro.z, 0, dir_centro.x).normalized()
	var rot_base_y := float(posiciones_asientos.get(pid, {}).get("rot_y", 0.0))

	# Paso 1: Coloca la escopeta de lado frente al pecho, inclinada ligeramente hacia arriba y cerca de las manos
	var tw_acercar := create_tween().set_parallel(true)
	tw_acercar.tween_property(pivote_arma, "position", pos_asiento + dir_centro * 0.25 - dir_lat * 0.04 + Vector3(0, 0.34, 0), 0.45).set_trans(Tween.TRANS_SINE)
	tw_acercar.tween_property(pivote_arma, "rotation", Vector3(deg_to_rad(-16.0), rot_base_y + deg_to_rad(72.0), deg_to_rad(12.0)), 0.45).set_trans(Tween.TRANS_SINE)
	await tw_acercar.finished

	# Paso 2: El personaje toma el gadget con la mano más cercana al cañón y lo acopla en la punta
	var gadget := OBJETOS_3D_SCRIPT.crear_objeto("PRESION")
	contenedor_particulas.add_child(gadget)
	gadget.global_position = pos_asiento + dir_centro * 0.30 + dir_lat * 0.24 + Vector3(0, 0.24, 0)
	var destino_canon := pivote_arma.to_global(Vector3(0, -0.009, 0.625))
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(gadget, "global_position", destino_canon, 0.65)
	tw.tween_property(gadget, "global_rotation", pivote_arma.global_rotation, 0.65)
	await tw.finished

	# Paso 3: Ya en posición, se acopla internamente a pivote_arma y vuelve a la mesa
	gadget.queue_free()
	var gadget_acoplado := OBJETOS_3D_SCRIPT.crear_objeto("PRESION")
	gadget_acoplado.name = "AnilloPresionArma"
	gadget_acoplado.position = Vector3(0, -0.009, 0.625)
	pivote_arma.add_child(gadget_acoplado)

	var tw_v := create_tween().set_parallel(true)
	tw_v.tween_property(pivote_arma, "position", pos_orig, 0.38)
	tw_v.tween_property(pivote_arma, "rotation", rot_orig, 0.38)
	await tw_v.finished
	if av and is_instance_valid(av) and pid != mi_id_asiento:
		av.establecer_animacion("sentado_idle")

func _animar_objeto_herradura(pid: int):
	var av = avatares.get(pid)
	var pos_p: Vector3 = posiciones_asientos.get(pid, {}).get("pos", Vector3.ZERO)
	var dir := Vector3(-pos_p.x, 0, -pos_p.z).normalized()
	if dir.length() < 0.01: dir = Vector3(0, 0, -1)

	var obj := OBJETOS_3D_SCRIPT.crear_objeto("HERRADURA")
	obj.position = Vector3(pos_p.x, 1.05, pos_p.z) + dir * 0.45
	obj.scale = Vector3.ONE * 1.35
	add_child(obj)

	var luz := OmniLight3D.new()
	luz.light_color = Color(1.0, 0.85, 0.28)
	luz.light_energy = 2.6
	luz.omni_range = 3.2
	obj.add_child(luz)

	if av and is_instance_valid(av) and pid != mi_id_asiento:
		av.establecer_animacion("sentado_objeto_arriba")

	var tw := create_tween()
	tw.tween_property(obj, "position:y", 1.48, 0.42).set_trans(Tween.TRANS_BACK)
	tw.parallel().tween_property(obj, "rotation:y", TAU, 0.75)
	tw.tween_property(obj, "scale", Vector3.ZERO, 0.25)
	await tw.finished
	obj.queue_free()
	if av and is_instance_valid(av) and pid != mi_id_asiento:
		av.establecer_animacion("sentado_idle")

func _animar_objeto_arpon(pid: int, id_marcado: int):
	var av = avatares.get(pid)
	var av_m = avatares.get(id_marcado)
	var pos_p: Vector3 = posiciones_asientos.get(pid, {}).get("pos", Vector3.ZERO)
	var pos_m: Vector3 = posiciones_asientos.get(id_marcado, {}).get("pos", Vector3.ZERO)
	var rot_orig_p: float = float(posiciones_asientos.get(pid, {}).get("rot_y", 0.0))
	var dir := Vector3(pos_m.x - pos_p.x, 0, pos_m.z - pos_p.z).normalized()
	if dir.length() < 0.01: dir = Vector3(0, 0, -1)

	var obj := OBJETOS_3D_SCRIPT.crear_objeto("ARPON")
	var pos_ini := Vector3(pos_p.x, 1.32, pos_p.z) + dir * 0.32
	var pos_fin := Vector3(pos_m.x, 1.18, pos_m.z) - dir * 0.14
	obj.position = pos_ini
	obj.scale = Vector3.ONE * 1.45
	obj.look_at(pos_fin, Vector3.UP)
	add_child(obj)

	var luz := OmniLight3D.new()
	luz.light_color = Color(0.16, 0.96, 0.68)
	luz.light_energy = 3.2
	luz.omni_range = 3.8
	obj.add_child(luz)

	if av and is_instance_valid(av) and pid != mi_id_asiento:
		av.establecer_animacion("sentado_objeto_frente")
		var tw_g := create_tween()
		tw_g.tween_property(av.modelo_raiz, "rotation:y", atan2(dir.x, dir.z), 0.14).set_trans(Tween.TRANS_SINE)

	# Impulso hacia atrás antes de lanzar el arpón
	var tw_prep := create_tween()
	tw_prep.tween_property(obj, "position", pos_ini - dir * 0.24 + Vector3(0, 0.16, 0), 0.14).set_trans(Tween.TRANS_SINE)
	await tw_prep.finished

	# Lanzamiento en arco hasta clavarse en el personaje objetivo
	var pos_lanz := obj.position
	var tw_fly := create_tween()
	tw_fly.tween_method(func(t: float):
		var p_lin := pos_lanz.lerp(pos_fin, t)
		p_lin.y += sin(t * PI) * 0.42
		obj.position = p_lin
	, 0.0, 1.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw_fly.finished

	# Impacto en el objetivo + chispas espectrales
	if av_m and is_instance_valid(av_m) and id_marcado != mi_id_asiento:
		av_m.animar_impacto()
	var chisp := CPUParticles3D.new()
	chisp.position = pos_fin
	chisp.amount = 18
	chisp.lifetime = 0.45
	chisp.one_shot = true
	chisp.explosiveness = 0.95
	chisp.spread = 160.0
	chisp.initial_velocity_min = 1.8
	chisp.initial_velocity_max = 3.6
	var sm_c := SphereMesh.new()
	sm_c.radius = 0.025
	sm_c.height = 0.05
	var m_c := StandardMaterial3D.new()
	m_c.albedo_color = Color(0.20, 0.98, 0.78)
	m_c.emission_enabled = true
	m_c.emission = Color(0.20, 0.98, 0.78) * 1.6
	sm_c.material = m_c
	chisp.mesh = sm_c
	add_child(chisp)
	chisp.emitting = true
	get_tree().create_timer(0.7).timeout.connect(chisp.queue_free)

	var tw_end := create_tween()
	tw_end.tween_interval(0.35)
	tw_end.tween_property(obj, "scale", Vector3.ZERO, 0.20)
	await tw_end.finished
	obj.queue_free()
	if av and is_instance_valid(av) and pid != mi_id_asiento:
		av.establecer_animacion("sentado_idle")
		var tw_b := create_tween()
		tw_b.tween_property(av.modelo_raiz, "rotation:y", rot_orig_p, 0.22).set_trans(Tween.TRANS_SINE)

func _solicitar_disparo(pid_tirador: int, pid_objetivo: int):
	if esperando_animacion or partida_terminada: return
	arma_seleccionada = false
	hbox_objetivos.visible = false
	_limpiar_texto_inferior()
	if Network.es_autoridad_lobby():
		_procesar_disparo_host(pid_tirador, pid_objetivo)
	else:
		rpc_solicitar_disparo.rpc_id(1, pid_objetivo)

@rpc("any_peer", "reliable")
func rpc_solicitar_disparo(pid_objetivo: int):
	if not Network.es_autoridad_lobby(): return
	var sender = multiplayer.get_remote_sender_id()
	var pid_activo = orden_turnos[idx_turno % orden_turnos.size()]
	if sender == pid_activo:
		_procesar_disparo_host(sender, pid_objetivo)

func _elegir_portador_arma(pid_tirador: int, pid_objetivo: int) -> int:
	if pid_tirador != pid_objetivo:
		return pid_tirador
	var n := orden_turnos.size()
	var idx_t := orden_turnos.find(pid_tirador)
	if idx_t != -1 and n >= 2:
		var idx_enfrente := (idx_t + (n / 2)) % n
		var pid_enfrente := orden_turnos[idx_enfrente]
		var st_e: Dictionary = estado_jugadores.get(pid_enfrente, {})
		if pid_enfrente != pid_tirador and int(st_e.get("vidas", 0)) > 0 and not bool(st_e.get("saltado", false)):
			return pid_enfrente
	# Si el de enfrente está encadenado o eliminado, elegir aleatoriamente un jugador de los costados
	var candidatos: Array[int] = []
	for pid in orden_turnos:
		if pid == pid_tirador: continue
		var st_c: Dictionary = estado_jugadores.get(pid, {})
		if int(st_c.get("vidas", 0)) > 0 and not bool(st_c.get("saltado", false)):
			candidatos.append(pid)
	if not candidatos.is_empty():
		return candidatos[randi() % candidatos.size()]
	for pid in orden_turnos:
		if pid != pid_tirador and int(estado_jugadores.get(pid, {}).get("vidas", 0)) > 0:
			return pid
	return pid_tirador

func _procesar_disparo_host(pid_tirador: int, pid_objetivo: int):
	if recamara.is_empty() or partida_terminada: return
	var carga = str(recamara.pop_front())
	ia_sabe_carga_actual = ""

	var dano := 0
	var bloqueado_herradura := false
	var ejecutado_pyke := false
	if carga == "CARGADA":
		dano = 1 * multiplicador_dano
		if bool(estado_jugadores[pid_objetivo].get("marcado_pyke", false)):
			dano += 1
			estado_jugadores[pid_objetivo]["marcado_pyke"] = false
		if bool(estado_jugadores[pid_objetivo].get("escudo_herradura", false)):
			dano = 0
			estado_jugadores[pid_objetivo]["escudo_herradura"] = false
			bloqueado_herradura = true
	multiplicador_dano = 1

	var vidas_antes := int(estado_jugadores[pid_objetivo]["vidas"])
	var vidas_tras_impacto := maxi(0, vidas_antes - dano)
	# Regla única de Muelle de Aguas Turbias:
	# - A 3 vidas: aviso con Pyke_Original_W_SFX_0 y aparición parcial en el agua
	# - A 2 vidas: alerta crítica con Pyke_Original_W_SFX_1
	# - Estando en <= 2 vidas y recibiendo cualquier daño (o bajando de 2): Pyke lo ejecuta
	if escenario_actual == "AGUAS_TURBIAS" and dano > 0 and (vidas_antes <= 2 or (vidas_tras_impacto > 0 and vidas_tras_impacto < 2)):
		ejecutado_pyke = true
		vidas_tras_impacto = 0
	var aviso_pyke_agua := (escenario_actual == "AGUAS_TURBIAS" and not ejecutado_pyke and vidas_antes > 3 and vidas_tras_impacto == 3)
	var fijacion_pyke_agua := (escenario_actual == "AGUAS_TURBIAS" and not ejecutado_pyke and not aviso_pyke_agua and vidas_antes > 2 and vidas_tras_impacto == 2)
	estado_jugadores[pid_objetivo]["vidas"] = vidas_tras_impacto

	var conserva_turno = (carga == "NO_CARGADA" and pid_tirador == pid_objetivo)
	if not conserva_turno:
		idx_turno = (idx_turno + 1) % orden_turnos.size()

	var pid_portador := _elegir_portador_arma(pid_tirador, pid_objetivo)
	var tiempo_tension := randf_range(3.0, 5.0)
	if multiplayer.has_multiplayer_peer():
		rpc_ejecutar_disparo.rpc(pid_tirador, pid_portador, pid_objetivo, carga, dano, vidas_tras_impacto, conserva_turno, idx_turno, tiempo_tension, bloqueado_herradura, ejecutado_pyke, aviso_pyke_agua, fijacion_pyke_agua)
	else:
		rpc_ejecutar_disparo(pid_tirador, pid_portador, pid_objetivo, carga, dano, vidas_tras_impacto, conserva_turno, idx_turno, tiempo_tension, bloqueado_herradura, ejecutado_pyke, aviso_pyke_agua, fijacion_pyke_agua)

@rpc("call_local", "reliable")
func rpc_ejecutar_disparo(pid_tirador: int, pid_portador: int, pid_objetivo: int, carga: String, dano: int, vidas_restantes: int, conserva_turno: bool, nuevo_idx_turno: int, tiempo_tension: float = 3.8, bloqueado_herradura: bool = false, ejecutado_pyke: bool = false, aviso_pyke_agua: bool = false, fijacion_pyke_agua: bool = false):
	esperando_animacion = true
	_tiempo_turno_restante = -1.0
	if pid_objetivo == mi_id_asiento or pid_tirador == mi_id_asiento or aviso_pyke_agua or fijacion_pyke_agua or ejecutado_pyke:
		camara_bloqueada_disparo = true
	_limpiar_seleccion_actual()
	for lbl in labels_objetivo_avatar.values():
		if is_instance_valid(lbl): lbl.visible = false
	_limpiar_texto_inferior()
	idx_turno = nuevo_idx_turno
	# Si será ejecutado por Pyke, mostrar primero 1 vida restante tras el disparo durante la tensión previa
	estado_jugadores[pid_objetivo]["vidas"] = 1 if ejecutado_pyke else vidas_restantes

	var av_port = avatares.get(pid_portador)
	var av_obj = avatares.get(pid_objetivo)
	var pos_port: Vector3 = posiciones_asientos.get(pid_portador, {}).get("pos", Vector3.ZERO)
	var pos_obj: Vector3 = posiciones_asientos.get(pid_objetivo, {}).get("pos", Vector3.ZERO)
	var rot_orig_port: float = float(posiciones_asientos.get(pid_portador, {}).get("rot_y", 0.0))
	var rot_orig_obj: float = float(posiciones_asientos.get(pid_objetivo, {}).get("rot_y", 0.0))

	var es_finisher_spica := (escenario_actual == "SPICA" and not ejecutado_pyke and not bloqueado_herradura and carga == "CARGADA" and vidas_restantes <= 0 and pid_portador != pid_objetivo)
	if es_finisher_spica:
		await _animar_finisher_spica(pid_portador, pid_objetivo, av_port, av_obj, pos_port, pos_obj)
		var anillo_p = pivote_arma.get_node_or_null("AnilloPresionArma")
		if anillo_p:
			anillo_p.queue_free()
		lbl_sub_top.text = ""
	else:
		# 1. El portador toma el arma a la altura de sus manos y se gira hacia el objetivo; el objetivo voltea a verlo
		if pid_portador != mi_id_asiento and av_port and is_instance_valid(av_port):
			av_port.establecer_animacion("sentado_apuntar")
			var dir_t := (pos_obj - pos_port) if pid_portador != pid_objetivo else Vector3(-pos_port.x, 0, -pos_port.z)
			var ang_port := atan2(dir_t.x, dir_t.z)
			var tw_g := create_tween().set_parallel(true)
			tw_g.tween_property(av_port.modelo_raiz, "rotation:y", ang_port, 0.55).set_trans(Tween.TRANS_SINE)
			var dir_hor := Vector3(dir_t.x, 0, dir_t.z).normalized()
			var pos_manos := pos_port + dir_hor * 0.34 + Vector3(0, 0.36, 0)
			tw_g.tween_property(pivote_arma, "rotation:y", ang_port, 0.55).set_trans(Tween.TRANS_SINE)
			tw_g.tween_property(pivote_arma, "position", pos_manos, 0.55).set_trans(Tween.TRANS_SINE)

			if pid_objetivo != mi_id_asiento and pid_objetivo != pid_portador and av_obj and is_instance_valid(av_obj):
				var dir_o := pos_port - pos_obj
				var ang_obj := atan2(dir_o.x, dir_o.z)
				tw_g.tween_property(av_obj.modelo_raiz, "rotation:y", ang_obj, 0.55).set_trans(Tween.TRANS_SINE)
				av_obj.establecer_expresion("sorpresa")
			await tw_g.finished
		else:
			# El jugador local toma la escopeta a la altura de sus manos (debajo de la cámara) para disparar a un rival
			var dir_l := (pos_obj - pos_port)
			var ang_l := atan2(dir_l.x, dir_l.z)
			var dir_hor_l := Vector3(dir_l.x, 0, dir_l.z).normalized()
			var pos_fp := pos_port + dir_hor_l * 0.56 + Vector3(0, 0.48, 0)
			var tw_l := create_tween().set_parallel(true)
			tw_l.tween_property(pivote_arma, "position", pos_fp, 0.55).set_trans(Tween.TRANS_SINE)
			tw_l.tween_property(pivote_arma, "rotation:y", ang_l, 0.55).set_trans(Tween.TRANS_SINE)
			if pid_objetivo != mi_id_asiento and av_obj and is_instance_valid(av_obj):
				var dir_o := pos_port - pos_obj
				tw_l.tween_property(av_obj.modelo_raiz, "rotation:y", atan2(dir_o.x, dir_o.z), 0.55).set_trans(Tween.TRANS_SINE)
				av_obj.establecer_expresion("impacto")
			await tw_l.finished

		# 2. Pausa de tensión (total 3-5s): enfoca al portador si te disparan, y vibra leve tanto para el objetivo como para quien dispara
		var espera_tension := maxf(2.4, tiempo_tension - 0.55)
		if pid_objetivo == mi_id_asiento:
			if pid_portador != mi_id_asiento:
				await _enfocar_camara_hacia(pid_portador)
				await _vibrar_camara_tension(maxf(1.5, espera_tension - 0.35))
			else:
				await _vibrar_camara_tension(espera_tension)
		elif pid_tirador == mi_id_asiento:
			if pid_objetivo != mi_id_asiento:
				await _enfocar_camara_hacia(pid_objetivo)
				await _vibrar_camara_tension(maxf(1.5, espera_tension - 0.35))
			else:
				await _vibrar_camara_tension(espera_tension)
		else:
			await get_tree().create_timer(espera_tension).timeout

		var anillo_p = pivote_arma.get_node_or_null("AnilloPresionArma")
		if anillo_p:
			anillo_p.queue_free()

		# 3. Retroceso del arma al apretar el gatillo
		var y_base_arma := pivote_arma.position.y
		var tw_rec = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw_rec.tween_property(pivote_arma, "position:y", y_base_arma + 0.08, 0.07)
		tw_rec.tween_property(pivote_arma, "position:y", y_base_arma, 0.18)

		lbl_sub_top.text = ""
	if es_finisher_spica:
		pass
	elif carga == "NO_CARGADA":
		_reproducir_sfx("disparo_vacio", 0.94, 1.06, -5.0)
		_lanzar_humo_vacio()
		await get_tree().create_timer(0.65).timeout
	else:
		_reproducir_sfx("disparo_cargado", 0.92, 1.04, -15.0)
		_lanzar_particulas_disparo(carga, pid_objetivo)
		if bloqueado_herradura:
			estado_jugadores[pid_objetivo]["escudo_herradura"] = false
			await get_tree().create_timer(0.85).timeout
		else:
			estado_jugadores[pid_objetivo]["marcado_pyke"] = false
			if pid_objetivo == mi_id_asiento:
				await _efecto_flashazo_impacto_local()
			elif av_obj and is_instance_valid(av_obj):
				if not ejecutado_pyke and vidas_restantes <= 0:
					await _animar_eliminacion_t_pose_vuelo(av_obj, pos_port, pos_obj)
				else:
					av_obj.establecer_animacion("sentado_dano")
					av_obj.animar_impacto()
					await get_tree().create_timer(0.85).timeout

	_actualizar_etiquetas_3d()
	_actualizar_marcador_vidas_3d()

	# 4. Expulsar casquillo de la escopeta y devolver el arma al centro de la mesa
	await _animar_expulsion_casquillo(carga, pid_portador)

	var tw_ret := create_tween().set_parallel(true)
	tw_ret.tween_property(pivote_arma, "position", Vector3(0, 1.06, 0), 0.38).set_trans(Tween.TRANS_SINE)
	tw_ret.tween_property(pivote_arma, "rotation:y", 0.38, 0.38).set_trans(Tween.TRANS_SINE)
	if av_port and is_instance_valid(av_port) and pid_portador != mi_id_asiento:
		av_port.establecer_animacion("sentado_idle")
		tw_ret.tween_property(av_port.modelo_raiz, "rotation:y", rot_orig_port, 0.35)
	if av_obj and is_instance_valid(av_obj) and pid_objetivo != mi_id_asiento and (ejecutado_pyke or vidas_restantes > 0):
		av_obj.establecer_animacion("sentado_idle")
		tw_ret.tween_property(av_obj.modelo_raiz, "rotation:y", rot_orig_obj, 0.35)
	if (pid_objetivo == mi_id_asiento or pid_tirador == mi_id_asiento) and not modo_espectador and not es_finisher_spica:
		tw_ret.tween_method(func(t_v: float):
			yaw_offset = lerpf(yaw_offset, 0.0, t_v)
			pitch_offset = lerpf(pitch_offset, -0.34, t_v)
			_aplicar_rotacion_camara()
		, 0.0, 1.0, 0.35)
	await tw_ret.finished

	# 5. Si llegó a 3 vidas en Muelle de Aguas Turbias, Pyke asoma parcialmente en el agua; si quedó en rango letal, ejecución
	var cb_enfocar_pyke := func(punto: Vector3, dur: float):
		if modo_espectador:
			return
		var d := punto - camara.global_position
		var horiz := Vector2(d.x, d.z).length()
		if horiz < 0.15:
			var tw_c0 := create_tween()
			tw_c0.tween_method(func(tv: float):
				yaw_offset = lerpf(yaw_offset, 0.0, tv)
				pitch_offset = lerpf(pitch_offset, -0.46, tv)
				_aplicar_rotacion_camara()
			, 0.0, 1.0, dur)
			return
		var yaw_mundo := atan2(-d.x, -d.z)
		var delta_yaw := wrapf(yaw_mundo - (yaw_base_camara + yaw_offset), -PI, PI)
		var yaw_dest := yaw_offset + delta_yaw
		var pitch_dest := clampf(atan2(d.y, horiz), -0.58, 0.18)
		var yaw_ini := yaw_offset
		var pitch_ini := pitch_offset
		var tw_c := create_tween()
		tw_c.tween_method(func(tv: float):
			yaw_offset = lerpf(yaw_ini, yaw_dest, tv)
			pitch_offset = lerpf(pitch_ini, pitch_dest, tv)
			_aplicar_rotacion_camara()
		, 0.0, 1.0, dur).set_trans(Tween.TRANS_SINE)

	if aviso_pyke_agua and habitacion_spica and habitacion_spica.has_method("animar_aviso_pyke_agua"):
		await habitacion_spica.animar_aviso_pyke_agua(avatares, posiciones_asientos, mi_id_asiento, cb_enfocar_pyke)
		if not modo_espectador:
			var yaw_av_ini := yaw_offset
			var pitch_av_ini := pitch_offset
			var tw_av_back := create_tween()
			tw_av_back.tween_method(func(tv: float):
				yaw_offset = lerpf(yaw_av_ini, 0.0, tv)
				pitch_offset = lerpf(pitch_av_ini, -0.34, tv)
				_aplicar_rotacion_camara()
			, 0.0, 1.0, 0.42).set_trans(Tween.TRANS_SINE)
			await tw_av_back.finished

	if fijacion_pyke_agua and habitacion_spica and habitacion_spica.has_method("animar_fijacion_pyke"):
		await habitacion_spica.animar_fijacion_pyke(pos_obj, avatares, posiciones_asientos, mi_id_asiento, cb_enfocar_pyke)
		if not modo_espectador:
			var yaw_fij_ini := yaw_offset
			var pitch_fij_ini := pitch_offset
			var tw_fij_back := create_tween()
			tw_fij_back.tween_method(func(tv: float):
				yaw_offset = lerpf(yaw_fij_ini, 0.0, tv)
				pitch_offset = lerpf(pitch_fij_ini, -0.34, tv)
				_aplicar_rotacion_camara()
			, 0.0, 1.0, 0.42).set_trans(Tween.TRANS_SINE)
			await tw_fij_back.finished

	if ejecutado_pyke and habitacion_spica and habitacion_spica.has_method("animar_ejecucion_pyke"):
		lbl_sub_top.text = ""
		habitacion_spica.actualizar_marca_jugador(pid_objetivo, pos_obj, false)
		await habitacion_spica.animar_ejecucion_pyke(
			pos_obj,
			av_obj if pid_objetivo != mi_id_asiento else null,
			clampf(tiempo_tension, 3.0, 5.0),
			cb_enfocar_pyke,
			pid_objetivo == mi_id_asiento,
			camara,
			func(): _activar_vista_espectador(),
			avatares,
			posiciones_asientos,
			mi_id_asiento,
			pid_objetivo
		)
		estado_jugadores[pid_objetivo]["vidas"] = 0
		lbl_sub_top.text = "MODO ESPECTADOR" if modo_espectador else ""
		_actualizar_etiquetas_3d()
		_actualizar_marcador_vidas_3d()
		if pid_objetivo == mi_id_asiento:
			if not modo_espectador:
				_activar_vista_espectador()
		elif not modo_espectador:
			var yaw_fin_ini := yaw_offset
			var pitch_fin_ini := pitch_offset
			var tw_cam_back := create_tween()
			tw_cam_back.tween_method(func(tv: float):
				yaw_offset = lerpf(yaw_fin_ini, 0.0, tv)
				pitch_offset = lerpf(pitch_fin_ini, -0.34, tv)
				_aplicar_rotacion_camara()
			, 0.0, 1.0, 0.45).set_trans(Tween.TRANS_SINE)
			await tw_cam_back.finished
	elif pid_objetivo == mi_id_asiento and vidas_restantes <= 0 and not modo_espectador:
		_activar_vista_espectador()

	esperando_animacion = false
	camara_bloqueada_disparo = false

	var vivos: Array[int] = []
	for pid in orden_turnos:
		if estado_jugadores[pid]["vidas"] > 0:
			vivos.append(pid)

	if vivos.size() <= 1:
		partida_terminada = true
		var id_gan = vivos[0] if vivos.size() == 1 else orden_turnos[0]
		var av_gan = avatares.get(id_gan)
		if av_gan and is_instance_valid(av_gan):
			av_gan.animar_victoria()
		if escenario_actual == "AGUAS_TURBIAS" and habitacion_spica and habitacion_spica.has_method("animar_victoria_pyke"):
			# Esperar brevemente para que el último jugador ejecutado termine de asentarse en modo espectador
			await get_tree().create_timer(2.2).timeout
			var pos_gan: Vector3 = posiciones_asientos.get(id_gan, {}).get("pos", Vector3.ZERO)
			await habitacion_spica.animar_victoria_pyke(pos_gan, avatares, posiciones_asientos, mi_id_asiento, cb_enfocar_pyke)
		lbl_ganador.text = "GANADORA: %s" % estado_jugadores[id_gan]["nombre"].to_upper()
		panel_fin.visible = true
		return

	_preparar_turno_actual()

func _exit_tree():
	Engine.time_scale = 1.0

func _animar_finisher_spica(pid_portador: int, pid_objetivo: int, av_port: Node3D, av_obj: Node3D, pos_port: Vector3, pos_obj: Vector3):
	var cam_pos_ini := camara.position
	var cam_fov_ini := camara.fov
	var dir_ej_a_vic := (pos_obj - pos_port).normalized()
	var dir_centro_ej := Vector3(-pos_port.x, 0.0, -pos_port.z).normalized()
	var dir_centro_vic := Vector3(-pos_obj.x, 0.0, -pos_obj.z).normalized()
	var lado_ej := Vector3(-dir_ej_a_vic.z, 0.0, dir_ej_a_vic.x)
	var lado_vic := Vector3(-dir_centro_vic.z, 0.0, dir_centro_vic.x)
	var yaw_hacia_vic := atan2(dir_ej_a_vic.x, dir_ej_a_vic.z)

	# Si el ejecutor o la víctima es el jugador local, crear avatar temporal visible para la cinemática
	var av_temp_port: Node3D = null
	var av_temp_obj: Node3D = null
	if (not av_port or not is_instance_valid(av_port)) and estado_jugadores.has(pid_portador):
		av_temp_port = ESCENA_CHIBI.instantiate()
		if not Network.modo_graficos_ligero:
			av_temp_port.set_script(load("res://scripts/PersonajeChibi3D_Full.gd"))
		contenedor_jugadores.add_child(av_temp_port)
		av_temp_port.position = pos_port
		var info_p = estado_jugadores[pid_portador]
		av_temp_port.configurar(pid_portador, info_p["nombre"], info_p["personaje_idx"], false)
		if av_temp_port.label_nombre: av_temp_port.label_nombre.visible = false
		av_temp_port.establecer_sentado(true)
		av_port = av_temp_port
	if (not av_obj or not is_instance_valid(av_obj)) and estado_jugadores.has(pid_objetivo):
		av_temp_obj = ESCENA_CHIBI.instantiate()
		if not Network.modo_graficos_ligero:
			av_temp_obj.set_script(load("res://scripts/PersonajeChibi3D_Full.gd"))
		contenedor_jugadores.add_child(av_temp_obj)
		av_temp_obj.position = pos_obj
		var info_o = estado_jugadores[pid_objetivo]
		av_temp_obj.configurar(pid_objetivo, info_o["nombre"], info_o["personaje_idx"], false)
		if av_temp_obj.label_nombre: av_temp_obj.label_nombre.visible = false
		av_temp_obj.establecer_sentado(true)
		av_obj = av_temp_obj

	# 1. Primer plano en el ejecutor tomando la escopeta (cámara sobre la mesa mirando al ejecutor)
	var pos_escopeta_ej := pos_port + dir_ej_a_vic * 0.56 + Vector3(0.0, 0.45, 0.0)
	if av_port and is_instance_valid(av_port):
		av_port.establecer_animacion("sentado_apuntar")
		av_port.establecer_expresion("seria")
		av_port.modelo_raiz.rotation.y = yaw_hacia_vic
	var tw_toma := create_tween().set_parallel(true)
	tw_toma.tween_property(pivote_arma, "position", pos_escopeta_ej, 0.50).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw_toma.tween_property(pivote_arma, "rotation:y", yaw_hacia_vic, 0.50).set_trans(Tween.TRANS_SINE)

	camara.fov = 38.0
	camara.position = pos_port + dir_centro_ej * 1.12 + Vector3(0.0, 0.70, 0.0)
	camara.look_at(pos_port + Vector3(0.0, 0.62, 0.0), Vector3.UP)
	await get_tree().create_timer(1.0).timeout

	# 2. Apuntado con emoción -> feliz y carga de brillo amarillo en el cañón (cámara dentro del área de la mesa)
	if av_port and is_instance_valid(av_port):
		av_port.establecer_expresion("emocionada")

	var pos_boca := pos_escopeta_ej + dir_ej_a_vic * 0.74 + Vector3(0.0, 0.04, 0.0)
	var esfera_carga := MeshInstance3D.new()
	var sp_c := SphereMesh.new()
	sp_c.radius = 0.085
	sp_c.height = 0.17
	esfera_carga.mesh = sp_c
	var mat_carga := StandardMaterial3D.new()
	mat_carga.albedo_color = Color(1.0, 0.90, 0.25)
	mat_carga.emission_enabled = true
	mat_carga.emission = Color(1.0, 0.86, 0.18)
	mat_carga.emission_energy_multiplier = 0.6
	mat_carga.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	esfera_carga.material_override = mat_carga
	esfera_carga.position = pos_boca
	esfera_carga.scale = Vector3.ONE * 0.15
	contenedor_particulas.add_child(esfera_carga)

	var tw_c := create_tween().set_parallel(true)
	tw_c.tween_property(esfera_carga, "scale", Vector3.ONE * 1.25, 1.25).set_trans(Tween.TRANS_CUBIC)
	tw_c.tween_property(mat_carga, "emission_energy_multiplier", 4.5, 1.25)

	camara.fov = 46.0
	camara.position = pos_port + dir_centro_ej * 0.35 + lado_ej * 0.72 + Vector3(0.0, 0.76, 0.0)
	camara.look_at(pos_obj + Vector3(0.0, 0.56, 0.0), Vector3.UP)

	await get_tree().create_timer(0.60).timeout
	if av_port and is_instance_valid(av_port):
		av_port.establecer_expresion("feliz")
	if av_obj and is_instance_valid(av_obj):
		av_obj.establecer_animacion("sentado_gesto_negar_x")
		av_obj.establecer_expresion("sorpresa")
	await get_tree().create_timer(0.70).timeout

	# 3. Disparo: shake + chispas pequeñas en cañón, cámara lenta y órbita alrededor de la bala en un punto del recorrido
	_reproducir_sfx("disparo_cargado", 0.92, 1.04, -15.0)
	_lanzar_chispas_finisher(pos_boca, Color(1.0, 0.90, 0.30), 16)
	var bala := MeshInstance3D.new()
	var sp_b := SphereMesh.new()
	sp_b.radius = 0.06
	sp_b.height = 0.12
	bala.mesh = sp_b
	bala.material_override = mat_carga
	bala.position = pos_boca
	contenedor_particulas.add_child(bala)
	esfera_carga.queue_free()

	Engine.time_scale = 0.25
	var pos_impacto := pos_obj + Vector3(0.0, 0.60, 0.0)
	var pos_parada_bala := pos_boca.lerp(pos_impacto, 0.50)

	var tw_sh_out := create_tween()
	tw_sh_out.tween_method(func(_t: float):
		camara.h_offset = randf_range(-0.025, 0.025)
		camara.v_offset = randf_range(-0.025, 0.025)
	, 0.0, 1.0, 0.08)
	tw_sh_out.tween_callback(func():
		camara.h_offset = 0.0
		camara.v_offset = 0.0
	)

	var tw_bala_mid := create_tween()
	tw_bala_mid.tween_property(bala, "position", pos_parada_bala, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	camara.fov = 38.0
	var ang_ini := atan2(lado_ej.x, lado_ej.z)
	var tw_orb := create_tween()
	tw_orb.tween_method(func(ang: float):
		var p_cam := pos_parada_bala + Vector3(sin(ang) * 0.58, 0.12, cos(ang) * 0.58)
		camara.position = p_cam
		camara.look_at(pos_parada_bala, Vector3.UP)
	, ang_ini, ang_ini + PI * 1.15, 0.55).set_trans(Tween.TRANS_SINE)
	await tw_orb.finished

	# 4. Primer plano del objetivo preparándose para el impacto (cámara sobre la mesa frente al objetivo)
	if av_obj and is_instance_valid(av_obj):
		av_obj.establecer_animacion("sentado_cadenas_atado")
		av_obj.establecer_expresion("impacto")
	camara.fov = 38.0
	camara.position = pos_obj + dir_centro_vic * 1.10 + lado_vic * 0.20 + Vector3(0.0, 0.68, 0.0)
	camara.look_at(pos_obj + Vector3(0.0, 0.58, 0.0), Vector3.UP)
	await get_tree().create_timer(0.25).timeout

	var tw_bala_imp := create_tween()
	tw_bala_imp.tween_property(bala, "position", pos_impacto, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw_bala_imp.finished
	bala.queue_free()

	# 5. Impacto a velocidad normal: partículas + shake, T-Pose aturdida en el suelo sin encogerse
	Engine.time_scale = 1.0
	_lanzar_chispas_finisher(pos_impacto, Color(1.0, 0.65, 0.18), 24)
	var pos_detras_silla := Vector3(pos_obj.x + dir_ej_a_vic.x * 1.25, 0.16, pos_obj.z + dir_ej_a_vic.z * 1.25)
	if av_obj and is_instance_valid(av_obj):
		av_obj.establecer_sentado(false)
		av_obj.establecer_animacion("t_pose")
		av_obj.establecer_expresion("aturdida")
		av_obj.scale = Vector3.ONE
		var tw_fly := create_tween().set_parallel(true)
		tw_fly.tween_property(av_obj, "position:x", pos_detras_silla.x, 0.50).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw_fly.tween_property(av_obj, "position:z", pos_detras_silla.z, 0.50).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw_fly.tween_property(av_obj.modelo_raiz, "rotation_degrees:x", -88.0, 0.50).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		var tw_arc := create_tween()
		tw_arc.tween_property(av_obj, "position:y", pos_obj.y + 0.45, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw_arc.tween_property(av_obj, "position:y", 0.16, 0.34).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)

	camara.fov = 56.0
	camara.position = pos_obj + dir_centro_vic * 1.70 + lado_vic * 0.70 + Vector3(0.0, 1.05, 0.0)
	camara.look_at(pos_detras_silla + Vector3(0.0, 0.50, 0.0), Vector3.UP)
	var tw_sh := create_tween()
	tw_sh.tween_method(func(_t: float):
		camara.h_offset = randf_range(-0.04, 0.04)
		camara.v_offset = randf_range(-0.04, 0.04)
	, 0.0, 1.0, 0.40)
	tw_sh.tween_callback(func():
		camara.h_offset = 0.0
		camara.v_offset = 0.0
	)
	await get_tree().create_timer(1.1).timeout

	# Limpiar avatar temporal del ejecutor si era local; el objetivo local pasa a espectador tras esto
	if av_temp_port and is_instance_valid(av_temp_port):
		av_temp_port.queue_free()
	if av_temp_obj and is_instance_valid(av_temp_obj):
		avatares[pid_objetivo] = av_temp_obj

	# Devolver la cámara de cada jugador a su punto de vista original
	camara.position = cam_pos_ini
	camara.fov = cam_fov_ini
	if not modo_espectador:
		yaw_offset = 0.0
		pitch_offset = -0.34
		_aplicar_rotacion_camara()
	else:
		camara.look_at(Vector3(0.0, 0.96, 0.0), Vector3.UP)

func _lanzar_chispas_finisher(pos: Vector3, col: Color, cant: int):
	var p := CPUParticles3D.new()
	p.position = pos
	p.amount = cant
	p.lifetime = 0.45
	p.one_shot = true
	p.explosiveness = 0.92
	p.spread = 180.0
	p.initial_velocity_min = 1.8
	p.initial_velocity_max = 4.6
	var sm := SphereMesh.new()
	sm.radius = 0.026
	sm.height = 0.052
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.material = mat
	p.mesh = sm
	contenedor_particulas.add_child(p)
	p.emitting = true
	get_tree().create_timer(0.8).timeout.connect(func():
		if is_instance_valid(p):
			p.queue_free()
	)

func _animar_eliminacion_t_pose_vuelo(av_obj: Node3D, pos_port: Vector3, pos_obj: Vector3):
	av_obj.establecer_animacion("t_pose")
	var dir_h := Vector3(pos_obj.x - pos_port.x, 0.0, pos_obj.z - pos_port.z)
	if dir_h.length() < 0.05:
		dir_h = Vector3(pos_obj.x, 0.0, pos_obj.z)
	dir_h = dir_h.normalized()

	var rb := RigidBody3D.new()
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.45
	pm.friction = 0.55
	rb.physics_material_override = pm
	rb.mass = 1.0
	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.32
	col.shape = sph
	rb.add_child(col)
	add_child(rb)
	rb.global_position = pos_obj + Vector3(0, 0.55, 0)
	rb.apply_central_impulse(dir_h * 5.2 + Vector3(0, 4.4, 0))
	rb.apply_torque_impulse(Vector3(7.0, 10.5, 5.5))
	_cuerpos_eliminados.append({"av": av_obj, "rb": rb})

	await get_tree().create_timer(1.15).timeout

func _enfocar_camara_hacia(pid_objetivo: int):
	if not posiciones_asientos.has(pid_objetivo) or not posiciones_asientos.has(mi_id_asiento): return
	var pos_yo: Vector3 = posiciones_asientos[mi_id_asiento]["pos"]
	var pos_atacante: Vector3 = posiciones_asientos[pid_objetivo]["pos"]
	var dir := pos_atacante - pos_yo
	var yaw_obj := atan2(-dir.x, -dir.z)
	var diff_yaw := wrapf(yaw_obj - yaw_base_camara, -PI, PI)
	var tw := create_tween().set_trans(Tween.TRANS_SINE)
	var y_ini := yaw_offset
	var p_ini := pitch_offset
	tw.tween_method(func(f: float):
		yaw_offset = lerpf(y_ini, diff_yaw, f)
		pitch_offset = lerpf(p_ini, -0.14, f)
		_aplicar_rotacion_camara()
	, 0.0, 1.0, 0.32)
	await tw.finished

func _vibrar_camara_tension(duracion: float):
	var tw := create_tween()
	tw.tween_method(func(f: float):
		var amp := lerpf(0.0005, 0.0075, f * f)
		camara.h_offset = randf_range(-amp, amp)
		camara.v_offset = randf_range(-amp, amp)
	, 0.0, 1.0, duracion)
	await tw.finished
	camara.h_offset = 0.0
	camara.v_offset = 0.0

func _lanzar_humo_vacio():
	if _pool_part_humo and is_instance_valid(_pool_part_humo):
		_pool_part_humo.position = boca_arma.global_position
		_pool_part_humo.restart()
		_pool_part_humo.emitting = true

func _efecto_flashazo_impacto_local():
	flash_disparo.visible = true
	flash_disparo.color = Color(1.0, 0.97, 0.82, 0.0)
	cortina_despertar.visible = true
	cortina_despertar.color = Color(0, 0, 0, 0.0)

	var tw := create_tween()
	tw.tween_property(flash_disparo, "color:a", 0.98, 0.05)
	tw.tween_property(flash_disparo, "color:a", 0.0, 0.16)
	tw.parallel().tween_property(cortina_despertar, "color:a", 1.0, 0.12)
	tw.tween_interval(0.90)
	tw.tween_property(cortina_despertar, "color:a", 0.0, 0.42).set_trans(Tween.TRANS_SINE)
	await tw.finished
	flash_disparo.visible = false
	cortina_despertar.visible = false

func _crear_visual_carga(tipo: String) -> MeshInstance3D:
	var bala := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.026
	cyl.bottom_radius = 0.026
	cyl.height = 0.13
	bala.mesh = cyl
	bala.rotation_degrees.x = 90.0
	var mat := StandardMaterial3D.new()
	if tipo == "CARGADA":
		mat.albedo_color = Color(0.92, 0.20, 0.24)
	else:
		mat.albedo_color = Color(0.55, 0.62, 0.72)
	mat.emission_enabled = true
	mat.emission = mat.albedo_color * 0.45
	bala.material_override = mat
	return bala

func _animar_expulsion_casquillo(carga: String, pid_tirador: int):
	var av_tir = avatares.get(pid_tirador)
	if av_tir and is_instance_valid(av_tir) and pid_tirador != mi_id_asiento:
		av_tir.establecer_animacion("sentado_refresco")

	var cart := _crear_visual_carga(carga)
	contenedor_cargas.add_child(cart)
	cart.global_position = pivote_arma.global_position + Vector3(0, 0.06, 0)

	var destino := Vector3(randf_range(-0.35, 0.35), 1.04, randf_range(-0.35, 0.35))
	var tw := create_tween()
	tw.tween_property(cart, "global_position", (cart.global_position + destino) * 0.5 + Vector3(0, 0.42, 0), 0.18)
	tw.parallel().tween_property(cart, "rotation_degrees:z", 180.0, 0.18)
	tw.tween_property(cart, "global_position", destino, 0.22).set_trans(Tween.TRANS_BOUNCE)
	await tw.finished
	_reproducir_sfx("casquillo", 0.92, 1.12, -7.0)
	get_tree().create_timer(0.6).timeout.connect(cart.queue_free)

func _apuntar_arma_a(pid_objetivo: int):
	if not posiciones_asientos.has(pid_objetivo): return
	var pos_obj: Vector3 = posiciones_asientos[pid_objetivo]["pos"]
	var ang = atan2(pos_obj.x, pos_obj.z)
	var tw = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(pivote_arma, "rotation:y", ang, 0.35)
	await tw.finished

func _lanzar_particulas_disparo(carga: String, pid_objetivo: int):
	var part := _pool_part_cargada if carga == "CARGADA" else _pool_part_amarilla
	if part and is_instance_valid(part):
		part.position = boca_arma.global_position
		if posiciones_asientos.has(pid_objetivo):
			var dir = (posiciones_asientos[pid_objetivo]["pos"] + Vector3(0, 0.85, 0) - boca_arma.global_position).normalized()
			part.direction = dir
		part.restart()
		part.emitting = true

	# Destello real reutilizable para no recompilar shaders de luz en WebGL2 al disparar
	if carga == "CARGADA" and _luz_disparo_reusable and is_instance_valid(_luz_disparo_reusable):
		_luz_disparo_reusable.position = boca_arma.global_position
		_luz_disparo_reusable.light_energy = 7.5
		var tw_luz := create_tween()
		tw_luz.tween_property(_luz_disparo_reusable, "light_energy", 0.0, 0.28).set_trans(Tween.TRANS_QUAD)

func _ejecutar_turno_bot(pid_bot: int):
	await get_tree().create_timer(1.1).timeout
	if partida_terminada or recamara.is_empty(): return
	var st = estado_jugadores[pid_bot]

	if st["vidas"] < VIDAS_INICIALES:
		var idx_z = st["slots"].find("ZANAHORIA")
		if idx_z != -1:
			_procesar_usar_objeto(pid_bot, idx_z)
			while esperando_animacion: await get_tree().process_frame
			await get_tree().create_timer(0.35).timeout

	if not bool(st.get("escudo_herradura", false)):
		var idx_h = st["slots"].find("HERRADURA")
		if idx_h != -1:
			_procesar_usar_objeto(pid_bot, idx_h)
			while esperando_animacion: await get_tree().process_frame
			await get_tree().create_timer(0.35).timeout

	var idx_arp = st["slots"].find("ARPON")
	if idx_arp != -1:
		_procesar_usar_objeto(pid_bot, idx_arp)
		while esperando_animacion: await get_tree().process_frame
		await get_tree().create_timer(0.35).timeout

	if partida_terminada or recamara.is_empty(): return

	if ia_sabe_carga_actual == "":
		var idx_l = st["slots"].find("LUPA")
		if idx_l != -1:
			_procesar_usar_objeto(pid_bot, idx_l)
			while esperando_animacion: await get_tree().process_frame
			await get_tree().create_timer(0.35).timeout

	if partida_terminada or recamara.is_empty(): return

	var disparar_a_si_mismo := false
	if ia_sabe_carga_actual == "NO_CARGADA":
		var idx_inv = st["slots"].find("INVERSOR")
		if idx_inv != -1:
			_procesar_usar_objeto(pid_bot, idx_inv)
			while esperando_animacion: await get_tree().process_frame
			await get_tree().create_timer(0.35).timeout
			disparar_a_si_mismo = false
		else:
			disparar_a_si_mismo = true
	elif ia_sabe_carga_actual == "CARGADA":
		disparar_a_si_mismo = false
		var idx_p = st["slots"].find("PRESION")
		if idx_p != -1:
			_procesar_usar_objeto(pid_bot, idx_p)
			while esperando_animacion: await get_tree().process_frame
			await get_tree().create_timer(0.35).timeout
	else:
		var reales := 0
		for c in recamara:
			if c == "CARGADA": reales += 1
		var no_cargadas := recamara.size() - reales
		disparar_a_si_mismo = (no_cargadas > reales)

	if disparar_a_si_mismo:
		_procesar_disparo_host(pid_bot, pid_bot)
	else:
		var rivales: Array[int] = []
		for pid in orden_turnos:
			if pid != pid_bot and estado_jugadores[pid]["vidas"] > 0:
				rivales.append(pid)
		var elegido = rivales[randi() % rivales.size()] if not rivales.is_empty() else pid_bot
		_procesar_disparo_host(pid_bot, elegido)
