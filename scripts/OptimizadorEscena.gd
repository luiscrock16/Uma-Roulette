extends RefCounted
class_name OptimizadorEscena

# Fusiona las mallas estaticas de un escenario para reducir draw calls.
# - Agrupa por material y por celda espacial (asi se conserva el frustum culling por zonas).
# - Los materiales simples sin textura se unifican en un solo material usando color de vertice.
# - Excluye nodos animados o modificados por script, transparencias y ShaderMaterial.
# - Opcionalmente aplica distancia maxima de dibujado (visibility range) a lo que queda tras la niebla.

const TAM_CELDA := 6.0

static var _mats_unificados: Dictionary = {}

static func _excluido(n: Node, raiz: Node, exclusiones: PackedStringArray) -> bool:
	var actual := n
	while actual and actual != raiz:
		if exclusiones.has(str(actual.name)):
			return true
		if actual != n and (actual is Skeleton3D or actual.get_script() != null):
			return true
		actual = actual.get_parent()
	return false

static func _material_apto(mat: Material) -> bool:
	if mat == null:
		return true
	if mat is ShaderMaterial:
		return false
	if mat is BaseMaterial3D:
		var bm := mat as BaseMaterial3D
		if bm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			return false
		if bm.blend_mode != BaseMaterial3D.BLEND_MODE_MIX:
			return false
		if bm.normal_enabled or bm.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED:
			return false
		if bm.next_pass != null:
			return false
		return true
	return false

static func _es_unificable(mat: Material) -> bool:
	if mat == null:
		return true
	var bm := mat as BaseMaterial3D
	if bm == null:
		return false
	return bm.albedo_texture == null and not bm.emission_enabled and not bm.vertex_color_use_as_albedo

static func _material_unificado(mat: Material) -> StandardMaterial3D:
	var rough := 0.8
	var metal := 0.0
	var unshaded := false
	var cull := BaseMaterial3D.CULL_BACK
	if mat is BaseMaterial3D:
		var bm := mat as BaseMaterial3D
		rough = snappedf(bm.roughness, 0.25)
		metal = snappedf(bm.metallic, 0.5)
		unshaded = bm.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED
		cull = bm.cull_mode
	var clave := "%s_%s_%s_%s" % [rough, metal, unshaded, cull]
	if _mats_unificados.has(clave):
		return _mats_unificados[clave]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = rough
	m.metallic = metal
	m.cull_mode = cull
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mats_unificados[clave] = m
	return m

static func fusionar(raiz: Node3D, exclusiones: PackedStringArray, arbol: SceneTree, dist_max_dibujado: float = 0.0) -> Dictionary:
	var stats := {"antes": 0, "despues": 0}
	if not is_instance_valid(raiz):
		return stats
	var inv_raiz := raiz.global_transform.affine_inverse()
	var grupos: Dictionary = {} # clave -> {mat, verts, norms, uvs, cols, idx}
	var candidatos := raiz.find_children("*", "MeshInstance3D", true, false)
	var procesados := 0
	for nodo in candidatos:
		var mi := nodo as MeshInstance3D
		if not mi.visible or mi.mesh == null or mi.skeleton != NodePath("") and mi.get_node_or_null(mi.skeleton) is Skeleton3D:
			continue
		if mi.get_script() != null or _excluido(mi, raiz, exclusiones):
			continue
		var mesh := mi.mesh
		var apto := true
		for s in mesh.get_surface_count():
			if (mesh is ArrayMesh and mesh.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES) or not _material_apto(mi.get_active_material(s)):
				apto = false
				break
		if not apto or (mesh is ArrayMesh and (mesh as ArrayMesh).get_blend_shape_count() > 0):
			continue
		stats["antes"] += mesh.get_surface_count()
		var xf: Transform3D = inv_raiz * mi.global_transform
		var xf_n := Transform3D(xf.basis.inverse().transposed(), Vector3.ZERO)
		var centro: Vector3 = xf * mesh.get_aabb().get_center()
		var celda := Vector3i(floori(centro.x / TAM_CELDA), 0, floori(centro.z / TAM_CELDA))
		for s in mesh.get_surface_count():
			var mat := mi.get_active_material(s)
			var unif := _es_unificable(mat)
			var mat_final: Material = _material_unificado(mat) if unif else mat
			var clave := "%d|%s" % [mat_final.get_instance_id(), celda]
			if not grupos.has(clave):
				grupos[clave] = {"mat": mat_final, "verts": PackedVector3Array(), "norms": PackedVector3Array(), "uvs": PackedVector2Array(), "cols": PackedColorArray(), "idx": PackedInt32Array(), "celda": celda}
			var g: Dictionary = grupos[clave]
			var arr := mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var nv := v.size()
			var base: int = (g["verts"] as PackedVector3Array).size()
			g["verts"].append_array(xf * v)
			var nrm = arr[Mesh.ARRAY_NORMAL]
			if nrm != null and (nrm as PackedVector3Array).size() == nv:
				g["norms"].append_array(xf_n * (nrm as PackedVector3Array))
			else:
				var up := PackedVector3Array()
				up.resize(nv)
				up.fill(Vector3.UP)
				g["norms"].append_array(up)
			var uv = arr[Mesh.ARRAY_TEX_UV]
			if uv != null and (uv as PackedVector2Array).size() == nv:
				g["uvs"].append_array(uv)
			else:
				var z := PackedVector2Array()
				z.resize(nv)
				g["uvs"].append_array(z)
			var col := Color.WHITE
			if unif and mat is BaseMaterial3D:
				col = (mat as BaseMaterial3D).albedo_color
			var cols := PackedColorArray()
			cols.resize(nv)
			cols.fill(col)
			g["cols"].append_array(cols)
			var ind = arr[Mesh.ARRAY_INDEX]
			var idx_g: PackedInt32Array = g["idx"]
			if ind != null and (ind as PackedInt32Array).size() > 0:
				for i in (ind as PackedInt32Array):
					idx_g.append(i + base)
			else:
				for i in nv:
					idx_g.append(i + base)
			g["idx"] = idx_g
		mi.mesh = null
		procesados += 1
		if procesados % 40 == 0 and arbol:
			await arbol.process_frame

	var cont := Node3D.new()
	cont.name = "MallasFusionadas"
	raiz.add_child(cont)
	for clave in grupos.keys():
		var g: Dictionary = grupos[clave]
		if (g["verts"] as PackedVector3Array).is_empty():
			continue
		var arrs := []
		arrs.resize(Mesh.ARRAY_MAX)
		arrs[Mesh.ARRAY_VERTEX] = g["verts"]
		arrs[Mesh.ARRAY_NORMAL] = g["norms"]
		arrs[Mesh.ARRAY_TEX_UV] = g["uvs"]
		arrs[Mesh.ARRAY_COLOR] = g["cols"]
		arrs[Mesh.ARRAY_INDEX] = g["idx"]
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrs)
		am.surface_set_material(0, g["mat"])
		var nuevo := MeshInstance3D.new()
		nuevo.mesh = am
		nuevo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if dist_max_dibujado > 0.0:
			var aabb := am.get_aabb()
			var dist_min := Vector2(aabb.get_center().x, aabb.get_center().z).length() - aabb.size.length() * 0.5
			if dist_min > dist_max_dibujado * 0.6:
				nuevo.visibility_range_end = dist_max_dibujado
		cont.add_child(nuevo)
		stats["despues"] += 1
	return stats
