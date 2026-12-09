extends Node3D

# Modelos 3D estilizados de los 7 objetos usables del juego.
# Cada modelo se construye apoyado sobre y = 0, proporcionado a ~0.16-0.22m para la mesa.

static func crear_objeto(tipo: String, mostrar_bala_en_bola: String = "") -> Node3D:
	var raiz := Node3D.new()
	raiz.name = "Obj_" + tipo
	match tipo:
		"LUPA":
			_construir_bola_adivinacion(raiz, mostrar_bala_en_bola)
		"PRESION":
			_construir_gadget_presion(raiz)
		"ZANAHORIA":
			_construir_pastel_zanahoria(raiz)
		"REFRESCO":
			_construir_refresco(raiz)
		"SALTAR":
			_construir_cadenas(raiz)
		"TELEFONO":
			_construir_telefono_antiguo(raiz)
		"INVERSOR":
			_construir_inversor_dj(raiz)
		"HERRADURA":
			_construir_herradura_suerte(raiz)
		"ARPON":
			_construir_arpon_aguas_turbias(raiz)
	return raiz

static func _mat(color: Color, roughness: float = 0.38, metallic: float = 0.10, emision: float = 0.0, alpha: float = 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color.r, color.g, color.b, alpha)
	m.roughness = roughness
	m.metallic = metallic
	if alpha < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emision > 0.0:
		m.emission_enabled = true
		m.emission = color * emision
	return m

static func _caja(p: Node3D, pos: Vector3, size: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	p.add_child(mi)
	return mi

static func _cil(p: Node3D, pos: Vector3, rt: float, rb: float, h: float, mat: Material, rot_deg: Vector3 = Vector3.ZERO, segs: int = 20) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = rt
	cm.bottom_radius = rb
	cm.height = h
	cm.radial_segments = segs
	mi.mesh = cm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	p.add_child(mi)
	return mi

static func _esf(p: Node3D, pos: Vector3, r: float, mat: Material, esc: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	mi.mesh = sm
	mi.position = pos
	mi.scale = esc
	mi.material_override = mat
	p.add_child(mi)
	return mi

static func _toro(p: Node3D, pos: Vector3, ri: float, ro: float, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = ri
	tm.outer_radius = ro
	mi.mesh = tm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	p.add_child(mi)
	return mi

static func _construir_bola_adivinacion(p: Node3D, mostrar_bala: String = ""):
	var mat_oro := _mat(Color(0.95, 0.76, 0.22), 0.25, 0.75)
	var mat_azul := _mat(Color(0.16, 0.22, 0.44), 0.45, 0.2)
	var mat_cristal := _mat(Color(0.45, 0.85, 0.98), 0.08, 0.05, 0.15, 0.36)

	_cil(p, Vector3(0, 0.015, 0), 0.070, 0.080, 0.030, mat_azul)
	_cil(p, Vector3(0, 0.040, 0), 0.054, 0.068, 0.024, mat_oro)
	_toro(p, Vector3(0, 0.055, 0), 0.046, 0.058, mat_oro)

	var centro_bala := Node3D.new()
	centro_bala.name = "CentroBala"
	centro_bala.position = Vector3(0, 0.120, 0)
	p.add_child(centro_bala)

	if mostrar_bala != "":
		var col_b := Color(0.95, 0.22, 0.25) if mostrar_bala == "CARGADA" else Color(0.55, 0.62, 0.72)
		var mat_b := _mat(col_b, 0.28, 0.25, 0.45)
		_cil(centro_bala, Vector3.ZERO, 0.018, 0.018, 0.065, mat_b, Vector3(0, 0, 25))
		_cil(centro_bala, Vector3(0, -0.026, 0), 0.019, 0.019, 0.016, mat_oro, Vector3(0, 0, 25))

	var esfera := _esf(p, Vector3(0, 0.120, 0), 0.076, mat_cristal)
	esfera.sorting_offset = 1.0

static func _construir_gadget_presion(p: Node3D):
	# Gadget potenciador acoplable al cañón de la escopeta (abrazadera + boquilla amplificadora X2)
	var mat_rojo := _mat(Color(0.94, 0.26, 0.24), 0.28, 0.20)
	var mat_oro := _mat(Color(0.96, 0.78, 0.24), 0.22, 0.76)
	var mat_osc := _mat(Color(0.16, 0.18, 0.22), 0.45, 0.35)
	var mat_energia := _mat(Color(1.0, 0.38, 0.18), 0.15, 0.0, 1.15)

	# Anillo/abrazadera central que se desliza sobre el cañón (+Z)
	_cil(p, Vector3(0, 0.055, 0), 0.048, 0.048, 0.115, mat_osc, Vector3(90, 0, 0))
	_toro(p, Vector3(0, 0.055, -0.045), 0.044, 0.055, mat_oro, Vector3(90, 0, 0))
	_toro(p, Vector3(0, 0.055, 0.045), 0.044, 0.055, mat_oro, Vector3(90, 0, 0))

	# Dos cápsulas de presión laterales rojas con núcleos brillantes
	for lx in [-0.058, 0.058]:
		_cil(p, Vector3(lx, 0.055, 0), 0.020, 0.020, 0.095, mat_rojo, Vector3(90, 0, 0))
		_esf(p, Vector3(lx, 0.055, 0.048), 0.016, mat_energia)
		_caja(p, Vector3(lx * 0.5, 0.055, 0), Vector3(0.036, 0.020, 0.045), mat_oro)

	# Aleta superior con indicador luminoso X2
	_caja(p, Vector3(0, 0.108, 0), Vector3(0.028, 0.022, 0.075), mat_rojo)
	_esf(p, Vector3(0, 0.122, 0.015), 0.012, mat_energia)

static func _construir_pastel_zanahoria(p: Node3D):
	var mat_plato := _mat(Color(0.96, 0.96, 0.97), 0.25, 0.05)
	var mat_carne := _mat(Color(0.48, 0.25, 0.15), 0.65)
	var mat_salsa := _mat(Color(0.56, 0.16, 0.10), 0.18)
	var mat_nar := _mat(Color(0.98, 0.52, 0.16), 0.40)
	var mat_verde := _mat(Color(0.24, 0.68, 0.26), 0.60)
	var mat_maiz := _mat(Color(0.98, 0.82, 0.22), 0.45)
	var mat_tomate := _mat(Color(0.92, 0.20, 0.16), 0.22)

	_cil(p, Vector3(0, 0.008, 0), 0.105, 0.082, 0.016, mat_plato)
	_toro(p, Vector3(0, 0.014, 0), 0.095, 0.106, mat_plato)
	_cil(p, Vector3(0.015, 0.032, 0.0), 0.058, 0.062, 0.032, mat_carne)
	_esf(p, Vector3(0.025, 0.038, 0.015), 0.044, mat_salsa, Vector3(1.1, 0.45, 1.0))

	_cil(p, Vector3(0.012, 0.088, 0.0), 0.024, 0.018, 0.088, mat_nar)
	_esf(p, Vector3(0.012, 0.132, 0.0), 0.023, mat_nar, Vector3(1.0, 0.42, 1.0))
	_cil(p, Vector3(0.012, 0.142, 0.0), 0.008, 0.008, 0.012, mat_verde)

	_esf(p, Vector3(-0.045, 0.030, -0.032), 0.022, mat_verde)
	_esf(p, Vector3(-0.056, 0.026, -0.015), 0.018, mat_verde)
	for mz in [Vector3(-0.055, 0.020, 0.015), Vector3(-0.042, 0.020, 0.024), Vector3(-0.060, 0.020, 0.030)]:
		_esf(p, mz, 0.009, mat_maiz)
	_esf(p, Vector3(-0.035, 0.026, 0.052), 0.015, mat_tomate)
	_esf(p, Vector3(-0.010, 0.026, 0.060), 0.015, mat_tomate)

static func _construir_refresco(p: Node3D):
	var mat_azul := _mat(Color(0.22, 0.66, 0.94), 0.25, 0.35)
	var mat_nar := _mat(Color(0.98, 0.54, 0.14), 0.32, 0.10)
	var mat_blanco := _mat(Color(0.96, 0.97, 0.99), 0.30, 0.15)
	var mat_metal := _mat(Color(0.82, 0.85, 0.90), 0.20, 0.80)

	_cil(p, Vector3(0, 0.010, 0), 0.044, 0.040, 0.020, mat_metal)
	_cil(p, Vector3(0, 0.080, 0), 0.046, 0.046, 0.125, mat_azul)
	_cil(p, Vector3(0, 0.082, 0), 0.047, 0.047, 0.056, mat_blanco)
	_cil(p, Vector3(0, 0.082, 0), 0.0475, 0.0475, 0.024, mat_nar)
	_cil(p, Vector3(0, 0.150, 0), 0.040, 0.046, 0.018, mat_metal)
	_toro(p, Vector3(0.010, 0.162, 0), 0.008, 0.014, mat_metal)

static func _construir_cadenas(p: Node3D):
	# Grilletes horizontales listos para rodear las muñecas del personaje
	var mat_metal := _mat(Color(0.70, 0.74, 0.80), 0.26, 0.78)
	_toro(p, Vector3(-0.052, 0.0, 0), 0.025, 0.036, mat_metal)
	_toro(p, Vector3(0.052, 0.0, 0), 0.025, 0.036, mat_metal)
	_toro(p, Vector3(-0.022, 0.0, 0), 0.009, 0.016, mat_metal, Vector3(90, 0, 0))
	_toro(p, Vector3(0.0, 0.0, 0), 0.009, 0.016, mat_metal)
	_toro(p, Vector3(0.022, 0.0, 0), 0.009, 0.016, mat_metal, Vector3(90, 0, 0))

static func _construir_telefono_antiguo(p: Node3D):
	# Dividido en ParteFija (base + dial) y Auricular (desmontable para que lo tome el personaje)
	var mat_negro := _mat(Color(0.15, 0.16, 0.19), 0.35, 0.25)
	var mat_oro := _mat(Color(0.88, 0.70, 0.24), 0.26, 0.76)
	var mat_cable := _mat(Color(0.72, 0.18, 0.18), 0.45)

	var parte_fija := Node3D.new()
	parte_fija.name = "ParteFija"
	p.add_child(parte_fija)

	_caja(parte_fija, Vector3(0, 0.014, 0), Vector3(0.125, 0.022, 0.110), mat_negro)
	_caja(parte_fija, Vector3(0, 0.028, 0), Vector3(0.112, 0.010, 0.098), mat_oro)
	_cil(parte_fija, Vector3(0, 0.072, -0.008), 0.028, 0.044, 0.085, mat_negro)
	_cil(parte_fija, Vector3(0, 0.118, -0.008), 0.014, 0.024, 0.016, mat_oro)
	_caja(parte_fija, Vector3(0, 0.134, -0.008), Vector3(0.052, 0.012, 0.012), mat_oro)

	_cil(parte_fija, Vector3(0, 0.056, 0.046), 0.034, 0.034, 0.014, mat_oro, Vector3(72, 0, 0))
	for i in range(8):
		var a := float(i) * (TAU / 8.0)
		_esf(parte_fija, Vector3(cos(a) * 0.022, 0.056 + sin(a) * 0.020, 0.053), 0.0045, mat_negro)

	for cy in range(5):
		_toro(parte_fija, Vector3(-0.072, 0.036 + float(cy) * 0.020, 0.005), 0.006, 0.011, mat_cable, Vector3(90, 0, 0))

	# Auricular independiente para animar la llamada
	var auricular := Node3D.new()
	auricular.name = "Auricular"
	auricular.position = Vector3(0, 0.148, -0.008)
	p.add_child(auricular)

	_cil(auricular, Vector3.ZERO, 0.014, 0.014, 0.125, mat_negro, Vector3(0, 0, 90))
	for lx in [-0.068, 0.068]:
		_cil(auricular, Vector3(lx, 0, 0), 0.016, 0.016, 0.018, mat_oro, Vector3(0, 0, 90))
		_cil(auricular, Vector3(lx * 1.12, -0.016, 0), 0.022, 0.014, 0.020, mat_negro)

static func _construir_inversor_dj(p: Node3D):
	# Consola DJ dividida en cuerpo fijo + PlatoIzq + PlatoDer giratorios independientes
	var mat_base := _mat(Color(0.14, 0.15, 0.18), 0.42, 0.25)
	var mat_plato := _mat(Color(0.08, 0.09, 0.11), 0.25, 0.40)
	var mat_aro := _mat(Color(0.84, 0.86, 0.90), 0.20, 0.80)
	var mat_rojo := _mat(Color(0.95, 0.24, 0.26), 0.30, 0.0, 0.45)
	var mat_azul := _mat(Color(0.22, 0.72, 0.98), 0.30, 0.0, 0.45)
	var mat_naranja := _mat(Color(0.98, 0.62, 0.16), 0.30, 0.0, 0.45)

	_caja(p, Vector3(0, 0.014, 0), Vector3(0.195, 0.026, 0.115), mat_base)
	_caja(p, Vector3(0, 0.028, 0.018), Vector3(0.014, 0.008, 0.008), mat_aro)
	_esf(p, Vector3(0, 0.028, -0.028), 0.006, mat_naranja)
	_esf(p, Vector3(-0.012, 0.028, -0.012), 0.005, mat_azul)
	_esf(p, Vector3(0.012, 0.028, -0.012), 0.005, mat_rojo)

	for lx in [-0.058, 0.058]:
		for px in [-0.016, 0.0, 0.016]:
			_caja(p, Vector3(lx + px, 0.028, 0.038), Vector3(0.011, 0.005, 0.011), mat_rojo if lx < 0 else mat_azul)

		var plato := Node3D.new()
		plato.name = "PlatoIzq" if lx < 0 else "PlatoDer"
		plato.position = Vector3(lx, 0.031, -0.008)
		p.add_child(plato)
		_cil(plato, Vector3(0, -0.002, 0), 0.034, 0.036, 0.008, mat_aro)
		_cil(plato, Vector3(0, 0.002, 0), 0.030, 0.030, 0.006, mat_plato)
		_cil(plato, Vector3(0, 0.005, 0), 0.008, 0.008, 0.004, mat_aro)
		# Marca blanca en el borde del disco para que se note el giro al animarlo
		_caja(plato, Vector3(0.020, 0.006, 0), Vector3(0.014, 0.002, 0.004), mat_aro)

static func _construir_herradura_suerte(p: Node3D):
	# Herradura dorada de la suerte (objeto único de la Habitación del Equipo Spica)
	var mat_oro := _mat(Color(0.98, 0.80, 0.22), 0.22, 0.88, 0.22)
	var mat_clavo := _mat(Color(0.32, 0.26, 0.18), 0.45, 0.70)
	var mat_gema := _mat(Color(0.30, 0.92, 0.55), 0.15, 0.20, 0.65)
	var mat_cojin := _mat(Color(0.55, 0.12, 0.18), 0.78, 0.05)

	# Pequeña almohadilla roja debajo para que luzca sobre el tapete
	_caja(p, Vector3(0, 0.008, 0), Vector3(0.15, 0.016, 0.15), mat_cojin)

	# Arco de la herradura en 9 segmentos curvos sobre la almohadilla
	var radio := 0.052
	for i in range(9):
		var t := float(i) / 8.0
		var ang := lerpf(-PI * 0.72, PI * 0.72, t)
		var x := sin(ang) * radio
		var z := -cos(ang) * radio
		_caja(p, Vector3(x, 0.025, z), Vector3(0.020, 0.014, 0.022), mat_oro, Vector3(0, -rad_to_deg(ang), 0))
		if i in [1, 3, 5, 7]:
			_cil(p, Vector3(x, 0.033, z), 0.003, 0.003, 0.004, mat_clavo)
	# Emblema verde Tracen en la punta superior
	_esf(p, Vector3(0, 0.033, -radio), 0.008, mat_gema)

static func _construir_arpon_aguas_turbias(p: Node3D):
	# Arpón espectral de hueso y acero (objeto único del Muelle de Aguas Turbias)
	var mat_madera := _mat(Color(0.34, 0.22, 0.14), 0.70, 0.05)
	var mat_acero := _mat(Color(0.38, 0.44, 0.48), 0.30, 0.80)
	var mat_espectral := _mat(Color(0.16, 0.94, 0.68), 0.20, 0.10, 0.85)
	var mat_hueso := _mat(Color(0.86, 0.82, 0.70), 0.55, 0.05)

	# Mango de madera con anilla trasera
	_cil(p, Vector3(0, 0.020, 0.035), 0.012, 0.014, 0.13, mat_madera, Vector3(90, 0, 0))
	_cil(p, Vector3(0, 0.020, 0.102), 0.018, 0.018, 0.010, mat_acero, Vector3(90, 0, 0))
	# Guarda de hueso y runa espectral
	_caja(p, Vector3(0, 0.022, -0.026), Vector3(0.052, 0.018, 0.018), mat_hueso)
	_esf(p, Vector3(0, 0.032, -0.026), 0.009, mat_espectral)
	# Punta de arpón con lengüetas laterales
	_cil(p, Vector3(0, 0.022, -0.068), 0.002, 0.018, 0.075, mat_acero, Vector3(-90, 0, 0), 8)
	_caja(p, Vector3(-0.015, 0.022, -0.048), Vector3(0.024, 0.007, 0.014), mat_espectral, Vector3(0, 35, 0))
	_caja(p, Vector3(0.015, 0.022, -0.048), Vector3(0.024, 0.007, 0.014), mat_espectral, Vector3(0, -35, 0))
