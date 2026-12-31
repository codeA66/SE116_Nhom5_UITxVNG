class_name StoryFrameView
extends Control
## Tái sử dụng các TextureRect khi đổi góc nhìn, nhả ảnh khi hết chuyển cảnh.

signal motion_finished

var _frame: StoryFrameData
var _pictures: Array[TextureRect] = []
var _animated_layers: PackedInt32Array
var _has_bob: bool = false
var _motion: Tween
var _ambient: Tween
var _progress: float = 0.0
var _phase: float = 0.0

@onready var _layers: Control = $Layers
@onready var _glow: TextureRect = $Glow


func _ready() -> void:
	resized.connect(_layout)


func prepare(frame: StoryFrameData, take_texture: Callable) -> void:
	_frame = frame
	_progress = 0.0
	_phase = 0.0
	_has_bob = false
	_animated_layers.clear()
	for index: int in frame.layers.size():
		var layer: StoryLayerData = frame.layers[index]
		var picture: TextureRect = _get_picture(index)
		picture.texture = take_texture.call(layer.texture_path) as Texture2D
		picture.rotation_degrees = layer.rotation_degrees
		picture.modulate.a = layer.opacity
		picture.show()
		if layer.start_offset != Vector2.ZERO or layer.bob > 0.0:
			_animated_layers.append(index)
		if layer.bob > 0.0:
			_has_bob = true
	_glow.modulate = frame.light_color
	_glow.visible = frame.light_color.a > 0.0
	_layout()
	_update_light()
	show()


func play_motion(duration: float, ambient_duration: float) -> void:
	_motion = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_motion.tween_method(_animate, 0.0, 1.0, duration)
	_motion.finished.connect(motion_finished.emit, CONNECT_ONE_SHOT)
	if not _has_bob:
		return
	_ambient = create_tween().set_loops()
	_ambient.tween_method(_oscillate, 0.0, TAU, ambient_duration)


func freeze() -> void:
	if _motion:
		_motion.kill()
		_motion = null
	if _ambient:
		_ambient.kill()
		_ambient = null


func release() -> void:
	freeze()
	hide()
	for picture: TextureRect in _pictures:
		picture.texture = null
		picture.hide()
	_frame = null


func _get_picture(index: int) -> TextureRect:
	if index == _pictures.size():
		var picture := TextureRect.new()
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_layers.add_child(picture)
		_pictures.append(picture)
	return _pictures[index]


func _layout() -> void:
	if _frame == null:
		return
	for index: int in _frame.layers.size():
		_pictures[index].size = size * _frame.layers[index].bounds.size
		_place_layer(index)
	_glow.size = Vector2.ONE * size.y * _frame.light_diameter
	_glow.position = size * _frame.light_position - _glow.size * 0.5
	_apply_framing()


func _animate(progress: float) -> void:
	_progress = progress
	_apply_framing()
	_update_light()
	for index: int in _animated_layers:
		_place_layer(index)


func _oscillate(phase: float) -> void:
	_phase = phase
	for index: int in _animated_layers:
		_place_layer(index)


func _apply_framing() -> void:
	var anchor: Vector2 = _frame.start_anchor.lerp(_frame.end_anchor, _progress)
	pivot_offset = size * anchor.clamp(Vector2.ZERO, Vector2.ONE)
	scale = Vector2.ONE * lerpf(_frame.start_zoom, _frame.zoom, _progress)
	_layers.modulate = Color.WHITE.lerp(_frame.shade_at_end, _progress)


func _place_layer(index: int) -> void:
	var layer: StoryLayerData = _frame.layers[index]
	var offset: Vector2 = layer.start_offset * (1.0 - _progress)
	offset.y += sin(_phase) * layer.bob
	_pictures[index].position = size * (layer.bounds.position + offset)


func _update_light() -> void:
	_glow.modulate.a = _frame.light_color.a * lerpf(_frame.light_start, _frame.light_end, _progress)
