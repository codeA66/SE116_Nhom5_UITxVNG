class_name MenuScreen
extends Control
## Một nhịp chung cho nền, tiêu đề, nét trang trí và nội dung.
## Đảo chiều ngay tại khung đang vẽ nếu người chơi quay lại sớm.

## Nút được chọn sẵn khi màn hiện
@export var default_focus: Control

var _tween: Tween
var _progress: float = 0.0
var _slide: float = 0.0
var _header_top: float

@onready var _dim: ColorRect = get_node_or_null("Dim") as ColorRect
@onready var _header: Label = get_node_or_null("Header") as Label
@onready var _box: Control = get_node_or_null("Box") as Control
@onready var _divider: OrnamentDivider = get_node_or_null("Box/Divider" if _box else "Divider") as OrnamentDivider
@onready var _back_button: Control = get_node_or_null("Back") as Control


func _ready() -> void:
	visible = false
	modulate.a = 0.0
	if _header:
		_header_top = _header.offset_top
		if _dim:
			# Giảm ánh đèn sau chữ và thanh trượt, giữ được cảnh bến gió.
			_dim.color.a = maxf(_dim.color.a, 0.62)


func show_screen(data: MainMenuData, focus: Control = null) -> void:
	_slide = data.screen_slide
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
	visible = true
	_transition(1.0, data.screen_fade_time if _box else data.page_reveal_time)
	var target: Control = focus if focus else default_focus
	if target:
		target.grab_focus.call_deferred()


func hide_screen(data: MainMenuData) -> void:
	# Màn đang tan còn nhìn thấy nhưng không được giành lại focus từ màn mới.
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	_transition(0.0, data.screen_fade_time * 0.6)
	_tween.tween_callback(hide)


func _transition(target: float, duration: float) -> void:
	if _tween:
		_tween.kill()
	_present(_progress)
	_tween = create_tween()
	_tween.tween_method(_present, _progress, target, duration * absf(target - _progress))


func _present(progress: float) -> void:
	_progress = progress
	# Chỉ nội dung chuyển động, lớp tối luôn phủ kín bốn cạnh.
	modulate.a = 1.0 if _dim else smoothstep(0.0, 0.65, progress)
	if _dim:
		_dim.modulate.a = smoothstep(0.0, 0.72, progress)
	if _header:
		var title: float = smoothstep(0.04, 0.58, progress)
		_header.modulate.a = title
		_header.position.y = _header_top + _slide * 0.5 * (1.0 - title)
	if _divider:
		_divider.reveal = smoothstep(0.12, 0.81, progress)
	if _back_button:
		_back_button.modulate.a = smoothstep(0.46, 1.0, progress)
	if _box:
		var amount: float = smoothstep(0.03, 0.91, progress)
		_box.pivot_offset = _box.size * 0.5
		_box.scale = Vector2.ONE * lerpf(0.956, 1.0, amount)
		_box.modulate.a = amount
	_present_content(progress, _slide)


func _present_content(_amount: float, _travel: float) -> void:
	pass
