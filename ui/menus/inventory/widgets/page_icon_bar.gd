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
var _round_tabs: bool = false
var _arrival: float = 0.0
var _reveal: float = 1.0
var _direction: int = 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	gui_input.connect(_on_gui_input)
	mouse_exited.connect(_clear_pointer)


func configure(style: InventoryStyle) -> void:
	_style = style
	_update_size()


## icons[i] có thể null (trang chưa có icon). titles dùng để vẽ chữ thay thế và cho tooltip
func show_pages(icons: Array[Texture2D], titles: PackedStringArray, selected: int) -> void:
	_icons = icons
	_titles = titles
	_selected = selected
	tooltip_text = tr(titles[selected]) if selected >= 0 and selected < titles.size() else ""
	_update_size()
	queue_redraw()


func get_icon_count() -> int:
	return _icons.size()


func get_selected() -> int:
	return _selected


func set_round_tabs(round_tabs: bool) -> void:
	_round_tabs = round_tabs
	queue_redraw()


func set_motion(direction: int, progress: float, reveal: float) -> void:
	_direction = direction
	_reveal = reveal
	_arrival = smoothstep(0.26, 0.43, progress) * (1.0 - smoothstep(0.43, 1.0, progress))
	queue_redraw()


func _update_size() -> void:
	if _style == null:
		return
	var count := maxi(_icons.size(), 1)
	custom_minimum_size = Vector2(count * _style.page_icon_size + (count - 1) * _style.page_icon_gap, _style.page_icon_size)


func _icon_rect(index: int) -> Rect2:
	var total := _icons.size() * _style.page_icon_size + maxi(_icons.size() - 1, 0) * _style.page_icon_gap
	var start_x := (size.x - total) * 0.5
	return Rect2(Vector2(start_x + index * (_style.page_icon_size + _style.page_icon_gap), (size.y - _style.page_icon_size) * 0.5),
		Vector2.ONE * _style.page_icon_size)


func _draw() -> void:
	if _style == null:
		return
	var font := get_theme_default_font()
	for i in _icons.size():
		var rect := _icon_rect(i)
		var active := i == _selected
		var center: Vector2 = rect.get_center()
		var depth: Vector2 = Vector2.DOWN * 1.5 if _pressed == i else Vector2.ZERO
		# Mở từ trang đang xem, kể cả khi Tab quay lại trang cuối.
		var delay: float = 0.38 * float(absi(i - _selected)) / maxi(1, _icons.size() - 1)
		var appear: float = smoothstep(delay, delay + (0.36 if active else 0.62), _reveal)
		if appear <= 0.0:
			continue
		depth.x += (1.0 - appear) * (0.5 * size.x - center.x) * 0.22
		center += depth
		rect.position += depth
		var tint: Color = _style.ink if active or _hovered == i else Color(_style.ink, 0.54)
		if active and _arrival > 0.0:
			var light: Color = _style.accent.lerp(Color.WHITE, 0.5)
			var start: float = PI if _direction > 0 else 0.0
			var radius: float = rect.size.x * (0.63 - 0.15 * _arrival)
			draw_circle(center, radius, Color(light, 0.14 * _arrival), true, -1.0, true)
			draw_arc(center, radius, start - _arrival * PI, start + _arrival * PI, 32,
				Color(light, 0.84 * _arrival), 1.45, true)
		if _round_tabs:
			var radius: float = rect.size.x * 0.5
			if active or _hovered == i:
				draw_circle(center, radius, Color(0.0, 0.0, 0.0, 0.45 * appear))
			var outline: Color = _style.accent if active else _style.faint
			outline.a *= appear
			draw_arc(center, radius - 1.0, PI * 0.5 - PI * appear, PI * 0.5 + PI * appear, 40, outline, 2.0 if active else 1.0, true)
			tint = Color(Color.WHITE, 1.0 if active or _hovered == i else 0.45)
		else:
			if _hovered == i:
				draw_rect(rect.grow(-3.0), Color(_style.accent, 0.07 if _pressed != i else 0.14))
			if active:
				var half_length: float = rect.size.x * 0.23 * appear
				draw_line(Vector2(center.x - half_length, rect.end.y - 2.0),
					Vector2(center.x + half_length, rect.end.y - 2.0), _style.accent, 2.0, true)
		var icon := _icons[i]
		var inner := rect.grow(-rect.size.x * _style.page_icon_padding)
		if active:
			inner = inner.grow(inner.size.x * 0.085 * _arrival)
			tint = tint.lerp(Color.WHITE, _arrival)
		tint.a *= appear
		if icon:
			draw_texture_rect(icon, inner, false, tint)
		elif font and i < _titles.size():
			var letter := tr(_titles[i]).substr(0, 1).to_upper()
			var font_size := int(rect.size.y * 0.45)
			var text_size := font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
			draw_string(font, center + Vector2(-text_size.x * 0.5, text_size.y * 0.32), letter,
				HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, tint)


func _on_gui_input(event: InputEvent) -> void:
	if _style == null:
		return
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion:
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
