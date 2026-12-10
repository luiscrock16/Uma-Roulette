extends CharacterBody3D

@onready var modelo_raiz: Node3D = $ModeloRaiz
@onready var label_nombre: Label3D = $LabelNombre

const VELOCIDAD_MOV: float = 5.8
const GRAVEDAD: float = 18.0
const SPRITE_PIXEL_SIZE: float = 0.022
const CODIGOS_ANIM: Array[String] = ["001A", "100", "101", "102", "200", "210", "320", "330", "340", "362", "730", "830"]
const CODIGOS_LOOP: Array[String] = ["001A", "100", "101", "102", "200", "210", "362", "730", "830"]

static var _cache_sprite_frames: Dictionary = {}

var id_jugador: int = 1
var nombre_jugador: String = "Entrenador"
var personaje_idx: int = 0
var es_local: bool = false
var esta_sentado: bool = false
var usar_movimiento_fp: bool = false
var yaw_movimiento_fp: float = 0.0

var _sprite: AnimatedSprite3D = null
var _contenedor_sprite: Node3D = null
var _ya_configurado: bool = false
var _anim_actual: String = "sentado_idle"
var _expresion_actual: String = "normal"
var _timer_expresion: float = 0.0
var _tiempo_anim: float = 0.0

func _ready():
	call_deferred("_construir_si_falta")

func _construir_si_falta():
	if not _ya_configurado:
		_construir_sprite_chibi()

func _process(delta: float):
	_tiempo_anim += delta
	if _timer_expresion > 0.0:
		_timer_expresion -= delta
		if _timer_expresion <= 0.0:
			_expresion_actual = "normal"
			_aplicar_visual_sprite()

	if is_instance_valid(_sprite):
		var base_y: float = 0.44 if esta_sentado else 0.70
		if _anim_actual == "gesto_67":
			_sprite.position.y = base_y + sin(_tiempo_anim * 12.0) * 0.06
		elif _anim_actual == "sentado_susto" or _anim_actual == "sentado_disparado":
			_sprite.position.x = sin(_tiempo_anim * 34.0) * 0.025
			_sprite.position.y = base_y
		else:
			_sprite.position.x = 0.0
			_sprite.position.y = base_y + sin(_tiempo_anim * 2.2) * 0.012

func configurar(id_p: int, nom: String, char_idx: int, local: bool = false):
	_ya_configurado = true
	id_jugador = id_p
	nombre_jugador = nom
	personaje_idx = clampi(char_idx, 0, Network.CATALOGO_PERSONAJES.size() - 1)
	es_local = local
	if label_nombre:
		label_nombre.text = nombre_jugador
	_construir_sprite_chibi()

func establecer_texto_extra(texto_extra: String):
	if not label_nombre:
		return
	if texto_extra == "":
		label_nombre.text = nombre_jugador
	else:
		label_nombre.text = "%s\n%s" % [nombre_jugador, texto_extra]

func establecer_sentado(sentado: bool):
	esta_sentado = sentado
	velocity = Vector3.ZERO
	if is_instance_valid(_sprite):
		_sprite.position.y = 0.44 if sentado else 0.70

func _obtener_sprite_frames(dir_nom: String, prefijo: String) -> SpriteFrames:
	var clave := "%s|%s" % [dir_nom, prefijo]
	if _cache_sprite_frames.has(clave):
		return _cache_sprite_frames[clave] as SpriteFrames

	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")

	var carpeta := "res://assets/sprites_uma/%s" % dir_nom
	for cod in CODIGOS_ANIM:
		var frames_cod: Array[Texture2D] = []
		for idx in range(24):
			var ruta := "%s/%s%s_%02d.png" % [carpeta, prefijo, cod, idx]
			if ResourceLoader.exists(ruta):
				var tex := load(ruta) as Texture2D
				if tex:
					frames_cod.append(tex)
			else:
				if idx > 0:
					break
		if frames_cod.is_empty():
			continue
		sf.add_animation(cod)
		sf.set_animation_speed(cod, 7.0 if cod in ["101", "102", "200", "362"] else 5.0)
		sf.set_animation_loop(cod, cod in CODIGOS_LOOP)
		for t in frames_cod:
			sf.add_frame(cod, t)

	_cache_sprite_frames[clave] = sf
	return sf

func _construir_sprite_chibi():
	if not modelo_raiz:
		return
	for c in modelo_raiz.get_children():
		c.queue_free()

	var info: Dictionary = Network.CATALOGO_PERSONAJES[personaje_idx]
	var dir_nom := str(info.get("sprite_dir", "Oguri Cap"))
	var prefijo := str(info.get("sprite_prefijo", "ogcp"))

	_contenedor_sprite = Node3D.new()
	_contenedor_sprite.name = "ContenedorSprite"
	modelo_raiz.add_child(_contenedor_sprite)

	_sprite = AnimatedSprite3D.new()
	_sprite.name = "SpriteUma"
	_sprite.pixel_size = SPRITE_PIXEL_SIZE
	_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_sprite.shaded = false
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_sprite.position = Vector3(0, 0.44 if esta_sentado else 0.70, 0)
	_sprite.sprite_frames = _obtener_sprite_frames(dir_nom, prefijo)
	_contenedor_sprite.add_child(_sprite)

	_aplicar_visual_sprite()

func _codigo_para_animacion(nombre_anim: String) -> String:
	match nombre_anim:
		"idle_lobby", "sentado_idle":
			return "100"
		"caminar", "correr":
			return "101"
		"sentado_alegre", "celebrar":
			return "200"
		"gesto_dab":
			return "730"
		"gesto_67", "gesto_senalar", "sentado_usar", "sentado_acoplar_gadget", "sentado_inversor_dj", "sentado_bola_adivinar":
			return "362"
		"gesto_negar", "sentado_triste", "sentado_derrota":
			return "340"
		"sentado_susto", "sorpresa", "sentado_telefono":
			return "320"
		"sentado_disparado", "sentado_cadenas_atado":
			return "330"
		"sentado_refresco", "sentado_comer", "sentado_cadenas_soltar":
			return "210"
		_:
			return "100"

func _codigo_para_expresion(nombre_expr: String) -> String:
	match nombre_expr:
		"sorpresa", "asustado", "miedo":
			return "320"
		"dolor", "herido", "enojado", "molesto":
			return "330"
		"triste", "desanimado":
			return "340"
		"feliz", "alegre", "burlon", "sonrisa":
			return "200"
		"dormido", "mareado":
			return "830"
		_:
			return ""

func _aplicar_visual_sprite():
	if not is_instance_valid(_sprite) or not _sprite.sprite_frames:
		return
	var cod := _codigo_para_expresion(_expresion_actual)
	if cod == "":
		cod = _codigo_para_animacion(_anim_actual)
	if not _sprite.sprite_frames.has_animation(cod):
		if _sprite.sprite_frames.has_animation("100"):
			cod = "100"
		elif _sprite.sprite_frames.has_animation("001A"):
			cod = "001A"
		else:
			return
	if _sprite.animation != cod or not _sprite.is_playing():
		_sprite.play(cod)

func establecer_animacion(nombre_anim: String):
	_anim_actual = nombre_anim
	_aplicar_visual_sprite()

func establecer_expresion(nombre_expr: String):
	_expresion_actual = nombre_expr
	_timer_expresion = 0.0
	_aplicar_visual_sprite()

func establecer_expresion_temporal(nombre_expr: String, duracion: float = 3.0):
	_expresion_actual = nombre_expr
	_timer_expresion = duracion
	_aplicar_visual_sprite()

func obtener_centro_munecas_local() -> Vector3:
	return Vector3(0.0, 0.36, 0.14)

func obtener_posicion_cabeza_global() -> Vector3:
	return global_position + Vector3(0.0, 0.72, 0.0)
