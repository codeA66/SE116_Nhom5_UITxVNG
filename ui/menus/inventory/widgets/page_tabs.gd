class_name PageTabs
extends HBoxContainer
## Đầu màn Tab: hàng icon các trang (PageIconBar) trên cùng, tên trang đang xem ở giữa (chữ có chân, nét hoa văn bên
## dưới), phím đổi trang hai bên (đọc từ Input Map). Tên trang trước / sau chỉ hiện khi style.show_side_page_names.
## Bấm chuột vào phím / tên hai bên hoặc vào icon cũng đổi trang.

signal previous_requested
signal next_requested
## Bấm vào icon trang thứ index
signal page_requested(index: int)

var _style: InventoryStyle
var _spark: float = 0.0

@onready var _previous: Label = $Previous/Name
@onready var _previous_key: KeyGlyph = $Previous/Key
@onready var _next: Label = $Next/Name
@onready var _next_key: KeyGlyph = $Next/Key
@onready var _title: Label = $Center/Title
@onready var _rule: OrnamentDivider = $Center/Rule
@onready var _icons: PageIconBar = $Center/PageIcons


func _ready() -> void:
	_rule.draw.connect(_draw_rule_tips)
	for side: Control in [$Previous, $Next]:
		side.mouse_filter = Control.MOUSE_FILTER_STOP
		side.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	($Previous as Control).gui_input.connect(_on_side_input.bind(false))
	($Next as Control).gui_input.connect(_on_side_input.bind(true))
	_icons.page_requested.connect(page_requested.emit)
	# Cảm ứng: đổi trang bằng chạm biểu tượng, ô phím hai bên thành thừa
	TouchControls.mode_changed.connect(_apply_touch_mode)
	_apply_touch_mode(TouchControls.is_touch_mode())


func configure(style: InventoryStyle, previous_action: StringName, next_action: StringName) -> void:
	_style = style
	_title.add_theme_font_size_override(&"font_size", style.title_font)
	_title.add_theme_color_override(&"font_color", style.ink)
	_rule.color = style.ornament
	for label: Label in [_previous, _next]:
		label.add_theme_font_size_override(&"font_size", style.tab_font)
		label.add_theme_color_override(&"font_color", style.dim)
	for key: KeyGlyph in [_previous_key, _next_key]:
		key.font_size = style.key_font
		key.text_color = style.dim
		key.border_color = Color(style.dim, 0.6)
		key.fill_color = Color(0.0, 0.0, 0.0, 0.35)
	_icons.configure(style)
	_previous.visible = style.show_side_page_names
	_next.visible = style.show_side_page_names
	_previous_key.text = key_name(previous_action)
	_next_key.text = key_name(next_action)


func _apply_touch_mode(touch: bool) -> void:
	_previous_key.visible = not touch
	_next_key.visible = not touch


## titles / icons: tên và icon các trang đang mở được (icon có thể null); index: trang đang xem
func show_pages(titles: PackedStringArray, index: int, icons: Array[Texture2D] = []) -> void:
	if icons.size() != titles.size():
		icons.resize(titles.size())
	_icons.show_pages(icons, titles, index)
	_title.text = tr(titles[index]).to_upper() if index >= 0 and index < titles.size() else ""
	var many := titles.size() > 1
	($Previous as Control).modulate.a = 1.0 if many else 0.0
	($Next as Control).modulate.a = 1.0 if many else 0.0
	if many:
		_previous.text = titles[posmod(index - 1, titles.size())]
		_next.text = titles[posmod(index + 1, titles.size())]


## Dùng chung nhịp của hai cột để không còn tween cũ khi bấm ngược chiều.
func set_motion(direction: int, progress: float, offset: float, opacity: float, reveal: float, opening: float) -> void:
	var title_in: float = smoothstep(0.24, 0.63, opening)
	_title.position.x = offset * 0.45
	_title.modulate.a = opacity * title_in
	_title.pivot_offset = _title.size * 0.5
	_title.scale = Vector2(0.90 + 0.10 * title_in, 1.0)
	_spark = smoothstep(0.30, 0.52, opening) * (1.0 - smoothstep(0.52, 0.83, opening)) * opacity
	_rule.modulate = Color.WHITE.lerp(Color(1.65, 1.54, 1.34), _spark)
	_rule.reveal = reveal * opacity
	var keys_in: float = smoothstep(0.54, 0.96, opening)
	_previous_key.modulate.a = keys_in
	_next_key.modulate.a = keys_in
	var pulse: float = smoothstep(0.0, 0.14, progress) * (1.0 - smoothstep(0.14, 0.8, progress))
	_light_key(_previous_key, pulse if direction < 0 else 0.0)
	_light_key(_next_key, pulse if direction > 0 else 0.0)
	_icons.set_motion(direction, progress, reveal)


func _draw_rule_tips() -> void:
	if _spark <= 0.0:
		return
	var center: Vector2 = _rule.size * 0.5
	var extent: float = center.x * _rule.reveal
	for i in range(2):
		var tip: Vector2 = center + Vector2.RIGHT * extent * (1.0 if i == 0 else -1.0)
		_rule.draw_circle(tip, 4.0 * _spark, Color(_style.ink, 0.16 * _spark), true, -1.0, true)
		_rule.draw_circle(tip, 1.4 * _spark, Color(_style.ink, _spark), true, -1.0, true)


func _light_key(key: KeyGlyph, pulse: float) -> void:
	key.pivot_offset = key.size * 0.5
	key.scale = Vector2.ONE * (1.0 - 0.115 * pulse)
	key.self_modulate = Color.WHITE.lerp(Color(1.68, 1.58, 1.36), pulse)


func _on_side_input(event: InputEvent, forward: bool) -> void:
	var click := event as InputEventMouseButton
	if click and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		if forward:
			next_requested.emit()
		else:
			previous_requested.emit()


## Tên phím đầu tiên gán cho action trong Input Map (không ghi cứng phím)
static func key_name(action: StringName) -> String:
	for event: InputEvent in InputMap.action_get_events(action):
		var key := event as InputEventKey
		if key:
			return OS.get_keycode_string(key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode)
	return "?"
