extends Node3D

# Arco espiritual inspirado en Kindred (Jonia) y flechas visualmente idénticas.
# Todas las flechas comparten exactamente la misma apariencia; solo el Karma revela o castiga.

var _cuerpo_arco: Node3D = null
var _cuerda: MeshInstance3D = null
var _flecha_cargada: Node3D = null
var _luz_arco: OmniLight3D = null
var _mat_energia: StandardMaterial3D = null

func _ready():
	_construir_arco()

func _construir_arco():
	_cuerpo_arco = Node3D.new()
	add_child(_cuerpo_arco)

	var mat_madera := StandardMaterial3D.new()
	mat_madera.albedo_color = Color(0.18, 0.14, 0.22)
	mat_madera.roughness = 0.65
	mat_madera.metallic = 0.15

	var mat_marfil := StandardMaterial3D.new()
	mat_marfil.albedo_color = Color(0.92, 0.90, 0.86)
	mat_marfil.roughness = 0.38
	mat_marfil.metallic = 0.20

	_mat_energia = StandardMaterial3D.new()
	_mat_energia.albedo_color = Color(0.62, 0.88, 1.0)
	_mat_energia.emission_enabled = true
	_mat_energia.emission = Color(0.45, 0.82, 1.0) * 1.8
	_mat_energia.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	# Empuñadura central horizontal (el arco descansa o apunta hacia +Z)
	var emp := MeshInstance3D.new()
	var bm_emp := BoxMesh.new()
	bm_emp.size = Vector3(0.06, 0.055, 0.18)
	emp.mesh = bm_emp
	emp.material_override = mat_madera
	_cuerpo_arco.add_child(emp)

	# Palas asimétricas curvas (izquierda y derecha en el plano XZ para apuntar bien en mesa)
	for lado in [-1.0, 1.0]:
		var seg1 := MeshInstance3D.new()
		var bm1 := BoxMesh.new()
		bm1.size = Vector3(0.28, 0.036, 0.048)
		seg1.mesh = bm1
		seg1.position = Vector3(lado * 0.16, 0.0, -0.05)
		seg1.rotation.y = lado * -0.38
		seg1.material_override = mat_madera
		_cuerpo_arco.add_child(seg1)

		var seg2 := MeshInstance3D.new()
		var bm2 := BoxMesh.new()
		bm2.size = Vector3(0.24, 0.028, 0.036)
		seg2.mesh = bm2
		seg2.position = Vector3(lado * 0.36, 0.0, -0.18)
		seg2.rotation.y = lado * -0.82
		seg2.material_override = mat_marfil
		_cuerpo_arco.add_child(seg2)

		var punta := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.004
		cm.bottom_radius = 0.018
		cm.height = 0.10
		punta.mesh = cm
		punta.position = Vector3(lado * 0.45, 0.0, -0.31)
		punta.rotation = Vector3(PI * 0.5, lado * -0.45, 0.0)
		punta.material_override = _mat_energia
		_cuerpo_arco.add_child(punta)

	# Cuerda espiritual entre las puntas
	_cuerda = MeshInstance3D.new()
	var cm_c := CylinderMesh.new()
	cm_c.top_radius = 0.006
	cm_c.bottom_radius = 0.006
	cm_c.height = 0.88
	_cuerda.mesh = cm_c
	_cuerda.position = Vector3(0.0, 0.0, -0.28)
	_cuerda.rotation.z = PI * 0.5
	_cuerda.material_override = _mat_energia
	_cuerpo_arco.add_child(_cuerda)

	# Flecha lista en el arco (todas idénticas)
	_flecha_cargada = crear_flecha_identica()
	_flecha_cargada.position = Vector3(0.0, 0.025, 0.02)
	_cuerpo_arco.add_child(_flecha_cargada)

	_luz_arco = OmniLight3D.new()
	_luz_arco.position = Vector3(0.0, 0.12, 0.05)
	_luz_arco.light_color = Color(0.55, 0.85, 1.0)
	_luz_arco.light_energy = 0.65
	_luz_arco.omni_range = 1.6
	add_child(_luz_arco)

static func crear_flecha_identica() -> Node3D:
	var f := Node3D.new()
	var mat_asta := StandardMaterial3D.new()
	mat_asta.albedo_color = Color(0.76, 0.74, 0.88)
	mat_asta.emission_enabled = true
	mat_asta.emission = Color(0.32, 0.35, 0.58)
	mat_asta.roughness = 0.35

	var mat_punta := StandardMaterial3D.new()
	mat_punta.albedo_color = Color(0.92, 0.94, 1.0)
	mat_punta.emission_enabled = true
	mat_punta.emission = Color(0.45, 0.65, 0.95) * 1.1
	mat_punta.metallic = 0.6

	var asta := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.009
	cm.bottom_radius = 0.009
	cm.height = 0.56
	asta.mesh = cm
	asta.rotation.x = PI * 0.5
	asta.material_override = mat_asta
	f.add_child(asta)

	var punta := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.002
	pm.bottom_radius = 0.026
	pm.height = 0.10
	punta.mesh = pm
	punta.rotation.x = PI * 0.5
	punta.position = Vector3(0.0, 0.0, 0.31)
	punta.material_override = mat_punta
	f.add_child(punta)

	# Plumas espirituales traseras
	for ang in [0.0, 120.0, 240.0]:
		var pluma := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.004, 0.036, 0.09)
		pluma.mesh = bm
		pluma.position = Vector3(0.0, 0.0, -0.23)
		pluma.rotation.z = deg_to_rad(ang)
		pluma.material_override = mat_punta
		f.add_child(pluma)
	return f

func actualizar_color_karma(karma: int):
	if not _mat_energia or not is_instance_valid(_luz_arco):
		return
	if karma > 0:
		var col := Color(0.42, 0.90, 1.0)
		_mat_energia.albedo_color = col
		_mat_energia.emission = col * 1.8
		_luz_arco.light_color = col
	elif karma < 0:
		var col_r := Color(1.0, 0.18, 0.24)
		_mat_energia.albedo_color = col_r
		_mat_energia.emission = col_r * 2.1
		_luz_arco.light_color = col_r
	else:
		var col_n := Color(0.75, 0.72, 0.96)
		_mat_energia.albedo_color = col_n
		_mat_energia.emission = col_n * 1.4
		_luz_arco.light_color = col_n

func animar_tensado(duracion: float = 0.45):
	if not is_instance_valid(_flecha_cargada) or not is_instance_valid(_cuerda):
		return
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_flecha_cargada, "position:z", -0.18, duracion).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_cuerda, "position:z", -0.44, duracion).set_trans(Tween.TRANS_SINE)

func animar_soltar():
	if not is_instance_valid(_flecha_cargada) or not is_instance_valid(_cuerda):
		return
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_flecha_cargada, "position:z", 0.02, 0.12).set_trans(Tween.TRANS_EXPO)
	tw.tween_property(_cuerda, "position:z", -0.28, 0.12).set_trans(Tween.TRANS_EXPO)
