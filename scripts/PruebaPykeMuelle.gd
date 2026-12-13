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
const PYKE_VFX_SCRIPT = preload("res://scripts/PykeEjecucionVFX.gd")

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
	_pyke_nodo.scale = Vector3.ONE * 0.56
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
		_pyke_meshes.append(n as MeshInstance3D)
	for c in n.get_children():
		_recolectar_meshes_pyke(c)

func _configurar_superficies_pyke(mostrar_scroll: bool, mostrar_nensi: bool):
	for mi in _pyke_meshes:
		if not is_instance_valid(mi) or not mi.mesh:
			continue
		for s in range(mi.mesh.get_surface_count()):
			var sn := str(mi.mesh.surface_get_name(s))
			if sn == "Pyke_Base_Scroll_Mat":
				mi.set_surface_override_material(s, null if mostrar_scroll else _mat_oculto)
			elif sn == "Pyke_Base_Nensi_Mat":
				mi.set_surface_override_material(s, null if mostrar_nensi else _mat_oculto)

func _reproducir_anim_pyke(nombre: String, loop: bool = false, vel: float = 1.0):
	if not is_instance_valid(_pyke_anim):
		return
	if _pyke_anim.has_animation(nombre):
		var anim := _pyke_anim.get_animation(nombre)
		anim.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
		_pyke_anim.speed_scale = vel
		_pyke_anim.play(nombre)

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

	var btn_res := Button.new()
	btn_res.text = "RESTAURAR [R]"
	btn_res.pressed.connect(_restaurar_escena)
	hb_ex.add_child(btn_res)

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
		_pyke_ang_agua += delta * 0.85
		var pos_nueva := Vector3(cos(_pyke_ang_agua) * 5.6, -0.56, sin(_pyke_ang_agua) * 5.2)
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

func secuencia_aviso_1():
	_restaurar_escena()
	await get_tree().process_frame
	_seq_id += 1
	var mi_seq := _seq_id
	_reproduciendo = true
	_lbl_estado.text = "AVISO 1 (3 vidas): Pyke acechando en el agua (Spell 2)..."

	_reproducir_sfx("res://assets/sfx/Pyke_Original_W_SFX_0.ogg", -4.0)
	if is_instance_valid(_pyke_nodo):
		_pyke_nodo.visible = true
		_establecer_apariencia_pyke(true)
		_configurar_superficies_pyke(false, false)
		_pyke_ang_agua = -PI * 0.45
		_pyke_nodo.position = Vector3(cos(_pyke_ang_agua) * 5.6, -0.56, sin(_pyke_ang_agua) * 5.2)
		_reproducir_anim_pyke("Spell2_Move", true)
		_pyke_nadando = true

	for av in _avatares:
		if is_instance_valid(av):
			av.establecer_expresion("sorpresa")

	if not _camara_libre:
		_camara.fov = 60.0
		_camara.position = Vector3(3.6, 4.6, 3.6)
		_camara.look_at(Vector3(0.0, 0.55, 0.0), Vector3.UP)
		await get_tree().create_timer(4.2).timeout
	else:
		await get_tree().create_timer(4.2).timeout
	if mi_seq != _seq_id: return

	_pyke_nadando = false
	if is_instance_valid(_pyke_nodo):
		_pyke_nodo.visible = false
	_reproduciendo = false
	_lbl_estado.text = "Aviso 1 terminado. [R] Restaurar | Prueba Aviso 2 o Ejecución."

func secuencia_aviso_2():
	_restaurar_escena()
	await get_tree().process_frame
	_seq_id += 1
	var mi_seq := _seq_id
	_reproduciendo = true
	_lbl_estado.text = "AVISO 2 (2 vidas): Marca X y fijación visual de Pyke..."

	var pos_vic: Vector3 = _posiciones_asientos[_objetivo_idx]["pos"]
	var av_vic := _avatares[_objetivo_idx]
	if _muelle and _muelle.has_method("actualizar_marca_jugador"):
		_muelle.actualizar_marca_jugador(_objetivo_idx + 1, pos_vic, true, true)
	if is_instance_valid(av_vic):
		av_vic.establecer_expresion("impacto")

	_reproducir_sfx("res://assets/sfx/Pyke_Original_W_SFX_1.ogg", -4.0)

	# Pyke asoma en el agua alineado detrás del objetivo fijándolo visualmente
	var dir_agua := Vector3(pos_vic.x, 0.0, pos_vic.z).normalized()
	var pos_pyke_agua := dir_agua * 5.1 + Vector3(0.0, -0.45, 0.0)
	if is_instance_valid(_pyke_nodo):
		_pyke_nodo.visible = true
		_establecer_apariencia_pyke(true)
		_pyke_nodo.position = pos_pyke_agua
		_pyke_nodo.look_at(pos_vic, Vector3.UP)
		_pyke_nodo.rotate_y(PI)
		_reproducir_anim_pyke("Spell2_Idle", true)

	# Haz espectral rojo/verde fijando al objetivo desde Pyke en el agua
	var haz := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.025
	cyl.bottom_radius = 0.025
	cyl.height = pos_pyke_agua.distance_to(pos_vic + Vector3(0.0, 0.6, 0.0))
	haz.mesh = cyl
	var mat_h := StandardMaterial3D.new()
	mat_h.albedo_color = Color(0.95, 0.18, 0.22, 0.72)
	mat_h.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_h.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	haz.material_override = mat_h
	_contenedor_vfx.add_child(haz)
	var p_ini := pos_pyke_agua + Vector3(0.0, 0.5, 0.0)
	var p_fin := pos_vic + Vector3(0.0, 0.6, 0.0)
	haz.position = (p_ini + p_fin) * 0.5
	haz.look_at(p_fin, Vector3.UP)
	haz.rotate_object_local(Vector3.RIGHT, PI * 0.5)

	if not _camara_libre:
		_camara.fov = 52.0
		var lado := Vector3(-dir_agua.z, 0.0, dir_agua.x)
		_camara.position = -dir_agua * 1.4 + lado * 1.65 + Vector3(0.0, 2.05, 0.0)
		_camara.look_at((pos_vic + pos_pyke_agua) * 0.5 + Vector3(0.0, 0.35, 0.0), Vector3.UP)

	await get_tree().create_timer(3.6).timeout
	if mi_seq != _seq_id: return
	if is_instance_valid(haz):
		haz.queue_free()
	if is_instance_valid(_pyke_nodo):
		_pyke_nodo.visible = false
	_reproduciendo = false
	_lbl_estado.text = "Fijación completada (marca X activa). Pulsa [ESPACIO] para Ejecución."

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

	# FASE 1: Vista aérea de los 4 jugadores en el muelle, suena acecho y el objetivo mira a todos lados
	_lbl_estado.text = "EJECUCIÓN 1/4: Acecho en el muelle (vista aérea)..."
	if not _camara_libre:
		_camara.fov = 60.0
		_camara.position = Vector3(3.4, 4.4, 3.4)
		_camara.look_at(Vector3(0.0, 0.70, 0.0), Vector3.UP)
	await get_tree().create_timer(0.45).timeout
	if mi_seq != _seq_id: return
	_reproducir_sfx("res://assets/sfx/Pyke_Original_W_SFX_0.ogg", -3.0)

	if is_instance_valid(av_vic):
		av_vic.establecer_expresion("sorpresa")
		var rot_base := float(_posiciones_asientos[_objetivo_idx]["rot_y"])
		var tw_look := create_tween()
		tw_look.tween_property(av_vic.modelo_raiz, "rotation:y", rot_base + 0.72, 0.38).set_trans(Tween.TRANS_SINE)
		tw_look.tween_property(av_vic.modelo_raiz, "rotation:y", rot_base - 0.72, 0.52).set_trans(Tween.TRANS_SINE)
		tw_look.tween_property(av_vic.modelo_raiz, "rotation:y", rot_base, 0.35).set_trans(Tween.TRANS_SINE)

	await get_tree().create_timer(1.5).timeout
	if mi_seq != _seq_id: return

	# FASE 2: Pyke emerge del agua alejado de la plataforma y hace Taunt (pergamino visible) apuntando al objetivo
	_lbl_estado.text = "EJECUCIÓN 2/4: Pyke emerge en el agua y revisa su lista (Taunt)..."
	_reproducir_sfx("res://assets/sfx/pyke_chapuzon_extendido.ogg", -6.0)
	var pos_pyke_agua := -dir_centro_vic * 5.2 + Vector3(0.0, -0.35, 0.0)
	if is_instance_valid(_pyke_nodo):
		_pyke_nodo.visible = true
		_establecer_apariencia_pyke(false)
		_configurar_superficies_pyke(true, false)
		_pyke_nodo.position = Vector3(pos_pyke_agua.x, -1.2, pos_pyke_agua.z)
		_pyke_nodo.look_at(pos_vic, Vector3.UP)
		_pyke_nodo.rotate_y(PI)
		var tw_em := create_tween()
		tw_em.tween_property(_pyke_nodo, "position:y", -0.25, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_reproducir_anim_pyke("Taunt_Base", false, 1.35)

	# Cámara desde el punto de vista de los jugadores en el muelle mirando hacia Pyke en el agua
	if not _camara_libre:
		_camara.fov = 48.0
		_camara.position = pos_vic + dir_centro_vic * 0.95 + lado_vic * 0.65 + Vector3(0.0, 1.35, 0.0)
		_camara.look_at(Vector3(pos_pyke_agua.x, 0.65, pos_pyke_agua.z), Vector3.UP)
	await get_tree().create_timer(3.2).timeout
	if mi_seq != _seq_id: return

	# FASE 3: Pyke se oculta en el agua con Recall (pez Nensi visible) y suena Pyke_Original_W_SFX_1.ogg
	_lbl_estado.text = "EJECUCIÓN 3/4: Pyke se sumerge (Recall + Nensi) y desaparece..."
	if is_instance_valid(_pyke_nodo):
		_configurar_superficies_pyke(false, true)
		_reproducir_anim_pyke("Recall_Enter", false, 2.2)
		await get_tree().create_timer(1.25).timeout
		if mi_seq != _seq_id: return
		_pyke_nodo.visible = false
		_configurar_superficies_pyke(false, false)

	var asp_w1 := _reproducir_sfx("res://assets/sfx/Pyke_Original_W_SFX_1.ogg", -2.5)
	if is_instance_valid(av_vic):
		av_vic.establecer_expresion("impacto")
	# Cámara alejada para apreciar toda la zona del objetivo
	if not _camara_libre:
		_camara.fov = 56.0
		_camara.position = pos_vic + dir_centro_vic * 2.6 + lado_vic * 1.45 + Vector3(0.0, 1.75, 0.0)
		_camara.look_at(pos_vic + Vector3(0.0, 0.55, 0.0), Vector3.UP)

	if asp_w1 and asp_w1.stream:
		var dur_w1 := clampf(asp_w1.stream.get_length(), 1.5, 4.5)
		await get_tree().create_timer(dur_w1).timeout
	else:
		await get_tree().create_timer(2.4).timeout
	if mi_seq != _seq_id: return

	# FASE 4: Sale del agua detrás del jugador con Respawn -> Spell4 -> traspasa el mapa hacia abajo rápido
	_lbl_estado.text = "EJECUCIÓN 4/4: ¡Respawn detrás y ejecución hacia el mar!"
	var pos_detras := pos_vic - dir_centro_vic * 0.90
	if is_instance_valid(_pyke_nodo):
		_establecer_apariencia_pyke(false)
		_configurar_superficies_pyke(false, true)
		_pyke_nodo.visible = true
		_pyke_nodo.position = Vector3(pos_detras.x, 0.30, pos_detras.z)
		_pyke_nodo.look_at(pos_vic, Vector3.UP)
		_pyke_nodo.rotate_y(PI)
		_reproducir_anim_pyke("Respawn", false, 2.6)

	if not _camara_libre:
		_camara.fov = 58.0
		_camara.position = pos_vic + dir_centro_vic * 2.75 + lado_vic * 1.65 + Vector3(0.0, 1.85, 0.0)
		_camara.look_at(pos_vic + Vector3(0.0, 0.65, 0.0), Vector3.UP)

	await get_tree().create_timer(0.85).timeout
	if mi_seq != _seq_id: return

	if is_instance_valid(_pyke_nodo):
		_configurar_superficies_pyke(false, false)
		_reproducir_anim_pyke("Spell4", false, 1.35)

	_reproducir_sfx("res://assets/sfx/pyke-sonido.mp3", 1.5)
	var vo_idx := randi_range(1, 6)
	_reproducir_sfx("res://assets/sfx/pyke_vo_%d.ogg" % vo_idx, 0.0)

	await get_tree().create_timer(0.28).timeout
	if mi_seq != _seq_id: return
	if is_instance_valid(_pyke_nodo):
		_reproducir_anim_pyke("Spell4_Hit_nomove", false, 1.2)

	var vfx_x := Node3D.new()
	vfx_x.set_script(PYKE_VFX_SCRIPT)
	_contenedor_vfx.add_child(vfx_x)
	vfx_x.global_position = pos_vic + Vector3(0.0, 0.2, 0.0)
	if vfx_x.has_method("reproducir_tajo"):
		vfx_x.reproducir_tajo()

	_reproducir_sfx("res://assets/sfx/pyke_chapuzon_extendido.ogg", -1.0)
	if is_instance_valid(av_vic):
		av_vic.establecer_animacion("sentado_dano")
		av_vic.establecer_texto_extra("[EJECUTADO]")
		var pos_abajo := Vector3(pos_vic.x, -3.2, pos_vic.z)
		var tw_drop := create_tween().set_parallel(true)
		tw_drop.tween_property(av_vic, "position", pos_abajo, 0.30).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
		if is_instance_valid(_pyke_nodo):
			tw_drop.tween_property(_pyke_nodo, "position", pos_abajo + Vector3(0.0, -0.35, 0.0), 0.30).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)

	await get_tree().create_timer(0.65).timeout
	if mi_seq != _seq_id: return
	if is_instance_valid(av_vic):
		av_vic.visible = false
	if is_instance_valid(_pyke_nodo):
		_pyke_nodo.visible = false
	if _muelle and _muelle.has_method("actualizar_marca_jugador"):
		_muelle.actualizar_marca_jugador(_objetivo_idx + 1, pos_vic, false, false)

	_reproduciendo = false
	_lbl_estado.text = "Ejecución finalizada. Pulsa [R] para restaurar."
