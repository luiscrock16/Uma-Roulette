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

var _asteroide_principal: Node3D = null
var _halo_cabeza: MeshInstance3D = null
var _galaxia_disco: Node3D = null
var _rocas: Array[Dictionary] = []
var _planetas: Array[Dictionary] = []

var _orbe_mano: MeshInstance3D = null
var _eclipse_grupo: Node3D = null
var _destello_cruz: Node3D = null
var _rayo_guia: MeshInstance3D = null
var _rayo_grupo: Node3D = null
var _rayo_nucleo: MeshInstance3D = null
var _rayo_aura: MeshInstance3D = null
var _particulas_brasas: CPUParticles3D = null
var _flash_pantalla: ColorRect = null

var _lbl_info: Label = null
var _lbl_fase: Label = null
var _vfx_sprites_2d: Dictionary = {} # solo GameCamera: Finisher_Intro, Finisher_Outro
var _vfx_3d: Dictionary = {} # nombre_efecto -> {nodo: MeshInstance3D, mat: StandardMaterial3D, frames: Array[Texture2D], fps: float, loop: bool, activo: bool, t: float}

var _personaje_idx: int = 0
var _usar_lux_ref: bool = false
var _camara_libre: bool = false
var _seq_id: int = 0
var _tiempo_global: float = 0.0
var _yaw_libre: float = 0.35
var _pitch_libre: float = -0.18
var _dist_libre: float = 4.8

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
	env.background_color = Color(0.02, 0.015, 0.05)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.36, 0.24, 0.52)
	env.ambient_light_energy = 1.0
	_env.environment = env
	add_child(_env)

	_luz_dir = DirectionalLight3D.new()
	_luz_dir.rotation_degrees = Vector3(-35.0, 25.0, 0.0)
	_luz_dir.light_color = Color(0.98, 0.88, 1.0)
	_luz_dir.light_energy = 1.15
	_luz_dir.shadow_enabled = false
	add_child(_luz_dir)

	_luz_cosmica = OmniLight3D.new()
	_luz_cosmica.position = Vector3(0.0, 1.2, 1.2)
	_luz_cosmica.light_color = Color(0.82, 0.40, 1.0)
	_luz_cosmica.light_energy = 1.8
	_luz_cosmica.omni_range = 18.0
	add_child(_luz_cosmica)

	_camara = Camera3D.new()
	_camara.current = true
	_camara.fov = 50.0
	add_child(_camara)

	_contenedor_actor = Node3D.new()
	_contenedor_actor.name = "ContenedorActor"
	add_child(_contenedor_actor)

func _construir_vfx_finisher():
	# 1. Asteroide principal (en Toma 1 y 2 está en primer plano; en Toma 3 está a distancia)
	_asteroide_principal = Node3D.new()
	_asteroide_principal.name = "AsteroidePrincipal"
	var m_ast := MeshInstance3D.new()
	var sp_ast := SphereMesh.new()
	sp_ast.radius = 0.45
	sp_ast.height = 0.85
	m_ast.mesh = sp_ast
	m_ast.scale = Vector3(1.4, 0.72, 1.2)
	var mat_ast := StandardMaterial3D.new()
	mat_ast.albedo_color = Color(0.04, 0.03, 0.07)
	mat_ast.roughness = 0.85
	mat_ast.emission_enabled = true
	mat_ast.emission = Color(0.22, 0.08, 0.35)
	mat_ast.emission_energy_multiplier = 0.35
	m_ast.material_override = mat_ast
	_asteroide_principal.add_child(m_ast)
	add_child(_asteroide_principal)

	# 2. Halo sutil detrás de la cabeza en Toma 2
	_halo_cabeza = MeshInstance3D.new()
	var t_halo := TorusMesh.new()
	t_halo.inner_radius = 0.28
	t_halo.outer_radius = 0.34
	_halo_cabeza.mesh = t_halo
	var mat_h := StandardMaterial3D.new()
	mat_h.albedo_color = Color(1.0, 0.55, 0.92, 0.58)
	mat_h.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_h.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_halo_cabeza.material_override = mat_h
	_halo_cabeza.position = Vector3(0.0, 0.86, -0.06)
	_halo_cabeza.scale = Vector3(1.15, 0.35, 1.15)
	_halo_cabeza.visible = false
	_contenedor_actor.add_child(_halo_cabeza)

	# 3. Disco de galaxia espiral bajo el espacio en Toma 4
	_galaxia_disco = Node3D.new()
	_galaxia_disco.position = Vector3(0.0, -1.8, 5.5)
	for i in range(3):
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 1.6 + float(i) * 1.4
		tm.outer_radius = 2.4 + float(i) * 1.5
		ring.mesh = tm
		var mr := StandardMaterial3D.new()
		mr.albedo_color = Color(0.24 + float(i) * 0.08, 0.14, 0.46 + float(i) * 0.12, 0.28)
		mr.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mr.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ring.material_override = mr
		ring.scale = Vector3(1.3, 0.12, 1.0)
		_galaxia_disco.add_child(ring)
	add_child(_galaxia_disco)

	# 4. Planetas en la trayectoria del láser cósmico (Toma 4)
	var datos_planetas := [
		{"pos": Vector3(0.0, 1.05, 3.0), "rad": 0.42, "col": Color(0.45, 0.18, 0.42), "en_ruta": true},
		{"pos": Vector3(0.0, 1.38, 6.2), "rad": 0.72, "col": Color(0.22, 0.14, 0.44), "en_ruta": true},
		{"pos": Vector3(0.0, 1.72, 9.6), "rad": 0.56, "col": Color(0.32, 0.16, 0.38), "en_ruta": true},
		{"pos": Vector3(3.2, -0.35, 6.8), "rad": 1.15, "col": Color(0.26, 0.14, 0.40), "en_ruta": false},
		{"pos": Vector3(-1.8, 2.5, 5.0), "rad": 0.35, "col": Color(0.18, 0.16, 0.36), "en_ruta": false},
	]
	for dp in datos_planetas:
		var p_nodo := Node3D.new()
		p_nodo.position = dp["pos"]
		var m_p := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = float(dp["rad"])
		sp.height = float(dp["rad"]) * 2.0
		m_p.mesh = sp
		var mp := StandardMaterial3D.new()
		mp.albedo_color = dp["col"]
		mp.roughness = 0.75
		mp.emission_enabled = true
		mp.emission = (dp["col"] as Color) * 0.45
		m_p.material_override = mp
		p_nodo.add_child(m_p)

		# Fragmentos ocultos para cuando el láser destruye el planeta
		var frags := Node3D.new()
		frags.visible = false
		var mat_f := StandardMaterial3D.new()
		mat_f.albedo_color = Color(0.28, 0.14, 0.12)
		mat_f.emission_enabled = true
		mat_f.emission = Color(1.0, 0.32, 0.08)
		mat_f.emission_energy_multiplier = 1.6
		for k in range(10):
			var fm := MeshInstance3D.new()
			var bm := BoxMesh.new()
			var sz := float(dp["rad"]) * 0.42
			bm.size = Vector3(sz, sz * 0.7, sz * 0.8)
			fm.mesh = bm
			fm.material_override = mat_f
			frags.add_child(fm)
		p_nodo.add_child(frags)
		add_child(p_nodo)
		_planetas.append({
			"nodo": p_nodo,
			"esfera": m_p,
			"frags": frags,
			"en_ruta": dp["en_ruta"],
			"pos_base": dp["pos"],
			"rad": dp["rad"]
		})

	# 5. Rocas espaciales flotantes
	var mat_roca := StandardMaterial3D.new()
	mat_roca.albedo_color = Color(0.18, 0.13, 0.22)
	mat_roca.roughness = 0.85
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for i in range(16):
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		var s := rng.randf_range(0.06, 0.20)
		bm.size = Vector3(s, s * rng.randf_range(0.6, 1.3), s * rng.randf_range(0.7, 1.2))
		mi.mesh = bm
		mi.material_override = mat_roca
		var ang := rng.randf_range(0.0, TAU)
		var rad := rng.randf_range(1.2, 4.2)
		var base_pos := Vector3(cos(ang) * rad, rng.randf_range(0.1, 2.2), sin(ang) * rad + 2.5)
		mi.position = base_pos
		mi.rotation = Vector3(rng.randf_range(0, TAU), rng.randf_range(0, TAU), rng.randf_range(0, TAU))
		add_child(mi)
		_rocas.append({"nodo": mi, "base": base_pos, "vel": rng.randf_range(0.6, 1.6), "fase": rng.randf_range(0, TAU)})

	# 6. Orbe en mano + eclipse/agujero negro dorado + destello de singularidad (Toma 3)
	_eclipse_grupo = Node3D.new()
	var sp_bh := SphereMesh.new()
	sp_bh.radius = 0.55
	sp_bh.height = 1.10
	var m_bh := MeshInstance3D.new()
	m_bh.mesh = sp_bh
	var mat_bh := StandardMaterial3D.new()
	mat_bh.albedo_color = Color(0.01, 0.005, 0.02)
	mat_bh.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m_bh.material_override = mat_bh
	_eclipse_grupo.add_child(m_bh)
	var t_ecl := TorusMesh.new()
	t_ecl.inner_radius = 0.54
	t_ecl.outer_radius = 0.63
	var m_ecl := MeshInstance3D.new()
	m_ecl.mesh = t_ecl
	m_ecl.rotation_degrees.x = 90.0
	var mat_ecl := StandardMaterial3D.new()
	mat_ecl.albedo_color = Color(1.0, 0.72, 0.22, 0.92)
	mat_ecl.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_ecl.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m_ecl.material_override = mat_ecl
	_eclipse_grupo.add_child(m_ecl)
	_eclipse_grupo.position = Vector3(0.0, 0.85, 6.5)
	_eclipse_grupo.visible = false
	add_child(_eclipse_grupo)

	_orbe_mano = MeshInstance3D.new()
	var sp_est := SphereMesh.new()
	sp_est.radius = 0.09
	sp_est.height = 0.18
	_orbe_mano.mesh = sp_est
	var mat_est := StandardMaterial3D.new()
	mat_est.albedo_color = Color(1.0, 0.78, 0.28)
	mat_est.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_orbe_mano.material_override = mat_est
	_orbe_mano.visible = false
	add_child(_orbe_mano)

	_destello_cruz = Node3D.new()
	var mat_cruz := StandardMaterial3D.new()
	mat_cruz.albedo_color = Color(1.0, 0.65, 0.16, 0.95)
	mat_cruz.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_cruz.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for rot_z in [0.0, 90.0]:
		var b := MeshInstance3D.new()
		var bm_c := BoxMesh.new()
		bm_c.size = Vector3(2.2, 0.055, 0.055)
		b.mesh = bm_c
		b.rotation_degrees.z = rot_z
		b.material_override = mat_cruz
		_destello_cruz.add_child(b)
	var sp_centro := MeshInstance3D.new()
	var sc_m := SphereMesh.new()
	sc_m.radius = 0.22
	sc_m.height = 0.44
	sp_centro.mesh = sc_m
	sp_centro.material_override = mat_est
	_destello_cruz.add_child(sp_centro)
	_destello_cruz.visible = false
	add_child(_destello_cruz)

	# 7. Rayo guía fino (fase inicial de carga) + Rayo cósmico masivo (Toma 4)
	_rayo_guia = MeshInstance3D.new()
	var cyl_g := CylinderMesh.new()
	cyl_g.top_radius = 0.025
	cyl_g.bottom_radius = 0.025
	cyl_g.height = 14.0
	_rayo_guia.mesh = cyl_g
	_rayo_guia.rotation_degrees.x = 90.0
	_rayo_guia.visible = false
	add_child(_rayo_guia)
	_rayo_guia.material_override = mat_est

	_rayo_grupo = Node3D.new()
	_rayo_grupo.visible = false
	add_child(_rayo_grupo)

	_rayo_nucleo = MeshInstance3D.new()
	var cyl_n := CylinderMesh.new()
	cyl_n.top_radius = 0.36
	cyl_n.bottom_radius = 0.14
	cyl_n.height = 14.0
	_rayo_nucleo.mesh = cyl_n
	_rayo_nucleo.rotation_degrees.x = 90.0
	_rayo_nucleo.position = Vector3(0.0, 0.0, 7.0)
	var mat_rn := StandardMaterial3D.new()
	mat_rn.albedo_color = Color(1.0, 0.78, 0.24)
	mat_rn.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_rayo_nucleo.material_override = mat_rn
	_rayo_grupo.add_child(_rayo_nucleo)

	_rayo_aura = MeshInstance3D.new()
	var cyl_a := CylinderMesh.new()
	cyl_a.top_radius = 0.92
	cyl_a.bottom_radius = 0.35
	cyl_a.height = 14.0
	_rayo_aura.mesh = cyl_a
	_rayo_aura.rotation_degrees.x = 90.0
	_rayo_aura.position = Vector3(0.0, 0.0, 7.0)
	var mat_ra := StandardMaterial3D.new()
	mat_ra.albedo_color = Color(0.58, 0.14, 0.92, 0.45)
	mat_ra.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_ra.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_rayo_aura.material_override = mat_ra
	_rayo_grupo.add_child(_rayo_aura)

	# 8. Brasas / fragmentos cósmicos (final Toma 4)
	_particulas_brasas = CPUParticles3D.new()
	_particulas_brasas.position = Vector3(0.0, 1.35, 5.5)
	_particulas_brasas.amount = 70
	_particulas_brasas.lifetime = 1.6
	_particulas_brasas.one_shot = true
	_particulas_brasas.explosiveness = 0.90
	_particulas_brasas.spread = 180.0
	_particulas_brasas.initial_velocity_min = 3.0
	_particulas_brasas.initial_velocity_max = 8.5
	_particulas_brasas.gravity = Vector3.ZERO
	var sm_p := BoxMesh.new()
	sm_p.size = Vector3(0.11, 0.11, 0.04)
	var mat_p := StandardMaterial3D.new()
	mat_p.albedo_color = Color(1.0, 0.36, 0.08)
	mat_p.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm_p.material = mat_p
	_particulas_brasas.mesh = sm_p
	_particulas_brasas.emitting = false
	add_child(_particulas_brasas)

	# 9. Objetos VFX 3D en el mundo (__origin / Root) usando las texturas animadas capturadas
	_crear_vfx_3d("Finisher_Shot01_01", Vector3(0.0, 0.72, -0.35), 2.4, 10.0, true)
	_crear_vfx_3d("Finisher_Shot02_01", Vector3(0.18, 0.88, 0.42), 1.4, 9.0, false)
	_crear_vfx_3d("Finisher_Shot02_02", Vector3(0.0, 0.75, 6.5), 3.6, 10.0, false)
	_crear_vfx_3d("Finisher_Shot03_Boom01", Vector3(0.0, 1.38, 6.2), 4.8, 10.0, false)
	_crear_vfx_3d("Finisher_Shot03_Boom02", Vector3(0.0, 1.15, 3.8), 4.4, 10.0, false)
	_crear_vfx_3d("Finisher_Shot03_Boom03", Vector3(0.0, 1.65, 9.2), 5.2, 10.0, false)

func _construir_hud():
	var capa_vfx := CanvasLayer.new()
	capa_vfx.layer = 1
	add_child(capa_vfx)

	var mat_add := CanvasItemMaterial.new()
	mat_add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	# Solo Finisher_Intro y Finisher_Outro tienen Placement = GameCamera (100% pantalla)
	var vp_size := Vector2(1280.0, 720.0)
	var defs_vfx := [
		{"nom": "Finisher_Intro", "fps": 10.0, "loop": false, "alpha": 0.95},
		{"nom": "Finisher_Outro", "fps": 9.0, "loop": false, "alpha": 0.92},
	]
	for d in defs_vfx:
		var nom := str(d["nom"])
		var sf := _cargar_sprite_frames_efecto(nom, float(d["fps"]), bool(d["loop"]))
		if sf:
			var spr := AnimatedSprite2D.new()
			spr.name = "VFX_%s" % nom
			spr.sprite_frames = sf
			spr.material = mat_add
			spr.position = vp_size * 0.5
			var tex0 := sf.get_frame_texture("default", 0)
			if tex0 and tex0.get_width() > 0:
				var esc := maxf(vp_size.x / float(tex0.get_width()), vp_size.y / float(tex0.get_height()))
				spr.scale = Vector2(esc, esc)
			else:
				spr.scale = Vector2(3.2, 3.2)
			spr.modulate = Color(1.0, 1.0, 1.0, float(d["alpha"]))
			spr.visible = false
			capa_vfx.add_child(spr)
			_vfx_sprites_2d[nom] = spr

	var hud := CanvasLayer.new()
	hud.layer = 2
	add_child(hud)

	_flash_pantalla = ColorRect.new()
	_flash_pantalla.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_pantalla.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_pantalla.color = Color(1.0, 0.45, 0.12, 0.0)
	_flash_pantalla.visible = false
	hud.add_child(_flash_pantalla)

	_lbl_fase = Label.new()
	_lbl_fase.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_lbl_fase.offset_top = 18.0
	_lbl_fase.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_fase.add_theme_font_size_override("font_size", 22)
	_lbl_fase.modulate = Color(1.0, 0.90, 0.98)
	hud.add_child(_lbl_fase)

	_lbl_info = Label.new()
	_lbl_info.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_lbl_info.offset_top = -50.0
	_lbl_info.offset_bottom = -12.0
	_lbl_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_info.add_theme_font_size_override("font_size", 15)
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
	if is_instance_valid(_galaxia_disco):
		_galaxia_disco.rotation.y += delta * 0.35
	if is_instance_valid(_halo_cabeza) and _halo_cabeza.visible:
		_halo_cabeza.rotation.y += delta * 2.5
	for r in _rocas:
		var nodo: Node3D = r["nodo"]
		if is_instance_valid(nodo):
			nodo.position.y = (r["base"] as Vector3).y + sin(_tiempo_global * float(r["vel"]) + float(r["fase"])) * 0.14
			nodo.rotation.y += delta * 0.6

	for k in _vfx_3d.keys():
		var d: Dictionary = _vfx_3d[k]
		if not d["activo"]:
			continue
		var frames: Array = d["frames"]
		if frames.is_empty():
			continue
		d["t"] += delta * float(d["fps"])
		var idx := int(d["t"])
		if idx >= frames.size():
			if d["loop"]:
				idx = idx % frames.size()
			else:
				idx = frames.size() - 1
				d["activo"] = false
		(d["mat"] as StandardMaterial3D).albedo_texture = frames[idx]

	if _camara_libre and is_instance_valid(_camara):
		var pos_c := Vector3(
			sin(_yaw_libre) * cos(_pitch_libre) * _dist_libre,
			0.95 - sin(_pitch_libre) * _dist_libre,
			cos(_yaw_libre) * cos(_pitch_libre) * _dist_libre
		)
		_camara.position = pos_c
		_camara.look_at(Vector3(0.0, 0.85, 0.8), Vector3.UP)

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

func _reiniciar_planetas():
	for p in _planetas:
		p["nodo"].visible = true
		p["esfera"].visible = true
		p["frags"].visible = false
		p["nodo"].position = p["pos_base"]

func reproducir_finisher():
	_seq_id += 1
	var mi_seq := _seq_id

	_contenedor_actor.position = Vector3.ZERO
	_contenedor_actor.rotation = Vector3.ZERO
	_halo_cabeza.visible = false
	_eclipse_grupo.visible = false
	_orbe_mano.visible = false
	_destello_cruz.visible = false
	_rayo_guia.visible = false
	_rayo_grupo.visible = false
	_particulas_brasas.emitting = false
	_flash_pantalla.visible = false
	_ocultar_todos_vfx_2d()
	_ocultar_todos_vfx_3d()
	_reiniciar_planetas()

	# Colocar el asteroide en primer plano con el personaje víctima en versión mini observando desde arriba
	_asteroide_principal.visible = true
	_asteroide_principal.position = Vector3(0.0, 0.14, 0.85)
	_asteroide_principal.scale = Vector3.ONE
	if is_instance_valid(_victima):
		_victima.visible = true
		_victima.scale = Vector3.ONE * 0.13
		_victima.position = Vector3(0.24, 0.45, 0.85)
		_victima.rotation_degrees.y = 180.0
		_victima.establecer_animacion("idle_lobby")
		_victima.establecer_expresion("sorpresa")

	if _usar_lux_ref and is_instance_valid(_lux_anim):
		_lux_anim.play("Finisher01")
	elif is_instance_valid(_actor_uma):
		_actor_uma.establecer_animacion("idle_lobby")
		_actor_uma.establecer_expresion("burlon")

	# TOMA 1 (0.0s - 2.3s): Primer plano del rostro mirando sobre el asteroide donde está la mini víctima
	_lbl_fase.text = "TOMA 1: Observando a la víctima mini sobre el asteroide"
	_reproducir_vfx_2d("Finisher_Intro")
	_reproducir_vfx_3d("Finisher_Shot01_01", Vector3(0.0, 0.72, -0.35), 2.4)
	if not _camara_libre:
		_camara.fov = 34.0
		_camara.position = Vector3(0.04, 0.72, 1.38)
		_camara.look_at(Vector3(0.02, 0.70, 0.0), Vector3.UP)
		var tw1 := create_tween()
		tw1.tween_property(_camara, "position", Vector3(0.02, 0.73, 1.24), 2.2).set_trans(Tween.TRANS_SINE)
	await get_tree().create_timer(2.3).timeout
	if mi_seq != _seq_id: return

	# TOMA 2 (2.3s - 4.0s): Contrapicado alzándose sobre el asteroide mientras la mini víctima queda opacada
	_lbl_fase.text = "TOMA 2: Alzándose sobre el asteroide"
	_halo_cabeza.visible = true
	if is_instance_valid(_actor_uma) and not _usar_lux_ref:
		_actor_uma.establecer_animacion("finisher_brazos_abiertos")
		_actor_uma.establecer_expresion("feliz")
	var tw_lev := create_tween()
	tw_lev.tween_property(_contenedor_actor, "position:y", 0.16, 1.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if not _camara_libre:
		_camara.fov = 48.0
		_camara.position = Vector3(0.0, 0.50, 1.62)
		_camara.look_at(Vector3(0.0, 0.72, 0.0), Vector3.UP)
		var tw2 := create_tween()
		tw2.tween_property(_camara, "position", Vector3(0.0, 0.54, 1.78), 1.65).set_trans(Tween.TRANS_SINE)
	await get_tree().create_timer(1.7).timeout
	if mi_seq != _seq_id: return

	# TOMA 3 (4.0s - 5.7s): Cambio de cámara a distancia del asteroide y carga inicial del rayo
	_lbl_fase.text = "TOMA 3: Preparando el rayo a distancia del asteroide"
	_ocultar_vfx_2d("Finisher_Intro")
	_ocultar_vfx_3d("Finisher_Shot01_01")
	_reproducir_vfx_3d("Finisher_Shot02_01", Vector3(0.18, 0.88, 0.42), 1.3)
	_reproducir_vfx_3d("Finisher_Shot02_02", Vector3(0.0, 0.75, 6.5), 3.6)
	_halo_cabeza.visible = false
	_asteroide_principal.position = Vector3(0.0, 0.25, 6.5)
	_asteroide_principal.scale = Vector3.ONE * 0.75
	if is_instance_valid(_victima):
		_victima.scale = Vector3.ONE * 0.24
		_victima.position = Vector3(0.0, 0.57, 6.5)
	if _usar_lux_ref and is_instance_valid(_lux_anim):
		_lux_anim.play("Finisher02")
	elif is_instance_valid(_actor_uma):
		_actor_uma.establecer_animacion("finisher_apuntar")
		_actor_uma.establecer_expresion("serio")

	_orbe_mano.visible = true
	_orbe_mano.position = Vector3(0.18, 0.88, 0.42)
	_orbe_mano.scale = Vector3.ONE * 0.9
	_eclipse_grupo.visible = true
	_eclipse_grupo.position = Vector3(0.0, 0.78, 6.5)
	_eclipse_grupo.scale = Vector3.ONE * 0.85
	_destello_cruz.position = Vector3(0.0, 0.70, 6.5)
	_destello_cruz.visible = false
	var tw_est := create_tween()
	tw_est.tween_interval(0.35)
	tw_est.tween_callback(func():
		if mi_seq == _seq_id:
			_orbe_mano.visible = false
			_destello_cruz.visible = true
			_destello_cruz.scale = Vector3.ONE * 0.25
			var tw_cr := create_tween()
			tw_cr.tween_property(_destello_cruz, "scale", Vector3.ONE * 1.4, 0.45).set_trans(Tween.TRANS_BACK)
	)
	if not _camara_libre:
		_camara.fov = 50.0
		_camara.position = Vector3(-0.76, 0.96, -0.58)
		_camara.look_at(Vector3(0.35, 0.62, 3.2), Vector3.UP)
	await get_tree().create_timer(1.7).timeout
	if mi_seq != _seq_id: return

	# TOMA 4 (5.7s - 8.4s): Perspectiva lateral amplia con planetas en la trayectoria del láser
	_lbl_fase.text = "TOMA 4a: Haz de apuntado atravesando los planetas"
	_ocultar_vfx_3d("Finisher_Shot02_01")
	_ocultar_vfx_3d("Finisher_Shot02_02")
	_destello_cruz.visible = false
	_eclipse_grupo.visible = false
	_asteroide_principal.visible = false
	if is_instance_valid(_victima):
		_victima.visible = false
	if _usar_lux_ref and is_instance_valid(_lux_anim):
		_lux_anim.play("Finisher03")
	elif is_instance_valid(_actor_uma):
		_actor_uma.establecer_expresion("burlon")

	var origen_rayo := Vector3(0.0, 0.88, 0.35)
	var dir_rayo := Vector3(0.0, 0.11, 1.0).normalized()
	_rayo_guia.visible = true
	_rayo_guia.position = origen_rayo + dir_rayo * 7.0
	_rayo_guia.look_at(origen_rayo + dir_rayo * 14.0, Vector3.UP)
	_rayo_guia.rotate_object_local(Vector3.RIGHT, PI * 0.5)

	if not _camara_libre:
		_camara.fov = 56.0
		_camara.position = Vector3(6.8, 1.35, 3.6)
		_camara.look_at(Vector3(0.0, 1.15, 5.2), Vector3.UP)
	await get_tree().create_timer(0.55).timeout
	if mi_seq != _seq_id: return

	# TOMA 4b: Explosión del rayo cósmico y destrucción secuencial de los planetas
	_lbl_fase.text = "TOMA 4b: Descarga cósmica destruyendo planetas"
	_reproducir_vfx_3d("Finisher_Shot03_Boom01", Vector3(0.0, 1.38, 6.2), 4.8)
	_reproducir_vfx_3d("Finisher_Shot03_Boom02", Vector3(0.0, 1.15, 3.8), 4.4)
	_reproducir_vfx_3d("Finisher_Shot03_Boom03", Vector3(0.0, 1.65, 9.2), 5.2)
	_rayo_guia.visible = false
	_rayo_grupo.visible = true
	_rayo_grupo.position = origen_rayo
	_rayo_grupo.look_at(origen_rayo + dir_rayo * 14.0, Vector3.UP)
	_rayo_grupo.scale = Vector3(0.1, 0.1, 1.0)
	var tw_ray := create_tween()
	tw_ray.tween_property(_rayo_grupo, "scale", Vector3(1.45, 1.45, 1.0), 0.18).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw_ray.tween_interval(0.95)
	tw_ray.tween_property(_rayo_grupo, "scale", Vector3(0.01, 0.01, 1.0), 0.45).set_trans(Tween.TRANS_SINE)

	for p in _planetas:
		if p["en_ruta"]:
			var retardo := float((p["pos_base"] as Vector3).z) * 0.055
			_destruir_planeta_con_retardo(p, retardo, mi_seq)

	_particulas_brasas.restart()
	_particulas_brasas.emitting = true

	if not _camara_libre:
		var tw_shake := create_tween()
		tw_shake.tween_method(func(_t: float):
			_camara.h_offset = randf_range(-0.05, 0.05)
			_camara.v_offset = randf_range(-0.05, 0.05)
		, 0.0, 1.0, 0.95)
		tw_shake.tween_callback(func():
			_camara.h_offset = 0.0
			_camara.v_offset = 0.0
		)
	await get_tree().create_timer(1.15).timeout
	if mi_seq != _seq_id: return

	# TOMA 4c: Destello final naranja y dispersión
	_lbl_fase.text = "TOMA 4c: Estallido cósmico final"
	_ocultar_vfx_3d("Finisher_Shot03_Boom01")
	_ocultar_vfx_3d("Finisher_Shot03_Boom02")
	_ocultar_vfx_3d("Finisher_Shot03_Boom03")
	_reproducir_vfx_2d("Finisher_Outro")
	_flash_pantalla.visible = true
	_flash_pantalla.color = Color(1.0, 0.42, 0.08, 0.0)
	var tw_fl := create_tween()
	tw_fl.tween_property(_flash_pantalla, "color:a", 0.55, 0.12)
	tw_fl.tween_property(_flash_pantalla, "color:a", 0.0, 0.75).set_trans(Tween.TRANS_SINE)
	await tw_fl.finished
	if mi_seq != _seq_id: return
	_flash_pantalla.visible = false
	_rayo_grupo.visible = false
	_ocultar_todos_vfx_2d()
	_ocultar_todos_vfx_3d()
	_lbl_fase.text = "FINISHER COMPLETADO (ESPACIO para repetir)"

func _crear_vfx_3d(nombre_efecto: String, pos: Vector3, escala: float, fps: float, loop: bool):
	var frames := _cargar_lista_frames_efecto(nombre_efecto)
	if frames.is_empty():
		return
	var mi := MeshInstance3D.new()
	mi.name = "VFX3D_%s" % nombre_efecto
	var qm := QuadMesh.new()
	qm.size = Vector2(escala, escala)
	mi.mesh = qm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_texture = frames[0]
	mi.material_override = mat
	mi.position = pos
	mi.visible = false
	add_child(mi)
	_vfx_3d[nombre_efecto] = {
		"nodo": mi,
		"mat": mat,
		"frames": frames,
		"fps": fps,
		"loop": loop,
		"activo": false,
		"t": 0.0
	}

func _reproducir_vfx_3d(nombre_efecto: String, pos: Vector3, escala: float = 1.0):
	if not _vfx_3d.has(nombre_efecto):
		return
	var d: Dictionary = _vfx_3d[nombre_efecto]
	var mi: MeshInstance3D = d["nodo"]
	if is_instance_valid(mi):
		mi.position = pos
		(mi.mesh as QuadMesh).size = Vector2(escala, escala)
		mi.visible = true
	d["t"] = 0.0
	d["activo"] = true
	var frames: Array = d["frames"]
	if not frames.is_empty():
		(d["mat"] as StandardMaterial3D).albedo_texture = frames[0]

func _ocultar_vfx_3d(nombre_efecto: String):
	if not _vfx_3d.has(nombre_efecto):
		return
	var d: Dictionary = _vfx_3d[nombre_efecto]
	d["activo"] = false
	if is_instance_valid(d["nodo"]):
		d["nodo"].visible = false

func _ocultar_todos_vfx_3d():
	for k in _vfx_3d.keys():
		_ocultar_vfx_3d(k)

func _cargar_lista_frames_efecto(nombre_efecto: String) -> Array[Texture2D]:
	var lista: Array[Texture2D] = []
	var base_dir := "res://assets/test_finisher/finisher_assets/%s" % nombre_efecto
	for i in range(1, 30):
		var ruta := "%s/%s_frame_%02d.png" % [base_dir, nombre_efecto, i]
		var tex: Texture2D = null
		if ResourceLoader.exists(ruta):
			tex = load(ruta) as Texture2D
		else:
			var abs_p := ProjectSettings.globalize_path(ruta)
			if FileAccess.file_exists(abs_p):
				var img := Image.load_from_file(abs_p)
				if img:
					tex = ImageTexture.create_from_image(img)
		if tex:
			lista.append(tex)
		else:
			if i > 1:
				break
	return lista

func _cargar_sprite_frames_efecto(nombre_efecto: String, fps: float, loop: bool) -> SpriteFrames:
	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.set_animation_speed("default", fps)
		sf.set_animation_loop("default", loop)
	var base_dir := "res://assets/test_finisher/finisher_assets/%s" % nombre_efecto
	var count := 0
	for i in range(1, 30):
		var ruta := "%s/%s_frame_%02d.png" % [base_dir, nombre_efecto, i]
		var tex: Texture2D = null
		if ResourceLoader.exists(ruta):
			tex = load(ruta) as Texture2D
		else:
			var abs_p := ProjectSettings.globalize_path(ruta)
			if FileAccess.file_exists(abs_p):
				var img := Image.load_from_file(abs_p)
				if img:
					tex = ImageTexture.create_from_image(img)
		if tex:
			sf.add_frame("default", tex)
			count += 1
		else:
			if i > 1:
				break
	return sf if count > 0 else null

func _reproducir_vfx_2d(nombre_efecto: String):
	var spr: AnimatedSprite2D = _vfx_sprites_2d.get(nombre_efecto)
	if is_instance_valid(spr):
		spr.visible = true
		spr.frame = 0
		spr.play("default")

func _ocultar_vfx_2d(nombre_efecto: String):
	var spr: AnimatedSprite2D = _vfx_sprites_2d.get(nombre_efecto)
	if is_instance_valid(spr):
		spr.stop()
		spr.visible = false

func _ocultar_todos_vfx_2d():
	for spr in _vfx_sprites_2d.values():
		if is_instance_valid(spr):
			spr.stop()
			spr.visible = false

func _destruir_planeta_con_retardo(p: Dictionary, retardo: float, mi_seq: int):
	await get_tree().create_timer(retardo).timeout
	if mi_seq != _seq_id: return
	p["esfera"].visible = false
	var frags: Node3D = p["frags"]
	frags.visible = true
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for f in frags.get_children():
		f.position = Vector3.ZERO
		f.scale = Vector3.ONE
		var dest := Vector3(rng.randf_range(-1.6, 1.6), rng.randf_range(-1.2, 1.6), rng.randf_range(0.5, 2.8))
		var tw := create_tween().set_parallel(true)
		tw.tween_property(f, "position", dest, 0.85).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(f, "rotation", Vector3(rng.randf_range(0, TAU), rng.randf_range(0, TAU), 0), 0.85)
		tw.tween_property(f, "scale", Vector3.ONE * 0.05, 0.85).set_delay(0.25)
