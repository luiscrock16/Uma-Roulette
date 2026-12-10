extends Node3D

# Controlador de la habitación/cobertizo 3D del Equipo Spica (escenas/habitacion_spica.tscn).
# Gestiona animación del ventilador, pantalla de TV con SubViewport, fases de iluminación (0..5)
# y el cono de luz central sobre la mesa (fijo en Fase 4; oscilante, parpadeante y con chispas en Fase 5).

const ANCHO_SALA: float = 8.4
const FONDO_SALA: float = 7.6
const ALTO_SALA: float = 3.45

const BGM_TRAMOS := [
	"res://assets/bgm/bgm_spica_1.ogg",
	"res://assets/bgm/bgm_spica_2.ogg",
	"res://assets/bgm/bgm_spica_3.ogg",
]
const BGM_VOL_DB: float = -11.0

var _bgm_players: Array[AudioStreamPlayer] = []
var _bgm_idx_activo: int = 0
var _tramo_bgm_actual: int = -1
var _tw_bgm: Tween = null

var _bombillos: Array[Dictionary] = [] # {luz: OmniLight3D, mat: StandardMaterial3D, pos: Vector3, encendido: bool}
var _mat_tubo_central: StandardMaterial3D = null
var _luz_tenue_mesa: OmniLight3D = null
var _pivote_cono_central: Node3D = null
var _cono_luz_central: SpotLight3D = null
var _malla_cono_luz: MeshInstance3D = null
var _mat_cono_luz: StandardMaterial3D = null

var _ventilador_cabeza: Node3D = null
var _ventilador_aspas: Node3D = null
var _tv_viewport: SubViewport = null
var _tv_video_player: VideoStreamPlayer = null
var _tv_pantalla: MeshInstance3D = null

var _fase_actual: int = 0
var _tiempo_anim: float = 0.0
var _cono_activo: bool = false
var _cono_parpadea: bool = false
var _cono_oscila: bool = false
var _cono_energia_base: float = 0.0
var _cono_alpha_base: float = 0.045
var _tiempo_siguiente_parpadeo: float = 2.5
var _tiempo_siguiente_chispa: float = 3.8
var _parpadeo_en_curso: bool = false
var _fase_seq_id: int = 0
var _rng := RandomNumberGenerator.new()

func _ready():
	_rng.randomize()
	_enlazar_nodos_escena()
	_crear_oclusores_paredes()
	_inicializar_bgm()
	_actualizar_musica_fase(0)
	call_deferred("_optimizar_mallas_estaticas")

const OPTIMIZADOR_ESCENA = preload("res://scripts/OptimizadorEscena.gd")

func _optimizar_mallas_estaticas():
	await OPTIMIZADOR_ESCENA.fusionar(self, PackedStringArray(["Bombillos", "Televisor", "Ventilador", "TuboCentral", "MallaConoLuz"]), get_tree())

func _crear_oclusores_paredes():
	var paredes := [
		{"pos": Vector3(0, ALTO_SALA * 0.5, -FONDO_SALA * 0.5 - 0.1), "size": Vector3(ANCHO_SALA, ALTO_SALA, 0.2)},
		{"pos": Vector3(0, ALTO_SALA * 0.5, FONDO_SALA * 0.5 + 0.1), "size": Vector3(ANCHO_SALA, ALTO_SALA, 0.2)},
		{"pos": Vector3(-ANCHO_SALA * 0.5 - 0.1, ALTO_SALA * 0.5, 0), "size": Vector3(0.2, ALTO_SALA, FONDO_SALA)},
		{"pos": Vector3(ANCHO_SALA * 0.5 + 0.1, ALTO_SALA * 0.5, 0), "size": Vector3(0.2, ALTO_SALA, FONDO_SALA)},
	]
	for i in range(paredes.size()):
		var oc := OccluderInstance3D.new()
		oc.name = "OclusorPared_%d" % i
		var box := BoxOccluder3D.new()
		box.size = paredes[i]["size"]
		oc.occluder = box
		oc.position = paredes[i]["pos"]
		add_child(oc)

func _enlazar_nodos_escena():
	_bombillos.clear()
	var nodo_bombillos := get_node_or_null("Bombillos")
	if nodo_bombillos:
		for i in range(4):
			var b_nodo := nodo_bombillos.get_node_or_null("Bombillo%d" % i)
			if b_nodo:
				var luz := b_nodo.get_node_or_null("Luz") as OmniLight3D
				if Network.modo_graficos_ligero and luz:
					luz.queue_free()
					luz = null
				var foco := b_nodo.get_node_or_null("Foco") as MeshInstance3D
				var mat_b: StandardMaterial3D = foco.material_override as StandardMaterial3D if foco else null
				if mat_b and (Network.modo_graficos_ligero or luz):
					_bombillos.append({
						"luz": luz,
						"mat": mat_b,
						"pos": b_nodo.position,
						"encendido": true
					})

	var tubo := get_node_or_null("Estructura/TuboCentral") as MeshInstance3D
	if tubo:
		_mat_tubo_central = tubo.material_override as StandardMaterial3D

	_luz_tenue_mesa = get_node_or_null("LuzTenueMesa") as OmniLight3D
	if Network.modo_graficos_ligero and _luz_tenue_mesa:
		_luz_tenue_mesa.queue_free()
		_luz_tenue_mesa = null
	_cono_luz_central = get_node_or_null("ConoLuzCentral") as SpotLight3D
	_malla_cono_luz = get_node_or_null("MallaConoLuz") as MeshInstance3D

	# Crear pivote en el techo para que en Fase 5 el foco central oscile de izquierda a derecha
	if _cono_luz_central or _malla_cono_luz:
		_pivote_cono_central = Node3D.new()
		_pivote_cono_central.name = "PivoteConoCentral"
		_pivote_cono_central.position = Vector3(0, 3.16, 0)
		add_child(_pivote_cono_central)
		if _cono_luz_central:
			_cono_luz_central.reparent(_pivote_cono_central, true)
			_cono_luz_central.spot_range = 6.4
			_cono_luz_central.light_energy = 0.0
		if _malla_cono_luz:
			_malla_cono_luz.reparent(_pivote_cono_central, true)
			var cm := _malla_cono_luz.mesh as CylinderMesh
			if cm:
				cm.top_radius = 0.12
				cm.bottom_radius = 2.02
				cm.height = 3.55
			_malla_cono_luz.position = Vector3(0, -1.775, 0)
			_mat_cono_luz = _malla_cono_luz.material_override as StandardMaterial3D
			_malla_cono_luz.visible = false

	_ventilador_cabeza = get_node_or_null("Ventilador/VentiladorCabeza") as Node3D
	_ventilador_aspas = get_node_or_null("Ventilador/VentiladorCabeza/VentiladorAspas") as Node3D

	_tv_viewport = get_node_or_null("Televisor/TVSubViewport") as SubViewport
	_tv_video_player = get_node_or_null("Televisor/TVSubViewport/TVVideoPlayer") as VideoStreamPlayer
	_tv_pantalla = get_node_or_null("Televisor/TVPantallaVideo") as MeshInstance3D
	if _tv_viewport and _tv_pantalla:
		var mat_tv := _tv_pantalla.material_override as StandardMaterial3D
		if mat_tv:
			var tex_vp := _tv_viewport.get_texture()
			mat_tv.albedo_texture = tex_vp
			mat_tv.emission_texture = tex_vp
	if _tv_video_player and _tv_video_player.stream != null and not _tv_video_player.is_playing():
		_tv_video_player.play()

func _process(delta: float):
	_tiempo_anim += delta
	if _ventilador_aspas:
		_ventilador_aspas.rotate_z(delta * 15.0)
	if _ventilador_cabeza:
		_ventilador_cabeza.rotation.y = sin(_tiempo_anim * 0.85) * 0.62

	# Oscilación izquierda-derecha del foco central en Fase 5
	if _pivote_cono_central:
		if _cono_oscila:
			_pivote_cono_central.rotation.z = sin(_tiempo_anim * 1.15) * 0.28
		else:
			_pivote_cono_central.rotation.z = lerpf(_pivote_cono_central.rotation.z, 0.0, delta * 6.0)

	# Variación sutil de color por código para que la luz del foco central no sea un color fijo
	if _cono_activo:
		var mezcla := 0.5 + 0.5 * sin(_tiempo_anim * 0.9)
		var col_calido := Color(1.0, 0.89, 0.72)
		var col_frio := Color(0.84, 0.91, 1.0)
		var col_actual := col_calido.lerp(col_frio, mezcla * 0.45)
		if _cono_luz_central:
			_cono_luz_central.light_color = col_actual
		if _mat_cono_luz:
			var alpha_actual := _mat_cono_luz.albedo_color.a
			_mat_cono_luz.albedo_color = Color(col_actual.r, col_actual.g, col_actual.b, alpha_actual)

	# Parpadeo aleatorio (1 a 3 veces) y chispas periódicas solo en Fase 5
	if _cono_activo and _cono_parpadea:
		if not _parpadeo_en_curso:
			_tiempo_siguiente_parpadeo -= delta
			if _tiempo_siguiente_parpadeo <= 0.0:
				_tiempo_siguiente_parpadeo = _rng.randf_range(2.0, 4.6)
				_iniciar_parpadeo_cono()

		_tiempo_siguiente_chispa -= delta
		if _tiempo_siguiente_chispa <= 0.0:
			_tiempo_siguiente_chispa = _rng.randf_range(3.2, 7.0)
			_lanzar_chispas_foco_central()

func _iniciar_parpadeo_cono():
	if not _cono_luz_central:
		return
	_parpadeo_en_curso = true
	var tw := create_tween()
	var cant := _rng.randi_range(1, 3)
	for _i in range(cant):
		var baja := _rng.randf_range(0.0, 0.22)
		var t_off := _rng.randf_range(0.04, 0.10)
		var t_on := _rng.randf_range(0.06, 0.14)
		tw.tween_property(_cono_luz_central, "light_energy", _cono_energia_base * baja, t_off)
		if _mat_cono_luz:
			tw.parallel().tween_property(_mat_cono_luz, "albedo_color:a", _cono_alpha_base * baja, t_off)
		tw.tween_property(_cono_luz_central, "light_energy", _cono_energia_base, t_on)
		if _mat_cono_luz:
			tw.parallel().tween_property(_mat_cono_luz, "albedo_color:a", _cono_alpha_base, t_on)

	# De vez en cuando el foco se apaga por completo un instante antes de reactivarse
	if _rng.randf() < 0.35:
		tw.tween_callback(func():
			if _cono_luz_central: _cono_luz_central.light_energy = 0.0
			if _malla_cono_luz: _malla_cono_luz.visible = false
		)
		tw.tween_interval(_rng.randf_range(0.22, 0.48))
		tw.tween_callback(func():
			if _cono_activo:
				if _cono_luz_central: _cono_luz_central.light_energy = _cono_energia_base
				if _malla_cono_luz: _malla_cono_luz.visible = true
		)

	tw.finished.connect(func():
		_parpadeo_en_curso = false
		if not _cono_activo and _cono_luz_central:
			_cono_luz_central.light_energy = 0.0
			if _malla_cono_luz:
				_malla_cono_luz.visible = false
	)

func _lanzar_chispas_foco_central():
	if ResourceLoader.exists("res://assets/sfx/bombillo_chispazo.ogg"):
		var s := load("res://assets/sfx/bombillo_chispazo.ogg") as AudioStream
		if s:
			var asp := AudioStreamPlayer.new()
			asp.stream = s
			asp.pitch_scale = randf_range(0.92, 1.12)
			asp.volume_db = -5.0
			if AudioServer.get_bus_index("SFX") >= 0: asp.bus = "SFX"
			add_child(asp)
			asp.finished.connect(asp.queue_free)
			asp.play()
	var chispa := CPUParticles3D.new()
	chispa.position = Vector3(0, 3.12, 0)
	chispa.amount = 14
	chispa.lifetime = 0.50
	chispa.one_shot = true
	chispa.explosiveness = 0.92
	chispa.direction = Vector3(0, -1, 0)
	chispa.spread = 65.0
	chispa.initial_velocity_min = 1.4
	chispa.initial_velocity_max = 3.0
	var sm := SphereMesh.new()
	sm.radius = 0.020
	sm.height = 0.040
	var m_ch := StandardMaterial3D.new()
	m_ch.albedo_color = Color(1.0, 0.86, 0.40)
	m_ch.emission_enabled = true
	m_ch.emission = Color(1.0, 0.80, 0.30) * 1.4
	sm.material = m_ch
	chispa.mesh = sm
	add_child(chispa)
	chispa.emitting = true
	get_tree().create_timer(0.75).timeout.connect(chispa.queue_free)

func reproducir_video_tv(stream: VideoStream):
	if not _tv_video_player:
		return
	_tv_video_player.stream = stream
	if stream != null:
		_tv_video_player.play()
	else:
		_tv_video_player.stop()

func establecer_fase_iluminacion(fase: int, world_env: WorldEnvironment = null, dir_light: DirectionalLight3D = null, luz_mesa: OmniLight3D = null, con_explosion: bool = false):
	_fase_actual = clampi(fase, 0, 5)
	# Orden en que se apagan/explotan los 4 bombillos conforme avanzan las rondas
	var orden_apagado := [3, 1, 2, 0]
	var encendidos := [true, true, true, true]
	for i in range(mini(_fase_actual, orden_apagado.size())):
		encendidos[orden_apagado[i]] = false

	for idx in range(_bombillos.size()):
		var b: Dictionary = _bombillos[idx]
		var debe_estar: bool = encendidos[idx]
		var estaba: bool = b["encendido"]
		var luz: OmniLight3D = b["luz"]
		var mat_b: StandardMaterial3D = b["mat"]

		if estaba and not debe_estar and con_explosion:
			_lanzar_chispazo_bombillo(b["pos"], luz, mat_b)
		else:
			if is_instance_valid(luz):
				luz.light_energy = 0.6 if debe_estar else 0.0
			mat_b.emission_energy_multiplier = 2.4 if debe_estar else 0.0
			mat_b.albedo_color = Color(1.0, 0.96, 0.84) if debe_estar else Color(0.22, 0.24, 0.26)
		b["encendido"] = debe_estar

	# Fases 0..5: en Fase 4 ya está oscurecida con foco central fijo; en Fase 5 más oscura con foco oscilante, parpadeo y chispas
	var env_energias := [0.85, 0.58, 0.36, 0.20, 0.13, 0.06]
	var dir_energias := [1.10, 0.72, 0.42, 0.18, 0.06, 0.02]
	var mesa_energias := [1.65, 1.25, 0.85, 0.35, 0.0, 0.0]
	var tenue_energias := [0.0, 0.0, 0.0, 0.10, 0.15, 0.08]
	var tubo_energias := [2.0, 1.4, 0.75, 0.15, 0.0, 0.0]
	var cono_energias := [0.0, 0.0, 0.0, 0.0, 1.75, 2.05]
	var cono_alphas := [0.0, 0.0, 0.0, 0.0, 0.058, 0.068]

	if world_env and world_env.environment:
		var tw_e := create_tween()
		tw_e.tween_property(world_env.environment, "ambient_light_energy", env_energias[_fase_actual], 0.7)
	if dir_light:
		var tw_d := create_tween()
		tw_d.tween_property(dir_light, "light_energy", dir_energias[_fase_actual], 0.7)
	if luz_mesa:
		var tw_m := create_tween()
		tw_m.tween_property(luz_mesa, "light_energy", mesa_energias[_fase_actual], 0.7)
	if _luz_tenue_mesa:
		var tw_t := create_tween()
		tw_t.tween_property(_luz_tenue_mesa, "light_energy", tenue_energias[_fase_actual], 0.7)
	if _mat_tubo_central:
		_mat_tubo_central.emission_energy_multiplier = tubo_energias[_fase_actual]

	_fase_seq_id += 1
	var seq_id := _fase_seq_id
	_cono_energia_base = cono_energias[_fase_actual]
	_cono_alpha_base = cono_alphas[_fase_actual]

	if _fase_actual == 5:
		# Empezar la Fase 5 cortando la iluminación por completo antes de iniciar la secuencia oscilante/parpadeante
		_cono_activo = false
		_cono_parpadea = false
		_cono_oscila = false
		if _malla_cono_luz:
			_malla_cono_luz.visible = false
		if _cono_luz_central:
			_cono_luz_central.light_energy = 0.0
		var delay := 0.90 if con_explosion else 0.35
		get_tree().create_timer(delay).timeout.connect(func():
			if seq_id != _fase_seq_id or _fase_actual != 5:
				return
			_cono_activo = true
			_cono_parpadea = true
			_cono_oscila = true
			if _malla_cono_luz:
				_malla_cono_luz.visible = true
			if _mat_cono_luz:
				_mat_cono_luz.albedo_color.a = _cono_alpha_base
			if _cono_luz_central:
				_cono_luz_central.light_energy = _cono_energia_base
			_iniciar_parpadeo_cono()
			_lanzar_chispas_foco_central()
		)
	else:
		_cono_activo = _fase_actual == 4
		_cono_parpadea = false
		_cono_oscila = false
		if _malla_cono_luz:
			_malla_cono_luz.visible = _cono_activo
		if _cono_luz_central and not _parpadeo_en_curso:
			var tw_c := create_tween()
			tw_c.tween_property(_cono_luz_central, "light_energy", _cono_energia_base, 0.5)
		if _mat_cono_luz and not _parpadeo_en_curso:
			var tw_ma := create_tween()
			tw_ma.tween_property(_mat_cono_luz, "albedo_color:a", _cono_alpha_base, 0.5)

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

func _lanzar_chispazo_bombillo(pos: Vector3, luz: OmniLight3D, mat_b: StandardMaterial3D):
	if ResourceLoader.exists("res://assets/sfx/bombillo_estalla.ogg"):
		var s := load("res://assets/sfx/bombillo_estalla.ogg") as AudioStream
		if s:
			var asp := AudioStreamPlayer.new()
			asp.stream = s
			asp.pitch_scale = randf_range(0.92, 1.08)
			asp.volume_db = -2.5
			if AudioServer.get_bus_index("SFX") >= 0: asp.bus = "SFX"
			add_child(asp)
			asp.finished.connect(asp.queue_free)
			asp.play()
	if is_instance_valid(luz):
		luz.light_energy = 2.8
	mat_b.emission_energy_multiplier = 4.0
	var chispa := CPUParticles3D.new()
	chispa.position = pos
	chispa.amount = 18
	chispa.lifetime = 0.55
	chispa.one_shot = true
	chispa.explosiveness = 0.95
	chispa.spread = 180.0
	chispa.initial_velocity_min = 1.6
	chispa.initial_velocity_max = 3.4
	var sm := SphereMesh.new()
	sm.radius = 0.025
	sm.height = 0.05
	var m_ch := StandardMaterial3D.new()
	m_ch.albedo_color = Color(1.0, 0.85, 0.35)
	m_ch.emission_enabled = true
	m_ch.emission = Color(1.0, 0.80, 0.25) * 1.4
	sm.material = m_ch
	chispa.mesh = sm
	add_child(chispa)
	chispa.emitting = true

	var tw := create_tween()
	tw.tween_property(luz, "light_energy", 0.0, 0.22)
	tw.parallel().tween_property(mat_b, "emission_energy_multiplier", 0.0, 0.22)
	mat_b.albedo_color = Color(0.22, 0.24, 0.26)
	get_tree().create_timer(0.8).timeout.connect(chispa.queue_free)
