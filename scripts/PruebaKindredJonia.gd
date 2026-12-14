extends Node3D

# Escena de pruebas del Santuario de Jonia (Kindred):
# - Cambio individual del escenario según el Karma (-5 a +5) desde el punto de vista de cada jugador.
# - Arco de Kindred + flechas visualmente idénticas.
# - Mecánica de "Aceptar la muerte" vs "Disparar a otro (y penalización si estaba vacía)".

const ESCENA_CHIBI = preload("res://escenas/personaje_chibi_3d.tscn")
const SCRIPT_CHIBI_FULL = preload("res://scripts/PersonajeChibi3D_Full.gd")
const SANTUARIO_SCRIPT = preload("res://scripts/SantuarioJonia3D.gd")
const ARCO_SCRIPT = preload("res://scripts/ArcoKindred3D.gd")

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
var _karmas: Array[int] = [0, 3, -3, 1]
var _personajes_asiento: Array[int] = [0, 1, 2, 3]

var _pov_idx: int = 0
var _objetivo_idx: int = 1
var _flecha_es_cargada: bool = true
var _en_animacion: bool = false

var _camara_libre: bool = false
var _yaw_libre: float = 0.78
var _pitch_libre: float = -0.52
var _dist_libre: float = 6.2

var _lbl_estado: Label = null
var _lbl_karma_pov: Label = null
var _lbl_flecha_info: Label = null
var _ui_asientos: Array[Dictionary] = []

func _ready():
	_configurar_entorno()
	_santuario = SANTUARIO_SCRIPT.new()
	add_child(_santuario)
	_construir_mesa_y_arco()
	_colocar_4_jugadores()
	_construir_hud()
	_aplicar_pov(_pov_idx)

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
	for i in range(4):
		var fl := ARCO_SCRIPT.crear_flecha_identica()
		fl.position = Vector3(-0.75 + float(i) * 0.14, 1.00, 0.78)
		fl.rotation.y = 0.35
		fl.scale = Vector3.ONE * 0.72
		_contenedor_flechas.add_child(fl)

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
		var nom := str(Network.CATALOGO_PERSONAJES[idx_char]["nombre"])
		av.configurar(i + 1, nom, idx_char, false)
		av.modelo_raiz.rotation.y = rot_y
		av.establecer_sentado(true)
		av.establecer_animacion("sentado_idle")
		_avatares.append(av)

func _construir_hud():
	var hud := CanvasLayer.new()
	add_child(hud)

	var panel := PanelContainer.new()
	panel.position = Vector2(14, 14)
	panel.custom_minimum_size = Vector2(400, 0)
	hud.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	panel.add_child(margin)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	margin.add_child(vb)

	var titulo := Label.new()
	titulo.text = "PRUEBA KINDRED - SANTUARIO DE JONIA"
	titulo.add_theme_font_size_override("font_size", 15)
	vb.add_child(titulo)

	_ui_asientos.clear()
	for i in range(4):
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 4)
		vb.add_child(hb)

		var btn_pov := Button.new()
		btn_pov.text = "POV S%d" % (i + 1)
		btn_pov.pressed.connect(func(): _aplicar_pov(i))
		hb.add_child(btn_pov)

		var lbl_info := Label.new()
		lbl_info.custom_minimum_size = Vector2(165, 0)
		hb.add_child(lbl_info)

		var btn_k_menos := Button.new()
		btn_k_menos.text = "-K"
		btn_k_menos.pressed.connect(func(): _ajustar_karma(i, -1))
		hb.add_child(btn_k_menos)

		var btn_k_mas := Button.new()
		btn_k_mas.text = "+K"
		btn_k_mas.pressed.connect(func(): _ajustar_karma(i, 1))
		hb.add_child(btn_k_mas)

		var btn_obj := Button.new()
		btn_obj.text = "Rival"
		btn_obj.pressed.connect(func():
			_objetivo_idx = i
			_actualizar_hud()
		)
		hb.add_child(btn_obj)

		_ui_asientos.append({"pov": btn_pov, "info": lbl_info, "obj": btn_obj})

	_lbl_karma_pov = Label.new()
	_lbl_karma_pov.add_theme_font_size_override("font_size", 14)
	vb.add_child(_lbl_karma_pov)

	var hb_fl := HBoxContainer.new()
	vb.add_child(hb_fl)
	var btn_toggle_fl := Button.new()
	btn_toggle_fl.text = "Cambiar Flecha (Cargada / Vacía)"
	btn_toggle_fl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_toggle_fl.pressed.connect(func():
		_flecha_es_cargada = not _flecha_es_cargada
		_actualizar_hud()
	)
	hb_fl.add_child(btn_toggle_fl)

	_lbl_flecha_info = Label.new()
	vb.add_child(_lbl_flecha_info)

	var hb_ac := HBoxContainer.new()
	hb_ac.add_theme_constant_override("separation", 6)
	vb.add_child(hb_ac)

	var btn_aceptar := Button.new()
	btn_aceptar.text = "Aceptar Muerte (A sí mismo)"
	btn_aceptar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_aceptar.pressed.connect(_accion_aceptar_muerte)
	hb_ac.add_child(btn_aceptar)

	var btn_rival := Button.new()
	btn_rival.text = "Disparar a Rival"
	btn_rival.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_rival.pressed.connect(_accion_disparar_rival)
	hb_ac.add_child(btn_rival)

	var hb_extra := HBoxContainer.new()
	hb_extra.add_theme_constant_override("separation", 6)
	vb.add_child(hb_extra)

	var btn_cam := Button.new()
	btn_cam.text = "Cámara Libre [C]"
	btn_cam.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_cam.pressed.connect(func(): _camara_libre = not _camara_libre)
	hb_extra.add_child(btn_cam)

	var btn_res := Button.new()
	btn_res.text = "Restaurar [R]"
	btn_res.pressed.connect(_restaurar)
	hb_extra.add_child(btn_res)

	_lbl_estado = Label.new()
	_lbl_estado.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_estado.text = "Cambia el POV (1-4) o ajusta Karma (-K/+K) para ver cómo muta Jonia por jugador."
	vb.add_child(_lbl_estado)

func _aplicar_pov(idx: int):
	_pov_idx = clampi(idx, 0, 3)
	if _objetivo_idx == _pov_idx:
		_objetivo_idx = (_pov_idx + 1) % 4
	_camara_libre = false
	for i in range(4):
		if is_instance_valid(_avatares[i]):
			_avatares[i].visible = (i != _pov_idx) and (_vidas[i] > 0)
	var pos_pov: Vector3 = _posiciones_asientos[_pov_idx]["pos"]
	_camara.position = pos_pov + Vector3(0.0, 0.72, 0.0)
	_camara.look_at(Vector3(0.0, 1.04, 0.0), Vector3.UP)

	var k := _karmas[_pov_idx]
	_santuario.aplicar_karma_visual(k, _world_env, _dir_light, _luz_mesa)
	_arco.actualizar_color_karma(k)
	if k >= 2:
		_santuario.mostrar_oveja(_posiciones_asientos[(_pov_idx + 2) % 4]["pos"])
	else:
		_santuario.ocultar_espiritus()
	_actualizar_hud()

func _ajustar_karma(idx: int, delta: int):
	_karmas[idx] = clampi(_karmas[idx] + delta, -5, 5)
	if idx == _pov_idx:
		_aplicar_pov(_pov_idx)
	else:
		_actualizar_hud()

func _actualizar_hud():
	for i in range(4):
		var d := _ui_asientos[i]
		var k := _karmas[i]
		var signo := "+" if k > 0 else ""
		d["info"].text = "Vidas: %d | Karma: %s%d" % [_vidas[i], signo, k]
		d["pov"].disabled = (i == _pov_idx)
		d["obj"].disabled = (i == _objetivo_idx or i == _pov_idx)
		if is_instance_valid(_avatares[i]):
			_avatares[i].establecer_texto_extra("V:%d | K:%s%d" % [_vidas[i], signo, k])

	var kp := _karmas[_pov_idx]
	var estado_k := "EQUILIBRIO"
	if kp >= 2: estado_k = "BENDECIDO POR LA OVEJA"
	elif kp <= -2: estado_k = "ACECHADO POR EL LOBO (SANGUINARIO)"
	_lbl_karma_pov.text = "POV S%d | Karma: %d -> %s" % [_pov_idx + 1, kp, estado_k]

	var pista_oveja := "Oculta (Karma < +2)"
	if kp >= 2:
		pista_oveja = "Susurro de la Oveja: ¡CARGADA!" if _flecha_es_cargada else "Susurro de la Oveja: Vacía"
	_lbl_flecha_info.text = "Flecha real: %s | %s" % ["CARGADA" if _flecha_es_cargada else "VACÍA", pista_oveja]

func _accion_aceptar_muerte():
	if _en_animacion: return
	_en_animacion = true
	var pos_pov: Vector3 = _posiciones_asientos[_pov_idx]["pos"]
	_pivote_arco.look_at(pos_pov, Vector3.UP)
	_arco.animar_tensado(0.35)
	await get_tree().create_timer(0.40).timeout
	_arco.animar_soltar()

	if _flecha_es_cargada:
		var bloqueo_oveja := _karmas[_pov_idx] >= 4
		if not bloqueo_oveja:
			_vidas[_pov_idx] = maxi(0, _vidas[_pov_idx] - 1)
		_karmas[_pov_idx] = clampi(_karmas[_pov_idx] + 2, -5, 5)
		_lbl_estado.text = "Aceptaste la muerte: +2 Karma. %s" % ("¡La Oveja absorbió el daño!" if bloqueo_oveja else "Recibiste 1 de daño.")
	else:
		_karmas[_pov_idx] = clampi(_karmas[_pov_idx] + 1, -5, 5)
		_lbl_estado.text = "Flecha vacía hacia ti: +1 Karma por tu temple."

	_aplicar_pov(_pov_idx)
	_en_animacion = false

func _accion_disparar_rival():
	if _en_animacion: return
	_en_animacion = true
	var pos_obj: Vector3 = _posiciones_asientos[_objetivo_idx]["pos"]
	_pivote_arco.look_at(pos_obj, Vector3.UP)
	_arco.animar_tensado(0.35)
	await get_tree().create_timer(0.40).timeout
	_arco.animar_soltar()

	if _flecha_es_cargada:
		_vidas[_objetivo_idx] = maxi(0, _vidas[_objetivo_idx] - 1)
		_karmas[_pov_idx] = clampi(_karmas[_pov_idx] - 1, -5, 5)
		if is_instance_valid(_avatares[_objetivo_idx]):
			_avatares[_objetivo_idx].establecer_expresion("impacto")
		_lbl_estado.text = "Disparo cargado al rival S%d: -1 Karma (senda del Lobo)." % (_objetivo_idx + 1)
	else:
		_karmas[_pov_idx] = clampi(_karmas[_pov_idx] - 2, -5, 5)
		var mordisco := _karmas[_pov_idx] <= -2
		if mordisco:
			_vidas[_pov_idx] = maxi(0, _vidas[_pov_idx] - 1)
			await _santuario.animar_caza_lobo(_posiciones_asientos[_pov_idx]["pos"])
		_lbl_estado.text = "¡Flecha vacía al rival! Penalización: -2 Karma.%s" % (" ¡El Lobo te muerde (-1 vida extra)!" if mordisco else "")

	_aplicar_pov(_pov_idx)
	_en_animacion = false

func _restaurar():
	_vidas = [5, 5, 5, 5]
	_karmas = [0, 3, -3, 1]
	_aplicar_pov(_pov_idx)

func _input(event: InputEvent):
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1: _aplicar_pov(0)
			KEY_2: _aplicar_pov(1)
			KEY_3: _aplicar_pov(2)
			KEY_4: _aplicar_pov(3)
			KEY_C: _camara_libre = not _camara_libre
			KEY_R: _restaurar()
	elif _camara_libre and event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_yaw_libre -= event.relative.x * 0.008
		_pitch_libre = clampf(_pitch_libre - event.relative.y * 0.008, -1.1, 0.35)

func _process(_delta: float):
	if _camara_libre and is_instance_valid(_camara):
		_camara.position = Vector3(
			sin(_yaw_libre) * cos(_pitch_libre) * _dist_libre,
			1.45 - sin(_pitch_libre) * _dist_libre,
			cos(_yaw_libre) * cos(_pitch_libre) * _dist_libre
		)
		_camara.look_at(Vector3(0.0, 1.0, 0.0), Vector3.UP)
