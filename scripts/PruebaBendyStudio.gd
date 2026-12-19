extends Node3D

# Partida jugable completa de pruebas para el escenario de Bendy and the Ink Machine (Capítulos 1 al 5).
# 6 vidas por jugador, cinemática inicial de Henry, transiciones entre los 5 capítulos y todas sus mecánicas.

const ESCENA_CHIBI = preload("res://escenas/personaje_chibi_3d.tscn")
const SCRIPT_CHIBI_FULL = preload("res://scripts/PersonajeChibi3D_Full.gd")
const TOMMY_GUN_GLB = preload("res://assets/models/batim_tommy_gun.glb")
const PIANO_DESTRUCTIBLE_GLB = preload("res://assets/modelos/bendy/props_cap2/piano_bendy.glb")
const ESTUDIO_SCRIPT = preload("res://scripts/BendyEstudio3D.gd")
const SHADER_CHIBI_TINTA = preload("res://shaders/uma_chibi_tinta_parcial.gdshader")
const SHADER_TINTA = preload("res://shaders/tinta_bendy.gdshader")
const INST_HELPER = preload("res://scripts/BendyInstrumentosHelper.gd")

const TURNOS_MINIJUEGO_CAP2 := 3

const SFX_CARGADO = "res://assets/sfx/disparo_cargado.ogg"
const SFX_VACIO = "res://assets/sfx/disparo_vacio.ogg"

var _world_env: WorldEnvironment = null
var _dir_light: DirectionalLight3D = null
var _luz_mesa: OmniLight3D = null
var _camara: Camera3D = null

var _estudio: Node3D = null
var _mesa: Node3D = null
var _mesa_cuadrada: Node3D = null
var _mesa_redonda: Node3D = null
var _pivote_arma: Node3D = null
var _contenedor_jugadores: Node3D = null
var _avatares: Array[Node3D] = []
var _mats_tinta_jugadores: Array[Array] = [[], [], [], []]
var _caras_jugadores: Array[Array] = [[], [], [], []]
var _mat_splash_cache: ShaderMaterial = null
var _posiciones_asientos: Array[Dictionary] = []
var _asientos_base: Array[Vector3] = []
var _tablas_nodos: Array[Node3D] = []
var _rot_mesa_acumulada: float = 0.0
var _hojita_atril: MeshInstance3D = null
var _audio_melodia_exito: AudioStreamWAV = null
var _audio_golpe_piano: AudioStreamWAV = null
var _iconos_instrumentos: Dictionary = {}

var _capitulo: int = 1
var _vidas: Array[int] = [6, 6, 6, 6]
var _objetos: Array[Array] = [[], [], [], []] # lista de Strings: INTERRUPTOR, CASETE, HACHA, SOPA
var _balas: Array[bool] = []
var _turno_actual: int = 0
var _multiplicador_dano: int = 1
var _danos_cap1: int = 0
var _turnos_cap2: int = 0
var _forzar_escenario_cap2: bool = false
var _en_mision_cap3: bool = false
var _mision_cap3_tipo: int = 0
var _mision_cap3_completada: bool = false
var _palancas_cap4: int = 0
var _fallos_bendy_cap5: int = 0
var _esperando: bool = false
var _partida_terminada: bool = false

var _yaw_base: float = 0.0
var _yaw_offset: float = 0.0

var _hud: CanvasLayer = null
var _fade_rect: ColorRect = null
var _lbl_transicion: Label = null
var _tinta_overlay: ColorRect = null
var _tablas_vidas: Array[Array] = []
var _lbl_cap: Label = null
var _lbl_estado: Label = null
var _lbl_balas: Label = null
var _hb_objetos: HBoxContainer = null
var _hb_acciones: HBoxContainer = null
var _botones_rival: Array[Button] = []
var _modal_container: PanelContainer = null
var _panel_instrumentos: PanelContainer = null
var _btn_test_escenario: Button = null
var _btn_test_mision_cap3: Button = null

func _ready():
	randomize()
	_configurar_entorno()
	_precalentar_shaders_tinta()
	_estudio = ESTUDIO_SCRIPT.new()
	add_child(_estudio)
	_construir_mesa()
	_construir_hud()
	_iniciar_partida(true)

func _configurar_entorno():
	_world_env = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.08, 0.05, 0.03)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.72, 0.56, 0.30)
	env.ambient_light_energy = 0.58
	env.fog_enabled = true
	env.fog_light_color = Color(0.10, 0.07, 0.04)
	env.fog_depth_begin = 5.0
	env.fog_depth_end = 16.0
	_world_env.environment = env
	add_child(_world_env)

	_dir_light = DirectionalLight3D.new()
	_dir_light.position = Vector3(3.0, 6.0, 3.0)
	_dir_light.look_at_from_position(_dir_light.position, Vector3.ZERO, Vector3.UP)
	_dir_light.light_color = Color(1.0, 0.80, 0.45)
	_dir_light.light_energy = 0.75
	add_child(_dir_light)

	_luz_mesa = OmniLight3D.new()
	_luz_mesa.position = Vector3(0, 2.35, 0)
	_luz_mesa.light_color = Color(1.0, 0.76, 0.35)
	_luz_mesa.light_energy = 1.45
	_luz_mesa.omni_range = 7.0
	add_child(_luz_mesa)

	_camara = Camera3D.new()
	_camara.fov = 60.0
	_camara.current = true
	add_child(_camara)

func _construir_mesa():
	_mesa = Node3D.new()
	add_child(_mesa)

	var mat_m := StandardMaterial3D.new()
	mat_m.albedo_color = Color(0.32, 0.21, 0.09)
	mat_m.roughness = 0.85

	var mat_t := StandardMaterial3D.new()
	mat_t.albedo_color = Color(0.16, 0.11, 0.06)
	mat_t.roughness = 0.90

	_mesa_cuadrada = Node3D.new()
	_mesa.add_child(_mesa_cuadrada)

	var tablero := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(2.45, 0.14, 2.45)
	tablero.mesh = bm
	tablero.position = Vector3(0, 0.88, 0)
	tablero.material_override = mat_m
	_mesa_cuadrada.add_child(tablero)

	var centro := MeshInstance3D.new()
	var bm2 := BoxMesh.new()
	bm2.size = Vector3(2.15, 0.03, 2.15)
	centro.mesh = bm2
	centro.position = Vector3(0, 0.96, 0)
	centro.material_override = mat_t
	_mesa_cuadrada.add_child(centro)

	_mesa_redonda = Node3D.new()
	_mesa_redonda.visible = false
	_mesa.add_child(_mesa_redonda)

	var tab_red := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.48
	cm.bottom_radius = 1.48
	cm.height = 0.14
	cm.radial_segments = 32
	tab_red.mesh = cm
	tab_red.position = Vector3(0, 0.88, 0)
	tab_red.material_override = mat_m
	_mesa_redonda.add_child(tab_red)

	var cen_red := MeshInstance3D.new()
	var cm2 := CylinderMesh.new()
	cm2.top_radius = 1.28
	cm2.bottom_radius = 1.28
	cm2.height = 0.03
	cm2.radial_segments = 32
	cen_red.mesh = cm2
	cen_red.position = Vector3(0, 0.96, 0)
	cen_red.material_override = mat_t
	_mesa_redonda.add_child(cen_red)

	var ped_red := MeshInstance3D.new()
	var cm3 := CylinderMesh.new()
	cm3.top_radius = 0.28
	cm3.bottom_radius = 0.42
	cm3.height = 0.82
	cm3.radial_segments = 20
	ped_red.mesh = cm3
	ped_red.position = Vector3(0, 0.41, 0)
	ped_red.material_override = mat_m
	_mesa_redonda.add_child(ped_red)

	_pivote_arma = Node3D.new()
	_pivote_arma.position = Vector3(0, 1.06, 0)
	add_child(_pivote_arma)
	var tommy := TOMMY_GUN_GLB.instantiate() as Node3D
	tommy.scale = Vector3(0.26, 0.26, 0.26)
	tommy.rotation_degrees = Vector3(0.0, 0.0, 0.0)
	_pivote_arma.add_child(tommy)

	_contenedor_jugadores = Node3D.new()
	add_child(_contenedor_jugadores)

func _colocar_jugadores():
	for c in _contenedor_jugadores.get_children():
		c.queue_free()
	_avatares.clear()
	_posiciones_asientos.clear()

	var mostrar_mesa: bool = _estudio.debe_mostrar_mesa(_capitulo)
	var xf_pack: Transform3D = _estudio.obtener_transform_pack(_capitulo)
	if is_instance_valid(_mesa):
		_mesa.visible = mostrar_mesa
		_mesa.global_transform = xf_pack
	if is_instance_valid(_mesa_cuadrada):
		_mesa_cuadrada.visible = (_capitulo != 2)
	if is_instance_valid(_mesa_redonda):
		_mesa_redonda.visible = (_capitulo == 2)
		_mesa_redonda.rotation.y = 0.0
	_rot_mesa_acumulada = 0.0
	var pos_arma: Vector3 = _estudio.obtener_posicion_arma(_capitulo)
	if is_instance_valid(_pivote_arma):
		_pivote_arma.position = pos_arma
	if is_instance_valid(_luz_mesa):
		_luz_mesa.position = pos_arma + Vector3(0, 1.45, 0)
	_actualizar_iluminacion_capitulo(_capitulo)

	var asientos: Array[Dictionary] = _estudio.obtener_asientos_capitulo(_capitulo)
	_asientos_base.clear()
	for i in range(4):
		var pos_b := Vector3.ZERO
		if i < asientos.size():
			pos_b = asientos[i]["pos"]
		else:
			var ang := (PI * 0.5) + (TAU / 4.0) * float(i)
			pos_b = Vector3(cos(ang) * 1.72, 0.80, sin(ang) * 1.72)
		_asientos_base.append(pos_b)

	for i in range(4):
		var idx_asiento := ((i - _turno_actual + 2 + 4) % 4) if _capitulo == 2 else i
		var pos: Vector3 = _asientos_base[idx_asiento]
		var rot_y := atan2(pos_arma.x - pos.x, pos_arma.z - pos.z)
		_posiciones_asientos.append({"pos": pos, "rot_y": rot_y})

		var av = ESCENA_CHIBI.instantiate()
		av.set_script(SCRIPT_CHIBI_FULL)
		_contenedor_jugadores.add_child(av)
		av.position = pos
		var idx_c := i % Network.CATALOGO_PERSONAJES.size()
		av.configurar(i + 1, "Tú" if i == 0 else str(Network.CATALOGO_PERSONAJES[idx_c]["nombre"]), idx_c, false)
		av.modelo_raiz.rotation.y = rot_y
		av.establecer_sentado(true)
		av.establecer_animacion("sentado_idle")
		av.visible = (i != 0) and (_vidas[i] > 0)
		_avatares.append(av)
		_aplicar_shader_tinta_avatar(i, av, pos.y)
		_actualizar_tinta_jugador(i)

	_construir_tablas_vidas_3d()
	_colocar_camara_asiento_0()

func _actualizar_iluminacion_capitulo(cap: int):
	var es_cap2 := (cap == 2)
	if is_instance_valid(_world_env) and _world_env.environment:
		_world_env.environment.ambient_light_energy = 0.16 if es_cap2 else 0.58
		_world_env.environment.fog_depth_begin = 6.0 if es_cap2 else 5.0
		_world_env.environment.fog_depth_end = 24.0 if es_cap2 else 16.0
	if is_instance_valid(_dir_light):
		_dir_light.light_energy = 0.12 if es_cap2 else 0.75
	if is_instance_valid(_luz_mesa):
		_luz_mesa.light_energy = 0.80 if es_cap2 else 1.45

func _construir_tablas_vidas_3d():
	_tablas_vidas.clear()
	for t in _tablas_nodos:
		if is_instance_valid(t):
			if t.get_parent():
				t.get_parent().remove_child(t)
			t.queue_free()
	_tablas_nodos.clear()
	for n in get_children():
		if n.name.begins_with("TablaVidas_"):
			remove_child(n)
			n.queue_free()
	var mostrar_mesa: bool = _estudio.debe_mostrar_mesa(_capitulo)
	var pos_arma: Vector3 = _estudio.obtener_posicion_arma(_capitulo)
	var mat_viva := StandardMaterial3D.new()
	mat_viva.albedo_color = Color(0.95, 0.72, 0.20)
	mat_viva.emission_enabled = true
	mat_viva.emission = Color(0.65, 0.42, 0.08)
	mat_viva.emission_energy_multiplier = 0.75
	var mat_muerta := StandardMaterial3D.new()
	mat_muerta.albedo_color = Color(0.14, 0.10, 0.08)
	for i in range(4):
		var p_asiento: Vector3 = _posiciones_asientos[i]["pos"] if i < _posiciones_asientos.size() else Vector3.ZERO
		var cont := Node3D.new()
		cont.name = "TablaVidas_%d" % i
		var dir_c: Vector3 = pos_arma - p_asiento
		dir_c.y = 0.0
		if dir_c.length() > 0.01:
			dir_c = dir_c.normalized()
		if mostrar_mesa and is_instance_valid(_mesa):
			var mesa_c: Vector3 = _mesa.global_position
			var dir_m: Vector3 = p_asiento - mesa_c
			dir_m.y = 0.0
			if dir_m.length() > 0.01:
				dir_m = dir_m.normalized()
			cont.position = Vector3(mesa_c.x, _mesa.global_position.y + 0.995, mesa_c.z) + dir_m * 0.88
			cont.rotation.y = atan2(-dir_m.x, -dir_m.z)
		else:
			cont.position = p_asiento + dir_c * 0.85 + Vector3(0, -0.35, 0)
			cont.rotation.y = atan2(dir_c.x, dir_c.z)
		add_child(cont)
		_tablas_nodos.append(cont)
		var base := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.46, 0.035, 0.12)
		base.mesh = bm
		var mat_b := StandardMaterial3D.new()
		mat_b.albedo_color = Color(0.22, 0.14, 0.08)
		base.material_override = mat_b
		cont.add_child(base)
		var cubos: Array = []
		for k in range(6):
			var c := MeshInstance3D.new()
			var cm := BoxMesh.new()
			cm.size = Vector3(0.055, 0.045, 0.065)
			c.mesh = cm
			c.position = Vector3(-0.175 + float(k) * 0.07, 0.035, 0.0)
			c.set_meta("mat_viva", mat_viva)
			c.set_meta("mat_muerta", mat_muerta)
			cont.add_child(c)
			cubos.append(c)
		_tablas_vidas.append(cubos)
	_actualizar_tablas_vidas_3d()

func _actualizar_tablas_vidas_3d():
	for i in range(mini(4, _tablas_vidas.size())):
		var cubos: Array = _tablas_vidas[i]
		for k in range(cubos.size()):
			var c := cubos[k] as MeshInstance3D
			if is_instance_valid(c):
				c.material_override = c.get_meta("mat_viva") if k < _vidas[i] else c.get_meta("mat_muerta")

func _colocar_camara_asiento_0():
	var pos0: Vector3 = _posiciones_asientos[0]["pos"]
	var pos_arma: Vector3 = _estudio.obtener_posicion_arma(_capitulo)
	_camara.position = pos0 + Vector3(0.0, 0.78, 0.0)
	_yaw_base = atan2(pos_arma.x - pos0.x, pos_arma.z - pos0.z) + PI
	_yaw_offset = 0.0
	var pitch := -0.16 if _capitulo == 2 else -0.30
	_camara.rotation = Vector3(pitch, _yaw_base, 0.0)

func _rotar_mesa_cap2():
	if _capitulo != 2 or _asientos_base.size() < 4:
		return
	var pos_arma: Vector3 = _estudio.obtener_posicion_arma(2)
	var centro: Vector3 = _mesa.global_position if is_instance_valid(_mesa) else pos_arma
	var ya_en_sitio := true
	for i in range(4):
		var idx_s := (i - _turno_actual + 2 + 4) % 4
		if _posiciones_asientos[i]["pos"].distance_to(_asientos_base[idx_s]) > 0.05:
			ya_en_sitio = false
			break
	if ya_en_sitio:
		return

	var ang_ini: Array[float] = []
	var rad_ini: Array[float] = []
	var y_ini: Array[float] = []
	var ang_fin: Array[float] = []
	var rad_fin: Array[float] = []
	var y_fin: Array[float] = []
	for i in range(4):
		var p_old: Vector3 = _posiciones_asientos[i]["pos"]
		var d_old := Vector2(p_old.x - centro.x, p_old.z - centro.z)
		ang_ini.append(atan2(d_old.y, d_old.x))
		rad_ini.append(d_old.length())
		y_ini.append(p_old.y)

		var idx_s := (i - _turno_actual + 2 + 4) % 4
		var p_new: Vector3 = _asientos_base[idx_s]
		var d_new := Vector2(p_new.x - centro.x, p_new.z - centro.z)
		var a_n := atan2(d_new.y, d_new.x)
		var diff := wrapf(a_n - ang_ini[i], -PI, PI)
		ang_fin.append(ang_ini[i] + diff)
		rad_fin.append(d_new.length())
		y_fin.append(p_new.y)
		_posiciones_asientos[i] = {"pos": p_new, "rot_y": atan2(pos_arma.x - p_new.x, pos_arma.z - p_new.z)}

	var rot_mesa_ini := _rot_mesa_acumulada
	_rot_mesa_acumulada += PI * 0.5
	var tw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_method(func(t: float):
		if is_instance_valid(_mesa_redonda):
			_mesa_redonda.rotation.y = lerpf(rot_mesa_ini, _rot_mesa_acumulada, t)
		for i in range(4):
			var a := lerpf(ang_ini[i], ang_fin[i], t)
			var r := lerpf(rad_ini[i], rad_fin[i], t)
			var y := lerpf(y_ini[i], y_fin[i], t)
			var p := Vector3(centro.x + cos(a) * r, y, centro.z + sin(a) * r)
			var ry := atan2(pos_arma.x - p.x, pos_arma.z - p.z)
			if i < _avatares.size() and is_instance_valid(_avatares[i]):
				_avatares[i].position = p
				_avatares[i].modelo_raiz.rotation.y = ry
			if i < _tablas_nodos.size() and is_instance_valid(_tablas_nodos[i]):
				var dir_m := Vector3(cos(a), 0.0, sin(a))
				_tablas_nodos[i].position = Vector3(centro.x, centro.y + 0.995, centro.z) + dir_m * 0.88
				_tablas_nodos[i].rotation.y = atan2(-dir_m.x, -dir_m.z)
			if i == 0 and is_instance_valid(_camara):
				_camara.position = p + Vector3(0.0, 0.78, 0.0)
				_yaw_base = ry + PI
				_yaw_offset = 0.0
				_camara.rotation = Vector3(-0.16, _yaw_base, 0.0)
	, 0.0, 1.0, 1.40)
	await tw.finished

func _construir_hud():
	_hud = CanvasLayer.new()
	_hud.layer = 30
	add_child(_hud)

	# Overlay de tinta para fallo en Cap 5
	_tinta_overlay = ColorRect.new()
	_tinta_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tinta_overlay.color = Color(0.02, 0.01, 0.02, 0.0)
	_tinta_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(_tinta_overlay)

	# Panel superior info
	var top := VBoxContainer.new()
	top.anchor_left = 0.15
	top.anchor_right = 0.85
	top.anchor_top = 0.02
	_hud.add_child(top)

	_lbl_cap = Label.new()
	_lbl_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_cap.add_theme_font_size_override("font_size", 24)
	_lbl_cap.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
	_lbl_cap.add_theme_color_override("font_outline_color", Color.BLACK)
	_lbl_cap.add_theme_constant_override("outline_size", 6)
	top.add_child(_lbl_cap)

	_lbl_balas = Label.new()
	_lbl_balas.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_balas.add_theme_font_size_override("font_size", 16)
	_lbl_balas.add_theme_color_override("font_outline_color", Color.BLACK)
	_lbl_balas.add_theme_constant_override("outline_size", 4)
	top.add_child(_lbl_balas)

	_lbl_estado = Label.new()
	_lbl_estado.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_estado.add_theme_font_size_override("font_size", 18)
	_lbl_estado.add_theme_color_override("font_color", Color(0.96, 0.90, 0.72))
	_lbl_estado.add_theme_color_override("font_outline_color", Color.BLACK)
	_lbl_estado.add_theme_constant_override("outline_size", 5)
	top.add_child(_lbl_estado)

	# Selector rápido de capítulos (pruebas)
	var vb_jump := VBoxContainer.new()
	vb_jump.position = Vector2(12, 12)
	_hud.add_child(vb_jump)
	var hb_jump := HBoxContainer.new()
	vb_jump.add_child(hb_jump)
	for c in range(1, 6):
		var b := Button.new()
		b.text = "Cap %d" % c
		var cap_id := c
		b.pressed.connect(func(): _saltar_a_capitulo(cap_id))
		hb_jump.add_child(b)
	_btn_test_escenario = Button.new()
	_btn_test_escenario.text = "Probar Escenario"
	_btn_test_escenario.visible = false
	_btn_test_escenario.pressed.connect(func():
		if _capitulo == 2 and not _esperando and not _partida_terminada:
			_ejecutar_minijuego_instrumentos_cap2(_turno_actual)
	)
	vb_jump.add_child(_btn_test_escenario)
	_btn_test_mision_cap3 = Button.new()
	_btn_test_mision_cap3.text = "Probar Misión Cap 3"
	_btn_test_mision_cap3.visible = false
	_btn_test_mision_cap3.pressed.connect(func():
		if _capitulo == 3 and not _esperando and not _en_mision_cap3 and not _partida_terminada:
			await _ejecutar_misiones_alice_cap3()
	)
	vb_jump.add_child(_btn_test_mision_cap3)

	# Barra de objetos y acciones abajo
	var bot := VBoxContainer.new()
	bot.anchor_left = 0.08
	bot.anchor_right = 0.92
	bot.anchor_top = 0.78
	bot.anchor_bottom = 0.97
	bot.add_theme_constant_override("separation", 8)
	_hud.add_child(bot)

	_hb_objetos = HBoxContainer.new()
	_hb_objetos.alignment = BoxContainer.ALIGNMENT_CENTER
	_hb_objetos.add_theme_constant_override("separation", 8)
	bot.add_child(_hb_objetos)

	_hb_acciones = HBoxContainer.new()
	_hb_acciones.alignment = BoxContainer.ALIGNMENT_CENTER
	_hb_acciones.add_theme_constant_override("separation", 10)
	bot.add_child(_hb_acciones)

	var btn_self := Button.new()
	btn_self.text = "Dispararte a ti"
	btn_self.pressed.connect(func(): _accion_jugador_disparo(0))
	_hb_acciones.add_child(btn_self)

	_botones_rival.clear()
	for i in range(1, 4):
		var br := Button.new()
		br.text = "Disparar a S%d" % (i + 1)
		var dest := i
		br.pressed.connect(func(): _accion_jugador_disparo(dest))
		_hb_acciones.add_child(br)
		_botones_rival.append(br)

	var btn_res := Button.new()
	btn_res.text = "Reiniciar [R]"
	btn_res.pressed.connect(func(): _iniciar_partida(false))
	_hb_acciones.add_child(btn_res)

	# Modal para minijuegos (Casete, Misiones Alice, Palanca Beast Bendy)
	_modal_container = PanelContainer.new()
	_modal_container.anchor_left = 0.25
	_modal_container.anchor_right = 0.75
	_modal_container.anchor_top = 0.24
	_modal_container.anchor_bottom = 0.72
	_modal_container.visible = false
	_hud.add_child(_modal_container)

	_panel_instrumentos = PanelContainer.new()
	_panel_instrumentos.anchor_left = 0.22
	_panel_instrumentos.anchor_right = 0.78
	_panel_instrumentos.anchor_top = 0.64
	_panel_instrumentos.anchor_bottom = 0.96
	_panel_instrumentos.visible = false
	_hud.add_child(_panel_instrumentos)

	_fade_rect = ColorRect.new()
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.color = Color(0, 0, 0, 0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(_fade_rect)

	_lbl_transicion = Label.new()
	_lbl_transicion.set_anchors_preset(Control.PRESET_CENTER)
	_lbl_transicion.offset_left = -360.0
	_lbl_transicion.offset_right = 360.0
	_lbl_transicion.offset_top = -90.0
	_lbl_transicion.offset_bottom = 90.0
	_lbl_transicion.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_transicion.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl_transicion.add_theme_font_size_override("font_size", 42)
	_lbl_transicion.add_theme_color_override("font_color", Color(1.0, 0.86, 0.44))
	_lbl_transicion.add_theme_color_override("font_outline_color", Color.BLACK)
	_lbl_transicion.add_theme_constant_override("outline_size", 8)
	_lbl_transicion.visible = false
	_hud.add_child(_lbl_transicion)

func _iniciar_partida(con_cinematica: bool):
	_vidas = [6, 6, 6, 6]
	_objetos = [[], [], [], []]
	_capitulo = 1
	_danos_cap1 = 0
	_turnos_cap2 = 0
	_forzar_escenario_cap2 = false
	_palancas_cap4 = 0
	_fallos_bendy_cap5 = 0
	_multiplicador_dano = 1
	_turno_actual = 0
	_esperando = false
	_partida_terminada = false
	_tinta_overlay.color.a = 0.0
	_modal_container.visible = false
	_estudio.activar_capitulo(1)
	_colocar_jugadores()

	if con_cinematica:
		await _cinematica_henry_inicio()
	_cargar_ronda_balas()

func _cinematica_henry_inicio():
	_esperando = true
	_lbl_cap.text = "JOEY DREW STUDIOS — HENRY REGRESA"
	_lbl_estado.text = "Caminando hacia la mesa del taller..."
	_camara.position = Vector3(0.0, 1.55, 5.4)
	_camara.look_at(Vector3(0.0, 1.25, -4.0), Vector3.UP)
	var tw := create_tween()
	tw.tween_property(_camara, "position", Vector3(0.0, 1.45, 2.2), 2.2).set_trans(Tween.TRANS_SINE)
	await tw.finished
	_colocar_camara_asiento_0()
	_esperando = false

func _saltar_a_capitulo(cap: int):
	_esperando = false
	_modal_container.visible = false
	_fade_rect.color.a = 0.0
	_capitulo = cap
	_estudio.activar_capitulo(cap)
	_colocar_jugadores()
	if cap == 2:
		_turnos_cap2 = 0
		_forzar_escenario_cap2 = false
		_dar_objetos_cap2_todos()
	elif cap == 3:
		for i in range(4):
			if _vidas[i] > 4: _vidas[i] = 4
		_objetos = [[], [], [], []]
		_cargar_ronda_balas()
		await _ejecutar_misiones_alice_cap3()
		return
	elif cap == 4:
		_palancas_cap4 = 0
		_estudio.actualizar_palancas_cap4(0)
	elif cap == 5:
		_objetos = [[], [], [], []]
	_cargar_ronda_balas()

func _dar_objetos_cap2_todos():
	var pool := ["INTERRUPTOR", "CASETE", "HACHA", "SOPA"]
	for i in range(4):
		if _vidas[i] > 0:
			_objetos[i] = [pool[randi() % pool.size()], pool[randi() % pool.size()]]

func _cargar_ronda_balas():
	_balas.clear()
	var total := randi_range(4, 6)
	var vivas := clampi(randi_range(2, total - 1), 1, total - 1)
	for i in range(total):
		_balas.append(i < vivas)
	_balas.shuffle()
	_lbl_balas.text = "CAPÍTULO %d | Balas: %d Vivas • %d Muertas | Tus Vidas: %d/6" % [_capitulo, vivas, total - vivas, _vidas[0]]
	_preparar_turno()

func _actualizar_hud_objetos():
	for c in _hb_objetos.get_children():
		c.queue_free()
	if _capitulo == 1:
		return
	for i in range(_objetos[0].size()):
		var obj_id: String = _objetos[0][i]
		var btn := Button.new()
		btn.text = _nombre_objeto(obj_id)
		var idx_o := i
		btn.disabled = (_esperando or _turno_actual != 0 or _partida_terminada)
		btn.pressed.connect(func(): _usar_objeto(0, idx_o))
		_hb_objetos.add_child(btn)

func _nombre_objeto(id: String) -> String:
	match id:
		"INTERRUPTOR": return "Interruptor de Luz"
		"CASETE": return "Casete Musical"
		"HACHA": return "Hacha (Daño x2)"
		"SOPA": return "Sopa de Tinta (+1 Vida)"
	return id

func _actualizar_ui_estado():
	var nombres_cap := {
		1: "CAPÍTULO 1: EL TALLER (6 Vidas — Sin Objetos)",
		2: "CAPÍTULO 2: CENTRO MUSICAL (Bajar todos a <= 4 vidas)",
		3: "CAPÍTULO 3: ELEVADOR DE ALICE (Bajar todos a <= 3 vidas)",
		4: "CAPÍTULO 4: BENDY LAND (Palancas: %d/4)" % _palancas_cap4,
		5: "CAPÍTULO 5: LA CASA DE BENDY (¿Bendy te sonríe?)",
	}
	_lbl_cap.text = str(nombres_cap.get(_capitulo, ""))
	for i in range(1, 4):
		if is_instance_valid(_avatares[i]):
			_avatares[i].visible = (_vidas[i] > 0)
			_avatares[i].establecer_texto_extra("Vidas: %d/6" % _vidas[i])
	_actualizar_tablas_vidas_3d()
	_actualizar_hud_objetos()
	if is_instance_valid(_btn_test_escenario):
		_btn_test_escenario.visible = (_capitulo == 2)
	if is_instance_valid(_btn_test_mision_cap3):
		_btn_test_mision_cap3.visible = (_capitulo == 3)

func _preparar_turno():
	if _partida_terminada:
		return
	var vivos: Array[int] = []
	for i in range(4):
		if _vidas[i] > 0: vivos.append(i)
	if vivos.size() <= 1:
		_partida_terminada = true
		if _capitulo == 5 and vivos.size() == 1 and vivos[0] == 0:
			await _eleccion_final_cap5()
		else:
			_lbl_estado.text = "PARTIDA TERMINADA — GANADOR: %s" % ("TÚ" if vivos[0] == 0 else "S%d" % (vivos[0] + 1))
		return

	while _vidas[_turno_actual] <= 0:
		_turno_actual = (_turno_actual + 1) % 4

	if _balas.is_empty():
		_cargar_ronda_balas()
		return

	if _capitulo == 2:
		_set_botones_habilitados(false)
		await _rotar_mesa_cap2()

	_actualizar_ui_estado()

	# Mecánica de escenario musical en Cap 2: cada X turnos el jugador activo va al atril del escenario
	if _capitulo == 2 and ((_turnos_cap2 > 0 and _turnos_cap2 % TURNOS_MINIJUEGO_CAP2 == 0) or _forzar_escenario_cap2):
		_forzar_escenario_cap2 = false
		await _ejecutar_minijuego_instrumentos_cap2(_turno_actual)
		return

	# Mecánica de Cap 5 al inicio de tu turno: Beast Bendy "¿Bendy te sonríe?"
	if _capitulo == 5 and _turno_actual == 0:
		await _evento_bendy_te_sonrie()

	var es_mi_turno := (_turno_actual == 0)
	_set_botones_habilitados(es_mi_turno)
	if es_mi_turno:
		_lbl_estado.text = "TU TURNO — Elige un objeto o dispara."
	else:
		_lbl_estado.text = "TURNO DE S%d..." % (_turno_actual + 1)
		_turno_bot(_turno_actual)

func _set_botones_habilitados(activo: bool):
	for c in _hb_acciones.get_children():
		if c is Button and c.text != "Reiniciar [R]":
			c.disabled = not activo
	if activo:
		for i in range(3):
			_botones_rival[i].disabled = (_vidas[i + 1] <= 0)
	_actualizar_hud_objetos()

func _usar_objeto(pid: int, idx_obj: int):
	if _esperando or idx_obj < 0 or idx_obj >= _objetos[pid].size():
		return
	_esperando = true
	_set_botones_habilitados(false)
	var tipo: String = _objetos[pid].pop_at(idx_obj)

	if tipo == "INTERRUPTOR":
		var viva := _balas[0] if not _balas.is_empty() else false
		_lbl_estado.text = "Interruptor activado: ¡La bala actual es %s!" % ("VIVA (Cargada)" if viva else "MUERTA (Vacía)")
	elif tipo == "HACHA":
		_multiplicador_dano = 2
		_lbl_estado.text = "¡Hacha usada! El próximo disparo hará DAÑO x2."
	elif tipo == "SOPA":
		_vidas[pid] = mini(6, _vidas[pid] + 1)
		_actualizar_tinta_jugador(pid)
		_lbl_estado.text = "Sopa de tinta tomada (+1 vida)."
	elif tipo == "CASETE":
		if pid == 0:
			var exito := await _minijuego_casete_musica()
			if exito and not _balas.is_empty():
				_balas[0] = true
				_lbl_estado.text = "¡Orden musical correcto! La bala ahora es VIVA."
			else:
				_lbl_estado.text = "Fallaste el orden musical del casete."
		elif randf() < 0.5 and not _balas.is_empty():
			_balas[0] = true

	if _capitulo == 4:
		_palancas_cap4 += 1
		_estudio.actualizar_palancas_cap4(_palancas_cap4)
		_lbl_estado.text += " | Palanca Bendy Land (%d/4)" % _palancas_cap4
		if _palancas_cap4 >= 4:
			await _avanzar_capitulo(5)
			_esperando = false
			_preparar_turno()
			return

	_esperando = false
	_actualizar_ui_estado()
	_set_botones_habilitados(_turno_actual == 0)

func _accion_jugador_disparo(objetivo: int):
	if _esperando or _turno_actual != 0 or _partida_terminada:
		return
	await _resolver_disparo(0, objetivo)

func _turno_bot(bot_idx: int):
	await get_tree().create_timer(1.0).timeout
	if _partida_terminada or _turno_actual != bot_idx:
		return
	if _capitulo >= 2 and not _objetos[bot_idx].is_empty() and randf() < 0.45:
		await _usar_objeto(bot_idx, 0)
		if _capitulo == 5 and _palancas_cap4 >= 4:
			return
	var vivos: Array[int] = []
	for i in range(4):
		if i != bot_idx and _vidas[i] > 0: vivos.append(i)
	var obj := bot_idx if (randf() < 0.35 or vivos.is_empty()) else vivos[randi() % vivos.size()]
	await _resolver_disparo(bot_idx, obj)

func _resolver_disparo(tirador: int, objetivo: int):
	if _balas.is_empty():
		return
	_esperando = true
	_set_botones_habilitados(false)
	var viva: bool = _balas.pop_front()
	var dano := _multiplicador_dano if viva else 0
	_multiplicador_dano = 1

	var pos_obj: Vector3 = _posiciones_asientos[objetivo]["pos"]
	_pivote_arma.look_at(pos_obj, Vector3.UP)
	await get_tree().create_timer(0.35).timeout
	_reproducir_sfx(SFX_CARGADO if viva else SFX_VACIO)

	if viva:
		_vidas[objetivo] = maxi(0, _vidas[objetivo] - dano)
		_danos_cap1 += 1
		_efecto_splash_tinta(pos_obj + Vector3(0, 0.62, 0))
		if is_instance_valid(_avatares[objetivo]):
			_avatares[objetivo].establecer_expresion("impacto")
		_actualizar_tinta_jugador(objetivo)
		_actualizar_ui_estado()
		_lbl_estado.text = "¡DISPARO VIVO! S%d pierde %d vida(s)." % [objetivo + 1, dano]
		# Pausa para completar la animación de daño antes de girar la mesa
		await get_tree().create_timer(1.45 if _vidas[objetivo] > 0 else 1.75).timeout
		if _vidas[objetivo] > 0 and is_instance_valid(_avatares[objetivo]):
			_avatares[objetivo].establecer_expresion("neutral")
	else:
		_lbl_estado.text = "Click... Bala muerta."
		await get_tree().create_timer(0.70).timeout

	var conserva := (not viva and tirador == objetivo)
	if not conserva:
		_turno_actual = (_turno_actual + 1) % 4
		if _capitulo == 2:
			_turnos_cap2 += 1

	await _comprobar_transicion_capitulo()
	_esperando = false
	_preparar_turno()

func _comprobar_transicion_capitulo():
	var min_v := 6
	var max_v := 0
	for v in _vidas:
		if v > 0:
			min_v = mini(min_v, v)
			max_v = maxi(max_v, v)

	if _capitulo == 1 and _danos_cap1 >= 1:
		await _avanzar_capitulo(2)
	elif _capitulo == 2 and max_v <= 4:
		await _avanzar_capitulo(3)
	elif _capitulo == 3 and max_v <= 3:
		await _avanzar_capitulo(4)

func _avanzar_capitulo(nuevo_cap: int):
	_esperando = true
	_set_botones_habilitados(false)
	_lbl_estado.text = "¡Algo está ocurriendo...!" if nuevo_cap == 2 else "¡Transición al Capítulo %d!" % nuevo_cap
	if nuevo_cap == 2:
		_turnos_cap2 = 0
		_forzar_escenario_cap2 = false
		await _estudio.transicion_cap1_a_2(_camara, _mesa, _avatares, _fade_rect, _world_env, _tinta_overlay)
		_dar_objetos_cap2_todos()
	elif nuevo_cap == 3:
		await _estudio.transicion_cap2_a_3(_camara, _avatares, _fade_rect)
	elif nuevo_cap == 4:
		await _estudio.transicion_cap3_a_4(_camara, _fade_rect)
	elif nuevo_cap == 5:
		await _estudio.transicion_cap4_a_5(_camara, _avatares, _fade_rect)
		_objetos = [[], [], [], []]

	_capitulo = nuevo_cap
	_colocar_jugadores()
	var titulos_cap := {
		2: "CAPÍTULO 2\nLA VIEJA CANCIÓN",
		3: "CAPÍTULO 3\nSUBE Y BAJA",
		4: "CAPÍTULO 4\nMARAVILLAS COLOSALES",
		5: "CAPÍTULO 5\nEL ÚLTIMO REEL",
	}
	if _lbl_transicion:
		_lbl_transicion.text = str(titulos_cap.get(nuevo_cap, "CAPÍTULO %d" % nuevo_cap))
		_lbl_transicion.visible = true
		await get_tree().create_timer(1.6).timeout
		_lbl_transicion.visible = false
	var tw_f := create_tween()
	tw_f.tween_property(_fade_rect, "color:a", 0.0, 0.85)
	await tw_f.finished

	if _capitulo == 3:
		await _ejecutar_misiones_alice_cap3()

# ==============================================================================
# MINIJUEGOS Y MECÁNICAS POR CAPÍTULO
# ==============================================================================

func _asegurar_recursos_instrumentos():
	if _iconos_instrumentos.is_empty():
		for inst in INST_HELPER.INSTRUMENTOS:
			_iconos_instrumentos[inst] = INST_HELPER.crear_textura_icono(inst, 72)

func _obtener_nodos_instrumentos_cap2() -> Dictionary:
	var deco := _estudio.find_child("DecoracionMusical", true, false) as Node3D if _estudio else null
	if not deco:
		return {}
	return {
		"Tambor": deco.get_node_or_null("Bombo") as Node3D,
		"Contrabajo": deco.get_node_or_null("Contrabajo") as Node3D,
		"Piano": deco.get_node_or_null("Piano") as Node3D,
		"Banjo": deco.get_node_or_null("Banjo") as Node3D,
		"Violín": deco.get_node_or_null("Violin") as Node3D,
	}

func _asegurar_hojita_atril() -> Dictionary:
	var deco := _estudio.find_child("DecoracionMusical", true, false) as Node3D if _estudio else null
	var silla := deco.get_node_or_null("Silla_6") as Node3D if deco else null
	var atril := deco.get_node_or_null("Atril_3") as Node3D if deco else null
	var silla_pos := silla.global_position if silla else Vector3(-102.482, -3.048, -13.05)
	var atril_pos := atril.global_position if atril else Vector3(-102.232, -3.048, -14.05)

	if atril and not is_instance_valid(_hojita_atril):
		_hojita_atril = MeshInstance3D.new()
		_hojita_atril.name = "HojitaAtril"
		var qm := QuadMesh.new()
		qm.size = Vector2(0.49, 0.34)
		_hojita_atril.mesh = qm
		var norm_d := Vector3(0.0, 0.548, 0.836).normalized()
		_hojita_atril.position = Vector3(0.0, 1.132, 0.015) + norm_d * 0.062
		_hojita_atril.rotation_degrees = Vector3(-34.0, 0.0, 0.0)
		_hojita_atril.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color.WHITE
		_hojita_atril.material_override = mat
		_hojita_atril.visible = false
		atril.add_child(_hojita_atril)
	return {"silla_pos": silla_pos, "atril_pos": atril_pos}

func _ejecutar_minijuego_instrumentos_cap2(pid: int):
	_esperando = true
	_set_botones_habilitados(false)
	_asegurar_recursos_instrumentos()
	var refs := _asegurar_hojita_atril()
	var silla_base: Vector3 = refs["silla_pos"]
	var atril_pos: Vector3 = refs["atril_pos"]
	var silla_asiento := Vector3(silla_base.x, silla_base.y + 0.62, silla_base.z)
	var rot_hacia_atril := atan2(atril_pos.x - silla_asiento.x, atril_pos.z - silla_asiento.z)

	var nombre_p := "TÚ" if pid == 0 else "S%d" % (pid + 1)
	_lbl_estado.text = "¡AL ESCENARIO! %s pasa al atril musical..." % nombre_p

	# Guardamos transformaciones iniciales de avatares y cámara
	var pos_arma: Vector3 = _estudio.obtener_posicion_arma(2)
	var cam_ini_xf := _camara.global_transform
	var av_rot_ini: Array[float] = []
	for j in range(4):
		if j < _avatares.size() and is_instance_valid(_avatares[j]):
			av_rot_ini.append(_avatares[j].modelo_raiz.rotation.y)
		else:
			av_rot_ini.append(0.0)

	# Calculamos transformaciones objetivo mirando hacia Silla_6
	var tw_ir := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	for j in range(1, 4):
		if not is_instance_valid(_avatares[j]) or _vidas[j] <= 0:
			continue
		if j == pid:
			tw_ir.tween_property(_avatares[j], "position", silla_asiento, 0.85)
			var d_a := wrapf(rot_hacia_atril - av_rot_ini[j], -PI, PI)
			tw_ir.tween_property(_avatares[j].modelo_raiz, "rotation:y", av_rot_ini[j] + d_a, 0.85)
		else:
			var pj: Vector3 = _posiciones_asientos[j]["pos"]
			var rot_mira := atan2(silla_asiento.x - pj.x, silla_asiento.z - pj.z)
			var d_m := wrapf(rot_mira - av_rot_ini[j], -PI, PI)
			tw_ir.tween_property(_avatares[j].modelo_raiz, "rotation:y", av_rot_ini[j] + d_m, 0.65)

	var cam_dest := Transform3D.IDENTITY
	if pid == 0:
		var ojo := silla_asiento + Vector3(0.0, 0.72, 0.0)
		var blanco := Vector3(atril_pos.x, atril_pos.y + 1.15, atril_pos.z)
		cam_dest = Transform3D(Basis.looking_at((blanco - ojo).normalized(), Vector3.UP), ojo)
	else:
		var ojo0: Vector3 = _posiciones_asientos[0]["pos"] + Vector3(0.0, 0.78, 0.0)
		var blanco_s := silla_asiento + Vector3(0.0, 0.50, 0.0)
		cam_dest = Transform3D(Basis.looking_at((blanco_s - ojo0).normalized(), Vector3.UP), ojo0)
	tw_ir.tween_property(_camara, "global_transform", cam_dest, 0.85)
	await tw_ir.finished

	# Generamos secuencia aleatoria de 4 instrumentos y la mostramos en el atril
	var secuencia: Array[String] = []
	for _k in range(4):
		secuencia.append(INST_HELPER.INSTRUMENTOS[randi() % INST_HELPER.INSTRUMENTOS.size()])

	if is_instance_valid(_hojita_atril):
		var mat_h := _hojita_atril.material_override as StandardMaterial3D
		if mat_h:
			mat_h.albedo_texture = INST_HELPER.crear_textura_partitura(secuencia, true)
		_hojita_atril.visible = true

	if pid == 0:
		_lbl_estado.text = "MEMORIZA LA SECUENCIA EN EL ATRIL..."
	else:
		_lbl_estado.text = "%s está memorizando la partitura en el escenario..." % nombre_p
	await get_tree().create_timer(3.2 if pid == 0 else 2.2).timeout

	# Desaparecen los instrumentos del atril
	if is_instance_valid(_hojita_atril):
		var mat_h2 := _hojita_atril.material_override as StandardMaterial3D
		if mat_h2:
			mat_h2.albedo_texture = INST_HELPER.crear_textura_partitura([], false)

	var exito := false
	if pid == 0:
		exito = await _interfaz_seleccion_instrumentos(secuencia)
	else:
		_lbl_estado.text = "%s intenta tocar la melodía..." % nombre_p
		await get_tree().create_timer(1.5).timeout
		exito = (randf() < 0.55)

	if exito:
		_lbl_estado.text = "¡MELODÍA PERFECTA! %s vuelve con 2 objetos extra." % nombre_p
		if pid != 0 and is_instance_valid(_avatares[pid]):
			_avatares[pid].establecer_expresion("feliz")
		var pool := ["INTERRUPTOR", "CASETE", "HACHA", "SOPA"]
		for _o in range(2):
			_objetos[pid].append(pool[randi() % pool.size()])
		if pid == 0:
			var tw_vista := create_tween().set_trans(Tween.TRANS_SINE)
			tw_vista.tween_property(_camara, "global_transform", cam_ini_xf, 0.70)
		var nodos_inst := _obtener_nodos_instrumentos_cap2()
		await INST_HELPER.reproducir_melodia_banda(self, nodos_inst)
	else:
		_lbl_estado.text = "¡SECUENCIA INCORRECTA...!"
		if pid == 0:
			if is_instance_valid(_avatares[0]):
				_avatares[0].position = silla_asiento
				_avatares[0].modelo_raiz.rotation.y = rot_hacia_atril
				_avatares[0].establecer_sentado(true)
				_avatares[0].establecer_expresion("impacto")
				_avatares[0].visible = true
			var tw_retro := create_tween().set_trans(Tween.TRANS_SINE)
			var ojo_retro := silla_base + Vector3(-1.35, 1.55, -2.35)
			var xf_retro := Transform3D(Basis.looking_at((silla_asiento - ojo_retro).normalized(), Vector3.UP), ojo_retro)
			tw_retro.tween_property(_camara, "global_transform", xf_retro, 0.75)
			await tw_retro.finished
			await get_tree().create_timer(0.45).timeout
		else:
			await get_tree().create_timer(1.1).timeout

		# Cae otro piano 3D encima del jugador en el escenario y se rompe en varias partes
		var piano := PIANO_DESTRUCTIBLE_GLB.instantiate() as Node3D
		piano.position = Vector3(silla_base.x, silla_base.y + 5.8, silla_base.z)
		piano.rotation.y = rot_hacia_atril
		add_child(piano)

		var tw_p := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw_p.tween_property(piano, "position:y", silla_base.y + 0.15, 0.36)
		await tw_p.finished

		_reproducir_sfx(INST_HELPER.SFX_PIANO_CHOQUE, -1.5)
		INST_HELPER.reproducir_humo_cartoon(self, silla_asiento)
		INST_HELPER.explotar_piano_3d(piano, silla_base.y)
		_efecto_splash_tinta(silla_asiento + Vector3(0, 0.4, 0))
		_vidas[pid] = maxi(0, _vidas[pid] - 1)
		_actualizar_tinta_jugador(pid)
		_actualizar_tablas_vidas_3d()
		if is_instance_valid(_avatares[pid]):
			_avatares[pid].establecer_expresion("impacto")
		_lbl_estado.text = "¡CRASH! Un piano cayó sobre %s (-1 vida)." % nombre_p

		# Pequeño temblor de cámara al impacto
		var cam_pos_orig := _camara.position
		for _sh in range(6):
			_camara.position = cam_pos_orig + Vector3(randf_range(-0.08, 0.08), randf_range(-0.08, 0.08), 0.0)
			await get_tree().create_timer(0.05).timeout
		_camara.position = cam_pos_orig

		await get_tree().create_timer(1.25).timeout

	if is_instance_valid(_hojita_atril):
		_hojita_atril.visible = false

	# Regresan todos a la mesa redonda
	var tw_vuelta := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	for j in range(1, 4):
		if not is_instance_valid(_avatares[j]):
			continue
		var pj: Vector3 = _posiciones_asientos[j]["pos"]
		var ry_dest: float = _posiciones_asientos[j]["rot_y"]
		if j == pid:
			tw_vuelta.tween_property(_avatares[j], "position", pj, 0.80)
		var cur_r: float = float(_avatares[j].modelo_raiz.rotation.y)
		var diff_r := wrapf(ry_dest - cur_r, -PI, PI)
		tw_vuelta.tween_property(_avatares[j].modelo_raiz, "rotation:y", cur_r + diff_r, 0.70)
	tw_vuelta.tween_property(_camara, "global_transform", cam_ini_xf, 0.80)
	await tw_vuelta.finished

	if is_instance_valid(_avatares[pid]) and _vidas[pid] > 0:
		_avatares[pid].establecer_expresion("neutral")
	if pid == 0 and is_instance_valid(_avatares[0]):
		_avatares[0].visible = false
		_avatares[0].position = _posiciones_asientos[0]["pos"]

	_colocar_camara_asiento_0()
	_turnos_cap2 += 1
	_turno_actual = (_turno_actual + 1) % 4
	await _comprobar_transicion_capitulo()
	_esperando = false
	_preparar_turno()

func _interfaz_seleccion_instrumentos(secuencia: Array[String]) -> bool:
	for c in _panel_instrumentos.get_children():
		c.queue_free()

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	_panel_instrumentos.add_child(vb)

	var lbl := Label.new()
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 18)
	lbl.text = "¡TOCA LA SECUENCIA EN ORDEN! (10s)"
	vb.add_child(lbl)

	var barra := ProgressBar.new()
	barra.min_value = 0.0
	barra.max_value = 10.0
	barra.value = 10.0
	barra.show_percentage = false
	barra.custom_minimum_size = Vector2(0, 14)
	vb.add_child(barra)

	var lbl_progreso := Label.new()
	lbl_progreso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_progreso.text = "Progreso: [ ? ]  [ ? ]  [ ? ]  [ ? ]"
	vb.add_child(lbl_progreso)

	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 12)
	vb.add_child(hb)

	var entrada: Array[String] = []
	var terminado := [false, false] # [done, win]

	for inst_name in INST_HELPER.INSTRUMENTOS:
		var inst: String = inst_name
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(128, 108)
		var vbtn := VBoxContainer.new()
		vbtn.alignment = BoxContainer.ALIGNMENT_CENTER
		vbtn.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbtn.set_anchors_preset(Control.PRESET_FULL_RECT)
		var tr := TextureRect.new()
		tr.texture = _iconos_instrumentos.get(inst)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(68, 68)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbtn.add_child(tr)
		var lt := Label.new()
		lt.text = inst
		lt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbtn.add_child(lt)
		btn.add_child(vbtn)

		btn.pressed.connect(func():
			if terminado[0]:
				return
			INST_HELPER.reproducir_nota_instrumento(self, inst, randi_range(1, 10), -6.0)
			entrada.append(inst)
			var txt := "Progreso:"
			for k in range(4):
				txt += "  [ %s ]" % (entrada[k] if k < entrada.size() else "?")
			lbl_progreso.text = txt
			var idx_c := entrada.size() - 1
			if entrada[idx_c] != secuencia[idx_c]:
				terminado[0] = true
				terminado[1] = false
			elif entrada.size() >= secuencia.size():
				terminado[0] = true
				terminado[1] = true
		)
		hb.add_child(btn)

	_hb_objetos.visible = false
	_hb_acciones.visible = false
	_panel_instrumentos.visible = true
	var t_rest := 10.0
	while t_rest > 0.0 and not terminado[0]:
		await get_tree().process_frame
		t_rest -= get_process_delta_time()
		barra.value = maxf(0.0, t_rest)
		lbl.text = "¡TOCA LA SECUENCIA EN ORDEN! (%.1fs)" % maxf(0.0, t_rest)

	_panel_instrumentos.visible = false
	_hb_objetos.visible = true
	_hb_acciones.visible = true
	return terminado[1]

func _minijuego_casete_musica() -> bool:
	for c in _modal_container.get_children(): c.queue_free()
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	_modal_container.add_child(vb)

	var instrumentos := ["Violín", "Piano", "Trompeta", "Tambor"]
	var secuencia := [instrumentos[randi() % 4], instrumentos[randi() % 4], instrumentos[randi() % 4]]
	var lbl := Label.new()
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.text = "MEMORIA MUSICAL DE SAMMY\nMemoriza el orden: %s -> %s -> %s" % [secuencia[0], secuencia[1], secuencia[2]]
	vb.add_child(lbl)
	_modal_container.visible = true
	await get_tree().create_timer(2.2).timeout

	lbl.text = "Repite el orden correcto:"
	var entrada := []
	var terminado := [false, false]
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(hb)
	for inst in instrumentos:
		var b := Button.new()
		b.text = inst
		b.pressed.connect(func():
			entrada.append(inst)
			if entrada[entrada.size() - 1] != secuencia[entrada.size() - 1]:
				terminado[0] = true
				terminado[1] = false
			elif entrada.size() == secuencia.size():
				terminado[0] = true
				terminado[1] = true
		)
		hb.add_child(b)

	while not terminado[0]:
		await get_tree().process_frame
	_modal_container.visible = false
	return terminado[1]

func _ejecutar_misiones_alice_cap3():
	var elevador := _estudio.call("obtener_elevador_cap3") as Node3D if _estudio and _estudio.has_method("obtener_elevador_cap3") else null
	if not is_instance_valid(elevador):
		return

	_esperando = true
	_en_mision_cap3 = true
	_mision_cap3_completada = false
	_set_botones_habilitados(false)
	_hb_objetos.visible = false
	_hb_acciones.visible = false

	var mision := randi_range(1, 4)
	_mision_cap3_tipo = mision
	var requiere_parada := (mision == 1 or mision == 4)

	# Mirar hacia la puerta de reja (-Z) del ascensor para ver las paradas y el entorno 3D
	var ojo0: Vector3 = _posiciones_asientos[0]["pos"] + Vector3(0.0, 0.82, 0.0)
	var centro_cab: Vector3 = elevador.get("centro_cabina")
	var blanco_puerta := centro_cab + Vector3(0.0, 1.15, -3.2)
	var xf_mision := Transform3D(Basis.looking_at((blanco_puerta - ojo0).normalized(), Vector3.UP), ojo0)
	var tw_cam := create_tween().set_trans(Tween.TRANS_SINE)
	tw_cam.tween_property(_camara, "global_transform", xf_mision, 0.65)
	await tw_cam.finished
	_yaw_base = _camara.rotation.y
	_yaw_offset = 0.0

	if requiere_parada:
		_lbl_estado.text = "ALICE ANGEL: Deteniendo el elevador en el piso..."
		await elevador.call("detener_en_piso")

	elevador.call("preparar_mision_entorno", mision)
	var descripciones := {
		1: "MISIÓN 1 (PARADA): ¡Haz clic en las 5 tuercas 3D en el elevador y el pasillo!",
		2: "MISIÓN 2 (BAJANDO): ¡Haz clic en la válvula 3D derecha para nivelar la aguja!",
		3: "MISIÓN 3 (BAJANDO): ¡Haz clic en las 5 manchas de tinta para extraerlas!",
		4: "MISIÓN 4 (DOBLE RIESGO - PARADA): ¡Haz clic en los 4 cartones de Bendy!",
	}
	var texto_base: String = str(descripciones.get(mision, ""))

	var t_rest := 11.0
	var tiempo_estable_valvula := 0.0
	while t_rest > 0.0 and not _mision_cap3_completada:
		await get_tree().process_frame
		var dt := get_process_delta_time()
		t_rest -= dt
		if mision == 2:
			var en_zona: bool = bool(elevador.call("actualizar_valvula", dt))
			if en_zona:
				tiempo_estable_valvula += dt
				if tiempo_estable_valvula >= 0.90:
					_mision_cap3_completada = true
			else:
				tiempo_estable_valvula = maxf(0.0, tiempo_estable_valvula - dt * 0.5)
		_lbl_estado.text = "%s (%.1fs)" % [texto_base, maxf(0.0, t_rest)]

	_en_mision_cap3 = false
	elevador.call("limpiar_mision")
	if requiere_parada:
		_lbl_estado.text = "Reanudando descenso del elevador..."
		await elevador.call("reanudar_descenso")

	_hb_objetos.visible = true
	_hb_acciones.visible = true

	# En Cap 3 los objetos son simplemente objetos directos (sin minijuegos extra de mesa)
	var pool := ["INTERRUPTOR", "HACHA", "SOPA"]
	if _mision_cap3_completada:
		var cant := 2 if mision == 4 else 1
		for _i in range(cant):
			_objetos[0].append(pool[randi() % pool.size()])
		_lbl_estado.text = "¡Misión completada! Recibes %d objeto(s)." % cant
	else:
		_lbl_estado.text = "Se acabó el tiempo de Alice..."

	var prob_bendy := 0.50 if mision == 4 else 0.30
	if randf() < prob_bendy:
		_vidas[0] = maxi(1, _vidas[0] - 1)
		_actualizar_tinta_jugador(0)
		_lbl_estado.text += " ¡Bendy apareció en el elevador (-1 vida)!"

	# Bots también obtienen objetos simples de sus misiones
	for b_idx in range(1, 4):
		if _vidas[b_idx] > 0:
			_objetos[b_idx].append(pool[randi() % pool.size()])

	_colocar_camara_asiento_0()
	_esperando = false
	_actualizar_ui_estado()
	_set_botones_habilitados(_turno_actual == 0)

func _evento_bendy_te_sonrie():
	for c in _modal_container.get_children(): c.queue_free()
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	_modal_container.add_child(vb)

	var lbl := Label.new()
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.text = "¿BENDY TE SONRÍE?\nIzquierda: Turno Normal | Derecha (Bajar Palanca 5s): 2 Objetos (50/50)"
	vb.add_child(lbl)

	var elegido := [false, false] # [respondido, bajo_palanca]
	var btn_pal := Button.new()
	btn_pal.text = "BAJAR PALANCA (50/50)"
	btn_pal.pressed.connect(func():
		elegido[0] = true
		elegido[1] = true
	)
	vb.add_child(btn_pal)

	_modal_container.visible = true
	var t := 0.0
	while t < 5.0 and not elegido[0]:
		await get_tree().process_frame
		t += get_process_delta_time()
	_modal_container.visible = false

	if elegido[1]:
		if randf() < 0.5:
			_lbl_estado.text = "¡Bendy te sonrió! Elige 2 objetos."
			await _elegir_2_objetos_cap5()
		else:
			_fallos_bendy_cap5 += 1
			_tinta_overlay.color.a = 0.55
			if _fallos_bendy_cap5 >= 2:
				_vidas[0] = maxi(0, _vidas[0] - 1)
				_lbl_estado.text = "¡Bendy no sonrió! Tinta + pierdes 1 vida."
			else:
				_lbl_estado.text = "¡Bendy no sonrió! Tinta en tu pantalla."
			await get_tree().create_timer(1.4).timeout
			var tw := create_tween()
			tw.tween_property(_tinta_overlay, "color:a", 0.0, 1.2)

func _elegir_2_objetos_cap5():
	var elegidos := 0
	var pool := ["INTERRUPTOR", "CASETE", "HACHA", "SOPA"]
	while elegidos < 2:
		for c in _modal_container.get_children(): c.queue_free()
		var vb := VBoxContainer.new()
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		_modal_container.add_child(vb)
		var lbl := Label.new()
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.text = "¡BENDY TE SONRIÓ!\nElige objeto %d de 2:" % (elegidos + 1)
		vb.add_child(lbl)
		var hb := HBoxContainer.new()
		hb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.add_child(hb)
		var picked := [false]
		for id_o in pool:
			var btn := Button.new()
			btn.text = _nombre_objeto(id_o)
			var oid: String = id_o
			btn.pressed.connect(func():
				_objetos[0].append(oid)
				picked[0] = true
			)
			hb.add_child(btn)
		_modal_container.visible = true
		while not picked[0]:
			await get_tree().process_frame
		_modal_container.visible = false
		elegidos += 1
	_actualizar_ui_estado()

func _eleccion_final_cap5():
	for c in _modal_container.get_children(): c.queue_free()
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	_modal_container.add_child(vb)
	var lbl := Label.new()
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.text = "ÚLTIMA ELECCIÓN DE BENDY (50/50)\n¿Bajar la palanca para intentar escapar?"
	vb.add_child(lbl)
	var listos := [false]
	var btn := Button.new()
	btn.text = "BAJAR PALANCA FINAL"
	btn.pressed.connect(func(): listos[0] = true)
	vb.add_child(btn)
	_modal_container.visible = true
	while not listos[0]:
		await get_tree().process_frame
	_modal_container.visible = false

	if randf() < 0.5:
		_lbl_estado.text = "¡Escapaste! Pero recibes la carta de Joey Drew... el ciclo vuelve a empezar."
		await get_tree().create_timer(3.0).timeout
		_iniciar_partida(true)
	else:
		_tinta_overlay.color.a = 0.92
		_lbl_estado.text = "¡BENDY TE DEVORÓ! Fin del ciclo."

func _aplicar_shader_tinta_avatar(idx: int, av: Node3D, base_y: float):
	_mats_tinta_jugadores[idx] = []
	_caras_jugadores[idx] = []
	var min_y := base_y - 0.15
	var max_y := base_y + 1.05
	for m in av.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if not mi or not mi.mesh:
			continue
		var a := mi.mesh.get_aabb()
		var y0 := (mi.global_transform * a.position).y
		var y1 := (mi.global_transform * (a.position + a.size)).y
		min_y = minf(min_y, minf(y0, y1))
		max_y = maxf(max_y, maxf(y0, y1))
	var alt := maxf(0.5, max_y - min_y)

	for m in av.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if not mi or not mi.mesh:
			continue
		var nombre_m := mi.name.to_lower()
		for s in range(mi.mesh.get_surface_count()):
			var mat := mi.get_active_material(s)
			if mat is ShaderMaterial:
				var sm_orig := mat as ShaderMaterial
				var sp_path := sm_orig.shader.resource_path if sm_orig.shader else ""
				if sp_path.ends_with("uma_outline.gdshader"):
					continue
				if sp_path.ends_with("uma_chibi_face.gdshader") or sp_path.ends_with("uma_expresion_atlas.gdshader"):
					_caras_jugadores[idx].append({"mi": mi, "s": s, "orig": sm_orig})
					continue
				var tex_p := ""
				var tex_v = sm_orig.get_shader_parameter("albedo_tex")
				if tex_v is Texture2D:
					tex_p = (tex_v as Texture2D).resource_path.to_lower()
				var m_nom := sm_orig.resource_name.to_lower()
				var es_rostro := ("cabeza" in nombre_m or "cara" in nombre_m or "rostro" in nombre_m or "head" in nombre_m or "face" in nombre_m or "face" in m_nom or "kao" in m_nom or "face" in tex_p or "kao" in tex_p)
				var nuevo := ShaderMaterial.new()
				nuevo.shader = SHADER_CHIBI_TINTA
				nuevo.set_shader_parameter("albedo_tex", tex_v)
				var ht = sm_orig.get_shader_parameter("has_texture")
				nuevo.set_shader_parameter("has_texture", ht if ht != null else true)
				var ac = sm_orig.get_shader_parameter("albedo_color")
				nuevo.set_shader_parameter("albedo_color", ac if ac != null else Color.WHITE)
				var asc = sm_orig.get_shader_parameter("alpha_scissor")
				nuevo.set_shader_parameter("alpha_scissor", asc if asc != null else 0.35)
				nuevo.set_shader_parameter("modo_cobertura", 2)
				nuevo.set_shader_parameter("es_rostro", es_rostro)
				nuevo.set_shader_parameter("chibi_base_y", min_y)
				nuevo.set_shader_parameter("chibi_altura", alt)
				nuevo.set_shader_parameter("progreso_tinta", 0.0)
				mi.set_surface_override_material(s, null)
				_mats_tinta_jugadores[idx].append({"mi": mi, "s": s, "tinta": nuevo, "orig": sm_orig})
			elif mat is StandardMaterial3D:
				var st := mat as StandardMaterial3D
				var tex_p := st.albedo_texture.resource_path.to_lower() if st.albedo_texture else ""
				var m_nom := st.resource_name.to_lower()
				var es_rostro := ("cabeza" in nombre_m or "cara" in nombre_m or "rostro" in nombre_m or "head" in nombre_m or "face" in nombre_m or "face" in m_nom or "kao" in m_nom or "face" in tex_p or "kao" in tex_p)
				var nuevo := ShaderMaterial.new()
				nuevo.shader = SHADER_CHIBI_TINTA
				nuevo.set_shader_parameter("albedo_tex", st.albedo_texture)
				nuevo.set_shader_parameter("has_texture", st.albedo_texture != null)
				nuevo.set_shader_parameter("albedo_color", st.albedo_color)
				nuevo.set_shader_parameter("modo_cobertura", 2)
				nuevo.set_shader_parameter("es_rostro", es_rostro)
				nuevo.set_shader_parameter("chibi_base_y", min_y)
				nuevo.set_shader_parameter("chibi_altura", alt)
				nuevo.set_shader_parameter("progreso_tinta", 0.0)
				_mats_tinta_jugadores[idx].append({"mi": mi, "s": s, "tinta": nuevo, "orig": st})

func _actualizar_tinta_jugador(idx: int):
	if idx < 0 or idx >= _mats_tinta_jugadores.size():
		return
	var v := clampi(_vidas[idx], 0, 6)
	var objetivo_prog := 0.0
	if _capitulo == 5:
		objetivo_prog = clampf(float(6 - v) / 6.0, 0.0, 1.0)
		if v == 1:
			objetivo_prog = 0.80
		elif v == 0:
			objetivo_prog = 1.0
	else:
		# Cap 1 a 4: solo manchas parciales tipo splash sin cubrir totalmente al personaje
		objetivo_prog = clampf(float(6 - v) * 0.09, 0.0, 0.52)

	for c_item in _caras_jugadores[idx]:
		if c_item is Dictionary:
			var mi := c_item["mi"] as MeshInstance3D
			var s := int(c_item["s"])
			var orig := c_item["orig"] as Material
			if is_instance_valid(mi):
				if _capitulo == 5 and v == 0:
					var mat_neg := StandardMaterial3D.new()
					mat_neg.albedo_color = Color(0.012, 0.010, 0.012)
					mat_neg.roughness = 0.04
					mat_neg.specular = 0.9
					mi.set_surface_override_material(s, mat_neg)
				else:
					mi.set_surface_override_material(s, orig)

	for item in _mats_tinta_jugadores[idx]:
		if not (item is Dictionary):
			continue
		var mi := item["mi"] as MeshInstance3D
		var s := int(item["s"])
		var sm := item["tinta"] as ShaderMaterial
		var orig := item["orig"] as Material
		if not is_instance_valid(mi) or not is_instance_valid(sm):
			continue
		if objetivo_prog <= 0.002:
			sm.set_shader_parameter("progreso_tinta", 0.0)
			mi.set_surface_override_material(s, orig)
		else:
			mi.set_surface_override_material(s, sm)
			var act: float = float(sm.get_shader_parameter("progreso_tinta"))
			var tw := create_tween()
			tw.tween_method(func(p: float):
				if is_instance_valid(sm):
					sm.set_shader_parameter("progreso_tinta", p)
			, act, objetivo_prog, 0.45)

func _precalentar_shaders_tinta():
	_mat_splash_cache = ShaderMaterial.new()
	_mat_splash_cache.shader = SHADER_TINTA
	var mat_ch := ShaderMaterial.new()
	mat_ch.shader = SHADER_CHIBI_TINTA
	mat_ch.set_shader_parameter("progreso_tinta", 0.25)
	for m_pre in [_mat_splash_cache, mat_ch]:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.02, 0.02, 0.02)
		mi.mesh = bm
		mi.position = Vector3(0, -50.0, 0)
		mi.material_override = m_pre
		add_child(mi)
		get_tree().create_timer(0.5).timeout.connect(mi.queue_free)

func _efecto_splash_tinta(origen: Vector3):
	var cont := Node3D.new()
	cont.position = origen
	add_child(cont)

	if not _mat_splash_cache:
		_mat_splash_cache = ShaderMaterial.new()
		_mat_splash_cache.shader = SHADER_TINTA
	var mat_sp := _mat_splash_cache

	var gm := SphereMesh.new()
	gm.radius = 0.06
	gm.height = 0.12
	gm.radial_segments = 10
	gm.rings = 6

	var tw := create_tween().set_parallel(true)
	for k in range(18):
		var gota := MeshInstance3D.new()
		gota.mesh = gm
		gota.material_override = mat_sp
		gota.scale = Vector3.ONE * randf_range(0.55, 1.45)
		cont.add_child(gota)
		var dir := Vector3(randf_range(-1.0, 1.0), randf_range(0.1, 1.1), randf_range(-1.0, 1.0)).normalized()
		var dist := randf_range(0.45, 1.35)
		var destino := dir * dist + Vector3(0, -0.55, 0)
		tw.tween_property(gota, "position", destino, 0.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(gota, "scale", Vector3(0.01, 0.01, 0.01), 0.48).set_delay(0.15)
	tw.finished.connect(cont.queue_free)

func _reproducir_sfx(ruta: String, vol_db: float = -5.0):
	if not ResourceLoader.exists(ruta): return
	var st := load(ruta) as AudioStream
	if st:
		var asp := AudioStreamPlayer.new()
		asp.stream = st
		asp.volume_db = vol_db
		add_child(asp)
		asp.finished.connect(asp.queue_free)
		asp.play()

func _input(event: InputEvent):
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
		_iniciar_partida(false)
	elif _en_mision_cap3 and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var elev := _estudio.call("obtener_elevador_cap3") as Node3D if _estudio and _estudio.has_method("obtener_elevador_cap3") else null
		if is_instance_valid(elev):
			var res: Dictionary = elev.call("intentar_clic_3d", _camara, event.position)
			if bool(res.get("hit", false)):
				_reproducir_sfx("res://assets/sfx/presion_acoplar.ogg", -6.0)
				if bool(res.get("completada", false)) and _mision_cap3_tipo != 2:
					_mision_cap3_completada = true
	elif event is InputEventMouseMotion and (not _esperando or _en_mision_cap3):
		_yaw_offset = clampf(_yaw_offset - event.relative.x * 0.0045, -1.35, 1.35)
		var pitch := -0.16 if _capitulo == 2 else (-0.22 if _en_mision_cap3 else -0.30)
		_camara.rotation = Vector3(pitch, _yaw_base + _yaw_offset, 0.0)
