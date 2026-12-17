class_name PageTabs
extends HBoxContainer
## Phím điều hướng và dải trang dùng chung nhịp với hai cột nội dung.

signal previous_requested
signal next_requested
## Bấm vào icon trang thứ index
signal page_requested(index: int)


var _previous_action: StringName
var _next_action: StringName

@onready var _previous: Label = $Previous/Name
@onready var _previous_key: KeyGlyph = $Previous/Key
@onready var _next: Label = $Next/Name
@onready var _next_key: KeyGlyph = $Next/Key
@onready var _icons: PageIconBar = $Center/PageIcons


func _ready() -> void:
	for side: Control in [$Previous, $Next]:
		side.mouse_filter = Control.MOUSE_FILTER_STOP
		side.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	($Previous as Control).gui_input.connect(_on_side_input.bind(false))
	($Next as Control).gui_input.connect(_on_side_input.bind(true))
	_icons.page_requested.connect(page_requested.emit)
	# Cảm ứng: đổi trang bằng chạm biểu tượng, ô phím hai bên thành thừa
	TouchControls.mode_changed.connect(_apply_touch_mode)
	GamepadControls.mode_changed.connect(_refresh_keys.unbind(1))
	Settings.bindings_changed.connect(_refresh_keys)
	_apply_touch_mode(TouchControls.is_touch_mode())


func configure(style: InventoryStyle, previous_action: StringName, next_action: StringName) -> void:
	_previous_action = previous_action
	_next_action = next_action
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
	_refresh_keys()


func _refresh_keys() -> void:
	if not _previous_action.is_empty():
		_previous_key.text = key_name(_previous_action)
	if not _next_action.is_empty():
		_next_key.text = key_name(_next_action)


func _apply_touch_mode(touch: bool) -> void:
	_previous_key.visible = not touch
	_next_key.visible = not touch


## titles / icons: tên và icon các trang đang mở được (icon có thể null); index: trang đang xem
func show_pages(titles: PackedStringArray, index: int, icons: Array[Texture2D] = []) -> void:
	if icons.size() != titles.size():
		icons.resize(titles.size())
	_icons.show_pages(icons, titles, index)
	var many: bool = titles.size() > 1
	($Previous as Control).modulate.a = 1.0 if many else 0.0
	($Next as Control).modulate.a = 1.0 if many else 0.0
	if many:
		_previous.text = titles[posmod(index - 1, titles.size())]
		_next.text = titles[posmod(index + 1, titles.size())]


## Dùng chung nhịp của hai cột để không còn tween cũ khi bấm ngược chiều.
func set_motion(direction: int, progress: float, reveal: float, opening: float) -> void:
	var keys_in: float = smoothstep(0.54, 0.96, opening)
	_previous_key.modulate.a = keys_in
	_next_key.modulate.a = keys_in
	var pulse: float = smoothstep(0.0, 0.14, progress) * (1.0 - smoothstep(0.14, 0.8, progress))
	_light_key(_previous_key, pulse if direction < 0 else 0.0)
	_light_key(_next_key, pulse if direction > 0 else 0.0)
	_icons.set_motion(direction, progress, reveal)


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


## Tên phím / nút ưu tiên theo thiết bị đang dùng (không ghi cứng phím)
static func key_name(action: StringName) -> String:
	var display: InputEvent = Settings.get_display_event(action)
	if display != null:
		return Settings.describe_event(display)
	for event: InputEvent in InputMap.action_get_events(action):
		var key := event as InputEventKey
		if key:
			return OS.get_keycode_string(key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode)
	return "?"
