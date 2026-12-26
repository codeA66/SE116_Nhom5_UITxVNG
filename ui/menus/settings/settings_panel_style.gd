class_name SettingsPanelStyle
extends Resource
## Cả hai cửa vào dùng chung giấy, mực và thời gian phản hồi.

@export_group("Giấy và màu chữ")
@export var skin: UiSkin = preload("res://resources/ui/skins/ink.tres")
@export var dim: Color = Color("534a40")
@export var track: Color = Color("2a262099")

@export_group("Bố cục")
@export var tab_font: int = 26
@export var row_font: int = 22
@export var description_font: int = 19
@export var row_height: float = 54.0
@export var control_width: float = 258.0
@export var slider_width: float = 374.0
@export var percent_width: float = 76.0
@export var tab_gap: int = 10
@export var row_gap: int = 10
@export var row_padding: int = 30
@export var field_gap: int = 16
@export var marker_size: Vector2 = Vector2(138, 12)
@export var line_height: float = 7.0
@export var handle_size: int = 18
@export_range(5.0, 16.0) var scrollbar_width: float = 8.0
@export_range(1.0, 25.0, 1.0) var slider_step: float = 5.0

@export_group("Chuyển động")
@export_range(0.0, 0.6, 0.01) var tab_time: float = 0.26
@export_range(0.0, 80.0, 1.0) var tab_travel: float = 32.0
@export_range(0.1, 0.6) var exit_fraction: float = 0.36
@export_range(0.5, 1.0) var overlap_start: float = 0.78
@export_range(0.2, 1.0) var wait_time: float = 0.62
@export_range(0.0, 1.0) var wait_opacity: float = 0.65

var ink: Color:
	get:
		return skin.pen_color(skin.use_dark_modal)
var accent: Color:
	get:
		return skin.accent_color(skin.use_dark_modal)

var _tab_theme: Theme
var _row_skin: UiSkin
var _handle: ImageTexture
var _rail: StyleBoxTexture
var _filled: StyleBoxTexture
var _scroll_track: StyleBoxFlat
var _thumb: StyleBoxFlat
var _thumb_hot: StyleBoxFlat


func tab_theme() -> Theme:
	if _tab_theme:
		return _tab_theme
	_tab_theme = skin.panel_theme(skin.use_dark_modal).duplicate(false) as Theme
	var empty: StyleBoxEmpty = StyleBoxEmpty.new()
	var swipe: StyleBoxTexture = _stroke(skin.swipe, Color.WHITE * (1.0 + skin.press_brighten))
	_tab_theme.set_stylebox(&"normal", &"Button", empty)
	_tab_theme.set_stylebox(&"hover", &"Button", _stroke(skin.hover_swipe, Color(Color.WHITE, skin.hover_opacity)))
	_tab_theme.set_stylebox(&"selection", &"Button", _stroke(skin.swipe, Color.WHITE))
	_tab_theme.set_stylebox(&"pressed", &"Button", swipe)
	_tab_theme.set_stylebox(&"hover_pressed", &"Button", swipe)
	_tab_theme.set_font_size(&"font_size", &"Button", tab_font)
	return _tab_theme


func apply_slider(slider: HSlider) -> void:
	if not _handle:
		_rail = _stroke(skin.divider, track)
		_filled = _stroke(skin.underline, accent)
		_rail.content_margin_top = line_height
		_filled.content_margin_top = line_height
		_handle = _make_handle()
	slider.add_theme_stylebox_override(&"slider", _rail)
	slider.add_theme_stylebox_override(&"grabber_area", _filled)
	slider.add_theme_stylebox_override(&"grabber_area_highlight", _filled)
	slider.add_theme_stylebox_override(&"focus", StyleBoxEmpty.new())
	slider.add_theme_icon_override(&"grabber", _handle)
	slider.add_theme_icon_override(&"grabber_highlight", _handle)


func apply_scrollbar(bar: VScrollBar) -> void:
	if not _scroll_track:
		_scroll_track = StyleBoxFlat.new()
		_scroll_track.bg_color = Color(ink, skin.hover_opacity)
		_scroll_track.content_margin_left = scrollbar_width * 0.5
		_scroll_track.content_margin_right = scrollbar_width * 0.5
		_thumb = StyleBoxFlat.new()
		_thumb.bg_color = dim
		_thumb_hot = StyleBoxFlat.new()
		_thumb_hot.bg_color = accent
	bar.add_theme_stylebox_override(&"scroll", _scroll_track)
	bar.add_theme_stylebox_override(&"scroll_focus", _scroll_track)
	bar.add_theme_stylebox_override(&"grabber", _thumb)
	bar.add_theme_stylebox_override(&"grabber_highlight", _thumb_hot)
	bar.add_theme_stylebox_override(&"grabber_pressed", _thumb_hot)


func make_value_button() -> InkButton:
	var button: InkButton = InkButton.new()
	if not _row_skin:
		# Nút trong hàng nằm sát mép bảng, không đủ chỗ cho hai nét cọ hai bên
		_row_skin = skin.without_marks()
	button.skin = _row_skin
	button.modal = true
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.custom_minimum_size.y = skin.option_min.y
	# Giá trị trong hàng là chữ nhỏ, đọc cùng nhãn bên trái nên giữ phông thân bài
	button.add_theme_font_override(&"font", skin.base_theme.default_font)
	button.add_theme_font_size_override(&"font_size", row_font)
	return button


func _stroke(texture: Texture2D, tint: Color) -> StyleBoxTexture:
	var stroke: StyleBoxTexture = StyleBoxTexture.new()
	stroke.texture = texture
	stroke.modulate_color = tint
	return stroke


func _make_handle() -> ImageTexture:
	# Tạo một chấm son dùng chung, không thêm ảnh vào gói Web.
	var side: int = clampi(handle_size, 8, 40)
	var image: Image = Image.create_empty(side, side, false, Image.FORMAT_RGBA8)
	var radius: float = side * 0.5
	for y: int in side:
		for x: int in side:
			var distance: float = (Vector2(x, y) + Vector2.ONE * 0.5).distance_to(Vector2.ONE * radius)
			var tint: Color = skin.paper if distance < radius * 0.34 else accent
			image.set_pixel(x, y, Color(tint, clampf(radius - distance, 0.0, 1.0)))
	return ImageTexture.create_from_image(image)
