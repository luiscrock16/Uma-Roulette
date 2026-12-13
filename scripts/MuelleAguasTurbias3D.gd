extends Node3D

# Escenario temático: Muelle de Aguas Turbias (Bilgewater / Ruined King).
# Integra el modelo detallado de Blender (muelle_aguas_turbias.glb), shader estilizado de agua
# con líneas de espuma y profundidad, niebla atmosférica lejana por profundidad, bruma baja en el puerto,
# vela de cera con carteles de Gangplank y mecánicas de acecho/ejecución de Pyke.

const SHADER_AGUA = preload("res://shaders/agua_aguasturbias.gdshader")
const SHADER_BRUMA = preload("res://shaders/niebla_puerto.gdshader")
const PYKE_VFX_SCRIPT = preload("res://scripts/PykeEjecucionVFX.gd")
const ESCENA_PYKE_GLB = preload("res://assets/extras/pyke.glb")
const ESCENA_VFX_GLB = preload("res://assets/models/pyke_ejecucion_vfx.glb")
const SHADER_MARCA_X = preload("res://shaders/pyke_marca_x.gdshader")
const SHADER_TAJO = preload("res://shaders/pyke_tajo_ejecucion.gdshader")

const BGM_TRAMOS := [
	"res://assets/bgm/bgm_aguasturbias_1.ogg",
	"res://assets/bgm/bgm_aguasturbias_2.ogg",
	"res://assets/bgm/bgm_aguasturbias_3.ogg",
]
const BGM_VOL_DB: float = -4.0

var _bgm_players: Array[AudioStreamPlayer] = []
var _bgm_idx_activo: int = 0
var _tramo_bgm_actual: int = -1
var _tw_bgm: Tween = null

var _faroles: Array[Dictionary] = []
var _luz_tenue_mesa: OmniLight3D = null
var _luz_vela: OmniLight3D = null
var _llama_vela: Node3D = null
var _mat_agua: ShaderMaterial = null
var _mats_bruma: Array[ShaderMaterial] = []

var _pyke: Node3D = null
var _pyke_brazo_der: Node3D = null
var _pyke_3d: Node3D = null
var _pyke_anim: AnimationPlayer = null
var _pyke_meshes: Array[MeshInstance3D] = []
var _mat_oculto: StandardMaterial3D = null
var _pyke_nadando: bool = false
var _pyke_ang_agua: float = 0.0
var _pyke_en_ejecucion: bool = false

var _movimientos_agua: Array[Dictionary] = []
var _botes: Array[Node3D] = []
var _marcas_jugadores: Dictionary = {} # pid -> Node3D

var _fase_actual: int = 0
var _tiempo_anim: float = 0.0
var _rng := RandomNumberGenerator.new()

func _ready():
	_rng.randomize()
	_enlazar_nodos_escena()
	_aplicar_shader_agua()
	_construir_capas_bruma_puerto()
	_inicializar_bgm()
	_actualizar_musica_fase(0)
	call_deferred("_optimizar_mallas_estaticas")

const OPTIMIZADOR_ESCENA = preload("res://scripts/OptimizadorEscena.gd")

func _optimizar_mallas_estaticas():
	await OPTIMIZADOR_ESCENA.fusionar(self, PackedStringArray(["Faroles", "MovimientosAgua", "PykeAsechando", "MarAgitado", "LlamaVela"]), get_tree(), 25.0)

func _enlazar_nodos_escena():
	_faroles.clear()
	var nodo_faroles := get_node_or_null("Faroles")
	if nodo_faroles:
		for i in range(4):
			var f_nodo := nodo_faroles.get_node_or_null("Farol%d" % i)
			if f_nodo:
				var luz := f_nodo.get_node_or_null("Luz") as OmniLight3D
				if Network.modo_graficos_ligero and luz:
					luz.queue_free()
					luz = null
				var cristal := f_nodo.get_node_or_null("Cristal") as MeshInstance3D
				var mat_f: StandardMaterial3D = cristal.material_override as StandardMaterial3D if cristal else null
				if mat_f and (Network.modo_graficos_ligero or luz):
					_faroles.append({
						"luz": luz,
						"mat": mat_f,
						"pos": f_nodo.position,
						"encendido": true
					})

	_luz_tenue_mesa = get_node_or_null("LuzTenueMesa") as OmniLight3D
	if Network.modo_graficos_ligero and _luz_tenue_mesa:
		_luz_tenue_mesa.queue_free()
		_luz_tenue_mesa = null
	_luz_vela = get_node_or_null("LuzVela") as OmniLight3D
	if _luz_vela:
		_luz_vela.omni_range = 7.5 if Network.modo_graficos_ligero else 3.2
		_luz_vela.light_energy = 1.65 if Network.modo_graficos_ligero else 0.72
	_llama_vela = find_child("LlamaVela", true, false) as Node3D

	_pyke = get_node_or_null("PykeAsechando") as Node3D
	if _pyke:
		_pyke.visible = false
		_pyke_brazo_der = _pyke.get_node_or_null("BrazoDer") as Node3D

	if ESCENA_PYKE_GLB:
		_pyke_3d = ESCENA_PYKE_GLB.instantiate()
		_pyke_3d.name = "Pyke3DJuego"
		_pyke_3d.scale = Vector3.ONE * 1.25
		_pyke_3d.visible = false
		add_child(_pyke_3d)
		_pyke_anim = _pyke_3d.find_child("AnimationPlayer", true, false) as AnimationPlayer
		_mat_oculto = StandardMaterial3D.new()
		_mat_oculto.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat_oculto.albedo_color = Color(0.0, 0.0, 0.0, 0.0)
		_mat_oculto.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_pyke_meshes.clear()
		_recolectar_meshes_pyke(_pyke_3d)
		_configurar_superficies_pyke(false, false)

	_movimientos_agua.clear()
	var nodo_mov := get_node_or_null("MovimientosAgua")
	if nodo_mov:
		for c in nodo_mov.get_children():
			_movimientos_agua.append({
				"nodo": c,
				"base": c.position,
				"fase": _rng.randf_range(0.0, TAU),
				"vel": _rng.randf_range(0.42, 0.78),
				"radio": _rng.randf_range(0.9, 1.9)
			})

	_botes.clear()
	for nombre_b in ["GaleonAguasTurbias", "Bote_0", "Bote_1"]:
		var nb := find_child(nombre_b, true, false) as Node3D
		if nb:
			_botes.append(nb)

func _aplicar_shader_agua():
	var mar_mi := find_child("MarAgitado", true, false) as MeshInstance3D
	if not mar_mi:
		return
	_mat_agua = ShaderMaterial.new()
	_mat_agua.shader = SHADER_AGUA
	_mat_agua.set_shader_parameter("light_scale", 1.0)
	mar_mi.material_override = _mat_agua

func _construir_capas_bruma_puerto():
	_mats_bruma.clear()
	var cont := Node3D.new()
	cont.name = "BrumaPuerto"
	add_child(cont)

	var capas = [
		{"pos": Vector3(-1.5, 0.35, -6.8), "size": Vector2(14.0, 2.2), "vel": 0.035, "alpha": 0.20},
		{"pos": Vector3(2.2, 0.55, -9.2), "size": Vector2(18.0, 2.8), "vel": -0.028, "alpha": 0.24},
		{"pos": Vector3(-2.0, 1.15, -13.0), "size": Vector2(24.0, 4.2), "vel": 0.022, "alpha": 0.28},
	]
	for i in range(capas.size()):
		var c: Dictionary = capas[i]
		var mi := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = c["size"]
		mi.mesh = qm
		mi.position = c["pos"]
		var sm := ShaderMaterial.new()
		sm.shader = SHADER_BRUMA
		sm.set_shader_parameter("speed", float(c["vel"]))
		sm.set_shader_parameter("mist_color", Color(0.16, 0.36, 0.33, float(c["alpha"])))
		mi.material_override = sm
		cont.add_child(mi)
		_mats_bruma.append(sm)

func _process(delta: float):
	_tiempo_anim += delta

	if _pyke_nadando and is_instance_valid(_pyke_3d):
		_pyke_ang_agua += delta * 0.72
		var pos_nueva := Vector3(cos(_pyke_ang_agua) * 8.4, -0.45, sin(_pyke_ang_agua) * 7.6)
		var dir_n := pos_nueva - _pyke_3d.position
		_pyke_3d.position = pos_nueva
		if dir_n.length() > 0.002:
			_pyke_3d.rotation.y = atan2(dir_n.x, dir_n.z)

	# Movimientos en el agua (aletas y estelas espectrales alrededor del muelle)
	for m in _movimientos_agua:
		var nodo: Node3D = m["nodo"]
		var base: Vector3 = m["base"]
		var t := _tiempo_anim * float(m["vel"]) + float(m["fase"])
		var r := float(m["radio"])
		var nx := base.x + cos(t) * r
		var nz := base.z + sin(t * 0.7) * (r * 0.55)
		var dir := Vector3(nx - nodo.position.x, 0, nz - nodo.position.z)
		nodo.position = Vector3(nx, base.y + sin(t * 2.4) * 0.04, nz)
		if dir.length() > 0.002:
			nodo.rotation.y = atan2(dir.x, dir.z)

	# Balanceo suave de las embarcaciones flotantes sobre el oleaje
	for i in range(_botes.size()):
		var b := _botes[i]
		if is_instance_valid(b):
			var amp := 0.024 if b.name == "GaleonAguasTurbias" else 0.045
			b.rotation.z = sin(_tiempo_anim * 1.05 + float(i) * 1.7) * amp
			b.rotation.x = cos(_tiempo_anim * 0.82 + float(i) * 1.1) * (amp * 0.6)

	# Parpadeo cálido natural de la vela de cera sobre la mesa
	if _luz_vela:
		var flick := 0.88 + 0.14 * sin(_tiempo_anim * 7.2) + 0.08 * sin(_tiempo_anim * 13.5)
		var base_e := 1.55 if _fase_actual >= 4 else 0.82
		_luz_vela.light_energy = base_e * flick
	if _llama_vela and is_instance_valid(_llama_vela):
		var sy := 1.0 + 0.15 * sin(_tiempo_anim * 9.0)
		_llama_vela.scale = Vector3(1.0, sy, 1.0)

	# Pulso de marcas de Pyke sobre jugadores heridos
	for pid in _marcas_jugadores.keys():
		var marca: Node3D = _marcas_jugadores[pid]
		if is_instance_valid(marca) and marca.visible:
			marca.rotation.y = _tiempo_anim * 1.6
			var s := 1.0 + 0.10 * sin(_tiempo_anim * 4.5)
			marca.scale = Vector3.ONE * s

func actualizar_marca_jugador(pid: int, pos_asiento: Vector3, mostrar: bool, critica: bool = false):
	if not mostrar:
		if _marcas_jugadores.has(pid):
			var vieja: Node3D = _marcas_jugadores[pid]
			if is_instance_valid(vieja):
				vieja.visible = false
		return

	var marca: Node3D = _marcas_jugadores.get(pid)
	if not is_instance_valid(marca):
		marca = Node3D.new()
		marca.name = "MarcaPyke_%d" % pid
		var mat_m := StandardMaterial3D.new()
		mat_m.albedo_color = Color(0.16, 0.96, 0.68)
		mat_m.emission_enabled = true
		mat_m.emission = Color(0.16, 0.96, 0.68) * 1.8
		mat_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		for rot_z in [45.0, -45.0]:
			var barra := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.32, 0.055, 0.03)
			barra.mesh = bm
			barra.rotation_degrees.z = rot_z
			barra.material_override = mat_m
			marca.add_child(barra)
		add_child(marca)
		_marcas_jugadores[pid] = marca

	var estaba_vis := is_instance_valid(marca) and marca.visible
	var era_crit := estaba_vis and marca.has_meta("critica") and bool(marca.get_meta("critica"))
	marca.position = Vector3(pos_asiento.x, 2.08, pos_asiento.z)
	marca.visible = true
	marca.set_meta("critica", critica)
	if not critica and era_crit:
		var ruta_sfx := "res://assets/sfx/Pyke_Original_W_SFX_0.ogg"
		if ResourceLoader.exists(ruta_sfx):
			var s := load(ruta_sfx) as AudioStream
			if s:
				var asp := AudioStreamPlayer.new()
				asp.stream = s
				asp.volume_db = -8.0
				if AudioServer.get_bus_index("SFX") >= 0: asp.bus = "SFX"
				add_child(asp)
				asp.finished.connect(asp.queue_free)
				asp.play()
	var mat_b := (marca.get_child(0) as MeshInstance3D).material_override as StandardMaterial3D
	if mat_b:
		var col := Color(1.0, 0.25, 0.30) if critica else Color(0.16, 0.96, 0.68)
		mat_b.albedo_color = col
		mat_b.emission = col * (2.4 if critica else 1.6)

func establecer_fase_iluminacion(fase: int, world_env: WorldEnvironment = null, dir_light: DirectionalLight3D = null, luz_mesa: OmniLight3D = null, con_explosion: bool = false):
	_fase_actual = clampi(fase, 0, 5)
	var orden_apagado := [3, 1, 2, 0]
	var encendidos := [true, true, true, true]
	for i in range(mini(_fase_actual, orden_apagado.size())):
		encendidos[orden_apagado[i]] = false

	for idx in range(_faroles.size()):
		var f: Dictionary = _faroles[idx]
		var debe_estar: bool = encendidos[idx]
		var luz: OmniLight3D = f["luz"]
		var mat_f: StandardMaterial3D = f["mat"]
		if f["encendido"] and not debe_estar and con_explosion:
			_lanzar_chispazo_farol(f["pos"], luz, mat_f)
		else:
			if is_instance_valid(luz):
				luz.light_energy = 0.72 if debe_estar else 0.0
			mat_f.emission_energy_multiplier = 2.0 if debe_estar else 0.0
		f["encendido"] = debe_estar

	var env_energias := [0.62, 0.45, 0.30, 0.18, 0.12, 0.07]
	var dir_energias := [0.78, 0.54, 0.32, 0.15, 0.07, 0.03]
	var mesa_energias := [1.25, 0.92, 0.58, 0.24, 0.0, 0.0]
	var tenue_energias := [0.0, 0.0, 0.0, 0.14, 0.24, 0.18]
	var agua_escalas := [1.0, 0.86, 0.72, 0.58, 0.46, 0.36]
	var colores_niebla := [
		Color(0.065, 0.165, 0.160),
		Color(0.052, 0.135, 0.132),
		Color(0.040, 0.105, 0.105),
		Color(0.030, 0.080, 0.082),
		Color(0.022, 0.058, 0.062),
		Color(0.015, 0.040, 0.045)
	]
	var col_niebla: Color = colores_niebla[_fase_actual]

	if _mat_agua:
		_mat_agua.set_shader_parameter("light_scale", agua_escalas[_fase_actual])

	for i in range(_mats_bruma.size()):
		var a_base := 0.22 - float(_fase_actual) * 0.022
		_mats_bruma[i].set_shader_parameter("mist_color", Color(col_niebla.r * 2.4, col_niebla.g * 2.4, col_niebla.b * 2.3, maxf(0.08, a_base)))

	if world_env and world_env.environment:
		var env := world_env.environment
		env.ambient_light_color = Color(0.28, 0.54, 0.50)
		# Niebla por profundidad para los sitios alejados de la mesa (empieza tras los jugadores y cubre los edificios/barcos lejanos)
		env.fog_enabled = true
		env.fog_mode = Environment.FOG_MODE_DEPTH
		env.fog_depth_begin = 5.4
		env.fog_depth_end = 23.5
		env.fog_depth_curve = 0.82
		env.fog_sky_affect = 1.0
		env.fog_light_color = col_niebla
		env.fog_light_energy = 1.0
		if env.sky and env.sky.sky_material is ProceduralSkyMaterial:
			var sm := env.sky.sky_material as ProceduralSkyMaterial
			sm.sky_top_color = col_niebla * 0.72
			sm.sky_horizon_color = col_niebla
			sm.ground_horizon_color = col_niebla
			sm.ground_bottom_color = col_niebla * 0.45
		var tw_e := create_tween()
		tw_e.tween_property(env, "ambient_light_energy", env_energias[_fase_actual], 0.7)

	if dir_light:
		dir_light.light_color = Color(0.88, 0.84, 0.72)
		var tw_d := create_tween()
		tw_d.tween_property(dir_light, "light_energy", dir_energias[_fase_actual], 0.7)
	if luz_mesa:
		if Network.modo_graficos_ligero:
			luz_mesa.light_energy = 0.0
			luz_mesa.visible = false
		else:
			luz_mesa.visible = true
			luz_mesa.light_color = Color(1.0, 0.80, 0.52)
			var tw_m := create_tween()
			tw_m.tween_property(luz_mesa, "light_energy", mesa_energias[_fase_actual], 0.7)
	if _luz_tenue_mesa:
		var tw_t := create_tween()
		tw_t.tween_property(_luz_tenue_mesa, "light_energy", tenue_energias[_fase_actual], 0.7)
	if _luz_vela and Network.modo_graficos_ligero:
		var vela_energias := [1.85, 1.70, 1.55, 1.40, 1.25, 1.15]
		var tw_v := create_tween()
		tw_v.tween_property(_luz_vela, "light_energy", vela_energias[_fase_actual], 0.7)

	_actualizar_musica_fase(_fase_actual)

func _inicializar_bgm():
	for i in range(2):
		var asp := AudioStreamPlayer.new()
		asp.name = "BgmPlayer_%d" % i
		asp.volume_db = -45.0
		if AudioServer.get_bus_index("BGM") >= 0: asp.bus = "BGM"
		add_child(asp)
		_bgm_players.append(asp)

func _exit_tree():
	if _tw_bgm and _tw_bgm.is_valid():
		_tw_bgm.kill()
	for p in _bgm_players:
		if is_instance_valid(p):
			p.stop()
			p.stream = null

func asegurar_bgm_desbloqueado():
	if _bgm_players.size() >= 2 and _tramo_bgm_actual >= 0:
		var p: AudioStreamPlayer = _bgm_players[_bgm_idx_activo]
		if p and p.stream and not p.playing:
			p.volume_db = BGM_VOL_DB
			p.play()

func _actualizar_musica_fase(fase: int):
	if _bgm_players.size() < 2:
		return
	var tramo := 0 if fase <= 1 else (1 if fase <= 3 else 2)
	if tramo == _tramo_bgm_actual:
		return
	_tramo_bgm_actual = tramo
	var ruta: String = BGM_TRAMOS[tramo]
	if not ResourceLoader.exists(ruta):
		return
	var stream := load(ruta) as AudioStream
	if not stream:
		return
	if "loop" in stream:
		stream.loop = true

	var prev_p: AudioStreamPlayer = _bgm_players[_bgm_idx_activo]
	_bgm_idx_activo = 1 - _bgm_idx_activo
	var next_p: AudioStreamPlayer = _bgm_players[_bgm_idx_activo]

	next_p.stream = stream
	next_p.volume_db = -42.0
	next_p.play()

	if _tw_bgm and _tw_bgm.is_valid():
		_tw_bgm.kill()
	_tw_bgm = create_tween().set_parallel(true)
	_tw_bgm.tween_property(next_p, "volume_db", BGM_VOL_DB, 1.6).set_trans(Tween.TRANS_SINE)
	if prev_p.playing:
		_tw_bgm.tween_property(prev_p, "volume_db", -45.0, 1.6).set_trans(Tween.TRANS_SINE)
		_tw_bgm.chain().tween_callback(prev_p.stop)

func _lanzar_chispazo_farol(pos: Vector3, luz: OmniLight3D, mat_f: StandardMaterial3D):
	if ResourceLoader.exists("res://assets/sfx/bombillo_chispazo.ogg"):
		var s := load("res://assets/sfx/bombillo_chispazo.ogg") as AudioStream
		if s:
			var asp := AudioStreamPlayer.new()
			asp.stream = s
			asp.pitch_scale = randf_range(0.84, 1.04)
			asp.volume_db = -6.0
			add_child(asp)
			asp.finished.connect(asp.queue_free)
			asp.play()
	if is_instance_valid(luz):
		luz.light_energy = 1.8
	mat_f.emission_energy_multiplier = 3.2
	_spawn_particulas_espectrales(pos, Color(1.0, 0.72, 0.30), 14)
	var tw := create_tween()
	if is_instance_valid(luz):
		tw.tween_property(luz, "light_energy", 0.0, 0.25)
		tw.parallel().tween_property(mat_f, "emission_energy_multiplier", 0.0, 0.25)
	else:
		tw.tween_property(mat_f, "emission_energy_multiplier", 0.0, 0.25)

func _spawn_particulas_espectrales(pos: Vector3, col: Color, cant: int = 20):
	var p := CPUParticles3D.new()
	p.position = pos
	p.amount = cant
	p.lifetime = 0.55
	p.one_shot = true
	p.explosiveness = 0.92
	p.spread = 180.0
	p.initial_velocity_min = 1.8
	p.initial_velocity_max = 4.2
	var sm := SphereMesh.new()
	sm.radius = 0.030
	sm.height = 0.060
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col * 1.5
	sm.material = m
	p.mesh = sm
	add_child(p)
	p.emitting = true
	get_tree().create_timer(0.8).timeout.connect(p.queue_free)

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

func _establecer_apariencia_pyke(espectral: bool):
	for mi in _pyke_meshes:
		if not is_instance_valid(mi): continue
		mi.transparency = 0.42 if espectral else 0.0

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

func _reproducir_sfx_muelle(ruta: String, vol_db: float = -3.0) -> AudioStreamPlayer:
	if not ResourceLoader.exists(ruta):
		return null
	var st := load(ruta) as AudioStream
	if not st:
		return null
	var asp := AudioStreamPlayer.new()
	asp.stream = st
	asp.volume_db = vol_db
	if AudioServer.get_bus_index("SFX") >= 0: asp.bus = "SFX"
	add_child(asp)
	asp.finished.connect(asp.queue_free)
	asp.play()
	return asp

func _obtener_punto_mar_lateral(pos_ref: Vector3) -> Vector3:
	var signo_x := 1.0 if pos_ref.x >= 0.0 else -1.0
	if absf(pos_ref.x) < 0.5:
		signo_x = 1.0 if (int(round(pos_ref.z)) % 2 == 0) else -1.0
	return Vector3(signo_x * 8.4, -0.30, clampf(pos_ref.z, -2.5, 2.5))

func _girar_jugadores_hacia(avatares: Dictionary, posiciones_asientos: Dictionary, mi_id_asiento: int, punto: Vector3, dur: float = 0.40, excluir_pid: int = -1, on_enfocar_punto: Callable = Callable()):
	if on_enfocar_punto.is_valid():
		on_enfocar_punto.call(punto + Vector3(0.0, 0.70, 0.0), dur)
	var tw := create_tween().set_parallel(true)
	for pid in avatares.keys():
		if int(pid) == mi_id_asiento or int(pid) == excluir_pid:
			continue
		var av = avatares.get(pid)
		if av and is_instance_valid(av) and av.visible and av.has_node("ModeloRaiz"):
			var mr: Node3D = av.get_node("ModeloRaiz")
			var pos_a: Vector3 = posiciones_asientos.get(pid, {}).get("pos", Vector3.ZERO)
			var d := Vector3(punto.x - pos_a.x, 0.0, punto.z - pos_a.z)
			if d.length() > 0.05:
				tw.tween_property(mr, "rotation:y", atan2(d.x, d.z), dur).set_trans(Tween.TRANS_SINE)

func _restaurar_rot_jugadores(avatares: Dictionary, posiciones_asientos: Dictionary, mi_id_asiento: int, dur: float = 0.40):
	var tw := create_tween().set_parallel(true)
	for pid in avatares.keys():
		if int(pid) == mi_id_asiento:
			continue
		var av = avatares.get(pid)
		if av and is_instance_valid(av) and av.visible and av.has_node("ModeloRaiz"):
			var mr: Node3D = av.get_node("ModeloRaiz")
			var rot_orig := float(posiciones_asientos.get(pid, {}).get("rot_y", 0.0))
			tw.tween_property(mr, "rotation:y", rot_orig, dur).set_trans(Tween.TRANS_SINE)

func animar_aviso_pyke_agua(
	avatares: Dictionary,
	posiciones_asientos: Dictionary,
	mi_id_asiento: int,
	on_enfocar_punto: Callable = Callable()
):
	if not _pyke_3d or _pyke_en_ejecucion:
		return
	_pyke_en_ejecucion = true
	_reproducir_sfx_muelle("res://assets/sfx/Pyke_Original_W_SFX_0.ogg", -4.0)
	_pyke_ang_agua = -PI * 0.45
	var pos_ini := Vector3(cos(_pyke_ang_agua) * 8.4, -0.45, sin(_pyke_ang_agua) * 7.6)
	_pyke_3d.position = pos_ini
	_establecer_apariencia_pyke(true)
	_configurar_superficies_pyke(false, false)
	_pyke_3d.visible = true
	_reproducir_anim_pyke("Spell2_Move", true, 1.0)
	_pyke_nadando = true

	for pid in avatares.keys():
		var av = avatares.get(pid)
		if av and is_instance_valid(av) and av.has_method("establecer_expresion"):
			av.establecer_expresion("sorpresa")
	_girar_jugadores_hacia(avatares, posiciones_asientos, mi_id_asiento, pos_ini, 0.45, -1, on_enfocar_punto)

	await get_tree().create_timer(3.6).timeout
	_pyke_nadando = false
	if is_instance_valid(_pyke_3d):
		_pyke_3d.visible = false
	_restaurar_rot_jugadores(avatares, posiciones_asientos, mi_id_asiento, 0.42)
	for pid in avatares.keys():
		var av = avatares.get(pid)
		if av and is_instance_valid(av) and av.has_method("establecer_expresion"):
			av.establecer_expresion("normal")
	_pyke_en_ejecucion = false

func animar_fijacion_pyke(
	pos_objetivo: Vector3,
	avatares: Dictionary,
	posiciones_asientos: Dictionary,
	mi_id_asiento: int,
	on_enfocar_punto: Callable = Callable()
):
	if not _pyke_3d or _pyke_en_ejecucion:
		return
	_pyke_en_ejecucion = true
	var pos_pyke_agua := _obtener_punto_mar_lateral(pos_objetivo)
	_pyke_3d.visible = true
	_establecer_apariencia_pyke(false)
	_configurar_superficies_pyke(true, false)
	_pyke_3d.position = pos_pyke_agua
	_pyke_3d.look_at(pos_objetivo, Vector3.UP)
	_pyke_3d.rotate_y(PI)

	_girar_jugadores_hacia(avatares, posiciones_asientos, mi_id_asiento, pos_pyke_agua, 0.42, -1, on_enfocar_punto)
	var asp_mark := _reproducir_sfx_muelle("res://assets/sfx/pyke_mark_%d.ogg" % randi_range(1, 5), -1.0)
	await _esperar_anim_pyke("Taunt_Base", 1.15)
	_reproducir_anim_pyke("Taunt_loop", true, 1.0)
	if asp_mark and is_instance_valid(asp_mark) and asp_mark.playing:
		await asp_mark.finished
	if is_instance_valid(_pyke_3d):
		_pyke_3d.visible = false
	_restaurar_rot_jugadores(avatares, posiciones_asientos, mi_id_asiento, 0.42)
	_pyke_en_ejecucion = false

func animar_ejecucion_pyke(
	pos_objetivo: Vector3,
	av_objetivo: Node3D = null,
	_tiempo_tension: float = -1.0,
	on_enfocar_punto: Callable = Callable(),
	es_victima_local: bool = false,
	camara_local: Camera3D = null,
	on_activar_espectador: Callable = Callable(),
	avatares: Dictionary = {},
	posiciones_asientos: Dictionary = {},
	mi_id_asiento: int = -1,
	pid_objetivo: int = -1
):
	if not _pyke_3d or _pyke_en_ejecucion:
		return
	_pyke_en_ejecucion = true

	var cont_vfx := Node3D.new()
	cont_vfx.name = "PykeEjecJuegoVFX"
	add_child(cont_vfx)

	var pos_pyke_agua := _obtener_punto_mar_lateral(pos_objetivo)
	_pyke_3d.visible = true
	_establecer_apariencia_pyke(false)
	_configurar_superficies_pyke(false, true)
	_pyke_3d.position = pos_pyke_agua
	_pyke_3d.look_at(pos_objetivo, Vector3.UP)
	_pyke_3d.rotate_y(PI)

	# 1. Todos voltean a ver a Pyke sumergirse (Recall_Enter + Nensi + W_SFX_0)
	_reproducir_sfx_muelle("res://assets/sfx/Pyke_Original_W_SFX_0.ogg", -3.0)
	_girar_jugadores_hacia(avatares, posiciones_asientos, mi_id_asiento, pos_pyke_agua, 0.40, -1, on_enfocar_punto)
	await _esperar_anim_pyke("Recall_Enter", 1.55)
	_pyke_3d.visible = false
	_configurar_superficies_pyke(false, false)

	# 2. Todos voltean hacia la víctima mientras suena W_SFX_1 y aparece la marca X abisal; la víctima mira a los lados
	var asp_w1 := _reproducir_sfx_muelle("res://assets/sfx/Pyke_Original_W_SFX_1.ogg", -2.5)
	_girar_jugadores_hacia(avatares, posiciones_asientos, mi_id_asiento, pos_objetivo, 0.42, pid_objetivo, on_enfocar_punto)
	if av_objetivo and is_instance_valid(av_objetivo) and av_objetivo.has_method("establecer_expresion"):
		av_objetivo.establecer_expresion("impacto")
	var nodo_mod_vic: Node3D = av_objetivo.get_node_or_null("ModeloRaiz") if (av_objetivo and is_instance_valid(av_objetivo)) else null
	if nodo_mod_vic:
		var ry0 := nodo_mod_vic.rotation.y
		var tw_look := create_tween()
		tw_look.tween_property(nodo_mod_vic, "rotation:y", ry0 + 0.68, 0.42).set_trans(Tween.TRANS_SINE)
		tw_look.tween_property(nodo_mod_vic, "rotation:y", ry0 - 0.68, 0.56).set_trans(Tween.TRANS_SINE)
		tw_look.tween_property(nodo_mod_vic, "rotation:y", ry0, 0.36).set_trans(Tween.TRANS_SINE)
	elif es_victima_local and camara_local:
		var cy0 := camara_local.rotation.y
		var tw_cam_look := create_tween()
		tw_cam_look.tween_property(camara_local, "rotation:y", cy0 + 0.50, 0.42).set_trans(Tween.TRANS_SINE)
		tw_cam_look.tween_property(camara_local, "rotation:y", cy0 - 0.50, 0.56).set_trans(Tween.TRANS_SINE)
		tw_cam_look.tween_property(camara_local, "rotation:y", cy0, 0.36).set_trans(Tween.TRANS_SINE)
	if asp_w1 and asp_w1.stream:
		await get_tree().create_timer(clampf(asp_w1.stream.get_length(), 1.5, 4.5) * 0.65).timeout
	else:
		await get_tree().create_timer(1.5).timeout

	var proto := ESCENA_VFX_GLB.instantiate()
	proto.visible = false
	cont_vfx.add_child(proto)
	var grupo_x := Node3D.new()
	grupo_x.position = Vector3(pos_objetivo.x * 0.80, 1.00, pos_objetivo.z * 0.80)
	cont_vfx.add_child(grupo_x)
	var mat_x1 := ShaderMaterial.new()
	mat_x1.shader = SHADER_MARCA_X
	mat_x1.set_shader_parameter("slash_draw", 0.0)
	var mat_x2 := ShaderMaterial.new()
	mat_x2.shader = SHADER_MARCA_X
	mat_x2.set_shader_parameter("slash_draw", 0.0)
	var bx1 := proto.find_child("BrazoMarcaX_1", true, false) as MeshInstance3D
	var bx2 := proto.find_child("BrazoMarcaX_2", true, false) as MeshInstance3D
	for pair in [[bx1, mat_x1], [bx2, mat_x2]]:
		var orig: MeshInstance3D = pair[0]
		if orig and orig.mesh:
			var mi := MeshInstance3D.new()
			mi.mesh = orig.mesh
			mi.transform = orig.transform
			mi.material_override = pair[1]
			grupo_x.add_child(mi)
	var tw_x := create_tween()
	tw_x.tween_method(func(v: float): mat_x1.set_shader_parameter("slash_draw", v), 0.0, 1.0, 0.14).set_trans(Tween.TRANS_CUBIC)
	tw_x.tween_method(func(v: float): mat_x2.set_shader_parameter("slash_draw", v), 0.0, 1.0, 0.14).set_trans(Tween.TRANS_CUBIC)
	await tw_x.finished
	await get_tree().create_timer(0.55).timeout

	# 3. Respawn cortado en 0.96s -> Spell4 -> Spell4_Hit_nomove + voz al final de la animación
	var dir_centro_vic := Vector3(-pos_objetivo.x, 0.0, -pos_objetivo.z).normalized()
	var pos_detras := pos_objetivo - dir_centro_vic * 1.05
	_pyke_3d.visible = true
	_pyke_3d.position = Vector3(pos_detras.x, 0.30, pos_detras.z)
	_pyke_3d.look_at(pos_objetivo, Vector3.UP)
	_pyke_3d.rotate_y(PI)
	_reproducir_anim_pyke("Respawn", false, 1.0)
	await get_tree().create_timer(0.96).timeout

	_reproducir_sfx_muelle("res://assets/sfx/pyke-sonido.mp3", 1.5)
	# La víctima voltea hacia arriba justo cuando Pyke cae sobre ella con Spell4
	if nodo_mod_vic and is_instance_valid(nodo_mod_vic):
		var tw_up := create_tween()
		tw_up.tween_property(nodo_mod_vic, "rotation:x", -0.58, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	elif es_victima_local and camara_local:
		var tw_cam_up := create_tween()
		tw_cam_up.tween_property(camara_local, "rotation:x", 0.72, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await _esperar_anim_pyke("Spell4", 1.15)

	_reproducir_anim_pyke("Spell4_Hit_nomove", false, 1.2)
	_reproducir_sfx_muelle("res://assets/sfx/pyke_vo_%d.ogg" % randi_range(1, 6), 0.0)
	_reproducir_sfx_muelle("res://assets/sfx/pyke_chapuzon_extendido.ogg", -1.0)

	var pos_abajo := Vector3(pos_objetivo.x, -3.4, pos_objetivo.z)
	var tw_drop := create_tween().set_parallel(true)
	tw_drop.tween_property(_pyke_3d, "position", pos_abajo + Vector3(0.0, -0.35, 0.0), 0.28).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	if av_objetivo and is_instance_valid(av_objetivo):
		if av_objetivo.has_method("establecer_animacion"):
			av_objetivo.establecer_animacion("sentado_dano")
		tw_drop.tween_property(av_objetivo, "position", pos_abajo, 0.28).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)

	if es_victima_local and camara_local:
		var dir_afuera := Vector3(pos_objetivo.x, 0.0, pos_objetivo.z).normalized()
		if dir_afuera.length() < 0.05:
			dir_afuera = Vector3(0.0, 0.0, 1.0)
		var y_cam_orig := camara_local.position.y

		var capa_agua := CanvasLayer.new()
		capa_agua.layer = 40
		add_child(capa_agua)

		var fondo_agua := ColorRect.new()
		fondo_agua.set_anchors_preset(Control.PRESET_FULL_RECT)
		fondo_agua.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fondo_agua.color = Color(0.02, 0.16, 0.21, 0.0)
		capa_agua.add_child(fondo_agua)

		var parpado_sup := ColorRect.new()
		parpado_sup.anchor_left = 0.0
		parpado_sup.anchor_right = 1.0
		parpado_sup.anchor_top = 0.0
		parpado_sup.anchor_bottom = 0.0
		parpado_sup.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parpado_sup.color = Color(0.0, 0.0, 0.0, 1.0)
		capa_agua.add_child(parpado_sup)

		var parpado_inf := ColorRect.new()
		parpado_inf.anchor_left = 0.0
		parpado_inf.anchor_right = 1.0
		parpado_inf.anchor_top = 1.0
		parpado_inf.anchor_bottom = 1.0
		parpado_inf.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parpado_inf.color = Color(0.0, 0.0, 0.0, 1.0)
		capa_agua.add_child(parpado_inf)

		var burbujas_agua := CPUParticles3D.new()
		burbujas_agua.amount = 75
		burbujas_agua.lifetime = 1.4
		burbujas_agua.preprocess = 0.25
		burbujas_agua.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		burbujas_agua.emission_sphere_radius = 1.35
		burbujas_agua.direction = Vector3(0, 1, 0)
		burbujas_agua.spread = 28.0
		burbujas_agua.gravity = Vector3(0, 2.6, 0)
		burbujas_agua.initial_velocity_min = 0.85
		burbujas_agua.initial_velocity_max = 2.35
		var sm_b := SphereMesh.new()
		sm_b.radius = 0.026
		sm_b.height = 0.052
		var mat_b := StandardMaterial3D.new()
		mat_b.albedo_color = Color(0.68, 0.96, 1.0, 0.58)
		mat_b.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat_b.emission_enabled = true
		mat_b.emission = Color(0.35, 0.85, 0.95) * 0.65
		sm_b.material = mat_b
		burbujas_agua.mesh = sm_b
		cont_vfx.add_child(burbujas_agua)
		burbujas_agua.global_position = camara_local.global_position + Vector3(0, -0.4, 0)
		burbujas_agua.emitting = true

		var pos_agua_ini := Vector3(pos_objetivo.x, 0.0, pos_objetivo.z) + dir_afuera * 0.45 + Vector3(0, -0.35, 0)
		var tw_cam_in := create_tween().set_parallel(true)
		tw_cam_in.tween_property(camara_local, "position", pos_agua_ini, 0.56).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw_cam_in.tween_property(fondo_agua, "color:a", 0.46, 0.48).set_trans(Tween.TRANS_CUBIC)
		tw_cam_in.tween_method(func(_t: float):
			if is_instance_valid(camara_local):
				camara_local.look_at(Vector3(0.0, 0.85, 0.0), Vector3.UP)
			if is_instance_valid(burbujas_agua):
				burbujas_agua.global_position = camara_local.global_position + Vector3(0, -0.35, 0)
		, 0.0, 1.0, 0.56)
		await tw_cam_in.finished

		_pyke_3d.visible = false
		var pos_hund_ini := camara_local.position
		var pos_hund_fin := Vector3(pos_objetivo.x, 0.0, pos_objetivo.z) + dir_afuera * 3.15 + Vector3(0, -4.15, 0)
		var tw_sink := create_tween()
		tw_sink.tween_method(func(t: float):
			if is_instance_valid(camara_local):
				camara_local.position = pos_hund_ini.lerp(pos_hund_fin, t)
				camara_local.look_at(Vector3(0.0, 0.85, 0.0), Vector3.UP)
			if is_instance_valid(burbujas_agua):
				burbujas_agua.global_position = camara_local.global_position + Vector3(0, -0.45, 0)
			if is_instance_valid(fondo_agua):
				fondo_agua.color.a = lerpf(0.46, 0.62, t)
		, 0.0, 1.0, 2.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		await tw_sink.finished

		# Cierre lento de ojos (parpadeo pesado + oscuridad total)
		var tw_eyes := create_tween().set_parallel(true)
		tw_eyes.tween_property(parpado_sup, "anchor_bottom", 0.30, 0.42).set_trans(Tween.TRANS_SINE)
		tw_eyes.tween_property(parpado_inf, "anchor_top", 0.70, 0.42).set_trans(Tween.TRANS_SINE)
		await tw_eyes.finished

		var tw_flutter := create_tween().set_parallel(true)
		tw_flutter.tween_property(parpado_sup, "anchor_bottom", 0.16, 0.22).set_trans(Tween.TRANS_SINE)
		tw_flutter.tween_property(parpado_inf, "anchor_top", 0.84, 0.22).set_trans(Tween.TRANS_SINE)
		await tw_flutter.finished

		var tw_close := create_tween().set_parallel(true)
		tw_close.tween_property(parpado_sup, "anchor_bottom", 0.52, 0.78).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tw_close.tween_property(parpado_inf, "anchor_top", 0.48, 0.78).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		await tw_close.finished

		if is_instance_valid(burbujas_agua):
			burbujas_agua.emitting = false

		if on_activar_espectador.is_valid():
			on_activar_espectador.call()
		else:
			camara_local.position.y = y_cam_orig
		fondo_agua.color.a = 0.0

		await get_tree().create_timer(0.28).timeout
		var tw_open := create_tween().set_parallel(true)
		tw_open.tween_property(parpado_sup, "anchor_bottom", 0.0, 0.55).set_trans(Tween.TRANS_SINE)
		tw_open.tween_property(parpado_inf, "anchor_top", 1.0, 0.55).set_trans(Tween.TRANS_SINE)
		await tw_open.finished
		capa_agua.queue_free()
	else:
		await get_tree().create_timer(0.75).timeout
		_pyke_3d.visible = false

	_restaurar_rot_jugadores(avatares, posiciones_asientos, mi_id_asiento, 0.42)
	if nodo_mod_vic and is_instance_valid(nodo_mod_vic):
		nodo_mod_vic.rotation.x = 0.0
	cont_vfx.queue_free()
	_pyke_en_ejecucion = false

func animar_victoria_pyke(
	pos_ganador: Vector3,
	avatares: Dictionary,
	posiciones_asientos: Dictionary,
	mi_id_asiento: int,
	on_enfocar_punto: Callable = Callable()
):
	if not _pyke_3d or _pyke_en_ejecucion:
		return
	_pyke_en_ejecucion = true
	var dir_op := Vector3(-pos_ganador.x, 0.0, -pos_ganador.z).normalized()
	var pos_borde_pyke := dir_op * 3.05
	pos_borde_pyke.y = 0.05

	_pyke_3d.visible = true
	_establecer_apariencia_pyke(false)
	_configurar_superficies_pyke(false, false)
	_pyke_3d.position = pos_borde_pyke
	_pyke_3d.look_at(Vector3(pos_ganador.x, pos_borde_pyke.y, pos_ganador.z), Vector3.UP)
	_pyke_3d.rotate_y(PI)
	_reproducir_anim_pyke("Idle1", true, 1.0)

	_girar_jugadores_hacia(avatares, posiciones_asientos, mi_id_asiento, pos_borde_pyke, 0.45, -1, on_enfocar_punto)
	var player_voz := _reproducir_sfx_muelle("res://assets/sfx/pyke_win_%d.ogg" % randi_range(1, 5), -0.5)
	await get_tree().create_timer(0.85).timeout

	var bolsa := _crear_bolsa_oro_muelle()
	add_child(bolsa)
	var pos_ini_b := Vector3(pos_borde_pyke.x * 0.65, 1.45, pos_borde_pyke.z * 0.65)
	var pos_fin_b := Vector3(pos_ganador.x * 0.42, 0.99, pos_ganador.z * 0.42)
	bolsa.position = pos_ini_b
	var tw_b := create_tween()
	tw_b.tween_method(func(t: float):
		if not is_instance_valid(bolsa): return
		var p := pos_ini_b.lerp(pos_fin_b, t)
		p.y += sin(t * PI) * 0.65
		bolsa.position = p
		bolsa.rotation.y = t * TAU * 0.75
	, 0.0, 1.0, 0.70).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await tw_b.finished

	if player_voz and is_instance_valid(player_voz) and player_voz.playing:
		await player_voz.finished
	else:
		await get_tree().create_timer(1.5).timeout

	_reproducir_sfx_muelle("res://assets/sfx/pyke_retreat.ogg", -0.5)
	var pos_agua_ret := dir_op * 3.85
	var tw_ret := create_tween().set_parallel(true)
	tw_ret.tween_property(_pyke_3d, "position:x", pos_agua_ret.x, 1.9).set_trans(Tween.TRANS_SINE)
	tw_ret.tween_property(_pyke_3d, "position:z", pos_agua_ret.z, 1.9).set_trans(Tween.TRANS_SINE)
	tw_ret.tween_property(_pyke_3d, "position:y", -1.65, 2.2).set_delay(0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await _esperar_anim_pyke("Death", 1.0)
	_pyke_3d.visible = false
	_pyke_en_ejecucion = false

func _crear_bolsa_oro_muelle() -> Node3D:
	var root := Node3D.new()
	var mat_saco := StandardMaterial3D.new()
	mat_saco.albedo_color = Color(0.48, 0.30, 0.16)
	var mat_oro := StandardMaterial3D.new()
	mat_oro.albedo_color = Color(1.0, 0.82, 0.18)
	mat_oro.metallic = 0.85
	mat_oro.emission_enabled = true
	mat_oro.emission = Color(0.55, 0.40, 0.05)
	var cuerpo := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.13
	sm.height = 0.22
	cuerpo.mesh = sm
	cuerpo.position = Vector3(0.0, 0.10, 0.0)
	cuerpo.material_override = mat_saco
	root.add_child(cuerpo)
	var cm := CylinderMesh.new()
	cm.top_radius = 0.026
	cm.bottom_radius = 0.026
	cm.height = 0.008
	for i in range(6):
		var m := MeshInstance3D.new()
		m.mesh = cm
		var a := float(i) * (TAU / 6.0)
		m.position = Vector3(cos(a) * 0.14, 0.006, sin(a) * 0.14)
		m.material_override = mat_oro
		root.add_child(m)
	return root
