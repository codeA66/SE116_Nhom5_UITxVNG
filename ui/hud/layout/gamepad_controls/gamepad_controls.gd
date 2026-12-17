extends Node
## Autoload "GamepadControls": quản lý chế độ tay cầm, ngắm Right Stick (hỗ trợ cả Twin-Stick và Giữ-ngắm-thả-tung),
## bật/tắt di chuyển bằng D-Pad, và rung tay cầm đồng bộ với ScreenShake.
## Tái sử dụng AimCursor & AimIndicator của hệ thống cảm ứng. Đứng yên thì tắt _process và _physics_process.

signal mode_changed(gamepad: bool)
signal aim_started(action: StringName)
signal aim_cancelled(action: StringName)

const DEFAULT_CONFIG: GamepadConfig = preload("res://ui/hud/layout/gamepad_controls/default_gamepad_config.tres")
const DPAD_MOVE_BINDINGS: Dictionary[StringName, JoyButton] = {
	&"move_forward": JOY_BUTTON_DPAD_UP,
	&"move_back": JOY_BUTTON_DPAD_DOWN,
	&"move_left": JOY_BUTTON_DPAD_LEFT,
	&"move_right": JOY_BUTTON_DPAD_RIGHT,
}

@export var config: GamepadConfig = DEFAULT_CONFIG

var _gamepad_mode: bool = false
var _active_device: int = 0
var _family_override: int = -1
var _player: Node3D
var _aim_mode: String = "twin_stick"
var _dpad_move: bool = true
var _rumble_strength: float = 1.0

var _raw_left: Vector2 = Vector2.ZERO
var _raw_right: Vector2 = Vector2.ZERO
var _left_stick: Vector2 = Vector2.ZERO
var _right_stick: Vector2 = Vector2.ZERO

var _aim_action: StringName = &""
var _aim_shape: AimShape
var _aim_range: float = 0.0
var _aim_offset: Vector2 = Vector2.ZERO
var _aim_latch_left: float = 0.0
var _cancel_action: StringName = &""
var _cancel_left: float = 0.0
var _indicator: AimIndicator
var _released_skills: Dictionary[StringName, bool] = {}
var _suppressed_actions: Dictionary[StringName, bool] = {}
## Chặn nút B không kích hoạt Dash trong đúng nhịp bấm huỷ chiêu đang giữ ngắm
var _cancel_dash_block: bool = false
var _external_dash_blocks: Dictionary[Object, bool] = {}

var _rumble_left: float = 0.0
var _last_rumble_weak: float = 0.0
var _last_rumble_strong: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	set_physics_process(false)
	_ensure_ui_gamepad_bindings()
	TouchControls.mode_changed.connect(_on_touch_mode_changed)
	ScreenShake.impact_added.connect(_on_screen_impact)
	Input.joy_connection_changed.connect(_on_joy_connection_changed)


func _input(event: InputEvent) -> void:
	var joy_btn := event as InputEventJoypadButton
	if joy_btn:
		if joy_btn.pressed:
			_active_device = joy_btn.device
			_set_gamepad_mode(true)
		elif _cancel_dash_block and joy_btn.button_index == config.cancel_button:
			_cancel_dash_block = false
		_handle_hold_release_input(event, true)
		return

	var joy_motion := event as InputEventJoypadMotion
	if joy_motion:
		_update_stick_axis(joy_motion.axis, joy_motion.axis_value)
		if absf(joy_motion.axis_value) >= config.mode_switch_deadzone:
			_active_device = joy_motion.device
			_set_gamepad_mode(true)
		_handle_hold_release_input(event, true)
		return

	if _gamepad_mode and _is_keyboard_or_real_mouse(event):
		_set_gamepad_mode(false)


func _physics_process(delta: float) -> void:
	if _aim_latch_left > 0.0:
		_aim_latch_left = maxf(_aim_latch_left - delta, 0.0)
		if _aim_latch_left <= 0.0:
			_aim_offset = Vector2.ZERO
	if _cancel_left > 0.0:
		_cancel_left = maxf(_cancel_left - delta, 0.0)
	if _rumble_left > 0.0:
		_rumble_left = maxf(_rumble_left - delta, 0.0)
		if _rumble_left <= 0.0:
			stop_rumble()
			return
	if not _aim_action.is_empty():
		_update_hold_aim_offset()
		_update_indicator()
	_update_processing()


# ---------- API công khai ----------

func is_gamepad_mode() -> bool:
	return _gamepad_mode


func set_player(player: Node3D) -> void:
	if _player == player:
		return
	var prev_player := _player as Player
	if is_instance_valid(prev_player) and prev_player.hurt_received.is_connected(_on_player_hurt):
		prev_player.hurt_received.disconnect(_on_player_hurt)
	_external_dash_blocks.clear()
	_release_all()
	_player = player
	_indicator = null
	var next_player := _player as Player
	if is_instance_valid(next_player):
		next_player.hurt_received.connect(_on_player_hurt)


func get_active_device() -> int:
	return _active_device


func get_controller_family() -> GamepadGlyphs.Family:
	if _family_override >= 0:
		return _family_override as GamepadGlyphs.Family
	var connected := Input.get_connected_joypads()
	if connected.is_empty():
		return GamepadGlyphs.Family.XBOX
	var device_id: int = _active_device if connected.has(_active_device) else connected[0]
	return GamepadGlyphs.detect_family(Input.get_joy_name(device_id))


## Dùng cho test tự động kiểm tra nhãn Xbox / PlayStation mà không cần cắm tay cầm thật
func set_family_override(family: int) -> void:
	_family_override = family


func set_aim_mode(mode: String) -> void:
	if mode != "twin_stick" and mode != "hold_release":
		return
	if _aim_mode == mode:
		return
	_aim_mode = mode
	_release_aim_state()


func get_aim_mode() -> String:
	return _aim_mode


func set_dpad_movement(enabled: bool) -> void:
	_dpad_move = enabled
	for action: StringName in DPAD_MOVE_BINDINGS:
		if not InputMap.has_action(action):
			continue
		var dpad_btn: JoyButton = DPAD_MOVE_BINDINGS[action]
		var existing: InputEventJoypadButton = _find_dpad_event(action, dpad_btn)
		if enabled and existing == null:
			var ev := InputEventJoypadButton.new()
			ev.device = -1
			ev.button_index = dpad_btn
			InputMap.action_add_event(action, ev)
		elif not enabled and existing != null:
			InputMap.action_erase_event(action, existing)


func is_dpad_movement_enabled() -> bool:
	return _dpad_move


static func is_dpad_move_event(action: StringName, event: InputEvent) -> bool:
	if not DPAD_MOVE_BINDINGS.has(action):
		return false
	var btn := event as InputEventJoypadButton
	return btn != null and btn.button_index == DPAD_MOVE_BINDINGS[action]


func set_rumble_strength(value: float) -> void:
	_rumble_strength = clampf(value, 0.0, 1.0)
	if _rumble_strength <= 0.0:
		stop_rumble()


func rumble(weak: float, strong: float, duration: float) -> void:
	if not _gamepad_mode or _rumble_strength <= 0.0 or duration <= 0.0:
		return
	var w: float = clampf(weak, 0.0, 1.0)
	var s: float = clampf(strong, 0.0, 1.0)
	if w <= 0.0 and s <= 0.0:
		return
	_last_rumble_weak = w
	_last_rumble_strong = s
	_rumble_left = maxf(_rumble_left, duration)
	Input.start_joy_vibration(_active_device, w, s, duration)
	_update_processing()


func stop_rumble() -> void:
	_rumble_left = 0.0
	_last_rumble_weak = 0.0
	_last_rumble_strong = 0.0
	Input.stop_joy_vibration(_active_device)
	_update_processing()


func is_rumbling() -> bool:
	return _rumble_left > 0.0


func get_last_rumble_strength() -> float:
	return maxf(_last_rumble_weak, _last_rumble_strong)


func is_aiming() -> bool:
	return not _aim_action.is_empty()


func has_aim() -> bool:
	return is_aiming() or _aim_latch_left > 0.0


func get_aim_offset() -> Vector2:
	if is_aiming() or _aim_latch_left > 0.0:
		return _aim_offset
	return _right_stick if _right_stick.length() >= config.aim_deadzone else Vector2.ZERO


func has_right_stick_aim() -> bool:
	return _right_stick.length() >= config.aim_deadzone


## Hướng ngang theo Right Stick (hoặc hướng giữ ngắm); ZERO khi không đẩy cần
func get_aim_direction() -> Vector3:
	var offset: Vector2 = get_aim_offset()
	if offset.length() < config.aim_deadzone:
		return Vector3.ZERO
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return Vector3.ZERO
	return AimCursor.ground_direction(camera, offset).normalized()


## Điểm đích cùng độ cao với origin; chỉ dùng Right Stick (không fallback sang Left Stick)
func get_aim_ground_point(origin: Vector3, fallback: Vector3, max_range: float = -1.0) -> Vector3:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return Vector3.INF
	var offset: Vector2 = get_aim_offset()
	var use_range: float = max_range if max_range > 0.0 else (_aim_range if _aim_range > 0.0 else config.default_aim_range)
	return AimCursor.ground_point(camera, origin, offset, use_range, fallback, config.aim_deadzone, config.tap_distance_ratio)


func is_cancelled(action: StringName) -> bool:
	return _cancel_left > 0.0 and _cancel_action == action


## Action đang được giữ để ngắm ở chế độ hold_release (hoặc vừa huỷ chưa nhả nút): Player không nạp buffer ngay
func is_skill_aim_held(action: StringName) -> bool:
	if not _gamepad_mode:
		return false
	return _aim_action == action or _suppressed_actions.has(action)


func is_dash_blocked() -> bool:
	return not _aim_action.is_empty() or _cancel_dash_block or not _external_dash_blocks.is_empty()


func set_external_dash_block(source: Object, blocked: bool) -> void:
	if blocked:
		_external_dash_blocks[source] = true
	else:
		_external_dash_blocks.erase(source)


func consume_released_skill(action: StringName) -> bool:
	if _released_skills.has(action):
		_released_skills.erase(action)
		return true
	return false


func get_aim_indicator() -> AimIndicator:
	return _indicator


# ---------- xử lý chế độ & ngắm ----------

func _set_gamepad_mode(enabled: bool) -> void:
	if _gamepad_mode == enabled:
		return
	_gamepad_mode = enabled
	if not enabled:
		_release_all()
		stop_rumble()
	mode_changed.emit(enabled)


func _on_touch_mode_changed(touch: bool) -> void:
	if touch and _gamepad_mode:
		_set_gamepad_mode(false)


func _on_joy_connection_changed(device: int, connected: bool) -> void:
	if not connected and device == _active_device:
		stop_rumble()


func _on_screen_impact(raw_amount: float) -> void:
	# Tắt rung khi đánh quái: chỉ rung khi đang cutscene có cảnh rung
	if not _is_cutscene_active():
		return
	_trigger_rumble(raw_amount)


func _on_player_hurt(_info: DamageInfo, _damage_taken: int) -> void:
	_trigger_rumble(config.hurt_rumble_trauma)


func _is_cutscene_active() -> bool:
	var player := _player as Player
	if player == null or not is_instance_valid(player):
		return true
	if player.controls_enabled:
		return false
	var ultimate := player.get_node_or_null(^"CharmUltimate") as CharmUltimate
	if ultimate != null and ultimate.is_casting():
		return false
	return true


func _trigger_rumble(raw_amount: float) -> void:
	if not _gamepad_mode or _rumble_strength <= 0.0 or raw_amount < config.rumble_min_trauma:
		return
	var clamped: float = clampf(raw_amount, 0.0, 1.0)
	var intensity: float = clamped * _rumble_strength
	var duration: float = lerpf(config.rumble_min_duration, config.rumble_max_duration, clamped)
	rumble(intensity * config.rumble_weak_scale, intensity * config.rumble_strong_scale, duration)


func _is_keyboard_or_real_mouse(event: InputEvent) -> bool:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo:
		return true
	var mouse_btn := event as InputEventMouseButton
	if mouse_btn and mouse_btn.pressed and mouse_btn.device != InputEvent.DEVICE_ID_EMULATION:
		return true
	var motion := event as InputEventMouseMotion
	if motion and motion.device != InputEvent.DEVICE_ID_EMULATION and motion.relative.length() >= config.mouse_return_motion:
		return true
	return false


func _update_stick_axis(axis: JoyAxis, value: float) -> void:
	match axis:
		JOY_AXIS_LEFT_X:
			_raw_left.x = value
			_left_stick = _apply_deadzone(_raw_left, config.stick_deadzone)
		JOY_AXIS_LEFT_Y:
			_raw_left.y = value
			_left_stick = _apply_deadzone(_raw_left, config.stick_deadzone)
		JOY_AXIS_RIGHT_X:
			_raw_right.x = value
			_right_stick = _apply_deadzone(_raw_right, config.stick_deadzone)
		JOY_AXIS_RIGHT_Y:
			_raw_right.y = value
			_right_stick = _apply_deadzone(_raw_right, config.stick_deadzone)


static func _apply_deadzone(raw: Vector2, deadzone: float) -> Vector2:
	var len_val: float = raw.length()
	if len_val < deadzone:
		return Vector2.ZERO
	var scaled: float = clampf((len_val - deadzone) / maxf(1.0 - deadzone, 0.001), 0.0, 1.0)
	return (raw / len_val) * scaled


func _can_aim_in_world() -> bool:
	var player := _player as Player
	if player == null or not player.is_inside_tree() or get_tree().paused:
		return false
	return player.controls_enabled and not player.is_attack_blocked_by_ui() and not player.combat_locked() and not player.health.is_dead()


func _handle_hold_release_input(event: InputEvent, is_joypad: bool) -> void:
	if not is_joypad:
		return
	# Xoá trạng thái chặn khi nút bị huỷ trước đó đã nhả ra
	if not _suppressed_actions.is_empty():
		var to_erase: Array[StringName] = []
		for suppressed: StringName in _suppressed_actions:
			if event.is_action_released(suppressed):
				to_erase.append(suppressed)
		for act: StringName in to_erase:
			_suppressed_actions.erase(act)

	if not _gamepad_mode or _aim_mode != "hold_release":
		return

	if not _aim_action.is_empty():
		var joy_btn := event as InputEventJoypadButton
		var cancel_pressed: bool = (joy_btn != null and joy_btn.pressed and joy_btn.button_index == config.cancel_button) \
				or event.is_action_pressed(&"ui_cancel", false)
		if cancel_pressed:
			_cancel_hold_aim()
			return
		if event.is_action_released(_aim_action):
			_finish_hold_aim()
		return

	if not _can_aim_in_world():
		return

	var player := _player as Player
	for ability: AbilityData in GameState.get_abilities():
		var skill := ability as SkillData
		if skill == null or skill.input_action.is_empty() or not player.is_skill_available(skill.id):
			continue
		if _suppressed_actions.has(skill.input_action):
			continue
		var form := player.get_skill_form(skill)
		# Kỹ năng có cơ chế giữ ngắm riêng (Mưa Hỏa Tiễn) để state tự xử lý, tránh giữ kép
		if form is FireRainData:
			continue
		if not player.can_prepare_skill(skill.id, form):
			continue
		if event.is_action_pressed(skill.input_action, false):
			_begin_hold_aim(skill.input_action, form)
			return


func _begin_hold_aim(action: StringName, form: SkillData) -> void:
	_aim_action = action
	_aim_shape = form.get_aim_shape()
	_aim_range = _aim_shape.aim_range if _aim_shape and _aim_shape.aim_range > 0.0 else config.default_aim_range
	_aim_latch_left = 0.0
	_update_hold_aim_offset()
	_update_indicator()
	aim_started.emit(action)
	_update_processing()


func _finish_hold_aim() -> void:
	var action: StringName = _aim_action
	_update_hold_aim_offset()
	_aim_action = &""
	_aim_shape = null
	if is_instance_valid(_indicator):
		_indicator.hide_aim()
	_released_skills[action] = true
	_aim_latch_left = config.aim_latch_time
	_update_processing()


func _cancel_hold_aim() -> void:
	var action: StringName = _aim_action
	_aim_action = &""
	_aim_shape = null
	_aim_offset = Vector2.ZERO
	_aim_latch_left = 0.0
	_suppressed_actions[action] = true
	_cancel_dash_block = true
	_cancel_action = action
	_cancel_left = config.aim_latch_time
	if is_instance_valid(_indicator):
		_indicator.hide_aim()
	aim_cancelled.emit(action)
	_update_processing()


func _update_hold_aim_offset() -> void:
	# Chỉ dùng cần phải để xoay kỹ năng định hướng, không lấy cần trái
	_aim_offset = _right_stick if _right_stick.length() >= config.aim_deadzone else Vector2.ZERO


func _update_indicator() -> void:
	if _aim_shape == null or not is_instance_valid(_player) or not _player.is_inside_tree():
		return
	if not is_instance_valid(_indicator):
		_indicator = AimIndicator.new()
		_player.add_child(_indicator)
	var origin: Vector3 = _player.global_position
	var player := _player as Player
	var facing: Vector3 = player.get_facing_direction() if player else Vector3.FORWARD
	var point: Vector3 = Vector3.INF
	if _aim_shape.uses_point():
		point = get_aim_ground_point(origin, facing, _aim_range)
		if not point.is_finite():
			return
	var direction: Vector3 = get_aim_direction()
	if direction.is_zero_approx():
		direction = facing
	_indicator.show_aim(_aim_shape, origin, point, direction, _aim_range, false)


func _release_aim_state() -> void:
	_aim_action = &""
	_aim_shape = null
	_aim_offset = Vector2.ZERO
	_aim_latch_left = 0.0
	_cancel_left = 0.0
	_cancel_action = &""
	_cancel_dash_block = false
	_external_dash_blocks.clear()
	_released_skills.clear()
	_suppressed_actions.clear()
	if is_instance_valid(_indicator):
		_indicator.hide_aim()
	_update_processing()


func _release_all() -> void:
	_raw_left = Vector2.ZERO
	_raw_right = Vector2.ZERO
	_left_stick = Vector2.ZERO
	_right_stick = Vector2.ZERO
	_release_aim_state()


func _update_processing() -> void:
	set_physics_process(not _aim_action.is_empty() or _aim_latch_left > 0.0
			or _cancel_left > 0.0 or _rumble_left > 0.0)


func _find_dpad_event(action: StringName, button: JoyButton) -> InputEventJoypadButton:
	for event: InputEvent in InputMap.action_get_events(action):
		var btn := event as InputEventJoypadButton
		if btn and btn.button_index == button:
			return btn
	return null


## Godot 4 mặc định chưa gắn A/B cho ui_accept/ui_cancel: bổ sung để xác nhận và quay lại trong mọi menu
func _ensure_ui_gamepad_bindings() -> void:
	_ensure_joy_button_on_action(&"ui_accept", JOY_BUTTON_A)
	_ensure_joy_button_on_action(&"ui_cancel", JOY_BUTTON_B)


func _ensure_joy_button_on_action(action: StringName, button: JoyButton) -> void:
	if not InputMap.has_action(action) or _find_dpad_event(action, button) != null:
		return
	var ev := InputEventJoypadButton.new()
	ev.device = -1
	ev.button_index = button
	InputMap.action_add_event(action, ev)
