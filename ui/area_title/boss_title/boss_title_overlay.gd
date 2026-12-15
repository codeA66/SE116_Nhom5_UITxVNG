class_name BossTitleOverlay
extends CanvasLayer
## Lớp phủ hiện Tên - Biệt danh Boss (`Name - The ...`) khi camera zoom mở màn, kèm hiệu ứng theo nguyên tố.
## Tự gắn làm singleton nhẹ trong SceneTree; không phụ thuộc autoload ngoài để chạy độc lập cả trong scene test/render.

signal title_started(data: BossTitleData)
signal title_finished(data: BossTitleData)

const OVERLAY_SCENE: PackedScene = preload("res://ui/area_title/boss_title/boss_title_overlay.tscn")
const NODE_NAME := &"BossTitleOverlay"
const VERTICAL_ANCHOR: float = 0.77

var _current_data: BossTitleData
var _tween: Tween
var _clock: float = 0.0
var _zoom: float = 1.0
var _stage_mode: int = 0 # 0 idle, 1 reveal, 2 hold, 3 dissolve
var _stage_progress: float = 0.0

@onready var _root: Control = $Root
@onready var _band: TextureRect = $Root/Band
@onready var _block: VBoxContainer = $Root/Block
@onready var _title: Label = $Root/Block/Title
@onready var _rule: OrnamentDivider = $Root/Block/Rule
@onready var _particles: BossTitleParticles = $Root/Particles
@onready var _sound: AudioStreamPlayer = $Sound
@onready var _material: ShaderMaterial = _title.material as ShaderMaterial


static func present(caller: Node, data: BossTitleData) -> BossTitleOverlay:
	if caller == null or not caller.is_inside_tree() or data == null:
		return null
	var tree := caller.get_tree()
	if tree == null or tree.root == null:
		return null
	var overlay := tree.root.get_node_or_null(NodePath(NODE_NAME)) as BossTitleOverlay
	if overlay == null:
		overlay = OVERLAY_SCENE.instantiate() as BossTitleOverlay
		overlay.name = NODE_NAME
		tree.root.add_child(overlay)
	overlay.show_title(data)
	return overlay


static func dismiss_active(caller: Node) -> void:
	if caller == null or not caller.is_inside_tree():
		return
	var tree := caller.get_tree()
	if tree == null or tree.root == null:
		return
	var overlay := tree.root.get_node_or_null(NodePath(NODE_NAME)) as BossTitleOverlay
	if overlay != null:
		overlay.dismiss()


func _ready() -> void:
	add_to_group(&"gameplay_overlay")
	_root.hide()
	set_process(false)


func _process(delta: float) -> void:
	_clock += delta
	if _material != null:
		_material.set_shader_parameter(&"clock", _clock)
		_material.set_shader_parameter(&"title_rect", _compute_title_uv_rect())
	if _particles != null:
		_particles.set_stage(_stage_mode, _stage_progress, _compute_title_screen_rect())


func is_showing() -> bool:
	return _tween != null and _tween.is_valid()


func get_current_data() -> BossTitleData:
	return _current_data


func get_shader_material() -> ShaderMaterial:
	return _material


func show_title(data: BossTitleData) -> void:
	if data == null or data.boss_name.is_empty():
		return
	if is_showing():
		_tween.kill()
		_tween = null
	_current_data = data
	_clock = 0.0
	_stage_mode = 0
	_stage_progress = 0.0

	var palette: Dictionary = data.get_palette()
	var text_col: Color = palette[&"text"]
	var accent_col: Color = palette[&"accent"]
	var core_col: Color = palette[&"core"]
	var ash_col: Color = palette[&"ash"]

	_title.text = data.get_full_title()
	_title.add_theme_color_override(&"font_color", text_col)
	_rule.color = accent_col.lerp(text_col, 0.35)
	_rule.color.a = 0.90
	_rule.reveal = 0.0
	_band.modulate.a = 0.0
	_root.modulate.a = 1.0
	_set_zoom(1.04)

	if _material != null:
		_material.set_shader_parameter(&"element_kind", int(data.element))
		_material.set_shader_parameter(&"reveal", 0.0)
		_material.set_shader_parameter(&"dissolve", 0.0)
		_material.set_shader_parameter(&"clock", 0.0)
		_material.set_shader_parameter(&"accent_color", accent_col)
		_material.set_shader_parameter(&"core_color", core_col)
		_material.set_shader_parameter(&"ash_color", ash_col)
		_material.set_shader_parameter(&"title_rect", _compute_title_uv_rect())

	if _particles != null:
		_particles.configure(int(data.element), accent_col, core_col, ash_col, _compute_title_screen_rect())

	_root.show()
	set_process(true)
	title_started.emit(data)

	var d_start := maxf(data.start_delay, 0.0)
	var d_reveal := maxf(data.reveal_duration, 0.15)
	var d_hold := maxf(data.hold_duration, 0.15)
	var d_dissolve := maxf(data.dissolve_duration, 0.15)

	_tween = create_tween()
	if d_start > 0.0:
		_tween.tween_interval(d_start)
	_tween.tween_callback(_play_reveal_stage)
	_tween.parallel().tween_method(_set_reveal_progress, 0.0, 1.0, d_reveal).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(_band, ^"modulate:a", 1.0, d_reveal * 0.65)
	_tween.parallel().tween_property(_rule, ^"reveal", 1.0, d_reveal * 0.78).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_method(_set_zoom, 1.04, 1.012, d_reveal).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_callback(_set_hold_stage)
	_tween.tween_interval(d_hold)
	_tween.parallel().tween_method(_set_zoom, 1.012, 1.0, d_hold).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_callback(_set_dissolve_stage)
	_tween.parallel().tween_method(_set_dissolve_progress, 0.0, 1.0, d_dissolve).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_tween.parallel().tween_property(_band, ^"modulate:a", 0.0, d_dissolve * 0.85)
	_tween.parallel().tween_property(_rule, ^"reveal", 0.0, d_dissolve * 0.75)
	_tween.tween_callback(_finish)


func dismiss() -> void:
	if is_showing():
		_tween.kill()
		_tween = null
	_finish()


func preview_frozen(data: BossTitleData, reveal_val: float, dissolve_val: float) -> void:
	show_title(data)
	if is_showing():
		_tween.kill()
		_tween = null
	_set_reveal_progress(reveal_val)
	_set_dissolve_progress(dissolve_val)
	_rule.reveal = clampf(reveal_val * (1.0 - dissolve_val), 0.0, 1.0)
	_band.modulate.a = clampf(1.0 - dissolve_val * 0.8, 0.0, 1.0)
	_set_zoom(1.0)
	if dissolve_val > 0.01:
		_set_dissolve_stage()
		_stage_progress = dissolve_val
	else:
		_set_reveal_stage_only()
		_stage_progress = reveal_val


func _play_reveal_stage() -> void:
	_set_reveal_stage_only()
	if _current_data != null and _current_data.reveal_sound != null and _sound != null:
		_sound.stream = _current_data.reveal_sound
		_sound.play()


func _set_reveal_stage_only() -> void:
	_stage_mode = 1
	_stage_progress = 0.0


func _set_hold_stage() -> void:
	_stage_mode = 2
	_stage_progress = 1.0


func _set_dissolve_stage() -> void:
	_stage_mode = 3
	_stage_progress = 0.0


func _set_reveal_progress(val: float) -> void:
	_stage_progress = val
	if _material != null:
		_material.set_shader_parameter(&"reveal", val)


func _set_dissolve_progress(val: float) -> void:
	_stage_progress = val
	if _material != null:
		_material.set_shader_parameter(&"dissolve", val)


func _set_zoom(value: float) -> void:
	_zoom = value
	var screen := get_viewport().get_visible_rect().size
	var pivot := Vector2(screen.x * 0.5, screen.y * VERTICAL_ANCHOR)
	scale = Vector2.ONE * _zoom
	offset = pivot - pivot * _zoom


func _compute_title_screen_rect() -> Rect2:
	var min_size := _title.get_minimum_size()
	var full_rect := _title.get_global_rect()
	var w := maxf(min_size.x, 40.0)
	var h := maxf(full_rect.size.y, 24.0)
	var left := full_rect.position.x + (full_rect.size.x - w) * 0.5
	return Rect2(left, full_rect.position.y, w, h)


func _compute_title_uv_rect() -> Vector4:
	var vp := get_viewport().get_visible_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0:
		return Vector4(0.15, 0.70, 0.70, 0.10)
	var title_rect := _compute_title_screen_rect()
	var screen_left := (title_rect.position.x * _zoom + offset.x) / vp.x
	var screen_top := (title_rect.position.y * _zoom + offset.y) / vp.y
	return Vector4(screen_left, screen_top, (title_rect.size.x * _zoom) / vp.x, (title_rect.size.y * _zoom) / vp.y)


func _finish() -> void:
	var finished_data := _current_data
	_tween = null
	_stage_mode = 0
	_stage_progress = 0.0
	_set_zoom(1.0)
	if _particles != null:
		_particles.clear_all()
	_root.hide()
	set_process(false)
	if finished_data != null:
		_current_data = null
		title_finished.emit(finished_data)
