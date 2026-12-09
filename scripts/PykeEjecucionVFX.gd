extends Node3D

# Controlador dedicado de los efectos visuales y coreografía de ejecución de Pyke.
# No modifica el modelo PykeAsechando; utiliza las mallas VFX de Blender (pyke_ejecucion_vfx.glb)
# y los shaders abisales para ejecutar la secuencia completa de acecho, tensión, marca X, salto y arrastre al agua.

const ESCENA_VFX_GLB = preload("res://assets/models/pyke_ejecucion_vfx.glb")
const SHADER_CHARCO = preload("res://shaders/pyke_charco_abisal.gdshader")
const SHADER_MARCA_X = preload("res://shaders/pyke_marca_x.gdshader")
const SHADER_TAJO = preload("res://shaders/pyke_tajo_ejecucion.gdshader")

const SFX_PYKE_W_ACECHO = "res://assets/sfx/Pyke_Original_W_SFX_0.ogg"
const SFX_PYKE_W_UMBRAL = "res://assets/sfx/Pyke_Original_W_SFX_1.ogg"
const SFX_PYKE_SONIDO = "res://assets/sfx/pyke-sonido.mp3"
const SFX_PYKE_CHAPUZON = "res://assets/sfx/pyke_chapuzon_extendido.ogg"
const SFX_PYKE_VO := [
	"res://assets/sfx/pyke_vo_1.ogg",
	"res://assets/sfx/pyke_vo_2.ogg",
	"res://assets/sfx/pyke_vo_3.ogg",
	"res://assets/sfx/pyke_vo_4.ogg",
	"res://assets/sfx/pyke_vo_5.ogg",
	"res://assets/sfx/pyke_vo_6.ogg",
]

static func _reproducir_sfx_pyke(escenario: Node3D, ruta: String, pitch_min: float = 0.92, pitch_max: float = 1.05, vol_db: float = -1.0) -> void:
	if not is_instance_valid(escenario) or not ResourceLoader.exists(ruta):
		return
	var stream := load(ruta) as AudioStream
	if not stream:
		return
	var asp := AudioStreamPlayer.new()
	asp.stream = stream
	asp.pitch_scale = randf_range(pitch_min, pitch_max)
	asp.volume_db = vol_db
	if AudioServer.get_bus_index("SFX") >= 0: asp.bus = "SFX"
	escenario.add_child(asp)
	asp.finished.connect(asp.queue_free)
	asp.play()

static func ejecutar_secuencia(
	escenario: Node3D,
	pyke: Node3D,
	pos_objetivo: Vector3,
	av_objetivo: Node3D = null,
	tiempo_tension: float = 3.8,
	on_enfocar_punto: Callable = Callable(),
	es_victima_local: bool = false,
	camara_local: Camera3D = null,
	on_activar_espectador: Callable = Callable()
) -> void:
	if not is_instance_valid(escenario) or not is_instance_valid(pyke):
		return

	var brazo_der := pyke.get_node_or_null("BrazoDer") as Node3D
	var brazo_izq := pyke.get_node_or_null("BrazoIzq") as Node3D
	var rot_brazo_der_orig := brazo_der.rotation_degrees if brazo_der else Vector3.ZERO
	var rot_brazo_izq_orig := brazo_izq.rotation_degrees if brazo_izq else Vector3.ZERO
	var escala_pyke_orig := pyke.scale

	var cont_vfx := Node3D.new()
	cont_vfx.name = "PykeSecuenciaActivaVFX"
	escenario.add_child(cont_vfx)

	var proto := ESCENA_VFX_GLB.instantiate()
	proto.visible = false
	cont_vfx.add_child(proto)

	# Dirección de la víctima y del asiento OPUESTO (el jugador al que la víctima está mirando de frente)
	var pos_victima_suelo := Vector3(pos_objetivo.x, 0.0, pos_objetivo.z)
	var dir_opuesto := Vector3(-pos_objetivo.x, 0.0, -pos_objetivo.z)
	if dir_opuesto.length() < 0.05:
		dir_opuesto = Vector3(0.0, 0.0, -1.0)
	else:
		dir_opuesto = dir_opuesto.normalized()

	# Pyke aparece frente a la víctima, pero DETRÁS del jugador opuesto al que la víctima está viendo
	# Ej: Víctima = Tachyon (-1.72, 0) -> Opuesto = Cafe (+1.72, 0) -> Pyke aparece detrás de Cafe (+2.52, 0)
	var pos_detras_opuesto := dir_opuesto * 2.52

	# ==========================================================================
	# ACTO 1: APARICIÓN OMINOSA DETRÁS DEL JUGADOR OPUESTO
	# ==========================================================================
	if av_objetivo and is_instance_valid(av_objetivo) and av_objetivo.has_method("establecer_expresion"):
		av_objetivo.establecer_expresion("sorpresa")

	if on_enfocar_punto.is_valid():
		on_enfocar_punto.call(pos_detras_opuesto + Vector3(0, 1.25, 0), 0.55)

	var charco_1 := _clonar_malla(proto, "CharcoAbisal", cont_vfx)
	var mat_charco_1 := ShaderMaterial.new()
	mat_charco_1.shader = SHADER_CHARCO
	mat_charco_1.set_shader_parameter("open_amount", 0.0)
	mat_charco_1.set_shader_parameter("dissolve_droplets", 0.0)
	if charco_1:
		charco_1.position = pos_detras_opuesto + Vector3(0, 0.025, 0)
		charco_1.scale = Vector3(0.92, 1.0, 0.92)
		charco_1.material_override = mat_charco_1

	var luz_acecho := OmniLight3D.new()
	luz_acecho.position = pos_detras_opuesto + Vector3(0, 1.35, 0)
	luz_acecho.light_color = Color(0.18, 0.88, 0.85)
	luz_acecho.light_energy = 0.0
	luz_acecho.omni_range = 4.2
	cont_vfx.add_child(luz_acecho)

	# Abrir charco abisal oscuro en el suelo detrás del jugador opuesto
	_reproducir_sfx_pyke(escenario, SFX_PYKE_W_ACECHO, 0.94, 1.02, -10.0)
	var tw_open1 := escenario.create_tween()
	tw_open1.tween_method(func(v: float): mat_charco_1.set_shader_parameter("open_amount", v), 0.0, 0.88, 0.38).set_trans(Tween.TRANS_CUBIC)
	tw_open1.parallel().tween_property(luz_acecho, "light_energy", 2.4, 0.38)
	await tw_open1.finished

	# Pyke emerge lentamente de la sombra mirando fijamente a la víctima al otro lado de la mesa
	pyke.position = pos_detras_opuesto - Vector3(0, 1.35, 0)
	_orientar_pyke_hacia(pyke, pos_victima_suelo)
	pyke.scale = escala_pyke_orig * Vector3(0.75, 0.35, 0.75)
	if brazo_der: brazo_der.rotation_degrees = rot_brazo_der_orig
	if brazo_izq: brazo_izq.rotation_degrees = rot_brazo_izq_orig
	pyke.visible = true

	var aura_arpon := _clonar_malla(proto, "AuraArpon", brazo_der if brazo_der else pyke)
	var mat_aura := ShaderMaterial.new()
	mat_aura.shader = SHADER_MARCA_X
	mat_aura.set_shader_parameter("is_geyser", true)
	mat_aura.set_shader_parameter("slash_draw", 1.0)
	mat_aura.set_shader_parameter("dissolve", 0.15)
	if aura_arpon:
		aura_arpon.position = Vector3(0, -0.32, 0.34)
		aura_arpon.material_override = mat_aura

	var tw_emerge := escenario.create_tween().set_parallel(true)
	tw_emerge.tween_property(pyke, "position:y", 0.0, 0.52).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw_emerge.tween_property(pyke, "scale", escala_pyke_orig, 0.45).set_trans(Tween.TRANS_BACK)
	# Pose amenazante abriendo los brazos y alzando el arpón (como ref 2 frames 2-5)
	if brazo_der:
		tw_emerge.tween_property(brazo_der, "rotation_degrees", Vector3(-82.0, -14.0, -28.0), 0.55).set_trans(Tween.TRANS_SINE)
	if brazo_izq:
		tw_emerge.tween_property(brazo_izq, "rotation_degrees", Vector3(-58.0, 14.0, 34.0), 0.55).set_trans(Tween.TRANS_SINE)
	await tw_emerge.finished

	_lanzar_gotas_tinta(cont_vfx, pos_detras_opuesto + Vector3(0, 0.95, 0), Color(0.06, 0.04, 0.16), 16)
	await escenario.get_tree().create_timer(0.65).timeout

	# ==========================================================================
	# ACTO 2: DESVANECIMIENTO HACIA ATRÁS EN LA TINTA ABISAL
	# ==========================================================================
	var splash_1 := _clonar_malla(proto, "CoronaSplashSombra", cont_vfx)
	var mat_splash_1 := ShaderMaterial.new()
	mat_splash_1.shader = SHADER_TAJO
	mat_splash_1.set_shader_parameter("is_dark_ink", true)
	mat_splash_1.set_shader_parameter("ink_erode", 0.0)
	if splash_1:
		splash_1.position = pos_detras_opuesto + Vector3(0, 0.02, 0)
		splash_1.scale = Vector3(0.85, 0.1, 0.85)
		splash_1.material_override = mat_splash_1

	# Pyke se deja caer de espaldas sumergiéndose en la sombra (ref 2 frames 6-8)
	var yaw_actual := pyke.rotation.y
	var tw_dive := escenario.create_tween().set_parallel(true)
	tw_dive.tween_property(pyke, "rotation:x", -0.58, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw_dive.tween_property(pyke, "position", pos_detras_opuesto + dir_opuesto * 0.28 - Vector3(0, 1.35, 0), 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw_dive.tween_property(pyke, "scale", escala_pyke_orig * Vector3(0.65, 0.25, 0.65), 0.28)
	if splash_1:
		tw_dive.tween_property(splash_1, "scale", Vector3(0.95, 0.95, 0.95), 0.22).set_trans(Tween.TRANS_EXPO)
	await tw_dive.finished

	pyke.visible = false
	pyke.rotation = Vector3(0, yaw_actual, 0)
	pyke.scale = escala_pyke_orig
	if aura_arpon and is_instance_valid(aura_arpon):
		aura_arpon.queue_free()

	# Aleta dorsal asoma brevemente mientras la corona de tinta y el charco se fragmentan y desaparecen (ref 2 frames 9-11)
	var aleta_1 := _clonar_malla(proto, "AletaAbisal", cont_vfx)
	if aleta_1:
		aleta_1.position = pos_detras_opuesto + Vector3(0, -0.35, 0)
		aleta_1.look_at(pos_victima_suelo + Vector3(0, -0.35, 0), Vector3.UP)
		aleta_1.rotate_y(PI)

	var tw_fade1 := escenario.create_tween().set_parallel(true)
	tw_fade1.tween_method(func(v: float): mat_splash_1.set_shader_parameter("ink_erode", v), 0.0, 1.0, 0.52)
	tw_fade1.tween_method(func(v: float): mat_charco_1.set_shader_parameter("dissolve_droplets", v), 0.0, 1.0, 0.68)
	tw_fade1.tween_method(func(v: float): mat_charco_1.set_shader_parameter("open_amount", v), 0.88, 0.0, 0.72)
	tw_fade1.tween_property(luz_acecho, "light_energy", 0.0, 0.55)
	if aleta_1:
		var tw_al := escenario.create_tween()
		tw_al.tween_property(aleta_1, "position:y", 0.02, 0.20).set_trans(Tween.TRANS_SINE)
		tw_al.tween_property(aleta_1, "position:y", -0.55, 0.38).set_trans(Tween.TRANS_QUAD)
	await tw_fade1.finished

	if charco_1: charco_1.queue_free()
	if splash_1: splash_1.queue_free()
	if aleta_1: aleta_1.queue_free()
	luz_acecho.queue_free()

	# ==========================================================================
	# ACTO 3: PAUSA DE TENSIÓN ABSOLUTA (3 A 5 SEGUNDOS) - LA VÍCTIMA MIRA A LOS LADOS
	# ==========================================================================
	if on_enfocar_punto.is_valid():
		on_enfocar_punto.call(pos_victima_suelo + Vector3(0, 1.15, 0), 0.75)

	var espera_silencio := clampf(tiempo_tension, 3.0, 5.0)
	var nodo_mod_ten: Node3D = av_objetivo.get_node_or_null("ModeloRaiz") if (av_objetivo and is_instance_valid(av_objetivo)) else null
	if nodo_mod_ten:
		var ry0 := nodo_mod_ten.rotation.y
		var tw_look := escenario.create_tween()
		tw_look.tween_interval(espera_silencio * 0.16)
		tw_look.tween_property(nodo_mod_ten, "rotation:y", ry0 + 0.62, espera_silencio * 0.18).set_trans(Tween.TRANS_SINE)
		tw_look.tween_property(nodo_mod_ten, "rotation:y", ry0 - 0.62, espera_silencio * 0.28).set_trans(Tween.TRANS_SINE)
		tw_look.tween_property(nodo_mod_ten, "rotation:y", ry0 + 0.42, espera_silencio * 0.20).set_trans(Tween.TRANS_SINE)
		tw_look.tween_property(nodo_mod_ten, "rotation:y", ry0, espera_silencio * 0.16).set_trans(Tween.TRANS_SINE)
	elif es_victima_local and camara_local:
		var cy0 := camara_local.rotation.y
		var tw_cam_look := escenario.create_tween()
		tw_cam_look.tween_interval(espera_silencio * 0.16)
		tw_cam_look.tween_property(camara_local, "rotation:y", cy0 + 0.52, espera_silencio * 0.18).set_trans(Tween.TRANS_SINE)
		tw_cam_look.tween_property(camara_local, "rotation:y", cy0 - 0.52, espera_silencio * 0.28).set_trans(Tween.TRANS_SINE)
		tw_cam_look.tween_property(camara_local, "rotation:y", cy0 + 0.34, espera_silencio * 0.20).set_trans(Tween.TRANS_SINE)
		tw_cam_look.tween_property(camara_local, "rotation:y", cy0, espera_silencio * 0.16).set_trans(Tween.TRANS_SINE)

	await escenario.get_tree().create_timer(espera_silencio).timeout
	if not is_instance_valid(escenario) or not is_instance_valid(pyke):
		return

	# ==========================================================================
	# ACTO 4: LA MARCA EN X DE PYKE SE TRAZA SOBRE EL JUGADOR SENTENCIADO
	# ==========================================================================
	var pos_marca := Vector3(pos_objetivo.x * 0.80, 1.00, pos_objetivo.z * 0.80)
	var grupo_x := Node3D.new()
	grupo_x.position = pos_marca
	cont_vfx.add_child(grupo_x)

	var brazo_x1 := _clonar_malla(proto, "BrazoMarcaX_1", grupo_x)
	var brazo_x2 := _clonar_malla(proto, "BrazoMarcaX_2", grupo_x)
	var mat_x1 := ShaderMaterial.new()
	mat_x1.shader = SHADER_MARCA_X
	mat_x1.set_shader_parameter("slash_draw", 0.0)
	var mat_x2 := ShaderMaterial.new()
	mat_x2.shader = SHADER_MARCA_X
	mat_x2.set_shader_parameter("slash_draw", 0.0)
	if brazo_x1: brazo_x1.material_override = mat_x1
	if brazo_x2: brazo_x2.material_override = mat_x2

	var luz_x := OmniLight3D.new()
	luz_x.position = pos_victima_suelo + Vector3(0, 1.35, 0)
	luz_x.light_color = Color(0.16, 0.94, 0.96)
	luz_x.light_energy = 0.0
	luz_x.omni_range = 4.6
	cont_vfx.add_child(luz_x)

	# Corte diagonal 1 seguido del corte diagonal 2 formando la X (ref 5 frames 1-13)
	_reproducir_sfx_pyke(escenario, SFX_PYKE_W_UMBRAL, 0.96, 1.04, -8.0)
	var tw_x := escenario.create_tween()
	tw_x.tween_method(func(v: float): mat_x1.set_shader_parameter("slash_draw", v), 0.0, 1.0, 0.14).set_trans(Tween.TRANS_CUBIC)
	tw_x.parallel().tween_property(luz_x, "light_energy", 3.2, 0.14)
	tw_x.tween_method(func(v: float): mat_x2.set_shader_parameter("slash_draw", v), 0.0, 1.0, 0.14).set_trans(Tween.TRANS_CUBIC)
	tw_x.parallel().tween_property(luz_x, "light_energy", 4.8, 0.14)
	await tw_x.finished

	# Breves instantes con la marca X palpitando antes del salto mortal
	await escenario.get_tree().create_timer(0.52).timeout
	if not is_instance_valid(escenario) or not is_instance_valid(pyke):
		return

	# ==========================================================================
	# ACTO 5: SALTO POR ENCIMA DEL JUGADOR, TAJO DESCENDENTE Y ARRASTRE AL AGUA
	# ==========================================================================
	var dir_afuera := -dir_opuesto # Dirección desde el centro de la mesa hacia detrás de la víctima
	var pos_salto_ini := pos_victima_suelo + dir_afuera * 0.95
	var pos_impacto := pos_victima_suelo + dir_afuera * 0.12

	# Abrir el gran portal/charco de agua abisal bajo la víctima para arrastrarla dentro
	var charco_2 := _clonar_malla(proto, "CharcoAbisal", cont_vfx)
	var mat_charco_2 := ShaderMaterial.new()
	mat_charco_2.shader = SHADER_CHARCO
	mat_charco_2.set_shader_parameter("open_amount", 0.0)
	mat_charco_2.set_shader_parameter("dissolve_droplets", 0.0)
	if charco_2:
		charco_2.position = pos_victima_suelo + Vector3(0, 0.028, 0)
		charco_2.scale = Vector3(1.28, 1.0, 1.28)
		charco_2.material_override = mat_charco_2

	# Pyke salta muy alto por encima de la cabeza de la víctima con el arpón alzado
	pyke.position = pos_salto_ini
	_orientar_pyke_hacia(pyke, Vector3.ZERO)
	pyke.scale = escala_pyke_orig
	if brazo_der: brazo_der.rotation_degrees = Vector3(-145.0, 0.0, -12.0)
	if brazo_izq: brazo_izq.rotation_degrees = Vector3(-40.0, 0.0, 28.0)
	pyke.visible = true
	_lanzar_gotas_tinta(cont_vfx, pos_salto_ini + Vector3(0, 0.8, 0), Color(0.06, 0.04, 0.16), 22)

	var yaw_salto := pyke.rotation.y
	var dur_salto := 0.34
	var tw_jump := escenario.create_tween()
	tw_jump.tween_method(func(t: float):
		var h_arc := sin(t * PI * 0.78) * 2.45
		var xz := pos_salto_ini.lerp(pos_impacto, t)
		pyke.position = Vector3(xz.x, h_arc, xz.z)
		pyke.rotation = Vector3(lerpf(-0.25, 0.48, t), yaw_salto, 0.0)
		mat_charco_2.set_shader_parameter("open_amount", clampf(t * 1.25, 0.0, 1.0))
	, 0.0, 1.0, dur_salto).set_trans(Tween.TRANS_SINE)
	if nodo_mod_ten and is_instance_valid(nodo_mod_ten):
		tw_jump.parallel().tween_property(nodo_mod_ten, "rotation:x", -0.52, dur_salto * 0.75).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	elif es_victima_local and camara_local:
		tw_jump.parallel().tween_property(camara_local, "rotation:x", 0.78, dur_salto * 0.75).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await tw_jump.finished

	# IMPACTO DEL TAJO DE EJECUCIÓN (Arco rosa-cian + Hélice de tinta + Géiser de agujas en la X)
	_reproducir_sfx_pyke(escenario, SFX_PYKE_SONIDO, 0.95, 1.03, -1.5)
	if brazo_der:
		var tw_cut := escenario.create_tween()
		tw_cut.tween_property(brazo_der, "rotation_degrees", Vector3(32.0, 0.0, -8.0), 0.10).set_trans(Tween.TRANS_EXPO)

	var pivote_tajo := Node3D.new()
	pivote_tajo.position = pos_victima_suelo + Vector3(0, 0.35, 0)
	_orientar_pyke_hacia(pivote_tajo, Vector3.ZERO)
	cont_vfx.add_child(pivote_tajo)

	var arco_tajo := _clonar_malla(proto, "ArcoTajoEjecucion", pivote_tajo)
	var mat_arco := ShaderMaterial.new()
	mat_arco.shader = SHADER_TAJO
	mat_arco.set_shader_parameter("is_dark_ink", false)
	mat_arco.set_shader_parameter("head_progress", 0.0)
	mat_arco.set_shader_parameter("tail_progress", 0.0)
	if arco_tajo: arco_tajo.material_override = mat_arco

	var helice_tinta := _clonar_malla(proto, "HeliceTinta", pivote_tajo)
	var mat_helice := ShaderMaterial.new()
	mat_helice.shader = SHADER_TAJO
	mat_helice.set_shader_parameter("is_dark_ink", true)
	mat_helice.set_shader_parameter("ink_erode", 0.0)
	if helice_tinta: helice_tinta.material_override = mat_helice

	var geiser_x := _clonar_malla(proto, "GeiserEspinasX", grupo_x)
	var mat_geiser := ShaderMaterial.new()
	mat_geiser.shader = SHADER_MARCA_X
	mat_geiser.set_shader_parameter("is_geyser", true)
	mat_geiser.set_shader_parameter("slash_draw", 0.0)
	mat_geiser.set_shader_parameter("dissolve", 0.0)
	if geiser_x: geiser_x.material_override = mat_geiser

	luz_x.light_color = Color(0.35, 0.98, 0.95)
	luz_x.light_energy = 9.5
	_lanzar_gotas_tinta(cont_vfx, pos_victima_suelo + Vector3(0, 1.15, 0), Color(0.24, 0.96, 0.92), 28)

	var tw_slam := escenario.create_tween().set_parallel(true)
	tw_slam.tween_property(pyke, "position:y", 0.05, 0.12).set_trans(Tween.TRANS_EXPO)
	tw_slam.tween_method(func(v: float): mat_arco.set_shader_parameter("head_progress", v), 0.0, 1.15, 0.13)
	tw_slam.tween_method(func(v: float): mat_geiser.set_shader_parameter("slash_draw", v), 0.0, 1.0, 0.14)
	tw_slam.tween_method(func(v: float):
		mat_x1.set_shader_parameter("erupt_flash", v)
		mat_x2.set_shader_parameter("erupt_flash", v)
	, 0.0, 1.0, 0.12)
	await tw_slam.finished

	# ARRASTRE DE LA VÍCTIMA AL AGUA ABISAL JUNTO CON PYKE
	var splash_2 := _clonar_malla(proto, "CoronaSplashSombra", cont_vfx)
	var mat_splash_2 := ShaderMaterial.new()
	mat_splash_2.shader = SHADER_TAJO
	mat_splash_2.set_shader_parameter("is_dark_ink", true)
	mat_splash_2.set_shader_parameter("ink_erode", 0.0)
	if splash_2:
		splash_2.position = pos_victima_suelo + Vector3(0, 0.02, 0)
		splash_2.scale = Vector3(1.25, 0.2, 1.25)
		splash_2.material_override = mat_splash_2

	var pos_av_orig := av_objetivo.position if (av_objetivo and is_instance_valid(av_objetivo)) else Vector3.ZERO
	var nodo_modelo_av: Node3D = av_objetivo.get_node_or_null("ModeloRaiz") if (av_objetivo and is_instance_valid(av_objetivo)) else null
	var esc_av_orig := nodo_modelo_av.scale if nodo_modelo_av else Vector3.ONE
	var lbl_nom_av: Node3D = av_objetivo.get_node_or_null("LabelNombre") if (av_objetivo and is_instance_valid(av_objetivo)) else null
	var lbl_ext_av: Node3D = av_objetivo.get_node_or_null("LabelExtra") if (av_objetivo and is_instance_valid(av_objetivo)) else null
	var lbl_nom_vis := lbl_nom_av.visible if lbl_nom_av else false
	var lbl_ext_vis := lbl_ext_av.visible if lbl_ext_av else false
	if lbl_nom_av: lbl_nom_av.visible = false
	if lbl_ext_av: lbl_ext_av.visible = false
	var y_cam_orig := camara_local.position.y if (es_victima_local and camara_local) else 1.66
	var capa_agua: CanvasLayer = null
	var fondo_agua: ColorRect = null
	var parpado_sup: ColorRect = null
	var parpado_inf: ColorRect = null
	var burbujas_agua: CPUParticles3D = null

	# Audio simultáneo al arrastrar al agua: chapuzón extendido + línea de voz exclusiva para el ejecutado
	_reproducir_sfx_pyke(escenario, SFX_PYKE_CHAPUZON, 0.96, 1.03, -8.5)
	if es_victima_local and not SFX_PYKE_VO.is_empty():
		var vo_elegida: String = SFX_PYKE_VO[randi() % SFX_PYKE_VO.size()]
		_reproducir_sfx_pyke(escenario, vo_elegida, 0.98, 1.02, 4.5)

	if es_victima_local and camara_local:
		capa_agua = CanvasLayer.new()
		capa_agua.layer = 40
		escenario.add_child(capa_agua)

		fondo_agua = ColorRect.new()
		fondo_agua.set_anchors_preset(Control.PRESET_FULL_RECT)
		fondo_agua.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fondo_agua.color = Color(0.02, 0.16, 0.21, 0.0)
		capa_agua.add_child(fondo_agua)

		parpado_sup = ColorRect.new()
		parpado_sup.anchor_left = 0.0
		parpado_sup.anchor_right = 1.0
		parpado_sup.anchor_top = 0.0
		parpado_sup.anchor_bottom = 0.0
		parpado_sup.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parpado_sup.color = Color(0.0, 0.0, 0.0, 1.0)
		capa_agua.add_child(parpado_sup)

		parpado_inf = ColorRect.new()
		parpado_inf.anchor_left = 0.0
		parpado_inf.anchor_right = 1.0
		parpado_inf.anchor_top = 1.0
		parpado_inf.anchor_bottom = 1.0
		parpado_inf.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parpado_inf.color = Color(0.0, 0.0, 0.0, 1.0)
		capa_agua.add_child(parpado_inf)

		burbujas_agua = CPUParticles3D.new()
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

	var tw_drag := escenario.create_tween().set_parallel(true)
	# El tajo luminoso se disipa dejando la doble hélice de tinta oscura retorciéndose
	tw_drag.tween_method(func(v: float): mat_arco.set_shader_parameter("tail_progress", v), 0.0, 1.2, 0.24)
	tw_drag.tween_method(func(v: float): mat_helice.set_shader_parameter("ink_erode", v), 0.0, 1.0, 0.58)
	tw_drag.tween_method(func(v: float):
		mat_geiser.set_shader_parameter("dissolve", v)
		mat_x1.set_shader_parameter("dissolve", v)
		mat_x2.set_shader_parameter("dissolve", v)
	, 0.0, 1.0, 0.48)
	tw_drag.tween_property(luz_x, "light_energy", 1.8, 0.52)

	if splash_2:
		tw_drag.tween_property(splash_2, "scale", Vector3(1.30, 1.15, 1.30), 0.26).set_trans(Tween.TRANS_BACK)

	# Pyke se inclina hacia atrás sujetando a la víctima y hundiéndola con él bajo la superficie
	tw_drag.tween_property(pyke, "rotation:x", -0.52, 0.45).set_trans(Tween.TRANS_SINE)
	tw_drag.tween_property(pyke, "position:y", -1.45, 0.56).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw_drag.tween_property(pyke, "scale", escala_pyke_orig * Vector3(0.65, 0.22, 0.65), 0.56).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	if av_objetivo and is_instance_valid(av_objetivo):
		tw_drag.tween_property(av_objetivo, "position:y", -0.85, 0.56).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		if nodo_modelo_av:
			tw_drag.tween_property(nodo_modelo_av, "scale", esc_av_orig * Vector3(0.68, 0.25, 0.68), 0.56).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	elif es_victima_local and camara_local:
		var pos_agua_ini := pos_victima_suelo + dir_afuera * 0.45 + Vector3(0, -0.35, 0)
		tw_drag.tween_property(camara_local, "position", pos_agua_ini, 0.56).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		if fondo_agua:
			tw_drag.tween_property(fondo_agua, "color:a", 0.46, 0.48).set_trans(Tween.TRANS_CUBIC)
		tw_drag.tween_method(func(_t: float):
			if is_instance_valid(camara_local):
				camara_local.look_at(Vector3(0.0, 0.85, 0.0), Vector3.UP)
			if is_instance_valid(burbujas_agua):
				burbujas_agua.global_position = camara_local.global_position + Vector3(0, -0.35, 0)
		, 0.0, 1.0, 0.56)

	await tw_drag.finished

	pyke.visible = false
	pyke.rotation = Vector3.ZERO
	pyke.scale = escala_pyke_orig
	if brazo_der: brazo_der.rotation_degrees = rot_brazo_der_orig
	if brazo_izq: brazo_izq.rotation_degrees = rot_brazo_izq_orig

	if av_objetivo and is_instance_valid(av_objetivo):
		av_objetivo.visible = false
		av_objetivo.position = pos_av_orig
		if nodo_modelo_av:
			nodo_modelo_av.scale = esc_av_orig
			nodo_modelo_av.rotation.x = 0.0
		if lbl_nom_av: lbl_nom_av.visible = lbl_nom_vis
		if lbl_ext_av: lbl_ext_av.visible = lbl_ext_vis

	# ==========================================================================
	# DESAPARICIÓN LENTA EN EL AGUA ABISAL (Aleta dorsal + fragmentación lenta)
	# ==========================================================================
	var aleta_2 := _clonar_malla(proto, "AletaAbisal", cont_vfx)
	if aleta_2:
		aleta_2.position = pos_victima_suelo + Vector3(-dir_afuera.z * 0.35, -0.42, dir_afuera.x * 0.35)
		aleta_2.look_at(pos_victima_suelo + dir_afuera * 1.2 + Vector3(0, -0.42, 0), Vector3.UP)
		aleta_2.rotate_y(PI)

	var tw_slow := escenario.create_tween().set_parallel(true)
	tw_slow.tween_method(func(v: float): mat_splash_2.set_shader_parameter("ink_erode", v), 0.0, 1.0, 0.85).set_trans(Tween.TRANS_SINE)
	tw_slow.tween_method(func(v: float): mat_charco_2.set_shader_parameter("dissolve_droplets", v), 0.0, 1.0, 1.55).set_trans(Tween.TRANS_SINE)
	tw_slow.tween_method(func(v: float): mat_charco_2.set_shader_parameter("open_amount", v), 1.0, 0.0, 1.65).set_trans(Tween.TRANS_SINE)
	tw_slow.tween_property(luz_x, "light_energy", 0.0, 1.45).set_trans(Tween.TRANS_SINE)

	if aleta_2:
		var tw_fin := escenario.create_tween()
		tw_fin.tween_property(aleta_2, "position:y", 0.04, 0.35).set_trans(Tween.TRANS_SINE)
		tw_fin.parallel().tween_property(aleta_2, "position:x", pos_victima_suelo.x + dir_afuera.x * 0.45, 1.15).set_trans(Tween.TRANS_SINE)
		tw_fin.parallel().tween_property(aleta_2, "position:z", pos_victima_suelo.z + dir_afuera.z * 0.45, 1.15).set_trans(Tween.TRANS_SINE)
		tw_fin.tween_property(aleta_2, "position:y", -0.58, 0.75).set_trans(Tween.TRANS_QUAD)

	if es_victima_local and camara_local:
		var pos_hund_ini := camara_local.position
		var pos_hund_fin := pos_victima_suelo + dir_afuera * 3.15 + Vector3(0, -4.15, 0)
		var tw_sink := escenario.create_tween()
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
		if is_instance_valid(parpado_sup) and is_instance_valid(parpado_inf):
			var tw_eyes := escenario.create_tween().set_parallel(true)
			tw_eyes.tween_property(parpado_sup, "anchor_bottom", 0.30, 0.42).set_trans(Tween.TRANS_SINE)
			tw_eyes.tween_property(parpado_inf, "anchor_top", 0.70, 0.42).set_trans(Tween.TRANS_SINE)
			await tw_eyes.finished

			var tw_flutter := escenario.create_tween().set_parallel(true)
			tw_flutter.tween_property(parpado_sup, "anchor_bottom", 0.16, 0.22).set_trans(Tween.TRANS_SINE)
			tw_flutter.tween_property(parpado_inf, "anchor_top", 0.84, 0.22).set_trans(Tween.TRANS_SINE)
			await tw_flutter.finished

			var tw_close := escenario.create_tween().set_parallel(true)
			tw_close.tween_property(parpado_sup, "anchor_bottom", 0.52, 0.78).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
			tw_close.tween_property(parpado_inf, "anchor_top", 0.48, 0.78).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
			await tw_close.finished

		if is_instance_valid(burbujas_agua):
			burbujas_agua.emitting = false

		# Cambiar a la cámara de espectador mientras los ojos están cerrados
		if on_activar_espectador.is_valid():
			on_activar_espectador.call()
		else:
			camara_local.position.y = y_cam_orig
		if is_instance_valid(fondo_agua):
			fondo_agua.color.a = 0.0

		await escenario.get_tree().create_timer(0.28).timeout
		if is_instance_valid(parpado_sup) and is_instance_valid(parpado_inf):
			var tw_open := escenario.create_tween().set_parallel(true)
			tw_open.tween_property(parpado_sup, "anchor_bottom", 0.0, 0.55).set_trans(Tween.TRANS_SINE)
			tw_open.tween_property(parpado_inf, "anchor_top", 1.0, 0.55).set_trans(Tween.TRANS_SINE)
			await tw_open.finished

	if is_instance_valid(tw_slow) and tw_slow.is_running():
		await tw_slow.finished
	if is_instance_valid(capa_agua):
		capa_agua.queue_free()
	if is_instance_valid(cont_vfx):
		cont_vfx.queue_free()

static func ejecutar_aviso_agua(
	escenario: Node3D,
	pyke: Node3D,
	avatares: Dictionary,
	posiciones_asientos: Dictionary,
	mi_id_asiento: int,
	on_enfocar_punto: Callable = Callable()
) -> void:
	if not is_instance_valid(escenario) or not is_instance_valid(pyke):
		return

	var cont_vfx := Node3D.new()
	cont_vfx.name = "PykeAvisoAguaVFX"
	escenario.add_child(cont_vfx)

	var proto := ESCENA_VFX_GLB.instantiate()
	var escala_orig := pyke.scale
	var puntos_agua := [
		Vector3(-2.6, -0.38, -5.0),
		Vector3(0.3, -0.38, -5.3),
		Vector3(3.1, -0.38, -4.8),
	]
	var pos_agua: Vector3 = puntos_agua[randi() % puntos_agua.size()]

	var charco := _clonar_malla(proto, "CharcoAbisal", cont_vfx)
	var mat_charco := ShaderMaterial.new()
	mat_charco.shader = SHADER_CHARCO
	mat_charco.set_shader_parameter("open_amount", 0.0)
	mat_charco.set_shader_parameter("dissolve_droplets", 0.0)
	if charco:
		charco.position = pos_agua + Vector3(0, 0.02, 0)
		charco.scale = Vector3(1.10, 1.0, 1.10)
		charco.material_override = mat_charco

	var luz_aviso := OmniLight3D.new()
	luz_aviso.position = pos_agua + Vector3(0, 1.1, 0)
	luz_aviso.light_color = Color(0.14, 0.88, 0.84)
	luz_aviso.light_energy = 0.0
	luz_aviso.omni_range = 5.0
	cont_vfx.add_child(luz_aviso)

	# Todos los jugadores vivos voltean hacia donde emerge Pyke en el agua
	var rot_origs := {}
	for pid in avatares.keys():
		if pid == mi_id_asiento:
			continue
		var av = avatares.get(pid)
		if av and is_instance_valid(av) and av.visible and av.has_node("ModeloRaiz"):
			var mr: Node3D = av.get_node("ModeloRaiz")
			rot_origs[pid] = mr.rotation.y
			var pos_a: Vector3 = posiciones_asientos.get(pid, {}).get("pos", Vector3.ZERO)
			var d_p := pos_agua - pos_a
			var ang_p := atan2(d_p.x, d_p.z)
			var tw_av := escenario.create_tween()
			tw_av.tween_property(mr, "rotation:y", ang_p, 0.40).set_trans(Tween.TRANS_SINE)

	if on_enfocar_punto.is_valid():
		on_enfocar_punto.call(pos_agua + Vector3(0, 0.75, 0), 0.45)

	# Pyke asoma parcialmente desde el agua observando la mesa + audio de acecho W_SFX_0
	_reproducir_sfx_pyke(escenario, SFX_PYKE_W_ACECHO, 0.96, 1.03, -7.5)
	pyke.position = Vector3(pos_agua.x, -1.65, pos_agua.z)
	_orientar_pyke_hacia(pyke, Vector3.ZERO)
	pyke.scale = escala_orig * 1.15
	pyke.visible = true

	var tw_in := escenario.create_tween().set_parallel(true)
	tw_in.tween_method(func(v: float): mat_charco.set_shader_parameter("open_amount", v), 0.0, 0.96, 0.42).set_trans(Tween.TRANS_CUBIC)
	tw_in.tween_property(luz_aviso, "light_energy", 4.2, 0.42)
	tw_in.tween_property(pyke, "position:y", -0.60, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await tw_in.finished

	_lanzar_gotas_tinta(cont_vfx, pos_agua + Vector3(0, 0.35, 0), Color(0.10, 0.75, 0.78), 14)
	await escenario.get_tree().create_timer(1.55).timeout
	if not is_instance_valid(escenario) or not is_instance_valid(pyke):
		return

	# Pyke vuelve a sumergirse y los jugadores regresan la vista a la mesa
	var tw_out := escenario.create_tween().set_parallel(true)
	tw_out.tween_property(pyke, "position:y", -1.75, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw_out.tween_method(func(v: float): mat_charco.set_shader_parameter("open_amount", v), 0.92, 0.0, 0.48)
	tw_out.tween_property(luz_aviso, "light_energy", 0.0, 0.45)
	for pid in rot_origs.keys():
		var av = avatares.get(pid)
		if av and is_instance_valid(av) and av.has_node("ModeloRaiz"):
			var mr: Node3D = av.get_node("ModeloRaiz")
			tw_out.tween_property(mr, "rotation:y", float(rot_origs[pid]), 0.40).set_trans(Tween.TRANS_SINE)
	await tw_out.finished

	pyke.visible = false
	pyke.scale = escala_orig
	if is_instance_valid(proto):
		proto.queue_free()
	if is_instance_valid(cont_vfx):
		cont_vfx.queue_free()

static func _clonar_malla(proto: Node, nombre: String, padre: Node) -> MeshInstance3D:
	var orig := proto.find_child(nombre, true, false) as MeshInstance3D
	if not orig:
		return null
	var copia := MeshInstance3D.new()
	copia.name = nombre + "_Inst"
	copia.mesh = orig.mesh
	padre.add_child(copia)
	return copia

static func _orientar_pyke_hacia(nodo: Node3D, destino: Vector3) -> void:
	var d := Vector3(destino.x - nodo.position.x, 0.0, destino.z - nodo.position.z)
	if d.length() < 0.005:
		d = Vector3(0, 0, 1)
	nodo.rotation = Vector3(0.0, atan2(d.x, d.z), 0.0)

static func _lanzar_gotas_tinta(padre: Node, pos: Vector3, col: Color, cant: int) -> void:
	var p := CPUParticles3D.new()
	p.position = pos
	p.amount = cant
	p.lifetime = 0.62
	p.one_shot = true
	p.explosiveness = 0.90
	p.spread = 155.0
	p.direction = Vector3(0, 1, 0)
	p.initial_velocity_min = 1.6
	p.initial_velocity_max = 3.8
	var sm := SphereMesh.new()
	sm.radius = 0.028
	sm.height = 0.056
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.material = m
	p.mesh = sm
	padre.add_child(p)
	p.emitting = true
