extends Node3D

# Escenario temático: Santuario Espiritual de Jonia (Kindred).
# Cambia visualmente de forma individual según el Karma del jugador observado:
#   - Karma positivo (+): Tonos celestiales celeste/marfil/rosa sereno + Oveja protectora.
#   - Karma neutro (0): Crepúsculo jónico equilibrado.
#   - Karma negativo (-): Tonos carmesí / rojo sangre y sombras oscuras + Lobo acechante.

var _mat_suelo: StandardMaterial3D = null
var _mat_piedra: StandardMaterial3D = null
var _mat_torii: StandardMaterial3D = null
var _mat_copa_cerezo: StandardMaterial3D = null
var _mat_runas: StandardMaterial3D = null
var _mat_linternas: StandardMaterial3D = null
var _mat_particulas: StandardMaterial3D = null

var _luces_linterna: Array[OmniLight3D] = []
var _particulas_ambiente: CPUParticles3D = null
var _oveja_espiritu: Node3D = null
var _lobo_espiritu: Node3D = null
var _tiempo: float = 0.0
var _karma_actual: int = 0

func _ready():
	_construir_santuario()
	_construir_espiritus_kindred()

func _construir_santuario():
	# Suelo exterior místico
	_mat_suelo = StandardMaterial3D.new()
	_mat_suelo.albedo_color = Color(0.14, 0.22, 0.28)
	_mat_suelo.roughness = 0.92
	var suelo := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 28.0
	pm.bottom_radius = 28.0
	pm.height = 0.2
	suelo.mesh = pm
	suelo.position = Vector3(0, -0.15, 0)
	suelo.material_override = _mat_suelo
	add_child(suelo)

	# Plataforma circular ceremonial
	_mat_piedra = StandardMaterial3D.new()
	_mat_piedra.albedo_color = Color(0.32, 0.34, 0.42)
	_mat_piedra.roughness = 0.78

	var plat := MeshInstance3D.new()
	var cm_p := CylinderMesh.new()
	cm_p.top_radius = 4.2
	cm_p.bottom_radius = 4.45
	cm_p.height = 0.32
	plat.mesh = cm_p
	plat.position = Vector3(0, -0.05, 0)
	plat.material_override = _mat_piedra
	add_child(plat)

	# Anillo rúnico brillante alrededor de la mesa
	_mat_runas = StandardMaterial3D.new()
	_mat_runas.albedo_color = Color(0.60, 0.80, 1.0)
	_mat_runas.emission_enabled = true
	_mat_runas.emission = Color(0.45, 0.75, 1.0) * 1.4
	var anillo := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 3.65
	tm.outer_radius = 3.80
	anillo.mesh = tm
	anillo.position = Vector3(0, 0.11, 0)
	anillo.material_override = _mat_runas
	add_child(anillo)

	# 4 Arcos Torii jonios y Linternas de piedra
	_mat_torii = StandardMaterial3D.new()
	_mat_torii.albedo_color = Color(0.36, 0.18, 0.26)
	_mat_torii.roughness = 0.65

	_mat_linternas = StandardMaterial3D.new()
	_mat_linternas.albedo_color = Color(0.65, 0.90, 1.0)
	_mat_linternas.emission_enabled = true
	_mat_linternas.emission = Color(0.50, 0.85, 1.0) * 2.0

	for i in range(4):
		var ang := float(i) * (PI * 0.5) + PI * 0.25
		var pos_t := Vector3(cos(ang) * 7.6, 0.0, sin(ang) * 7.6)
		var torii := _crear_torii()
		torii.position = pos_t
		torii.rotation.y = -ang + PI * 0.5
		add_child(torii)

		var pos_l := Vector3(cos(ang - 0.25) * 4.55, 0.0, sin(ang - 0.25) * 4.55)
		var lint := _crear_linterna_jonia(pos_l)
		add_child(lint)

	# Cerezos espirituales alrededor del claro
	_mat_copa_cerezo = StandardMaterial3D.new()
	_mat_copa_cerezo.albedo_color = Color(0.92, 0.58, 0.76)
	_mat_copa_cerezo.roughness = 0.72

	var mat_tronco := StandardMaterial3D.new()
	mat_tronco.albedo_color = Color(0.16, 0.11, 0.14)
	mat_tronco.roughness = 0.88

	for i in range(10):
		var a := float(i) * (TAU / 10.0) + 0.18
		var r := 6.2 + (i % 2) * 2.8
		var arbol := Node3D.new()
		arbol.position = Vector3(cos(a) * r, 0.0, sin(a) * r)
		var tronco := MeshInstance3D.new()
		var ct := CylinderMesh.new()
		ct.top_radius = 0.18
		ct.bottom_radius = 0.34
		ct.height = 3.2
		tronco.mesh = ct
		tronco.position = Vector3(0, 1.5, 0)
		tronco.rotation.z = sin(float(i)) * 0.14
		tronco.material_override = mat_tronco
		arbol.add_child(tronco)

		for j in range(3):
			var copa := MeshInstance3D.new()
			var sc := SphereMesh.new()
			sc.radius = 1.35 - float(j) * 0.22
			sc.height = 1.65
			copa.mesh = sc
			copa.position = Vector3((j - 1) * 0.75, 3.1 + (j % 2) * 0.55, (j % 2 - 0.5) * 0.65)
			copa.material_override = _mat_copa_cerezo
			arbol.add_child(copa)
		add_child(arbol)

	# Partículas místicas flotantes (pétalos / brasas según karma)
	_mat_particulas = StandardMaterial3D.new()
	_mat_particulas.albedo_color = Color(0.95, 0.78, 0.92, 0.82)
	_mat_particulas.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_particulas.emission_enabled = true
	_mat_particulas.emission = Color(0.85, 0.65, 0.90) * 1.1
	_mat_particulas.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_particulas_ambiente = CPUParticles3D.new()
	_particulas_ambiente.position = Vector3(0, 2.5, 0)
	_particulas_ambiente.amount = 65
	_particulas_ambiente.lifetime = 4.5
	_particulas_ambiente.preprocess = 1.5
	_particulas_ambiente.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_particulas_ambiente.emission_box_extents = Vector3(7.5, 2.8, 7.5)
	_particulas_ambiente.direction = Vector3(0.2, -0.35, 0.1)
	_particulas_ambiente.gravity = Vector3(0, -0.18, 0)
	_particulas_ambiente.initial_velocity_min = 0.25
	_particulas_ambiente.initial_velocity_max = 0.65
	var sm_p := SphereMesh.new()
	sm_p.radius = 0.045
	sm_p.height = 0.025
	sm_p.material = _mat_particulas
	_particulas_ambiente.mesh = sm_p
	add_child(_particulas_ambiente)

func _crear_torii() -> Node3D:
	var n := Node3D.new()
	for x in [-1.15, 1.15]:
		var col := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.14
		cm.bottom_radius = 0.18
		cm.height = 3.8
		col.mesh = cm
		col.position = Vector3(x, 1.9, 0)
		col.material_override = _mat_torii
		n.add_child(col)
	var viga1 := MeshInstance3D.new()
	var bm1 := BoxMesh.new()
	bm1.size = Vector3(3.4, 0.24, 0.28)
	viga1.mesh = bm1
	viga1.position = Vector3(0, 3.65, 0)
	viga1.material_override = _mat_torii
	n.add_child(viga1)
	var viga2 := MeshInstance3D.new()
	var bm2 := BoxMesh.new()
	bm2.size = Vector3(2.8, 0.16, 0.22)
	viga2.mesh = bm2
	viga2.position = Vector3(0, 3.05, 0)
	viga2.material_override = _mat_torii
	n.add_child(viga2)
	return n

func _crear_linterna_jonia(pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	var base := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.14
	bm.bottom_radius = 0.22
	bm.height = 1.15
	base.mesh = bm
	base.position = Vector3(0, 0.57, 0)
	base.material_override = _mat_piedra
	n.add_child(base)

	var nucleo := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(0.24, 0.28, 0.24)
	nucleo.mesh = sm
	nucleo.position = Vector3(0, 1.25, 0)
	nucleo.material_override = _mat_linternas
	n.add_child(nucleo)

	var techo := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.04
	tm.bottom_radius = 0.28
	tm.height = 0.22
	techo.mesh = tm
	techo.position = Vector3(0, 1.50, 0)
	techo.material_override = _mat_piedra
	n.add_child(techo)

	var luz := OmniLight3D.new()
	luz.position = Vector3(0, 1.35, 0)
	luz.omni_range = 4.6
	luz.light_energy = 1.05
	n.add_child(luz)
	_luces_linterna.append(luz)
	return n

func _construir_espiritus_kindred():
	# Espíritu de la Oveja (Karma Positivo)
	_oveja_espiritu = Node3D.new()
	_oveja_espiritu.visible = false
	add_child(_oveja_espiritu)

	var mat_lana := StandardMaterial3D.new()
	mat_lana.albedo_color = Color(0.95, 0.97, 1.0)
	mat_lana.emission_enabled = true
	mat_lana.emission = Color(0.45, 0.78, 1.0) * 0.45

	var mat_masc_osc := StandardMaterial3D.new()
	mat_masc_osc.albedo_color = Color(0.08, 0.09, 0.14)
	mat_masc_osc.roughness = 0.3

	var cuerpo_ov := MeshInstance3D.new()
	var sm_ov := SphereMesh.new()
	sm_ov.radius = 0.24
	sm_ov.height = 0.44
	cuerpo_ov.mesh = sm_ov
	cuerpo_ov.material_override = mat_lana
	_oveja_espiritu.add_child(cuerpo_ov)

	var cara_ov := MeshInstance3D.new()
	var cm_ov := BoxMesh.new()
	cm_ov.size = Vector3(0.20, 0.24, 0.14)
	cara_ov.mesh = cm_ov
	cara_ov.position = Vector3(0, 0.04, 0.18)
	cara_ov.material_override = mat_masc_osc
	_oveja_espiritu.add_child(cara_ov)

	var halo := MeshInstance3D.new()
	var th := TorusMesh.new()
	th.inner_radius = 0.28
	th.outer_radius = 0.33
	halo.mesh = th
	halo.rotation.x = PI * 0.5
	halo.position = Vector3(0, 0.12, -0.14)
	var mat_halo := StandardMaterial3D.new()
	mat_halo.albedo_color = Color(0.55, 0.92, 1.0)
	mat_halo.emission_enabled = true
	mat_halo.emission = Color(0.45, 0.90, 1.0) * 1.9
	halo.material_override = mat_halo
	_oveja_espiritu.add_child(halo)

	# Espíritu del Lobo (Karma Negativo / Sanguinario)
	_lobo_espiritu = Node3D.new()
	_lobo_espiritu.visible = false
	add_child(_lobo_espiritu)

	var mat_humo := StandardMaterial3D.new()
	mat_humo.albedo_color = Color(0.06, 0.02, 0.04, 0.92)
	mat_humo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	var mat_masc_bl := StandardMaterial3D.new()
	mat_masc_bl.albedo_color = Color(0.95, 0.92, 0.90)
	mat_masc_bl.emission_enabled = true
	mat_masc_bl.emission = Color(0.25, 0.05, 0.08)

	var mat_ojos_r := StandardMaterial3D.new()
	mat_ojos_r.albedo_color = Color(1.0, 0.12, 0.18)
	mat_ojos_r.emission_enabled = true
	mat_ojos_r.emission = Color(1.0, 0.12, 0.18) * 3.0

	var cuerpo_lo := MeshInstance3D.new()
	var sm_lo := SphereMesh.new()
	sm_lo.radius = 0.32
	sm_lo.height = 0.52
	cuerpo_lo.mesh = sm_lo
	cuerpo_lo.material_override = mat_humo
	_lobo_espiritu.add_child(cuerpo_lo)

	var cara_lo := MeshInstance3D.new()
	var bm_lo := BoxMesh.new()
	bm_lo.size = Vector3(0.26, 0.24, 0.34)
	cara_lo.mesh = bm_lo
	cara_lo.position = Vector3(0, 0.04, 0.22)
	cara_lo.material_override = mat_masc_bl
	_lobo_espiritu.add_child(cara_lo)

	for sx in [-0.07, 0.07]:
		var ojo := MeshInstance3D.new()
		var so := SphereMesh.new()
		so.radius = 0.028
		so.height = 0.056
		ojo.mesh = so
		ojo.position = Vector3(sx, 0.08, 0.39)
		ojo.material_override = mat_ojos_r
		_lobo_espiritu.add_child(ojo)

func _process(delta: float):
	_tiempo += delta
	if is_instance_valid(_oveja_espiritu) and _oveja_espiritu.visible:
		_oveja_espiritu.position.y += sin(_tiempo * 2.4) * 0.0018
	if is_instance_valid(_lobo_espiritu) and _lobo_espiritu.visible:
		_lobo_espiritu.position.y += sin(_tiempo * 3.4) * 0.0025

func aplicar_karma_visual(karma: int, world_env: WorldEnvironment = null, dir_light: DirectionalLight3D = null, luz_mesa: OmniLight3D = null):
	_karma_actual = clampi(karma, -5, 5)
	var t_pos := clampf(float(_karma_actual) / 5.0, 0.0, 1.0)
	var t_neg := clampf(float(-_karma_actual) / 5.0, 0.0, 1.0)

	# Colores base (Neutro) -> Positivo (Celestial) / Negativo (Carmesí sanguinario)
	var col_niebla := Color(0.16, 0.14, 0.26).lerp(Color(0.22, 0.38, 0.56), t_pos).lerp(Color(0.22, 0.02, 0.04), t_neg)
	var col_suelo := Color(0.14, 0.22, 0.28).lerp(Color(0.18, 0.34, 0.44), t_pos).lerp(Color(0.16, 0.03, 0.05), t_neg)
	var col_piedra := Color(0.32, 0.34, 0.42).lerp(Color(0.55, 0.62, 0.72), t_pos).lerp(Color(0.22, 0.08, 0.10), t_neg)
	var col_torii := Color(0.36, 0.18, 0.26).lerp(Color(0.58, 0.42, 0.55), t_pos).lerp(Color(0.45, 0.03, 0.06), t_neg)
	var col_cerezo := Color(0.92, 0.58, 0.76).lerp(Color(0.82, 0.92, 1.0), t_pos).lerp(Color(0.55, 0.04, 0.08), t_neg)
	var col_luz := Color(0.60, 0.80, 1.0).lerp(Color(0.45, 0.94, 1.0), t_pos).lerp(Color(1.0, 0.12, 0.16), t_neg)

	var tw := create_tween().set_parallel(true)
	tw.tween_property(_mat_suelo, "albedo_color", col_suelo, 0.45)
	tw.tween_property(_mat_piedra, "albedo_color", col_piedra, 0.45)
	tw.tween_property(_mat_torii, "albedo_color", col_torii, 0.45)
	tw.tween_property(_mat_copa_cerezo, "albedo_color", col_cerezo, 0.45)
	tw.tween_property(_mat_runas, "albedo_color", col_luz, 0.45)
	tw.tween_property(_mat_runas, "emission", col_luz * (1.5 + t_neg * 0.9), 0.45)
	tw.tween_property(_mat_linternas, "albedo_color", col_luz, 0.45)
	tw.tween_property(_mat_linternas, "emission", col_luz * (1.8 + t_neg * 1.1), 0.45)
	tw.tween_property(_mat_particulas, "albedo_color", col_cerezo, 0.45)
	tw.tween_property(_mat_particulas, "emission", col_luz * 1.2, 0.45)

	for l in _luces_linterna:
		if is_instance_valid(l):
			tw.tween_property(l, "light_color", col_luz, 0.45)
			tw.tween_property(l, "light_energy", lerpf(1.05, 1.65, maxf(t_pos, t_neg)), 0.45)

	if world_env and world_env.environment:
		var env := world_env.environment
		env.fog_enabled = true
		env.fog_mode = Environment.FOG_MODE_DEPTH
		env.fog_depth_begin = 4.5
		env.fog_depth_end = 18.0
		tw.tween_property(env, "fog_light_color", col_niebla, 0.45)
		tw.tween_property(env, "ambient_light_color", col_luz.lerp(Color.WHITE, 0.35), 0.45)
		tw.tween_property(env, "ambient_light_energy", lerpf(0.62, 0.85, t_pos) - t_neg * 0.30, 0.45)
		if env.sky and env.sky.sky_material is ProceduralSkyMaterial:
			var sm := env.sky.sky_material as ProceduralSkyMaterial
			tw.tween_property(sm, "sky_top_color", col_niebla * 0.7, 0.45)
			tw.tween_property(sm, "sky_horizon_color", col_niebla, 0.45)
			tw.tween_property(sm, "ground_horizon_color", col_niebla, 0.45)

	if dir_light:
		tw.tween_property(dir_light, "light_color", col_luz.lerp(Color.WHITE, 0.45), 0.45)
		tw.tween_property(dir_light, "light_energy", 0.78 + t_pos * 0.25 - t_neg * 0.28, 0.45)
	if luz_mesa:
		tw.tween_property(luz_mesa, "light_color", col_luz.lerp(Color.WHITE, 0.30), 0.45)

func mostrar_oveja(pos_jugador: Vector3):
	if not is_instance_valid(_oveja_espiritu): return
	_lobo_espiritu.visible = false
	_oveja_espiritu.visible = true
	_oveja_espiritu.position = pos_jugador + Vector3(0.0, 1.35, 0.0)
	_oveja_espiritu.look_at(Vector3(0.0, 1.35, 0.0), Vector3.UP)
	_oveja_espiritu.rotate_y(PI)
	_oveja_espiritu.scale = Vector3.ONE * 0.2
	var tw := create_tween()
	tw.tween_property(_oveja_espiritu, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK)

func animar_caza_lobo(pos_jugador: Vector3):
	if not is_instance_valid(_lobo_espiritu): return
	_oveja_espiritu.visible = false
	_lobo_espiritu.visible = true
	var dir := Vector3(pos_jugador.x, 0.0, pos_jugador.z).normalized()
	_lobo_espiritu.position = pos_jugador + dir * 2.2 + Vector3(0.0, 1.5, 0.0)
	_lobo_espiritu.look_at(pos_jugador + Vector3(0, 0.65, 0), Vector3.UP)
	_lobo_espiritu.rotate_y(PI)
	var tw := create_tween()
	tw.tween_property(_lobo_espiritu, "position", pos_jugador + Vector3(0, 0.75, 0), 0.28).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw.tween_interval(0.45)
	tw.tween_property(_lobo_espiritu, "scale", Vector3.ONE * 0.05, 0.25)
	await tw.finished
	_lobo_espiritu.visible = false
	_lobo_espiritu.scale = Vector3.ONE

func ocultar_espiritus():
	if is_instance_valid(_oveja_espiritu): _oveja_espiritu.visible = false
	if is_instance_valid(_lobo_espiritu): _lobo_espiritu.visible = false
