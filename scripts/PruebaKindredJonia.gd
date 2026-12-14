extends Node3D

# Escena de pruebas montada como una partida normal del escenario de Kindred (Jonia):
# - 1 jugador local (S1) + 3 bots (S2, S3, S4) con máscaras aleatorias de Kindred.
# - Rondas de flechas idénticas (solo se anuncia el conteo al inicio de cada ronda).
# - Sistema de Karma (-5 a +5) que cambia el color del escenario y el modelo de Kindred
#   (Neutral -2..2: Base | Positivo >=3: Spirit Blossom | Negativo <=-3: Chosen of the Wolf).
# - Acciones reales de la Oveja (bendición/revelación) y el Lobo (persecución/daño extra).

const ESCENA_CHIBI = preload("res://escenas/personaje_chibi_3d.tscn")
const SCRIPT_CHIBI_FULL = preload("res://scripts/PersonajeChibi3D_Full.gd")
const SANTUARIO_SCRIPT = preload("res://scripts/SantuarioJonia3D.gd")
const ARCO_SCRIPT = preload("res://scripts/ArcoKindred3D.gd")

const SFX_DISPARO_CARGADO = "res://assets/sfx/disparo_cargado.ogg"
const SFX_DISPARO_VACIO = "res://assets/sfx/disparo_vacio.ogg"

var _world_env: WorldEnvironment = null
var _dir_light: DirectionalLight3D = null
var _luz_mesa: OmniLight3D = null
var _camara: Camera3D = null

var _santuario: Node3D = null
var _arco: Node3D = null
var _pivote_arco: Node3D = null
var _contenedor_jugadores: Node3D = null
var _contenedor_flechas: Node3D = null

var _avatares: Array[Node3D] = []
var _posiciones_asientos: Array[Dictionary] = []
var _vidas: Array[int] = [5, 5, 5, 5]
var _karmas: Array[int] = [0, 0, 0, 0]
var _personajes_asiento: Array[int] = [0, 1, 2, 3]

var _carcaj: Array[bool] = [] # true = cargada, false = vacía
var _turno_actual: int = 0
var _ronda: int = 0
var _esperando_anim: bool = false
var _partida_terminada: bool = false

var _yaw_base: float = 0.0
var _yaw_offset: float = 0.0
var _camara_libre: bool = false
var _yaw_libre: float = 0.78
var _pitch_libre: float = -0.52
var _dist_libre: float = 6.2

var _lbl_turno: Label = null
var _lbl_ronda: Label = null
var _lbl_karma: Label = null
var _lbl_evento: Label = null
var _panel_acciones: HBoxContainer = null
var _botones_rival: Array[Button] = []

func _ready():
	randomize()
	_configurar_entorno()
	_santuario = SANTUARIO_SCRIPT.new()
	add_child(_santuario)
	_construir_mesa_y_arco()
	_construir_hud()
	_iniciar_nueva_partida()

func _configurar_entorno():
	_world_env = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.60, 0.72, 0.90)
	env.ambient_light_energy = 0.65
	_world_env.environment = env
	add_child(_world_env)

	_dir_light = DirectionalLight3D.new()
	_dir_light.position = Vector3(4.0, 8.0, 4.0)
	_dir_light.look_at_from_position(_dir_light.position, Vector3.ZERO, Vector3.UP)
	_dir_light.light_energy = 0.80
	_dir_light.shadow_enabled = true
	add_child(_dir_light)

	_luz_mesa = OmniLight3D.new()
	_luz_mesa.position = Vector3(0.0, 2.3, 0.0)
	_luz_mesa.omni_range = 6.5
	_luz_mesa.light_energy = 1.25
	add_child(_luz_mesa)

	_camara = Camera3D.new()
	_camara.fov = 60.0
	_camara.current = true
	add_child(_camara)

func _construir_mesa_y_arco():
	var mesa := Node3D.new()
	add_child(mesa)

	var mat_piedra_m := StandardMaterial3D.new()
	mat_piedra_m.albedo_color = Color(0.24, 0.25, 0.32)
	mat_piedra_m.roughness = 0.72

	var mat_tapete := StandardMaterial3D.new()
	mat_tapete.albedo_color = Color(0.14, 0.16, 0.24)
	mat_tapete.roughness = 0.85

	var base_m := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.55
	cm.bottom_radius = 1.65
	cm.height = 0.94
	base_m.mesh = cm
	base_m.position = Vector3(0, 0.47, 0)
	base_m.material_override = mat_piedra_m
	mesa.add_child(base_m)

	var tapete := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 1.38
	tm.bottom_radius = 1.38
	tm.height = 0.04
	tapete.mesh = tm
	tapete.position = Vector3(0, 0.96, 0)
	tapete.material_override = mat_tapete
	mesa.add_child(tapete)

	_pivote_arco = Node3D.new()
	_pivote_arco.position = Vector3(0, 1.12, 0)
	add_child(_pivote_arco)
	_arco = ARCO_SCRIPT.new()
	_pivote_arco.add_child(_arco)

	_contenedor_flechas = Node3D.new()
	add_child(_contenedor_flechas)
	_contenedor_jugadores = Node3D.new()
	add_child(_contenedor_jugadores)

func _colocar_4_jugadores():
	for c in _contenedor_jugadores.get_children():
		c.queue_free()
	_avatares.clear()
	_posiciones_asientos.clear()

	var dist := 1.85
	for i in range(4):
		var ang := (PI * 0.5) + (TAU / 4.0) * float(i)
		var pos := Vector3(cos(ang) * dist, 0.80, sin(ang) * dist)
		var rot_y := atan2(-pos.x, -pos.z)
		_posiciones_asientos.append({"pos": pos, "rot_y": rot_y})

		var av = ESCENA_CHIBI.instantiate()
		av.set_script(SCRIPT_CHIBI_FULL)
		_contenedor_jugadores.add_child(av)
		av.position = pos
		var idx_char: int = _personajes_asiento[i] % Network.CATALOGO_PERSONAJES.size()
		var nom := "Tú" if i == 0 else str(Network.CATALOGO_PERSONAJES[idx_char]["nombre"])
		av.configurar(i + 1, nom, idx_char, false)
		av.modelo_raiz.rotation.y = rot_y
		av.establecer_sentado(true)
		av.establecer_animacion("sentado_idle")
		# Máscara aleatoria de Kindred colocada al inicio de la partida
		SANTUARIO_SCRIPT.colocar_mascara_aleatoria(av)
		av.visible = (i != 0)
		_avatares.append(av)

	var pos0: Vector3 = _posiciones_asientos[0]["pos"]
	_camara.position = pos0 + Vector3(0.0, 0.78, 0.0)
	_yaw_base = atan2(-pos0.x, -pos0.z) + PI
	_yaw_offset = 0.0
	_aplicar_camara_local()

func _aplicar_camara_local():
	if _camara_libre or not is_instance_valid(_camara):
		return
	_camara.rotation = Vector3(-0.32, _yaw_base + _yaw_offset, 0.0)

func _construir_hud():
	var hud := CanvasLayer.new()
	add_child(hud)

	# Panel superior de ronda, turno y Karma
	var top_vb := VBoxContainer.new()
	top_vb.anchor_left = 0.15
	top_vb.anchor_right = 0.85
	top_vb.anchor_top = 0.02
	top_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	hud.add_child(top_vb)

	_lbl_turno = Label.new()
	_lbl_turno.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_turno.add_theme_font_size_override("font_size", 24)
	_lbl_turno.add_theme_color_override("font_outline_color", Color.BLACK)
	_lbl_turno.add_theme_constant_override("outline_size", 6)
	top_vb.add_child(_lbl_turno)

	_lbl_ronda = Label.new()
	_lbl_ronda.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_ronda.add_theme_font_size_override("font_size", 16)
	_lbl_ronda.add_theme_color_override("font_outline_color", Color.BLACK)
	_lbl_ronda.add_theme_constant_override("outline_size", 4)
	top_vb.add_child(_lbl_ronda)

	_lbl_karma = Label.new()
	_lbl_karma.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_karma.add_theme_font_size_override("font_size", 16)
	_lbl_karma.add_theme_color_override("font_outline_color", Color.BLACK)
	_lbl_karma.add_theme_constant_override("outline_size", 4)
	top_vb.add_child(_lbl_karma)

	_lbl_evento = Label.new()
	_lbl_evento.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_evento.add_theme_font_size_override("font_size", 18)
	_lbl_evento.add_theme_color_override("font_color", Color(1.0, 0.92, 0.55))
	_lbl_evento.add_theme_color_override("font_outline_color", Color.BLACK)
	_lbl_evento.add_theme_constant_override("outline_size", 5)
	top_vb.add_child(_lbl_evento)

	# Barra inferior de acciones de partida
	_panel_acciones = HBoxContainer.new()
	_panel_acciones.anchor_left = 0.1
	_panel_acciones.anchor_right = 0.9
	_panel_acciones.anchor_top = 0.88
	_panel_acciones.anchor_bottom = 0.96
	_panel_acciones.alignment = BoxContainer.ALIGNMENT_CENTER
	_panel_acciones.add_theme_constant_override("separation", 10)
	hud.add_child(_panel_acciones)

	var btn_self := Button.new()
	btn_self.text = "Aceptar Destino (Dispararte)"
	btn_self.pressed.connect(func(): _ejecutar_turno_jugador(0))
	_panel_acciones.add_child(btn_self)

	_botones_rival.clear()
	for i in range(1, 4):
		var btn_r := Button.new()
		btn_r.text = "Disparar a S%d" % (i + 1)
		var dest := i
		btn_r.pressed.connect(func(): _ejecutar_turno_jugador(dest))
		_panel_acciones.add_child(btn_r)
		_botones_rival.append(btn_r)

	var btn_cam := Button.new()
	btn_cam.text = "Cámara Libre [C]"
	btn_cam.pressed.connect(func():
		_camara_libre = not _camara_libre
		if not _camara_libre:
			var pos0: Vector3 = _posiciones_asientos[0]["pos"]
			_camara.position = pos0 + Vector3(0.0, 0.78, 0.0)
			_aplicar_camara_local()
	)
	_panel_acciones.add_child(btn_cam)

	var btn_res := Button.new()
	btn_res.text = "Reiniciar [R]"
	btn_res.pressed.connect(_iniciar_nueva_partida)
	_panel_acciones.add_child(btn_res)

func _iniciar_nueva_partida():
	_vidas = [5, 5, 5, 5]
	_karmas = [0, 0, 0, 0]
	_ronda = 0
	_turno_actual = 0
	_esperando_anim = false
	_partida_terminada = false
	_colocar_4_jugadores()
	_actualizar_visual_karma_local()
	_iniciar_nueva_ronda()

func _iniciar_nueva_ronda():
	_ronda += 1
	_carcaj.clear()
	var total := randi_range(4, 6)
	var cargadas := clampi(randi_range(2, total - 1), 1, total - 1)
	for i in range(total):
		_carcaj.append(i < cargadas)
	_carcaj.shuffle()

	_actualizar_flechas_mesa()
	_lbl_ronda.text = "RONDA %d — %d Cargadas | %d Vacías (Todas las flechas son iguales)" % [_ronda, cargadas, total - cargadas]
	_lbl_evento.text = "Mueve el ratón horizontalmente para mirar la mesa y a Kindred."
	_preparar_turno()

func _actualizar_flechas_mesa():
	for c in _contenedor_flechas.get_children():
		c.queue_free()
	for i in range(_carcaj.size()):
		var fl := ARCO_SCRIPT.crear_flecha_identica()
		fl.position = Vector3(-0.55 + float(i) * 0.16, 1.00, 0.68)
		fl.rotation.y = 0.28
		fl.scale = Vector3.ONE * 0.65
		_contenedor_flechas.add_child(fl)

func _actualizar_visual_karma_local():
	var k := _karmas[0]
	_santuario.aplicar_karma_visual(k, _world_env, _dir_light, _luz_mesa)
	_arco.actualizar_color_karma(k)
	var tier_txt := "Neutral (Base)"
	if k >= 3:
		tier_txt = "Positivo >= +3 (Spirit Blossom — La Oveja te protege)"
	elif k <= -3:
		tier_txt = "Negativo <= -3 (Chosen of the Wolf — El Lobo te acecha)"
	_lbl_karma.text = "Tu Karma: %d | %s | Tus Vidas: %d" % [k, tier_txt, _vidas[0]]

	for i in range(1, 4):
		if is_instance_valid(_avatares[i]):
			_avatares[i].visible = (_vidas[i] > 0)
			_avatares[i].establecer_texto_extra("Vidas: %d | Karma: %d" % [_vidas[i], _karmas[i]])

func _preparar_turno():
	if _partida_terminada:
		return
	var vivos: Array[int] = []
	for i in range(4):
		if _vidas[i] > 0:
			vivos.append(i)
	if vivos.size() <= 1:
		_partida_terminada = true
		var gan := vivos[0] if vivos.size() == 1 else 0
		_lbl_turno.text = "PARTIDA TERMINADA — GANADOR: %s" % ("TÚ" if gan == 0 else "S%d" % (gan + 1))
		_actualizar_botones_turno(false)
		return

	while _vidas[_turno_actual] <= 0:
		_turno_actual = (_turno_actual + 1) % 4

	if _carcaj.is_empty():
		_iniciar_nueva_ronda()
		return

	_actualizar_visual_karma_local()
	var es_mi_turno := (_turno_actual == 0)
	_actualizar_botones_turno(es_mi_turno)
	if es_mi_turno:
		var pista := ""
		if _karmas[0] >= 3 and not _carcaj.is_empty():
			pista = " [Oveja susurra: ¡Flecha CARGADA!]" if _carcaj[0] else " [Oveja susurra: Flecha vacía]"
		_lbl_turno.text = "TU TURNO%s" % pista
	else:
		_lbl_turno.text = "TURNO DE S%d..." % (_turno_actual + 1)
		_ejecutar_turno_bot(_turno_actual)

func _actualizar_botones_turno(activo: bool):
	for c in _panel_acciones.get_children():
		if c is Button and c.text != "Cámara Libre [C]" and c.text != "Reiniciar [R]":
			c.disabled = not activo
	if activo:
		for idx in range(3):
			_botones_rival[idx].disabled = (_vidas[idx + 1] <= 0)

func _ejecutar_turno_jugador(objetivo: int):
	if _esperando_anim or _turno_actual != 0 or _partida_terminada:
		return
	await _resolver_disparo(0, objetivo)

func _ejecutar_turno_bot(bot_idx: int):
	await get_tree().create_timer(1.15).timeout
	if _partida_terminada or _turno_actual != bot_idx:
		return
	var vivos_rivales: Array[int] = []
	for i in range(4):
		if i != bot_idx and _vidas[i] > 0:
			vivos_rivales.append(i)
	var objetivo := bot_idx if (randf() < 0.38 or vivos_rivales.is_empty()) else vivos_rivales[randi() % vivos_rivales.size()]
	await _resolver_disparo(bot_idx, objetivo)

func _resolver_disparo(tirador: int, objetivo: int):
	if _carcaj.is_empty():
		return
	_esperando_anim = true
	_actualizar_botones_turno(false)

	var cargada: bool = _carcaj.pop_front()
	_actualizar_flechas_mesa()

	var pos_obj: Vector3 = _posiciones_asientos[objetivo]["pos"]
	_pivote_arco.look_at(pos_obj, Vector3.UP)
	_arco.animar_tensado(0.35)
	await get_tree().create_timer(0.42).timeout
	_arco.animar_soltar()

	_reproducir_sfx(SFX_DISPARO_CARGADO if cargada else SFX_DISPARO_VACIO, -4.0)

	var conserva_turno := false
	if tirador == objetivo:
		if cargada:
			var protegido: bool = _karmas[tirador] >= 3
			if not protegido:
				_vidas[tirador] = maxi(0, _vidas[tirador] - 1)
			_karmas[tirador] = clampi(_karmas[tirador] + 2, -5, 5)
			_lbl_evento.text = "%s aceptó la muerte (+2 Karma)%s" % ["Tú" if tirador == 0 else "S%d" % (tirador + 1), " — ¡La Oveja bloqueó el daño!" if protegido else ""]
			await _santuario.animar_oveja_bendicion(pos_obj)
		else:
			_karmas[tirador] = clampi(_karmas[tirador] + 1, -5, 5)
			conserva_turno = true
			_lbl_evento.text = "%s probó suerte con flecha vacía (+1 Karma, conserva turno)" % ("Tú" if tirador == 0 else "S%d" % (tirador + 1))
	else:
		if cargada:
			var extra := 1 if _karmas[tirador] <= -3 else 0
			_vidas[objetivo] = maxi(0, _vidas[objetivo] - (1 + extra))
			_karmas[tirador] = clampi(_karmas[tirador] - 1, -5, 5)
			if is_instance_valid(_avatares[objetivo]):
				_avatares[objetivo].establecer_expresion("impacto")
			_lbl_evento.text = "%s acertó a S%d (-1 Karma)%s" % ["Tú" if tirador == 0 else "S%d" % (tirador + 1), objetivo + 1, " ¡El Lobo añadió +1 daño!" if extra > 0 else ""]
		else:
			_karmas[tirador] = clampi(_karmas[tirador] - 2, -5, 5)
			var castigo_lobo := _karmas[tirador] <= -2
			if castigo_lobo:
				_vidas[tirador] = maxi(0, _vidas[tirador] - 1)
				_lbl_evento.text = "¡Flecha vacía contra S%d! (-2 Karma) ¡El Lobo castiga con -1 vida!" % (objetivo + 1)
				await _santuario.animar_lobo_castigo(_posiciones_asientos[tirador]["pos"])
			else:
				_lbl_evento.text = "¡Flecha vacía contra S%d! Penalización: -2 Karma." % (objetivo + 1)

	if not conserva_turno:
		_turno_actual = (_turno_actual + 1) % 4
	_esperando_anim = false
	_preparar_turno()

func _reproducir_sfx(ruta: String, vol_db: float = -3.0):
	if not ResourceLoader.exists(ruta):
		return
	var st := load(ruta) as AudioStream
	if st:
		var asp := AudioStreamPlayer.new()
		asp.stream = st
		asp.volume_db = vol_db
		add_child(asp)
		asp.finished.connect(asp.queue_free)
		asp.play()

func _input(event: InputEvent):
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_C:
				_camara_libre = not _camara_libre
				if not _camara_libre:
					var pos0: Vector3 = _posiciones_asientos[0]["pos"]
					_camara.position = pos0 + Vector3(0.0, 0.78, 0.0)
					_aplicar_camara_local()
			KEY_R:
				_iniciar_nueva_partida()
	elif event is InputEventMouseMotion:
		if _camara_libre and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			_yaw_libre -= event.relative.x * 0.008
			_pitch_libre = clampf(_pitch_libre - event.relative.y * 0.008, -1.1, 0.35)
		elif not _camara_libre:
			_yaw_offset = clampf(_yaw_offset - event.relative.x * 0.0045, -1.35, 1.35)
			_aplicar_camara_local()

func _process(_delta: float):
	if _camara_libre and is_instance_valid(_camara):
		_camara.position = Vector3(
			sin(_yaw_libre) * cos(_pitch_libre) * _dist_libre,
			1.45 - sin(_pitch_libre) * _dist_libre,
			cos(_yaw_libre) * cos(_pitch_libre) * _dist_libre
		)
		_camara.look_at(Vector3(0.0, 1.0, 0.0), Vector3.UP)
