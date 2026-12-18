extends Node3D

@export_range(-40.0, 0.0, 0.5) var volumen_db: float = -16.0

@onready var _viewport: SubViewport = $SubViewport
@onready var _video: VideoStreamPlayer = $SubViewport/VideoStreamPlayer
@onready var _malla: MeshInstance3D = $PantallaVideoMesh

var _estaba_visible: bool = false

func _ready():
	if _video:
		_video.volume_db = volumen_db
	if _malla and _viewport:
		var mat := _malla.get_surface_override_material(0) as ShaderMaterial
		if mat:
			mat.set_shader_parameter("tex_video", _viewport.get_texture())
	_actualizar_estado_video()

func _process(_delta: float):
	var vis := is_visible_in_tree()
	if vis != _estaba_visible:
		_actualizar_estado_video()

func _actualizar_estado_video():
	_estaba_visible = is_visible_in_tree()
	if not _video:
		return
	if _estaba_visible:
		_video.paused = false
		if not _video.is_playing():
			_video.play()
	else:
		_video.paused = true
