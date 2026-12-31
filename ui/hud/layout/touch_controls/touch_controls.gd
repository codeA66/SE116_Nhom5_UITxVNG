extends CanvasLayer
## Autoload "TouchControls": điều khiển cảm ứng cho bản web điện thoại, kiểu MOBA (cần nổi bên trái, nút kỹ năng bên
## phải, giữ-kéo-thả để ngắm, kéo vào ô Huỷ để thôi).
## Nút gửi InputEventAction vào Input Map nên state của player không cần biết đang chơi cảm ứng; chỉ chỗ đọc vị trí chuột
## hỏi điểm ngắm ở đây (Player.get_aim_point / get_mouse_aim_direction).
## Hiệu năng: máy tính không tạo nút nào; điện thoại chỉ phản ứng theo sự kiện chạm, chỉ bật physics process lúc còn nhịp
## bấm / đang ngắm / đang giữ điểm ngắm. Thêm nút hay kỹ năng mới = thêm mục trong TouchLayoutData, không sửa file này.

## Đổi giữa chạm và chuột thật
signal mode_changed(touch: bool)
signal aim_started(action: StringName)
## Thả ngón vào ô Huỷ
signal aim_cancelled(action: StringName)
## Ngón vừa đặt lên / nhấc khỏi nút nổi của action này (nút nổi tự vẽ trạng thái lún)
signal target_held(action: StringName, held: bool)

const DEFAULT_LAYOUT: TouchLayoutData = preload("res://ui/hud/layout/touch_controls/data/default_touch_layout.tres")
const MOVE_ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"move_forward", &"move_back"]

@export var layout: TouchLayoutData = DEFAULT_LAYOUT

var _touch_mode: bool = false
## Dev ép chế độ cảm ứng (chuột giả làm chạm): chuột thật không đưa về chế độ máy tính
var _forced: bool = false
var _player: Node3D
var _last_touch_ms: int = -1000000

var _root: Control
var _joystick: TouchJoystick
var _cancel_zone: TouchCancelZone
var _buttons: Array[TouchButton] = []
var _widgets: Array[Control] = []
## Ngón tay (index) -> widget đang giữ ngón đó
var _fingers: Dictionary[int, Control] = {}
## Nút nổi trong màn (gợi ý cạnh vật tương tác) -> action. UI tự đăng ký lúc chạm được, tự bỏ lúc ẩn
var _targets: Dictionary[Control, StringName] = {}
## Ngón đang giữ nút nổi -> action. Không giữ tham chiếu Control: vật nhặt xong thì nút nổi biến mất trước khi nhấc ngón
var _target_fingers: Dictionary[int, StringName] = {}
var _move_strength: Dictionary[StringName, float] = {}

var _aim_button: TouchButton
var _aim_origin: Vector2 = Vector2.ZERO
var _aim_offset: Vector2 = Vector2.ZERO
var _aim_range: float = 0.0
## Hình chỉ báo của lần ngắm này (null = không vẽ)
var _aim_shape: AimShape
var _aim_latch_left: float = 0.0
var _cancel_action: StringName = &""
var _cancel_left: float = 0.0
var _indicator: AimIndicator

## Nhịp bấm: action, số frame chờ trước khi bấm, số frame giữ trước khi nhả (mảng song song, không cấp phát mỗi frame)
var _pulse_actions: Array[StringName] = []
var _pulse_wait: PackedInt32Array = PackedInt32Array()
var _pulse_left: PackedInt32Array = PackedInt32Array()
## Action đang giữ (nút giữ); thời gian còn lại trước khi nhả, âm = ngón còn đặt
var _held_actions: Array[StringName] = []
var _hold_left: PackedFloat32Array = PackedFloat32Array()
var _hold_started_ms: Dictionary[StringName, int] = {}
var _hold_started_frame: Dictionary[StringName, int] = {}
var _press_frame: Dictionary[TouchButton, int] = {}

## Menu che màn đang mở (túi đồ...): chỉ hiện nút show_in_menu, tắt cần điều khiển
var _menu_sources: Array[Node] = []
## Điều kiện hiện nút (cập nhật theo signal)
var _can_interact: bool = false
var _ultimate_equipped: bool = false


func _ready() -> void:
	# Vẫn nhận chạm lúc dừng game để nhả ngón / đổi chế độ; nút không bấm khi đang dừng (xem _on_finger_down)
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	set_process(false)
	set_physics_process(false)
	for action in MOVE_ACTIONS:
		_move_strength[action] = 0.0
	visibility_changed.connect(_on_visibility_changed)
	var watch := PauseWatch.new()
	watch.paused.connect(_release_interactions)
	add_child(watch)
	GameState.progress_changed.connect(_refresh_buttons)
	GameState.progress_replaced.connect(_refresh_buttons)
	GameState.ability_unlocked.connect(_on_ability_unlocked)
	GameState.weapon_changed.connect(_on_weapon_changed)
	GameState.fusion_changed.connect(_refresh_buttons)


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		_last_touch_ms = Time.get_ticks_msec()
		if not _touch_mode:
			_set_touch_mode(true)
		_route_touch(event)
		return
	# Chuột giả do chạm tạo ra mang device EMULATION; chuột thật ngay sau cú chạm có thể là trình duyệt tự phát
	if _touch_mode and not _forced and event is InputEventMouseMotion \
			and event.device != InputEvent.DEVICE_ID_EMULATION \
			and Time.get_ticks_msec() - _last_touch_ms > int(layout.mouse_return_delay * 1000.0):
		_set_touch_mode(false)


func _physics_process(delta: float) -> void:
	_tick_pulses()
	_tick_holds(delta)
	if _aim_latch_left > 0.0:
		_aim_latch_left = maxf(_aim_latch_left - delta, 0.0)
	if _cancel_left > 0.0:
		_cancel_left = maxf(_cancel_left - delta, 0.0)
	if _aim_button != null:
		_update_indicator()
	_update_processing()


# ---------- API cho player / test ----------

func is_touch_mode() -> bool:
	return _touch_mode


## Dev (bảng F1): ép giữ chế độ cảm ứng để xem / thử UI trên máy tính; tắt thì về chế độ chuột
func force_touch_mode(on: bool) -> void:
	_forced = on
	if _touch_mode != on:
		_set_touch_mode(on)


## Player gọi lúc vào / rời cây. null = không có player (menu chính): ẩn nút
func set_player(player: Node3D) -> void:
	if _player == player:
		return
	_disconnect_player()
	_player = player
	_indicator = null
	_can_interact = false
	_ultimate_equipped = false
	_connect_player()
	_release_all()
	_refresh_visible()
	_refresh_buttons()


## Đang ngắm, hoặc vừa thả và còn giữ điểm ngắm cho state đọc
func has_aim() -> bool:
	return _aim_button != null or _aim_latch_left > 0.0


## Độ lệch kéo, dài tối đa 1 (x phải, y xuống màn hình)
func get_aim_offset() -> Vector2:
	return _aim_offset


## Hướng ngang theo kéo; ZERO khi không ngắm hoặc kéo trong vùng chết (state tự chọn hướng trước mặt / quái gần)
func get_aim_direction() -> Vector3:
	if not has_aim() or _aim_offset.length() < layout.aim_deadzone:
		return Vector3.ZERO
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return Vector3.ZERO
	return AimCursor.ground_direction(camera, _aim_offset).normalized()


## Điểm đích cùng độ cao với origin; INF khi không ngắm
func get_aim_ground_point(origin: Vector3, fallback: Vector3) -> Vector3:
	if not has_aim():
		return Vector3.INF
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return Vector3.INF
	return AimCursor.ground_point(camera, origin, _aim_offset, _aim_range, fallback, layout.aim_deadzone,
			layout.tap_distance_ratio)


## Vừa thả action này vào ô Huỷ (cung dùng để không bắn khi đã kéo đủ dây)
func is_cancelled(action: StringName) -> bool:
	return _cancel_left > 0.0 and _cancel_action == action


## Menu che màn mở / đóng (MenuHudHider gọi). Đứng trên lớp menu nên nút Túi đồ vẫn bấm được để đóng túi
func push_menu(source: Node) -> void:
	if _menu_sources.has(source):
		return
	_menu_sources.append(source)
	_release_all()
	_refresh_buttons()


func pop_menu(source: Node) -> void:
	_menu_sources.erase(source)
	_refresh_buttons()


## Cho chạm thẳng vào một Control bất kỳ (vùng chạm = khung của nó) để bấm action, song song với nút cố định
func register_target(target: Control, action: StringName) -> void:
	_targets[target] = action


## Ngón đang giữ nút này vẫn giữ action tới khi nhấc
func unregister_target(target: Control) -> void:
	_targets.erase(target)


func get_target_count() -> int:
	return _targets.size()


## Bố cục nút đang dùng (gợi ý hướng dẫn đọc biểu tượng nút từ đây)
func get_layout() -> TouchLayoutData:
	return layout


## Biểu tượng nút cảm ứng của action khi đang chơi cảm ứng; null = đang chơi bàn phím / bố cục không có nút đó
## (khi đó UI hiện chữ phím như thường)
func get_action_icon(action: StringName) -> Texture2D:
	if not _touch_mode or layout == null:
		return null
	var button: TouchButtonData = layout.find_button(action)
	return button.icon if button != null else null


func get_joystick() -> TouchJoystick:
	return _joystick


func get_button(action: StringName) -> TouchButton:
	for button in _buttons:
		if button.data.action == action:
			return button
	return null


func get_cancel_center() -> Vector2:
	return _cancel_zone.get_center() if _cancel_zone else Vector2.INF


func get_widget_count() -> int:
	return _widgets.size()


func get_widgets() -> Array[Control]:
	return _widgets


# ---------- chế độ ----------

func _set_touch_mode(enabled: bool) -> void:
	_touch_mode = enabled
	if enabled:
		_ensure_widgets()
		Settings.suspend_mouse_buttons(layout.blocked_mouse_actions)
	else:
		_release_all()
		Settings.resume_mouse_buttons()
	_refresh_visible()
	_refresh_buttons()
	mode_changed.emit(enabled)


func _refresh_visible() -> void:
	visible = _touch_mode and is_instance_valid(_player)


func _on_visibility_changed() -> void:
	# Menu che màn (MenuHudHider) bật lại lớp khi đã đổi về chuột: giữ ẩn
	if visible and not (_touch_mode and is_instance_valid(_player)):
		visible = false
	if not visible:
		_release_all()


func _ensure_widgets() -> void:
	if _root != null:
		return
	_root = Control.new()
	_root.name = "Root"
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.modulate.a = layout.opacity
	add_child(_root)
	_joystick = TouchJoystick.new()
	_joystick.setup(layout)
	_root.add_child(_joystick)
	_widgets.append(_joystick)
	for data in layout.buttons:
		var button := TouchButton.new()
		button.setup(data, layout)
		_root.add_child(button)
		_buttons.append(button)
		_widgets.append(button)
	_cancel_zone = TouchCancelZone.new()
	_cancel_zone.setup(layout)
	_root.add_child(_cancel_zone)
	get_viewport().size_changed.connect(_place_widgets)
	_place_widgets()


func _place_widgets() -> void:
	var viewport_size := get_viewport().get_visible_rect().size
	_root.size = viewport_size
	_joystick.place(viewport_size)
	_cancel_zone.place(viewport_size)
	for button in _buttons:
		button.place(viewport_size)


# ---------- ngón tay ----------

func _route_touch(event: InputEvent) -> void:
	var touch := event as InputEventScreenTouch
	if touch:
		if touch.pressed:
			_on_finger_down(touch.index, touch.position)
		else:
			_on_finger_up(touch.index, touch.position)
		return
	var drag := event as InputEventScreenDrag
	if drag:
		_on_finger_move(drag.index, drag.position)


func _on_finger_down(index: int, point: Vector2) -> void:
	# Menu đang mở cũng dừng game: nút Túi đồ còn hiện trên màn phải bấm được để đóng
	if not visible or (get_tree().paused and _menu_sources.is_empty()) or _fingers.has(index) \
			or _target_fingers.has(index):
		return
	for button in _buttons:
		if button.visible and button.contains(point):
			if button.data.is_aimed() and _aim_button != null:
				return # Mỗi lần chỉ ngắm một kỹ năng
			_fingers[index] = button
			_press_button(button, point)
			return
	var target_action := _find_target_action(point)
	if not target_action.is_empty():
		_target_fingers[index] = target_action
		_hold(target_action)
		target_held.emit(target_action, true)
		return
	if _joystick.visible and not _joystick.is_active() and _joystick.accepts(point):
		_fingers[index] = _joystick
		_joystick.begin(point)


## Action của nút nổi dưới ngón; trống = không trúng nút nào. Chỉ chạy lúc đặt ngón, không mỗi frame
func _find_target_action(point: Vector2) -> StringName:
	if not _menu_sources.is_empty():
		return &""
	for target in _targets:
		if not is_instance_valid(target) or not target.is_visible_in_tree():
			continue
		var local := target.get_global_transform_with_canvas().affine_inverse() * point
		if Rect2(Vector2.ZERO, target.size).has_point(local):
			return _targets[target]
	return &""


func _on_finger_move(index: int, point: Vector2) -> void:
	var owner_widget: Control = _fingers.get(index)
	if owner_widget == null:
		return
	if owner_widget == _joystick:
		_send_move(_joystick.drag(point))
	elif owner_widget == _aim_button:
		_aim_offset = ((point - _aim_origin) / layout.aim_drag_radius).limit_length(1.0)
		_aim_button.set_knob(_aim_offset)
		_cancel_zone.set_hot(_cancel_zone.contains(point))


func _on_finger_up(index: int, point: Vector2) -> void:
	if _target_fingers.has(index):
		var action := _target_fingers[index]
		_target_fingers.erase(index)
		_release_hold(action, _tap_hold_time())
		target_held.emit(action, false)
		return
	var owner_widget: Control = _fingers.get(index)
	if owner_widget == null:
		return
	_fingers.erase(index)
	if owner_widget == _joystick:
		_joystick.end()
		_send_move(Vector2.ZERO)
		return
	var button := owner_widget as TouchButton
	if button:
		_release_button(button, _aim_button == button and _cancel_zone.contains(point))


func _press_button(button: TouchButton, point: Vector2) -> void:
	var data := button.data
	button.set_held(true)
	_press_frame[button] = Engine.get_physics_frames()
	match data.kind:
		TouchButtonData.Kind.TAP:
			_pulse(data.action)
		TouchButtonData.Kind.HOLD:
			_hold(data.action)
		TouchButtonData.Kind.AIM_HOLD:
			_hold(data.action)
			_begin_aim(button, point)
		TouchButtonData.Kind.AIM_RELEASE:
			_begin_aim(button, point)
		TouchButtonData.Kind.AIM_TWO_STEP:
			_pulse(data.action)
			_begin_aim(button, point)


func _release_button(button: TouchButton, cancelled: bool) -> void:
	var data := button.data
	button.set_held(false)
	match data.kind:
		TouchButtonData.Kind.HOLD:
			_release_hold(data.action, maxf(data.min_hold_time, _tap_hold_time()))
		TouchButtonData.Kind.AIM_HOLD:
			_release_hold(data.action, 0.0 if cancelled else data.min_hold_time)
		TouchButtonData.Kind.AIM_RELEASE:
			if not cancelled:
				_pulse(data.action)
		TouchButtonData.Kind.AIM_TWO_STEP:
			var since: int = Engine.get_physics_frames() - _press_frame.get(button, 0)
			var wait := maxi(layout.two_step_min_frames - since, 0)
			_pulse(data.cancel_action if cancelled else data.confirm_action, wait)
	_press_frame.erase(button)
	if _aim_button == button:
		_end_aim(cancelled)


## Nhả mọi thứ đang giữ (ẩn lớp, đổi chế độ, đổi player): không để action kẹt ở trạng thái bấm
func _release_all() -> void:
	for index: int in _fingers:
		var button := _fingers[index] as TouchButton
		if button:
			button.set_held(false)
	_fingers.clear()
	for index: int in _target_fingers:
		target_held.emit(_target_fingers[index], false)
	_target_fingers.clear()
	_press_frame.clear()
	if _joystick:
		_joystick.end()
	_send_move(Vector2.ZERO)
	for i in _held_actions.size():
		_send_action(_held_actions[i], false)
	_held_actions.clear()
	_hold_left.clear()
	_hold_started_ms.clear()
	_hold_started_frame.clear()
	if _aim_button != null:
		_end_aim(true, false)
	_aim_latch_left = 0.0
	_update_processing()


## Game dừng (màn nhận kỹ năng, bảng thưởng...) có thể nuốt sự kiện nhấc ngón: nhả sẵn các ngón đang giữ để action
## không kẹt. Cần điều khiển và nút ngắm giữ nguyên, hết dừng thì chạy tiếp
func _release_interactions() -> void:
	for index: int in _target_fingers.keys():
		_drop_hold(_target_fingers[index])
		target_held.emit(_target_fingers[index], false)
	_target_fingers.clear()
	for index: int in _fingers.keys():
		var button := _fingers[index] as TouchButton
		if button and button.data.kind == TouchButtonData.Kind.HOLD:
			_fingers.erase(index)
			_press_frame.erase(button)
			button.set_held(false)
			_drop_hold(button.data.action)


func _drop_hold(action: StringName) -> void:
	var i := _held_actions.find(action)
	if i >= 0:
		_end_hold(i)
	_update_processing()


# ---------- ngắm ----------

func _begin_aim(button: TouchButton, point: Vector2) -> void:
	_aim_button = button
	_aim_origin = point
	_aim_offset = Vector2.ZERO
	# Lấy hình một lần lúc bắt đầu ngắm (không cấp phát mỗi frame); tầm của chiêu thắng tầm đặt trên nút
	_aim_shape = _resolve_aim_shape(button.data)
	_aim_range = _aim_shape.aim_range if _aim_shape and _aim_shape.aim_range > 0.0 else button.data.aim_range
	_aim_latch_left = 0.0
	_cancel_zone.open()
	aim_started.emit(button.data.action)
	_update_processing()


func _end_aim(cancelled: bool, notify: bool = true) -> void:
	var data := _aim_button.data
	_aim_button = null
	_aim_shape = null
	_cancel_zone.close()
	if is_instance_valid(_indicator):
		_indicator.hide_aim()
	if cancelled:
		_aim_latch_left = 0.0
		_cancel_action = data.action
		_cancel_left = layout.aim_latch_time
		if notify:
			aim_cancelled.emit(data.action)
	else:
		_aim_latch_left = data.latch_time if data.latch_time >= 0.0 else layout.aim_latch_time
	_update_processing()


func _update_indicator() -> void:
	if _aim_shape == null or not is_instance_valid(_player) or not _player.is_inside_tree():
		return
	if not is_instance_valid(_indicator):
		_indicator = AimIndicator.new()
		_player.add_child(_indicator)
	var origin := _player.global_position
	var facing := _facing()
	var point := Vector3.INF
	if _aim_shape.uses_point():
		point = get_aim_ground_point(origin, facing)
		if not point.is_finite():
			return
	# Chạm nhanh / kéo trong vùng chết: chiêu ra theo hướng đang nhìn (state tự nhắm quái gần), vẽ theo hướng đó
	var direction := get_aim_direction()
	if direction.is_zero_approx():
		direction = facing
	_indicator.show_aim(_aim_shape, origin, point, direction, _aim_range, _cancel_zone.is_hot())


## Hình chỉ báo: dạng đang dùng của kỹ năng gắn với nút (theo cấp nâng), không có thì hình đặt sẵn trên nút
func _resolve_aim_shape(data: TouchButtonData) -> AimShape:
	var player := _player as Player
	var skill := _find_skill_for(data.action) if player else null
	if skill:
		var shape := player.get_skill_form(skill).get_aim_shape()
		if shape:
			return shape
	return data.aim_shape


func _facing() -> Vector3:
	var player := _player as Player
	return player.get_facing_direction() if player else Vector3.FORWARD


# ---------- gửi action ----------

func _send_move(value: Vector2) -> void:
	_set_strength(&"move_left", maxf(-value.x, 0.0))
	_set_strength(&"move_right", maxf(value.x, 0.0))
	_set_strength(&"move_forward", maxf(-value.y, 0.0))
	_set_strength(&"move_back", maxf(value.y, 0.0))


func _set_strength(action: StringName, strength: float) -> void:
	if is_equal_approx(_move_strength[action], strength):
		return
	_move_strength[action] = strength
	_send_action(action, strength > 0.0, strength)


func _send_action(action: StringName, pressed: bool, strength: float = 1.0) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	event.strength = strength if pressed else 0.0
	Input.parse_input_event(event)


## Bấm rồi tự nhả sau pulse_frames physics frame (đủ để state đọc just_pressed). wait = số frame chờ trước khi bấm
func _pulse(action: StringName, wait: int = 0) -> void:
	if action.is_empty():
		return
	if wait <= 0:
		_send_action(action, true)
	_pulse_actions.append(action)
	_pulse_wait.append(wait)
	_pulse_left.append(layout.pulse_frames)
	_update_processing()


func _tick_pulses() -> void:
	for i in range(_pulse_actions.size() - 1, -1, -1):
		if _pulse_wait[i] > 0:
			_pulse_wait[i] -= 1
			if _pulse_wait[i] == 0:
				_send_action(_pulse_actions[i], true)
			continue
		_pulse_left[i] -= 1
		if _pulse_left[i] <= 0:
			_send_action(_pulse_actions[i], false)
			_pulse_actions.remove_at(i)
			_pulse_wait.remove_at(i)
			_pulse_left.remove_at(i)


func _hold(action: StringName) -> void:
	var i := _held_actions.find(action)
	if i >= 0:
		# Chạm lại lúc lần trước còn đợi nhả: giữ tiếp theo ngón mới
		_hold_left[i] = -1.0
		return
	_send_action(action, true)
	_held_actions.append(action)
	_hold_left.append(-1.0)
	_hold_started_ms[action] = Time.get_ticks_msec()
	_hold_started_frame[action] = Engine.get_physics_frames()


## Thả ngón khỏi nút giữ: nhả action ngay, hoặc đợi cho đủ min_hold giây tính từ lúc bấm
func _release_hold(action: StringName, min_hold: float) -> void:
	var i := _held_actions.find(action)
	if i < 0:
		return
	var held: float = (Time.get_ticks_msec() - _hold_started_ms.get(action, 0)) / 1000.0
	_hold_left[i] = maxf(min_hold - held, 0.0)
	# Nhả ngay khi state đã đọc được: chờ physics frame thì lúc game làm chậm thời gian (nhận vật...) phím kẹt lâu
	if _hold_left[i] <= 0.0 and Engine.get_physics_frames() > _hold_started_frame.get(action, 0):
		_end_hold(i)
	_update_processing()


## Chạm rất nhanh vẫn giữ action đủ pulse_frames để state đọc được
func _tap_hold_time() -> float:
	return float(layout.pulse_frames) / Engine.physics_ticks_per_second


func _tick_holds(delta: float) -> void:
	for i in range(_held_actions.size() - 1, -1, -1):
		if _hold_left[i] < 0.0:
			continue
		_hold_left[i] -= delta
		if _hold_left[i] <= 0.0:
			_end_hold(i)


func _end_hold(i: int) -> void:
	_send_action(_held_actions[i], false)
	_hold_started_ms.erase(_held_actions[i])
	_hold_started_frame.erase(_held_actions[i])
	_held_actions.remove_at(i)
	_hold_left.remove_at(i)


func _update_processing() -> void:
	var waiting_hold := false
	for left in _hold_left:
		if left >= 0.0:
			waiting_hold = true
			break
	set_physics_process(not _pulse_actions.is_empty() or waiting_hold or _aim_button != null
			or _aim_latch_left > 0.0 or _cancel_left > 0.0)


# ---------- hiện / ẩn nút theo trạng thái game ----------

func _refresh_buttons() -> void:
	if not _touch_mode or _buttons.is_empty():
		return
	var in_menu := not _menu_sources.is_empty()
	_joystick.visible = not in_menu
	for button in _buttons:
		button.visible = _is_shown(button.data) and (button.data.show_in_menu or not in_menu)


func _is_shown(data: TouchButtonData) -> bool:
	var player := _player as Player
	# Chưa gắn player thật (test, cảnh xem thử): hiện đủ nút
	if player == null:
		return true
	match data.show_when:
		TouchButtonData.ShowWhen.CAN_INTERACT:
			return _can_interact
		TouchButtonData.ShowWhen.HAS_BOW:
			return player.get_bow() != null
		TouchButtonData.ShowWhen.HAS_SKILL:
			return _find_skill_for(data.action) != null
		TouchButtonData.ShowWhen.HAS_ULTIMATE:
			return _ultimate_equipped
	return true


## Kỹ năng đã mở, đang dùng được (không ghép vào vũ khí), gắn với action này
func _find_skill_for(action: StringName) -> SkillData:
	var player := _player as Player
	for ability in GameState.get_abilities():
		var skill := ability as SkillData
		if skill and skill.input_action == action and player.is_skill_available(skill.id):
			return skill
	return null


func _connect_player() -> void:
	var player := _player as Player
	if player == null:
		return
	player.interactor.focus_changed.connect(_on_focus_changed)
	player.skill_cooldown_started.connect(_on_skill_cooldown)
	player.bow_cooldown_started.connect(_on_bow_cooldown)
	var ultimate := player.get_node_or_null(^"CharmUltimate") as CharmUltimate
	if ultimate:
		ultimate.charge_changed.connect(_on_ultimate_charge)
		_ultimate_equipped = ultimate.is_equipped()
	_can_interact = player.interactor.current != null


func _disconnect_player() -> void:
	var player := _player as Player
	if not is_instance_valid(player):
		return
	if player.interactor.focus_changed.is_connected(_on_focus_changed):
		player.interactor.focus_changed.disconnect(_on_focus_changed)
	if player.skill_cooldown_started.is_connected(_on_skill_cooldown):
		player.skill_cooldown_started.disconnect(_on_skill_cooldown)
	if player.bow_cooldown_started.is_connected(_on_bow_cooldown):
		player.bow_cooldown_started.disconnect(_on_bow_cooldown)
	var ultimate := player.get_node_or_null(^"CharmUltimate") as CharmUltimate
	if ultimate and ultimate.charge_changed.is_connected(_on_ultimate_charge):
		ultimate.charge_changed.disconnect(_on_ultimate_charge)


func _on_focus_changed(target: InteractableComponent) -> void:
	_can_interact = target != null
	_refresh_buttons()


func _on_ultimate_charge(_current: int, _maximum: int, equipped: bool) -> void:
	if _ultimate_equipped != equipped:
		_ultimate_equipped = equipped
		_refresh_buttons()


func _on_ability_unlocked(_ability: AbilityData) -> void:
	_refresh_buttons()


func _on_weapon_changed(_weapon: WeaponData) -> void:
	_refresh_buttons()


func _on_skill_cooldown(skill_id: StringName, duration: float) -> void:
	for ability in GameState.get_abilities():
		var skill := ability as SkillData
		if skill and skill.id == skill_id:
			var button := get_button(skill.input_action)
			if button:
				button.start_cooldown(duration)
			return


func _on_bow_cooldown(duration: float) -> void:
	var button := get_button(&"aim")
	if button:
		button.start_cooldown(duration)


## Báo lúc game vừa dừng. Lớp cảm ứng chạy cả khi dừng nên tự nó không nhận NOTIFICATION_PAUSED
class PauseWatch extends Node:
	signal paused

	func _init() -> void:
		process_mode = Node.PROCESS_MODE_PAUSABLE

	func _notification(what: int) -> void:
		if what == NOTIFICATION_PAUSED:
			paused.emit()
