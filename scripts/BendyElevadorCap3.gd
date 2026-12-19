extends Node3D

# Controlador 3D del Capítulo 3 (Ascensor de Alice Angel):
# - Pozo en descenso continuo con vigas, cables y carteles de piso pasando por la reja
# - Paradas temporales del ascensor en un piso para Misión 1 (Tuercas) y Misión 4 (Cartones)
# - Misiones interactivas en el entorno 3D (clic directo sobre objetos 3D, sin botones planos)

const SHADER_TINTA = preload("res://shaders/tinta_bendy.gdshader")

var centro_cabina: Vector3 = Vector3(-2.8362782, 51.027424, -4.7451553)
var bajando: bool = true
var velocidad_actual: float = 3.2
var velocidad_objetivo: float = 3.2

var _pozo_nodo: Node3D = null
var _pozo_base_y: float = 51.0
var _loop_offset: float = 0.0
var _parada_nodo: Node3D = null
var _mision_nodo: Node3D = null

var _mat_madera: StandardMaterial3D
var _mat_oscuro: StandardMaterial3D
var _mat_crema: StandardMaterial3D
var _mat_oro: StandardMaterial3D
var _mat_tinta: ShaderMaterial
var _mat_brillo: StandardMaterial3D

var _interactuables: Array[Dictionary] = [] # {nodo, pos_mundo, radio, tipo, data}
var _valvula_rueda: Node3D = null
var _aguja_energia: Node3D = null
var _nivel_energia: float = 0.15
var _engranaje_cabina: Node3D = null
var _lbl_piso_3d: Label3D = null
var _piso_actual: float = 14.0

func configurar(centro: Vector3, pozo_externo: Node3D = null):
	centro_cabina = centro
	_crear_materiales()
	if is_instance_valid(pozo_externo):
		_pozo_nodo = pozo_externo
		for ch in _pozo_nodo.get_children():
			ch.queue_free()
	else:
		_pozo_nodo = Node3D.new()
		_pozo_nodo.name = "PozoElevadorLoop"
		_pozo_nodo.position = centro_cabina
		add_child(_pozo_nodo)
	_pozo_base_y = _pozo_nodo.position.y
	_construir_pozo_continuo()
	_construir_parada_piso()
	_construir_indicador_cabina()

	_mision_nodo = Node3D.new()
	_mision_nodo.name = "MisionEntornoCap3"
	add_child(_mision_nodo)

func _crear_materiales():
	_mat_madera = StandardMaterial3D.new()
	_mat_madera.albedo_color = Color(0.36, 0.24, 0.11)
	_mat_madera.roughness = 0.85

	_mat_oscuro = StandardMaterial3D.new()
	_mat_oscuro.albedo_color = Color(0.08, 0.06, 0.04)
	_mat_oscuro.roughness = 0.88

	_mat_crema = StandardMaterial3D.new()
	_mat_crema.albedo_color = Color(0.88, 0.74, 0.44)
	_mat_crema.roughness = 0.75

	_mat_oro = StandardMaterial3D.new()
	_mat_oro.albedo_color = Color(0.95, 0.76, 0.28)
	_mat_oro.metallic = 0.55
	_mat_oro.roughness = 0.35
	_mat_oro.emission_enabled = true
	_mat_oro.emission = Color(0.75, 0.55, 0.14)
	_mat_oro.emission_energy_multiplier = 0.55

	_mat_brillo = StandardMaterial3D.new()
	_mat_brillo.albedo_color = Color(1.0, 0.84, 0.40)
	_mat_brillo.emission_enabled = true
	_mat_brillo.emission = Color(1.0, 0.78, 0.30)
	_mat_brillo.emission_energy_multiplier = 1.4

	_mat_tinta = ShaderMaterial.new()
	_mat_tinta.shader = SHADER_TINTA

func _caja(padre: Node3D, tam: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = tam
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	padre.add_child(mi)
	return mi

func _construir_pozo_continuo():
	# Vigas del hueco del ascensor visibles a través de la reja (-Z) mientras baja continuamente
	for y_anillo in [-6.0, -3.0, 0.0, 3.0, 6.0, 9.0]:
		_caja(_pozo_nodo, Vector3(6.8, 0.28, 0.35), Vector3(0, y_anillo, -3.8), _mat_madera)
		_caja(_pozo_nodo, Vector3(0.35, 3.0, 0.35), Vector3(-2.6, y_anillo, -3.8), _mat_oscuro)
		_caja(_pozo_nodo, Vector3(0.35, 3.0, 0.35), Vector3(2.6, y_anillo, -3.8), _mat_oscuro)
		_caja(_pozo_nodo, Vector3(5.6, 0.18, 0.18), Vector3(0, y_anillo + 1.5, -5.0), _mat_oscuro)
		# Luces cálidas pasando en el pozo
		_caja(_pozo_nodo, Vector3(0.42, 0.22, 0.18), Vector3(0, y_anillo + 0.8, -4.85), _mat_brillo)

func _construir_parada_piso():
	_parada_nodo = Node3D.new()
	_parada_nodo.name = "ParadaPisoCap3"
	_parada_nodo.position = centro_cabina + Vector3(0, -10.0, -4.6)
	_parada_nodo.visible = false
	add_child(_parada_nodo)

	# Pasillo iluminado frente a la reja del elevador cuando este se detiene
	_caja(_parada_nodo, Vector3(6.4, 0.24, 3.8), Vector3(0, -0.12, 0), _mat_madera)
	_caja(_parada_nodo, Vector3(6.4, 3.6, 0.25), Vector3(0, 1.8, -1.8), _mat_madera)
	_caja(_parada_nodo, Vector3(0.25, 3.6, 3.8), Vector3(-3.1, 1.8, 0), _mat_oscuro)
	_caja(_parada_nodo, Vector3(0.25, 3.6, 3.8), Vector3(3.1, 1.8, 0), _mat_oscuro)
	_caja(_parada_nodo, Vector3(6.4, 0.25, 3.8), Vector3(0, 3.55, 0), _mat_oscuro)

	var luz := OmniLight3D.new()
	luz.position = Vector3(0, 2.8, 0.2)
	luz.light_color = Color(1.0, 0.78, 0.38)
	luz.light_energy = 2.6
	luz.omni_range = 8.0
	_parada_nodo.add_child(luz)

func _construir_indicador_cabina():
	# Panel interior de piso y engranaje giratorio encima de la puerta para ver el descenso y paradas dentro de la cabina
	var panel := Node3D.new()
	panel.name = "IndicadorElevadorCabina"
	panel.position = centro_cabina + Vector3(0.0, 2.02, -2.32)
	add_child(panel)

	_caja(panel, Vector3(1.10, 0.44, 0.10), Vector3.ZERO, _mat_oscuro)
	_lbl_piso_3d = Label3D.new()
	_lbl_piso_3d.text = "BAJANDO • PISO 14"
	_lbl_piso_3d.font_size = 36
	_lbl_piso_3d.modulate = Color(1.0, 0.82, 0.36)
	_lbl_piso_3d.outline_modulate = Color(0.05, 0.03, 0.02)
	_lbl_piso_3d.outline_size = 8
	_lbl_piso_3d.position = Vector3(-0.08, 0.0, 0.07)
	panel.add_child(_lbl_piso_3d)

	_engranaje_cabina = Node3D.new()
	_engranaje_cabina.position = Vector3(0.42, 0.0, 0.08)
	panel.add_child(_engranaje_cabina)
	_caja(_engranaje_cabina, Vector3(0.20, 0.05, 0.04), Vector3.ZERO, _mat_oro)
	_caja(_engranaje_cabina, Vector3(0.05, 0.20, 0.04), Vector3.ZERO, _mat_oro)

func _process(delta: float):
	velocidad_actual = move_toward(velocidad_actual, velocidad_objetivo if bajando else 0.0, delta * 5.0)
	if is_instance_valid(_pozo_nodo) and velocidad_actual > 0.01:
		_loop_offset += delta * velocidad_actual
		if _loop_offset >= 6.0:
			_loop_offset -= 6.0
		_pozo_nodo.position.y = _pozo_base_y + _loop_offset - 3.0
		_piso_actual -= delta * 0.35
		if _piso_actual < 1.0:
			_piso_actual = 14.0
		if is_instance_valid(_engranaje_cabina):
			_engranaje_cabina.rotation.z -= delta * velocidad_actual * 1.4
		if is_instance_valid(_lbl_piso_3d):
			_lbl_piso_3d.text = "BAJANDO • PISO %d" % int(ceil(_piso_actual))
	elif is_instance_valid(_lbl_piso_3d):
		_lbl_piso_3d.text = "PARADA • PISO %d" % int(ceil(_piso_actual))

func detener_en_piso():
	velocidad_objetivo = 0.0
	if is_instance_valid(_parada_nodo):
		_parada_nodo.visible = true
		_parada_nodo.position = centro_cabina + Vector3(0, -5.5, -4.6)
		var tw := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(_parada_nodo, "position:y", centro_cabina.y, 1.05)
		await tw.finished

func reanudar_descenso():
	if is_instance_valid(_parada_nodo) and _parada_nodo.visible:
		var tw := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(_parada_nodo, "position:y", centro_cabina.y + 6.5, 0.90)
		await tw.finished
		_parada_nodo.visible = false
	velocidad_objetivo = 3.2

func limpiar_mision():
	_interactuables.clear()
	_valvula_rueda = null
	_aguja_energia = null
	if is_instance_valid(_mision_nodo):
		for c in _mision_nodo.get_children():
			c.queue_free()

func preparar_mision_entorno(tipo_mision: int):
	limpiar_mision()
	match tipo_mision:
		1:
			# Misión 1: 5 tuercas/engranajes 3D visibles dentro de la cabina (sobre la mesa y bordes)
			var puntos := [
				centro_cabina + Vector3(-0.95, 1.08, -0.75),
				centro_cabina + Vector3( 0.95, 1.08, -0.75),
				centro_cabina + Vector3( 0.00, 1.08, -1.05),
				centro_cabina + Vector3(-1.35, 1.45, -1.85),
				centro_cabina + Vector3( 1.35, 1.45, -1.85),
			]
			for idx in range(puntos.size()):
				var tuerca := _crear_tuerca_3d()
				tuerca.position = puntos[idx]
				_mision_nodo.add_child(tuerca)
				var tw := tuerca.create_tween().set_loops()
				tw.tween_property(tuerca, "rotation:y", TAU, 2.2).as_relative()
				_interactuables.append({"nodo": tuerca, "pos": puntos[idx], "radio": 0.42, "tipo": "TUERCA", "hecho": false})

		2:
			# Misión 2: Válvula de energía + medidor con aguja en la pared derecha/frente de la cabina
			var caja_elec := Node3D.new()
			var p_caja := centro_cabina + Vector3(1.15, 1.45, -1.95)
			caja_elec.position = p_caja
			caja_elec.rotation_degrees = Vector3(0, -32, 0)
			_mision_nodo.add_child(caja_elec)

			_caja(caja_elec, Vector3(0.68, 0.85, 0.16), Vector3.ZERO, _mat_oscuro)
			_caja(caja_elec, Vector3(0.54, 0.30, 0.04), Vector3(0, 0.20, 0.09), _mat_crema)
			# Zona objetivo verde/dorada en el centro del medidor
			var mat_ok := StandardMaterial3D.new()
			mat_ok.albedo_color = Color(0.35, 0.88, 0.32)
			mat_ok.emission_enabled = true
			mat_ok.emission = Color(0.25, 0.85, 0.22)
			_caja(caja_elec, Vector3(0.16, 0.24, 0.05), Vector3(0, 0.20, 0.10), mat_ok)

			_aguja_energia = Node3D.new()
			_aguja_energia.position = Vector3(-0.20, 0.20, 0.12)
			caja_elec.add_child(_aguja_energia)
			_caja(_aguja_energia, Vector3(0.04, 0.24, 0.03), Vector3.ZERO, _mat_brillo)

			# Rueda de válvula debajo del medidor
			_valvula_rueda = _crear_valvula_3d()
			_valvula_rueda.position = Vector3(0, -0.20, 0.14)
			caja_elec.add_child(_valvula_rueda)
			_nivel_energia = 0.12
			_interactuables.append({"nodo": _valvula_rueda, "pos": _valvula_rueda.global_position if _valvula_rueda.is_inside_tree() else (p_caja + Vector3(0, -0.20, 0.14)), "radio": 0.48, "tipo": "VALVULA", "hecho": false})

		3:
			# Misión 3: 5 manchas de tinta 3D que se extraen haciendo clic (jeringa)
			var pts_t := [
				centro_cabina + Vector3(-1.10, 0.98, -0.95),
				centro_cabina + Vector3( 1.05, 0.98, -0.85),
				centro_cabina + Vector3( 0.00, 0.98, -1.35),
				centro_cabina + Vector3(-1.45, 1.35, -1.85),
				centro_cabina + Vector3( 1.35, 1.35, -1.85),
			]
			for idx in range(pts_t.size()):
				var mancha := MeshInstance3D.new()
				var sm := SphereMesh.new()
				sm.radius = 0.19
				sm.height = 0.14
				mancha.mesh = sm
				mancha.position = pts_t[idx]
				mancha.material_override = _mat_tinta
				_mision_nodo.add_child(mancha)
				_interactuables.append({"nodo": mancha, "pos": pts_t[idx], "radio": 0.42, "tipo": "TINTA", "hecho": false})

		4:
			# Misión 4 (Doble Riesgo): 4 Cartones de Bendy visibles dentro de la cabina frente a la puerta
			var pts_c := [
				centro_cabina + Vector3(-1.50, 0.05, -1.85),
				centro_cabina + Vector3(-0.55, 0.05, -2.10),
				centro_cabina + Vector3( 0.55, 0.05, -2.10),
				centro_cabina + Vector3( 1.50, 0.05, -1.85),
			]
			for idx in range(pts_c.size()):
				var carton := _crear_carton_bendy_3d()
				carton.position = pts_c[idx]
				_mision_nodo.add_child(carton)
				_interactuables.append({"nodo": carton, "pos": pts_c[idx] + Vector3(0, 0.85, 0), "radio": 0.58, "tipo": "CARTON", "hecho": false})

func actualizar_valvula(delta: float) -> bool:
	if not is_instance_valid(_aguja_energia):
		return false
	# La energía cae suavemente si no se gira la válvula
	_nivel_energia = maxf(0.05, _nivel_energia - delta * 0.14)
	_aguja_energia.position.x = lerpf(-0.22, 0.22, clampf(_nivel_energia, 0.0, 1.0))
	return _nivel_energia >= 0.43 and _nivel_energia <= 0.62

func intentar_clic_3d(camara: Camera3D, mouse_pos: Vector2) -> Dictionary:
	if not camara or _interactuables.is_empty():
		return {"hit": false}
	var ray_orig := camara.project_ray_origin(mouse_pos)
	var ray_dir := camara.project_ray_normal(mouse_pos)

	var mejor_idx := -1
	var mejor_dist := 999.0
	for i in range(_interactuables.size()):
		var item := _interactuables[i]
		if item["hecho"]:
			continue
		var nd := item["nodo"] as Node3D
		if not is_instance_valid(nd):
			continue
		var center := nd.global_position
		if item["tipo"] == "CARTON":
			center += Vector3(0, 0.85, 0)
		var closest := Geometry3D.get_closest_point_to_segment_uncapped(center, ray_orig, ray_orig + ray_dir * 15.0)
		var d := center.distance_to(closest)
		if d <= float(item["radio"]) and ray_orig.distance_to(center) < mejor_dist:
			mejor_dist = ray_orig.distance_to(center)
			mejor_idx = i

	if mejor_idx < 0:
		return {"hit": false}

	var elegido := _interactuables[mejor_idx]
	var tipo: String = elegido["tipo"]
	var nd_e := elegido["nodo"] as Node3D

	if tipo == "VALVULA":
		_nivel_energia = clampf(_nivel_energia + 0.15, 0.0, 0.95)
		if is_instance_valid(_valvula_rueda):
			var tw_v := _valvula_rueda.create_tween()
			tw_v.tween_property(_valvula_rueda, "rotation:z", _valvula_rueda.rotation.z - 0.9, 0.16)
		var ok := (_nivel_energia >= 0.43 and _nivel_energia <= 0.62)
		return {"hit": true, "tipo": tipo, "completada": ok}

	elegido["hecho"] = true
	if tipo == "TUERCA":
		var tw_t := nd_e.create_tween().set_parallel(true)
		tw_t.tween_property(nd_e, "position:y", nd_e.position.y + 0.45, 0.22)
		tw_t.tween_property(nd_e, "scale", Vector3(0.01, 0.01, 0.01), 0.22)
		tw_t.finished.connect(nd_e.queue_free)
	elif tipo == "TINTA":
		_animar_jeringa_y_succionar(nd_e)
	elif tipo == "CARTON":
		_animar_hacha_y_romper(nd_e)

	var restantes := 0
	for it in _interactuables:
		if not it["hecho"]:
			restantes += 1
	return {"hit": true, "tipo": tipo, "completada": (restantes == 0), "restantes": restantes}

func _animar_jeringa_y_succionar(mancha: Node3D):
	var jer := Node3D.new()
	jer.position = mancha.position + Vector3(0.18, 0.45, 0.22)
	jer.rotation_degrees = Vector3(38, 0, -25)
	_mision_nodo.add_child(jer)
	_caja(jer, Vector3(0.06, 0.34, 0.06), Vector3.ZERO, _mat_crema)
	_caja(jer, Vector3(0.02, 0.18, 0.02), Vector3(0, -0.24, 0), _mat_oscuro)
	var tw := jer.create_tween().set_parallel(true)
	tw.tween_property(jer, "position", mancha.position + Vector3(0, 0.22, 0), 0.16)
	tw.tween_property(mancha, "scale", Vector3(0.01, 0.01, 0.01), 0.24).set_delay(0.10)
	tw.finished.connect(func():
		if is_instance_valid(mancha): mancha.queue_free()
		if is_instance_valid(jer): jer.queue_free()
	)

func _animar_hacha_y_romper(carton: Node3D):
	var hacha := Node3D.new()
	hacha.position = carton.position + Vector3(0.45, 1.35, 0.35)
	_mision_nodo.add_child(hacha)
	_caja(hacha, Vector3(0.06, 0.65, 0.06), Vector3(0, -0.25, 0), _mat_madera)
	_caja(hacha, Vector3(0.28, 0.18, 0.05), Vector3(-0.12, 0.02, 0), _mat_crema)
	var tw_h := hacha.create_tween()
	tw_h.tween_property(hacha, "rotation_degrees:z", 78.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw_h.finished.connect(func():
		if is_instance_valid(hacha): hacha.queue_free()
		if is_instance_valid(carton):
			var tw_c := carton.create_tween().set_parallel(true)
			tw_c.tween_property(carton, "rotation_degrees:x", -85.0, 0.25)
			tw_c.tween_property(carton, "scale", Vector3(0.02, 0.02, 0.02), 0.28).set_delay(0.12)
			tw_c.finished.connect(carton.queue_free)
	)

func _crear_tuerca_3d() -> Node3D:
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.14
	cm.bottom_radius = 0.14
	cm.height = 0.07
	cm.radial_segments = 6
	mi.mesh = cm
	mi.material_override = _mat_oro
	n.add_child(mi)
	return n

func _crear_valvula_3d() -> Node3D:
	var n := Node3D.new()
	_caja(n, Vector3(0.42, 0.07, 0.07), Vector3.ZERO, _mat_oro)
	_caja(n, Vector3(0.07, 0.42, 0.07), Vector3.ZERO, _mat_oro)
	_caja(n, Vector3(0.14, 0.14, 0.10), Vector3.ZERO, _mat_crema)
	return n

func _crear_carton_bendy_3d() -> Node3D:
	var n := Node3D.new()
	# Base y silueta de cartón de Bendy
	_caja(n, Vector3(0.65, 0.06, 0.45), Vector3(0, 0.03, 0), _mat_madera)
	_caja(n, Vector3(0.62, 1.35, 0.06), Vector3(0, 0.72, 0), _mat_crema)
	# Orejas características de Bendy arriba
	_caja(n, Vector3(0.18, 0.28, 0.07), Vector3(-0.20, 1.50, 0), _mat_oscuro)
	_caja(n, Vector3(0.18, 0.28, 0.07), Vector3( 0.20, 1.50, 0), _mat_oscuro)
	# Cara dibujada simple
	_caja(n, Vector3(0.44, 0.44, 0.08), Vector3(0, 1.15, 0.01), _mat_oscuro)
	_caja(n, Vector3(0.36, 0.24, 0.09), Vector3(0, 1.12, 0.02), _mat_crema)
	return n
