class_name KeybindRow
extends SettingRow
## Dòng đổi phím của một action. Enter / click: chờ phím hoặc nút chuột mới (Esc để huỷ).
## Khung Cài đặt đưa input vào capture() khi dòng đang chờ, vì phím mới có thể là bất kỳ phím nào kể cả Enter.

## Bắt đầu / thôi chờ phím mới
signal listening_changed(row: KeybindRow, listening: bool)

var action: StringName
var gamepad_mode: bool = false
var is_listening: bool = false

var _button: InkButton
var _waiting: Tween


func _init(input_action: StringName, for_gamepad: bool = false) -> void:
	action = input_action
	gamepad_mode = for_gamepad


func refresh() -> void:
	if is_listening:
		_button.text = tr("Nhấn nút mới…") if gamepad_mode else tr("Nhấn phím mới…")
		_button.add_theme_color_override(&"font_color", _style.accent)
		return
	var event: InputEvent = Settings.get_primary_gamepad_event(action) if gamepad_mode else Settings.get_primary_event(action)
	_button.text = Settings.describe_event(event) if event else "—"
	_button.add_theme_color_override(&"font_color", _style.ink)


## Phím / nút vừa bấm khi đang chờ. true = đã dùng sự kiện
func capture(event: InputEvent) -> bool:
	if not is_listening:
		return false
	if gamepad_mode:
		return _capture_gamepad(event)
	var key: InputEventKey = event as InputEventKey
	if key and key.pressed and not key.echo:
		if key.keycode == KEY_ESCAPE or key.physical_keycode == KEY_ESCAPE:
			stop_listening()
			return true
		_finish(event)
		return true
	var mouse: InputEventMouseButton = event as InputEventMouseButton
	if mouse and mouse.pressed:
		_finish(event)
		return true
	# Thả phím, di chuột...: nuốt luôn để không lọt xuống menu trong lúc chờ
	return event is InputEventKey or event is InputEventMouseButton


func _capture_gamepad(event: InputEvent) -> bool:
	var key: InputEventKey = event as InputEventKey
	if key and key.pressed and not key.echo and (key.keycode == KEY_ESCAPE or key.physical_keycode == KEY_ESCAPE):
		stop_listening()
		return true
	var btn: InputEventJoypadButton = event as InputEventJoypadButton
	if btn:
		if btn.pressed:
			if btn.button_index == JOY_BUTTON_START:
				stop_listening()
			else:
				_finish(btn)
		return true
	var motion: InputEventJoypadMotion = event as InputEventJoypadMotion
	if motion:
		if (motion.axis == JOY_AXIS_TRIGGER_LEFT or motion.axis == JOY_AXIS_TRIGGER_RIGHT) and motion.axis_value >= 0.5:
			var trigger := InputEventJoypadMotion.new()
			trigger.device = -1
			trigger.axis = motion.axis
			trigger.axis_value = 1.0
			_finish(trigger)
		return true
	return false


func stop_listening() -> void:
	if not is_listening:
		return
	_waiting.kill()
	_button.modulate.a = 1.0
	is_listening = false
	refresh()
	listening_changed.emit(self, false)


func _build_control() -> Control:
	_button = _style.make_value_button()
	_button.pressed.connect(_on_pressed)
	return _button


func _on_pressed() -> void:
	if is_listening:
		return
	is_listening = true
	_waiting = create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_waiting.tween_property(_button, ^"modulate:a", _style.wait_opacity, _style.wait_time)
	_waiting.tween_property(_button, ^"modulate:a", 1.0, _style.wait_time)
	refresh()
	listening_changed.emit(self, true)


func _finish(event: InputEvent) -> void:
	if gamepad_mode:
		Settings.rebind_gamepad(action, event)
	else:
		Settings.rebind(action, event)
	stop_listening()
	_pulse_value(_button)
	activated.emit(self)
