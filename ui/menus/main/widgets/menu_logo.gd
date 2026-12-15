class_name MenuLogo
extends Control
## Logo đổi tỷ lệ giữa màn tiêu đề và menu để nhường chỗ cho các nút.

enum Layout { TITLE, HOME, HIDDEN }

## Tâm logo theo tỉ lệ chiều cao màn
@export_range(0.0, 1.0, 0.01) var title_center_y: float = 0.4
@export_range(0.0, 1.0, 0.01) var home_center_y: float = 0.26
@export_range(0.1, 2.0, 0.01) var home_scale: float = 0.72
## Lần đầu hiện: nét kẻ mở từ giữa ra (s)
@export_range(0.0, 4.0, 0.05) var reveal_time: float = 1.2

var _tween: Tween
var _home_duration: float = 0.0

@onready var _title: Label = $Title
@onready var _divider: InkPanel = $Divider
@onready var _seal: InkPanel = $Seal


func _ready() -> void:
	var face: FontVariation = FontVariation.new()
	face.base_font = _divider.skin.base_theme.default_font
	face.spacing_glyph = _divider.skin.title_tracking
	_title.add_theme_font_override(&"font", face)
	_title.add_theme_font_size_override(&"font_size", _divider.skin.logo_font_size)
	_title.add_theme_color_override(&"font_color", _divider.skin.light)


func set_text(value: String) -> void:
	_title.text = value


func play_reveal() -> void:
	_title.modulate.a = 0.0
	_divider.reveal = 0.0
	_seal.modulate.a = 0.0
	_seal.pivot_offset = _seal.size * 0.5
	_seal.scale = Vector2.ONE * _seal.skin.stamp_scale
	var tween: Tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	tween.tween_property(_title, ^"modulate:a", 1.0, reveal_time)
	tween.parallel().tween_property(_divider, ^"reveal", 1.0, reveal_time * _divider.skin.stroke_time_ratio)
	tween.parallel().tween_property(_seal, ^"modulate:a", 1.0, _seal.skin.press_time).set_delay(reveal_time)
	tween.parallel().tween_property(_seal, ^"scale", Vector2.ONE, _seal.skin.return_time).set_delay(reveal_time)


func set_layout(layout: Layout, duration: float) -> void:
	# Lần đầu đặt logo ngay. Khi Esc trở về, đảo chiều từ đúng vị trí đang vẽ.
	if layout == Layout.HOME:
		_home_duration = duration
	elif layout == Layout.TITLE and duration <= 0.0:
		duration = _home_duration
	pivot_offset = size * 0.5
	var view_height := get_viewport_rect().size.y
	var target_y := 0.0
	var target_scale := 1.0
	var target_alpha := 1.0
	match layout:
		Layout.TITLE:
			target_y = view_height * title_center_y
		Layout.HOME:
			target_y = view_height * home_center_y
			target_scale = home_scale
		Layout.HIDDEN:
			target_y = view_height * home_center_y
			target_scale = home_scale
			target_alpha = 0.0
	var top := target_y - size.y * 0.5
	if _tween:
		_tween.kill()
	if duration <= 0.0:
		position.y = top
		scale = Vector2.ONE * target_scale
		modulate.a = target_alpha
		return
	# Thu logo trước lúc hàng hồ sơ đầu tiên đi qua vị trí tiêu đề.
	var leaving: bool = layout == Layout.HIDDEN
	var returning: bool = not leaving and modulate.a < 1.0
	var motion_time: float = duration * 0.24 if leaving else duration
	var opacity_time: float = motion_time if leaving else duration * 0.57
	_tween = create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	if layout == Layout.TITLE:
		_tween.set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(self, ^"position:y", top, motion_time)
	_tween.tween_property(self, ^"scale", Vector2.ONE * target_scale, motion_time)
	var fade: PropertyTweener = _tween.tween_property(self, ^"modulate:a", target_alpha, opacity_time)
	if returning:
		fade.set_delay(duration * 0.14)
