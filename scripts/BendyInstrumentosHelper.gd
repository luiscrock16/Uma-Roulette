extends RefCounted

# Utilidades para el minijuego musical del Capítulo 2 de Bendy:
# - Texturas de partitura e iconos (Tambor, Piano, Banjo, Violín)
# - Melodías multi-instrumento (>= 5.5s) con las notas reales de la wiki en assets/sfx/instrumentos/
# - Animación rítmica de instrumentos del escenario + partículas de notas musicales
# - Humo cartoon sepia al estilo del escenario y destrucción en 8 partes del piano

const INSTRUMENTOS := ["Tambor", "Piano", "Banjo", "Violín"]

const RUTAS_NOTAS := {
	"Tambor": "res://assets/sfx/instrumentos/tambor/SFX_Drum_Note_%02d.ogg",
	"Piano": "res://assets/sfx/instrumentos/piano/SFX_Pianoo_Note_%02d.ogg",
	"Banjo": "res://assets/sfx/instrumentos/banjo/SFX_Banjo_Note_%02d.ogg",
	"Contrabajo": "res://assets/sfx/instrumentos/contrabajo/SFX_Bass_Note_%02d.ogg",
	"Violín": "res://assets/sfx/instrumentos/violin/SFX_Violin_Note_%02d.ogg",
}
const SFX_PIANO_CHOQUE := "res://assets/sfx/instrumentos/piano/SFX_Piano_Lid_Close_Jumpscare.ogg"

static func crear_textura_icono(inst: String, tam: int = 96) -> ImageTexture:
	var img := Image.create(tam, tam, false, Image.FORMAT_RGBA8)
	var bg := Color(0.92, 0.80, 0.52, 1.0)
	var borde := Color(0.18, 0.11, 0.05, 1.0)
	var tinta := Color(0.08, 0.05, 0.03, 1.0)
	var crema := Color(0.98, 0.92, 0.72, 1.0)
	img.fill(bg)
	_rect_borde(img, 0, 0, tam, tam, 4, borde)
	_dibujar_instrumento(img, inst, int(tam / 2), int(tam / 2), int(tam * 0.36), tinta, crema)
	return ImageTexture.create_from_image(img)

static func crear_textura_partitura(secuencia: Array[String], mostrar_iconos: bool) -> ImageTexture:
	var w := 512
	var h := 340
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var papel := Color(0.93, 0.82, 0.56, 1.0)
	var borde := Color(0.24, 0.15, 0.07, 1.0)
	var linea := Color(0.45, 0.32, 0.16, 0.75)
	var tinta := Color(0.08, 0.05, 0.03, 1.0)
	var crema := Color(0.97, 0.90, 0.68, 1.0)
	var acento := Color(0.68, 0.42, 0.12, 1.0)

	img.fill(papel)
	_rect_borde(img, 4, 4, w - 8, h - 8, 5, borde)

	for fila_y in [95, 225]:
		for k in range(5):
			var ly: int = fila_y + k * 14
			_rect_lleno(img, 24, ly, w - 48, 2, linea)

	if mostrar_iconos and not secuencia.is_empty():
		var n := secuencia.size()
		var paso := int((w - 64) / max(1, n))
		for i in range(n):
			var cx: int = 32 + paso * i + int(paso / 2)
			var cy := 175
			_rect_lleno(img, cx - 44, cy - 52, 88, 104, Color(0.86, 0.73, 0.44, 1.0))
			_rect_borde(img, cx - 44, cy - 52, 88, 104, 3, borde)
			for dot in range(i + 1):
				var dx: int = cx - (i * 6) + dot * 12
				_circulo_lleno(img, dx, cy - 68, 4, acento)
			_dibujar_instrumento(img, secuencia[i], cx, cy, 32, tinta, crema)
	else:
		for i in range(4):
			var cx: int = 84 + i * 114
			_circulo_lleno(img, cx, 175, 10, linea)
			_circulo_lleno(img, cx, 175, 5, papel)

	return ImageTexture.create_from_image(img)

static func _dibujar_instrumento(img: Image, inst: String, cx: int, cy: int, r: int, tinta: Color, crema: Color):
	match inst:
		"Tambor":
			_circulo_lleno(img, cx, cy + 4, r, tinta)
			_circulo_lleno(img, cx, cy + 4, int(r * 0.72), crema)
			_circulo_lleno(img, cx, cy + 4, int(r * 0.22), tinta)
			_linea_gruesa(img, cx - r, cy - r + 2, cx + int(r * 0.5), cy - int(r * 0.1), 4, tinta)
			_linea_gruesa(img, cx + r, cy - r + 2, cx - int(r * 0.5), cy - int(r * 0.1), 4, tinta)
		"Piano":
			var pw := int(r * 1.9)
			var ph := int(r * 1.45)
			var x0 := cx - int(pw / 2)
			var y0 := cy - int(ph / 2)
			_rect_lleno(img, x0, y0, pw, ph, tinta)
			var ky := cy + 2
			_rect_lleno(img, x0 + 5, ky, pw - 10, int(ph * 0.34), crema)
			var nb := 5
			for k in range(nb):
				var tx := x0 + 9 + int(k * float(pw - 18) / float(nb))
				_rect_lleno(img, tx, ky, max(3, int(pw * 0.08)), int(ph * 0.20), tinta)
		"Banjo":
			# Cuerpo circular + mástil largo hacia arriba + clavijero
			var br := int(r * 0.52)
			_circulo_lleno(img, cx, cy + int(r * 0.36), br, tinta)
			_circulo_lleno(img, cx, cy + int(r * 0.36), int(br * 0.72), crema)
			_rect_lleno(img, cx - int(br * 0.45), cy + int(r * 0.46), int(br * 0.9), 4, tinta)
			_rect_lleno(img, cx - 3, cy - r - 4, 6, int(r * 1.15), tinta)
			_rect_lleno(img, cx - 7, cy - r - 8, 14, 12, tinta)
		"Violín", "Violonchelo":
			_rect_lleno(img, cx - 3, cy - r - 4, 6, int(r * 0.95), tinta)
			_circulo_lleno(img, cx, cy - int(r * 0.08), int(r * 0.38), tinta)
			_circulo_lleno(img, cx, cy + int(r * 0.36), int(r * 0.50), tinta)
			_circulo_lleno(img, cx, cy + int(r * 0.36), int(r * 0.30), crema)
			_rect_lleno(img, cx - 2, cy - int(r * 0.48), 4, int(r * 1.05), tinta)

static func crear_textura_nota_musical() -> ImageTexture:
	var s := 96
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var crema := Color(0.98, 0.84, 0.42, 1.0)
	var tinta := Color(0.08, 0.05, 0.03, 1.0)
	# Corchea con contorno oscuro y relleno dorado Bendy
	_circulo_lleno(img, 36, 68, 15, tinta)
	_circulo_lleno(img, 36, 68, 11, crema)
	_rect_lleno(img, 44, 18, 8, 52, tinta)
	_rect_lleno(img, 46, 20, 4, 48, crema)
	_linea_gruesa(img, 48, 22, 74, 34, 9, tinta)
	_linea_gruesa(img, 48, 22, 72, 33, 5, crema)
	return ImageTexture.create_from_image(img)

static func crear_textura_humo_cartoon() -> ImageTexture:
	# Nube de humo estilo caricatura años 30 en tonos crema/sepia con contorno grueso a tinta
	var s := 256
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var tinta := Color(0.09, 0.06, 0.03, 1.0)
	var sombra := Color(0.56, 0.44, 0.24, 0.96)
	var crema := Color(0.90, 0.78, 0.48, 0.98)

	var lobulos := [
		[128, 128, 58],
		[84, 134, 42],
		[172, 132, 42],
		[104, 96, 40],
		[152, 96, 40],
		[106, 158, 38],
		[150, 158, 38],
	]
	# Contorno exterior grueso a tinta
	for l in lobulos:
		_circulo_lleno(img, l[0], l[1], l[2] + 7, tinta)
	# Base sombreada sepia
	for l in lobulos:
		_circulo_lleno(img, l[0], l[1], l[2], sombra)
	# Centro luminoso crema desplazado hacia arriba
	for l in lobulos:
		_circulo_lleno(img, l[0], l[1] - 6, max(10, l[2] - 10), crema)
	return ImageTexture.create_from_image(img)

static func reproducir_humo_cartoon(padre: Node3D, origen: Vector3):
	if not is_instance_valid(padre):
		return
	var tex_humo := crear_textura_humo_cartoon()
	var cont := Node3D.new()
	cont.position = origen + Vector3(0, 0.25, 0)
	padre.add_child(cont)

	# Nube central expansiva
	var central := Sprite3D.new()
	central.texture = tex_humo
	central.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	central.pixel_size = 0.0085
	central.scale = Vector3(0.25, 0.25, 0.25)
	cont.add_child(central)

	var tw_c := cont.create_tween().set_parallel(true)
	tw_c.tween_property(central, "scale", Vector3(1.55, 1.45, 1.55), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw_c.tween_property(central, "position:y", 0.45, 0.95).set_trans(Tween.TRANS_SINE)
	tw_c.tween_property(central, "modulate:a", 0.0, 0.55).set_delay(0.45)

	# 6 ráfagas radiales de humo + líneas de velocidad estilo cómic/caricatura
	var mat_linea := StandardMaterial3D.new()
	mat_linea.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_linea.albedo_color = Color(0.08, 0.05, 0.03)

	for i in range(6):
		var ang := (TAU / 6.0) * float(i) + 0.25
		var dir := Vector3(cos(ang), randf_range(0.18, 0.55), sin(ang)).normalized()

		var puff := Sprite3D.new()
		puff.texture = tex_humo
		puff.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		puff.pixel_size = 0.0055
		puff.scale = Vector3(0.20, 0.20, 0.20)
		cont.add_child(puff)

		var dest := dir * randf_range(1.35, 1.95)
		var tw_p := cont.create_tween().set_parallel(true)
		tw_p.tween_property(puff, "position", dest, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw_p.tween_property(puff, "scale", Vector3(0.85, 0.85, 0.85), 0.30).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw_p.tween_property(puff, "modulate:a", 0.0, 0.45).set_delay(0.35)

		# Línea de impacto a tinta
		var raya := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.035, 0.035, 0.75)
		raya.mesh = bm
		raya.material_override = mat_linea
		raya.position = dir * 0.45
		raya.look_at_from_position(dir * 0.45, dir * 1.5, Vector3.UP)
		cont.add_child(raya)
		var tw_r := cont.create_tween().set_parallel(true)
		tw_r.tween_property(raya, "position", dir * 1.65, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw_r.tween_property(raya, "scale", Vector3(0.05, 0.05, 0.05), 0.35)

	padre.get_tree().create_timer(1.25).timeout.connect(func():
		if is_instance_valid(cont):
			cont.queue_free()
	)

static func reproducir_nota_instrumento(host: Node, inst: String, num_nota: int = 1, vol_db: float = -6.0, pitch: float = 1.0):
	var fmt: String = str(RUTAS_NOTAS.get(inst, ""))
	if fmt == "":
		return
	var ruta := fmt % clampi(num_nota, 1, 10)
	if not ResourceLoader.exists(ruta):
		return
	var st := load(ruta) as AudioStream
	if not st:
		return
	var asp := AudioStreamPlayer.new()
	asp.stream = st
	asp.volume_db = vol_db
	asp.pitch_scale = pitch
	host.add_child(asp)
	asp.finished.connect(asp.queue_free)
	asp.play()

static func reproducir_melodia_banda(host: Node, nodos_inst: Dictionary):
	# 3 melodías multi-instrumento de ~5.8s inspiradas en temas clásicos (Ragtime, Vals, Swing)
	var melodias := [
		# 0: Estilo The Entertainer (Ragtime)
		[
			{"t": 0.00, "i": "Piano", "n": 3, "p": 1.00}, {"t": 0.00, "i": "Contrabajo", "n": 1, "p": 0.95}, {"t": 0.00, "i": "Tambor", "n": 1, "p": 1.0},
			{"t": 0.24, "i": "Piano", "n": 4, "p": 1.02}, {"t": 0.24, "i": "Banjo", "n": 2, "p": 1.00},
			{"t": 0.48, "i": "Piano", "n": 5, "p": 1.00}, {"t": 0.48, "i": "Tambor", "n": 3, "p": 1.0},
			{"t": 0.72, "i": "Piano", "n": 8, "p": 1.04}, {"t": 0.72, "i": "Contrabajo", "n": 3, "p": 1.0},
			{"t": 0.96, "i": "Piano", "n": 5, "p": 1.00}, {"t": 0.96, "i": "Banjo", "n": 5, "p": 1.0}, {"t": 0.96, "i": "Tambor", "n": 1, "p": 1.0},
			{"t": 1.20, "i": "Piano", "n": 8, "p": 1.04},
			{"t": 1.44, "i": "Piano", "n": 5, "p": 1.00}, {"t": 1.44, "i": "Violín", "n": 4, "p": 1.0}, {"t": 1.44, "i": "Tambor", "n": 4, "p": 1.0},
			{"t": 1.68, "i": "Piano", "n": 9, "p": 1.06}, {"t": 1.68, "i": "Contrabajo", "n": 5, "p": 1.0},
			{"t": 2.04, "i": "Banjo", "n": 7, "p": 1.02}, {"t": 2.04, "i": "Tambor", "n": 2, "p": 1.0},
			{"t": 2.28, "i": "Piano", "n": 8, "p": 1.00}, {"t": 2.28, "i": "Violín", "n": 6, "p": 1.0},
			{"t": 2.52, "i": "Piano", "n": 7, "p": 1.00}, {"t": 2.52, "i": "Contrabajo", "n": 4, "p": 1.0}, {"t": 2.52, "i": "Tambor", "n": 1, "p": 1.0},
			{"t": 2.76, "i": "Piano", "n": 6, "p": 1.00}, {"t": 2.76, "i": "Banjo", "n": 4, "p": 1.0},
			{"t": 3.00, "i": "Piano", "n": 5, "p": 1.00}, {"t": 3.00, "i": "Tambor", "n": 3, "p": 1.0},
			{"t": 3.24, "i": "Piano", "n": 6, "p": 1.02}, {"t": 3.24, "i": "Contrabajo", "n": 2, "p": 1.0},
			{"t": 3.48, "i": "Piano", "n": 7, "p": 1.04}, {"t": 3.48, "i": "Violín", "n": 7, "p": 1.0}, {"t": 3.48, "i": "Tambor", "n": 5, "p": 1.0},
			{"t": 3.72, "i": "Banjo", "n": 8, "p": 1.05}, {"t": 3.72, "i": "Contrabajo", "n": 5, "p": 1.0},
			{"t": 3.96, "i": "Piano", "n": 8, "p": 1.00}, {"t": 3.96, "i": "Tambor", "n": 1, "p": 1.0},
			{"t": 4.20, "i": "Piano", "n": 5, "p": 1.00}, {"t": 4.20, "i": "Violín", "n": 5, "p": 1.0},
			{"t": 4.44, "i": "Banjo", "n": 6, "p": 1.00}, {"t": 4.44, "i": "Contrabajo", "n": 3, "p": 1.0}, {"t": 4.44, "i": "Tambor", "n": 2, "p": 1.0},
			{"t": 4.68, "i": "Piano", "n": 7, "p": 1.02}, {"t": 4.68, "i": "Violín", "n": 8, "p": 1.02},
			{"t": 4.92, "i": "Piano", "n": 9, "p": 1.04}, {"t": 4.92, "i": "Tambor", "n": 4, "p": 1.0},
			{"t": 5.16, "i": "Piano", "n": 10, "p": 1.06}, {"t": 5.16, "i": "Banjo", "n": 10, "p": 1.04}, {"t": 5.16, "i": "Violín", "n": 10, "p": 1.04}, {"t": 5.16, "i": "Contrabajo", "n": 1, "p": 1.0}, {"t": 5.16, "i": "Tambor", "n": 6, "p": 1.0},
		],
		# 1: Estilo Vals Clásico del Estudio
		[
			{"t": 0.00, "i": "Violín", "n": 2, "p": 1.0}, {"t": 0.00, "i": "Contrabajo", "n": 1, "p": 1.0}, {"t": 0.00, "i": "Tambor", "n": 2, "p": 1.0},
			{"t": 0.28, "i": "Piano", "n": 4, "p": 1.0}, {"t": 0.56, "i": "Piano", "n": 6, "p": 1.0},
			{"t": 0.84, "i": "Violín", "n": 4, "p": 1.0}, {"t": 0.84, "i": "Contrabajo", "n": 3, "p": 1.0}, {"t": 0.84, "i": "Banjo", "n": 4, "p": 1.0},
			{"t": 1.12, "i": "Piano", "n": 5, "p": 1.0}, {"t": 1.40, "i": "Tambor", "n": 4, "p": 1.0},
			{"t": 1.68, "i": "Violín", "n": 6, "p": 1.02}, {"t": 1.68, "i": "Contrabajo", "n": 5, "p": 1.0},
			{"t": 1.96, "i": "Banjo", "n": 6, "p": 1.0}, {"t": 2.24, "i": "Piano", "n": 7, "p": 1.0},
			{"t": 2.52, "i": "Violín", "n": 8, "p": 1.04}, {"t": 2.52, "i": "Tambor", "n": 1, "p": 1.0},
			{"t": 2.80, "i": "Contrabajo", "n": 4, "p": 1.0}, {"t": 3.08, "i": "Banjo", "n": 5, "p": 1.0},
			{"t": 3.36, "i": "Violín", "n": 7, "p": 1.0}, {"t": 3.36, "i": "Piano", "n": 6, "p": 1.0}, {"t": 3.36, "i": "Tambor", "n": 3, "p": 1.0},
			{"t": 3.64, "i": "Violín", "n": 5, "p": 1.0}, {"t": 3.92, "i": "Banjo", "n": 4, "p": 1.0},
			{"t": 4.20, "i": "Violín", "n": 6, "p": 1.02}, {"t": 4.20, "i": "Contrabajo", "n": 2, "p": 1.0}, {"t": 4.20, "i": "Tambor", "n": 5, "p": 1.0},
			{"t": 4.48, "i": "Piano", "n": 8, "p": 1.0}, {"t": 4.76, "i": "Banjo", "n": 7, "p": 1.0},
			{"t": 5.04, "i": "Violín", "n": 9, "p": 1.04}, {"t": 5.04, "i": "Piano", "n": 9, "p": 1.04}, {"t": 5.04, "i": "Contrabajo", "n": 1, "p": 1.0}, {"t": 5.04, "i": "Tambor", "n": 6, "p": 1.0},
		],
		# 2: Estilo Swing años 30
		[
			{"t": 0.00, "i": "Banjo", "n": 1, "p": 1.0}, {"t": 0.00, "i": "Contrabajo", "n": 1, "p": 1.0}, {"t": 0.00, "i": "Tambor", "n": 1, "p": 1.0},
			{"t": 0.22, "i": "Banjo", "n": 3, "p": 1.0}, {"t": 0.44, "i": "Banjo", "n": 5, "p": 1.0}, {"t": 0.44, "i": "Tambor", "n": 2, "p": 1.0},
			{"t": 0.66, "i": "Banjo", "n": 7, "p": 1.0}, {"t": 0.88, "i": "Piano", "n": 6, "p": 1.0}, {"t": 0.88, "i": "Contrabajo", "n": 3, "p": 1.0},
			{"t": 1.12, "i": "Violín", "n": 5, "p": 1.0}, {"t": 1.12, "i": "Tambor", "n": 3, "p": 1.0},
			{"t": 1.36, "i": "Violín", "n": 7, "p": 1.02}, {"t": 1.60, "i": "Violín", "n": 9, "p": 1.04}, {"t": 1.60, "i": "Contrabajo", "n": 5, "p": 1.0},
			{"t": 1.84, "i": "Piano", "n": 4, "p": 1.0}, {"t": 1.84, "i": "Tambor", "n": 4, "p": 1.0},
			{"t": 2.08, "i": "Piano", "n": 6, "p": 1.0}, {"t": 2.32, "i": "Piano", "n": 8, "p": 1.02}, {"t": 2.32, "i": "Banjo", "n": 6, "p": 1.0},
			{"t": 2.56, "i": "Contrabajo", "n": 2, "p": 1.0}, {"t": 2.56, "i": "Tambor", "n": 1, "p": 1.0},
			{"t": 2.80, "i": "Banjo", "n": 4, "p": 1.0}, {"t": 3.04, "i": "Banjo", "n": 6, "p": 1.0},
			{"t": 3.28, "i": "Violín", "n": 8, "p": 1.0}, {"t": 3.28, "i": "Tambor", "n": 3, "p": 1.0},
			{"t": 3.52, "i": "Piano", "n": 7, "p": 1.0}, {"t": 3.52, "i": "Contrabajo", "n": 4, "p": 1.0},
			{"t": 3.76, "i": "Piano", "n": 5, "p": 1.0}, {"t": 4.00, "i": "Banjo", "n": 8, "p": 1.04}, {"t": 4.00, "i": "Tambor", "n": 5, "p": 1.0},
			{"t": 4.24, "i": "Violín", "n": 6, "p": 1.0}, {"t": 4.48, "i": "Violín", "n": 8, "p": 1.02}, {"t": 4.48, "i": "Contrabajo", "n": 6, "p": 1.0},
			{"t": 4.72, "i": "Piano", "n": 9, "p": 1.04}, {"t": 4.72, "i": "Tambor", "n": 2, "p": 1.0},
			{"t": 5.04, "i": "Banjo", "n": 10, "p": 1.04}, {"t": 5.04, "i": "Piano", "n": 10, "p": 1.04}, {"t": 5.04, "i": "Violín", "n": 10, "p": 1.04}, {"t": 5.04, "i": "Contrabajo", "n": 1, "p": 1.0}, {"t": 5.04, "i": "Tambor", "n": 6, "p": 1.0},
		],
	]

	var tema: Array = melodias[randi() % melodias.size()]
	var tex_nota := crear_textura_nota_musical()

	# Guardamos transformaciones originales de los 5 instrumentos del escenario
	var origs := {}
	for k in nodos_inst.keys():
		var nd := nodos_inst[k] as Node3D
		if is_instance_valid(nd):
			origs[k] = {"pos": nd.position, "rot": nd.rotation, "scl": nd.scale}

	# Disparamos notas y animación de baile por evento de la melodía (duración mínima ~5.8s)
	var t_ant := 0.0
	for ev in tema:
		var dt := float(ev["t"]) - t_ant
		if dt > 0.005:
			await host.get_tree().create_timer(dt).timeout
		t_ant = float(ev["t"])
		var inst_k: String = str(ev["i"])
		reproducir_nota_instrumento(host, inst_k, int(ev["n"]), -5.0, float(ev["p"]))
		var nd := nodos_inst.get(inst_k) as Node3D
		if is_instance_valid(nd) and origs.has(inst_k):
			_animar_golpe_instrumento(nd, origs[inst_k], tex_nota)

	await host.get_tree().create_timer(0.85).timeout
	for k in origs.keys():
		var nd := nodos_inst.get(k) as Node3D
		if is_instance_valid(nd):
			nd.position = origs[k]["pos"]
			nd.rotation = origs[k]["rot"]
			nd.scale = origs[k]["scl"]

static func _animar_golpe_instrumento(nd: Node3D, orig: Dictionary, tex_nota: Texture2D):
	var p0: Vector3 = orig["pos"]
	var r0: Vector3 = orig["rot"]
	var s0: Vector3 = orig["scl"]
	var tw := nd.create_tween().set_parallel(true)
	tw.tween_property(nd, "position:y", p0.y + 0.09, 0.11).set_trans(Tween.TRANS_SINE)
	tw.tween_property(nd, "rotation:z", r0.z + randf_range(-0.08, 0.08), 0.11)
	tw.tween_property(nd, "scale", s0 * Vector3(1.06, 1.08, 1.06), 0.11)
	tw.chain().set_parallel(true)
	tw.tween_property(nd, "position:y", p0.y, 0.15).set_trans(Tween.TRANS_SINE)
	tw.tween_property(nd, "rotation:z", r0.z, 0.15)
	tw.tween_property(nd, "scale", s0, 0.15)

	# Partícula de nota musical flotando arriba del instrumento
	var nota := Sprite3D.new()
	nota.texture = tex_nota
	nota.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	nota.pixel_size = 0.0045
	nota.global_position = nd.global_position + Vector3(randf_range(-0.22, 0.22), 0.85, randf_range(-0.22, 0.22))
	nd.get_tree().current_scene.add_child(nota)
	var tw_n := nota.create_tween().set_parallel(true)
	tw_n.tween_property(nota, "position:y", nota.position.y + randf_range(0.95, 1.45), 0.95).set_trans(Tween.TRANS_SINE)
	tw_n.tween_property(nota, "position:x", nota.position.x + randf_range(-0.35, 0.35), 0.95)
	tw_n.tween_property(nota, "modulate:a", 0.0, 0.45).set_delay(0.50)
	tw_n.finished.connect(nota.queue_free)

static func explotar_piano_3d(piano: Node3D, piso_y: float):
	if not is_instance_valid(piano):
		return
	var partes := piano.find_children("Parte_*", "MeshInstance3D", true, false)
	if partes.is_empty():
		piano.queue_free()
		return
	var tw := piano.create_tween().set_parallel(true)
	for m in partes:
		var mi := m as MeshInstance3D
		if not mi:
			continue
		var dir := Vector3(randf_range(-1.4, 1.4), randf_range(0.6, 1.5), randf_range(-1.4, 1.4))
		if dir.length() < 0.25:
			dir = Vector3(0.8, 0.9, 0.6)
		var dest := mi.position + dir * 1.15
		dest.y = maxf(0.08, piso_y - piano.global_position.y + 0.14)
		var rot_d := Vector3(randf_range(-3.2, 3.2), randf_range(-3.5, 3.5), randf_range(-3.2, 3.2))
		tw.tween_property(mi, "position", dest, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(mi, "rotation", mi.rotation + rot_d, 0.60)
		tw.tween_property(mi, "scale", Vector3(0.01, 0.01, 0.01), 0.42).set_delay(0.85)
	piano.get_tree().create_timer(1.4).timeout.connect(func():
		if is_instance_valid(piano):
			piano.queue_free()
	)

static func _rect_lleno(img: Image, x: int, y: int, w: int, h: int, c: Color):
	var iw := img.get_width()
	var ih := img.get_height()
	for yy in range(maxi(0, y), mini(ih, y + h)):
		for xx in range(maxi(0, x), mini(iw, x + w)):
			img.set_pixel(xx, yy, c)

static func _rect_borde(img: Image, x: int, y: int, w: int, h: int, t: int, c: Color):
	_rect_lleno(img, x, y, w, t, c)
	_rect_lleno(img, x, y + h - t, w, t, c)
	_rect_lleno(img, x, y, t, h, c)
	_rect_lleno(img, x + w - t, y, t, h, c)

static func _circulo_lleno(img: Image, cx: int, cy: int, rad: int, c: Color):
	var iw := img.get_width()
	var ih := img.get_height()
	var r2 := rad * rad
	for yy in range(maxi(0, cy - rad), mini(ih, cy + rad + 1)):
		var dy := yy - cy
		for xx in range(maxi(0, cx - rad), mini(iw, cx + rad + 1)):
			var dx := xx - cx
			if dx * dx + dy * dy <= r2:
				img.set_pixel(xx, yy, c)

static func _linea_gruesa(img: Image, x0: int, y0: int, x1: int, y1: int, g: int, c: Color):
	var pasos := maxi(absi(x1 - x0), absi(y1 - y0)) + 1
	var r := maxi(1, int(g / 2))
	for i in range(pasos + 1):
		var t := float(i) / float(pasos)
		_circulo_lleno(img, int(round(lerpf(x0, x1, t))), int(round(lerpf(y0, y1, t))), r, c)
