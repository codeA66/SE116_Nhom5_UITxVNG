class_name SettingRow
extends HBoxContainer
## Mỗi dòng tự giữ phản hồi riêng để có thể đảo chiều khi chuyển nhanh.

signal focused(row: SettingRow)
@warning_ignore("unused_signal")
signal activated(row: SettingRow)

var title: String = ""
var description: String = ""

var _label: Label
var _style: SettingsPanelStyle
var _selection: Tween
var _pulse: Tween
var _reveal: float = 0.0


func _draw() -> void:
	if _reveal <= 0.0:
		return
	var line: Texture2D = _style.skin.divider
	var width: float = _label.size.x * _reveal
	var h: float = _style.line_height
	draw_texture_rect_region(line, Rect2(0, size.y - h, width, h),
			Rect2(0, 0, line.get_width() * _reveal, line.get_height()), _style.accent)


func setup(row_title: String, row_description: String, panel_style: SettingsPanelStyle) -> void:
	title = row_title
	description = row_description
	_style = panel_style
	custom_minimum_size.y = _style.row_height
	add_theme_constant_override(&"separation", _style.field_gap)
	_label = Label.new()
	_label.text = title
	_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override(&"font_size", _style.row_font)
	_label.add_theme_color_override(&"font_color", Color.WHITE)
	_label.self_modulate = _style.dim
	add_child(_label)
	var control: Control = _build_control()
	control.custom_minimum_size.x = _control_width()
	add_child(control)
	var target: Control = get_focus_control()
	target.focus_entered.connect(_set_selected.bind(true))
	target.focus_exited.connect(_set_selected.bind(false))
	target.mouse_entered.connect(target.grab_focus)
	refresh()


func get_focus_control() -> Control:
	return get_child(1) as Control


func refresh() -> void:
	pass


func _control_width() -> float:
	return _style.control_width


func _build_control() -> Control:
	return Control.new()


func _set_selected(selected: bool) -> void:
	if _selection:
		_selection.kill()
	_selection = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var time: float = _style.skin.swipe_time if selected else _style.skin.leave_time
	_selection.tween_method(_set_reveal, _reveal, 1.0 if selected else 0.0, time)
	if selected:
		focused.emit(self)


func _set_reveal(amount: float) -> void:
	_reveal = amount
	_label.self_modulate = _style.dim.lerp(_style.accent, amount)
	queue_redraw()


func _pulse_value(control: Control) -> void:
	if _pulse:
		_pulse.kill()
	_pulse = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if control is Label:
		control.pivot_offset = control.size * 0.5
		control.self_modulate = _style.accent
		control.scale = Vector2.ONE + (Vector2.ONE - _style.skin.press_scale)
		_pulse.tween_property(control, ^"self_modulate", _style.ink, _style.skin.return_time)
		_pulse.parallel().tween_property(control, ^"scale", Vector2.ONE, _style.skin.return_time)
		return
	_pulse.tween_property(control, ^"self_modulate", Color.WHITE * (1.0 + _style.skin.press_brighten), _style.skin.press_time)
	_pulse.tween_property(control, ^"self_modulate", Color.WHITE, _style.skin.return_time)
