extends Control
class_name MenuPausaUI

# Menú de pausa y ajuste de volumen (ESC) sin detener ni pausar la partida en curso.

const BUS_BGM := "BGM"
const BUS_SFX := "SFX"

var _panel: PanelContainer = null
var _slider_master: HSlider = null
var _slider_bgm: HSlider = null
var _slider_sfx: HSlider = null

static func asegurar_buses_audio():
	if AudioServer.get_bus_index(BUS_BGM) == -1:
		var idx := AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, BUS_BGM)
		AudioServer.set_bus_send(idx, "Master")
	if AudioServer.get_bus_index(BUS_SFX) == -1:
		var idx := AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, BUS_SFX)
		AudioServer.set_bus_send(idx, "Master")

func _ready():
	asegurar_buses_audio()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_construir_ui()

func _construir_ui():
	var fondo := ColorRect.new()
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fondo.color = Color(0.0, 0.0, 0.0, 0.45)
	add_child(fondo)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(360, 290)
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 0.5
	_panel.anchor_bottom = 0.5
	_panel.offset_left = -180.0
	_panel.offset_right = 180.0
	_panel.offset_top = -145.0
	_panel.offset_bottom = 145.0
	add_child(_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	_panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	margin.add_child(vbox)

	var titulo := Label.new()
	titulo.text = "OPCIONES DE AUDIO"
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.add_theme_font_size_override("font_size", 20)
	vbox.add_child(titulo)

	var sub := Label.new()
	sub.text = "La partida continúa en curso"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.modulate = Color(0.75, 0.85, 0.95)
	sub.add_theme_font_size_override("font_size", 12)
	vbox.add_child(sub)

	_slider_master = _agregar_fila_volumen(vbox, "Volumen General", "Master")
	_slider_bgm = _agregar_fila_volumen(vbox, "Música", BUS_BGM)
	_slider_sfx = _agregar_fila_volumen(vbox, "Efectos / Voces", BUS_SFX)

	var btn_cont := Button.new()
	btn_cont.text = "CONTINUAR [ESC]"
	btn_cont.pressed.connect(cerrar)
	vbox.add_child(btn_cont)

	var btn_salir := Button.new()
	btn_salir.text = "SALIR AL LOBBY"
	btn_salir.pressed.connect(func():
		cerrar()
		Network.finalizar_partida_volver_lobby()
	)
	vbox.add_child(btn_salir)

func _agregar_fila_volumen(padre: VBoxContainer, texto: String, bus_name: String) -> HSlider:
	var lbl := Label.new()
	lbl.text = texto
	padre.add_child(lbl)

	var sl := HSlider.new()
	sl.min_value = 0.0
	sl.max_value = 1.0
	sl.step = 0.02
	var bus_idx := AudioServer.get_bus_index(bus_name)
	var db := AudioServer.get_bus_volume_db(bus_idx) if bus_idx >= 0 else 0.0
	sl.value = 0.0 if (bus_idx >= 0 and AudioServer.is_bus_mute(bus_idx)) else clampf(db_to_linear(db), 0.0, 1.0)
	sl.value_changed.connect(func(val: float):
		var b_i := AudioServer.get_bus_index(bus_name)
		if b_i >= 0:
			AudioServer.set_bus_mute(b_i, val <= 0.01)
			AudioServer.set_bus_volume_db(b_i, linear_to_db(maxf(val, 0.001)))
	)
	padre.add_child(sl)
	return sl

func alternar():
	visible = not visible

func cerrar():
	visible = false
