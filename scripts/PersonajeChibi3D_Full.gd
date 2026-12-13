extends CharacterBody3D

@onready var modelo_raiz: Node3D = $ModeloRaiz
@onready var label_nombre: Label3D = $LabelNombre

const VELOCIDAD_MOV: float = 5.8
const GRAVEDAD: float = 18.0
const ALTURA_CHIBI_OBJETIVO: float = 1.25
const SHADER_OUTLINE = preload("res://shaders/uma_outline.gdshader")
const SHADER_EXPRESION = preload("res://shaders/uma_expresion_atlas.gdshader")
const SHADER_FACE = preload("res://shaders/uma_chibi_face.gdshader")
const SHADER_BODY = preload("res://shaders/uma_chibi_toon.gdshader")

var _mat_ojos: ShaderMaterial = null
var _mat_boca: ShaderMaterial = null
var _mat_ceja_l: ShaderMaterial = null
var _mat_ceja_r: ShaderMaterial = null
var _mat_outline_compartido: ShaderMaterial = null
static var _cache_mat_body: Dictionary = {}

var id_jugador: int = 1
var nombre_jugador: String = "Entrenador"
var personaje_idx: int = 0
var es_local: bool = false
var esta_sentado: bool = false
var usar_movimiento_fp: bool = false
var yaw_movimiento_fp: float = 0.0

var _tiempo_anim: float = 0.0
var _cuerpo_visual: Node3D = null
var _ya_configurado: bool = false

var _esqueleto: Skeleton3D = null
var _huesos: Dictionary = {} # nombre -> int
var _huesos_falda_frente: Array[String] = []
var _huesos_falda_lado: Array[String] = []
var _huesos_falda_punta: Array[String] = []
var _rest_rots: Dictionary = {} # int -> Quaternion
var _global_rest_bases: Dictionary = {} # int -> Basis
var _anim_actual: String = "idle_lobby"
var _tiempo_en_anim: float = 0.0
var _acum_anim_delta: float = 0.0

func _ready():
	call_deferred("_construir_si_falta")

func _construir_si_falta():
	if not _ya_configurado:
		_construir_placeholder_chibi()

func configurar(id_p: int, nom: String, char_idx: int, local: bool = false):
	_ya_configurado = true
	id_jugador = id_p
	nombre_jugador = nom
	personaje_idx = clampi(char_idx, 0, Network.CATALOGO_PERSONAJES.size() - 1)
	es_local = local
	if label_nombre:
		label_nombre.text = nombre_jugador
	_construir_placeholder_chibi()

func establecer_texto_extra(texto_extra: String):
	if not label_nombre: return
	if texto_extra == "":
		label_nombre.text = nombre_jugador
	else:
		label_nombre.text = "%s\n%s" % [nombre_jugador, texto_extra]

func establecer_sentado(sentado: bool):
	esta_sentado = sentado
	velocity = Vector3.ZERO
	if _cuerpo_visual:
		_cuerpo_visual.position.y = -0.22 if sentado else 0.0

func _construir_placeholder_chibi():
	if not modelo_raiz: return
	for c in modelo_raiz.get_children():
		c.queue_free()

	var info = Network.CATALOGO_PERSONAJES[personaje_idx]
	var ruta_pmx: String = str(info.get("modelo_pmx", ""))
	if ruta_pmx != "" and ResourceLoader.exists(ruta_pmx):
		var escena_pmx = Network.cache_modelos_personajes.get(ruta_pmx)
		if not escena_pmx:
			escena_pmx = load(ruta_pmx)
			Network.cache_modelos_personajes[ruta_pmx] = escena_pmx
		if escena_pmx is PackedScene:
			var inst: Node3D = escena_pmx.instantiate()
			inst.name = "ChibiPMX"
			_cuerpo_visual = Node3D.new()
			_cuerpo_visual.name = "ChibiPMXContenedor"
			modelo_raiz.add_child(_cuerpo_visual)
			_cuerpo_visual.add_child(inst)
			_normalizar_y_estilizar_pmx(inst)
			return
	var col_ropa: Color = info["color_primario"]
	var col_pelo: Color = info["color_pelo"]
	var col_piel := Color(1.0, 0.89, 0.82)

	var mat_ropa := StandardMaterial3D.new()
	mat_ropa.albedo_color = col_ropa
	mat_ropa.roughness = 0.55

	var mat_pelo := StandardMaterial3D.new()
	mat_pelo.albedo_color = col_pelo
	mat_pelo.roughness = 0.6

	var mat_piel := StandardMaterial3D.new()
	mat_piel.albedo_color = col_piel
	mat_piel.roughness = 0.7

	var mat_oreja_in := StandardMaterial3D.new()
	mat_oreja_in.albedo_color = Color(0.98, 0.65, 0.75)

	_cuerpo_visual = Node3D.new()
	_cuerpo_visual.name = "ChibiPlaceholder"
	modelo_raiz.add_child(_cuerpo_visual)

	# Cuerpo chibi
	var cuerpo := MeshInstance3D.new()
	var m_cuerpo := CapsuleMesh.new()
	m_cuerpo.radius = 0.28
	m_cuerpo.height = 0.72
	cuerpo.mesh = m_cuerpo
	cuerpo.position = Vector3(0, 0.42, 0)
	cuerpo.material_override = mat_ropa
	_cuerpo_visual.add_child(cuerpo)

	# Cabeza grande chibi
	var cabeza := MeshInstance3D.new()
	var m_cabeza := SphereMesh.new()
	m_cabeza.radius = 0.34
	m_cabeza.height = 0.64
	cabeza.mesh = m_cabeza
	cabeza.position = Vector3(0, 1.02, 0)
	cabeza.material_override = mat_piel
	_cuerpo_visual.add_child(cabeza)

	# Cabello (casquete superior)
	var pelo := MeshInstance3D.new()
	var m_pelo := SphereMesh.new()
	m_pelo.radius = 0.355
	m_pelo.height = 0.50
	pelo.mesh = m_pelo
	pelo.position = Vector3(0, 1.11, -0.03)
	pelo.material_override = mat_pelo
	_cuerpo_visual.add_child(pelo)

	# Dos orejas de Uma
	for lado in [-1.0, 1.0]:
		var oreja := MeshInstance3D.new()
		var m_or := CylinderMesh.new()
		m_or.top_radius = 0.01
		m_or.bottom_radius = 0.08
		m_or.height = 0.30
		oreja.mesh = m_or
		oreja.position = Vector3(lado * 0.17, 1.44, 0.02)
		oreja.rotation_degrees = Vector3(6, 0, -lado * 18)
		oreja.material_override = mat_pelo
		_cuerpo_visual.add_child(oreja)

		var oreja_in := MeshInstance3D.new()
		var m_orin := CylinderMesh.new()
		m_orin.top_radius = 0.005
		m_orin.bottom_radius = 0.045
		m_orin.height = 0.18
		oreja_in.mesh = m_orin
		oreja_in.position = Vector3(lado * 0.17, 1.41, 0.055)
		oreja_in.rotation_degrees = Vector3(6, 0, -lado * 18)
		oreja_in.material_override = mat_oreja_in
		_cuerpo_visual.add_child(oreja_in)

	# Ojos simples para saber hacia dónde mira (+Z)
	var mat_ojo := StandardMaterial3D.new()
	mat_ojo.albedo_color = Color(0.1, 0.1, 0.15)
	for lado in [-1.0, 1.0]:
		var ojo := MeshInstance3D.new()
		var m_ojo := SphereMesh.new()
		m_ojo.radius = 0.045
		m_ojo.height = 0.11
		ojo.mesh = m_ojo
		ojo.position = Vector3(lado * 0.11, 1.00, 0.30)
		ojo.material_override = mat_ojo
		_cuerpo_visual.add_child(ojo)

	# Cola trasera (-Z)
	var cola := MeshInstance3D.new()
	var m_cola := CapsuleMesh.new()
	m_cola.radius = 0.08
	m_cola.height = 0.36
	cola.mesh = m_cola
	cola.position = Vector3(0, 0.38, -0.30)
	cola.rotation_degrees = Vector3(50, 0, 0)
	cola.material_override = mat_pelo
	_cuerpo_visual.add_child(cola)

func _normalizar_y_estilizar_pmx(raiz_pmx: Node3D):
	_mat_ojos = null
	_mat_boca = null
	_mat_ceja_l = null
	_mat_ceja_r = null

	if not _mat_outline_compartido:
		_mat_outline_compartido = ShaderMaterial.new()
		_mat_outline_compartido.shader = SHADER_OUTLINE
		_mat_outline_compartido.set_shader_parameter("outline_color", Color(0.10, 0.08, 0.12, 1.0))
		# Reducido un 25% respecto a 0.0065 para suavizar las líneas del cel shading
		_mat_outline_compartido.set_shader_parameter("outline_width", 0.0049)

	var meshes: Array[MeshInstance3D] = []
	_recolectar_meshes(raiz_pmx, meshes)
	if meshes.is_empty(): return

	var aabb_total := AABB()
	var primero := true
	for mi in meshes:
		if mi.mesh:
			var local_aabb = mi.mesh.get_aabb()
			if primero:
				aabb_total = local_aabb
				primero = false
			else:
				aabb_total = aabb_total.merge(local_aabb)

		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var surf_count = mi.mesh.get_surface_count() if mi.mesh else 0
		for s in range(surf_count):
			var surf_nom: String = str(mi.mesh.surface_get_name(s)).to_lower()
			var mat_orig = mi.get_active_material(s)
			var tex_orig: Texture2D = mat_orig.albedo_texture if (mat_orig is BaseMaterial3D) else null
			var col_orig: Color = mat_orig.albedo_color if (mat_orig is BaseMaterial3D) else Color.WHITE

			if "cheek" in surf_nom:
				var mat_toon := StandardMaterial3D.new()
				mat_toon.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
				mat_toon.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
				mat_toon.cull_mode = BaseMaterial3D.CULL_DISABLED
				mat_toon.roughness = 1.0
				mat_toon.metallic = 0.0
				mat_toon.albedo_texture = tex_orig
				mat_toon.albedo_color = col_orig
				mat_toon.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				mat_toon.blend_mode = BaseMaterial3D.BLEND_MODE_MUL
				mat_toon.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				mi.set_surface_override_material(s, mat_toon)
				if mi.mesh and mi.mesh.surface_get_material(s) == null:
					mi.mesh.surface_set_material(s, mat_toon)
			elif "eye" in surf_nom or "mayu" in surf_nom or "mouth" in surf_nom:
				var mat_exp := ShaderMaterial.new()
				mat_exp.shader = SHADER_EXPRESION
				mat_exp.set_shader_parameter("albedo_tex", tex_orig)
				mat_exp.set_shader_parameter("albedo_color", col_orig)
				mat_exp.set_shader_parameter("uv_offset", Vector2.ZERO)
				if "mayu" in surf_nom:
					mat_exp.set_shader_parameter("cell_size", Vector2(0.25, 0.25))
					mat_exp.set_shader_parameter("cell_inset", Vector2(0.004, 0.004))
				else:
					mat_exp.set_shader_parameter("cell_size", Vector2(0.25, 0.125))
					mat_exp.set_shader_parameter("cell_inset", Vector2(0.003, 0.003))
				if "eye" in surf_nom:
					_mat_ojos = mat_exp
				elif "mouth" in surf_nom:
					_mat_boca = mat_exp
				elif "mayu_l" in surf_nom:
					_mat_ceja_l = mat_exp
				elif "mayu_r" in surf_nom:
					_mat_ceja_r = mat_exp
				mi.set_surface_override_material(s, mat_exp)
				if mi.mesh and mi.mesh.surface_get_material(s) == null:
					mi.mesh.surface_set_material(s, mat_exp)
			elif "face" in surf_nom:
				var mat_face := ShaderMaterial.new()
				mat_face.shader = SHADER_FACE
				mat_face.set_shader_parameter("albedo_tex", tex_orig)
				mat_face.set_shader_parameter("albedo_color", col_orig)
				mi.set_surface_override_material(s, mat_face)
				if mi.mesh and mi.mesh.surface_get_material(s) == null:
					mi.mesh.surface_set_material(s, mat_face)
			else:
				var cache_key := "%s_%s" % [str(tex_orig.get_rid().get_id() if tex_orig else 0), col_orig.to_html(true)]
				var mat_body: ShaderMaterial = _cache_mat_body.get(cache_key)
				if not mat_body:
					mat_body = ShaderMaterial.new()
					mat_body.shader = SHADER_BODY
					mat_body.set_shader_parameter("has_texture", tex_orig != null)
					if tex_orig != null:
						mat_body.set_shader_parameter("albedo_tex", tex_orig)
					mat_body.set_shader_parameter("albedo_color", col_orig)
					mat_body.set_shader_parameter("alpha_scissor", 0.35 if tex_orig != null else 0.0)
					if not OS.has_feature("web"):
						mat_body.next_pass = _mat_outline_compartido
					_cache_mat_body[cache_key] = mat_body
				mi.set_surface_override_material(s, mat_body)
				if mi.mesh and mi.mesh.surface_get_material(s) == null:
					mi.mesh.surface_set_material(s, mat_body)

	if aabb_total.size.y > 0.001:
		var factor = ALTURA_CHIBI_OBJETIVO / aabb_total.size.y
		raiz_pmx.scale = Vector3.ONE * factor
		raiz_pmx.position.y = -aabb_total.position.y * factor
		raiz_pmx.rotation.y = 0.0

	_esqueleto = _buscar_esqueleto(raiz_pmx)
	_huesos.clear()
	_huesos_falda_frente.clear()
	_huesos_falda_lado.clear()
	_huesos_falda_punta.clear()
	_rest_rots.clear()
	_global_rest_bases.clear()
	if _esqueleto:
		var nombres_clave = [
			"Hip", "Waist", "Chest", "Neck", "Head",
			"Arm_L", "Elbow_L", "Wrist_L",
			"Arm_R", "Elbow_R", "Wrist_R",
			"Thigh_L", "Knee_L", "Ankle_L",
			"Thigh_R", "Knee_R", "Ankle_R"
		]
		for nom_h in nombres_clave:
			var idx = _esqueleto.find_bone(nom_h)
			if idx != -1:
				_huesos[nom_h] = idx
				_rest_rots[idx] = _esqueleto.get_bone_rest(idx).basis.get_rotation_quaternion()
				_global_rest_bases[idx] = _esqueleto.get_bone_global_rest(idx).basis.orthonormalized()
		# Detectar huesos de falda/bata para evitar que las piernas los traspasen al sentarse
		for idx in _esqueleto.get_bone_count():
			var bname: String = _esqueleto.get_bone_name(idx)
			if not bname.contains("Skirt"):
				continue
			if bname.ends_with("_00"):
				if bname.contains("_F") or bname.contains("_FL") or bname.contains("_FR"):
					_huesos[bname] = idx
					_huesos_falda_frente.append(bname)
				elif bname.contains("_L_") or bname.contains("_R_"):
					_huesos[bname] = idx
					_huesos_falda_lado.append(bname)
			elif bname.ends_with("_01") and (bname.contains("_F") or bname.contains("_FL") or bname.contains("_FR")):
				_huesos[bname] = idx
				_huesos_falda_punta.append(bname)
			if _huesos.has(bname):
				_rest_rots[idx] = _esqueleto.get_bone_rest(idx).basis.get_rotation_quaternion()
				_global_rest_bases[idx] = _esqueleto.get_bone_global_rest(idx).basis.orthonormalized()
	establecer_animacion(_anim_actual)

func _buscar_esqueleto(nodo: Node) -> Skeleton3D:
	if nodo is Skeleton3D:
		return nodo
	for h in nodo.get_children():
		var res = _buscar_esqueleto(h)
		if res: return res
	return null

func establecer_animacion(nombre_anim: String):
	_anim_actual = nombre_anim
	_tiempo_en_anim = 0.0
	esta_sentado = nombre_anim.begins_with("sentado_")
	match nombre_anim:
		"sentado_apuntar", "sentado_bola_adivinar", "sentado_acoplar_gadget", "sentado_gesto_senalar", "sentado_gesto_negar_x", "sentado_gesto_67":
			establecer_expresion("seria")
		"sentado_dano":
			establecer_expresion("impacto")
		"sentado_comer", "sentado_refresco", "sentado_inversor_dj":
			establecer_expresion("emocionada")
		"sentado_gesto_dap":
			establecer_expresion("feliz")
		"sentado_cadenas_atado":
			establecer_expresion("triste")
		"sentado_cadenas_soltar", "sentado_telefono":
			establecer_expresion("sorpresa")
		"t_pose":
			establecer_expresion("aturdida")
		_:
			establecer_expresion("normal")

func _rotar_hueso(nombre: String, euler_deg: Vector3, peso_lerp: float = 1.0):
	if not _esqueleto or not _huesos.has(nombre): return
	var idx: int = _huesos[nombre]
	var rest_q: Quaternion = _rest_rots.get(idx, Quaternion.IDENTITY)
	var g_rest: Basis = _global_rest_bases.get(idx, Basis.IDENTITY)
	var char_b := Basis.from_euler(Vector3(deg_to_rad(euler_deg.x), deg_to_rad(euler_deg.y), deg_to_rad(euler_deg.z)))
	var local_b := g_rest.inverse() * char_b * g_rest
	var objetivo := rest_q * local_b.get_rotation_quaternion()
	if peso_lerp >= 0.99:
		_esqueleto.set_bone_pose_rotation(idx, objetivo)
	else:
		var actual := _esqueleto.get_bone_pose_rotation(idx)
		_esqueleto.set_bone_pose_rotation(idx, actual.slerp(objetivo, peso_lerp))

func _aplicar_falda_reposo(s: float):
	for h in _huesos_falda_frente:
		_rotar_hueso(h, Vector3.ZERO, s)
	for h in _huesos_falda_lado:
		_rotar_hueso(h, Vector3.ZERO, s)
	for h in _huesos_falda_punta:
		_rotar_hueso(h, Vector3.ZERO, s)

func _aplicar_pose_sentado_inferior(s: float):
	_rotar_hueso("Hip", Vector3(0, 0, 0), s)
	_rotar_hueso("Thigh_L", Vector3(-76.0, 4.0, -2.0), s)
	_rotar_hueso("Knee_L", Vector3(76.0, 0, 0), s)
	_rotar_hueso("Thigh_R", Vector3(-76.0, -4.0, 2.0), s)
	_rotar_hueso("Knee_R", Vector3(76.0, 0, 0), s)
	# Levantar falda/bata frontal y lateral para evitar clipping con las piernas
	for h in _huesos_falda_frente:
		var yaw_f := 0.0
		if h.contains("_FL") or h.contains("_FLL"):
			yaw_f = 10.0
		elif h.contains("_FR") or h.contains("_FRR"):
			yaw_f = -10.0
		_rotar_hueso(h, Vector3(-74.0, yaw_f, 0.0), s)
	for h in _huesos_falda_lado:
		var roll_l := -24.0 if h.contains("_L_") else 24.0
		_rotar_hueso(h, Vector3(-38.0, 0.0, roll_l), s)
	for h in _huesos_falda_punta:
		_rotar_hueso(h, Vector3(28.0, 0.0, 0.0), s)

const GESTOS_DURACION := {
	"sentado_gesto_senalar": 2.4,
	"sentado_gesto_negar_x": 2.4,
	"sentado_gesto_67": 2.4,
	"sentado_gesto_dap": 2.4,
}

func _actualizar_animacion_esqueleto(delta: float):
	if not _esqueleto: return
	if _expr_temporal_activa:
		_expr_temporal_timer -= delta
		if _expr_temporal_timer <= 0.0:
			_expr_temporal_activa = false
			establecer_expresion("normal")
	_tiempo_en_anim += delta
	if GESTOS_DURACION.has(_anim_actual) and _tiempo_en_anim >= float(GESTOS_DURACION[_anim_actual]):
		establecer_animacion("sentado_idle")
		return
	var t := _tiempo_en_anim
	var s := clampf(delta * 12.0, 0.0, 1.0)

	match _anim_actual:
		"idle_lobby":
			_aplicar_falda_reposo(s)
			var resp := sin(t * 2.4) * 2.2
			_rotar_hueso("Hip", Vector3(0, 0, 0), s)
			_rotar_hueso("Waist", Vector3(resp * 0.4, 0, 0), s)
			_rotar_hueso("Chest", Vector3(resp, 0, 0), s)
			_rotar_hueso("Neck", Vector3(0, 0, 0), s)
			_rotar_hueso("Head", Vector3(sin(t * 1.8) * 2.5, sin(t * 0.9) * 3.0, 0), s)
			# Bajar brazos de T-pose de forma natural
			_rotar_hueso("Arm_L", Vector3(0, 0, -62.0 + sin(t * 2.4) * 2.0), s)
			_rotar_hueso("Elbow_L", Vector3(0, -14.0, -8.0), s)
			_rotar_hueso("Arm_R", Vector3(0, 0, 62.0 - sin(t * 2.4) * 2.0), s)
			_rotar_hueso("Elbow_R", Vector3(0, 14.0, 8.0), s)
			_rotar_hueso("Thigh_L", Vector3(0, 0, -3.0), s)
			_rotar_hueso("Knee_L", Vector3(0, 0, 0), s)
			_rotar_hueso("Thigh_R", Vector3(0, 0, 3.0), s)
			_rotar_hueso("Knee_R", Vector3(0, 0, 0), s)

		"caminar_lobby":
			_aplicar_falda_reposo(s)
			var ciclo := t * 8.5
			var paso := sin(ciclo)
			var paso_cos := cos(ciclo)
			_rotar_hueso("Hip", Vector3(0, paso * 4.0, 0), s)
			_rotar_hueso("Waist", Vector3(6.0, -paso * 3.0, 0), s)
			_rotar_hueso("Chest", Vector3(4.0, -paso * 4.0, 0), s)
			_rotar_hueso("Head", Vector3(-6.0, paso * 2.0, 0), s)
			# Brazos alternados
			_rotar_hueso("Arm_L", Vector3(0, paso * 34.0, -58.0), s)
			_rotar_hueso("Elbow_L", Vector3(0, -22.0 - maxf(0.0, -paso) * 18.0, 0), s)
			_rotar_hueso("Arm_R", Vector3(0, paso * 34.0, 58.0), s)
			_rotar_hueso("Elbow_R", Vector3(0, 22.0 + maxf(0.0, paso) * 18.0, 0), s)
			# Piernas alternadas
			_rotar_hueso("Thigh_L", Vector3(-paso * 36.0, 0, 0), s)
			_rotar_hueso("Knee_L", Vector3(maxf(0.0, -paso_cos) * 42.0, 0, 0), s)
			_rotar_hueso("Thigh_R", Vector3(paso * 36.0, 0, 0), s)
			_rotar_hueso("Knee_R", Vector3(maxf(0.0, paso_cos) * 42.0, 0, 0), s)

		"sentado_idle":
			_aplicar_pose_sentado_inferior(s)
			# Parte superior con respiración tranquila y manos sobre la mesa
			var resp := sin(t * 2.2) * 2.0
			_rotar_hueso("Waist", Vector3(4.0 + resp * 0.4, 0, 0), s)
			_rotar_hueso("Chest", Vector3(4.0 + resp, 0, 0), s)
			_rotar_hueso("Neck", Vector3(0, 0, 0), s)
			_rotar_hueso("Head", Vector3(-4.0 + sin(t * 1.6) * 2.0, sin(t * 0.8) * 3.5, 0), s)
			_rotar_hueso("Arm_L", Vector3(0, -42.0, -46.0), s)
			_rotar_hueso("Elbow_L", Vector3(0, -36.0, 12.0), s)
			_rotar_hueso("Wrist_L", Vector3.ZERO, s)
			_rotar_hueso("Arm_R", Vector3(0, 42.0, 46.0), s)
			_rotar_hueso("Elbow_R", Vector3(0, 36.0, -12.0), s)
			_rotar_hueso("Wrist_R", Vector3.ZERO, s)

		"sentado_apuntar":
			_aplicar_pose_sentado_inferior(s)
			# Brazos levantados sujetando y apuntando el arma al frente
			_rotar_hueso("Waist", Vector3(6.0, -6.0, 0), s)
			_rotar_hueso("Chest", Vector3(6.0, -8.0, 0), s)
			_rotar_hueso("Arm_L", Vector3(0, -72.0, -28.0), s)
			_rotar_hueso("Elbow_L", Vector3(0, -42.0, 14.0), s)
			_rotar_hueso("Arm_R", Vector3(0, 72.0, 28.0), s)
			_rotar_hueso("Elbow_R", Vector3(0, 36.0, -14.0), s)
			# Después de 0.5 segundos, gira e inclina levemente la cabeza
			var factor_cabeza := clampf((t - 0.5) / 0.35, 0.0, 1.0)
			_rotar_hueso("Neck", Vector3(0, 6.0 * factor_cabeza, 0), s)
			_rotar_hueso("Head", Vector3(-4.0 * factor_cabeza, 18.0 * factor_cabeza, -10.0 * factor_cabeza), s)

		"sentado_dano":
			_aplicar_pose_sentado_inferior(s)
			# Retroceso brusco hacia atrás con decaimiento suave
			var impacto := exp(-t * 3.5)
			_rotar_hueso("Waist", Vector3(-24.0 * impacto, 0, 0), s)
			_rotar_hueso("Chest", Vector3(-28.0 * impacto, 0, sin(t * 22.0) * 6.0 * impacto), s)
			_rotar_hueso("Neck", Vector3(-12.0 * impacto, 0, 0), s)
			_rotar_hueso("Head", Vector3(-22.0 * impacto, sin(t * 28.0) * 10.0 * impacto, 0), s)
			_rotar_hueso("Arm_L", Vector3(0, -24.0 * impacto, -25.0 - 30.0 * (1.0 - impacto)), s)
			_rotar_hueso("Elbow_L", Vector3(0, -20.0, 0), s)
			_rotar_hueso("Arm_R", Vector3(0, 24.0 * impacto, 25.0 + 30.0 * (1.0 - impacto)), s)
			_rotar_hueso("Elbow_R", Vector3(0, 20.0, 0), s)

		"sentado_comer":
			_aplicar_pose_sentado_inferior(s)
			# Mano izquierda sostiene el plato de pastel de zanahoria al frente mientras la derecha come
			if t < 0.55:
				var f := clampf(t / 0.55, 0.0, 1.0)
				_rotar_hueso("Waist", Vector3(4.0, 0, 0), s)
				_rotar_hueso("Chest", Vector3(6.0, -4.0 * f, 0), s)
				_rotar_hueso("Neck", Vector3(4.0 * f, 0, 0), s)
				_rotar_hueso("Head", Vector3(10.0 * f, -4.0 * f, 0), s)
				_rotar_hueso("Arm_L", Vector3(0, -56.0, -36.0), s)
				_rotar_hueso("Elbow_L", Vector3(0, -46.0, 14.0), s)
				_rotar_hueso("Arm_R", Vector3(-28.0 * f, 64.0 * f + 24.0 * (1.0 - f), 46.0 - 24.0 * f), s)
				_rotar_hueso("Elbow_R", Vector3(-40.0 * f, 62.0 * f + 24.0 * (1.0 - f), -22.0 * f), s)
			elif t < 1.55:
				establecer_expresion("feliz")
				var masc := sin((t - 0.55) * 16.0)
				_rotar_hueso("Waist", Vector3(4.0, 0, 0), s)
				_rotar_hueso("Chest", Vector3(4.0 + masc * 1.5, -4.0, 0), s)
				_rotar_hueso("Neck", Vector3(4.0, 0, 0), s)
				_rotar_hueso("Head", Vector3(10.0 + masc * 5.0, -4.0, masc * 2.5), s)
				_rotar_hueso("Arm_L", Vector3(0, -56.0, -36.0), s)
				_rotar_hueso("Elbow_L", Vector3(0, -46.0, 14.0), s)
				_rotar_hueso("Arm_R", Vector3(-30.0 + masc * 6.0, 66.0, 22.0), s)
				_rotar_hueso("Elbow_R", Vector3(-44.0 + masc * 8.0, 66.0, -24.0), s)
			else:
				establecer_expresion("feliz")
				var f_sat := clampf((t - 1.55) / 0.45, 0.0, 1.0)
				var suspiro := sin((t - 1.55) * 3.0) * 2.5
				_rotar_hueso("Waist", Vector3(-4.0 * f_sat, 0, 0), s)
				_rotar_hueso("Chest", Vector3(-6.0 * f_sat + suspiro, 0, 0), s)
				_rotar_hueso("Neck", Vector3(-4.0 * f_sat, 0, 0), s)
				_rotar_hueso("Head", Vector3(-6.0 * f_sat + suspiro, 0, 8.0 * f_sat), s)
				_rotar_hueso("Arm_L", Vector3(0, -56.0, -36.0), s)
				_rotar_hueso("Elbow_L", Vector3(0, -46.0, 14.0), s)
				_rotar_hueso("Arm_R", Vector3(-12.0, 52.0, 38.0), s)
				_rotar_hueso("Elbow_R", Vector3(-18.0, 64.0, -26.0), s)

		"sentado_bola_adivinar":
			_aplicar_pose_sentado_inferior(s)
			if t > 1.1:
				establecer_expresion("sorpresa")
			var orb := t * 4.2
			var osc_x := sin(orb) * 14.0
			var osc_z := cos(orb) * 12.0
			_rotar_hueso("Waist", Vector3(8.0, 0, 0), s)
			_rotar_hueso("Chest", Vector3(10.0, 0, 0), s)
			_rotar_hueso("Neck", Vector3(6.0, 0, 0), s)
			_rotar_hueso("Head", Vector3(14.0, sin(t * 1.8) * 5.0, 0), s)
			# Ambas manos rodean la bola de adivinación girando alrededor
			_rotar_hueso("Arm_L", Vector3(osc_x, -64.0, -34.0 + osc_z * 0.5), s)
			_rotar_hueso("Elbow_L", Vector3(osc_z, -52.0 - cos(orb) * 12.0, 18.0), s)
			_rotar_hueso("Arm_R", Vector3(-osc_x, 64.0, 34.0 + osc_z * 0.5), s)
			_rotar_hueso("Elbow_R", Vector3(-osc_z, 52.0 + cos(orb) * 12.0, -18.0), s)

		"sentado_refresco":
			_aplicar_pose_sentado_inferior(s)
			if t < 0.65:
				# Destapar el refresco con ambas manos al frente
				var tir := sin(clampf((t - 0.25) / 0.35, 0.0, 1.0) * PI)
				_rotar_hueso("Waist", Vector3(6.0, 0, 0), s)
				_rotar_hueso("Chest", Vector3(6.0, 0, 0), s)
				_rotar_hueso("Neck", Vector3(4.0, 0, 0), s)
				_rotar_hueso("Head", Vector3(10.0, 0, 0), s)
				_rotar_hueso("Arm_L", Vector3(0, -64.0, -36.0), s)
				_rotar_hueso("Elbow_L", Vector3(0, -48.0, 14.0), s)
				_rotar_hueso("Arm_R", Vector3(-16.0 * tir, 62.0, 34.0 - 18.0 * tir), s)
				_rotar_hueso("Elbow_R", Vector3(-20.0 * tir, 52.0, -18.0 - 16.0 * tir), s)
			elif t < 1.55:
				# Inclinar hacia atrás y beber
				establecer_expresion("feliz")
				var f_beb := clampf((t - 0.65) / 0.3, 0.0, 1.0)
				_rotar_hueso("Waist", Vector3(-8.0 * f_beb, 0, 0), s)
				_rotar_hueso("Chest", Vector3(-10.0 * f_beb, -4.0, 0), s)
				_rotar_hueso("Neck", Vector3(-8.0 * f_beb, 0, 0), s)
				_rotar_hueso("Head", Vector3(-22.0 * f_beb, 0, -6.0 * f_beb), s)
				_rotar_hueso("Arm_L", Vector3(0, -32.0, -52.0), s)
				_rotar_hueso("Elbow_L", Vector3(0, -24.0, 10.0), s)
				_rotar_hueso("Arm_R", Vector3(-36.0 * f_beb, 68.0, 20.0), s)
				_rotar_hueso("Elbow_R", Vector3(-42.0 * f_beb, 64.0, -26.0), s)
			else:
				# Secuencia final con las manos para expulsar la bala de la escopeta
				establecer_expresion("seria")
				var t_bombeo := t - 1.55
				var bombeo := sin(minf(t_bombeo, 0.8) * (PI / 0.4))
				_rotar_hueso("Waist", Vector3(6.0, -8.0, 0), s)
				_rotar_hueso("Chest", Vector3(8.0, -10.0, 0), s)
				_rotar_hueso("Neck", Vector3(0, 6.0, 0), s)
				_rotar_hueso("Head", Vector3(4.0, 10.0, 0), s)
				_rotar_hueso("Arm_L", Vector3(0, -72.0 + 24.0 * maxf(0.0, bombeo), -28.0), s)
				_rotar_hueso("Elbow_L", Vector3(0, -40.0 - 28.0 * maxf(0.0, bombeo), 14.0), s)
				_rotar_hueso("Arm_R", Vector3(0, 68.0, 30.0), s)
				_rotar_hueso("Elbow_R", Vector3(0, 42.0, -16.0), s)

		"sentado_cadenas_atado":
			_aplicar_pose_sentado_inferior(s)
			var resp := sin(t * 2.2) * 2.0
			var tiron := pow(maxf(0.0, sin(t * 2.4)), 6.0) * 4.0
			_rotar_hueso("Waist", Vector3(6.0 + resp * 0.4, 0, 0), s)
			_rotar_hueso("Chest", Vector3(6.0 + resp, 0, 0), s)
			_rotar_hueso("Neck", Vector3(4.0, 0, 0), s)
			_rotar_hueso("Head", Vector3(6.0 + sin(t * 1.6) * 2.0, sin(t * 0.8) * 3.0, -4.0), s)
			# Manos juntas atadas al frente
			_rotar_hueso("Arm_L", Vector3(0, -60.0, -40.0 + tiron), s)
			_rotar_hueso("Elbow_L", Vector3(0, -54.0, 18.0), s)
			_rotar_hueso("Arm_R", Vector3(0, 60.0, 40.0 - tiron), s)
			_rotar_hueso("Elbow_R", Vector3(0, 54.0, -18.0), s)

		"sentado_cadenas_soltar":
			_aplicar_pose_sentado_inferior(s)
			if t < 0.45:
				# Las cadenas se sueltan: abre ligeramente las manos y mira hacia ellas
				var f := clampf(t / 0.45, 0.0, 1.0)
				_rotar_hueso("Waist", Vector3(4.0, 0, 0), s)
				_rotar_hueso("Chest", Vector3(4.0, 0, 0), s)
				_rotar_hueso("Neck", Vector3(6.0 * f, 0, 0), s)
				_rotar_hueso("Head", Vector3(16.0 * f, 0, 0), s)
				_rotar_hueso("Arm_L", Vector3(0, -62.0 + 8.0 * f, -38.0), s)
				_rotar_hueso("Elbow_L", Vector3(0, -48.0 + 8.0 * f, 14.0), s)
				_rotar_hueso("Arm_R", Vector3(0, 62.0 - 8.0 * f, 38.0), s)
				_rotar_hueso("Elbow_R", Vector3(0, 48.0 - 8.0 * f, -14.0), s)
			elif t < 1.85:
				# Mira sus manos girando la cabeza de lado a lado
				var yaw_c := sin((t - 0.45) * 4.6) * 26.0
				_rotar_hueso("Waist", Vector3(4.0, 0, 0), s)
				_rotar_hueso("Chest", Vector3(4.0, 0, 0), s)
				_rotar_hueso("Neck", Vector3(6.0, yaw_c * 0.25, 0), s)
				_rotar_hueso("Head", Vector3(14.0, yaw_c, yaw_c * 0.2), s)
				_rotar_hueso("Arm_L", Vector3(0, -54.0, -38.0), s)
				_rotar_hueso("Elbow_L", Vector3(0, -40.0, 14.0), s)
				_rotar_hueso("Arm_R", Vector3(0, 54.0, 38.0), s)
				_rotar_hueso("Elbow_R", Vector3(0, 40.0, -14.0), s)
			else:
				# Pasa a ver hacia el frente y relaja las manos
				establecer_expresion("normal")
				var f_fin := clampf((t - 1.85) / 0.45, 0.0, 1.0)
				_rotar_hueso("Waist", Vector3(4.0, 0, 0), s)
				_rotar_hueso("Chest", Vector3(4.0, 0, 0), s)
				_rotar_hueso("Neck", Vector3(6.0 * (1.0 - f_fin), 0, 0), s)
				_rotar_hueso("Head", Vector3(14.0 * (1.0 - f_fin) - 4.0 * f_fin, 0, 0), s)
				_rotar_hueso("Arm_L", Vector3(0, lerpf(-54.0, -42.0, f_fin), lerpf(-38.0, -46.0, f_fin)), s)
				_rotar_hueso("Elbow_L", Vector3(0, -38.0, 12.0), s)
				_rotar_hueso("Arm_R", Vector3(0, lerpf(54.0, 42.0, f_fin), lerpf(38.0, 46.0, f_fin)), s)
				_rotar_hueso("Elbow_R", Vector3(0, 38.0, -12.0), s)

		"sentado_telefono":
			_aplicar_pose_sentado_inferior(s)
			var f_tomar := clampf(t / 0.20, 0.0, 1.0)
			var f_subir := clampf((t - 0.18) / 0.42, 0.0, 1.0)
			_rotar_hueso("Waist", Vector3(4.0, -4.0 * f_subir, 0), s)
			_rotar_hueso("Chest", Vector3(4.0, -6.0 * f_subir, 0), s)
			_rotar_hueso("Neck", Vector3(2.0, -4.0 * f_subir, 0), s)
			_rotar_hueso("Head", Vector3(4.0, -6.0 * f_subir, 6.0 * f_subir), s)
			_rotar_hueso("Arm_L", Vector3(0, -34.0, -52.0), s)
			_rotar_hueso("Elbow_L", Vector3(0, -28.0, 10.0), s)
			# Primero alcanza el auricular al frente y luego lo sube junto a la oreja derecha
			var yaw_r := lerpf(42.0, 56.0, f_tomar)
			yaw_r = lerpf(yaw_r, 34.0, f_subir)
			var roll_r := lerpf(46.0, 32.0, f_tomar)
			roll_r = lerpf(roll_r, 14.0, f_subir)
			_rotar_hueso("Arm_R", Vector3(-14.0 * f_subir, yaw_r, roll_r), s)
			_rotar_hueso("Elbow_R", Vector3(-28.0 * f_subir, lerpf(34.0, 68.0, f_subir), 18.0 * f_subir), s)

		"sentado_acoplar_gadget":
			_aplicar_pose_sentado_inferior(s)
			var f_pos := clampf(t / 0.45, 0.0, 1.0)
			var f_gad := clampf((t - 0.50) / 0.65, 0.0, 1.0)
			_rotar_hueso("Waist", Vector3(6.0, 0, 0), s)
			_rotar_hueso("Chest", Vector3(8.0, 5.0 * f_gad, 0), s)
			_rotar_hueso("Neck", Vector3(4.0, 4.0 * f_gad, 0), s)
			_rotar_hueso("Head", Vector3(10.0, 12.0 * f_gad, 0), s)
			# Mano derecha sostiene el cuerpo de la escopeta cerca del pecho
			_rotar_hueso("Arm_R", Vector3(0, lerpf(42.0, 56.0, f_pos), lerpf(46.0, 36.0, f_pos)), s)
			_rotar_hueso("Elbow_R", Vector3(0, lerpf(36.0, 46.0, f_pos), -14.0), s)
			# Mano izquierda toma el gadget abajo y lo lleva extendiéndose hacia la punta del cañón (+X)
			var pitch_l := lerpf(0.0, -18.0, f_gad)
			var yaw_l := lerpf(-34.0, -40.0, f_gad)
			var roll_l := lerpf(-48.0, -20.0, f_gad)
			_rotar_hueso("Arm_L", Vector3(pitch_l, yaw_l, roll_l), s)
			_rotar_hueso("Elbow_L", Vector3(-12.0 * f_gad, lerpf(-34.0, -26.0, f_gad), 18.0), s)

		"sentado_inversor_dj":
			_aplicar_pose_sentado_inferior(s)
			var scratch := sin(t * 10.0) * 14.0
			var ritmo := sin(t * 5.0) * 5.0
			_rotar_hueso("Waist", Vector3(8.0, 0, 0), s)
			_rotar_hueso("Chest", Vector3(10.0, 0, ritmo * 0.6), s)
			_rotar_hueso("Neck", Vector3(6.0, 0, 0), s)
			_rotar_hueso("Head", Vector3(14.0 + abs(ritmo) * 0.8, 0, ritmo), s)
			_rotar_hueso("Arm_L", Vector3(scratch * 0.4, -56.0 - scratch * 0.6, -42.0), s)
			_rotar_hueso("Elbow_L", Vector3(0, -42.0 + scratch, 14.0), s)
			_rotar_hueso("Arm_R", Vector3(-scratch * 0.4, 56.0 - scratch * 0.6, 42.0), s)
			_rotar_hueso("Elbow_R", Vector3(0, 42.0 + scratch, -14.0), s)

		"sentado_gesto_senalar":
			_aplicar_pose_sentado_inferior(s)
			# Solo señalar hacia adelante (la cámara orienta hacia dónde apunta) sin mover la cabeza
			_rotar_hueso("Waist", Vector3(6.0, -8.0, 0), s)
			_rotar_hueso("Chest", Vector3(8.0, -10.0, 0), s)
			_rotar_hueso("Neck", Vector3(0, 0, 0), s)
			_rotar_hueso("Head", Vector3(-2.0, 0, 0), s)
			_rotar_hueso("Arm_L", Vector3(0, -40.0, -48.0), s)
			_rotar_hueso("Elbow_L", Vector3(0, -34.0, 12.0), s)
			_rotar_hueso("Arm_R", Vector3(-6.0, 86.0, 8.0), s)
			_rotar_hueso("Elbow_R", Vector3(0, 8.0, 0), s)

		"sentado_gesto_negar_x":
			_aplicar_pose_sentado_inferior(s)
			var neg := sin(t * 9.0) * 26.0
			_rotar_hueso("Waist", Vector3(4.0, 0, 0), s)
			_rotar_hueso("Chest", Vector3(6.0, 0, 0), s)
			_rotar_hueso("Neck", Vector3(0, neg * 0.25, 0), s)
			_rotar_hueso("Head", Vector3(-2.0, neg, 0), s)
			_rotar_hueso("Arm_L", Vector3(-12.0, -56.0, -18.0), s)
			_rotar_hueso("Elbow_L", Vector3(0, -82.0, 26.0), s)
			_rotar_hueso("Arm_R", Vector3(-12.0, 56.0, 18.0), s)
			_rotar_hueso("Elbow_R", Vector3(0, 82.0, -26.0), s)

		"sentado_gesto_67":
			_aplicar_pose_sentado_inferior(s)
			var ciclo67 := sin(t * 7.5)
			_rotar_hueso("Waist", Vector3(4.0, 0, 0), s)
			_rotar_hueso("Chest", Vector3(5.0, 0, 0), s)
			_rotar_hueso("Neck", Vector3(0, 0, 0), s)
			_rotar_hueso("Head", Vector3(-2.0, 0, 0), s)
			# Mantener brazos estirados al frente y girar solo las muñecas para que las palmas apunten arriba
			_rotar_hueso("Arm_L", Vector3(-4.0, -76.0, -34.0 + ciclo67 * 24.0), s)
			_rotar_hueso("Elbow_L", Vector3(0, -10.0, 4.0), s)
			_rotar_hueso("Wrist_L", Vector3(180.0, 0.0, 0.0), s)
			_rotar_hueso("Arm_R", Vector3(-4.0, 76.0, 34.0 + ciclo67 * 24.0), s)
			_rotar_hueso("Elbow_R", Vector3(0, 10.0, -4.0), s)
			_rotar_hueso("Wrist_R", Vector3(180.0, 0.0, 0.0), s)

		"sentado_gesto_dap":
			_aplicar_pose_sentado_inferior(s)
			# Torso erguido y cabeza visible ligeramente inclinada; brazo izq frente al rostro sin clipping y der extendido arriba
			_rotar_hueso("Waist", Vector3(-4.0, 10.0, -4.0), s)
			_rotar_hueso("Chest", Vector3(-6.0, 14.0, -6.0), s)
			_rotar_hueso("Neck", Vector3(2.0, 16.0, 10.0), s)
			_rotar_hueso("Head", Vector3(4.0, 22.0, 12.0), s)
			_rotar_hueso("Arm_L", Vector3(-26.0, -64.0, 18.0), s)
			_rotar_hueso("Elbow_L", Vector3(-12.0, -88.0, 12.0), s)
			_rotar_hueso("Arm_R", Vector3(-38.0, 18.0, -32.0), s)
			_rotar_hueso("Elbow_R", Vector3(0, 6.0, 0), s)

		"finisher_brazos_abiertos":
			_aplicar_falda_reposo(s)
			_rotar_hueso("Hip", Vector3(0, 0, 0), s)
			_rotar_hueso("Waist", Vector3(-6.0, 0, 0), s)
			_rotar_hueso("Chest", Vector3(-8.0, 0, 0), s)
			_rotar_hueso("Neck", Vector3(0, 0, 0), s)
			_rotar_hueso("Head", Vector3(-4.0, 0, 0), s)
			_rotar_hueso("Arm_L", Vector3(-18.0, -14.0, -24.0), s)
			_rotar_hueso("Elbow_L", Vector3(0, -10.0, -6.0), s)
			_rotar_hueso("Arm_R", Vector3(-18.0, 14.0, 24.0), s)
			_rotar_hueso("Elbow_R", Vector3(0, 10.0, 6.0), s)
			_rotar_hueso("Thigh_L", Vector3(8.0, 0, -6.0), s)
			_rotar_hueso("Knee_L", Vector3(14.0, 0, 0), s)
			_rotar_hueso("Thigh_R", Vector3(8.0, 0, 6.0), s)
			_rotar_hueso("Knee_R", Vector3(14.0, 0, 0), s)

		"finisher_apuntar":
			_aplicar_falda_reposo(s)
			_rotar_hueso("Hip", Vector3(0, -16.0, 0), s)
			_rotar_hueso("Waist", Vector3(6.0, 10.0, 0), s)
			_rotar_hueso("Chest", Vector3(8.0, 14.0, 0), s)
			_rotar_hueso("Neck", Vector3(0, -6.0, 0), s)
			_rotar_hueso("Head", Vector3(4.0, -12.0, 0), s)
			_rotar_hueso("Arm_L", Vector3(16.0, -24.0, -56.0), s)
			_rotar_hueso("Elbow_L", Vector3(0, -18.0, -12.0), s)
			_rotar_hueso("Arm_R", Vector3(-18.0, 74.0, 18.0), s)
			_rotar_hueso("Elbow_R", Vector3(0, 8.0, 0), s)
			_rotar_hueso("Thigh_L", Vector3(6.0, 0, -5.0), s)
			_rotar_hueso("Knee_L", Vector3(8.0, 0, 0), s)
			_rotar_hueso("Thigh_R", Vector3(-12.0, 0, 5.0), s)
			_rotar_hueso("Knee_R", Vector3(18.0, 0, 0), s)

		"finisher_brazos_abiertos":
			_aplicar_falda_reposo(s)
			_rotar_hueso("Hip", Vector3(0, 0, 0), s)
			_rotar_hueso("Waist", Vector3(-6.0, 0, 0), s)
			_rotar_hueso("Chest", Vector3(-8.0, 0, 0), s)
			_rotar_hueso("Neck", Vector3(0, 0, 0), s)
			_rotar_hueso("Head", Vector3(-4.0, 0, 0), s)
			_rotar_hueso("Arm_L", Vector3(-18.0, -14.0, -24.0), s)
			_rotar_hueso("Elbow_L", Vector3(0, -10.0, -6.0), s)
			_rotar_hueso("Arm_R", Vector3(-18.0, 14.0, 24.0), s)
			_rotar_hueso("Elbow_R", Vector3(0, 10.0, 6.0), s)
			_rotar_hueso("Thigh_L", Vector3(8.0, 0, -6.0), s)
			_rotar_hueso("Knee_L", Vector3(14.0, 0, 0), s)
			_rotar_hueso("Thigh_R", Vector3(8.0, 0, 6.0), s)
			_rotar_hueso("Knee_R", Vector3(14.0, 0, 0), s)

		"finisher_apuntar":
			_aplicar_falda_reposo(s)
			_rotar_hueso("Hip", Vector3(0, -16.0, 0), s)
			_rotar_hueso("Waist", Vector3(6.0, 10.0, 0), s)
			_rotar_hueso("Chest", Vector3(8.0, 14.0, 0), s)
			_rotar_hueso("Neck", Vector3(0, -6.0, 0), s)
			_rotar_hueso("Head", Vector3(4.0, -12.0, 0), s)
			_rotar_hueso("Arm_L", Vector3(16.0, -24.0, -56.0), s)
			_rotar_hueso("Elbow_L", Vector3(0, -18.0, -12.0), s)
			_rotar_hueso("Arm_R", Vector3(-18.0, 74.0, 18.0), s)
			_rotar_hueso("Elbow_R", Vector3(0, 8.0, 0), s)
			_rotar_hueso("Thigh_L", Vector3(6.0, 0, -5.0), s)
			_rotar_hueso("Knee_L", Vector3(8.0, 0, 0), s)
			_rotar_hueso("Thigh_R", Vector3(-12.0, 0, 5.0), s)
			_rotar_hueso("Knee_R", Vector3(18.0, 0, 0), s)

		"t_pose":
			_aplicar_falda_reposo(1.0)
			for nom_h in ["Hip", "Waist", "Chest", "Neck", "Head", "Arm_L", "Elbow_L", "Arm_R", "Elbow_R", "Thigh_L", "Knee_L", "Thigh_R", "Knee_R"]:
				_rotar_hueso(nom_h, Vector3.ZERO, 1.0)

var _expr_temporal_activa: bool = false
var _expr_temporal_timer: float = 0.0

func establecer_expresion_temporal(expresion: String, duracion: float = 3.0):
	establecer_expresion(expresion)
	_expr_temporal_activa = true
	_expr_temporal_timer = duracion

func establecer_expresion(expresion: String):
	_expr_temporal_activa = false
	# Atlas UV: ojos 4x8 (0.25, 0.125), boca 4x8 (0.25, 0.125), cejas 4x4 (0.25, 0.25)
	var ojo_uv := Vector3(0.0, 0.0, 0.0)
	var boca_uv := Vector3(0.0, 0.0, 0.0)
	var ceja_uv := Vector3(0.0, 0.0, 0.0)
	match expresion:
		"normal":
			ojo_uv = Vector3(0.0, 0.0, 0.0)
			boca_uv = Vector3(0.0, 0.0, 0.0)
			ceja_uv = Vector3(0.0, 0.0, 0.0)
		"feliz":
			ojo_uv = Vector3(0.25, 0.25, 0.0) # ^ ^ (col 1, fila 2)
			boca_uv = Vector3(0.50, 0.0, 0.0) # abierta feliz (col 2, fila 0)
			ceja_uv = Vector3(0.25, 0.0, 0.0)
		"sorpresa":
			ojo_uv = Vector3(0.25, 0.0, 0.0) # ojos muy abiertos (col 1, fila 0)
			boca_uv = Vector3(0.25, 0.125, 0.0) # 'o' (col 1, fila 1)
			ceja_uv = Vector3(0.0, 0.25, 0.0)
		"impacto":
			ojo_uv = Vector3(0.75, 0.125, 0.0) # > < (col 3, fila 1)
			boca_uv = Vector3(0.75, 0.25, 0.0) # ondulada nerviosa (col 3, fila 2)
			ceja_uv = Vector3(0.50, 0.0, 0.0)
		"aturdida":
			ojo_uv = Vector3(0.50, 0.375, 0.0) # @_@ (col 2, fila 3)
			boca_uv = Vector3(0.75, 0.25, 0.0)
			ceja_uv = Vector3(0.25, 0.25, 0.0)
		"emocionada":
			ojo_uv = Vector3(0.25, 0.375, 0.0) # estrellitas (col 1, fila 3)
			boca_uv = Vector3(0.50, 0.0, 0.0)
			ceja_uv = Vector3(0.0, 0.0, 0.0)
		"triste":
			ojo_uv = Vector3(0.75, 0.25, 0.0) # T T (col 3, fila 2)
			boca_uv = Vector3(0.75, 0.0, 0.0) # triste (col 3, fila 0)
			ceja_uv = Vector3(0.50, 0.0, 0.0)
		"seria":
			ojo_uv = Vector3(0.50, 0.0, 0.0) # decidida (col 2, fila 0)
			boca_uv = Vector3(0.0, 0.0, 0.0)
			ceja_uv = Vector3(0.25, 0.0, 0.0)

	if _mat_ojos: _mat_ojos.set_shader_parameter("uv_offset", Vector2(ojo_uv.x, ojo_uv.y))
	if _mat_boca: _mat_boca.set_shader_parameter("uv_offset", Vector2(boca_uv.x, boca_uv.y))
	if _mat_ceja_l: _mat_ceja_l.set_shader_parameter("uv_offset", Vector2(ceja_uv.x, ceja_uv.y))
	if _mat_ceja_r: _mat_ceja_r.set_shader_parameter("uv_offset", Vector2(ceja_uv.x, ceja_uv.y))

func establecer_grosor_outline(grosor: float):
	if _mat_outline_compartido:
		_mat_outline_compartido.set_shader_parameter("outline_width", grosor)

func _recolectar_meshes(nodo: Node, salida: Array[MeshInstance3D]):
	if nodo is MeshInstance3D:
		salida.append(nodo)
	for hijo in nodo.get_children():
		_recolectar_meshes(hijo, salida)

func _physics_process(delta: float):
	_tiempo_anim += delta
	_acum_anim_delta += delta
	if _acum_anim_delta >= 0.033:
		if is_visible_in_tree():
			_actualizar_animacion_esqueleto(_acum_anim_delta)
		_acum_anim_delta = 0.0
	if esta_sentado:
		if _cuerpo_visual and not _esqueleto:
			_cuerpo_visual.position.y = -0.22 + sin(_tiempo_anim * 2.4) * 0.018
		return

	if not is_on_floor():
		velocity.y -= GRAVEDAD * delta

	if es_local:
		var input_dir := Vector2(
			Input.get_axis("mover_izq", "mover_der"),
			Input.get_axis("mover_arriba", "mover_abajo")
		)
		if input_dir.length() > 1.0:
			input_dir = input_dir.normalized()

		if input_dir.length() > 0.05:
			if usar_movimiento_fp:
				var forward := Vector3(-sin(yaw_movimiento_fp), 0.0, -cos(yaw_movimiento_fp))
				var right := Vector3(cos(yaw_movimiento_fp), 0.0, -sin(yaw_movimiento_fp))
				var dir_mundo := (right * input_dir.x - forward * input_dir.y).normalized()
				velocity.x = dir_mundo.x * VELOCIDAD_MOV
				velocity.z = dir_mundo.z * VELOCIDAD_MOV
				modelo_raiz.rotation.y = yaw_movimiento_fp + PI
			else:
				velocity.x = input_dir.x * VELOCIDAD_MOV
				velocity.z = input_dir.y * VELOCIDAD_MOV
				var target_rot = atan2(input_dir.x, input_dir.y)
				modelo_raiz.rotation.y = lerp_angle(modelo_raiz.rotation.y, target_rot, delta * 12.0)
			if _cuerpo_visual:
				_cuerpo_visual.position.y = abs(sin(_tiempo_anim * 11.0)) * 0.08
		else:
			velocity.x = move_toward(velocity.x, 0.0, VELOCIDAD_MOV * 6.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, VELOCIDAD_MOV * 6.0 * delta)
			if _cuerpo_visual:
				_cuerpo_visual.position.y = sin(_tiempo_anim * 2.5) * 0.02

		move_and_slide()
	else:
		if _cuerpo_visual:
			_cuerpo_visual.position.y = sin(_tiempo_anim * 2.5) * 0.02

func obtener_centro_munecas_local() -> Vector3:
	if _esqueleto and _huesos.has("Wrist_L") and _huesos.has("Wrist_R"):
		var pl: Vector3 = _esqueleto.get_bone_global_pose(_huesos["Wrist_L"]).origin
		var pr: Vector3 = _esqueleto.get_bone_global_pose(_huesos["Wrist_R"]).origin
		return _esqueleto.to_global((pl + pr) * 0.5) - global_position
	return Vector3(0, 0.34, 0.36)

func animar_impacto():
	if not _cuerpo_visual: return
	var tw = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_cuerpo_visual, "rotation_degrees:x", -26.0, 0.12)
	tw.tween_property(_cuerpo_visual, "rotation_degrees:x", 0.0, 0.35)

func animar_victoria():
	if not _cuerpo_visual: return
	var y_orig := _cuerpo_visual.position.y
	var tw = create_tween().set_loops(4).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_cuerpo_visual, "position:y", y_orig + 0.25, 0.18)
	tw.tween_property(_cuerpo_visual, "position:y", y_orig, 0.18)
