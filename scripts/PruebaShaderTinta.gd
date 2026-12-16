extends Node3D

const SHADER_TINTA = preload("res://shaders/tinta_bendy.gdshader")
const SHADER_CHIBI_TINTA = preload("res://shaders/uma_chibi_tinta_parcial.gdshader")
const ESCENA_CHIBI = preload("res://escenas/personaje_chibi_3d.tscn")
const SCRIPT_CHIBI_FULL = preload("res://scripts/PersonajeChibi3D_Full.gd")

var _mat_tinta: ShaderMaterial = null
var _mat_tinta_charco: ShaderMaterial = null
var _mats_chibi_tinta: Array[ShaderMaterial] = []
var _chibi_prueba: Node3D = null
var _slider_chibi: HSlider = null
var _camara: Camera3D = null
var _pivote_cam: Node3D = null
var _rot_x: float = -0.35
var _rot_y: float = 0.45
var _dist_cam: float = 7.5
var _arrastrando: bool = false

func _ready():
	_construir_entorno()
	_construir_objetos_prueba()
	_construir_chibi_prueba()
	_construir_camara()
	_construir_hud()

func _construir_entorno():
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.05, 0.035, 0.02)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.38, 0.27, 0.12)
	env.ambient_light_energy = 0.55
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var dir := DirectionalLight3D.new()
	dir.rotation_degrees = Vector3(-48, 35, 0)
	dir.light_color = Color(1.0, 0.82, 0.48)
	dir.light_energy = 1.15
	add_child(dir)

	var l1 := OmniLight3D.new()
	l1.position = Vector3(-3.0, 3.4, 2.5)
	l1.light_color = Color(1.0, 0.78, 0.36)
	l1.light_energy = 2.6
	l1.omni_range = 14.0
	add_child(l1)

	var l2 := OmniLight3D.new()
	l2.position = Vector3(3.2, 2.6, -1.8)
	l2.light_color = Color(1.0, 0.72, 0.30)
	l2.light_energy = 2.0
	l2.omni_range = 12.0
	add_child(l2)

	# Suelo de madera sepia de contraste
	var mat_madera := StandardMaterial3D.new()
	mat_madera.albedo_color = Color(0.30, 0.20, 0.09)
	mat_madera.roughness = 0.86
	var suelo := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(14.0, 0.2, 14.0)
	suelo.mesh = sm
	suelo.position = Vector3(0, -0.1, 0)
	suelo.material_override = mat_madera
	add_child(suelo)

func _construir_objetos_prueba():
	_mat_tinta = ShaderMaterial.new()
	_mat_tinta.shader = SHADER_TINTA

	_mat_tinta_charco = _mat_tinta.duplicate() as ShaderMaterial
	_mat_tinta_charco.set_shader_parameter("velocidad_flujo", Vector3(0.18, 0.05, 0.14))
	_mat_tinta_charco.set_shader_parameter("desplazamiento_vertice", 0.018)

	# 1. Charco en el suelo
	var charco := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(7.5, 5.5)
	pm.subdivide_width = 48
	pm.subdivide_depth = 48
	charco.mesh = pm
	charco.position = Vector3(0.0, 0.02, 0.4)
	charco.material_override = _mat_tinta_charco
	add_child(charco)

	# 2. Esfera de tinta orgánica
	var esfera := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.85
	sp.height = 1.70
	sp.radial_segments = 64
	sp.rings = 40
	esfera.mesh = sp
	esfera.position = Vector3(-1.8, 1.05, 0.3)
	esfera.material_override = _mat_tinta
	add_child(esfera)

	# 3. Cilindro / Tubería cubierta de tinta
	var cil := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.55
	cm.bottom_radius = 0.55
	cm.height = 2.4
	cm.radial_segments = 48
	cm.rings = 24
	cil.mesh = cm
	cil.position = Vector3(0.2, 1.2, -0.3)
	cil.material_override = _mat_tinta
	add_child(cil)

	# 4. Cubo subdividido
	var cubo := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.3, 1.3, 1.3)
	bm.subdivide_width = 16
	bm.subdivide_height = 16
	bm.subdivide_depth = 16
	cubo.mesh = bm
	cubo.position = Vector3(2.1, 0.85, 0.5)
	cubo.rotation_degrees = Vector3(0, 28, 0)
	cubo.material_override = _mat_tinta
	add_child(cubo)

	# 5. Pared trasera con tinta chorreando
	var pared := MeshInstance3D.new()
	var pbm := BoxMesh.new()
	pbm.size = Vector3(8.5, 3.6, 0.25)
	pbm.subdivide_width = 32
	pbm.subdivide_height = 20
	pared.mesh = pbm
	pared.position = Vector3(0.0, 1.8, -2.5)
	pared.material_override = _mat_tinta
	add_child(pared)

func _construir_chibi_prueba():
	_mats_chibi_tinta.clear()
	_chibi_prueba = ESCENA_CHIBI.instantiate()
	_chibi_prueba.set_script(SCRIPT_CHIBI_FULL)
	add_child(_chibi_prueba)
	_chibi_prueba.position = Vector3(0.0, 0.02, 1.55)
	_chibi_prueba.configurar(1, "Prueba Tinta", 0, false)
	_chibi_prueba.establecer_sentado(false)
	_chibi_prueba.establecer_animacion("idle")

	for m in _chibi_prueba.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if not mi or not mi.mesh:
			continue
		for s in range(mi.mesh.get_surface_count()):
			var mat := mi.get_active_material(s)
			if mat is ShaderMaterial:
				var sm_orig := mat as ShaderMaterial
				var sp_path := sm_orig.shader.resource_path if sm_orig.shader else ""
				if sp_path.ends_with("uma_outline.gdshader") or sp_path.ends_with("uma_chibi_face.gdshader") or sp_path.ends_with("uma_expresion_atlas.gdshader"):
					continue
				var nuevo := ShaderMaterial.new()
				nuevo.shader = SHADER_CHIBI_TINTA
				nuevo.set_shader_parameter("albedo_tex", sm_orig.get_shader_parameter("albedo_tex"))
				var ht = sm_orig.get_shader_parameter("has_texture")
				nuevo.set_shader_parameter("has_texture", ht if ht != null else true)
				var ac = sm_orig.get_shader_parameter("albedo_color")
				nuevo.set_shader_parameter("albedo_color", ac if ac != null else Color.WHITE)
				var asc = sm_orig.get_shader_parameter("alpha_scissor")
				nuevo.set_shader_parameter("alpha_scissor", asc if asc != null else 0.35)
				nuevo.set_shader_parameter("chibi_base_y", 0.02)
				nuevo.set_shader_parameter("chibi_altura", 1.25)
				nuevo.set_shader_parameter("progreso_tinta", 0.45)
				mi.set_surface_override_material(s, nuevo)
				_mats_chibi_tinta.append(nuevo)
			elif mat is StandardMaterial3D:
				var st := mat as StandardMaterial3D
				var nuevo := ShaderMaterial.new()
				nuevo.shader = SHADER_CHIBI_TINTA
				nuevo.set_shader_parameter("albedo_tex", st.albedo_texture)
				nuevo.set_shader_parameter("has_texture", st.albedo_texture != null)
				nuevo.set_shader_parameter("albedo_color", st.albedo_color)
				nuevo.set_shader_parameter("chibi_base_y", 0.02)
				nuevo.set_shader_parameter("chibi_altura", 1.25)
				nuevo.set_shader_parameter("progreso_tinta", 0.45)
				mi.set_surface_override_material(s, nuevo)
				_mats_chibi_tinta.append(nuevo)

func _set_chibi_param(nombre: String, val):
	for m in _mats_chibi_tinta:
		if is_instance_valid(m):
			m.set_shader_parameter(nombre, val)

func _animar_eliminacion_chibi():
	if _slider_chibi:
		_slider_chibi.value = 0.0
	_set_chibi_param("progreso_tinta", 0.0)
	if is_instance_valid(_chibi_prueba):
		_chibi_prueba.establecer_expresion("aturdido")
	var tw := create_tween()
	tw.tween_method(func(t: float):
		_set_chibi_param("progreso_tinta", t)
		if _slider_chibi:
			_slider_chibi.set_value_no_signal(t)
	, 0.0, 1.0, 2.4).set_trans(Tween.TRANS_SINE)

func _construir_camara():
	_pivote_cam = Node3D.new()
	_pivote_cam.position = Vector3(0.0, 1.1, 0.0)
	add_child(_pivote_cam)

	_camara = Camera3D.new()
	_camara.fov = 55.0
	_camara.current = true
	_pivote_cam.add_child(_camara)
	_actualizar_camara()

func _actualizar_camara():
	_pivote_cam.rotation = Vector3(_rot_x, _rot_y, 0.0)
	_camara.position = Vector3(0.0, 0.0, _dist_cam)

func _construir_hud():
	var cl := CanvasLayer.new()
	add_child(cl)

	var pc := PanelContainer.new()
	pc.position = Vector2(16, 16)
	cl.add_child(pc)

	var vb := VBoxContainer.new()
	vb.custom_minimum_size = Vector2(260, 0)
	pc.add_child(vb)

	var tit := Label.new()
	tit.text = "PRUEBA SHADER TINTA BENDY\n(Click der/izq + arrastrar = orbitar | Rueda = zoom)"
	tit.add_theme_font_size_override("font_size", 13)
	vb.add_child(tit)

	_agregar_slider(vb, "Rugosidad", 0.0, 0.5, 0.04, func(v: float):
		_mat_tinta.set_shader_parameter("rugosidad", v)
		_mat_tinta_charco.set_shader_parameter("rugosidad", v)
	)
	_agregar_slider(vb, "Fuerza Bump", 0.0, 1.5, 0.55, func(v: float):
		_mat_tinta.set_shader_parameter("fuerza_bump", v)
		_mat_tinta_charco.set_shader_parameter("fuerza_bump", v)
	)
	_agregar_slider(vb, "Escala Ruido", 0.4, 8.0, 2.4, func(v: float):
		_mat_tinta.set_shader_parameter("escala_ruido", v)
		_mat_tinta_charco.set_shader_parameter("escala_ruido", v)
	)
	_agregar_slider(vb, "Velocidad Goteo", -1.2, 1.2, -0.35, func(v: float):
		_mat_tinta.set_shader_parameter("velocidad_flujo", Vector3(0.08, v, 0.12))
	)
	_agregar_slider(vb, "Relieve Vértices", 0.0, 0.15, 0.025, func(v: float):
		_mat_tinta.set_shader_parameter("desplazamiento_vertice", v)
	)
	_agregar_slider(vb, "Brillo Borde (Rim)", 0.0, 1.5, 0.35, func(v: float):
		_mat_tinta.set_shader_parameter("intensidad_rim", v)
		_mat_tinta_charco.set_shader_parameter("intensidad_rim", v)
		_set_chibi_param("intensidad_rim", v)
	)

	var sep := HSeparator.new()
	vb.add_child(sep)

	var lbl_chibi := Label.new()
	lbl_chibi.text = "PRUEBA EN CHIBI (PARCIAL):"
	lbl_chibi.add_theme_font_size_override("font_size", 12)
	vb.add_child(lbl_chibi)

	_slider_chibi = _agregar_slider(vb, "Cobertura Chibi", 0.0, 1.0, 0.45, func(v: float):
		_set_chibi_param("progreso_tinta", v)
	)

	var hb_modos := HBoxContainer.new()
	vb.add_child(hb_modos)
	for par in [["Sube", 0], ["Cae", 1], ["Manchas", 2]]:
		var b := Button.new()
		b.text = str(par[0])
		var modo_id := int(par[1])
		b.pressed.connect(func(): _set_chibi_param("modo_cobertura", modo_id))
		hb_modos.add_child(b)

	var btn_elim := Button.new()
	btn_elim.text = "Animar Eliminación (0 -> 100%)"
	btn_elim.pressed.connect(_animar_eliminacion_chibi)
	vb.add_child(btn_elim)

func _agregar_slider(padre: Control, nombre: String, mn: float, mx: float, ini: float, cb: Callable) -> HSlider:
	var lbl := Label.new()
	lbl.text = "%s: %.2f" % [nombre, ini]
	lbl.add_theme_font_size_override("font_size", 12)
	padre.add_child(lbl)

	var sl := HSlider.new()
	sl.min_value = mn
	sl.max_value = mx
	sl.step = 0.01
	sl.value = ini
	sl.value_changed.connect(func(v: float):
		lbl.text = "%s: %.2f" % [nombre, v]
		cb.call(v)
	)
	padre.add_child(sl)
	return sl

func _unhandled_input(event: InputEvent):
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT:
			_arrastrando = mb.pressed
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_dist_cam = maxf(2.5, _dist_cam - 0.5)
			_actualizar_camara()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_dist_cam = minf(15.0, _dist_cam + 0.5)
			_actualizar_camara()
	elif event is InputEventMouseMotion and _arrastrando:
		var mm := event as InputEventMouseMotion
		_rot_y -= mm.relative.x * 0.008
		_rot_x = clampf(_rot_x - mm.relative.y * 0.008, -1.35, 0.35)
		_actualizar_camara()
