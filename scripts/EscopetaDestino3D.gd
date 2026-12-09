extends Node3D

# Escopeta "Destino" (inspirada en Graves de League of Legends / Aguas Turbias).
# Orientada hacia +Z, centro de agarre en (0, 0, 0), longitud ~1.08m.

func _ready():
	_construir_destino()

func _mat(color: Color, roughness: float = 0.36, metallic: float = 0.35, emision: float = 0.0) -> StandardMaterial3D:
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

func _cilindro(padre: Node3D, pos: Vector3, r_top: float, r_bot: float, alto: float, mat: Material, rot_deg: Vector3 = Vector3.ZERO, segs: int = 20) -> MeshInstance3D:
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

func _construir_destino():
	var mat_madera := _mat(Color(0.32, 0.16, 0.09), 0.65, 0.05)
	var mat_hierro := _mat(Color(0.16, 0.18, 0.21), 0.34, 0.78)
	var mat_bronce := _mat(Color(0.82, 0.60, 0.24), 0.28, 0.85)
	var mat_cobre := _mat(Color(0.68, 0.36, 0.18), 0.32, 0.78)
	var mat_cartucho := _mat(Color(0.84, 0.18, 0.16), 0.42, 0.10)
	var mat_ambar := _mat(Color(1.0, 0.68, 0.18), 0.22, 0.10, 0.85)
	var mat_boca := _mat(Color(0.05, 0.05, 0.06), 0.85, 0.0)

	# 1. Culata robusta de caoba con cantonera de bronce
	_caja(self, Vector3(0, -0.045, -0.26), Vector3(0.078, 0.115, 0.28), mat_madera, Vector3(12, 0, 0))
	_caja(self, Vector3(0, -0.072, -0.405), Vector3(0.084, 0.130, 0.025), mat_bronce, Vector3(12, 0, 0))
	# Empuñadura trasera inclinada
	_caja(self, Vector3(0, -0.095, -0.14), Vector3(0.062, 0.125, 0.075), mat_madera, Vector3(-22, 0, 0))

	# 2. Cajón de mecanismos de hierro pavonado + guardamonte grande de bronce
	_caja(self, Vector3(0, 0.006, 0.02), Vector3(0.098, 0.125, 0.28), mat_hierro)
	_caja(self, Vector3(0, 0.074, 0.02), Vector3(0.086, 0.022, 0.26), mat_bronce)
	# Guardamonte y gatillo
	_caja(self, Vector3(0, -0.076, -0.02), Vector3(0.028, 0.016, 0.11), mat_bronce)
	_caja(self, Vector3(0, -0.052, 0.030), Vector3(0.028, 0.052, 0.016), mat_bronce)
	_caja(self, Vector3(0, -0.048, -0.015), Vector3(0.012, 0.036, 0.014), mat_cobre, Vector3(18, 0, 0))

	# 3. Tambor rotatorio de cobre/bronce característico de "Destino" con cartuchos visibles
	_cilindro(self, Vector3(0, 0.015, 0.04), 0.068, 0.068, 0.14, mat_cobre, Vector3(90, 0, 0), 14)
	for i in range(6):
		var ang := float(i) * (TAU / 6.0)
		var cx := cos(ang) * 0.046
		var cy := 0.015 + sin(ang) * 0.046
		_cilindro(self, Vector3(cx, cy, 0.04), 0.015, 0.015, 0.146, mat_cartucho, Vector3(90, 0, 0), 10)
	# Núcleo brillante ámbar en los costados del tambor
	_cilindro(self, Vector3(0.054, 0.015, 0.04), 0.014, 0.014, 0.022, mat_ambar, Vector3(0, 0, 90), 12)
	_cilindro(self, Vector3(-0.054, 0.015, 0.04), 0.014, 0.014, 0.022, mat_ambar, Vector3(0, 0, 90), 12)

	# 4. Guardamanos inferior de madera y bronce
	_caja(self, Vector3(0, -0.046, 0.30), Vector3(0.088, 0.055, 0.28), mat_madera)
	_caja(self, Vector3(0, -0.046, 0.44), Vector3(0.094, 0.060, 0.035), mat_bronce)

	# 5. Doble cañón ancho lado a lado con boquillas acampanadas de bronce
	for bx in [-0.030, 0.030]:
		_cilindro(self, Vector3(bx, 0.024, 0.38), 0.027, 0.027, 0.48, mat_hierro, Vector3(90, 0, 0), 16)
		_cilindro(self, Vector3(bx, 0.024, 0.605), 0.036, 0.028, 0.055, mat_bronce, Vector3(90, 0, 0), 16)
		_cilindro(self, Vector3(bx, 0.024, 0.630), 0.026, 0.026, 0.012, mat_boca, Vector3(90, 0, 0), 14)

	# Puente central y abrazaderas de bronce uniendo ambos cañones
	_caja(self, Vector3(0, 0.024, 0.38), Vector3(0.022, 0.042, 0.44), mat_hierro)
	_caja(self, Vector3(0, 0.024, 0.28), Vector3(0.118, 0.064, 0.038), mat_bronce)
	_caja(self, Vector3(0, 0.024, 0.50), Vector3(0.118, 0.064, 0.038), mat_bronce)

	# Mira frontal de bronce con punto ámbar
	_caja(self, Vector3(0, 0.062, 0.57), Vector3(0.018, 0.024, 0.028), mat_bronce)
	_cilindro(self, Vector3(0, 0.076, 0.57), 0.006, 0.006, 0.012, mat_ambar, Vector3.ZERO, 10)
