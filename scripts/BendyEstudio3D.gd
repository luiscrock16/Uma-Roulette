extends Node3D

# Escenario multi-capítulo de Bendy and the Ink Machine (Capítulos 1 al 5)
# Integra los modelos adaptados cap1.glb .. cap5.glb en sus posiciones de juego,
# aplica iluminación sepia atmosférica, tinta creciente y el descenso en bucle del elevador en Cap 3.

const ESCENAS_CAPS := {
	1: "res://escenas/bendy_cap1.tscn",
	2: "res://escenas/bendy_cap2.tscn",
	3: "res://escenas/bendy_cap3.tscn",
	4: "res://escenas/bendy_cap4.tscn",
	5: "res://escenas/bendy_cap5.tscn",
}

const PAL_MADERA := Color(0.32, 0.21, 0.09)
const PAL_OSCURO := Color(0.14, 0.09, 0.05)
const PAL_TINTA := Color(0.03, 0.02, 0.03)
const PAL_CREMA := Color(0.86, 0.70, 0.36)

var _cap_containers: Dictionary = {} # 1..5 -> Node3D
var _cap_nodos_editor: Dictionary = {} # 1..5 -> BendyCapX
var _suelo_cap1: MeshInstance3D = null
var _tinta_cap1: MeshInstance3D = null
var _puerta_cap2: Node3D = null
var _pozo_cap3: Node3D = null
var _elevador_cabina_cap3: Node3D = null
var _palancas_cap4: Array[Node3D] = []
var _carrito_cap4: Node3D = null
var _beast_bendy_cap5: Node3D = null

var _cap_activo: int = 1
var _elevador_bajando: bool = false
var _elevador_offset: float = 0.0

var _mat_madera: StandardMaterial3D = null
var _mat_oscuro: StandardMaterial3D = null
var _mat_tinta: StandardMaterial3D = null
var _mat_crema: StandardMaterial3D = null
var _mat_metal: StandardMaterial3D = null
var _mat_luz_calida: StandardMaterial3D = null

func _ready():
	_crear_materiales_sepia()
	for cap in range(1, 6):
		_construir_capitulo(cap)
	activar_capitulo(1)

func _crear_materiales_sepia():
	_mat_madera = StandardMaterial3D.new()
	_mat_madera.albedo_color = PAL_MADERA
	_mat_madera.roughness = 0.86

	_mat_oscuro = StandardMaterial3D.new()
	_mat_oscuro.albedo_color = PAL_OSCURO
	_mat_oscuro.roughness = 0.80

	_mat_tinta = StandardMaterial3D.new()
	_mat_tinta.albedo_color = PAL_TINTA
	_mat_tinta.roughness = 0.14
	_mat_tinta.metallic = 0.16

	_mat_crema = StandardMaterial3D.new()
	_mat_crema.albedo_color = PAL_CREMA
	_mat_crema.roughness = 0.72

	_mat_metal = StandardMaterial3D.new()
	_mat_metal.albedo_color = Color(0.28, 0.22, 0.14)
	_mat_metal.metallic = 0.60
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

func _instanciar_glb_centrado(ruta: String, padre: Node3D, limpiar_emision_blanca: bool = false, escala: float = 1.0, offset: Vector3 = Vector3.ZERO) -> Node3D:
	if not ResourceLoader.exists(ruta):
		return null
	var esc := load(ruta) as PackedScene
	if not esc:
		return null
	var inst := esc.instantiate()
	padre.add_child(inst)

	# Calcular centro de bounding box de todas las mallas para centrar en (0, 0, 0)
	var mins := Vector3(1e9, 1e9, 1e9)
	var maxs := Vector3(-1e9, -1e9, -1e9)
	var hay := false
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if not mi or not mi.mesh:
			continue
		if limpiar_emision_blanca:
			for s in range(mi.mesh.get_surface_count()):
				var mat := mi.get_active_material(s)
				if mat is StandardMaterial3D:
					var sm := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					if sm.emission_enabled and sm.emission.r > 0.7 and sm.emission.g > 0.7 and sm.emission.b > 0.7:
						sm.emission_enabled = false
					if not sm.albedo_texture and sm.albedo_color.r > 0.75 and sm.albedo_color.g > 0.75:
						sm.albedo_color = PAL_MADERA
					elif not sm.albedo_texture and sm.albedo_color.r < 0.05 and sm.albedo_color.g < 0.05 and sm.albedo_color.b < 0.05:
						sm.albedo_color = Color(0.24, 0.16, 0.08)
					sm.roughness = 0.86
					sm.metallic = 0.0
					mi.set_surface_override_material(s, sm)
		var a := mi.mesh.get_aabb()
		var xf := mi.global_transform
		for corner in [
			a.position,
			a.position + Vector3(a.size.x, 0, 0),
			a.position + Vector3(0, a.size.y, 0),
			a.position + Vector3(0, 0, a.size.z),
			a.position + Vector3(a.size.x, a.size.y, 0),
			a.position + Vector3(a.size.x, 0, a.size.z),
			a.position + Vector3(0, a.size.y, a.size.z),
			a.position + a.size
		]:
			var wc: Vector3 = xf * corner
			mins.x = minf(mins.x, wc.x); mins.y = minf(mins.y, wc.y); mins.z = minf(mins.z, wc.z)
			maxs.x = maxf(maxs.x, wc.x); maxs.y = maxf(maxs.y, wc.y); maxs.z = maxf(maxs.z, wc.z)
			hay = true
	inst.scale = Vector3(escala, escala, escala)
	if hay:
		var centro := (mins + maxs) * 0.5
		inst.position = Vector3(-centro.x * escala, -mins.y * escala - 0.04, -centro.z * escala) + offset
	return inst

func _agregar_luz_sepia(padre: Node3D, pos: Vector3, energia: float, rango: float):
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = Color(1.0, 0.78, 0.40)
	l.light_energy = energia
	l.omni_range = rango
	padre.add_child(l)

func _construir_capitulo(cap: int):
	var c := Node3D.new()
	c.name = "Capitulo_%d" % cap
	add_child(c)
	_cap_containers[cap] = c

	var esc_cap: Node3D = null
	var ruta_esc := str(ESCENAS_CAPS.get(cap, ""))
	if ResourceLoader.exists(ruta_esc):
		var packed := load(ruta_esc) as PackedScene
		if packed:
			esc_cap = packed.instantiate() as Node3D
			c.add_child(esc_cap)
			_cap_nodos_editor[cap] = esc_cap

	# Suelo de seguridad sepia bajo el nivel del suelo real + props interactivos del capítulo
	if cap == 1:
		_suelo_cap1 = _caja(c, Vector3(14.0, 0.2, 14.0), Vector3(0, -0.45, 0), _mat_madera)
		_tinta_cap1 = _caja(c, Vector3(13.6, 0.06, 13.6), Vector3(0, -0.52, 0), _mat_tinta)
	elif cap == 2:
		_caja(c, Vector3(16.0, 0.2, 16.0), Vector3(0, -0.55, 0), _mat_madera)
		_puerta_cap2 = Node3D.new()
		_puerta_cap2.position = Vector3(1.0, 0.0, -5.2)
		c.add_child(_puerta_cap2)
		_caja(_puerta_cap2, Vector3(1.4, 2.8, 0.16), Vector3(-0.7, 1.4, 0), _mat_oscuro)
		_caja(_puerta_cap2, Vector3(0.14, 0.22, 0.24), Vector3(-1.15, 1.35, 0.06), _mat_crema)
	elif cap == 3:
		if esc_cap and esc_cap.get_node_or_null("PozoElevadorLoop") is Node3D:
			_pozo_cap3 = esc_cap.get_node("PozoElevadorLoop") as Node3D
		else:
			_pozo_cap3 = Node3D.new()
			_pozo_cap3.name = "PozoElevadorLoop"
			c.add_child(_pozo_cap3)
		for y_anillo in [-3.0, 0.0, 3.0, 6.0]:
			_caja(_pozo_cap3, Vector3(11.0, 0.25, 0.30), Vector3(0, y_anillo, -5.4), _mat_madera)
			_caja(_pozo_cap3, Vector3(11.0, 0.25, 0.30), Vector3(0, y_anillo, 5.4), _mat_madera)
			_caja(_pozo_cap3, Vector3(0.30, 0.25, 11.0), Vector3(-5.4, y_anillo, 0), _mat_madera)
			_caja(_pozo_cap3, Vector3(0.30, 0.25, 11.0), Vector3(5.4, y_anillo, 0), _mat_madera)
		# Cabina fija del elevador de Alice Angel alrededor de la mesa
		_elevador_cabina_cap3 = Node3D.new()
		_elevador_cabina_cap3.name = "CabinaElevador"
		c.add_child(_elevador_cabina_cap3)
		_caja(_elevador_cabina_cap3, Vector3(6.4, 0.22, 6.4), Vector3(0, -0.11, 0), _mat_metal)
		_caja(_elevador_cabina_cap3, Vector3(6.4, 0.22, 6.4), Vector3(0, 4.1, 0), _mat_metal)
		for sx in [-3.0, 3.0]:
			for sz in [-3.0, 3.0]:
				_caja(_elevador_cabina_cap3, Vector3(0.20, 4.1, 0.20), Vector3(sx, 2.0, sz), _mat_metal)
		for i in range(-2, 3):
			_caja(_elevador_cabina_cap3, Vector3(0.07, 3.9, 0.07), Vector3(float(i) * 1.05, 1.95, -3.05), _mat_oscuro)
			_caja(_elevador_cabina_cap3, Vector3(0.07, 3.9, 0.07), Vector3(-3.05, 1.95, float(i) * 1.05), _mat_oscuro)
			_caja(_elevador_cabina_cap3, Vector3(0.07, 3.9, 0.07), Vector3(3.05, 1.95, float(i) * 1.05), _mat_oscuro)
	elif cap == 4:
		_caja(c, Vector3(16.0, 0.2, 16.0), Vector3(0, -0.55, 0), _mat_madera)
		# 4 Palancas físicas de Bendy Land frente a la mesa
		_palancas_cap4.clear()
		for i in range(4):
			var p_nodo := Node3D.new()
			p_nodo.position = Vector3(-2.1 + float(i) * 1.4, 1.45, -4.6)
			c.add_child(p_nodo)
			_caja(p_nodo, Vector3(0.50, 0.72, 0.18), Vector3.ZERO, _mat_metal)
			var brazo := Node3D.new()
			brazo.name = "BrazoPalanca"
			p_nodo.add_child(brazo)
			_caja(brazo, Vector3(0.09, 0.62, 0.09), Vector3(0, 0.26, 0.14), _mat_crema)
			_caja(brazo, Vector3(0.20, 0.15, 0.15), Vector3(0, 0.56, 0.14), _mat_luz_calida)
			brazo.rotation_degrees.x = -38.0
			_palancas_cap4.append(p_nodo)
		_carrito_cap4 = Node3D.new()
		_carrito_cap4.position = Vector3(3.4, 0.45, -3.2)
		c.add_child(_carrito_cap4)
		_caja(_carrito_cap4, Vector3(1.5, 0.80, 2.2), Vector3.ZERO, _mat_oscuro)
		_caja(_carrito_cap4, Vector3(1.58, 0.16, 2.28), Vector3(0, 0.34, 0), _mat_crema)
	elif cap == 5:
		_caja(c, Vector3(18.0, 0.2, 18.0), Vector3(0, -0.55, 0), _mat_oscuro)
		_beast_bendy_cap5 = Node3D.new()
		_beast_bendy_cap5.position = Vector3(0, 0.0, -4.8)
		c.add_child(_beast_bendy_cap5)
		_caja(_beast_bendy_cap5, Vector3(1.8, 2.5, 1.1), Vector3(0, 1.35, 0), _mat_tinta)
		_caja(_beast_bendy_cap5, Vector3(1.0, 0.95, 0.95), Vector3(0, 2.9, 0.2), _mat_tinta)
		_caja(_beast_bendy_cap5, Vector3(0.72, 0.22, 0.14), Vector3(0, 2.75, 0.68), _mat_crema)

func obtener_asientos_capitulo(cap: int) -> Array[Dictionary]:
	var res: Array[Dictionary] = []
	var nodo_ed := _cap_nodos_editor.get(cap) as Node3D
	if nodo_ed and nodo_ed.has_method("obtener_asientos"):
		var markers: Array = nodo_ed.call("obtener_asientos")
		for mk in markers:
			if mk is Marker3D:
				var m3 := mk as Marker3D
				res.append({"pos": m3.global_position, "rot_y": m3.global_rotation.y})
	return res

func obtener_posicion_arma(cap: int) -> Vector3:
	var nodo_ed := _cap_nodos_editor.get(cap) as Node3D
	if nodo_ed and nodo_ed.has_method("obtener_posicion_arma"):
		var mk = nodo_ed.call("obtener_posicion_arma")
		if mk is Marker3D:
			return (mk as Marker3D).global_position
	return Vector3(0, 1.06, 0)

func obtener_transform_pack(cap: int) -> Transform3D:
	var nodo_ed := _cap_nodos_editor.get(cap) as Node3D
	if nodo_ed and nodo_ed.has_method("obtener_pack_mesa"):
		var pack = nodo_ed.call("obtener_pack_mesa")
		if pack is Node3D:
			return (pack as Node3D).global_transform
	return Transform3D.IDENTITY

func debe_mostrar_mesa(cap: int) -> bool:
	var nodo_ed := _cap_nodos_editor.get(cap) as Node3D
	if nodo_ed and "mostrar_mesa" in nodo_ed:
		return bool(nodo_ed.get("mostrar_mesa"))
	return cap != 5

func _process(delta: float):
	# Bucle continuo del pozo en Cap 3 simulando que el ascensor baja constantemente
	if _cap_activo == 3 and _elevador_bajando and is_instance_valid(_pozo_cap3):
		_elevador_offset += delta * 2.6
		if _elevador_offset >= 6.0:
			_elevador_offset -= 6.0
		_pozo_cap3.position.y = _elevador_offset - 3.0

func activar_capitulo(cap: int):
	_cap_activo = cap
	_elevador_bajando = (cap == 3)
	for k in _cap_containers.keys():
		var nodo: Node3D = _cap_containers[k]
		if is_instance_valid(nodo):
			nodo.visible = (int(k) == cap)
	if cap == 1:
		if is_instance_valid(_suelo_cap1):
			_suelo_cap1.position = Vector3(0, -0.1, 0)
			_suelo_cap1.rotation = Vector3.ZERO
		if is_instance_valid(_tinta_cap1):
			_tinta_cap1.position = Vector3(0, -0.16, 0)
	elif cap == 2 and is_instance_valid(_puerta_cap2):
		_puerta_cap2.rotation.y = 0.0
	elif cap == 3:
		_elevador_offset = 0.0
		if is_instance_valid(_elevador_cabina_cap3):
			_elevador_cabina_cap3.position = Vector3.ZERO
			_elevador_cabina_cap3.rotation = Vector3.ZERO
	elif cap == 4:
		actualizar_palancas_cap4(0)
		if is_instance_valid(_carrito_cap4):
			_carrito_cap4.position = Vector3(3.4, 0.45, -3.2)

func actualizar_palancas_cap4(activas: int):
	for i in range(_palancas_cap4.size()):
		var b := _palancas_cap4[i].get_node_or_null("BrazoPalanca") as Node3D
		if b:
			var tw := create_tween()
			tw.tween_property(b, "rotation_degrees:x", 42.0 if i < activas else -38.0, 0.35).set_trans(Tween.TRANS_BACK)

func transicion_cap1_a_2(camara: Camera3D, mesa: Node3D, avatares: Array, fade_rect: ColorRect):
	# 1. Tinta sube por los alrededores cubriendo el suelo (pausa dramática)
	if is_instance_valid(_tinta_cap1):
		var tw_t := create_tween()
		tw_t.tween_property(_tinta_cap1, "position:y", 0.32, 1.8).set_trans(Tween.TRANS_SINE)
		await tw_t.finished

	# 2. Suelo se rompe y caen al vacío mirando hacia arriba con shake
	var pos_cam_orig := camara.position
	var tw_fall := create_tween().set_parallel(true)
	if is_instance_valid(_suelo_cap1):
		tw_fall.tween_property(_suelo_cap1, "position:y", -8.0, 1.8).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
		tw_fall.tween_property(_suelo_cap1, "rotation:x", 0.32, 1.8)
	if is_instance_valid(mesa):
		tw_fall.tween_property(mesa, "position:y", -8.0, 1.8).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	for av in avatares:
		if is_instance_valid(av):
			tw_fall.tween_property(av, "position:y", -8.0, 1.8).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)

	tw_fall.tween_method(func(t: float):
		var shake := Vector3(randf_range(-0.09, 0.09), randf_range(-0.09, 0.09), 0.0)
		camara.position = pos_cam_orig + Vector3(0, lerpf(0.0, -7.2, t * t), 0) + shake
		camara.rotation = Vector3(lerpf(-0.25, 1.25, t), camara.rotation.y, 0.0)
	, 0.0, 1.0, 1.8)
	tw_fall.tween_property(fade_rect, "color:a", 1.0, 1.15).set_delay(0.75)
	await tw_fall.finished

	if is_instance_valid(mesa):
		mesa.position.y = 0.0
	activar_capitulo(2)
	await get_tree().create_timer(1.25).timeout

func transicion_cap2_a_3(camara: Camera3D, avatares: Array, fade_rect: ColorRect):
	if is_instance_valid(_puerta_cap2):
		var tw_p := create_tween()
		tw_p.tween_property(_puerta_cap2, "rotation:y", -1.45, 0.85).set_trans(Tween.TRANS_SINE)
		await tw_p.finished

	var tw_walk := create_tween().set_parallel(true)
	for av in avatares:
		if is_instance_valid(av) and av.visible:
			if av.has_method("establecer_sentado"):
				av.establecer_sentado(false)
			tw_walk.tween_property(av, "position", Vector3(randf_range(-0.5, 0.5), 0.0, -5.0), 1.8).set_trans(Tween.TRANS_SINE)
	tw_walk.tween_property(camara, "position", Vector3(0.0, 1.40, -3.2), 1.8).set_trans(Tween.TRANS_SINE)
	tw_walk.tween_property(fade_rect, "color:a", 1.0, 1.0).set_delay(0.95)
	await tw_walk.finished

	activar_capitulo(3)
	await get_tree().create_timer(1.25).timeout

func transicion_cap3_a_4(camara: Camera3D, fade_rect: ColorRect):
	_elevador_bajando = false
	var pos_cam_orig := camara.position
	var tw := create_tween().set_parallel(true)
	if is_instance_valid(_elevador_cabina_cap3):
		tw.tween_property(_elevador_cabina_cap3, "position:y", -8.0, 1.7).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
		tw.tween_property(_elevador_cabina_cap3, "rotation:z", 0.16, 1.7)
	tw.tween_method(func(t: float):
		var shake := Vector3(randf_range(-0.14, 0.14), randf_range(-0.14, 0.14), 0.0)
		camara.position = pos_cam_orig + Vector3(0, lerpf(0.0, -7.4, t * t), 0) + shake
	, 0.0, 1.0, 1.7)
	tw.tween_property(fade_rect, "color:a", 1.0, 1.0).set_delay(0.85)
	await tw.finished

	activar_capitulo(4)
	await get_tree().create_timer(1.25).timeout

func transicion_cap4_a_5(camara: Camera3D, avatares: Array, fade_rect: ColorRect):
	var tw := create_tween().set_parallel(true)
	for av in avatares:
		if is_instance_valid(av) and av.visible:
			tw.tween_property(av, "position", Vector3(3.4, 0.65, -3.2), 0.90)
	if is_instance_valid(_carrito_cap4):
		tw.tween_property(_carrito_cap4, "position", Vector3(3.4, 0.45, 5.5), 1.6).set_delay(0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(camara, "position", Vector3(2.0, 1.65, 2.2), 1.6).set_delay(0.7)
	tw.tween_property(fade_rect, "color:a", 1.0, 1.0).set_delay(1.3)
	await tw.finished

	activar_capitulo(5)
	await get_tree().create_timer(1.25).timeout
