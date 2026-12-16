extends Node3D

# Escenario multi-capítulo inspirado en Bendy and the Ink Machine (Capítulos 1 al 5).
# Estética sepia / tinta negra estilo Joey Drew Studios, con transiciones cinemáticas entre capítulos.

const PAL_SEPIA := Color(0.68, 0.50, 0.24)
const PAL_MADERA := Color(0.36, 0.24, 0.11)
const PAL_OSCURO := Color(0.14, 0.09, 0.05)
const PAL_TINTA := Color(0.03, 0.02, 0.03)
const PAL_CREMA := Color(0.84, 0.68, 0.36)

var _cap_containers: Dictionary = {} # 1..5 -> Node3D
var _suelo_cap1: MeshInstance3D = null
var _tinta_cap1: MeshInstance3D = null
var _puerta_cap2: Node3D = null
var _elevador_cap3: Node3D = null
var _palancas_cap4: Array[Node3D] = []
var _carrito_cap4: Node3D = null
var _beast_bendy_cap5: Node3D = null

var _mat_madera: StandardMaterial3D = null
var _mat_pared: StandardMaterial3D = null
var _mat_oscuro: StandardMaterial3D = null
var _mat_tinta: StandardMaterial3D = null
var _mat_crema: StandardMaterial3D = null
var _mat_metal: StandardMaterial3D = null
var _mat_luz_calida: StandardMaterial3D = null

func _ready():
	_crear_materiales_sepia()
	_construir_cap1_fabrica()
	_construir_cap2_musica()
	_construir_cap3_elevador()
	_construir_cap4_bendy_land()
	_construir_cap5_maquina()
	activar_capitulo(1)

func _crear_materiales_sepia():
	_mat_madera = StandardMaterial3D.new()
	_mat_madera.albedo_color = PAL_MADERA
	_mat_madera.roughness = 0.85

	_mat_pared = StandardMaterial3D.new()
	_mat_pared.albedo_color = PAL_SEPIA
	_mat_pared.roughness = 0.88

	_mat_oscuro = StandardMaterial3D.new()
	_mat_oscuro.albedo_color = PAL_OSCURO
	_mat_oscuro.roughness = 0.78

	_mat_tinta = StandardMaterial3D.new()
	_mat_tinta.albedo_color = PAL_TINTA
	_mat_tinta.roughness = 0.14
	_mat_tinta.metallic = 0.18

	_mat_crema = StandardMaterial3D.new()
	_mat_crema.albedo_color = PAL_CREMA
	_mat_crema.roughness = 0.72

	_mat_metal = StandardMaterial3D.new()
	_mat_metal.albedo_color = Color(0.28, 0.22, 0.14)
	_mat_metal.metallic = 0.65
	_mat_metal.roughness = 0.48

	_mat_luz_calida = StandardMaterial3D.new()
	_mat_luz_calida.albedo_color = Color(1.0, 0.78, 0.35)
	_mat_luz_calida.emission_enabled = true
	_mat_luz_calida.emission = Color(1.0, 0.72, 0.25) * 1.8

func _caja(padre: Node3D, tam: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = tam
	mi.mesh = bm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	padre.add_child(mi)
	return mi

func _crear_recorte_bendy(padre: Node3D, pos: Vector3, rot_y: float = 0.0) -> Node3D:
	var r := Node3D.new()
	r.position = pos
	r.rotation.y = rot_y
	padre.add_child(r)
	# Cuerpo y cabeza estilo cartón Bendy
	_caja(r, Vector3(0.46, 0.75, 0.05), Vector3(0, 0.38, 0), _mat_tinta)
	_caja(r, Vector3(0.56, 0.52, 0.06), Vector3(0, 1.02, 0), _mat_tinta)
	# Orejas/cuernos
	_caja(r, Vector3(0.20, 0.26, 0.06), Vector3(-0.22, 1.34, 0), _mat_tinta, Vector3(0, 0, 22))
	_caja(r, Vector3(0.20, 0.26, 0.06), Vector3(0.22, 1.34, 0), _mat_tinta, Vector3(0, 0, -22))
	# Cara crema + sonrisa
	_caja(r, Vector3(0.42, 0.34, 0.07), Vector3(0, 0.98, 0.01), _mat_crema)
	_caja(r, Vector3(0.30, 0.09, 0.08), Vector3(0, 0.90, 0.02), _mat_tinta)
	return r

func _crear_letrero_3d(padre: Node3D, texto: String, pos: Vector3, rot_y: float = 0.0, tam_fuente: int = 38):
	_caja(padre, Vector3(3.2, 0.72, 0.12), pos, _mat_oscuro, Vector3(0, rad_to_deg(rot_y), 0))
	var lbl := Label3D.new()
	lbl.text = texto
	lbl.font_size = tam_fuente
	lbl.modulate = PAL_CREMA
	lbl.outline_modulate = Color.BLACK
	lbl.outline_size = 8
	lbl.position = pos + Vector3(sin(rot_y) * 0.08, 0.0, cos(rot_y) * 0.08)
	lbl.rotation.y = rot_y
	padre.add_child(lbl)

func _construir_habitacion_base(padre: Node3D, con_suelo_rompible: bool = false):
	if not con_suelo_rompible:
		_caja(padre, Vector3(13.0, 0.2, 13.0), Vector3(0, -0.1, 0), _mat_madera)
	# Paredes sepia con vigas de madera oscura
	var paredes := [
		[Vector3(13.0, 5.2, 0.25), Vector3(0, 2.5, -6.4)],
		[Vector3(13.0, 5.2, 0.25), Vector3(0, 2.5, 6.4)],
		[Vector3(0.25, 5.2, 13.0), Vector3(-6.4, 2.5, 0)],
		[Vector3(0.25, 5.2, 13.0), Vector3(6.4, 2.5, 0)],
	]
	for p in paredes:
		_caja(padre, p[0], p[1], _mat_pared)
	# Techo
	_caja(padre, Vector3(13.0, 0.25, 13.0), Vector3(0, 5.1, 0), _mat_oscuro)
	# Columnas estilizadas con bordes negros en las esquinas
	for sx in [-5.8, 0.0, 5.8]:
		for sz in [-5.8, 5.8]:
			if sx == 0.0: continue
			_caja(padre, Vector3(0.32, 5.0, 0.32), Vector3(sx, 2.5, sz), _mat_oscuro)

func _construir_cap1_fabrica():
	var c := Node3D.new()
	c.name = "Capitulo1_Fabrica"
	add_child(c)
	_cap_containers[1] = c
	_construir_habitacion_base(c, true)

	# Suelo rompible bajo la mesa y suelo exterior
	_suelo_cap1 = _caja(c, Vector3(13.0, 0.2, 13.0), Vector3(0, -0.1, 0), _mat_madera)
	# Plano de tinta creciente en el suelo
	_tinta_cap1 = _caja(c, Vector3(12.6, 0.05, 12.6), Vector3(0, -0.15, 0), _mat_tinta)

	_crear_letrero_3d(c, "JOEY DREW STUDIOS", Vector3(0, 3.25, -6.15), 0.0, 42)
	_crear_recorte_bendy(c, Vector3(-3.6, 0.0, -4.6), 0.45)
	_crear_recorte_bendy(c, Vector3(3.8, 0.0, -4.4), -0.45)

	# Tuberías de tinta
	for x in [-4.5, 4.5]:
		var tubo := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.16
		cm.bottom_radius = 0.16
		cm.height = 5.0
		tubo.mesh = cm
		tubo.position = Vector3(x, 2.5, -5.8)
		tubo.material_override = _mat_oscuro
		c.add_child(tubo)

func _construir_cap2_musica():
	var c := Node3D.new()
	c.name = "Capitulo2_Musica"
	add_child(c)
	_cap_containers[2] = c
	_construir_habitacion_base(c, false)

	_crear_letrero_3d(c, "MUSIC DEPARTMENT", Vector3(0, 3.4, -6.15), 0.0, 38)
	# Interruptores de luz en las paredes laterales
	for sx in [-6.1, 6.1]:
		_caja(c, Vector3(0.18, 0.55, 0.35), Vector3(sx, 1.8, -1.5), _mat_oscuro)
		_caja(c, Vector3(0.22, 0.16, 0.16), Vector3(sx, 1.85, -1.5), _mat_luz_calida)

	# Órgano / consola musical al costado
	_caja(c, Vector3(2.2, 1.3, 0.9), Vector3(-4.4, 0.65, -3.5), _mat_oscuro, Vector3(0, 25, 0))
	_caja(c, Vector3(1.8, 0.14, 0.45), Vector3(-4.2, 1.25, -3.2), _mat_crema, Vector3(0, 25, 0))

	# Puerta de Boris al fondo (para la transición al Cap 3)
	_puerta_cap2 = Node3D.new()
	_puerta_cap2.position = Vector3(1.0, 0.0, -6.2)
	c.add_child(_puerta_cap2)
	_caja(_puerta_cap2, Vector3(1.4, 2.8, 0.18), Vector3(-0.7, 1.4, 0), _mat_oscuro)
	_caja(_puerta_cap2, Vector3(0.14, 0.22, 0.26), Vector3(-1.15, 1.35, 0.06), _mat_crema)

func _construir_cap3_elevador():
	var c := Node3D.new()
	c.name = "Capitulo3_Elevador"
	add_child(c)
	_cap_containers[3] = c

	# Jaula del elevador de Alice Angel
	_elevador_cap3 = Node3D.new()
	c.add_child(_elevador_cap3)
	_caja(_elevador_cap3, Vector3(6.8, 0.22, 6.8), Vector3(0, -0.11, 0), _mat_metal)
	_caja(_elevador_cap3, Vector3(6.8, 0.22, 6.8), Vector3(0, 4.2, 0), _mat_metal)
	for sx in [-3.2, 3.2]:
		for sz in [-3.2, 3.2]:
			_caja(_elevador_cap3, Vector3(0.22, 4.2, 0.22), Vector3(sx, 2.1, sz), _mat_metal)
	# Barrotes laterales
	for i in range(-2, 3):
		_caja(_elevador_cap3, Vector3(0.08, 4.0, 0.08), Vector3(float(i) * 1.1, 2.0, -3.25), _mat_oscuro)
		_caja(_elevador_cap3, Vector3(0.08, 4.0, 0.08), Vector3(-3.25, 2.0, float(i) * 1.1), _mat_oscuro)
		_caja(_elevador_cap3, Vector3(0.08, 4.0, 0.08), Vector3(3.25, 2.0, float(i) * 1.1), _mat_oscuro)

	_crear_letrero_3d(_elevador_cap3, "ALICE ANGEL - LEVEL S", Vector3(0, 3.3, -3.1), 0.0, 30)
	# Fondo de pozo oscuro alrededor
	_caja(c, Vector3(22.0, 0.2, 22.0), Vector3(0, -8.0, 0), _mat_tinta)

func _construir_cap4_bendy_land():
	var c := Node3D.new()
	c.name = "Capitulo4_BendyLand"
	add_child(c)
	_cap_containers[4] = c
	_construir_habitacion_base(c, false)

	_crear_letrero_3d(c, "BENDY LAND", Vector3(0, 3.5, -6.15), 0.0, 46)
	# 4 Palancas físicas que se activan al usar objetos
	_palancas_cap4.clear()
	for i in range(4):
		var p_nodo := Node3D.new()
		p_nodo.position = Vector3(-2.4 + float(i) * 1.6, 1.5, -5.8)
		c.add_child(p_nodo)
		_caja(p_nodo, Vector3(0.55, 0.75, 0.20), Vector3.ZERO, _mat_metal)
		var brazo := Node3D.new()
		brazo.name = "BrazoPalanca"
		p_nodo.add_child(brazo)
		_caja(brazo, Vector3(0.09, 0.65, 0.09), Vector3(0, 0.28, 0.14), _mat_crema)
		_caja(brazo, Vector3(0.22, 0.16, 0.16), Vector3(0, 0.58, 0.14), _mat_luz_calida)
		brazo.rotation_degrees.x = -38.0
		_palancas_cap4.append(p_nodo)

	# Carrito de Bendy Land esperando a un costado
	_carrito_cap4 = Node3D.new()
	_carrito_cap4.position = Vector3(3.8, 0.45, -3.6)
	c.add_child(_carrito_cap4)
	_caja(_carrito_cap4, Vector3(1.6, 0.85, 2.4), Vector3.ZERO, _mat_oscuro)
	_caja(_carrito_cap4, Vector3(1.68, 0.18, 2.48), Vector3(0, 0.35, 0), _mat_crema)

func _construir_cap5_maquina():
	var c := Node3D.new()
	c.name = "Capitulo5_MaquinaTinta"
	add_child(c)
	# Pasarela oscura rodeada de tinta infinita
	_caja(c, Vector3(28.0, 0.2, 28.0), Vector3(0, -1.2, 0), _mat_tinta)
	_caja(c, Vector3(8.5, 0.25, 8.5), Vector3(0, -0.12, 0), _mat_oscuro)
	_crear_letrero_3d(c, "THE INK MACHINE", Vector3(0, 3.6, -5.8), 0.0, 42)

	# Silueta de Beast Bendy al fondo
	_beast_bendy_cap5 = Node3D.new()
	_beast_bendy_cap5.position = Vector3(0, 0.0, -4.6)
	c.add_child(_beast_bendy_cap5)
	_caja(_beast_bendy_cap5, Vector3(1.9, 2.6, 1.2), Vector3(0, 1.4, 0), _mat_tinta)
	_caja(_beast_bendy_cap5, Vector3(1.1, 1.0, 1.0), Vector3(0, 3.0, 0.2), _mat_tinta)
	_caja(_beast_bendy_cap5, Vector3(0.45, 0.85, 0.25), Vector3(-0.65, 3.8, 0.2), _mat_tinta, Vector3(0, 0, 28))
	_caja(_beast_bendy_cap5, Vector3(0.45, 0.85, 0.25), Vector3(0.65, 3.8, 0.2), _mat_tinta, Vector3(0, 0, -28))
	# Gran sonrisa crema
	_caja(_beast_bendy_cap5, Vector3(0.75, 0.24, 0.15), Vector3(0, 2.85, 0.72), _mat_crema)
	# Brazos enormes
	_caja(_beast_bendy_cap5, Vector3(0.55, 2.2, 0.55), Vector3(-1.35, 1.6, 0.35), _mat_tinta, Vector3(-25, 0, 18))
	_caja(_beast_bendy_cap5, Vector3(0.55, 2.2, 0.55), Vector3(1.35, 1.6, 0.35), _mat_tinta, Vector3(-25, 0, -18))

func activar_capitulo(cap: int):
	for k in _cap_containers.keys():
		var nodo: Node3D = _cap_containers[k]
		if is_instance_valid(nodo):
			nodo.visible = (int(k) == cap)
	# Restaurar estado de objetos móviles del capítulo
	if cap == 1:
		if is_instance_valid(_suelo_cap1):
			_suelo_cap1.position = Vector3(0, -0.1, 0)
			_suelo_cap1.rotation = Vector3.ZERO
		if is_instance_valid(_tinta_cap1):
			_tinta_cap1.position = Vector3(0, -0.15, 0)
	elif cap == 2:
		if is_instance_valid(_puerta_cap2):
			_puerta_cap2.rotation.y = 0.0
	elif cap == 3:
		if is_instance_valid(_elevador_cap3):
			_elevador_cap3.position = Vector3.ZERO
			_elevador_cap3.rotation = Vector3.ZERO
	elif cap == 4:
		actualizar_palancas_cap4(0)
		if is_instance_valid(_carrito_cap4):
			_carrito_cap4.position = Vector3(3.8, 0.45, -3.6)

func actualizar_palancas_cap4(activas: int):
	for i in range(_palancas_cap4.size()):
		var b := _palancas_cap4[i].get_node_or_null("BrazoPalanca") as Node3D
		if b:
			var tw := create_tween()
			tw.tween_property(b, "rotation_degrees:x", 42.0 if i < activas else -38.0, 0.35).set_trans(Tween.TRANS_BACK)

func transicion_cap1_a_2(camara: Camera3D, mesa: Node3D, avatares: Array, fade_rect: ColorRect):
	# 1. Tinta sube por los alrededores cubriendo el suelo
	if is_instance_valid(_tinta_cap1):
		var tw_t := create_tween()
		tw_t.tween_property(_tinta_cap1, "position:y", 0.28, 1.35).set_trans(Tween.TRANS_SINE)
		await tw_t.finished

	# 2. El suelo se rompe bajo la mesa y los jugadores caen viendo hacia arriba con shake
	var pos_cam_orig := camara.position
	var tw_fall := create_tween().set_parallel(true)
	if is_instance_valid(_suelo_cap1):
		tw_fall.tween_property(_suelo_cap1, "position:y", -7.5, 1.45).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
		tw_fall.tween_property(_suelo_cap1, "rotation:x", 0.32, 1.45)
	if is_instance_valid(mesa):
		tw_fall.tween_property(mesa, "position:y", -7.5, 1.45).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	for av in avatares:
		if is_instance_valid(av):
			tw_fall.tween_property(av, "position:y", -7.5, 1.45).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)

	tw_fall.tween_method(func(t: float):
		var shake := Vector3(randf_range(-0.08, 0.08), randf_range(-0.08, 0.08), 0.0)
		camara.position = pos_cam_orig + Vector3(0, lerpf(0.0, -6.5, t * t), 0) + shake
		camara.rotation = Vector3(lerpf(-0.25, 1.25, t), camara.rotation.y, 0.0)
	, 0.0, 1.0, 1.45)
	tw_fall.tween_property(fade_rect, "color:a", 1.0, 1.10).set_delay(0.55)
	await tw_fall.finished

	if is_instance_valid(mesa):
		mesa.position.y = 0.0
	activar_capitulo(2)
	await get_tree().create_timer(0.55).timeout

func transicion_cap2_a_3(camara: Camera3D, avatares: Array, fade_rect: ColorRect):
	# Boris/silueta abre la puerta y los jugadores bajan de la mesa hacia ella
	if is_instance_valid(_puerta_cap2):
		var tw_p := create_tween()
		tw_p.tween_property(_puerta_cap2, "rotation:y", -1.45, 0.65).set_trans(Tween.TRANS_SINE)
		await tw_p.finished

	var tw_walk := create_tween().set_parallel(true)
	for av in avatares:
		if is_instance_valid(av) and av.visible:
			if av.has_method("establecer_sentado"):
				av.establecer_sentado(false)
			tw_walk.tween_property(av, "position", Vector3(randf_range(-0.5, 0.5), 0.0, -5.8), 1.4).set_trans(Tween.TRANS_SINE)
	tw_walk.tween_property(camara, "position", Vector3(0.0, 1.35, -3.6), 1.4).set_trans(Tween.TRANS_SINE)
	tw_walk.tween_property(fade_rect, "color:a", 1.0, 0.85).set_delay(0.75)
	await tw_walk.finished

	activar_capitulo(3)
	await get_tree().create_timer(0.55).timeout

func transicion_cap3_a_4(camara: Camera3D, fade_rect: ColorRect):
	# Elevador se descarrila y cae al piso S
	var pos_cam_orig := camara.position
	var tw := create_tween().set_parallel(true)
	if is_instance_valid(_elevador_cap3):
		tw.tween_property(_elevador_cap3, "position:y", -8.0, 1.4).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
		tw.tween_property(_elevador_cap3, "rotation:z", 0.14, 1.4)
	tw.tween_method(func(t: float):
		var shake := Vector3(randf_range(-0.12, 0.12), randf_range(-0.12, 0.12), 0.0)
		camara.position = pos_cam_orig + Vector3(0, lerpf(0.0, -7.2, t * t), 0) + shake
	, 0.0, 1.0, 1.4)
	tw.tween_property(fade_rect, "color:a", 1.0, 0.90).set_delay(0.65)
	await tw.finished

	activar_capitulo(4)
	await get_tree().create_timer(0.55).timeout

func transicion_cap4_a_5(camara: Camera3D, avatares: Array, fade_rect: ColorRect):
	var tw := create_tween().set_parallel(true)
	for av in avatares:
		if is_instance_valid(av) and av.visible:
			tw.tween_property(av, "position", Vector3(3.8, 0.65, -3.6), 0.75)
	if is_instance_valid(_carrito_cap4):
		tw.tween_property(_carrito_cap4, "position", Vector3(3.8, 0.45, 5.5), 1.4).set_delay(0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(camara, "position", Vector3(2.2, 1.65, 2.2), 1.4).set_delay(0.5)
	tw.tween_property(fade_rect, "color:a", 1.0, 0.85).set_delay(1.1)
	await tw.finished

	activar_capitulo(5)
	await get_tree().create_timer(0.55).timeout
