@tool
extends Node3D

@export var numero_capitulo: int = 1
@export var mostrar_mesa: bool = true
@export var limpiar_emision_blanca: bool = false

func _ready():
	if limpiar_emision_blanca:
		_aplicar_limpieza_materiales()

func _aplicar_limpieza_materiales():
	for m in find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if not mi or not mi.mesh:
			continue
		for s in range(mi.mesh.get_surface_count()):
			var mat := mi.get_active_material(s)
			if mat is StandardMaterial3D:
				var sm := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
				if sm.emission_enabled and sm.emission.r > 0.7 and sm.emission.g > 0.7 and sm.emission.b > 0.7:
					sm.emission_enabled = false
				if not sm.albedo_texture and sm.albedo_color.r > 0.75 and sm.albedo_color.g > 0.75:
					sm.albedo_color = Color(0.32, 0.21, 0.09)
				elif not sm.albedo_texture and sm.albedo_color.r < 0.05 and sm.albedo_color.g < 0.05 and sm.albedo_color.b < 0.05:
					sm.albedo_color = Color(0.24, 0.16, 0.08)
				sm.roughness = 0.86
				sm.metallic = 0.0
				mi.set_surface_override_material(s, sm)

func obtener_asientos() -> Array[Marker3D]:
	var res: Array[Marker3D] = []
	for i in range(1, 5):
		var mk := get_node_or_null("Asiento_%d" % i) as Marker3D
		if mk:
			res.append(mk)
	return res

func obtener_posicion_arma() -> Marker3D:
	return get_node_or_null("PosicionArma") as Marker3D
