extends SceneTree

# Herramienta offline: optimiza las mallas PMX de los chibis.
# - Fusiona vertices duplicados (los PMX vienen sin indexar: 3 vertices por triangulo).
# - Genera niveles de detalle (LOD) automaticos para cuando el chibi ocupa poco en pantalla.
# - Guarda el resultado en res://assets/characters_opt/<nombre>.scn
# Uso: godot --headless --path <proyecto> -s res://tools/optimizar_chibis.gd

const MODELOS := {
	"res://assets/characters/oguri/Oguri Cap.pmx": "res://assets/characters_opt/oguri_cap.scn",
	"res://assets/characters/gold Ship/Gold Ship.pmx": "res://assets/characters_opt/gold_ship.scn",
	"res://assets/characters/Cafe/Manhattan Cafe.pmx": "res://assets/characters_opt/manhattan_cafe.scn",
	"res://assets/characters/tachyon/Agnes Tachyon.pmx": "res://assets/characters_opt/agnes_tachyon.scn",
	"res://assets/characters/seiun sky/Seiun Sky.pmx": "res://assets/characters_opt/seiun_sky.scn",
}

func _optimizar_mesh(mi: MeshInstance3D) -> Dictionary:
	var src: ArrayMesh = mi.mesh as ArrayMesh
	var res := {"verts_antes": 0, "verts_despues": 0, "blend": 0}
	if not src:
		return res
	res["blend"] = src.get_blend_shape_count()
	var imp := ImporterMesh.new()
	for s in src.get_surface_count():
		var arr_src := src.surface_get_arrays(s)
		res["verts_antes"] += (arr_src[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var st := SurfaceTool.new()
		st.create_from(src, s)
		st.index()
		var arr := st.commit_to_arrays()
		res["verts_despues"] += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var fmt_flags := 0
		if (src.surface_get_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS) != 0:
			fmt_flags |= Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		imp.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, src.surface_get_material(s), src.surface_get_name(s), fmt_flags)
	imp.generate_lods(25.0, 60.0, [])
	var nuevo := imp.get_mesh()
	mi.mesh = nuevo
	return res

func _recolectar(n: Node, salida: Array):
	if n is MeshInstance3D:
		salida.append(n)
	for c in n.get_children():
		_recolectar(c, salida)

func _init():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/characters_opt"))
	for ruta in MODELOS.keys():
		var ps := load(ruta) as PackedScene
		if not ps:
			print("NO CARGA: ", ruta)
			continue
		var raiz := ps.instantiate()
		var meshes: Array = []
		_recolectar(raiz, meshes)
		var total_a := 0
		var total_d := 0
		var blend := 0
		for mi in meshes:
			var r := _optimizar_mesh(mi)
			total_a += r["verts_antes"]
			total_d += r["verts_despues"]
			blend += r["blend"]
		var nueva := PackedScene.new()
		var err := nueva.pack(raiz)
		if err == OK:
			err = ResourceSaver.save(nueva, MODELOS[ruta], ResourceSaver.FLAG_COMPRESS)
		print("OPT | %s | vertices %d -> %d | blendshapes=%d | guardado=%s" % [ruta.get_file(), total_a, total_d, blend, "OK" if err == OK else str(err)])
		raiz.free()
	quit()
