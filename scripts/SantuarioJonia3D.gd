extends Node3D

# Escenario temático: Jonia (Kindred) — Entorno limpio con mesa y alrededores vacíos.
# Cambia visualmente de color según el Karma del jugador y muestra el par de modelos
# correspondiente (Oveja + Lobo) en las mismas posiciones:
#   - Karma Neutral (-2 a 2): Kindred Base
#   - Karma Positivo (>= 3): Spirit Blossom Kindred
#   - Karma Negativo (<= -3): Chosen of the Wolf Kindred

const MASK_PATHS := [
	"res://assets/extras/kindred/mask_kindred.glb",
	"res://assets/extras/kindred/mask_kindred 2.glb",
]

const KINDRED_SETS := {
	"NEUTRAL": {
		"oveja": "res://assets/extras/kindred/kindred base.glb",
		"lobo": "res://assets/extras/kindred/kindred base wolf.glb",
	},
	"POSITIVO": {
		"oveja": "res://assets/extras/kindred/spirit_blossom_kindred.glb",
		"lobo": "res://assets/extras/kindred/spirit_blossom_kindred wolf.glb",
	},
	"NEGATIVO": {
		"oveja": "res://assets/extras/kindred/chosen_of_the_wolf_kindred.glb",
		"lobo": "res://assets/extras/kindred/chosen_of_the_wolf_kindred wolf.glb",
	},
}

const POS_OVEJA := Vector3(-2.65, 0.0, -2.20)
const POS_LOBO := Vector3(2.55, 0.95, -2.10)

var _mat_suelo: StandardMaterial3D = null
var _mat_piedra: StandardMaterial3D = null
var _mat_runas: StandardMaterial3D = null
var _mat_particulas: StandardMaterial3D = null
var _particulas_ambiente: CPUParticles3D = null

var _sets_nodos: Dictionary = {} # tier -> { "oveja": Node3D, "anim_o": AnimationPlayer, "lobo": Node3D, "anim_l": AnimationPlayer }
var _tier_actual: String = "NEUTRAL"
var _tiempo: float = 0.0

func _ready():
	_construir_escenario_vacio()
	_cargar_modelos_kindred()
	_activar_tier("NEUTRAL")

func _construir_escenario_vacio():
	# Suelo infinito / claro vacío con niebla alrededor
	_mat_suelo = StandardMaterial3D.new()
	_mat_suelo.albedo_color = Color(0.14, 0.18, 0.24)
	_mat_suelo.roughness = 0.92
	var suelo := MeshInstance3D.new()
	var cm_s := CylinderMesh.new()
	cm_s.top_radius = 32.0
	cm_s.bottom_radius = 32.0
	cm_s.height = 0.2
	suelo.mesh = cm_s
	suelo.position = Vector3(0, -0.15, 0)
	suelo.material_override = _mat_suelo
	add_child(suelo)

	# Plataforma sutil bajo la mesa y sillas
	_mat_piedra = StandardMaterial3D.new()
	_mat_piedra.albedo_color = Color(0.28, 0.30, 0.38)
	_mat_piedra.roughness = 0.80
	var plat := MeshInstance3D.new()
	var cm_p := CylinderMesh.new()
	cm_p.top_radius = 4.2
	cm_p.bottom_radius = 4.4
	cm_p.height = 0.22
	plat.mesh = cm_p
	plat.position = Vector3(0, -0.05, 0)
	plat.material_override = _mat_piedra
	add_child(plat)

	# Anillo rúnico sutil en el suelo
	_mat_runas = StandardMaterial3D.new()
	_mat_runas.albedo_color = Color(0.60, 0.78, 1.0)
	_mat_runas.emission_enabled = true
	_mat_runas.emission = Color(0.45, 0.70, 1.0) * 1.2
	var anillo := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 3.65
	tm.outer_radius = 3.76
	anillo.mesh = tm
	anillo.position = Vector3(0, 0.06, 0)
	anillo.material_override = _mat_runas
	add_child(anillo)

	# Partículas ambientales suaves que cambian de color con el Karma
	_mat_particulas = StandardMaterial3D.new()
	_mat_particulas.albedo_color = Color(0.82, 0.85, 1.0, 0.75)
	_mat_particulas.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_particulas.emission_enabled = true
	_mat_particulas.emission = Color(0.60, 0.75, 1.0)
	_mat_particulas.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_particulas_ambiente = CPUParticles3D.new()
	_particulas_ambiente.position = Vector3(0, 2.2, 0)
	_particulas_ambiente.amount = 55
	_particulas_ambiente.lifetime = 4.5
	_particulas_ambiente.preprocess = 1.5
	_particulas_ambiente.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_particulas_ambiente.emission_box_extents = Vector3(6.5, 2.5, 6.5)
	_particulas_ambiente.direction = Vector3(0.15, -0.30, 0.1)
	_particulas_ambiente.gravity = Vector3(0, -0.14, 0)
	_particulas_ambiente.initial_velocity_min = 0.20
	_particulas_ambiente.initial_velocity_max = 0.55
	var sm_p := SphereMesh.new()
	sm_p.radius = 0.036
	sm_p.height = 0.020
	sm_p.material = _mat_particulas
	_particulas_ambiente.mesh = sm_p
	add_child(_particulas_ambiente)

func _cargar_modelos_kindred():
	for tier in KINDRED_SETS.keys():
		var rutas: Dictionary = KINDRED_SETS[tier]
		var esc_o := load(rutas["oveja"]) as PackedScene
		var esc_l := load(rutas["lobo"]) as PackedScene
		var o_nodo: Node3D = null
		var l_nodo: Node3D = null
		var anim_o: AnimationPlayer = null
		var anim_l: AnimationPlayer = null

		if esc_o:
			o_nodo = esc_o.instantiate()
			o_nodo.name = "Oveja_%s" % tier
			o_nodo.position = POS_OVEJA
			o_nodo.scale = Vector3.ONE * 1.15
			o_nodo.visible = false
			add_child(o_nodo)
			o_nodo.look_at(Vector3(0, 0, 0), Vector3.UP)
			o_nodo.rotate_y(PI)
			anim_o = o_nodo.find_child("AnimationPlayer", true, false) as AnimationPlayer
			_reproducir_anim(anim_o, "Idle_Loop", true)

		if esc_l:
			l_nodo = esc_l.instantiate()
			l_nodo.name = "Lobo_%s" % tier
			l_nodo.position = POS_LOBO
			l_nodo.scale = Vector3.ONE * 1.15
			l_nodo.visible = false
			add_child(l_nodo)
			l_nodo.look_at(Vector3(0, 0.95, 0), Vector3.UP)
			l_nodo.rotate_y(PI)
			anim_l = l_nodo.find_child("AnimationPlayer", true, false) as AnimationPlayer
			_reproducir_anim(anim_l, "W_Idle", true)

		_sets_nodos[tier] = {
			"oveja": o_nodo,
			"anim_o": anim_o,
			"lobo": l_nodo,
			"anim_l": anim_l,
		}

func _activar_tier(tier: String):
	_tier_actual = tier
	for k in _sets_nodos.keys():
		var d: Dictionary = _sets_nodos[k]
		var vis: bool = (str(k) == tier)
		if is_instance_valid(d["oveja"]):
			d["oveja"].visible = vis
		if is_instance_valid(d["lobo"]):
			d["lobo"].visible = vis

func _reproducir_anim(ap: AnimationPlayer, nombre: String, loop: bool = false, vel: float = 1.0):
	if not is_instance_valid(ap):
		return
	var target := nombre
	if not ap.has_animation(target):
		if ap.has_animation("Idle1_Base"):
			target = "Idle1_Base"
		elif ap.has_animation("Idle_Base"):
			target = "Idle_Base"
		else:
			return
	var anim := ap.get_animation(target)
	anim.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	ap.speed_scale = vel
	ap.play(target)

func _process(delta: float):
	_tiempo += delta
	var d: Dictionary = _sets_nodos.get(_tier_actual, {})
	var lobo: Node3D = d.get("lobo")
	if is_instance_valid(lobo) and lobo.visible:
		lobo.position.y = POS_LOBO.y + sin(_tiempo * 2.2) * 0.12

func aplicar_karma_visual(karma: int, world_env: WorldEnvironment = null, dir_light: DirectionalLight3D = null, luz_mesa: OmniLight3D = null):
	var k := clampi(karma, -5, 5)
	var nuevo_tier := "NEUTRAL"
	if k >= 3:
		nuevo_tier = "POSITIVO"
	elif k <= -3:
		nuevo_tier = "NEGATIVO"
	if nuevo_tier != _tier_actual:
		_activar_tier(nuevo_tier)

	var t_pos := clampf(float(k) / 5.0, 0.0, 1.0)
	var t_neg := clampf(float(-k) / 5.0, 0.0, 1.0)

	var col_niebla := Color(0.14, 0.13, 0.22).lerp(Color(0.24, 0.42, 0.62), t_pos).lerp(Color(0.24, 0.02, 0.04), t_neg)
	var col_suelo := Color(0.14, 0.18, 0.24).lerp(Color(0.20, 0.34, 0.46), t_pos).lerp(Color(0.18, 0.02, 0.04), t_neg)
	var col_piedra := Color(0.28, 0.30, 0.38).lerp(Color(0.56, 0.64, 0.76), t_pos).lerp(Color(0.26, 0.06, 0.08), t_neg)
	var col_acento := Color(0.60, 0.78, 1.0).lerp(Color(0.45, 0.94, 1.0), t_pos).lerp(Color(1.0, 0.14, 0.18), t_neg)

	var tw := create_tween().set_parallel(true)
	tw.tween_property(_mat_suelo, "albedo_color", col_suelo, 0.45)
	tw.tween_property(_mat_piedra, "albedo_color", col_piedra, 0.45)
	tw.tween_property(_mat_runas, "albedo_color", col_acento, 0.45)
	tw.tween_property(_mat_runas, "emission", col_acento * (1.2 + t_neg * 0.9), 0.45)
	tw.tween_property(_mat_particulas, "albedo_color", col_acento, 0.45)
	tw.tween_property(_mat_particulas, "emission", col_acento * 1.1, 0.45)

	if world_env and world_env.environment:
		var env := world_env.environment
		env.fog_enabled = true
		env.fog_mode = Environment.FOG_MODE_DEPTH
		env.fog_depth_begin = 4.2
		env.fog_depth_end = 16.5
		tw.tween_property(env, "fog_light_color", col_niebla, 0.45)
		tw.tween_property(env, "ambient_light_color", col_acento.lerp(Color.WHITE, 0.35), 0.45)
		tw.tween_property(env, "ambient_light_energy", lerpf(0.65, 0.92, t_pos) - t_neg * 0.25, 0.45)
		if env.sky and env.sky.sky_material is ProceduralSkyMaterial:
			var sm := env.sky.sky_material as ProceduralSkyMaterial
			tw.tween_property(sm, "sky_top_color", col_niebla * 0.7, 0.45)
			tw.tween_property(sm, "sky_horizon_color", col_niebla, 0.45)
			tw.tween_property(sm, "ground_horizon_color", col_niebla, 0.45)

	if dir_light:
		tw.tween_property(dir_light, "light_color", col_acento.lerp(Color.WHITE, 0.45), 0.45)
		tw.tween_property(dir_light, "light_energy", 0.80 + t_pos * 0.25 - t_neg * 0.25, 0.45)
	if luz_mesa:
		tw.tween_property(luz_mesa, "light_color", col_acento.lerp(Color.WHITE, 0.30), 0.45)

func animar_oveja_bendicion(pos_jugador: Vector3):
	var d: Dictionary = _sets_nodos.get(_tier_actual, {})
	var oveja: Node3D = d.get("oveja")
	var anim_o: AnimationPlayer = d.get("anim_o")
	if is_instance_valid(oveja):
		oveja.look_at(Vector3(pos_jugador.x, POS_OVEJA.y, pos_jugador.z), Vector3.UP)
		oveja.rotate_y(PI)
		_reproducir_anim(anim_o, "Spell4", false, 1.15)
		var luz_b := OmniLight3D.new()
		luz_b.position = pos_jugador + Vector3(0, 1.1, 0)
		luz_b.light_color = Color(0.55, 0.95, 1.0)
		luz_b.light_energy = 4.0
		luz_b.omni_range = 3.2
		add_child(luz_b)
		var tw := create_tween()
		tw.tween_property(luz_b, "light_energy", 0.0, 1.0)
		tw.finished.connect(luz_b.queue_free)
		await get_tree().create_timer(1.25).timeout
		if is_instance_valid(oveja):
			oveja.look_at(Vector3.ZERO, Vector3.UP)
			oveja.rotate_y(PI)
			_reproducir_anim(anim_o, "Idle_Loop", true)

func animar_lobo_castigo(pos_jugador: Vector3):
	var d: Dictionary = _sets_nodos.get(_tier_actual, {})
	var lobo: Node3D = d.get("lobo")
	var anim_l: AnimationPlayer = d.get("anim_l")
	if not is_instance_valid(lobo):
		return
	lobo.look_at(Vector3(pos_jugador.x, POS_LOBO.y, pos_jugador.z), Vector3.UP)
	lobo.rotate_y(PI)
	_reproducir_anim(anim_l, "Attack1", false, 1.25)
	var tw := create_tween()
	tw.tween_property(lobo, "position", pos_jugador + Vector3(0, 0.75, 0), 0.30).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw.tween_interval(0.35)
	tw.tween_property(lobo, "position", POS_LOBO, 0.45).set_trans(Tween.TRANS_SINE)
	await tw.finished
	if is_instance_valid(lobo):
		lobo.look_at(Vector3(0, 0.95, 0), Vector3.UP)
		lobo.rotate_y(PI)
		_reproducir_anim(anim_l, "W_Idle", true)

static func colocar_mascara_aleatoria(avatar: Node3D, idx_forzado: int = -1):
	if not is_instance_valid(avatar):
		return
	var idx := idx_forzado if idx_forzado >= 0 else (randi() % MASK_PATHS.size())
	var esc := load(MASK_PATHS[idx % MASK_PATHS.size()]) as PackedScene
	if not esc:
		return
	var esq := avatar.find_child("Skeleton3D", true, false) as Skeleton3D
	var padre: Node3D = null
	if esq and esq.find_bone("Head") >= 0:
		var att := BoneAttachment3D.new()
		att.name = "MascaraKindredAttach"
		att.bone_name = "Head"
		esq.add_child(att)
		padre = att
	else:
		padre = avatar.get_node_or_null("ModeloRaiz") as Node3D
		if not padre:
			padre = avatar

	var mask := esc.instantiate()
	mask.name = "MascaraKindred"
	padre.add_child(mask)
	# Normalizar tamaño automáticamente respecto al ancho de cabeza del chibi (~0.24m)
	var max_dim := 1.0
	var meshes := mask.find_children("*", "MeshInstance3D", true, false)
	if not meshes.is_empty():
		var aabb_total := AABB()
		var primero := true
		for m in meshes:
			var mi := m as MeshInstance3D
			if mi and mi.mesh:
				var a := mi.mesh.get_aabb()
				if primero:
					aabb_total = a
					primero = false
				else:
					aabb_total = aabb_total.merge(a)
		max_dim = maxf(aabb_total.size.x, maxf(aabb_total.size.y, aabb_total.size.z))
		if max_dim > 0.001:
			var esc_norm := 0.22 / max_dim
			mask.scale = Vector3.ONE * esc_norm
			var centro := aabb_total.get_center() * esc_norm
			mask.position = Vector3(-centro.x, -centro.y + 0.14, -centro.z + 0.14)
			return
	mask.scale = Vector3.ONE * 0.025
	mask.position = Vector3(0.0, 0.14, 0.14)
