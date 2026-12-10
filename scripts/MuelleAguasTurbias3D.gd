extends Node3D

# Escenario temático: Muelle de Aguas Turbias (Bilgewater / Ruined King).
# Integra el modelo detallado de Blender (muelle_aguas_turbias.glb), shader estilizado de agua
# con líneas de espuma y profundidad, niebla atmosférica lejana por profundidad, bruma baja en el puerto,
# vela de cera con carteles de Gangplank y mecánicas de acecho/ejecución de Pyke.

const SHADER_AGUA = preload("res://shaders/agua_aguasturbias.gdshader")
const SHADER_BRUMA = preload("res://shaders/niebla_puerto.gdshader")
const PYKE_VFX_SCRIPT = preload("res://scripts/PykeEjecucionVFX.gd")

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
	if (not critica and era_crit) or (critica and not era_crit):
		var ruta_sfx := "res://assets/sfx/Pyke_Original_W_SFX_1.ogg" if critica else "res://assets/sfx/Pyke_Original_W_SFX_0.ogg"
		if ResourceLoader.exists(ruta_sfx):
			var s := load(ruta_sfx) as AudioStream
			if s:
				var asp := AudioStreamPlayer.new()
				asp.stream = s
				asp.volume_db = -8.5 if critica else -8.0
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

func animar_aviso_pyke_agua(
	avatares: Dictionary,
	posiciones_asientos: Dictionary,
	mi_id_asiento: int,
	on_enfocar_punto: Callable = Callable()
):
	if not _pyke or _pyke_en_ejecucion:
		return
	_pyke_en_ejecucion = true
	await PYKE_VFX_SCRIPT.ejecutar_aviso_agua(
		self, _pyke, avatares, posiciones_asientos, mi_id_asiento, on_enfocar_punto
	)
	_pyke_en_ejecucion = false

func animar_ejecucion_pyke(
	pos_objetivo: Vector3,
	av_objetivo: Node3D = null,
	tiempo_tension: float = -1.0,
	on_enfocar_punto: Callable = Callable(),
	es_victima_local: bool = false,
	camara_local: Camera3D = null,
	on_activar_espectador: Callable = Callable()
):
	if not _pyke or _pyke_en_ejecucion:
		return
	_pyke_en_ejecucion = true
	var t_silencio := tiempo_tension if tiempo_tension >= 3.0 else _rng.randf_range(3.0, 5.0)
	await PYKE_VFX_SCRIPT.ejecutar_secuencia(
		self,
		_pyke,
		pos_objetivo,
		av_objetivo,
		t_silencio,
		on_enfocar_punto,
		es_victima_local,
		camara_local,
		on_activar_espectador
	)
	_pyke_en_ejecucion = false
