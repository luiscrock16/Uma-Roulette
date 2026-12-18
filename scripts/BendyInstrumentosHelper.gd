extends RefCounted

# Utilidades procedurales para el minijuego musical del Capítulo 2 de Bendy:
# - Texturas de partitura (con o sin secuencia de instrumentos) e iconos de botones
# - Audio WAV sintetizado en memoria (melodía ragtime de éxito + choque de piano)
# - Malla simple 3D de piano vertical/de cola para la penalización por fallo

const INSTRUMENTOS := ["Tambor", "Piano", "Bongos", "Violonchelo"]

static func crear_textura_icono(inst: String, tam: int = 96) -> ImageTexture:
	var img := Image.create(tam, tam, false, Image.FORMAT_RGBA8)
	var bg := Color(0.92, 0.80, 0.52, 1.0)
	var borde := Color(0.18, 0.11, 0.05, 1.0)
	var tinta := Color(0.08, 0.05, 0.03, 1.0)
	var crema := Color(0.98, 0.92, 0.72, 1.0)
	img.fill(bg)
	_rect_borde(img, 0, 0, tam, tam, 4, borde)
	_dibujar_instrumento(img, inst, tam / 2, tam / 2, int(tam * 0.36), tinta, crema)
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

	# Pentagrama musical clásico (5 líneas horizontales)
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
			# Recuadro de cada nota/instrumento
			_rect_lleno(img, cx - 44, cy - 52, 88, 104, Color(0.86, 0.73, 0.44, 1.0))
			_rect_borde(img, cx - 44, cy - 52, 88, 104, 3, borde)
			# Número de orden arriba (1..4) en barras simples
			for dot in range(i + 1):
				var dx: int = cx - (i * 6) + dot * 12
				_circulo_lleno(img, dx, cy - 68, 4, acento)
			_dibujar_instrumento(img, secuencia[i], cx, cy, 32, tinta, crema)
	else:
		# Clave simple / signos de interrogación cuando desaparece la secuencia
		for i in range(4):
			var cx: int = 84 + i * 114
			_circulo_lleno(img, cx, 175, 10, linea)
			_circulo_lleno(img, cx, 175, 5, papel)

	return ImageTexture.create_from_image(img)

static func _dibujar_instrumento(img: Image, inst: String, cx: int, cy: int, r: int, tinta: Color, crema: Color):
	match inst:
		"Tambor":
			# Cuerpo circular tipo bombo + baquetas cruzadas
			_circulo_lleno(img, cx, cy + 4, r, tinta)
			_circulo_lleno(img, cx, cy + 4, int(r * 0.72), crema)
			_circulo_lleno(img, cx, cy + 4, int(r * 0.22), tinta)
			_linea_gruesa(img, cx - r, cy - r + 2, cx + int(r * 0.5), cy - int(r * 0.1), 4, tinta)
			_linea_gruesa(img, cx + r, cy - r + 2, cx - int(r * 0.5), cy - int(r * 0.1), 4, tinta)
		"Piano":
			# Silueta de piano vertical con teclas blancas y negras
			var pw := int(r * 1.9)
			var ph := int(r * 1.45)
			var x0 := cx - int(pw / 2)
			var y0 := cy - int(ph / 2)
			_rect_lleno(img, x0, y0, pw, ph, tinta)
			# Tapa de teclado blanca
			var ky := cy + 2
			_rect_lleno(img, x0 + 5, ky, pw - 10, int(ph * 0.34), crema)
			# Teclas negras
			var nb := 5
			for k in range(nb):
				var tx := x0 + 9 + int(k * float(pw - 18) / float(nb))
				_rect_lleno(img, tx, ky, max(3, int(pw * 0.08)), int(ph * 0.20), tinta)
		"Bongos":
			# Dos tambores juntos inclinados
			var rx := int(r * 0.50)
			_rect_lleno(img, cx - int(r * 0.92), cy - int(r * 0.35), int(r * 0.78), int(r * 0.95), tinta)
			_circulo_lleno(img, cx - int(r * 0.53), cy - int(r * 0.35), int(rx * 0.85), crema)
			_rect_borde(img, cx - int(r * 0.92), cy - int(r * 0.35), int(r * 0.78), int(r * 0.95), 2, tinta)
			_rect_lleno(img, cx + int(r * 0.14), cy - int(r * 0.25), int(r * 0.72), int(r * 0.85), tinta)
			_circulo_lleno(img, cx + int(r * 0.50), cy - int(r * 0.25), int(rx * 0.78), crema)
		"Violonchelo":
			# Mástil largo + figura de 8 del violonchelo + pica inferior
			_rect_lleno(img, cx - 3, cy - r - 6, 6, r, tinta)
			_circulo_lleno(img, cx, cy - int(r * 0.10), int(r * 0.44), tinta)
			_circulo_lleno(img, cx, cy + int(r * 0.38), int(r * 0.58), tinta)
			_circulo_lleno(img, cx, cy + int(r * 0.38), int(r * 0.38), crema)
			_rect_lleno(img, cx - 2, cy - int(r * 0.5), 4, int(r * 1.1), tinta)
			_rect_lleno(img, cx - 2, cy + int(r * 0.85), 4, int(r * 0.35), tinta)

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

static func crear_piano_3d() -> Node3D:
	var raiz := Node3D.new()
	raiz.name = "PianoCastigo"

	var mat_madera := StandardMaterial3D.new()
	mat_madera.albedo_color = Color(0.11, 0.06, 0.03)
	mat_madera.roughness = 0.55

	var mat_teclas := StandardMaterial3D.new()
	mat_teclas.albedo_color = Color(0.92, 0.85, 0.65)
	mat_teclas.roughness = 0.45

	var mat_oro := StandardMaterial3D.new()
	mat_oro.albedo_color = Color(0.75, 0.55, 0.18)
	mat_oro.metallic = 0.6
	mat_oro.roughness = 0.35

	var cuerpo := MeshInstance3D.new()
	var bm_c := BoxMesh.new()
	bm_c.size = Vector3(1.55, 1.15, 0.92)
	cuerpo.mesh = bm_c
	cuerpo.position = Vector3(0, 0.62, 0)
	cuerpo.material_override = mat_madera
	raiz.add_child(cuerpo)

	var tapa := MeshInstance3D.new()
	var bm_t := BoxMesh.new()
	bm_t.size = Vector3(1.62, 0.10, 0.98)
	tapa.mesh = bm_t
	tapa.position = Vector3(0, 1.22, 0)
	tapa.material_override = mat_madera
	raiz.add_child(tapa)

	var teclado := MeshInstance3D.new()
	var bm_k := BoxMesh.new()
	bm_k.size = Vector3(1.46, 0.12, 0.34)
	teclado.mesh = bm_k
	teclado.position = Vector3(0, 0.60, 0.52)
	teclado.material_override = mat_teclas
	raiz.add_child(teclado)

	for lx in [-0.66, 0.66]:
		for lz in [-0.36, 0.36]:
			var pata := MeshInstance3D.new()
			var bm_p := BoxMesh.new()
			bm_p.size = Vector3(0.11, 0.30, 0.11)
			pata.mesh = bm_p
			pata.position = Vector3(lx, 0.12, lz)
			pata.material_override = mat_oro
			raiz.add_child(pata)

	return raiz

static func crear_audio_melodia_exito() -> AudioStreamWAV:
	# Melodía ragtime de 1930 (8 notas rápidas alegres en 2.2s)
	var sr := 22050
	var dur := 2.25
	var n := int(sr * dur)
	var notas := [
		{"t0": 0.00, "d": 0.22, "f": 523.25}, # Do5
		{"t0": 0.20, "d": 0.22, "f": 659.25}, # Mi5
		{"t0": 0.40, "d": 0.22, "f": 783.99}, # Sol5
		{"t0": 0.62, "d": 0.20, "f": 698.46}, # Fa5
		{"t0": 0.84, "d": 0.20, "f": 783.99}, # Sol5
		{"t0": 1.06, "d": 0.24, "f": 880.00}, # La5
		{"t0": 1.32, "d": 0.85, "f": 1046.50}, # Do6
	]
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / float(sr)
		var v := 0.0
		for nota in notas:
			var dt: float = t - float(nota["t0"])
			var nd: float = float(nota["d"])
			if dt >= 0.0 and dt <= nd:
				var env := minf(1.0, dt * 45.0) * exp(-dt * 4.2)
				var f: float = float(nota["f"])
				v += (sin(TAU * f * dt) * 0.65 + sin(TAU * f * 2.0 * dt) * 0.22 + sin(TAU * f * 0.5 * dt) * 0.25) * env
		var s := clampi(int(v * 0.35 * 32767.0), -32767, 32767)
		data[i * 2] = s & 0xFF
		data[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sr
	wav.stereo = false
	wav.data = data
	return wav

static func crear_audio_golpe_piano() -> AudioStreamWAV:
	# Choque cómico-pesado de piano cayendo: impacto grave + cuerdas disonantes vibrando
	var sr := 22050
	var dur := 1.45
	var n := int(sr * dur)
	var freqs := [98.0, 110.0, 138.6, 185.0, 233.1, 293.7, 370.0]
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / float(sr)
		var thud := sin(TAU * (65.0 - minf(t, 0.2) * 180.0) * t) * exp(-t * 11.0) * 0.9
		var chords := 0.0
		var env_c := exp(-t * 3.1)
		for f in freqs:
			chords += sin(TAU * f * t + sin(t * 28.0) * 0.4)
		chords = (chords / float(freqs.size())) * env_c * 0.75
		var v := thud + chords
		var s := clampi(int(v * 0.52 * 32767.0), -32767, 32767)
		data[i * 2] = s & 0xFF
		data[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sr
	wav.stereo = false
	wav.data = data
	return wav
