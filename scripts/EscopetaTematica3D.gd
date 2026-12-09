extends Node3D

# Escopeta Festiva de la Academia Tracen (Rediseño con Emblema Forjado 3D y Gema Zanahoria Arcoíris)
# Orientada hacia +Z, centro de agarre en (0, 0, 0), longitud ~1.08m.

func _ready():
	_construir_escopeta()

func _mat(color: Color, roughness: float = 0.38, metallic: float = 0.12, emision: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	if emision > 0.0:
		m.emission_enabled = true
		m.emission = color * emision
	return m

func _caja(padre: Node3D, pos: Vector3, size: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	padre.add_child(mi)
	return mi

func _cilindro(padre: Node3D, pos: Vector3, r_top: float, r_bot: float, alto: float, mat: Material, rot_deg: Vector3 = Vector3.ZERO, segs: int = 24) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = alto
	cm.radial_segments = segs
	mi.mesh = cm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	padre.add_child(mi)
	return mi

func _toro(padre: Node3D, pos: Vector3, r_in: float, r_out: float, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = r_in
	tm.outer_radius = r_out
	mi.mesh = tm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	padre.add_child(mi)
	return mi

func _esfera(padre: Node3D, pos: Vector3, radio: float, mat: Material, escala: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radio
	sm.height = radio * 2.0
	mi.mesh = sm
	mi.position = pos
	mi.scale = escala
	mi.material_override = mat
	padre.add_child(mi)
	return mi

func _construir_escopeta():
	var mat_blanco := _mat(Color(0.95, 0.96, 0.98), 0.32, 0.08)
	var mat_azul := _mat(Color(0.20, 0.56, 0.90), 0.32, 0.16)
	var mat_azul_osc := _mat(Color(0.11, 0.25, 0.48), 0.38, 0.25)
	var mat_metal := _mat(Color(0.76, 0.80, 0.86), 0.24, 0.72)
	var mat_oro := _mat(Color(0.96, 0.78, 0.24), 0.22, 0.78, 0.08)
	var mat_forjado_fondo := _mat(Color(0.14, 0.14, 0.18), 0.52, 0.35)
	var mat_oscuro := _mat(Color(0.15, 0.16, 0.20), 0.55, 0.28)
	var mat_mira := _mat(Color(0.32, 0.96, 0.88), 0.18, 0.10, 0.85)

	# 1. RECEPTOR PRINCIPAL REDISEÑADO (más amplio y estilizado para alojar relieves forjados)
	_caja(self, Vector3(0, 0.012, -0.04), Vector3(0.125, 0.148, 0.42), mat_blanco)
	_caja(self, Vector3(0, 0.088, -0.04), Vector3(0.098, 0.022, 0.40), mat_azul)
	_caja(self, Vector3(0, -0.064, -0.04), Vector3(0.098, 0.020, 0.38), mat_azul_osc)

	# Huecos laterales rebajados donde se forja el logo y se engasta la zanahoria arcoíris
	_caja(self, Vector3(0.063, 0.012, -0.105), Vector3(0.008, 0.112, 0.15), mat_forjado_fondo)
	_caja(self, Vector3(0.063, 0.032, 0.065), Vector3(0.012, 0.050, 0.11), mat_oscuro) # Ventana de expulsión (+X)
	_caja(self, Vector3(-0.063, 0.012, -0.04), Vector3(0.008, 0.112, 0.26), mat_azul_osc)

	# Costado derecho (+X): Logo de la Academia Tracen FORJADO EN RELIEVE 3D
	_construir_logo_tracen_forjado(Vector3(0.068, 0.012, -0.105), mat_oro, mat_forjado_fondo)

	# Costado izquierdo (-X): Zanahoria Cristal Arcoíris 3D (fiel a referencia Carat)
	_construir_zanahoria_arcoiris(Vector3(-0.070, 0.010, -0.04), mat_oro)

	# 2. CULATA ESTILIZADA CON ACENTO ARCOÍRIS Y DORADO
	_caja(self, Vector3(0, -0.035, -0.29), Vector3(0.090, 0.110, 0.14), mat_azul_osc, Vector3(16, 0, 0))
	_caja(self, Vector3(0, -0.076, -0.42), Vector3(0.084, 0.120, 0.18), mat_blanco, Vector3(11, 0, 0))
	_caja(self, Vector3(0, -0.090, -0.51), Vector3(0.088, 0.128, 0.032), mat_oro, Vector3(11, 0, 0))
	_caja(self, Vector3(0, -0.094, -0.535), Vector3(0.086, 0.130, 0.024), mat_oscuro, Vector3(11, 0, 0))

	# Guardamonte y gatillo dorado
	_caja(self, Vector3(0, -0.088, -0.13), Vector3(0.026, 0.014, 0.12), mat_oro)
	_caja(self, Vector3(0, -0.064, -0.075), Vector3(0.026, 0.056, 0.014), mat_oro)
	_caja(self, Vector3(0, -0.060, -0.125), Vector3(0.014, 0.044, 0.016), mat_oro, Vector3(-22, 0, 0))

	# 3. CAÑÓN CON FRANJAS ARCOÍRIS CRISTAL (reutilizando la paleta de la zanahoria gema)
	_cilindro(self, Vector3(0, 0.046, 0.42), 0.033, 0.036, 0.54, mat_metal, Vector3(90, 0, 0))
	var anillos_arcoiris = [
		{"z": 0.24, "col": Color(0.98, 0.36, 0.42)}, # Coral/Rojo
		{"z": 0.32, "col": Color(0.98, 0.68, 0.20)}, # Naranja/Dorado
		{"z": 0.40, "col": Color(0.45, 0.88, 0.38)}, # Verde lima
		{"z": 0.48, "col": Color(0.24, 0.82, 0.88)}, # Turquesa
		{"z": 0.56, "col": Color(0.42, 0.48, 0.96)}  # Azul/Índigo
	]
	for a in anillos_arcoiris:
		_cilindro(self, Vector3(0, 0.046, a["z"]), 0.0375, 0.0375, 0.034, _mat(a["col"], 0.25, 0.15, 0.12), Vector3(90, 0, 0))

	# Boquilla ancha dorada en la punta (+Z)
	_cilindro(self, Vector3(0, 0.046, 0.695), 0.048, 0.035, 0.058, mat_oro, Vector3(90, 0, 0))
	_cilindro(self, Vector3(0, 0.046, 0.726), 0.035, 0.035, 0.010, mat_oscuro, Vector3(90, 0, 0))

	# 4. TUBO CARGADOR Y CORREDERA DE BOMBEO (blanco perlado con anillos arcoíris)
	_cilindro(self, Vector3(0, -0.022, 0.39), 0.024, 0.024, 0.48, mat_azul_osc, Vector3(90, 0, 0))
	_esfera(self, Vector3(0, -0.022, 0.635), 0.026, mat_oro)

	_caja(self, Vector3(0, 0.012, 0.60), Vector3(0.068, 0.098, 0.032), mat_oro)
	_caja(self, Vector3(0, 0.012, 0.18), Vector3(0.082, 0.108, 0.036), mat_oro)

	_cilindro(self, Vector3(0, -0.022, 0.38), 0.045, 0.043, 0.25, mat_blanco, Vector3(90, 0, 0))
	var gripes_z = [0.29, 0.335, 0.38, 0.425, 0.47]
	for i in range(gripes_z.size()):
		var col_g: Color = anillos_arcoiris[i]["col"]
		_toro(self, Vector3(0, -0.022, gripes_z[i]), 0.039, 0.049, _mat(col_g, 0.28, 0.15, 0.10), Vector3(90, 0, 0))

	# 5. MIRAS SUPERIORES
	_caja(self, Vector3(0, 0.104, -0.18), Vector3(0.044, 0.022, 0.024), mat_oro)
	_caja(self, Vector3(0, 0.092, 0.66), Vector3(0.016, 0.028, 0.024), mat_oro)
	_esfera(self, Vector3(0, 0.108, 0.66), 0.010, mat_mira)

func _construir_logo_tracen_forjado(pos: Vector3, mat_oro: Material, mat_osc: Material):
	# Escudo dorado forjado en relieve 3D en el costado +X (sin textura plana)
	var g := Node3D.new()
	g.position = pos
	add_child(g)

	# Escudo base con 5 barras verticales forjadas
	for bz in [-0.024, -0.012, 0.0, 0.012, 0.024]:
		var alto_b := 0.068 - absf(bz) * 0.65
		_caja(g, Vector3(0.002, -0.004, bz), Vector3(0.006, alto_b, 0.007), mat_oro)

	# Marco lateral/inferior del escudo en V
	_caja(g, Vector3(0.003, -0.026, -0.016), Vector3(0.007, 0.007, 0.036), mat_oro, Vector3(-28, 0, 0))
	_caja(g, Vector3(0.003, -0.026, 0.016), Vector3(0.007, 0.007, 0.036), mat_oro, Vector3(28, 0, 0))

	# Corona superior de 3 puntas y joya central
	_caja(g, Vector3(0.003, 0.034, 0.0), Vector3(0.007, 0.008, 0.034), mat_oro)
	_esfera(g, Vector3(0.004, 0.044, 0.0), 0.0065, mat_oro)
	_esfera(g, Vector3(0.004, 0.040, -0.014), 0.0045, mat_oro)
	_esfera(g, Vector3(0.004, 0.040, 0.014), 0.0045, mat_oro)

	# Orejitas de Uma en las esquinas superiores
	for lado_z in [-1.0, 1.0]:
		_caja(g, Vector3(0.002, 0.034, lado_z * 0.034), Vector3(0.006, 0.020, 0.014), mat_oro, Vector3(lado_z * -28.0, 0, 0))
		_caja(g, Vector3(0.004, 0.033, lado_z * 0.033), Vector3(0.005, 0.011, 0.007), mat_osc, Vector3(lado_z * -28.0, 0, 0))

	# Adornos curvos laterales (crines doradas del emblema)
	for lado_z in [-1.0, 1.0]:
		_toro(g, Vector3(0.002, -0.008, lado_z * 0.036), 0.014, 0.020, mat_oro, Vector3(0, 0, 90))
		_caja(g, Vector3(0.002, -0.028, lado_z * 0.030), Vector3(0.006, 0.016, 0.008), mat_oro, Vector3(lado_z * 32.0, 0, 0))

	# Letra "T" gótica forjada en el centro (fondo oscuro + barra superior y vertical doradas en relieve)
	_caja(g, Vector3(0.005, -0.002, 0.0), Vector3(0.004, 0.038, 0.032), mat_osc)
	_caja(g, Vector3(0.007, 0.014, 0.0), Vector3(0.005, 0.008, 0.030), mat_oro)
	_caja(g, Vector3(0.007, -0.003, 0.0), Vector3(0.005, 0.030, 0.009), mat_oro)
	_caja(g, Vector3(0.007, -0.017, 0.008), Vector3(0.005, 0.007, 0.018), mat_oro, Vector3(20, 0, 0))

func _construir_zanahoria_arcoiris(pos: Vector3, mat_oro: Material):
	# Zanahoria gema prismática arcoíris en relieve 3D en el costado -X (fiel a Carat)
	var g := Node3D.new()
	g.position = pos
	g.rotation_degrees = Vector3(0, 0, -14)
	add_child(g)

	var mat_borde := _mat(Color(0.24, 0.08, 0.14), 0.45, 0.1)
	var mat_verde := _mat(Color(0.26, 0.86, 0.34), 0.32, 0.05, 0.15)
	var mat_verde_claro := _mat(Color(0.56, 0.96, 0.38), 0.30, 0.05, 0.18)

	# Base/contorno oscuro grueso detrás de la gema
	_cilindro(g, Vector3(0.002, -0.008, 0), 0.025, 0.007, 0.060, mat_borde, Vector3.ZERO, 6).scale = Vector3(0.45, 1.0, 1.0)
	_cilindro(g, Vector3(0.002, 0.028, 0), 0.013, 0.025, 0.016, mat_borde, Vector3.ZERO, 6).scale = Vector3(0.45, 1.0, 1.0)

	# Facetas arcoíris cristalinas del cuerpo de la zanahoria
	var facetas = [
		{"p": Vector3(-0.004, 0.016, -0.008), "s": Vector3(0.010, 0.024, 0.016), "c": Color(0.95, 0.92, 0.30)}, # Amarillo
		{"p": Vector3(-0.004, 0.014, 0.008), "s": Vector3(0.010, 0.024, 0.016), "c": Color(0.98, 0.58, 0.22)},  # Naranja
		{"p": Vector3(-0.005, -0.003, -0.007), "s": Vector3(0.010, 0.022, 0.014), "c": Color(0.36, 0.92, 0.62)}, # Verde-aqua
		{"p": Vector3(-0.005, -0.003, 0.007), "s": Vector3(0.010, 0.022, 0.014), "c": Color(0.96, 0.42, 0.56)},  # Rosa
		{"p": Vector3(-0.004, -0.020, 0.0), "s": Vector3(0.009, 0.018, 0.015), "c": Color(0.32, 0.62, 0.98)}     # Azul punta
	]
	for f in facetas:
		_caja(g, f["p"], f["s"], _mat(f["c"], 0.16, 0.12, 0.28))

	# 3 esferas doradas brillantes en el cuello
	for bz in [-0.011, 0.0, 0.011]:
		_esfera(g, Vector3(-0.006, 0.032, bz), 0.0062, mat_oro)

	# 3 hojas verdes en abanico arriba
	for ang_h in [-26.0, 0.0, 26.0]:
		var mat_h := mat_verde_claro if ang_h == 0.0 else mat_verde
		_caja(g, Vector3(-0.004, 0.048, sin(deg_to_rad(ang_h)) * 0.012), Vector3(0.007, 0.026, 0.012), mat_h, Vector3(ang_h, 0, 0))
