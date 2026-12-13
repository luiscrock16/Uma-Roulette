extends Node3D

# Escena de pruebas para las secuencias de Pyke en el Muelle de Aguas Turbias:
#   - Aviso 1 (3 vidas): Pyke nadando en el agua con Spell2_Move rodeando el muelle.
#   - Aviso 2 (2 vidas): Marca roja X + fijación visual espectral de Pyke hacia el objetivo.
#   - Ejecución: Acecho, Pyke en mesa con Taunt (lista y arpón), invisibilidad con W_SFX_1,
#                aparición repentina detrás del objetivo y ejecución arrastrándolo al mar.

const ESCENA_MUELLE = preload("res://escenas/muelle_aguas_turbias.tscn")
const ESCENA_CHIBI = preload("res://escenas/personaje_chibi_3d.tscn")
const SCRIPT_CHIBI_FULL = preload("res://scripts/PersonajeChibi3D_Full.gd")
const ESCOPETA_DESTINO_SCRIPT = preload("res://scripts/EscopetaDestino3D.gd")
const ESCENA_PYKE = preload("res://assets/extras/pyke.glb")
const ESCENA_VFX_GLB = preload("res://assets/models/pyke_ejecucion_vfx.glb")
const SHADER_MARCA_X = preload("res://shaders/pyke_marca_x.gdshader")
const SHADER_TAJO = preload("res://shaders/pyke_tajo_ejecucion.gdshader")

var _world_env: WorldEnvironment = null
var _dir_light: DirectionalLight3D = null
var _luz_mesa: OmniLight3D = null
var _camara: Camera3D = null
var _muelle: Node3D = null
var _pivote_escopeta: Node3D = null
var _contenedor_jugadores: Node3D = null
var _contenedor_vfx: Node3D = null

var _pyke_nodo: Node3D = null
var _pyke_anim: AnimationPlayer = null
var _pyke_meshes: Array[MeshInstance3D] = []
var _mat_oculto: StandardMaterial3D = null
var _pyke_nadando: bool = false
var _pyke_ang_agua: float = 0.0

var _avatares: Array[Node3D] = []
var _posiciones_asientos: Array[Dictionary] = []
var _personajes_asiento: Array[int] = [0, 1, 2, 3]
var _objetivo_idx: int = 2

var _reproduciendo: bool = false
var _camara_libre: bool = false
var _seq_id: int = 0
var _yaw_libre: float = 0.65
var _pitch_libre: float = -0.45
var _dist_libre: float = 5.4

var _lbl_estado: Label = null
var _ui_asientos: Array[Dictionary] = []
var _sfx_players: Array[AudioStreamPlayer] = []

func _ready():
	_construir_escenario_base()
	_colocar_4_jugadores()
	_construir_pyke_3d()
	_construir_hud()
	_restaurar_escena()

func _construir_escenario_base():
	_world_env = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.08, 0.09)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.28, 0.54, 0.50)
	env.ambient_light_energy = 0.65
	_world_env.environment = env
	add_child(_world_env)

	_dir_light = DirectionalLight3D.new()
	_dir_light.rotation_degrees = Vector3(-42.0, 28.0, 0.0)
	_dir_light.light_color = Color(0.88, 0.84, 0.72)
	_dir_light.light_energy = 0.78
	_dir_light.shadow_enabled = false
	add_child(_dir_light)

	_luz_mesa = OmniLight3D.new()
	_luz_mesa.position = Vector3(0.0, 3.05, 0.0)
	_luz_mesa.light_color = Color(1.0, 0.80, 0.52)
	_luz_mesa.light_energy = 1.25
	_luz_mesa.omni_range = 10.5
	add_child(_luz_mesa)

	_camara = Camera3D.new()
	_camara.current = true
	_camara.fov = 60.0
	add_child(_camara)

	_muelle = ESCENA_MUELLE.instantiate()
	add_child(_muelle)
	if _muelle.has_method("establecer_fase_iluminacion"):
		_muelle.establecer_fase_iluminacion(0, _world_env, _dir_light, _luz_mesa, false)

	var mesa := Node3D.new()
	mesa.name = "MesaCentral"
	add_child(mesa)

	var borde := MeshInstance3D.new()
	var bm_b := BoxMesh.new()
	bm_b.size = Vector3(2.55, 0.14, 2.55)
	borde.mesh = bm_b
	borde.position = Vector3(0.0, 0.88, 0.0)
	var mat_b := StandardMaterial3D.new()
	mat_b.albedo_color = Color(0.22, 0.14, 0.09)
	mat_b.roughness = 0.72
	borde.material_override = mat_b
	mesa.add_child(borde)

	var tapete := MeshInstance3D.new()
	var bm_t := BoxMesh.new()
	bm_t.size = Vector3(2.30, 0.04, 2.30)
	tapete.mesh = bm_t
	tapete.position = Vector3(0.0, 0.96, 0.0)
	var mat_t := StandardMaterial3D.new()
	mat_t.albedo_color = Color(0.11, 0.24, 0.20)
	mat_t.roughness = 0.88
	tapete.material_override = mat_t
	mesa.add_child(tapete)

	_pivote_escopeta = Node3D.new()
	_pivote_escopeta.position = Vector3(0.0, 1.05, 0.0)
	add_child(_pivote_escopeta)
	var escopeta = ESCOPETA_DESTINO_SCRIPT.new()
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

func _construir_pyke_3d():
	if not ESCENA_PYKE:
		return
	_pyke_nodo = ESCENA_PYKE.instantiate()
	_pyke_nodo.name = "Pyke3D"
	_pyke_nodo.scale = Vector3.ONE * 1.25
	_pyke_nodo.visible = false
	add_child(_pyke_nodo)
	_pyke_anim = _pyke_nodo.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_mat_oculto = StandardMaterial3D.new()
	_mat_oculto.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_oculto.albedo_color = Color(0.0, 0.0, 0.0, 0.0)
	_mat_oculto.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_recolectar_meshes_pyke(_pyke_nodo)
	_configurar_superficies_pyke(false, false)

func _recolectar_meshes_pyke(n: Node):
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		_pyke_meshes.append(mi)
		if mi.mesh:
			for s in range(mi.mesh.get_surface_count()):
				var mat_orig := mi.get_active_material(s)
				if mat_orig is BaseMaterial3D:
					var mat_lit := (mat_orig as BaseMaterial3D).duplicate() as BaseMaterial3D
					mat_lit.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
					mat_lit.disable_receive_shadows = false
					mat_lit.emission_enabled = false
					mi.set_surface_override_material(s, mat_lit)
	for c in n.get_children():
		_recolectar_meshes_pyke(c)

func _configurar_superficies_pyke(mostrar_scroll: bool, mostrar_nensi: bool):
	for mi in _pyke_meshes:
		if not is_instance_valid(mi) or not mi.mesh:
			continue
		for s in range(mi.mesh.get_surface_count()):
			var sn := str(mi.mesh.surface_get_name(s))
			if sn == "Pyke_Base_Scroll_Mat":
				if mostrar_scroll:
					var m_base := mi.mesh.surface_get_material(s)
					if m_base is BaseMaterial3D:
						var m_dup := (m_base as BaseMaterial3D).duplicate() as BaseMaterial3D
						m_dup.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
						m_dup.emission_enabled = false
						mi.set_surface_override_material(s, m_dup)
					else:
						mi.set_surface_override_material(s, null)
				else:
					mi.set_surface_override_material(s, _mat_oculto)
			elif sn == "Pyke_Base_Nensi_Mat":
				if mostrar_nensi:
					var m_base_n := mi.mesh.surface_get_material(s)
					if m_base_n is BaseMaterial3D:
						var m_dup_n := (m_base_n as BaseMaterial3D).duplicate() as BaseMaterial3D
						m_dup_n.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
						m_dup_n.emission_enabled = false
						mi.set_surface_override_material(s, m_dup_n)
					else:
						mi.set_surface_override_material(s, null)
				else:
					mi.set_surface_override_material(s, _mat_oculto)

func _reproducir_anim_pyke(nombre: String, loop: bool = false, vel: float = 1.0):
	if not is_instance_valid(_pyke_anim):
		return
	if _pyke_anim.has_animation(nombre):
		var anim := _pyke_anim.get_animation(nombre)
		anim.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
		_pyke_anim.speed_scale = vel
		_pyke_anim.play(nombre)

func _esperar_anim_pyke(nombre: String, vel: float = 1.0) -> void:
	if not is_instance_valid(_pyke_anim) or not _pyke_anim.has_animation(nombre):
		return
	_reproducir_anim_pyke(nombre, false, vel)
	while is_instance_valid(_pyke_anim) and _pyke_anim.is_playing() and _pyke_anim.current_animation == nombre:
		var anim_fin: StringName = await _pyke_anim.animation_finished
		if anim_fin == StringName(nombre):
			break

func _obtener_punto_mar_lateral(pos_ref: Vector3) -> Vector3:
	var signo_x := 1.0 if pos_ref.x >= 0.0 else -1.0
	if absf(pos_ref.x) < 0.5:
		signo_x = 1.0 if (_objetivo_idx % 2 == 0) else -1.0
	return Vector3(signo_x * 8.4, -0.30, clampf(pos_ref.z, -2.5, 2.5))

func _establecer_apariencia_pyke(espectral: bool):
	for mi in _pyke_meshes:
		if not is_instance_valid(mi): continue
		if espectral:
			mi.transparency = 0.42
		else:
			mi.transparency = 0.0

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

	var panel := PanelContainer.new()
	panel.position = Vector2(14, 14)
	panel.custom_minimum_size = Vector2(360, 0)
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
	titulo.text = "PRUEBA PYKE - MUELLE DE AGUAS TURBIAS"
	titulo.add_theme_font_size_override("font_size", 15)
	vb.add_child(titulo)

	_ui_asientos.clear()
	for i in range(4):
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 4)
		vb.add_child(hb)

		var lbl_s := Label.new()
		lbl_s.text = "S%d:" % (i + 1)
		lbl_s.custom_minimum_size = Vector2(26, 0)
		hb.add_child(lbl_s)

		var btn_p := Button.new()
		btn_p.text = "<"
		btn_p.pressed.connect(func(): _cambiar_personaje_asiento(i, -1))
		hb.add_child(btn_p)

		var lbl_n := Label.new()
		lbl_n.custom_minimum_size = Vector2(130, 0)
		lbl_n.clip_text = true
		hb.add_child(lbl_n)

		var btn_n := Button.new()
		btn_n.text = ">"
		btn_n.pressed.connect(func(): _cambiar_personaje_asiento(i, 1))
		hb.add_child(btn_n)

		var btn_obj := Button.new()
		btn_obj.text = "Objetivo"
		btn_obj.pressed.connect(func():
			if _reproduciendo: return
			_objetivo_idx = i
			_actualizar_hud()
		)
		hb.add_child(btn_obj)

		_ui_asientos.append({"lbl": lbl_n, "obj": btn_obj})

	var hb_seq := HBoxContainer.new()
	hb_seq.add_theme_constant_override("separation", 6)
	vb.add_child(hb_seq)

	var btn_av1 := Button.new()
	btn_av1.text = "1. AVISO (3 Vidas)"
	btn_av1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_av1.pressed.connect(secuencia_aviso_1)
	hb_seq.add_child(btn_av1)

	var btn_av2 := Button.new()
	btn_av2.text = "2. FIJACIÓN (2 Vidas)"
	btn_av2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_av2.pressed.connect(secuencia_aviso_2)
	hb_seq.add_child(btn_av2)

	var hb_ex := HBoxContainer.new()
	hb_ex.add_theme_constant_override("separation", 6)
	vb.add_child(hb_ex)

	var btn_ejec := Button.new()
	btn_ejec.text = "3. EJECUCIÓN PYKE [ESPACIO]"
	btn_ejec.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_ejec.pressed.connect(secuencia_ejecucion)
	hb_ex.add_child(btn_ejec)

	var hb_vic := HBoxContainer.new()
	hb_vic.add_theme_constant_override("separation", 6)
	vb.add_child(hb_vic)

	var btn_vic := Button.new()
	btn_vic.text = "4. VICTORIA (ORO)"
	btn_vic.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_vic.pressed.connect(secuencia_victoria)
	hb_vic.add_child(btn_vic)

	var btn_res := Button.new()
	btn_res.text = "RESTAURAR [R]"
	btn_res.pressed.connect(_restaurar_escena)
	hb_vic.add_child(btn_res)

	_lbl_estado = Label.new()
	_lbl_estado.text = "Listo. [C] Cámara libre (arrastrar)"
	_lbl_estado.add_theme_font_size_override("font_size", 13)
	_lbl_estado.modulate = Color(0.65, 0.96, 0.90)
	vb.add_child(_lbl_estado)

	_actualizar_hud()

func _actualizar_hud():
	for i in range(_ui_asientos.size()):
		var nom := str(Network.CATALOGO_PERSONAJES[_personajes_asiento[i]]["nombre"])
		var row: Dictionary = _ui_asientos[i]
		(row["lbl"] as Label).text = nom
		(row["obj"] as Button).modulate = Color(1.0, 0.35, 0.35) if i == _objetivo_idx else Color(0.75, 0.75, 0.75)

func _limpiar_sfx():
	for p in _sfx_players:
		if is_instance_valid(p):
			p.stop()
			p.queue_free()
	_sfx_players.clear()

func _reproducir_sfx(ruta: String, vol_db: float = -4.0) -> AudioStreamPlayer:
	if not ResourceLoader.exists(ruta):
		return null
	var st := load(ruta) as AudioStream
	if not st:
		return null
	var asp := AudioStreamPlayer.new()
	asp.stream = st
	asp.volume_db = vol_db
	add_child(asp)
	asp.finished.connect(func():
		if is_instance_valid(asp):
			asp.queue_free()
	)
	asp.play()
	_sfx_players.append(asp)
	return asp

func _restaurar_escena():
	_seq_id += 1
	_reproduciendo = false
	_pyke_nadando = false
	_camara_libre = false
	_limpiar_sfx()
	for c in _contenedor_vfx.get_children():
		c.queue_free()
	if is_instance_valid(_pyke_nodo):
		_pyke_nodo.visible = false
		_establecer_apariencia_pyke(false)
		_configurar_superficies_pyke(false, false)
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
		if _muelle and _muelle.has_method("actualizar_marca_jugador"):
			_muelle.actualizar_marca_jugador(i + 1, _posiciones_asientos[i]["pos"], false, false)

	_camara.fov = 60.0
	_camara.h_offset = 0.0
	_camara.v_offset = 0.0
	_camara.position = Vector3(3.4, 4.2, 3.4)
	_camara.look_at(Vector3(0.0, 0.75, 0.0), Vector3.UP)
	if _lbl_estado:
		_lbl_estado.text = "Listo. Elige un objetivo y prueba Aviso 1, Aviso 2 o Ejecución."

func _process(delta: float):
	if _pyke_nadando and is_instance_valid(_pyke_nodo):
		_pyke_ang_agua += delta * 0.72
		var pos_nueva := Vector3(cos(_pyke_ang_agua) * 8.4, -0.45, sin(_pyke_ang_agua) * 7.6)
		var dir := pos_nueva - _pyke_nodo.position
		_pyke_nodo.position = pos_nueva
		if dir.length() > 0.002:
			_pyke_nodo.rotation.y = atan2(dir.x, dir.z)

	if _camara_libre and is_instance_valid(_camara):
		_camara.position = Vector3(
			sin(_yaw_libre) * cos(_pitch_libre) * _dist_libre,
			1.35 - sin(_pitch_libre) * _dist_libre,
			cos(_yaw_libre) * cos(_pitch_libre) * _dist_libre
		)
		_camara.look_at(Vector3(0.0, 0.9, 0.0), Vector3.UP)

func _input(event: InputEvent):
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE:
				secuencia_ejecucion()
			KEY_R:
				_restaurar_escena()
			KEY_C:
				_camara_libre = not _camara_libre
	elif _camara_libre and event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_yaw_libre -= event.relative.x * 0.008
		_pitch_libre = clampf(_pitch_libre - event.relative.y * 0.008, -1.1, 0.35)

func _girar_avatares_hacia(punto: Vector3, dur: float = 0.40, excluir_idx: int = -1):
	var tw := create_tween().set_parallel(true)
	for i in range(_avatares.size()):
		if i == excluir_idx:
			continue
		var av := _avatares[i]
		if not is_instance_valid(av) or not av.visible:
			continue
		var pos_a: Vector3 = _posiciones_asientos[i]["pos"]
		var d := Vector3(punto.x - pos_a.x, 0.0, punto.z - pos_a.z)
		if d.length() < 0.05:
			continue
		var ang := atan2(d.x, d.z)
		tw.tween_property(av.modelo_raiz, "rotation:y", ang, dur).set_trans(Tween.TRANS_SINE)

func _restaurar_rotacion_avatares(dur: float = 0.40):
	var tw := create_tween().set_parallel(true)
	for i in range(_avatares.size()):
		var av := _avatares[i]
		if not is_instance_valid(av) or not av.visible:
			continue
		var rot_base := float(_posiciones_asientos[i]["rot_y"])
		tw.tween_property(av.modelo_raiz, "rotation:y", rot_base, dur).set_trans(Tween.TRANS_SINE)

func secuencia_aviso_1():
	_restaurar_escena()
	await get_tree().process_frame
	_seq_id += 1
	var mi_seq := _seq_id
	_reproduciendo = true
	_lbl_estado.text = "AVISO 1 (3 vidas): Pyke acechando en el agua (Spell 2)..."

	_reproducir_sfx("res://assets/sfx/Pyke_Original_W_SFX_0.ogg", -4.0)
	var pos_inicial_agua := Vector3(cos(-PI * 0.45) * 8.4, -0.45, sin(-PI * 0.45) * 7.6)
	if is_instance_valid(_pyke_nodo):
		_pyke_nodo.visible = true
		_establecer_apariencia_pyke(true)
		_configurar_superficies_pyke(false, false)
		_pyke_ang_agua = -PI * 0.45
		_pyke_nodo.position = pos_inicial_agua
		_reproducir_anim_pyke("Spell2_Move", true)
		_pyke_nadando = true

	for av in _avatares:
		if is_instance_valid(av):
			av.establecer_expresion("sorpresa")
	_girar_avatares_hacia(pos_inicial_agua, 0.45)

	if not _camara_libre:
		_camara.fov = 60.0
		_camara.position = Vector3(3.6, 4.6, 3.6)
		_camara.look_at(Vector3(0.0, 0.55, 0.0), Vector3.UP)
	await get_tree().create_timer(4.2).timeout
	if mi_seq != _seq_id: return

	_pyke_nadando = false
	if is_instance_valid(_pyke_nodo):
		_pyke_nodo.visible = false
	_restaurar_rotacion_avatares(0.42)
	for av in _avatares:
		if is_instance_valid(av):
			av.establecer_expresion("normal")
	_reproduciendo = false
	_lbl_estado.text = "Aviso 1 terminado. [R] Restaurar | Prueba Aviso 2 o Ejecución."

func secuencia_aviso_2():
	_restaurar_escena()
	await get_tree().process_frame
	_seq_id += 1
	var mi_seq := _seq_id
	_reproduciendo = true
	_lbl_estado.text = "AVISO 2 (2 vidas): Marca X y Pyke fijando objetivo..."

	var pos_vic: Vector3 = _posiciones_asientos[_objetivo_idx]["pos"]
	var av_vic := _avatares[_objetivo_idx]
	if _muelle and _muelle.has_method("actualizar_marca_jugador"):
		_muelle.actualizar_marca_jugador(_objetivo_idx + 1, pos_vic, true, true)
	if is_instance_valid(av_vic):
		av_vic.establecer_expresion("impacto")

	# Pyke alejado en el mar lateral ejecutando Taunt_Base -> Taunt_loop
	var pos_pyke_agua := _obtener_punto_mar_lateral(pos_vic)
	if is_instance_valid(_pyke_nodo):
		_pyke_nodo.visible = true
		_establecer_apariencia_pyke(false)
		_configurar_superficies_pyke(true, false)
		_pyke_nodo.position = pos_pyke_agua
		_pyke_nodo.look_at(pos_vic, Vector3.UP)
		_pyke_nodo.rotate_y(PI)

	_girar_avatares_hacia(pos_pyke_agua, 0.42)
	var asp_mark := _reproducir_sfx("res://assets/sfx/pyke_mark_%d.ogg" % randi_range(1, 5), -1.0)

	if not _camara_libre:
		_camara.fov = 52.0
		var dir_centro := Vector3(-pos_vic.x, 0.0, -pos_vic.z).normalized()
		var lado := Vector3(-dir_centro.z, 0.0, dir_centro.x)
		_camara.position = pos_vic + dir_centro * 1.35 + lado * 0.85 + Vector3(0.0, 1.65, 0.0)
		_camara.look_at(pos_pyke_agua + Vector3(0.0, 0.65, 0.0), Vector3.UP)

	await _esperar_anim_pyke("Taunt_Base", 1.15)
	if mi_seq != _seq_id: return
	_reproducir_anim_pyke("Taunt_loop", true, 1.0)

	# Esperar exactamente a que termine la línea de voz para ocultar a Pyke y volver a la partida
	if asp_mark and is_instance_valid(asp_mark) and asp_mark.playing:
		await asp_mark.finished
		if mi_seq != _seq_id: return

	if is_instance_valid(_pyke_nodo):
		_pyke_nodo.visible = false
	_restaurar_rotacion_avatares(0.42)
	if is_instance_valid(av_vic):
		av_vic.establecer_expresion("normal")
	_reproduciendo = false
	_lbl_estado.text = "Fijación terminada (Pyke oculto, marca X activa). Pulsa [ESPACIO] para Ejecución."

func secuencia_ejecucion():
	_restaurar_escena()
	await get_tree().process_frame
	_seq_id += 1
	var mi_seq := _seq_id
	_reproduciendo = true

	var pos_vic: Vector3 = _posiciones_asientos[_objetivo_idx]["pos"]
	var av_vic := _avatares[_objetivo_idx]
	var dir_centro_vic := Vector3(-pos_vic.x, 0.0, -pos_vic.z).normalized()
	var lado_vic := Vector3(-dir_centro_vic.z, 0.0, dir_centro_vic.x)

	if _muelle and _muelle.has_method("actualizar_marca_jugador"):
		_muelle.actualizar_marca_jugador(_objetivo_idx + 1, pos_vic, true, true)

	# FASE 1: Vista aérea de los 4 jugadores + Pyke ya en Taunt pasa directo a Recall_Enter con Nensi y W_SFX_0
	_lbl_estado.text = "EJECUCIÓN 1/3: Pyke se sumerge (Recall + Nensi) con W_SFX_0..."
	var pos_pyke_agua := _obtener_punto_mar_lateral(pos_vic)
	if is_instance_valid(_pyke_nodo):
		_pyke_nodo.visible = true
		_establecer_apariencia_pyke(false)
		_configurar_superficies_pyke(false, true)
		_pyke_nodo.position = pos_pyke_agua
		_pyke_nodo.look_at(pos_vic, Vector3.UP)
		_pyke_nodo.rotate_y(PI)

	_reproducir_sfx("res://assets/sfx/Pyke_Original_W_SFX_0.ogg", -3.0)
	_girar_avatares_hacia(pos_pyke_agua, 0.40)
	if is_instance_valid(av_vic):
		av_vic.establecer_expresion("sorpresa")

	if not _camara_libre:
		_camara.fov = 54.0
		_camara.position = pos_vic + dir_centro_vic * 1.45 + lado_vic * 0.95 + Vector3(0.0, 1.85, 0.0)
		_camara.look_at(pos_pyke_agua + Vector3(0.0, 0.75, 0.0), Vector3.UP)

	if is_instance_valid(_pyke_nodo):
		await _esperar_anim_pyke("Recall_Enter", 1.55)
		if mi_seq != _seq_id: return
		_pyke_nodo.visible = false
		_configurar_superficies_pyke(false, false)

	# FASE 2: Suena Pyke_Original_W_SFX_1.ogg hasta terminar y aparece la marca X abisal antes del Respawn
	_lbl_estado.text = "EJECUCIÓN 2/3: Acecho invisible (W_SFX_1) y marca X..."
	var asp_w1 := _reproducir_sfx("res://assets/sfx/Pyke_Original_W_SFX_1.ogg", -2.5)
	_girar_avatares_hacia(pos_vic, 0.42, _objetivo_idx)
	if is_instance_valid(av_vic):
		av_vic.establecer_expresion("impacto")
		var rot_base := float(_posiciones_asientos[_objetivo_idx]["rot_y"])
		var tw_look := create_tween()
		tw_look.tween_property(av_vic.modelo_raiz, "rotation:y", rot_base + 0.72, 0.38).set_trans(Tween.TRANS_SINE)
		tw_look.tween_property(av_vic.modelo_raiz, "rotation:y", rot_base - 0.72, 0.52).set_trans(Tween.TRANS_SINE)
		tw_look.tween_property(av_vic.modelo_raiz, "rotation:y", rot_base, 0.35).set_trans(Tween.TRANS_SINE)
	if not _camara_libre:
		_camara.fov = 56.0
		_camara.position = pos_vic + dir_centro_vic * 2.6 + lado_vic * 1.45 + Vector3(0.0, 1.75, 0.0)
		_camara.look_at(pos_vic + Vector3(0.0, 0.55, 0.0), Vector3.UP)

	if asp_w1 and asp_w1.stream:
		var dur_w1 := clampf(asp_w1.stream.get_length(), 1.5, 4.5)
		await get_tree().create_timer(dur_w1 * 0.65).timeout
	else:
		await get_tree().create_timer(1.5).timeout
	if mi_seq != _seq_id: return

	# Trazar la marca X abisal de Pyke antes de mostrarse con Respawn
	var proto_vfx := ESCENA_VFX_GLB.instantiate()
	proto_vfx.visible = false
	_contenedor_vfx.add_child(proto_vfx)

	var grupo_x := Node3D.new()
	grupo_x.position = Vector3(pos_vic.x * 0.80, 1.00, pos_vic.z * 0.80)
	_contenedor_vfx.add_child(grupo_x)
	var mat_x1 := ShaderMaterial.new()
	mat_x1.shader = SHADER_MARCA_X
	mat_x1.set_shader_parameter("slash_draw", 0.0)
	var mat_x2 := ShaderMaterial.new()
	mat_x2.shader = SHADER_MARCA_X
	mat_x2.set_shader_parameter("slash_draw", 0.0)
	var bx1 := _clonar_malla_vfx(proto_vfx, "BrazoMarcaX_1", grupo_x, mat_x1)
	var bx2 := _clonar_malla_vfx(proto_vfx, "BrazoMarcaX_2", grupo_x, mat_x2)
	var luz_x := OmniLight3D.new()
	luz_x.position = pos_vic + Vector3(0.0, 0.65, 0.0)
	luz_x.light_color = Color(0.16, 0.94, 0.96)
	luz_x.light_energy = 0.0
	luz_x.omni_range = 4.6
	_contenedor_vfx.add_child(luz_x)

	var tw_x := create_tween()
	tw_x.tween_method(func(v: float): mat_x1.set_shader_parameter("slash_draw", v), 0.0, 1.0, 0.14).set_trans(Tween.TRANS_CUBIC)
	tw_x.parallel().tween_property(luz_x, "light_energy", 3.2, 0.14)
	tw_x.tween_method(func(v: float): mat_x2.set_shader_parameter("slash_draw", v), 0.0, 1.0, 0.14).set_trans(Tween.TRANS_CUBIC)
	tw_x.parallel().tween_property(luz_x, "light_energy", 4.8, 0.14)
	await tw_x.finished
	await get_tree().create_timer(0.55).timeout
	if mi_seq != _seq_id: return

	# FASE 3: Respawn cortado en 0.96s -> inmediatamente Spell4 -> tajo + splash y caída rápida al mar
	_lbl_estado.text = "EJECUCIÓN 3/3: ¡Respawn (0.96s) y ejecución hacia el mar!"
	var pos_detras := pos_vic - dir_centro_vic * 1.05
	if is_instance_valid(_pyke_nodo):
		_establecer_apariencia_pyke(false)
		_configurar_superficies_pyke(false, false)
		_pyke_nodo.visible = true
		_pyke_nodo.position = Vector3(pos_detras.x, 0.30, pos_detras.z)
		_pyke_nodo.look_at(pos_vic, Vector3.UP)
		_pyke_nodo.rotate_y(PI)
		_reproducir_anim_pyke("Respawn", false, 1.0)

	if not _camara_libre:
		_camara.fov = 58.0
		_camara.position = pos_vic + dir_centro_vic * 2.85 + lado_vic * 1.70 + Vector3(0.0, 1.95, 0.0)
		_camara.look_at(pos_vic + Vector3(0.0, 0.70, 0.0), Vector3.UP)

	await get_tree().create_timer(0.96).timeout
	if mi_seq != _seq_id: return

	_reproducir_sfx("res://assets/sfx/pyke-sonido.mp3", 1.5)
	if is_instance_valid(av_vic) and av_vic.modelo_raiz:
		var tw_up := create_tween()
		tw_up.tween_property(av_vic.modelo_raiz, "rotation:x", -0.58, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	await _esperar_anim_pyke("Spell4", 1.15)
	if mi_seq != _seq_id: return

	_reproducir_anim_pyke("Spell4_Hit_nomove", false, 1.2)
	var vo_idx := randi_range(1, 6)
	_reproducir_sfx("res://assets/sfx/pyke_vo_%d.ogg" % vo_idx, 0.0)

	# Efecto visual de tajo, géiser X, corona de agua y gotas abisales al caer
	var mat_geiser := ShaderMaterial.new()
	mat_geiser.shader = SHADER_MARCA_X
	mat_geiser.set_shader_parameter("is_geyser", true)
	mat_geiser.set_shader_parameter("slash_draw", 0.0)
	mat_geiser.set_shader_parameter("dissolve", 0.0)
	_clonar_malla_vfx(proto_vfx, "GeiserEspinasX", grupo_x, mat_geiser)

	var mat_splash := ShaderMaterial.new()
	mat_splash.shader = SHADER_TAJO
	mat_splash.set_shader_parameter("is_dark_ink", true)
	mat_splash.set_shader_parameter("ink_erode", 0.0)
	var splash := _clonar_malla_vfx(proto_vfx, "CoronaSplashSombra", _contenedor_vfx, mat_splash)
	if splash:
		splash.position = Vector3(pos_vic.x, 0.04, pos_vic.z)
		splash.scale = Vector3(1.35, 0.25, 1.35)

	var tw_vfx := create_tween().set_parallel(true)
	tw_vfx.tween_method(func(v: float): mat_geiser.set_shader_parameter("slash_draw", v), 0.0, 1.0, 0.14)
	tw_vfx.tween_method(func(v: float):
		mat_x1.set_shader_parameter("erupt_flash", v)
		mat_x2.set_shader_parameter("erupt_flash", v)
	, 0.0, 1.0, 0.14)
	tw_vfx.tween_method(func(v: float): mat_splash.set_shader_parameter("ink_erode", v), 0.0, 1.0, 0.55)
	_lanzar_gotas_abisales(pos_vic + Vector3(0.0, 0.5, 0.0))

	_reproducir_sfx("res://assets/sfx/pyke_chapuzon_extendido.ogg", -1.0)
	if is_instance_valid(av_vic):
		av_vic.establecer_animacion("sentado_dano")
		av_vic.establecer_texto_extra("[EJECUTADO]")
		var pos_abajo := Vector3(pos_vic.x, -3.4, pos_vic.z)
		var tw_drop := create_tween().set_parallel(true)
		tw_drop.tween_property(av_vic, "position", pos_abajo, 0.28).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
		if is_instance_valid(_pyke_nodo):
			tw_drop.tween_property(_pyke_nodo, "position", pos_abajo + Vector3(0.0, -0.35, 0.0), 0.28).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)

	await get_tree().create_timer(0.65).timeout
	if mi_seq != _seq_id: return
	if is_instance_valid(av_vic):
		av_vic.visible = false
	if is_instance_valid(_pyke_nodo):
		_pyke_nodo.visible = false
	if _muelle and _muelle.has_method("actualizar_marca_jugador"):
		_muelle.actualizar_marca_jugador(_objetivo_idx + 1, pos_vic, false, false)
	if is_instance_valid(_contenedor_vfx):
		for c in _contenedor_vfx.get_children():
			c.queue_free()

	_reproduciendo = false
	_lbl_estado.text = "Ejecución finalizada. Pulsa [R] para restaurar."

func secuencia_victoria():
	_restaurar_escena()
	await get_tree().process_frame
	_seq_id += 1
	var mi_seq := _seq_id
	_reproduciendo = true
	_lbl_estado.text = "VICTORIA: Pyke entrega el botín de oro al ganador..."

	var pos_vic: Vector3 = _posiciones_asientos[_objetivo_idx]["pos"]
	var av_vic := _avatares[_objetivo_idx]
	var opuesto_idx := (_objetivo_idx + 2) % 4
	var pos_opuesto: Vector3 = _posiciones_asientos[opuesto_idx]["pos"]
	var dir_op := Vector3(pos_opuesto.x, 0.0, pos_opuesto.z).normalized()
	# Pyke en el borde de la plataforma del muelle detrás del jugador opuesto (sin ocultarlo)
	var pos_borde_pyke := dir_op * 3.05
	pos_borde_pyke.y = 0.05

	if is_instance_valid(av_vic):
		av_vic.establecer_expresion("feliz")
		av_vic.establecer_texto_extra("[GANADOR]")

	if is_instance_valid(_pyke_nodo):
		_pyke_nodo.visible = true
		_establecer_apariencia_pyke(false)
		_configurar_superficies_pyke(false, false)
		_pyke_nodo.position = pos_borde_pyke
		_pyke_nodo.look_at(Vector3(pos_vic.x, pos_borde_pyke.y, pos_vic.z), Vector3.UP)
		_pyke_nodo.rotate_y(PI)
		_reproducir_anim_pyke("Idle1", true, 1.0)

	if not _camara_libre:
		_camara.fov = 52.0
		var dir_vic := Vector3(pos_vic.x, 0.0, pos_vic.z).normalized()
		var lado := Vector3(-dir_vic.z, 0.0, dir_vic.x)
		_camara.position = pos_vic + lado * 1.55 + Vector3(0.0, 1.70, 0.0)
		_camara.look_at(Vector3(pos_borde_pyke.x * 0.55, 1.05, pos_borde_pyke.z * 0.55), Vector3.UP)

	var player_voz := _reproducir_sfx("res://assets/sfx/pyke_win_%d.ogg" % randi_range(1, 5), -0.5)
	await get_tree().create_timer(0.85).timeout
	if mi_seq != _seq_id: return

	# Soltar bolsa con monedas de oro sobre la mesa frente al jugador ganador
	var bolsa := _crear_bolsa_oro()
	_contenedor_vfx.add_child(bolsa)
	var pos_inicio_bolsa := Vector3(pos_borde_pyke.x * 0.65, 1.45, pos_borde_pyke.z * 0.65)
	var pos_fin_bolsa := Vector3(pos_vic.x * 0.42, 0.99, pos_vic.z * 0.42)
	bolsa.position = pos_inicio_bolsa
	bolsa.scale = Vector3.ONE * 0.65

	var tw_bolsa := create_tween()
	tw_bolsa.tween_method(func(t: float):
		if not is_instance_valid(bolsa): return
		var p := pos_inicio_bolsa.lerp(pos_fin_bolsa, t)
		p.y += sin(t * PI) * 0.65
		bolsa.position = p
		bolsa.rotation.y = t * TAU * 0.75
		bolsa.scale = Vector3.ONE * lerpf(0.65, 1.0, t)
	, 0.0, 1.0, 0.70).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	await tw_bolsa.finished
	if mi_seq != _seq_id: return

	# Pequeño rebote al caer sobre el tapete
	var tw_reb := create_tween()
	tw_reb.tween_property(bolsa, "position:y", pos_fin_bolsa.y + 0.08, 0.09).set_ease(Tween.EASE_OUT)
	tw_reb.tween_property(bolsa, "position:y", pos_fin_bolsa.y, 0.10).set_ease(Tween.EASE_IN)

	if player_voz and is_instance_valid(player_voz) and player_voz.playing:
		await player_voz.finished
	else:
		await get_tree().create_timer(1.8).timeout
	if mi_seq != _seq_id: return

	# Pyke se retira con animación Death y diálogo 3:54-3:58 desapareciendo lentamente en el agua
	_reproducir_sfx("res://assets/sfx/pyke_retreat.ogg", -0.5)
	if is_instance_valid(_pyke_nodo):
		_configurar_superficies_pyke(false, false)
		var pos_agua_ret := dir_op * 3.85
		var tw_ret := create_tween().set_parallel(true)
		tw_ret.tween_property(_pyke_nodo, "position:x", pos_agua_ret.x, 1.9).set_trans(Tween.TRANS_SINE)
		tw_ret.tween_property(_pyke_nodo, "position:z", pos_agua_ret.z, 1.9).set_trans(Tween.TRANS_SINE)
		tw_ret.tween_property(_pyke_nodo, "position:y", -1.65, 2.2).set_delay(0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		await _esperar_anim_pyke("Death", 1.0)
		if mi_seq != _seq_id: return
		_pyke_nodo.visible = false

	_reproduciendo = false
	_lbl_estado.text = "Victoria finalizada. Pulsa [R] para restaurar."

func _crear_bolsa_oro() -> Node3D:
	var root := Node3D.new()
	root.name = "BolsaMonedasOro"

	var mat_saco := StandardMaterial3D.new()
	mat_saco.albedo_color = Color(0.48, 0.30, 0.16)
	mat_saco.roughness = 0.85

	var mat_cuerda := StandardMaterial3D.new()
	mat_cuerda.albedo_color = Color(0.82, 0.64, 0.24)
	mat_cuerda.roughness = 0.55

	var mat_oro := StandardMaterial3D.new()
	mat_oro.albedo_color = Color(1.0, 0.82, 0.18)
	mat_oro.metallic = 0.85
	mat_oro.roughness = 0.22
	mat_oro.emission_enabled = true
	mat_oro.emission = Color(0.55, 0.40, 0.05)
	mat_oro.emission_energy_multiplier = 0.45

	var cuerpo := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.13
	sm.height = 0.22
	cuerpo.mesh = sm
	cuerpo.position = Vector3(0.0, 0.10, 0.0)
	cuerpo.scale = Vector3(1.05, 0.92, 1.05)
	cuerpo.material_override = mat_saco
	root.add_child(cuerpo)

	var cuello := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.045
	tm.outer_radius = 0.072
	cuello.mesh = tm
	cuello.position = Vector3(0.0, 0.19, 0.0)
	cuello.material_override = mat_cuerda
	root.add_child(cuello)

	var boca := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.085
	cm.bottom_radius = 0.048
	cm.height = 0.065
	boca.mesh = cm
	boca.position = Vector3(0.0, 0.22, 0.0)
	boca.material_override = mat_saco
	root.add_child(boca)

	# Monedas sobresaliendo de la bolsa y esparcidas alrededor
	var cm_moneda := CylinderMesh.new()
	cm_moneda.top_radius = 0.026
	cm_moneda.bottom_radius = 0.026
	cm_moneda.height = 0.008

	for i in range(6):
		var m_top := MeshInstance3D.new()
		m_top.mesh = cm_moneda
		var a := float(i) * (TAU / 6.0)
		m_top.position = Vector3(cos(a) * 0.032, 0.24 + (i % 2) * 0.012, sin(a) * 0.032)
		m_top.rotation = Vector3(0.35 * sin(a), a, 0.35 * cos(a))
		m_top.material_override = mat_oro
		root.add_child(m_top)

	for i in range(7):
		var m_mesa := MeshInstance3D.new()
		m_mesa.mesh = cm_moneda
		var a := float(i) * 0.92 + 0.3
		var r := 0.15 + float(i % 3) * 0.045
		m_mesa.position = Vector3(cos(a) * r, 0.006, sin(a) * r)
		m_mesa.material_override = mat_oro
		root.add_child(m_mesa)

	var luz_oro := OmniLight3D.new()
	luz_oro.light_color = Color(1.0, 0.84, 0.28)
	luz_oro.light_energy = 0.85
	luz_oro.omni_range = 1.4
	luz_oro.position = Vector3(0.0, 0.32, 0.0)
	root.add_child(luz_oro)

	return root

func _clonar_malla_vfx(proto: Node, nombre: String, padre: Node, mat: Material) -> MeshInstance3D:
	var orig := proto.find_child(nombre, true, false) as MeshInstance3D
	if not orig or not orig.mesh:
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = orig.mesh
	mi.transform = orig.transform
	mi.material_override = mat
	padre.add_child(mi)
	return mi

func _lanzar_gotas_abisales(pos: Vector3):
	var p := CPUParticles3D.new()
	p.position = pos
	p.amount = 34
	p.lifetime = 0.75
	p.one_shot = true
	p.explosiveness = 0.90
	p.spread = 180.0
	p.initial_velocity_min = 2.4
	p.initial_velocity_max = 6.0
	p.gravity = Vector3(0.0, -7.5, 0.0)
	var sm := SphereMesh.new()
	sm.radius = 0.036
	sm.height = 0.072
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.20, 0.95, 0.88)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.material = mat
	p.mesh = sm
	_contenedor_vfx.add_child(p)
	p.emitting = true
