extends Node
## Autoload "Settings": đọc / áp dụng / ghi cài đặt người chơi (âm lượng, hiển thị, phím, ngôn ngữ) ở user://settings.cfg.
## Menu chính, menu tạm dừng và trang Cài đặt trong Tab cùng đọc ghi qua đây, nên ba nơi luôn khớp nhau.
## File hỏng / thiếu / sai kiểu thì dùng giá trị mặc định (SettingsData), không bao giờ làm game dừng.
## Phải đứng sau ScreenShake trong danh sách autoload (áp dụng độ rung lúc khởi động).

## Một giá trị đổi (tên thuộc tính của SettingsData)
signal changed(key: StringName)
## Phím của một hoặc nhiều action đổi: chữ gợi ý phím (HUD, popup hướng dẫn...) nên đọc lại
signal bindings_changed

const DEFAULTS: SettingsData = preload("res://resources/settings/default_settings.tres")
const DEFAULT_PATH := "user://settings.cfg"
const AUDIO_BUSES: Dictionary[StringName, StringName] = {
	&"master_volume": &"Master",
	&"music_volume": &"Music",
	&"sfx_volume": &"SFX",
}
## Thuộc tính lưu ở mục nào của file
const SECTIONS: Dictionary[StringName, String] = {
	&"master_volume": "audio", &"music_volume": "audio", &"sfx_volume": "audio",
	&"fullscreen": "display", &"vsync": "display", &"screen_shake": "display",
	&"gamepad_aim_mode": "gamepad", &"gamepad_dpad_move": "gamepad", &"gamepad_rumble": "gamepad",
	&"locale": "language",
}
const CONTROLS_SECTION := "controls"

## Giá trị đang dùng (bản sao của DEFAULTS, ghi đè bằng file)
var current: SettingsData

var _path: String = DEFAULT_PATH
## Phím gốc của mỗi action đổi được, chụp từ Input Map lúc khởi động (cho "Khôi phục mặc định")
var _default_events: Dictionary[StringName, Array] = {}
## Phím chuột tạm gỡ khỏi Input Map lúc chơi cảm ứng (action -> các event đã gỡ). Vẫn ghi vào file cài đặt
var _suspended_mouse: Dictionary[StringName, Array] = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var tracked_actions: Dictionary[StringName, bool] = {}
	for action: StringName in DEFAULTS.rebindable_actions:
		tracked_actions[action] = true
	for action: StringName in DEFAULTS.gamepad_rebindable_actions:
		tracked_actions[action] = true
	for action: StringName in tracked_actions:
		if InputMap.has_action(action):
			_default_events[action] = InputMap.action_get_events(action).duplicate()
	load_settings()


func _exit_tree() -> void:
	# Nhả texture con trỏ trước khi RenderingServer đóng để tránh giữ RID tới lúc thoát.
	DisplayServer.cursor_set_custom_image(null)


## Test đổi sang file riêng để không đụng cài đặt thật của người chơi
func use_config_path(path: String) -> void:
	_path = path
	load_settings()


func get_value(key: StringName) -> Variant:
	return current.get(key)


## Đổi một giá trị: áp dụng ngay, ghi file, báo cho giao diện
func set_value(key: StringName, value: Variant) -> void:
	if not SECTIONS.has(key):
		push_error("Settings: không có mục '%s'" % key)
		return
	current.set(key, _sanitize(key, value))
	_apply(key)
	save_settings()
	changed.emit(key)


func load_settings() -> void:
	current = DEFAULTS.duplicate() as SettingsData
	_restore_default_bindings()
	var config := ConfigFile.new()
	if config.load(_path) == OK:
		for key: StringName in SECTIONS:
			if config.has_section_key(SECTIONS[key], key):
				current.set(key, _sanitize(key, config.get_value(SECTIONS[key], key)))
		for action: StringName in _default_events:
			if config.has_section_key(CONTROLS_SECTION, action):
				_apply_saved_events(action, config.get_value(CONTROLS_SECTION, action))
	for key: StringName in SECTIONS:
		_apply(key)
	# Đọc lại file thì phím chuột quay về Input Map: đang chơi cảm ứng thì gỡ lại
	if not _suspended_mouse.is_empty():
		var actions: Array[StringName] = []
		actions.assign(_suspended_mouse.keys())
		_suspended_mouse.clear()
		suspend_mouse_buttons(actions)
	bindings_changed.emit()


func save_settings() -> void:
	var config := ConfigFile.new()
	for key: StringName in SECTIONS:
		config.set_value(SECTIONS[key], key, current.get(key))
	for action: StringName in _default_events:
		var saved: Array = []
		for event: InputEvent in InputMap.action_get_events(action) + _suspended_mouse.get(action, []):
			# Nút D-Pad động thuộc setting gamepad_dpad_move, không ghi chung vào controls
			if GamepadControls.is_dpad_move_event(action, event):
				continue
			var data := _event_to_dict(event)
			if not data.is_empty():
				saved.append(data)
		config.set_value(CONTROLS_SECTION, action, saved)
	var error := config.save(_path)
	if error != OK:
		push_error("Settings: không ghi được %s (lỗi %d)" % [_path, error])


## Chơi cảm ứng: Godot đổi mỗi lần chạm thành chuột trái giả (để menu bấm được), nên action gắn chuột trái sẽ tự bấm
## theo mọi cú chạm. Gỡ tạm phím chuột của các action này; file cài đặt vẫn giữ nguyên
func suspend_mouse_buttons(actions: Array[StringName]) -> void:
	for action in actions:
		if _suspended_mouse.has(action) or not InputMap.has_action(action):
			continue
		var removed: Array = []
		for event: InputEvent in InputMap.action_get_events(action):
			if event is InputEventMouseButton:
				removed.append(event)
				InputMap.action_erase_event(action, event)
		_suspended_mouse[action] = removed


## Trở lại chuột thật: trả phím chuột đã gỡ
func resume_mouse_buttons() -> void:
	for action: StringName in _suspended_mouse:
		if not InputMap.has_action(action):
			continue
		for event: InputEvent in _suspended_mouse[action]:
			if not InputMap.action_has_event(action, event):
				InputMap.action_add_event(action, event)
	_suspended_mouse.clear()


## Phím chính của action (phím hiện trên màn Cài đặt); null nếu action không có phím
func get_primary_event(action: StringName) -> InputEvent:
	if not InputMap.has_action(action):
		return null
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey or event is InputEventMouseButton:
			return event
	return null


## Nút tay cầm chính của action; null nếu không có binding tay cầm
func get_primary_gamepad_event(action: StringName) -> InputEvent:
	if not InputMap.has_action(action):
		return null
	for event: InputEvent in InputMap.action_get_events(action):
		if _is_joypad_event(event):
			return event
	return null


## Event ưu tiên hiển thị theo thiết bị người chơi đang cầm
func get_display_event(action: StringName) -> InputEvent:
	if GamepadControls.is_gamepad_mode():
		var joy := get_primary_gamepad_event(action)
		if joy != null:
			return joy
	return get_primary_event(action)


## Đặt phím chính mới cho action. Phím đã thuộc action khác thì hai action đổi phím cho nhau.
## Trả về action bị đổi theo (để giao diện báo), &"" nếu không trùng
func rebind(action: StringName, event: InputEvent) -> StringName:
	var clean := _clean_event(event)
	if clean == null or not DEFAULTS.rebindable_actions.has(action):
		return &""
	var old_primary := get_primary_event(action)
	var swapped := &""
	for other: StringName in DEFAULTS.rebindable_actions:
		if other == action:
			continue
		for existing: InputEvent in InputMap.action_get_events(other):
			if _same_input(existing, clean):
				InputMap.action_erase_event(other, existing)
				if old_primary:
					InputMap.action_add_event(other, old_primary.duplicate())
				swapped = other
	_replace_primary(action, clean)
	save_settings()
	bindings_changed.emit()
	return swapped


## Đặt nút tay cầm mới cho action (chỉ swap trong nhóm nút tay cầm, không đụng phím bàn phím/chuột)
func rebind_gamepad(action: StringName, event: InputEvent) -> StringName:
	var clean := _clean_gamepad_event(event)
	if clean == null or not DEFAULTS.gamepad_rebindable_actions.has(action):
		return &""
	var old_primary := get_primary_gamepad_event(action)
	var swapped := &""
	for other: StringName in DEFAULTS.gamepad_rebindable_actions:
		if other == action:
			continue
		for existing: InputEvent in InputMap.action_get_events(other):
			if _same_gamepad_input(existing, clean):
				InputMap.action_erase_event(other, existing)
				if old_primary:
					InputMap.action_add_event(other, old_primary.duplicate())
				swapped = other
	_replace_primary_gamepad(action, clean)
	save_settings()
	bindings_changed.emit()
	return swapped


## Khôi phục phím bàn phím/chuột mặc định (giữ nguyên nút tay cầm người chơi đã đổi)
func reset_bindings() -> void:
	for action: StringName in DEFAULTS.rebindable_actions:
		if not _default_events.has(action):
			continue
		var kept_joy: Array[InputEvent] = []
		for event: InputEvent in InputMap.action_get_events(action):
			if _is_joypad_event(event):
				kept_joy.append(event)
		InputMap.action_erase_events(action)
		for event: InputEvent in _default_events[action]:
			if not _is_joypad_event(event):
				InputMap.action_add_event(action, event.duplicate())
		for joy: InputEvent in kept_joy:
			InputMap.action_add_event(action, joy)
	if not _suspended_mouse.is_empty():
		var actions: Array[StringName] = []
		actions.assign(_suspended_mouse.keys())
		_suspended_mouse.clear()
		suspend_mouse_buttons(actions)
	if current.gamepad_dpad_move:
		GamepadControls.set_dpad_movement(true)
	save_settings()
	bindings_changed.emit()


## Khôi phục nút tay cầm mặc định (giữ nguyên phím bàn phím/chuột)
func reset_gamepad_bindings() -> void:
	for action: StringName in DEFAULTS.gamepad_rebindable_actions:
		if not _default_events.has(action):
			continue
		var kept_desktop: Array[InputEvent] = []
		for event: InputEvent in InputMap.action_get_events(action):
			if not _is_joypad_event(event):
				kept_desktop.append(event)
		InputMap.action_erase_events(action)
		for desktop: InputEvent in kept_desktop:
			InputMap.action_add_event(action, desktop)
		for event: InputEvent in _default_events[action]:
			if _is_joypad_event(event):
				InputMap.action_add_event(action, event.duplicate())
	save_settings()
	bindings_changed.emit()


## Tên phím / nút ngắn gọn để hiện (W, Space, Chuột trái, A, LB...)
func describe_event(event: InputEvent) -> String:
	if event == null:
		return "?"
	var key := event as InputEventKey
	if key:
		var code := key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
		return OS.get_keycode_string(code)
	var mouse := event as InputEventMouseButton
	if mouse:
		match mouse.button_index:
			MOUSE_BUTTON_LEFT:
				return tr("Chuột trái")
			MOUSE_BUTTON_RIGHT:
				return tr("Chuột phải")
			MOUSE_BUTTON_MIDDLE:
				return tr("Chuột giữa")
		return tr("Chuột %d") % mouse.button_index
	if _is_joypad_event(event):
		return GamepadGlyphs.describe(event, GamepadControls.get_controller_family())
	return "?"


func _apply(key: StringName) -> void:
	if AUDIO_BUSES.has(key):
		_apply_volume(AUDIO_BUSES[key], float(current.get(key)))
	elif key == &"fullscreen":
		# Chỉ đổi khi thật sự khác: cửa sổ phóng to / game chạy nhúng trong editor không bị ép về Windowed (editor báo lỗi)
		var mode := DisplayServer.window_get_mode()
		var is_full := mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
		if is_full != current.fullscreen:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if current.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	elif key == &"vsync":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if current.vsync else DisplayServer.VSYNC_DISABLED)
	elif key == &"screen_shake":
		ScreenShake.strength = current.screen_shake
	elif key == &"gamepad_aim_mode":
		GamepadControls.set_aim_mode(current.gamepad_aim_mode)
	elif key == &"gamepad_dpad_move":
		GamepadControls.set_dpad_movement(current.gamepad_dpad_move)
	elif key == &"gamepad_rumble":
		GamepadControls.set_rumble_strength(current.gamepad_rumble)
	elif key == &"locale":
		TranslationServer.set_locale(current.locale)
		if OS.has_feature("web"):
			var shell := JavaScriptBridge.get_interface("foxyPacks")
			if shell != null and shell.get(&"setLocale") != null:
				shell.setLocale(current.locale)


func _apply_volume(bus_name: StringName, linear: float) -> void:
	var bus := AudioServer.get_bus_index(bus_name)
	if bus < 0:
		return
	# 0 thì tắt hẳn bus: linear_to_db(0) = -inf
	AudioServer.set_bus_mute(bus, linear <= 0.0)
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(linear, 0.0001)))


## Giá trị đọc từ file / giao diện về đúng kiểu và khoảng, sai thì giữ mặc định
func _sanitize(key: StringName, value: Variant) -> Variant:
	var fallback: Variant = DEFAULTS.get(key)
	match typeof(fallback):
		TYPE_FLOAT:
			if typeof(value) != TYPE_FLOAT and typeof(value) != TYPE_INT:
				return fallback
			return clampf(float(value), 0.0, 1.0)
		TYPE_BOOL:
			return value if typeof(value) == TYPE_BOOL else fallback
		TYPE_STRING:
			if key == &"locale" and not DEFAULTS.languages.has(str(value)):
				return fallback
			if key == &"gamepad_aim_mode" and not DEFAULTS.gamepad_aim_modes.has(str(value)):
				return fallback
			return str(value) if typeof(value) == TYPE_STRING else fallback
	return fallback


func _restore_default_bindings() -> void:
	for action: StringName in _default_events:
		InputMap.action_erase_events(action)
		for event: InputEvent in _default_events[action]:
			InputMap.action_add_event(action, event.duplicate())


func _apply_saved_events(action: StringName, saved: Variant) -> void:
	if typeof(saved) != TYPE_ARRAY:
		return
	var events: Array[InputEvent] = []
	var has_joypad := false
	for item: Variant in saved:
		var event := _dict_to_event(item)
		if event:
			events.append(event)
			if _is_joypad_event(event):
				has_joypad = true
	# Danh sách rỗng / hỏng: giữ phím mặc định để người chơi không mất điều khiển
	if events.is_empty():
		return
	# File cài đặt cũ chưa lưu nút tay cầm: giữ lại nút tay cầm mặc định của action
	if not has_joypad and _default_events.has(action):
		for def_event: InputEvent in _default_events[action]:
			if _is_joypad_event(def_event):
				events.append(def_event.duplicate())
	InputMap.action_erase_events(action)
	for event in events:
		InputMap.action_add_event(action, event)


func _replace_primary(action: StringName, event: InputEvent) -> void:
	var events := InputMap.action_get_events(action)
	InputMap.action_erase_events(action)
	InputMap.action_add_event(action, event)
	var replaced := false
	for existing: InputEvent in events:
		var is_primary := not replaced and (existing is InputEventKey or existing is InputEventMouseButton)
		if is_primary:
			replaced = true
			continue
		if not _same_input(existing, event):
			InputMap.action_add_event(action, existing)


## Chỉ giữ phần cần so sánh / lưu: phím vật lý hoặc nút chuột, bỏ trạng thái nhấn và phím bổ trợ
func _clean_event(event: InputEvent) -> InputEvent:
	var key := event as InputEventKey
	if key:
		var clean_key := InputEventKey.new()
		clean_key.physical_keycode = key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
		return clean_key
	var mouse := event as InputEventMouseButton
	if mouse:
		var clean_mouse := InputEventMouseButton.new()
		clean_mouse.button_index = mouse.button_index
		return clean_mouse
	return null


func _same_input(a: InputEvent, b: InputEvent) -> bool:
	var ka := a as InputEventKey
	var kb := b as InputEventKey
	if ka and kb:
		var code_a := ka.physical_keycode if ka.physical_keycode != KEY_NONE else ka.keycode
		var code_b := kb.physical_keycode if kb.physical_keycode != KEY_NONE else kb.keycode
		return code_a == code_b
	var ma := a as InputEventMouseButton
	var mb := b as InputEventMouseButton
	return ma != null and mb != null and ma.button_index == mb.button_index


func _event_to_dict(event: InputEvent) -> Dictionary:
	var key := event as InputEventKey
	if key:
		return {"type": "key", "code": key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode}
	var mouse := event as InputEventMouseButton
	if mouse:
		return {"type": "mouse", "button": mouse.button_index}
	var joy_btn := event as InputEventJoypadButton
	if joy_btn:
		return {"type": "joy_button", "button": joy_btn.button_index}
	var joy_motion := event as InputEventJoypadMotion
	if joy_motion:
		return {"type": "joy_axis", "axis": joy_motion.axis, "value": joy_motion.axis_value}
	return {}


func _dict_to_event(item: Variant) -> InputEvent:
	if typeof(item) != TYPE_DICTIONARY:
		return null
	var data := item as Dictionary
	var kind: Variant = data.get("type")
	if kind == "key" and typeof(data.get("code")) == TYPE_INT and int(data["code"]) > 0:
		var key := InputEventKey.new()
		key.physical_keycode = int(data["code"]) as Key
		return key
	if kind == "mouse" and typeof(data.get("button")) == TYPE_INT and int(data["button"]) > 0:
		var mouse := InputEventMouseButton.new()
		mouse.button_index = int(data["button"]) as MouseButton
		return mouse
	if kind == "joy_button" and typeof(data.get("button")) == TYPE_INT and int(data["button"]) >= 0:
		var joy_btn := InputEventJoypadButton.new()
		joy_btn.device = -1
		joy_btn.button_index = int(data["button"]) as JoyButton
		return joy_btn
	if kind == "joy_axis" and typeof(data.get("axis")) == TYPE_INT and int(data["axis"]) >= 0:
		var joy_motion := InputEventJoypadMotion.new()
		joy_motion.device = -1
		joy_motion.axis = int(data["axis"]) as JoyAxis
		var val: float = float(data.get("value", 1.0))
		joy_motion.axis_value = 1.0 if val >= 0.0 else -1.0
		return joy_motion
	return null


func _is_joypad_event(event: InputEvent) -> bool:
	return event is InputEventJoypadButton or event is InputEventJoypadMotion


func _replace_primary_gamepad(action: StringName, event: InputEvent) -> void:
	var events := InputMap.action_get_events(action)
	InputMap.action_erase_events(action)
	var replaced := false
	for existing: InputEvent in events:
		if not replaced and _is_joypad_event(existing):
			InputMap.action_add_event(action, event)
			replaced = true
			continue
		if not _same_gamepad_input(existing, event):
			InputMap.action_add_event(action, existing)
	if not replaced:
		InputMap.action_add_event(action, event)


func _clean_gamepad_event(event: InputEvent) -> InputEvent:
	var btn := event as InputEventJoypadButton
	if btn:
		var clean_btn := InputEventJoypadButton.new()
		clean_btn.device = -1
		clean_btn.button_index = btn.button_index
		return clean_btn
	var motion := event as InputEventJoypadMotion
	if motion:
		var clean_motion := InputEventJoypadMotion.new()
		clean_motion.device = -1
		clean_motion.axis = motion.axis
		clean_motion.axis_value = 1.0 if motion.axis_value >= 0.0 else -1.0
		return clean_motion
	return null


func _same_gamepad_input(a: InputEvent, b: InputEvent) -> bool:
	var ba := a as InputEventJoypadButton
	var bb := b as InputEventJoypadButton
	if ba and bb:
		return ba.button_index == bb.button_index
	var ma := a as InputEventJoypadMotion
	var mb := b as InputEventJoypadMotion
	return ma != null and mb != null and ma.axis == mb.axis and (ma.axis_value >= 0.0) == (mb.axis_value >= 0.0)
