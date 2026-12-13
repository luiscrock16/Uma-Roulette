extends Node3D

# Escena de pruebas del Finisher propio en la Habitación del Equipo Spica (laboratorio/sala).
# Permite tener los 4 jugadores en la mesa, cambiar el modelo de cada asiento,
# elegir quién ejecuta a quién y detonar el finisher reutilizando elementos del escenario.

const ESCENA_SPICA = preload("res://escenas/habitacion_spica.tscn")
const ESCENA_CHIBI = preload("res://escenas/personaje_chibi_3d.tscn")
const SCRIPT_CHIBI_FULL = preload("res://scripts/PersonajeChibi3D_Full.gd")
const ESCOPETA_3D_SCRIPT = preload("res://scripts/EscopetaTematica3D.gd")

var _world_env: WorldEnvironment = null
var _dir_light: DirectionalLight3D = null
var _luz_mesa: OmniLight3D = null
var _camara: Camera3D = null
var _spica: Node3D = null
var _pivote_escopeta: Node3D = null
var _contenedor_jugadores: Node3D = null
var _contenedor_vfx: Node3D = null

var _avatares: Array[Node3D] = []
var _posiciones_asientos: Array[Dictionary] = []
var _personajes_asiento: Array[int] = [0, 1, 2, 3]
var _ejecutor_idx: int = 0
var _victima_idx: int = 2

var _reproduciendo: bool = false
var _camara_libre: bool = false
var _seq_id: int = 0
var _yaw_libre: float = 0.55
var _pitch_libre: float = -0.45
var _dist_libre: float = 4.1

var _flash_pantalla: ColorRect = null
var _lbl_estado: Label = null
var _ui_asientos: Array[Dictionary] = []

func _ready():
	_construir_escenario_base()
	_colocar_4_jugadores()
	_construir_hud()
	_restaurar_escena()

func _construir_escenario_base():
	_world_env = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.08, 0.08, 0.12)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.95, 0.94, 0.90)
	env.ambient_light_energy = 0.85
	_world_env.environment = env
	add_child(_world_env)

	_dir_light = DirectionalLight3D.new()
	_dir_light.rotation_degrees = Vector3(-45.0, 30.0, 0.0)
	_dir_light.light_energy = 1.1
	_dir_light.shadow_enabled = false
	add_child(_dir_light)

	_luz_mesa = OmniLight3D.new()
	_luz_mesa.position = Vector3(0.0, 3.05, 0.0)
	_luz_mesa.light_color = Color(1.0, 0.96, 0.88)
	_luz_mesa.light_energy = 1.65
	_luz_mesa.omni_range = 10.5
	add_child(_luz_mesa)

	_camara = Camera3D.new()
	_camara.current = true
	_camara.fov = 58.0
	add_child(_camara)

	_spica = ESCENA_SPICA.instantiate()
	add_child(_spica)

	# Mesa central + tapete verde + escopeta
	var mesa := Node3D.new()
	mesa.name = "MesaCentral"
	add_child(mesa)

	var borde := MeshInstance3D.new()
	var bm_b := BoxMesh.new()
	bm_b.size = Vector3(2.55, 0.14, 2.55)
	borde.mesh = bm_b
	borde.position = Vector3(0.0, 0.88, 0.0)
	var mat_b := StandardMaterial3D.new()
	mat_b.albedo_color = Color(0.36, 0.21, 0.13)
	mat_b.roughness = 0.55
	borde.material_override = mat_b
	mesa.add_child(borde)

	var tapete := MeshInstance3D.new()
	var bm_t := BoxMesh.new()
	bm_t.size = Vector3(2.30, 0.04, 2.30)
	tapete.mesh = bm_t
	tapete.position = Vector3(0.0, 0.96, 0.0)
	var mat_t := StandardMaterial3D.new()
	mat_t.albedo_color = Color(0.22, 0.44, 0.26)
	mat_t.roughness = 0.85
	tapete.material_override = mat_t
	mesa.add_child(tapete)

	_pivote_escopeta = Node3D.new()
	_pivote_escopeta.position = Vector3(0.0, 1.05, 0.0)
	add_child(_pivote_escopeta)
	var escopeta = ESCOPETA_3D_SCRIPT.new()
	_pivote_escopeta.add_child(escopeta)

	_contenedor_jugadores = Node3D.new()
	add_child(_contenedor_jugadores)
	_contenedor_vfx = Node3D.new()
	add_child(_contenedor_vfx)

func _colocar_4_jugadores():
	for c in _contenedor_jugadores.get_children():
		c.queue_free()
	_avatares.clear()
	_posiciones_asientos.clear()

	var dist := 1.72
	for i in range(4):
		var ang := (PI * 0.5) + (TAU / 4.0) * float(i)
		var pos := Vector3(cos(ang) * dist, 0.80, sin(ang) * dist)
		var rot_y := atan2(-pos.x, -pos.z)
		_posiciones_asientos.append({"pos": pos, "rot_y": rot_y})

		var av = ESCENA_CHIBI.instantiate()
		av.set_script(SCRIPT_CHIBI_FULL)
		av.name = "Asiento_%d" % i
		_contenedor_jugadores.add_child(av)
		av.position = pos
		var idx_char := _personajes_asiento[i]
		var nom := str(Network.CATALOGO_PERSONAJES[idx_char]["nombre"])
		av.configurar(i + 1, nom, idx_char, false)
		av.modelo_raiz.rotation.y = rot_y
		av.establecer_sentado(true)
		av.establecer_animacion("sentado_idle")
		_avatares.append(av)

func _cambiar_personaje_asiento(asiento: int, delta: int):
	if _reproduciendo:
		return
	var total := Network.CATALOGO_PERSONAJES.size()
	var nuevo := (_personajes_asiento[asiento] + delta + total) % total
	_personajes_asiento[asiento] = nuevo
	var av := _avatares[asiento]
	if is_instance_valid(av):
		var nom := str(Network.CATALOGO_PERSONAJES[nuevo]["nombre"])
		av.configurar(asiento + 1, nom, nuevo, false)
		av.modelo_raiz.rotation.y = float(_posiciones_asientos[asiento]["rot_y"])
		av.establecer_sentado(true)
		av.establecer_animacion("sentado_idle")
	_actualizar_hud()

func _construir_hud():
	var hud := CanvasLayer.new()
	add_child(hud)

	_flash_pantalla = ColorRect.new()
	_flash_pantalla.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_pantalla.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_pantalla.color = Color(1.0, 0.92, 0.72, 0.0)
	_flash_pantalla.visible = false
	hud.add_child(_flash_pantalla)

	var panel := PanelContainer.new()
	panel.position = Vector2(14, 14)
	panel.custom_minimum_size = Vector2(390, 0)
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
	titulo.text = "PRUEBA FINISHER - HABITACIÓN SPICA"
	titulo.add_theme_font_size_override("font_size", 15)
	vb.add_child(titulo)

	_ui_asientos.clear()
	for i in range(4):
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 4)
		vb.add_child(hb)

		var lbl_seat := Label.new()
		lbl_seat.text = "S%d:" % (i + 1)
		lbl_seat.custom_minimum_size = Vector2(26, 0)
		hb.add_child(lbl_seat)

		var btn_prev := Button.new()
		btn_prev.text = "<"
		btn_prev.pressed.connect(func(): _cambiar_personaje_asiento(i, -1))
		hb.add_child(btn_prev)

		var lbl_nom := Label.new()
		lbl_nom.custom_minimum_size = Vector2(125, 0)
		lbl_nom.clip_text = true
		hb.add_child(lbl_nom)

		var btn_next := Button.new()
		btn_next.text = ">"
		btn_next.pressed.connect(func(): _cambiar_personaje_asiento(i, 1))
		hb.add_child(btn_next)

		var btn_ej := Button.new()
		btn_ej.text = "Ejecutor"
		btn_ej.pressed.connect(func():
			if _reproduciendo: return
			_ejecutor_idx = i
			if _victima_idx == i:
				_victima_idx = (i + 2) % 4
			_actualizar_hud()
		)
		hb.add_child(btn_ej)

		var btn_vic := Button.new()
		btn_vic.text = "Víctima"
		btn_vic.pressed.connect(func():
			if _reproduciendo: return
			_victima_idx = i
			if _ejecutor_idx == i:
				_ejecutor_idx = (i + 2) % 4
			_actualizar_hud()
		)
		hb.add_child(btn_vic)

		_ui_asientos.append({"lbl": lbl_nom, "ej": btn_ej, "vic": btn_vic})

	var hb_acc := HBoxContainer.new()
	hb_acc.add_theme_constant_override("separation", 6)
	vb.add_child(hb_acc)

	var btn_detonar := Button.new()
	btn_detonar.text = "DETONAR FINISHER [ESPACIO]"
	btn_detonar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_detonar.pressed.connect(detonar_finisher)
	hb_acc.add_child(btn_detonar)

	var btn_reset := Button.new()
	btn_reset.text = "RESTAURAR [R]"
	btn_reset.pressed.connect(_restaurar_escena)
	hb_acc.add_child(btn_reset)

	_lbl_estado = Label.new()
	_lbl_estado.text = "Listo. [C] Cámara libre (arrastrar)"
	_lbl_estado.add_theme_font_size_override("font_size", 13)
	_lbl_estado.modulate = Color(0.85, 0.92, 1.0)
	vb.add_child(_lbl_estado)

	_actualizar_hud()

func _actualizar_hud():
	for i in range(_ui_asientos.size()):
		var nom := str(Network.CATALOGO_PERSONAJES[_personajes_asiento[i]]["nombre"])
		var row: Dictionary = _ui_asientos[i]
		(row["lbl"] as Label).text = nom
		var btn_ej: Button = row["ej"]
		var btn_vic: Button = row["vic"]
		btn_ej.modulate = Color(0.45, 1.0, 0.55) if i == _ejecutor_idx else Color(0.75, 0.75, 0.75)
		btn_vic.modulate = Color(1.0, 0.42, 0.42) if i == _victima_idx else Color(0.75, 0.75, 0.75)

func _restaurar_escena():
	_seq_id += 1
	_reproduciendo = false
	_camara_libre = false
	_flash_pantalla.visible = false
	if is_instance_valid(_spica) and _spica.has_method("establecer_fase_iluminacion"):
		_spica.establecer_fase_iluminacion(0, _world_env, _dir_light, _luz_mesa, false)
	for c in _contenedor_vfx.get_children():
		c.queue_free()
	for i in range(_avatares.size()):
		var av := _avatares[i]
		if is_instance_valid(av):
			av.visible = true
			av.position = _posiciones_asientos[i]["pos"]
			av.rotation = Vector3.ZERO
			av.scale = Vector3.ONE
			av.modelo_raiz.rotation = Vector3(0, float(_posiciones_asientos[i]["rot_y"]), 0)
			av.establecer_sentado(true)
			av.establecer_animacion("sentado_idle")
			av.establecer_expresion("normal")
			av.establecer_texto_extra("")
	if is_instance_valid(_pivote_escopeta):
		_pivote_escopeta.position = Vector3(0.0, 1.05, 0.0)
		_pivote_escopeta.rotation = Vector3.ZERO
	_camara.fov = 58.0
	_camara.h_offset = 0.0
	_camara.v_offset = 0.0
	_camara.position = Vector3(2.4, 2.35, 2.4)
	_camara.look_at(Vector3(0.0, 1.05, 0.0), Vector3.UP)
	if _lbl_estado:
		_lbl_estado.text = "Listo. Elige Ejecutor y Víctima y pulsa ESPACIO."

func _process(delta: float):
	if _camara_libre and is_instance_valid(_camara):
		_camara.position = Vector3(
			sin(_yaw_libre) * cos(_pitch_libre) * _dist_libre,
			1.25 - sin(_pitch_libre) * _dist_libre,
			cos(_yaw_libre) * cos(_pitch_libre) * _dist_libre
		)
		_camara.look_at(Vector3(0.0, 1.05, 0.0), Vector3.UP)

func _input(event: InputEvent):
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE:
				detonar_finisher()
			KEY_R:
				_restaurar_escena()
			KEY_C:
				_camara_libre = not _camara_libre
	elif _camara_libre and event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_yaw_libre -= event.relative.x * 0.008
		_pitch_libre = clampf(_pitch_libre - event.relative.y * 0.008, -1.1, 0.35)

func detonar_finisher():
	_restaurar_escena()
	await get_tree().process_frame
	_seq_id += 1
	var mi_seq := _seq_id
	_reproduciendo = true

	var av_ej := _avatares[_ejecutor_idx]
	var av_vic := _avatares[_victima_idx]
	var pos_ej: Vector3 = _posiciones_asientos[_ejecutor_idx]["pos"]
	var pos_vic: Vector3 = _posiciones_asientos[_victima_idx]["pos"]
	var dir_ej_a_vic := (pos_vic - pos_ej).normalized()
	var yaw_hacia_vic := atan2(dir_ej_a_vic.x, dir_ej_a_vic.z)

	# FASE 1: Apagón en la habitación de Spica y foco sobre el Ejecutor
	_lbl_estado.text = "FINISHER 1/3: Apagón en la sala y sentencia..."
	if is_instance_valid(_spica) and _spica.has_method("establecer_fase_iluminacion"):
		_spica.establecer_fase_iluminacion(4, _world_env, _dir_light, _luz_mesa, true)
	for i in range(_avatares.size()):
		if i != _ejecutor_idx and is_instance_valid(_avatares[i]):
			_avatares[i].establecer_expresion("sorpresa")
	if is_instance_valid(av_ej):
		av_ej.establecer_expresion("feliz")
		av_ej.establecer_animacion("sentado_gesto_senalar")
		av_ej.modelo_raiz.rotation.y = yaw_hacia_vic

	if not _camara_libre:
		_camara.fov = 44.0
		var cam_p1 := pos_ej + dir_ej_a_vic * 1.45 + Vector3(0.35, 0.85, 0.0)
		_camara.position = cam_p1
		_camara.look_at(pos_ej + Vector3(0.0, 0.65, 0.0), Vector3.UP)
	await get_tree().create_timer(1.45).timeout
	if mi_seq != _seq_id: return

	# FASE 2: Sobrecarga eléctrica en el techo sobre la Víctima y elevación de la escopeta
	_lbl_estado.text = "FINISHER 2/3: Sobrecarga eléctrica sobre la víctima..."
	if is_instance_valid(_spica) and _spica.has_method("establecer_fase_iluminacion"):
		_spica.establecer_fase_iluminacion(5, _world_env, _dir_light, _luz_mesa, true)
	if is_instance_valid(av_vic):
		av_vic.establecer_expresion("impacto")
		av_vic.establecer_animacion("sentado_cadenas_atado")

	# Chispas cayendo del techo sobre la víctima
	var chispas := CPUParticles3D.new()
	chispas.position = pos_vic + Vector3(0.0, 2.1, 0.0)
	chispas.amount = 36
	chispas.lifetime = 0.85
	chispas.explosiveness = 0.4
	chispas.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	chispas.emission_sphere_radius = 0.35
	chispas.gravity = Vector3(0.0, -5.5, 0.0)
	var sm_c := BoxMesh.new()
	sm_c.size = Vector3(0.04, 0.08, 0.04)
	var mat_c := StandardMaterial3D.new()
	mat_c.albedo_color = Color(1.0, 0.82, 0.25)
	mat_c.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm_c.material = mat_c
	chispas.mesh = sm_c
	_contenedor_vfx.add_child(chispas)

	var tw_gun := create_tween().set_parallel(true)
	tw_gun.tween_property(_pivote_escopeta, "position:y", 1.38, 0.55).set_trans(Tween.TRANS_BACK)
	tw_gun.tween_property(_pivote_escopeta, "rotation:y", yaw_hacia_vic, 0.55).set_trans(Tween.TRANS_SINE)

	if not _camara_libre:
		_camara.fov = 50.0
		var lado := Vector3(-dir_ej_a_vic.z, 0.0, dir_ej_a_vic.x)
		_camara.position = pos_vic - dir_ej_a_vic * 1.65 + lado * 0.95 + Vector3(0.0, 0.92, 0.0)
		_camara.look_at(pos_vic + Vector3(0.0, 0.65, 0.0), Vector3.UP)
	await get_tree().create_timer(1.5).timeout
	if mi_seq != _seq_id: return

	# FASE 3: Disparo sobrecargado + expulsión contra los casilleros/pared
	_lbl_estado.text = "FINISHER 3/3: ¡ELIMINACIÓN!"
	var rayo := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.12
	cyl.bottom_radius = 0.06
	cyl.height = pos_ej.distance_to(pos_vic) + 1.2
	rayo.mesh = cyl
	var mat_r := StandardMaterial3D.new()
	mat_r.albedo_color = Color(1.0, 0.78, 0.28)
	mat_r.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rayo.material_override = mat_r
	_contenedor_vfx.add_child(rayo)
	rayo.position = (Vector3(0.0, 1.38, 0.0) + (pos_vic + Vector3(0.0, 0.65, 0.0))) * 0.5
	rayo.look_at(pos_vic + Vector3(0.0, 0.65, 0.0), Vector3.UP)
	rayo.rotate_object_local(Vector3.RIGHT, PI * 0.5)

	_flash_pantalla.visible = true
	_flash_pantalla.color = Color(1.0, 0.90, 0.65, 0.85)
	var tw_fl := create_tween()
	tw_fl.tween_property(_flash_pantalla, "color:a", 0.0, 0.55)

	if is_instance_valid(av_vic):
		av_vic.establecer_animacion("sentado_dano")
		av_vic.establecer_texto_extra("[ELIMINADO]")
		var tw_fly := create_tween().set_parallel(true)
		tw_fly.tween_property(av_vic, "position", pos_vic + dir_ej_a_vic * 2.4 + Vector3(0.0, 0.85, 0.0), 0.42).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw_fly.tween_property(av_vic, "rotation_degrees:x", -65.0, 0.42)
		tw_fly.tween_property(av_vic, "scale", Vector3.ONE * 0.1, 0.35).set_delay(0.32)

	var tw_r := create_tween()
	tw_r.tween_property(rayo, "scale", Vector3(0.05, 1.0, 0.05), 0.35)
	tw_r.tween_callback(rayo.queue_free)

	if not _camara_libre:
		_camara.fov = 60.0
		_camara.position = Vector3(2.35, 2.15, 2.35)
		_camara.look_at(pos_vic + Vector3(0.0, 0.65, 0.0), Vector3.UP)
		var tw_sh := create_tween()
		tw_sh.tween_method(func(_t: float):
			_camara.h_offset = randf_range(-0.045, 0.045)
			_camara.v_offset = randf_range(-0.045, 0.045)
		, 0.0, 1.0, 0.45)
		tw_sh.tween_callback(func():
			_camara.h_offset = 0.0
			_camara.v_offset = 0.0
		)

	await get_tree().create_timer(1.5).timeout
	if mi_seq != _seq_id: return
	if is_instance_valid(av_vic):
		av_vic.visible = false
	_reproduciendo = false
	_lbl_estado.text = "Finisher completado. Pulsa [R] para restaurar o [ESPACIO] para repetir."
