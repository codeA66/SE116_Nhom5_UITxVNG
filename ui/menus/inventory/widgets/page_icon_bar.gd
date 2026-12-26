class_name PageIconBar
extends Control
## Hàng icon đầu màn Tab dùng một nét màu nhấn để đánh dấu trang đang xem.

## Bấm vào icon thứ index
signal page_requested(index: int)

var _style: InventoryStyle
var _icons: Array[Texture2D] = []
var _titles: PackedStringArray = PackedStringArray()
var _selected: int = -1
var _hovered: int = -1
var _pressed: int = -1
var _width: float = 0.0
var _labels: PackedStringArray = PackedStringArray()
var _lengths: PackedFloat32Array = PackedFloat32Array()
var _arrival: float = 1.0
var _reveal: float = 1.0
var _direction: int = 0
var _touch: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	gui_input.connect(_on_gui_input)
	mouse_exited.connect(_clear_pointer)
	TouchControls.mode_changed.connect(_set_touch_mode)
	_set_touch_mode(TouchControls.is_touch_mode())


func _set_touch_mode(touch: bool) -> void:
	_touch = touch
	_clear_pointer()
	_update_size()


func configure(style: InventoryStyle) -> void:
	_style = style
	_update_size()


## icons[i] có thể null (trang chưa có icon). titles dùng để vẽ chữ thay thế và cho tooltip
func show_pages(icons: Array[Texture2D], titles: PackedStringArray, selected: int) -> void:
	_icons = icons
	_titles = titles
	_selected = selected
	_update_size()
	queue_redraw()


func get_icon_count() -> int:
	return _icons.size()


func get_selected() -> int:
	return _selected


func set_motion(direction: int, progress: float, reveal: float) -> void:
	_direction = direction
	_reveal = reveal
	_arrival = smoothstep(_style.turn_out, 1.0, progress) if direction != 0 and progress >= _style.turn_out else 1.0
	queue_redraw()


func _update_size() -> void:
	if _style == null:
		return
	var font: Font = _style.skin.heading_font()
	_width = _style.tab_size.x
	if _touch:
		_width = maxf(_width, _style.action_size.x - _style.page_icon_gap * 2.0)
	_labels.resize(_titles.size())
	_lengths.resize(_titles.size())
	for i: int in _titles.size():
		_labels[i] = tr(_titles[i])
		_lengths[i] = font.get_string_size(_labels[i], HORIZONTAL_ALIGNMENT_LEFT, -1, _style.tab_font).x
		_width = maxf(_width, _lengths[i] + _style.page_icon_size + _style.tab_label_gap * 3.0)
	custom_minimum_size = Vector2(_icons.size() * _width, _style.tab_size.y + (_style.tab_label_gap if _touch else 0.0))


func _icon_rect(index: int) -> Rect2:
	var start: float = (size.x - _icons.size() * _width) * 0.5
	return Rect2(start + index * _width, 0.0, _width, size.y)


func _draw() -> void:
	if not _style:
		return
	var font: Font = _style.skin.heading_font()
	var baseline: float = font.get_ascent(_style.tab_font) - font.get_height(_style.tab_font) * 0.5
	var skin: UiSkin = _style.skin
	var side: float = _style.page_icon_size * (1.0 - _style.page_icon_padding)
	for i: int in _icons.size():
		var active: bool = i == _selected
		var delay: float = 0.38 * float(absi(i - _selected)) / maxi(1, _icons.size() - 1)
		var appear: float = smoothstep(delay, delay + (0.36 if active else 0.62), _reveal)
		if appear <= 0.0:
			continue
		var rect: Rect2 = _icon_rect(i)
		var center: Vector2 = rect.get_center()
		center.x += (1.0 - appear) * (size.x * 0.5 - center.x) * 0.14
		var scale_factor: Vector2 = skin.press_scale if _pressed == i else Vector2.ONE
		draw_set_transform(center, 0.0, scale_factor)
		var stroke: Vector2 = rect.size - Vector2(_style.page_icon_gap, 0.0)
		if active or _pressed == i:
			# Trải nét son từ đầu bút theo hướng lật, chữ không co theo chiều dài nét.
			var t: float = minf(appear, _arrival) if active else appear
			var width: float = stroke.x * lerpf(0.48, 1.0, t)
			var x: float = -width * 0.5 - _direction * (stroke.x - width) * 0.5
			draw_texture_rect(skin.swipe, Rect2(x, -stroke.y * 0.5, width, stroke.y), false, Color(Color.WHITE, appear))
		elif i == _hovered or _touch:
			draw_texture_rect(skin.hover_swipe, Rect2(-stroke * 0.5, stroke), false, Color(Color.WHITE, appear))
		var tint: Color = skin.selected if active or i == _hovered or i == _pressed else (skin.light if _touch else _style.dim)
		tint.a *= appear
		var x_text: float = -_lengths[i] * 0.5
		if _icons[i]:
			var span: float = side + _style.tab_label_gap
			x_text += span * 0.5
			draw_texture_rect(_icons[i], Rect2(x_text - span, -side * 0.5, side, side), false, tint)
		draw_string(font, Vector2(x_text, baseline).round(), _labels[i], HORIZONTAL_ALIGNMENT_LEFT, -1, _style.tab_font, tint)
	draw_set_transform(Vector2.ZERO)


func _on_gui_input(event: InputEvent) -> void:
	if _style == null:
		return
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion and not _touch:
		var hovered: int = _page_at(motion.position)
		if hovered != _hovered:
			_hovered = hovered
			queue_redraw()
		return
	var click := event as InputEventMouseButton
	if click == null or click.button_index != MOUSE_BUTTON_LEFT:
		return
	_pressed = _page_at(click.position) if click.pressed else -1
	queue_redraw()
	if _pressed >= 0:
		accept_event()
		if _pressed != _selected:
			page_requested.emit(_pressed)


func _page_at(point: Vector2) -> int:
	for i in _icons.size():
		if _icon_rect(i).has_point(point):
			return i
	return -1


func _clear_pointer() -> void:
	_hovered = -1
	_pressed = -1
	queue_redraw()
