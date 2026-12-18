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
const SHADER_TINTA_CAP1 = preload("res://shaders/tinta_bendy.gdshader")

const PAL_MADERA := Color(0.32, 0.21, 0.09)
const PAL_OSCURO := Color(0.14, 0.09, 0.05)
const PAL_TINTA := Color(0.03, 0.02, 0.03)
const PAL_CREMA := Color(0.86, 0.70, 0.36)

var _cap_containers: Dictionary = {} # 1..5 -> Node3D
var _cap_nodos_editor: Dictionary = {} # 1..5 -> BendyCapX
var _suelo_cap1: MeshInstance3D = null
var _tinta_cap1: MeshInstance3D = null
var _olas_tinta_cap1: Array[Dictionary] = [] # {nodo, inicio, waypoints, tam}
var _pozo_inmersion_cap1: MeshInstance3D = null
var _p1_centro: Vector3 = Vector3.ZERO
var _puerta_cap2: Node3D = null
var _pozo_cap3: Node3D = null
var _elevador_cabina_cap3: Node3D = null
var _palancas_cap4: Array[Node3D] = []
var _carrito_cap4: Node3D = null
var _beast_bendy_cap5: Node3D = null

var _cap_activo: int = 1
var _elevador_bajando: bool = false
var _elevador_offset: float = 0.0
var _pozo_base_y: float = 0.0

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
		_p1_centro = obtener_transform_pack(1).origin
		_suelo_cap1 = _caja(c, Vector3(14.0, 0.2, 14.0), _p1_centro + Vector3(0, -0.45, 0), _mat_madera)

		var mat_tinta_anim := ShaderMaterial.new()
		mat_tinta_anim.shader = SHADER_TINTA_CAP1
		mat_tinta_anim.set_shader_parameter("desplazamiento_vertice", 0.08)
		mat_tinta_anim.set_shader_parameter("frecuencia_ola", 2.0)
		mat_tinta_anim.set_shader_parameter("escala_ruido", 1.8)

		var mat_ola_base := mat_tinta_anim.duplicate() as ShaderMaterial
		mat_ola_base.set_shader_parameter("desplazamiento_vertice", 0.32)
		mat_ola_base.set_shader_parameter("frecuencia_ola", 2.4)
		mat_ola_base.set_shader_parameter("velocidad_flujo_agua", 1.7)
		mat_ola_base.set_shader_parameter("es_ola_corrediza", true)

		_tinta_cap1 = MeshInstance3D.new()
		var pm_t := PlaneMesh.new()
		pm_t.size = Vector2(44.0, 44.0)
		pm_t.subdivide_width = 48
		pm_t.subdivide_depth = 48
		_tinta_cap1.mesh = pm_t
		_tinta_cap1.position = _p1_centro + Vector3(0, -2.0, 0)
		_tinta_cap1.material_override = mat_tinta_anim
		_tinta_cap1.visible = false
		c.add_child(_tinta_cap1)

		_olas_tinta_cap1.clear()
		for nombre_t in ["Tinta", "Tinta2", "Tinta3", "Tinta4"]:
			var ref_t := esc_cap.get_node_or_null(nombre_t) as MeshInstance3D if esc_cap else null
			if not ref_t:
				continue
			ref_t.visible = false
			var wps: Array[Vector3] = []
			for ch in ref_t.get_children():
				if ch is Node3D:
					(ch as Node3D).visible = false
					wps.append((ch as Node3D).global_position)
			wps.append(_p1_centro)
			var tam_box := Vector3(4.8, 0.82, 5.4)
			if ref_t.mesh is BoxMesh:
				var bs := (ref_t.mesh as BoxMesh).size
				tam_box = Vector3(clampf(bs.x, 4.0, 6.8), 0.82, clampf(bs.z, 4.2, 6.5))
			var mat_ola_propia := mat_ola_base.duplicate() as ShaderMaterial
			mat_ola_propia.set_shader_parameter("tam_ola", tam_box)
			var ola := MeshInstance3D.new()
			var bm_o := BoxMesh.new()
			bm_o.size = tam_box
			bm_o.subdivide_width = 24
			bm_o.subdivide_height = 12
			bm_o.subdivide_depth = 24
			ola.mesh = bm_o
			ola.position = ref_t.global_position + Vector3(0, -1.5, 0)
			ola.material_override = mat_ola_propia
			ola.visible = false
			c.add_child(ola)

			# Segmentos de estela detrás de la ola al mismo nivel del mar de tinta
			var estelas: Array[MeshInstance3D] = []
			var pts_ruta: Array[Vector3] = [ref_t.global_position]
			pts_ruta.append_array(wps)
			for idx_p in range(pts_ruta.size() - 1):
				var p_a := pts_ruta[idx_p]
				var p_b := pts_ruta[idx_p + 1]
				var seg_v := p_b - p_a
				seg_v.y = 0.0
				var seg_len := maxf(2.0, seg_v.length() + 3.5)
				var est := MeshInstance3D.new()
				var bm_e := BoxMesh.new()
				bm_e.size = Vector3(maxf(tam_box.x, 5.2), 0.65, seg_len)
				bm_e.subdivide_width = 12
				bm_e.subdivide_depth = 14
				est.mesh = bm_e
				est.position = Vector3((p_a.x + p_b.x) * 0.5, _p1_centro.y + 0.25, (p_a.z + p_b.z) * 0.5)
				if seg_v.length() > 0.05:
					est.rotation.y = atan2(seg_v.x, seg_v.z)
				est.material_override = mat_tinta_anim
				est.visible = false
				c.add_child(est)
				estelas.append(est)

			_olas_tinta_cap1.append({
				"nodo": ola,
				"inicio": ref_t.global_position,
				"waypoints": wps,
				"estelas": estelas,
			})

		var mat_inm := StandardMaterial3D.new()
		mat_inm.albedo_color = Color(0.01, 0.008, 0.01)
		mat_inm.roughness = 0.25
		mat_inm.cull_mode = BaseMaterial3D.CULL_FRONT
		_pozo_inmersion_cap1 = MeshInstance3D.new()
		var bm_inm := BoxMesh.new()
		bm_inm.size = Vector3(26.0, 16.0, 26.0)
		_pozo_inmersion_cap1.mesh = bm_inm
		_pozo_inmersion_cap1.position = _p1_centro + Vector3(0, -7.8, 0)
		_pozo_inmersion_cap1.material_override = mat_inm
		_pozo_inmersion_cap1.visible = false
		c.add_child(_pozo_inmersion_cap1)
	elif cap == 2:
		var p2 := obtener_transform_pack(2).origin
		_puerta_cap2 = Node3D.new()
		_puerta_cap2.position = p2 + Vector3(1.0, 0.0, -5.2)
		c.add_child(_puerta_cap2)
		_caja(_puerta_cap2, Vector3(1.4, 2.8, 0.16), Vector3(-0.7, 1.4, 0), _mat_oscuro)
		_caja(_puerta_cap2, Vector3(0.14, 0.22, 0.24), Vector3(-1.15, 1.35, 0.06), _mat_crema)
	elif cap == 3:
		var p3 := obtener_transform_pack(3).origin
		if esc_cap and esc_cap.get_node_or_null("PozoElevadorLoop") is Node3D:
			_pozo_cap3 = esc_cap.get_node("PozoElevadorLoop") as Node3D
		else:
			_pozo_cap3 = Node3D.new()
			_pozo_cap3.name = "PozoElevadorLoop"
			_pozo_cap3.position = p3
			c.add_child(_pozo_cap3)
		_pozo_base_y = _pozo_cap3.position.y
		for y_anillo in [-3.0, 0.0, 3.0, 6.0]:
			_caja(_pozo_cap3, Vector3(11.0, 0.25, 0.30), Vector3(0, y_anillo, -5.4), _mat_madera)
			_caja(_pozo_cap3, Vector3(11.0, 0.25, 0.30), Vector3(0, y_anillo, 5.4), _mat_madera)
			_caja(_pozo_cap3, Vector3(0.30, 0.25, 11.0), Vector3(-5.4, y_anillo, 0), _mat_madera)
			_caja(_pozo_cap3, Vector3(0.30, 0.25, 11.0), Vector3(5.4, y_anillo, 0), _mat_madera)
	elif cap == 4:
		var p4 := obtener_transform_pack(4).origin
		# 4 Palancas físicas de Bendy Land frente a la mesa
		_palancas_cap4.clear()
		for i in range(4):
			var p_nodo := Node3D.new()
			p_nodo.position = p4 + Vector3(-2.1 + float(i) * 1.4, 1.45, -4.6)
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
		_carrito_cap4.position = p4 + Vector3(3.4, 0.45, -3.2)
		c.add_child(_carrito_cap4)
		_caja(_carrito_cap4, Vector3(1.5, 0.80, 2.2), Vector3.ZERO, _mat_oscuro)
		_caja(_carrito_cap4, Vector3(1.58, 0.16, 2.28), Vector3(0, 0.34, 0), _mat_crema)
	elif cap == 5:
		var p5 := obtener_transform_pack(5).origin
		_beast_bendy_cap5 = Node3D.new()
		_beast_bendy_cap5.position = p5 + Vector3(0, 0.0, -4.8)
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
		_pozo_cap3.position.y = _pozo_base_y + _elevador_offset - 3.0

func activar_capitulo(cap: int):
	_cap_activo = cap
	_elevador_bajando = (cap == 3)
	for k in _cap_containers.keys():
		var nodo: Node3D = _cap_containers[k]
		if is_instance_valid(nodo):
			nodo.visible = (int(k) == cap)
	if cap == 1:
		if is_instance_valid(_suelo_cap1):
			_suelo_cap1.position = _p1_centro + Vector3(0, -0.45, 0)
			_suelo_cap1.rotation = Vector3.ZERO
		if is_instance_valid(_tinta_cap1):
			_tinta_cap1.position = _p1_centro + Vector3(0, -2.0, 0)
			_tinta_cap1.visible = false
		for d_ola in _olas_tinta_cap1:
			var ola: MeshInstance3D = d_ola.get("nodo") as MeshInstance3D
			if is_instance_valid(ola):
				ola.position = (d_ola.get("inicio", _p1_centro) as Vector3) + Vector3(0, -1.5, 0)
				ola.visible = false
			for est in d_ola.get("estelas", []):
				if is_instance_valid(est):
					(est as Node3D).visible = false
		if is_instance_valid(_pozo_inmersion_cap1):
			_pozo_inmersion_cap1.visible = false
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

func transicion_cap1_a_2(camara: Camera3D, mesa: Node3D, avatares: Array, fade_rect: ColorRect, world_env: WorldEnvironment = null, tinta_overlay: ColorRect = null):
	var pos_cam_orig := camara.position
	var rot_cam_orig := camara.rotation

	# 1. Leve temblor y llegada de las olas de tinta por los pasillos siguiendo Tinta..Tinta4
	var dur_ruta := 2.6
	var y_ola_fija := _p1_centro.y + 0.22
	var tw_llegada := create_tween().set_parallel(true)
	for d_ola in _olas_tinta_cap1:
		var ola: MeshInstance3D = d_ola.get("nodo") as MeshInstance3D
		if not is_instance_valid(ola):
			continue
		var ini: Vector3 = d_ola.get("inicio", _p1_centro)
		var wps: Array = d_ola.get("waypoints", [])
		var estelas: Array = d_ola.get("estelas", [])
		ola.position = Vector3(ini.x, y_ola_fija, ini.z)
		ola.visible = true
		if not wps.is_empty():
			var first_dir := (wps[0] as Vector3) - ini
			if Vector2(first_dir.x, first_dir.z).length() > 0.05:
				ola.rotation.y = atan2(first_dir.x, first_dir.z)
			var tw_path := create_tween()
			var paso_t := dur_ruta / float(wps.size())
			var prev_p := Vector3(ini.x, y_ola_fija, ini.z)
			for idx_w in range(wps.size()):
				var wp := wps[idx_w] as Vector3
				var destino_wp := Vector3(wp.x, y_ola_fija, wp.z)
				var d_seg := destino_wp - prev_p
				if Vector2(d_seg.x, d_seg.z).length() > 0.05:
					var yaw_seg := atan2(d_seg.x, d_seg.z)
					tw_path.tween_callback(func(): ola.rotation.y = yaw_seg)
				tw_path.tween_property(ola, "position", destino_wp, paso_t).set_trans(Tween.TRANS_SINE)
				if idx_w < estelas.size() and is_instance_valid(estelas[idx_w]):
					var est_seg := estelas[idx_w] as Node3D
					tw_path.tween_callback(func(): est_seg.visible = true)
				prev_p = destino_wp
	tw_llegada.tween_method(func(_t: float):
		camara.position = pos_cam_orig + Vector3(randf_range(-0.022, 0.022), randf_range(-0.022, 0.022), 0.0)
	, 0.0, 1.0, dur_ruta)
	await tw_llegada.finished

	# 2. Al terminar el recorrido por los pasillos, la tinta mantiene la altura (barriga de los personajes) + pausa
	if is_instance_valid(_tinta_cap1):
		_tinta_cap1.position = Vector3(_p1_centro.x, _p1_centro.y + 0.38, _p1_centro.z)
		_tinta_cap1.visible = true
		var tw_inunda := create_tween().set_parallel(true)
		tw_inunda.tween_property(_tinta_cap1, "position:y", _p1_centro.y + 0.64, 1.0).set_trans(Tween.TRANS_SINE)
		for d_ola in _olas_tinta_cap1:
			var ola: MeshInstance3D = d_ola.get("nodo") as MeshInstance3D
			if is_instance_valid(ola):
				tw_inunda.tween_property(ola, "position:y", _p1_centro.y + 0.05, 1.0).set_trans(Tween.TRANS_SINE)
		tw_inunda.tween_method(func(_t: float):
			camara.position = pos_cam_orig + Vector3(randf_range(-0.025, 0.025), randf_range(-0.025, 0.025), 0.0)
		, 0.0, 1.0, 1.0)
		await tw_inunda.finished

	var tw_pausa := create_tween()
	tw_pausa.tween_method(func(_t: float):
		camara.position = pos_cam_orig + Vector3(randf_range(-0.028, 0.028), randf_range(-0.028, 0.028), 0.0)
	, 0.0, 1.0, 1.3)
	await tw_pausa.finished

	# 3. Cámara y personajes se hunden dentro de la tinta (sin que los personajes tapen la cámara y sin ver hueco arriba)
	var fog_col_orig := Color(0.10, 0.07, 0.04)
	var fog_beg_orig := 5.0
	var fog_end_orig := 16.0
	if world_env and world_env.environment:
		fog_col_orig = world_env.environment.fog_light_color
		fog_beg_orig = world_env.environment.fog_depth_begin
		fog_end_orig = world_env.environment.fog_depth_end
		world_env.environment.fog_light_color = Color(0.008, 0.006, 0.008)
		world_env.environment.fog_depth_begin = 0.0
		world_env.environment.fog_depth_end = 1.25

	var tw_fall := create_tween().set_parallel(true)
	for av in avatares:
		if is_instance_valid(av):
			tw_fall.tween_property(av, "position:y", av.position.y - 0.65, 1.6).set_trans(Tween.TRANS_SINE)
	if tinta_overlay:
		tw_fall.tween_property(tinta_overlay, "color:a", 0.88, 1.15)

	var y_sumergida := _p1_centro.y + 0.48
	tw_fall.tween_method(func(t: float):
		var shake := Vector3(randf_range(-0.035, 0.035), randf_range(-0.035, 0.035), 0.0)
		camara.position = Vector3(pos_cam_orig.x, lerpf(pos_cam_orig.y, y_sumergida, t), pos_cam_orig.z) + shake
		camara.rotation = Vector3(lerpf(rot_cam_orig.x, 0.15, t), rot_cam_orig.y, 0.0)
	, 0.0, 1.0, 1.7)
	tw_fall.tween_property(fade_rect, "color:a", 1.0, 0.85).set_delay(1.05)
	await tw_fall.finished

	if world_env and world_env.environment:
		world_env.environment.fog_light_color = fog_col_orig
		world_env.environment.fog_depth_begin = fog_beg_orig
		world_env.environment.fog_depth_end = fog_end_orig
	if tinta_overlay:
		tinta_overlay.color.a = 0.0
	if is_instance_valid(_pozo_inmersion_cap1):
		_pozo_inmersion_cap1.visible = false
	activar_capitulo(2)
	await get_tree().create_timer(1.0).timeout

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
