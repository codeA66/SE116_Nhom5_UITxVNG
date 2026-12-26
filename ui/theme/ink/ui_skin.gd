class_name UiSkin
extends Resource
## Một bộ giấy, mực và nhịp chuyển dùng chung cho các màn đã chọn skin.

## Kiểu Label cho tiêu đề và tên gọi. Phông đổi ở một chỗ: assets/ui/theme/ink/font/heading.tres
const HEADING: StringName = &"Heading"

@export_group("Bảng màu")
@export var ink: Color = Color("2a2620")
@export var paper: Color = Color("e9e0cb")
@export var night: Color = Color("1d1f22")
@export var light: Color = Color("ece6d6")
@export var muted: Color = Color("9a978e")
@export var vermilion: Color = Color("8f2a22")
@export var selected: Color = Color.WHITE
## Màu son dùng cho chữ và nét mảnh trên giấy tối (son gốc chìm vào nền)
@export var night_accent: Color = Color("d4644c")
@export_range(0.0, 1.0) var hover_opacity: float = 0.12
@export_range(0.0, 1.0) var frame_opacity: float = 0.78
@export_range(0.0, 1.0) var dim_amount: float = 0.62
@export_range(0.0, 1.0) var overlay_dim: float = 0.88

@export_group("Giấy và nét bút")
@export var base_theme: Theme
@export var sheet: Texture2D
@export var dark_sheet: Texture2D
## Tranh chìm sau chữ. Để trống thì giấy trơn
@export var landscape: Texture2D
@export_range(0.0, 1.0) var landscape_opacity: float = 0.17
@export var corner: Texture2D
@export var edge: Texture2D
@export var divider: Texture2D
@export var underline: Texture2D
@export var seal: Texture2D
@export var swipe: Texture2D
@export var hover_swipe: Texture2D
@export var lantern: Texture2D
@export_range(0, 4) var texture_padding: int = 4
@export_range(0, 48) var patch_margin: int = 8
@export_range(0, 64) var inset: int = 14
@export_range(8, 160) var corner_extent: int = 64
@export_range(1, 20) var edge_height: int = 5
@export_range(1, 5) var outline_width: int = 1
@export var seal_extent: float = 48.0
@export var seal_tilt: float = -0.12
@export var stamp_scale: float = 1.20
@export var stroke_time_ratio: float = 1.2
@export var edge_offset: float = 0.21
@export var divider_extent: Vector2 = Vector2(315, 12)
@export var title_stroke: Vector2 = Vector2(326, 24)
@export var title_tracking: int = 13
@export var logo_font_size: int = 124
@export var prompt_font_size: int = 23
@export var action_font_size: int = 33
@export var panel_font_size: int = 25
@export var option_font_size: int = 28
@export var option_size: Vector2 = Vector2(330, 54)
@export var panel_mark: Vector2 = Vector2(38, 11)
@export var panel_mark_gap: float = 6.0
@export var modal_rule_color: Color = Color("8f2a22")
@export var action_backing: Vector2 = Vector2(358, 75)
@export var swipe_offset: Vector2 = Vector2(16, 0)
@export var lantern_size: Vector2 = Vector2(38, 52)
@export var lantern_gap: float = 18.0
@export var lantern_swing: float = 0.36
@export var use_dark_modal: bool = false

@export_group("Giới hạn bố cục")
@export var swipe_min_ratio: Vector2 = Vector2(0.92, 1.1)
@export var swipe_max_ratio: Vector2 = Vector2(1.15, 1.4)
@export var lantern_min: Vector2 = Vector2(22, 28)
@export var lantern_max: Vector2 = Vector2(48, 54)
@export var option_min: Vector2 = Vector2(200, 44)
@export var option_max: Vector2 = Vector2(520, 66)
@export_range(0.0, 0.1) var inset_limit: float = 0.035
@export_range(0.0, 0.25) var corner_limit: float = 0.13

@export_group("Nhịp chuyển")
@export_range(0.01, 1.0) var swipe_time: float = 0.20
@export_range(0.01, 1.0) var leave_time: float = 0.12
@export_range(0.01, 1.0) var press_time: float = 0.10
@export_range(0.01, 1.0) var return_time: float = 0.17
@export_range(0.1, 0.8) var confirm_time: float = 0.32
@export_range(0.0, 1.0) var stagger: float = 0.026
@export var press_scale: Vector2 = Vector2(0.965, 0.91)
@export var exit_distance: float = 16.0
@export_range(0.01, 1.0) var swing_time: float = 0.42
@export_range(0.0, 1.0) var prompt_minimum: float = 0.62
@export_range(0.0, 1.0) var press_brighten: float = 0.15

var _buttons: Dictionary[bool, Theme] = {}
var _papers: Dictionary[bool, StyleBoxTexture] = {}


## Màu chữ và nét theo loại giấy
func pen_color(dark: bool) -> Color:
	return light if dark else ink


func accent_color(dark: bool) -> Color:
	return night_accent if dark else vermilion


## Phông tiêu đề cho những chỗ tự vẽ chữ (thẻ, tên vũ khí); chữ nhỏ và đoạn dài vẫn dùng phông mặc định
func heading_font() -> Font:
	return base_theme.get_font(&"font", HEADING)


## Bản sao cho trang lớn nhiều chữ: tranh thủy mặc chìm hơn để chữ rõ
func quiet(wash: float = 0.065) -> UiSkin:
	var local: UiSkin = duplicate(false) as UiSkin
	local.landscape_opacity = wash
	return local


## Bản sao cho nút sát mép hoặc sát nút khác: không vẽ hai nét cọ hai bên
func without_marks() -> UiSkin:
	var local: UiSkin = duplicate(false) as UiSkin
	local.panel_mark = Vector2.ZERO
	return local


func panel_theme(dark: bool) -> Theme:
	if _buttons.has(dark):
		return _buttons[dark]
	var pen: Color = pen_color(dark)
	var buttons: Theme = base_theme.duplicate(false) as Theme
	_buttons[dark] = buttons
	buttons.set_color(&"font_color", &"Label", pen)
	var edges: Color = Color(pen, frame_opacity)
	var outline: StyleBoxFlat = _box(Color.TRANSPARENT, edges)
	var hover: StyleBoxFlat = _box(Color(pen, hover_opacity), pen)
	var down: StyleBoxFlat = _box(vermilion, vermilion)
	var focus: StyleBoxFlat = _box(ink, pen)
	if dark:
		focus.set_border_width_all(outline_width * 2)
	buttons.set_stylebox(&"normal", &"Button", outline)
	buttons.set_stylebox(&"hover", &"Button", hover)
	buttons.set_stylebox(&"focus", &"Button", StyleBoxEmpty.new())
	buttons.set_stylebox(&"pressed", &"Button", down)
	buttons.set_stylebox(&"hover_pressed", &"Button", down)
	buttons.set_stylebox(&"disabled", &"Button", _box(Color.TRANSPARENT, muted))
	buttons.set_stylebox(&"selection", &"Button", focus)
	buttons.set_color(&"font_color", &"Button", pen)
	buttons.set_color(&"font_hover_color", &"Button", pen)
	buttons.set_color(&"font_focus_color", &"Button", paper)
	buttons.set_color(&"font_pressed_color", &"Button", selected)
	buttons.set_color(&"font_hover_pressed_color", &"Button", selected)
	buttons.set_color(&"font_disabled_color", &"Button", muted)
	buttons.set_font_size(&"font_size", &"Button", panel_font_size)
	return buttons


func paper_box(dark: bool) -> StyleBoxTexture:
	if _papers.has(dark):
		return _papers[dark]
	var box: StyleBoxTexture = StyleBoxTexture.new()
	box.texture = dark_sheet if dark else sheet
	box.region_rect = Rect2(Vector2.ZERO, box.texture.get_size()).grow(-texture_padding)
	box.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	box.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		box.set_texture_margin(side, patch_margin)
	_papers[dark] = box
	return box


func _box(fill: Color, line: Color) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = fill
	box.set_border_width_all(outline_width)
	box.border_color = line
	return box
