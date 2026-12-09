extends Control
class_name RuedaGestosUI

# Rueda radial estilo Golden Trivia Show:
# - Anillo exterior: 4 gestos de torso superior
# - Anillo interior: 8 expresiones faciales temporales

signal gesto_seleccionado(id_gesto: String)
signal expresion_seleccionada(id_expresion: String)

const GESTOS := [
	{"id": "sentado_gesto_senalar", "nombre": "SEÑALAR", "icono": "res://assets/ui/gesto_senalar.png"},
	{"id": "sentado_gesto_negar_x", "nombre": "NEGAR", "icono": "res://assets/ui/gesto_negar_x.png"},
	{"id": "sentado_gesto_67", "nombre": "67", "icono": "res://assets/ui/gesto_67.png"},
	{"id": "sentado_gesto_dap", "nombre": "DAB", "icono": "res://assets/ui/gesto_dap.png"},
]

const EXPRESIONES := [
	{"id": "normal", "nombre": "NORMAL", "icono": "res://assets/ui/expr_normal.png"},
	{"id": "feliz", "nombre": "FELIZ", "icono": "res://assets/ui/expr_feliz.png"},
	{"id": "sorpresa", "nombre": "SORPRESA", "icono": "res://assets/ui/expr_sorpresa.png"},
	{"id": "impacto", "nombre": "IMPACTO", "icono": "res://assets/ui/expr_impacto.png"},
	{"id": "aturdida", "nombre": "ATURDIDA", "icono": "res://assets/ui/expr_aturdida.png"},
	{"id": "emocionada", "nombre": "EMOCIÓN", "icono": "res://assets/ui/expr_emocionada.png"},
	{"id": "triste", "nombre": "TRISTE", "icono": "res://assets/ui/expr_triste.png"},
	{"id": "seria", "nombre": "SERIA", "icono": "res://assets/ui/expr_seria.png"},
]

const RADIO_EXT: float = 228.0
const RADIO_INT: float = 104.0
const RADIO_EXPR_EXT: float = 96.0
const RADIO_EXPR_INT: float = 34.0

var _hover_tipo: String = "" # "GESTO" | "EXPR"
var _hover_idx: int = -1
var _iconos_gestos: Array[Texture2D] = []
var _iconos_expr: Array[Texture2D] = []

func _ready():
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_cargar_iconos()

func _cargar_iconos():
	_iconos_gestos.clear()
	for g in GESTOS:
		var ruta: String = g["icono"]
		_iconos_gestos.append(load(ruta) as Texture2D if ResourceLoader.exists(ruta) else null)
	_iconos_expr.clear()
	for e in EXPRESIONES:
		var ruta_e: String = e["icono"]
		_iconos_expr.append(load(ruta_e) as Texture2D if ResourceLoader.exists(ruta_e) else null)

func alternar():
	visible = not visible
	_hover_tipo = ""
	_hover_idx = -1
	if visible:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var vp := get_viewport_rect().size
		if vp.x > 1.0 and vp.y > 1.0:
			position = Vector2.ZERO
			size = vp
		if _iconos_gestos.is_empty() or _iconos_expr.is_empty():
			_cargar_iconos()
	queue_redraw()

func cerrar():
	if visible:
		visible = false
		_hover_tipo = ""
		_hover_idx = -1
		queue_redraw()

func _obtener_centro() -> Vector2:
	var vp := get_viewport_rect().size
	return (vp if vp.x > 1.0 and vp.y > 1.0 else size) * 0.5

func _gui_input(event: InputEvent):
	if not visible:
		return
	if event is InputEventMouseMotion or event is InputEventScreenDrag:
		var res := _sector_en_pos(event.position)
		if res["tipo"] != _hover_tipo or res["idx"] != _hover_idx:
			_hover_tipo = res["tipo"]
			_hover_idx = res["idx"]
			queue_redraw()
	elif (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) or (event is InputEventScreenTouch and event.pressed):
		var res := _sector_en_pos(event.position)
		if res["tipo"] == "GESTO":
			var id_g: String = GESTOS[res["idx"]]["id"]
			cerrar()
			gesto_seleccionado.emit(id_g)
		elif res["tipo"] == "EXPR":
			var id_e: String = EXPRESIONES[res["idx"]]["id"]
			cerrar()
			expresion_seleccionada.emit(id_e)
		else:
			cerrar()
		accept_event()

func _sector_en_pos(pos: Vector2) -> Dictionary:
	var centro := _obtener_centro()
	var d := pos - centro
	var dist := d.length()
	var ang := atan2(d.y, d.x)
	if dist >= RADIO_INT and dist <= RADIO_EXT + 32.0:
		var ang_norm := wrapf(ang + PI * 0.75, 0.0, TAU)
		return {"tipo": "GESTO", "idx": clampi(int(floor(ang_norm / (TAU / 4.0))), 0, GESTOS.size() - 1)}
	elif dist >= RADIO_EXPR_INT and dist <= RADIO_EXPR_EXT:
		var ang_e := wrapf(ang + PI * 0.5 + (TAU / 16.0), 0.0, TAU)
		return {"tipo": "EXPR", "idx": clampi(int(floor(ang_e / (TAU / 8.0))), 0, EXPRESIONES.size() - 1)}
	return {"tipo": "", "idx": -1}

func _draw():
	if not visible:
		return
	var vp := get_viewport_rect().size
	var tam := vp if vp.x > 1.0 and vp.y > 1.0 else size
	var centro := tam * 0.5
	var fuente := ThemeDB.fallback_font

	# Anillo exterior: Gestos
	for i in range(GESTOS.size()):
		var g: Dictionary = GESTOS[i]
		var hover := (_hover_tipo == "GESTO" and _hover_idx == i)
		var ang_ini := -PI * 0.75 + float(i) * (TAU / 4.0)
		var ang_fin := ang_ini + (TAU / 4.0)
		var r_out := RADIO_EXT + (10.0 if hover else 0.0)
		var fill := Color(0.20, 0.25, 0.32, 0.88) if hover else Color(0.06, 0.08, 0.12, 0.74)
		_dibujar_sector(centro, RADIO_INT, r_out, ang_ini + 0.030, ang_fin - 0.030, fill)

		var ang_mid := (ang_ini + ang_fin) * 0.5
		var pos_item := centro + Vector2(cos(ang_mid), sin(ang_mid)) * ((RADIO_INT + r_out) * 0.50)
		var tex: Texture2D = _iconos_gestos[i] if i < _iconos_gestos.size() else null
		if tex:
			var tam_ico := 84.0 if hover else 74.0
			draw_texture_rect(tex, Rect2(pos_item - Vector2.ONE * (tam_ico * 0.5), Vector2.ONE * tam_ico), false, Color(1, 1, 1, 1.0 if hover else 0.92))

	# Anillo interior: Expresiones
	for j in range(EXPRESIONES.size()):
		var hover_e := (_hover_tipo == "EXPR" and _hover_idx == j)
		var paso_e := TAU / 8.0
		var ang_ini_e := -PI * 0.5 - paso_e * 0.5 + float(j) * paso_e
		var ang_fin_e := ang_ini_e + paso_e
		var r_out_e := RADIO_EXPR_EXT + (4.0 if hover_e else 0.0)
		var fill_e := Color(0.26, 0.32, 0.42, 0.92) if hover_e else Color(0.08, 0.11, 0.16, 0.84)
		_dibujar_sector(centro, RADIO_EXPR_INT, r_out_e, ang_ini_e + 0.025, ang_fin_e - 0.025, fill_e)

		var ang_mid_e := (ang_ini_e + ang_fin_e) * 0.5
		var pos_e := centro + Vector2(cos(ang_mid_e), sin(ang_mid_e)) * ((RADIO_EXPR_INT + r_out_e) * 0.50)
		var tex_e: Texture2D = _iconos_expr[j] if j < _iconos_expr.size() else null
		if tex_e:
			var tam_e := 30.0 if hover_e else 24.0
			draw_texture_rect(tex_e, Rect2(pos_e - Vector2.ONE * (tam_e * 0.5), Vector2.ONE * tam_e), false, Color(1, 1, 1, 1.0 if hover_e else 0.88))

	# Etiqueta inferior del elemento seleccionado
	var txt_hover := ""
	if _hover_tipo == "GESTO" and _hover_idx >= 0:
		txt_hover = "GESTO: %s" % GESTOS[_hover_idx]["nombre"]
	elif _hover_tipo == "EXPR" and _hover_idx >= 0:
		txt_hover = "EXPRESIÓN: %s" % EXPRESIONES[_hover_idx]["nombre"]
	else:
		txt_hover = "CERRAR [G]"
	var sz_h := fuente.get_string_size(txt_hover, HORIZONTAL_ALIGNMENT_CENTER, -1, 15)
	draw_string(fuente, centro + Vector2(-sz_h.x * 0.5, RADIO_EXT + 28.0), txt_hover, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.95))

func _dibujar_sector(centro: Vector2, r_int: float, r_ext: float, a0: float, a1: float, col: Color):
	var pasos := 20
	var pts := PackedVector2Array()
	for p in range(pasos + 1):
		var a := lerpf(a0, a1, float(p) / float(pasos))
		pts.append(centro + Vector2(cos(a), sin(a)) * r_ext)
	for p in range(pasos, -1, -1):
		var a := lerpf(a0, a1, float(p) / float(pasos))
		pts.append(centro + Vector2(cos(a), sin(a)) * r_int)
	draw_colored_polygon(pts, col)
