extends Node3D

# Escena de pruebas para el Finisher estilo TFT (inspirado en Lux Oscuridad Cósmica).
# Controles:
#   ESPACIO : Reproducir / Reiniciar secuencia del Finisher
#   1..5    : Cambiar personaje Uma Chibi
#   L       : Alternar entre Uma Chibi y modelo de referencia Lux (.glb)
#   C       : Alternar cámara cinemática / libre (arrastrar ratón)

const ESCENA_CHIBI = preload("res://escenas/personaje_chibi_3d.tscn")
const SCRIPT_CHIBI_FULL = preload("res://scripts/PersonajeChibi3D_Full.gd")
const RUTA_LUX_GLB = "res://assets/test_finisher/chibi_dark_cosmic_lux.glb"

var _camara: Camera3D = null
var _env: WorldEnvironment = null
var _luz_dir: DirectionalLight3D = null
var _luz_cosmica: OmniLight3D = null

var _contenedor_actor: Node3D = null
var _actor_uma: Node3D = null
var _actor_lux: Node3D = null
var _lux_anim: AnimationPlayer = null
var _victima: Node3D = null

var _orbe_primer_plano: MeshInstance3D = null
var _vortice_fondo: MeshInstance3D = null
var _aura_anillo: MeshInstance3D = null
var _rocas: Array[Dictionary] = []
var _estrella_carga: MeshInstance3D = null
var _destello_cruz: Node3D = null
var _rayo_grupo: Node3D = null
var _rayo_nucleo: MeshInstance3D = null
var _rayo_aura: MeshInstance3D = null
var _particulas_brasas: CPUParticles3D = null

var _lbl_info: Label = null
var _lbl_fase: Label = null

var _personaje_idx: int = 0
var _usar_lux_ref: bool = false
var _camara_libre: bool = false
var _reproduciendo: bool = false
var _seq_id: int = 0
var _tiempo_global: float = 0.0
var _yaw_libre: float = 0.35
var _pitch_libre: float = -0.22
var _dist_libre: float = 4.2

func _ready():
	_construir_entorno_cosmico()
	_construir_vfx_finisher()
	_construir_hud()
	_instanciar_uma(_personaje_idx)
	_instanciar_victima()
	call_deferred("reproducir_finisher")

func _construir_entorno_cosmico():
	_env = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.025, 0.015, 0.055)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.32, 0.20, 0.48)
	env.ambient_light_energy = 0.95
	_env.environment = env
	add_child(_env)

	_luz_dir = DirectionalLight3D.new()
	_luz_dir.rotation_degrees = Vector3(-42.0, 28.0, 0.0)
	_luz_dir.light_color = Color(0.95, 0.85, 1.0)
	_luz_dir.light_energy = 1.15
	_luz_dir.shadow_enabled = false
	add_child(_luz_dir)

	_luz_cosmica = OmniLight3D.new()
	_luz_cosmica.position = Vector3(0.0, 1.1, 0.6)
	_luz_cosmica.light_color = Color(0.78, 0.35, 1.0)
	_luz_cosmica.light_energy = 2.0
	_luz_cosmica.omni_range = 14.0
	add_child(_luz_cosmica)

	_camara = Camera3D.new()
	_camara.current = true
	_camara.fov = 50.0
	add_child(_camara)

	_contenedor_actor = Node3D.new()
	_contenedor_actor.name = "ContenedorActor"
	add_child(_contenedor_actor)

func _construir_vfx_finisher():
	# 1. Orbe oscuro en primer plano para la Toma 1 (como en el video de referencia)
	_orbe_primer_plano = MeshInstance3D.new()
	var sp_orbe := SphereMesh.new()
	sp_orbe.radius = 0.28
	sp_orbe.height = 0.56
	_orbe_primer_plano.mesh = sp_orbe
	var mat_orbe := StandardMaterial3D.new()
	mat_orbe.albedo_color = Color(0.02, 0.015, 0.04)
	mat_orbe.roughness = 0.2
	mat_orbe.emission_enabled = true
	mat_orbe.emission = Color(0.28, 0.10, 0.45)
	mat_orbe.emission_energy_multiplier = 0.55
	_orbe_primer_plano.material_override = mat_orbe
	_orbe_primer_plano.position = Vector3(0.0, 0.66, 0.42)
	_orbe_primer_plano.visible = false
	add_child(_orbe_primer_plano)

	# 2. Vórtice cósmico detrás del personaje
	_vortice_fondo = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 1.4
	torus.outer_radius = 4.6
	_vortice_fondo.mesh = torus
	var mat_v := StandardMaterial3D.new()
	mat_v.albedo_color = Color(0.45, 0.16, 0.65, 0.38)
	mat_v.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_v.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_v.cull_mode = BaseMaterial3D.CULL_DISABLED
	_vortice_fondo.material_override = mat_v
	_vortice_fondo.rotation_degrees = Vector3(72.0, 0.0, 0.0)
	_vortice_fondo.position = Vector3(0.0, 0.9, -1.8)
	add_child(_vortice_fondo)

	# 3. Anillo de aura al abrir los brazos (Toma 2)
	_aura_anillo = MeshInstance3D.new()
	var t_aura := TorusMesh.new()
	t_aura.inner_radius = 0.55
	t_aura.outer_radius = 0.72
	_aura_anillo.mesh = t_aura
	var mat_a := StandardMaterial3D.new()
	mat_a.albedo_color = Color(1.0, 0.65, 0.95, 0.85)
	mat_a.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_a.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_aura_anillo.material_override = mat_a
	_aura_anillo.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_aura_anillo.position = Vector3(0.0, 1.05, -0.15)
	_aura_anillo.visible = false
	add_child(_aura_anillo)

	# 4. Rocas espaciales flotantes
	var mat_roca := StandardMaterial3D.new()
	mat_roca.albedo_color = Color(0.24, 0.16, 0.22)
	mat_roca.roughness = 0.85
	mat_roca.emission_enabled = true
	mat_roca.emission = Color(0.55, 0.22, 0.08)
	mat_roca.emission_energy_multiplier = 0.35
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for i in range(18):
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		var s := rng.randf_range(0.08, 0.28)
		bm.size = Vector3(s, s * rng.randf_range(0.6, 1.3), s * rng.randf_range(0.7, 1.2))
		mi.mesh = bm
		mi.material_override = mat_roca
		var ang := rng.randf_range(0.0, TAU)
		var rad := rng.randf_range(1.1, 3.8)
		var base_pos := Vector3(cos(ang) * rad, rng.randf_range(-0.3, 1.9), sin(ang) * rad + 1.2)
		mi.position = base_pos
		mi.rotation = Vector3(rng.randf_range(0, TAU), rng.randf_range(0, TAU), rng.randf_range(0, TAU))
		add_child(mi)
		_rocas.append({"nodo": mi, "base": base_pos, "vel": rng.randf_range(0.6, 1.6), "fase": rng.randf_range(0, TAU)})

	# 5. Estrella de carga en mano / distancia (Toma 3)
	_estrella_carga = MeshInstance3D.new()
	var sp_est := SphereMesh.new()
	sp_est.radius = 0.12
	sp_est.height = 0.24
	_estrella_carga.mesh = sp_est
	var mat_est := StandardMaterial3D.new()
	mat_est.albedo_color = Color(1.0, 0.72, 0.25)
	mat_est.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_estrella_carga.material_override = mat_est
	_estrella_carga.visible = false
	add_child(_estrella_carga)

	_destello_cruz = Node3D.new()
	var mat_cruz := StandardMaterial3D.new()
	mat_cruz.albedo_color = Color(1.0, 0.62, 0.18, 0.95)
	mat_cruz.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_cruz.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for rot_z in [0.0, 90.0]:
		var b := MeshInstance3D.new()
		var bm_c := BoxMesh.new()
		bm_c.size = Vector3(1.8, 0.05, 0.05)
		b.mesh = bm_c
		b.rotation_degrees.z = rot_z
		b.material_override = mat_cruz
		_destello_cruz.add_child(b)
	_destello_cruz.position = Vector3(0.0, 0.9, 4.2)
	_destello_cruz.visible = false
	add_child(_destello_cruz)

	# 6. Rayo cósmico masivo (Toma 4)
	_rayo_grupo = Node3D.new()
	_rayo_grupo.position = Vector3(0.0, 0.92, 0.35)
	_rayo_grupo.visible = false
	add_child(_rayo_grupo)

	_rayo_nucleo = MeshInstance3D.new()
	var cyl_n := CylinderMesh.new()
	cyl_n.top_radius = 0.24
	cyl_n.bottom_radius = 0.12
	cyl_n.height = 14.0
	_rayo_nucleo.mesh = cyl_n
	_rayo_nucleo.rotation_degrees.x = 90.0
	_rayo_nucleo.position = Vector3(0.0, 0.0, 7.0)
	var mat_rn := StandardMaterial3D.new()
	mat_rn.albedo_color = Color(1.0, 0.78, 0.28)
	mat_rn.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_rayo_nucleo.material_override = mat_rn
	_rayo_grupo.add_child(_rayo_nucleo)

	_rayo_aura = MeshInstance3D.new()
	var cyl_a := CylinderMesh.new()
	cyl_a.top_radius = 0.68
	cyl_a.bottom_radius = 0.30
	cyl_a.height = 14.0
	_rayo_aura.mesh = cyl_a
	_rayo_aura.rotation_degrees.x = 90.0
	_rayo_aura.position = Vector3(0.0, 0.0, 7.0)
	var mat_ra := StandardMaterial3D.new()
	mat_ra.albedo_color = Color(0.62, 0.18, 0.95, 0.45)
	mat_ra.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_ra.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_rayo_aura.material_override = mat_ra
	_rayo_grupo.add_child(_rayo_aura)

	# 7. Brasas / fragmentos cósmicos (final Toma 4)
	_particulas_brasas = CPUParticles3D.new()
	_particulas_brasas.position = Vector3(0.0, 0.9, 4.2)
	_particulas_brasas.amount = 48
	_particulas_brasas.lifetime = 1.6
	_particulas_brasas.one_shot = true
	_particulas_brasas.explosiveness = 0.88
	_particulas_brasas.spread = 180.0
	_particulas_brasas.initial_velocity_min = 2.0
	_particulas_brasas.initial_velocity_max = 6.5
	_particulas_brasas.gravity = Vector3(0.0, -0.4, 0.0)
	var sm_p := BoxMesh.new()
	sm_p.size = Vector3(0.09, 0.09, 0.04)
	var mat_p := StandardMaterial3D.new()
	mat_p.albedo_color = Color(1.0, 0.45, 0.15)
	mat_p.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm_p.material = mat_p
	_particulas_brasas.mesh = sm_p
	_particulas_brasas.emitting = false
	add_child(_particulas_brasas)

func _construir_hud():
	var hud := CanvasLayer.new()
	add_child(hud)

	_lbl_fase = Label.new()
	_lbl_fase.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_lbl_fase.offset_top = 18.0
	_lbl_fase.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_fase.add_theme_font_size_override("font_size", 24)
	_lbl_fase.modulate = Color(1.0, 0.88, 0.98)
	hud.add_child(_lbl_fase)

	_lbl_info = Label.new()
	_lbl_info.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_lbl_info.offset_top = -54.0
	_lbl_info.offset_bottom = -14.0
	_lbl_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_info.add_theme_font_size_override("font_size", 16)
	_lbl_info.text = "[ESPACIO] Reproducir Finisher   |   [1-5] Cambiar Uma   |   [L] Modelo Lux Ref   |   [C] Cámara Libre"
	hud.add_child(_lbl_info)

func _instanciar_uma(idx: int):
	if is_instance_valid(_actor_uma):
		_actor_uma.queue_free()
		_actor_uma = null
	_actor_uma = ESCENA_CHIBI.instantiate()
	_actor_uma.set_script(SCRIPT_CHIBI_FULL)
	_contenedor_actor.add_child(_actor_uma)
	var nom := str(Network.CATALOGO_PERSONAJES[idx]["nombre"])
	_actor_uma.configurar(1, nom, idx, false)
	if _actor_uma.label_nombre:
		_actor_uma.label_nombre.visible = false
	_actor_uma.establecer_sentado(false)
	_actor_uma.establecer_animacion("idle_lobby")
	_actor_uma.visible = not _usar_lux_ref

func _instanciar_victima():
	_victima = ESCENA_CHIBI.instantiate()
	_victima.set_script(SCRIPT_CHIBI_FULL)
	add_child(_victima)
	_victima.configurar(2, "Objetivo", 2, false)
	if _victima.label_nombre:
		_victima.label_nombre.visible = false
	_victima.establecer_sentado(false)
	_victima.establecer_animacion("idle_lobby")
	_victima.position = Vector3(0.0, 0.0, 4.2)
	_victima.rotation_degrees.y = 180.0

func _cargar_lux_referencia():
	if is_instance_valid(_actor_lux):
		return
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var ruta_abs := ProjectSettings.globalize_path(RUTA_LUX_GLB)
	if not FileAccess.file_exists(ruta_abs):
		ruta_abs = "E:/PROYECTOS GODOT/Ruleta Umas/test/chibi_dark_cosmic_lux (1).glb"
	if doc.append_from_file(ruta_abs, state) == OK:
		_actor_lux = doc.generate_scene(state)
		_contenedor_actor.add_child(_actor_lux)
		_lux_anim = _actor_lux.find_child("AnimationPlayer", true, false) as AnimationPlayer
		_actor_lux.visible = _usar_lux_ref

func _process(delta: float):
	_tiempo_global += delta
	if is_instance_valid(_vortice_fondo):
		_vortice_fondo.rotation.z += delta * 0.45
	for r in _rocas:
		var nodo: Node3D = r["nodo"]
		if is_instance_valid(nodo):
			nodo.position.y = (r["base"] as Vector3).y + sin(_tiempo_global * float(r["vel"]) + float(r["fase"])) * 0.14
			nodo.rotation.y += delta * 0.6

	if _camara_libre and is_instance_valid(_camara):
		var pos_c := Vector3(
			sin(_yaw_libre) * cos(_pitch_libre) * _dist_libre,
			0.95 - sin(_pitch_libre) * _dist_libre,
			cos(_yaw_libre) * cos(_pitch_libre) * _dist_libre
		)
		_camara.position = pos_c
		_camara.look_at(Vector3(0.0, 0.9, 0.4), Vector3.UP)

func _input(event: InputEvent):
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE:
				reproducir_finisher()
			KEY_C:
				_camara_libre = not _camara_libre
			KEY_L:
				_usar_lux_ref = not _usar_lux_ref
				if _usar_lux_ref:
					_cargar_lux_referencia()
				if is_instance_valid(_actor_uma):
					_actor_uma.visible = not _usar_lux_ref
				if is_instance_valid(_actor_lux):
					_actor_lux.visible = _usar_lux_ref
				reproducir_finisher()
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
				_personaje_idx = event.keycode - KEY_1
				_usar_lux_ref = false
				if is_instance_valid(_actor_lux):
					_actor_lux.visible = false
				_instanciar_uma(_personaje_idx)
				reproducir_finisher()
	elif _camara_libre and event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_yaw_libre -= event.relative.x * 0.008
		_pitch_libre = clampf(_pitch_libre - event.relative.y * 0.008, -1.1, 0.45)

func reproducir_finisher():
	_seq_id += 1
	var mi_seq := _seq_id
	_reproduciendo = true

	# Reset visual
	_contenedor_actor.position = Vector3.ZERO
	_contenedor_actor.rotation = Vector3.ZERO
	_orbe_primer_plano.visible = false
	_aura_anillo.visible = false
	_estrella_carga.visible = false
	_destello_cruz.visible = false
	_rayo_grupo.visible = false
	_particulas_brasas.emitting = false
	if is_instance_valid(_victima):
		_victima.visible = true
		_victima.scale = Vector3.ONE
		_victima.establecer_animacion("idle_lobby")

	if _usar_lux_ref and is_instance_valid(_lux_anim):
		_lux_anim.play("Finisher01")
	elif is_instance_valid(_actor_uma):
		_actor_uma.establecer_animacion("idle_lobby")
		_actor_uma.establecer_expresion("burlon")

	# TOMA 1 (0.0s - 2.4s): Primer plano sobre el orbe oscuro
	_lbl_fase.text = "TOMA 1: Primer plano cósmico"
	_orbe_primer_plano.visible = true
	if not _camara_libre:
		_camara.fov = 38.0
		_camara.position = Vector3(0.05, 1.03, 0.80)
		_camara.look_at(Vector3(0.0, 1.02, 0.0), Vector3.UP)
		var tw1 := create_tween()
		tw1.tween_property(_camara, "position", Vector3(0.03, 1.04, 0.66), 2.3).set_trans(Tween.TRANS_SINE)
	await get_tree().create_timer(2.4).timeout
	if mi_seq != _seq_id: return

	# TOMA 2 (2.4s - 4.0s): Contrapicado frontal con brazos abiertos y levitación
	_lbl_fase.text = "TOMA 2: Elevación y apertura cósmica"
	_orbe_primer_plano.visible = false
	_aura_anillo.visible = true
	_aura_anillo.scale = Vector3(0.3, 0.3, 0.3)
	if is_instance_valid(_actor_uma) and not _usar_lux_ref:
		_actor_uma.establecer_animacion("celebrar")
		_actor_uma.establecer_expresion("feliz")
	var tw_lev := create_tween().set_parallel(true)
	tw_lev.tween_property(_contenedor_actor, "position:y", 0.42, 1.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw_lev.tween_property(_aura_anillo, "scale", Vector3(2.4, 2.4, 2.4), 1.4).set_trans(Tween.TRANS_CUBIC)
	if not _camara_libre:
		_camara.fov = 56.0
		_camara.position = Vector3(0.0, 0.38, 1.88)
		_camara.look_at(Vector3(0.0, 0.88, 0.0), Vector3.UP)
		var tw2 := create_tween()
		tw2.tween_property(_camara, "position", Vector3(0.0, 0.44, 2.08), 1.55).set_trans(Tween.TRANS_SINE)
	await get_tree().create_timer(1.6).timeout
	if mi_seq != _seq_id: return

	# TOMA 3 (4.0s - 5.7s): 3/4 por encima del hombro apuntando y cargando singularidad
	_lbl_fase.text = "TOMA 3: Apuntado 3/4 y destello de singularidad"
	_aura_anillo.visible = false
	if _usar_lux_ref and is_instance_valid(_lux_anim):
		_lux_anim.play("Finisher02")
	elif is_instance_valid(_actor_uma):
		_actor_uma.establecer_animacion("gesto_senalar")
		_actor_uma.establecer_expresion("serio")
	_estrella_carga.visible = true
	_estrella_carga.position = Vector3(0.22, 1.12, 0.45)
	_estrella_carga.scale = Vector3.ONE * 0.4
	var tw_est := create_tween()
	tw_est.tween_property(_estrella_carga, "position", Vector3(0.0, 0.90, 4.2), 0.75).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw_est.tween_callback(func():
		if mi_seq == _seq_id:
			_estrella_carga.visible = false
			_destello_cruz.visible = true
			_destello_cruz.scale = Vector3.ONE * 0.2
			var tw_cr := create_tween()
			tw_cr.tween_property(_destello_cruz, "scale", Vector3.ONE * 1.4, 0.35).set_trans(Tween.TRANS_BACK)
	)
	if not _camara_libre:
		_camara.fov = 52.0
		_camara.position = Vector3(-0.78, 1.42, -0.62)
		_camara.look_at(Vector3(0.55, 0.95, 2.8), Vector3.UP)
	await get_tree().create_timer(1.7).timeout
	if mi_seq != _seq_id: return

	# TOMA 4 (5.7s - 7.6s): Plano general diagonal con rayo cósmico y explosión de brasas
	_lbl_fase.text = "TOMA 4: Rayo cósmico y desintegración"
	_destello_cruz.visible = false
	if _usar_lux_ref and is_instance_valid(_lux_anim):
		_lux_anim.play("Finisher03")
	elif is_instance_valid(_actor_uma):
		_actor_uma.establecer_expresion("burlon")
	_rayo_grupo.visible = true
	_rayo_grupo.position = Vector3(0.0, 1.12, 0.35)
	_rayo_grupo.scale = Vector3(0.1, 0.1, 1.0)
	var tw_ray := create_tween()
	tw_ray.tween_property(_rayo_grupo, "scale", Vector3(1.25, 1.25, 1.0), 0.18).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw_ray.tween_interval(0.75)
	tw_ray.tween_property(_rayo_grupo, "scale", Vector3(0.01, 0.01, 1.0), 0.45).set_trans(Tween.TRANS_SINE)

	if is_instance_valid(_victima):
		_victima.establecer_animacion("sentado_disparado")
		var tw_v := create_tween()
		tw_v.tween_property(_victima, "scale", Vector3.ONE * 0.02, 0.35).set_delay(0.15)
		tw_v.tween_callback(func(): _victima.visible = false)

	_particulas_brasas.restart()
	_particulas_brasas.emitting = true

	if not _camara_libre:
		_camara.fov = 62.0
		_camara.position = Vector3(2.95, 1.95, -1.65)
		_camara.look_at(Vector3(0.2, 0.9, 2.2), Vector3.UP)
		var tw_shake := create_tween()
		tw_shake.tween_method(func(_t: float):
			_camara.h_offset = randf_range(-0.04, 0.04)
			_camara.v_offset = randf_range(-0.04, 0.04)
		, 0.0, 1.0, 0.65)
		tw_shake.tween_callback(func():
			_camara.h_offset = 0.0
			_camara.v_offset = 0.0
		)
	await get_tree().create_timer(1.9).timeout
	if mi_seq != _seq_id: return
	_rayo_grupo.visible = false
	_lbl_fase.text = "FINISHER COMPLETADO (ESPACIO para repetir)"
	_reproduciendo = false
