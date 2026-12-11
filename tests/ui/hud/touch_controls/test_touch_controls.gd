extends Node
## Test lớp điều khiển cảm ứng (autoload TouchControls) và AimCursor. Bắn sự kiện chạm thật (Input.parse_input_event),
## đếm action thật trong Input. Chạy: mở test_touch_controls.tscn rồi F6, hoặc headless.
## Không đụng cài đặt thật: Settings đổi sang file test, xong trả lại.
##
## ===== USE CASE =====
## UC1  Máy tính (chưa chạm lần nào): không ở chế độ cảm ứng, không tạo nút nào, lớp ẩn, không xử lý mỗi frame.
## UC2  Chạm màn hình lần đầu -> chế độ cảm ứng: tạo nút một lần; action chiến đấu bị gỡ phím chuột (chạm giả không
##      thành đánh); Settings ghi file vẫn còn phím chuột.
## UC3  Chuột giả (do chạm tạo, device = DEVICE_ID_EMULATION) không đổi chế độ; chuột "thật" ngay sau cú chạm (trình
##      duyệt điện thoại tự phát) cũng không; chuột thật sau mouse_return_delay đổi về máy tính, trả lại phím chuột, ẩn lớp.
## UC4  Cần điều khiển: kéo nửa bán kính sang phải -> lực phải ~0.5; kéo quá -> 1; kéo chéo không quá 1; thả -> 0.
## UC5  Nhiều ngón: đang giữ cần điều khiển vẫn bấm Đánh được; Đánh chỉ nhận một lần bấm.
## UC6  Nút chạm (Đánh): một lần just_pressed, vài frame sau đã nhả.
## UC7  Nút ngắm kiểu Liên Quân (Gió): chạm -> đang ngắm, chưa bấm action; kéo phải hết cỡ -> lệch (1, 0);
##      thả -> action bấm một lần, điểm ngắm còn giữ ngay sau khi thả; sau aim_latch_time thì hết ngắm.
## UC8  Kéo vào ô Huỷ rồi thả -> không bấm action, hết ngắm, báo aim_cancelled.
## UC9  Nút giữ (Cung): chạm -> action bấm ngay; thả sớm -> vẫn giữ tới min_hold_time rồi mới nhả; kéo -> có hướng.
## UC10 AimCursor: lệch (1, 0) trên màn hình -> điểm dưới đất về phía phải camera, cách đúng tầm; lệch lên -> phía trước
##      camera; lệch nhỏ hơn vùng chết -> theo hướng dự phòng, cách tap_distance_ratio * tầm.
## UC11 Lớp đang ẩn (menu che) -> chạm không bấm gì.
## UC12 Đứng yên ở chế độ cảm ứng: lớp không xử lý mỗi frame.
## UC13 Menu che màn mở (túi đồ): chỉ còn nút show_in_menu (Túi đồ), cần điều khiển tắt; chạm Đánh không bấm gì;
##      đóng menu thì nút hiện lại.
##
## ===== TEST CASE =====
## T1 UC1  is_touch_mode() == false, get_widget_count() == 0, visible == false, không process / physics_process.
## T2 UC2  chạm (640, 200) -> is_touch_mode(); số nút = số mục bố cục + cần điều khiển; attack không còn phím chuột;
##         file cài đặt test có phím chuột của attack.
## T3 UC3  chuột giả di chuyển -> vẫn cảm ứng; chuột device 0 ngay sau chạm -> vẫn cảm ứng; chờ mouse_return_delay rồi
##         chuột device 0 -> máy tính, attack có lại phím chuột, lớp ẩn.
## T4 UC4  lực move_right 0.45..0.55 / 1.0; độ dài get_vector chéo <= 1.0001; thả -> 0.
## T5 UC5+UC6  giữ cần + chạm Đánh -> attack just_pressed đúng 1 lần, move_right vẫn > 0; 4 frame sau attack đã nhả.
## T6 UC7  lệch (1, 0) +- 0.05; skill just_pressed 1 lần; còn ngắm ngay sau thả; hết ngắm sau latch.
## T7 UC8  skill không bấm lần nào; has_aim() == false; aim_cancelled(&"skill") đúng 1 lần.
## T8 UC9  aim bấm ngay; thả sớm vẫn giữ; nhả sau min_hold_time.
## T9 UC10 hướng phải: x > 0.9; hướng trước: z < -0.9 (camera nhìn về -Z); khoảng cách = tầm +- 0.05; vùng chết -> dự phòng.
## T10 UC11 ẩn lớp rồi chạm Đánh -> attack 0 lần.
## T11 UC12 sau các thao tác, đứng yên: không process / physics_process (trừ lúc ngắm / hồi chiêu).
## T12 UC13 push_menu -> Túi đồ hiện, Đánh / cần ẩn, attack 0 lần; pop_menu -> Đánh hiện lại.

const SETTINGS_PATH := "user://test_touch_controls_settings.cfg"
const CENTER := Vector2(640, 360)

var _fails: int = 0
var _pressed_counts: Dictionary[StringName, int] = {}
var _watched: Array[StringName] = [&"attack", &"skill", &"aim", &"dash"]
var _cancelled: Array[StringName] = []


func _ready() -> void:
	process_priority = -100
	process_physics_priority = -100
	_run.call_deferred()


func _physics_process(_delta: float) -> void:
	for action in _watched:
		if Input.is_action_just_pressed(action):
			_pressed_counts[action] = _pressed_counts.get(action, 0) + 1


func _run() -> void:
	Settings.use_config_path(SETTINGS_PATH)
	TouchControls.aim_cancelled.connect(func(action: StringName) -> void: _cancelled.append(action))
	await _t1_desktop()
	await _t2_first_touch()
	await _t3_mouse_switch()
	await _touch_at(Vector2(640, 200))
	var dummy := Node3D.new()
	add_child(dummy)
	TouchControls.set_player(dummy)
	await _frames(2)
	await _t4_joystick()
	await _t5_multitouch()
	await _t6_aim_release()
	await _t7_cancel()
	await _t8_hold()
	_t9_aim_cursor()
	await _t10_hidden()
	await _t11_idle()
	await _t12_menu()
	TouchControls.set_player(null)
	await _real_mouse()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_PATH))
	Settings.use_config_path(Settings.DEFAULT_PATH)
	print("RESULT fails=%d" % _fails)
	get_tree().quit(1 if _fails > 0 else 0)


func _t1_desktop() -> void:
	await _frames(2)
	_check(not TouchControls.is_touch_mode(), "T1 máy tính: chưa ở chế độ cảm ứng")
	_check(TouchControls.get_widget_count() == 0, "T1 máy tính: chưa tạo nút nào")
	_check(not TouchControls.visible, "T1 máy tính: lớp ẩn")
	_check(not TouchControls.is_processing() and not TouchControls.is_physics_processing(), "T1 máy tính: không xử lý mỗi frame")


func _t2_first_touch() -> void:
	await _touch_at(Vector2(640, 200))
	_check(TouchControls.is_touch_mode(), "T2 chạm lần đầu: bật chế độ cảm ứng")
	var expected := TouchControls.layout.buttons.size() + 1
	_check(TouchControls.get_widget_count() == expected, "T2 tạo đủ %d nút (có %d)" % [expected, TouchControls.get_widget_count()])
	_check(not _has_mouse_event(&"attack"), "T2 attack không còn phím chuột (chạm giả không thành đánh)")
	Settings.save_settings()
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	var saved: Variant = config.get_value("controls", "attack", [])
	var has_mouse := false
	for item: Variant in saved:
		if item is Dictionary and (item as Dictionary).get("type") == "mouse":
			has_mouse = true
	_check(has_mouse, "T2 file cài đặt vẫn lưu phím chuột của attack")


func _t3_mouse_switch() -> void:
	var fake := InputEventMouseMotion.new()
	fake.device = InputEvent.DEVICE_ID_EMULATION
	fake.position = Vector2(300, 300)
	await _send(fake)
	_check(TouchControls.is_touch_mode(), "T3 chuột giả do chạm: vẫn ở chế độ cảm ứng")
	await _send_real_mouse_now()
	_check(TouchControls.is_touch_mode(), "T3 chuột thật ngay sau chạm (trình duyệt tự phát): vẫn cảm ứng")
	await _real_mouse()
	_check(not TouchControls.is_touch_mode(), "T3 chuột thật: về chế độ máy tính")
	_check(_has_mouse_event(&"attack"), "T3 chuột thật: attack có lại phím chuột")
	_check(not TouchControls.visible, "T3 chuột thật: lớp ẩn")


func _t4_joystick() -> void:
	var stick := TouchControls.get_joystick()
	var radius := TouchControls.layout.joystick_radius
	var start := stick.get_rest_center()
	await _touch(0, start, true)
	await _drag(0, start + Vector2(radius * 0.5, 0))
	var half := Input.get_action_strength(&"move_right")
	_check(half > 0.45 and half < 0.55, "T4 kéo nửa bán kính: lực phải ~0.5 (có %.3f)" % half)
	await _drag(0, start + Vector2(radius * 3.0, 0))
	_check(is_equal_approx(Input.get_action_strength(&"move_right"), 1.0), "T4 kéo quá bán kính: lực = 1")
	await _drag(0, start + Vector2(radius, radius))
	var length := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back").length()
	_check(length <= 1.0001, "T4 kéo chéo: không quá 1 (có %.3f)" % length)
	await _touch(0, start + Vector2(radius, radius), false)
	var after := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	_check(after.is_zero_approx(), "T4 thả: hết lực (có %s)" % after)


func _t5_multitouch() -> void:
	var stick := TouchControls.get_joystick()
	var start := stick.get_rest_center()
	await _touch(0, start, true)
	await _drag(0, start + Vector2(TouchControls.layout.joystick_radius, 0))
	_reset_counts()
	var attack := TouchControls.get_button(&"attack")
	await _touch(1, attack.get_center(), true)
	await _touch(1, attack.get_center(), false)
	await _frames(4)
	_check(_pressed_counts.get(&"attack", 0) == 1, "T5 nhiều ngón: Đánh nhận đúng 1 lần (có %d)" % _pressed_counts.get(&"attack", 0))
	_check(Input.get_action_strength(&"move_right") > 0.5, "T5 nhiều ngón: cần vẫn giữ lực")
	_check(not Input.is_action_pressed(&"attack"), "T5 vài frame sau: Đánh đã nhả")
	await _touch(0, start, false)


func _t6_aim_release() -> void:
	_reset_counts()
	var button := TouchControls.get_button(&"skill")
	var center := button.get_center()
	await _touch(2, center, true)
	_check(TouchControls.has_aim(), "T6 chạm nút Gió: đang ngắm")
	_check(not Input.is_action_pressed(&"skill"), "T6 đang ngắm: chưa bấm action")
	await _drag(2, center + Vector2(TouchControls.layout.aim_drag_radius * 2.0, 0))
	var offset := TouchControls.get_aim_offset()
	_check(offset.distance_to(Vector2(1, 0)) < 0.05, "T6 kéo phải hết cỡ: lệch (1, 0) (có %s)" % offset)
	await _touch(2, center + Vector2(TouchControls.layout.aim_drag_radius * 2.0, 0), false)
	_check(TouchControls.has_aim(), "T6 ngay sau khi thả: còn giữ điểm ngắm")
	await _frames(4)
	_check(_pressed_counts.get(&"skill", 0) == 1, "T6 thả: Gió bấm đúng 1 lần (có %d)" % _pressed_counts.get(&"skill", 0))
	await get_tree().create_timer(TouchControls.layout.aim_latch_time + 0.15).timeout
	_check(not TouchControls.has_aim(), "T6 sau thời gian giữ: hết ngắm")


func _t7_cancel() -> void:
	_reset_counts()
	_cancelled.clear()
	var center := TouchControls.get_button(&"skill").get_center()
	await _touch(3, center, true)
	await _drag(3, center + Vector2(-20, -20))
	var cancel := TouchControls.get_cancel_center()
	await _drag(3, cancel)
	await _touch(3, cancel, false)
	await _frames(4)
	_check(_pressed_counts.get(&"skill", 0) == 0, "T7 thả vào ô Huỷ: không dùng kỹ năng")
	_check(not TouchControls.has_aim(), "T7 thả vào ô Huỷ: hết ngắm")
	_check(_cancelled == [&"skill"], "T7 báo aim_cancelled đúng 1 lần (có %s)" % [_cancelled])


func _t8_hold() -> void:
	var data := _button_data(&"aim")
	var center := TouchControls.get_button(&"aim").get_center()
	await _touch(4, center, true)
	await _frames(2)
	_check(Input.is_action_pressed(&"aim"), "T8 chạm Cung: giữ action ngay")
	await _drag(4, center + Vector2(0, -TouchControls.layout.aim_drag_radius))
	_check(TouchControls.get_aim_offset().distance_to(Vector2(0, -1)) < 0.05, "T8 kéo lên: có hướng")
	await _touch(4, center, false)
	await _frames(1)
	_check(Input.is_action_pressed(&"aim"), "T8 thả sớm: vẫn giữ tới min_hold_time")
	await get_tree().create_timer(data.min_hold_time + 0.15).timeout
	await _frames(1)
	_check(not Input.is_action_pressed(&"aim"), "T8 sau min_hold_time: đã nhả")


func _t9_aim_cursor() -> void:
	var camera := Camera3D.new()
	add_child(camera)
	# Giống camera của player: nghiêng 50 độ, nhìn về -Z
	camera.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-50.0)), Vector3(0, 29.11, 24.43))
	camera.make_current()
	var origin := Vector3.ZERO
	var right := AimCursor.ground_point(camera, origin, Vector2(1, 0), 8.0, Vector3.FORWARD, 0.18, 0.6)
	_check(right.normalized().x > 0.9, "T9 lệch phải: điểm về phía phải (có %s)" % right)
	_check(absf(right.length() - 8.0) < 0.05, "T9 lệch phải hết cỡ: cách đúng tầm (có %.3f)" % right.length())
	var up := AimCursor.ground_point(camera, origin, Vector2(0, -0.5), 8.0, Vector3.FORWARD, 0.18, 0.6)
	_check(up.normalized().z < -0.9, "T9 lệch lên: điểm phía trước camera (có %s)" % up)
	_check(absf(up.length() - 4.0) < 0.05, "T9 lệch nửa cỡ: cách nửa tầm (có %.3f)" % up.length())
	var tap := AimCursor.ground_point(camera, origin, Vector2(0.05, 0), 8.0, Vector3.LEFT, 0.18, 0.6)
	_check(tap.distance_to(Vector3.LEFT * 4.8) < 0.05, "T9 vùng chết: theo hướng dự phòng, 0.6 tầm (có %s)" % tap)
	camera.queue_free()


func _t10_hidden() -> void:
	_reset_counts()
	TouchControls.visible = false
	var center := TouchControls.get_button(&"attack").get_center()
	await _touch(5, center, true)
	await _touch(5, center, false)
	await _frames(4)
	_check(_pressed_counts.get(&"attack", 0) == 0, "T10 lớp ẩn: chạm không bấm gì")
	TouchControls.visible = true


func _t11_idle() -> void:
	await _frames(3)
	_check(not TouchControls.is_processing() and not TouchControls.is_physics_processing(),
			"T11 đứng yên: lớp không xử lý mỗi frame")
	for widget in TouchControls.get_widgets():
		if widget.is_processing() or widget.is_physics_processing():
			_check(false, "T11 đứng yên: %s còn xử lý mỗi frame" % widget.name)


func _t12_menu() -> void:
	var menu := Node.new()
	add_child(menu)
	TouchControls.push_menu(menu)
	var bag := TouchControls.get_button(&"inventory")
	var attack := TouchControls.get_button(&"attack")
	_check(bag.visible, "T12 menu mở: nút Túi đồ vẫn hiện")
	_check(not attack.visible and not TouchControls.get_joystick().visible, "T12 menu mở: Đánh và cần điều khiển ẩn")
	_reset_counts()
	await _touch(6, attack.get_center(), true)
	await _touch(6, attack.get_center(), false)
	await _frames(4)
	_check(_pressed_counts.get(&"attack", 0) == 0, "T12 menu mở: chạm chỗ nút Đánh không bấm gì")
	TouchControls.pop_menu(menu)
	_check(attack.visible and TouchControls.get_joystick().visible, "T12 menu đóng: nút hiện lại")
	menu.queue_free()


# ---------- tiện ích ----------

func _button_data(action: StringName) -> TouchButtonData:
	for data in TouchControls.layout.buttons:
		if data.action == action:
			return data
	return null


func _has_mouse_event(action: StringName) -> bool:
	for event in InputMap.action_get_events(action):
		if event is InputEventMouseButton:
			return true
	return false


func _reset_counts() -> void:
	_pressed_counts.clear()


func _touch_at(position: Vector2) -> void:
	await _touch(9, position, true)
	await _touch(9, position, false)


## Sự kiện chạm thật mang toạ độ cửa sổ; viewport đổi ngược về toạ độ game (1280x720). Cửa sổ headless rất nhỏ
## nên phải đổi toạ độ game sang toạ độ cửa sổ trước khi bắn
func _to_window(position: Vector2) -> Vector2:
	return get_viewport().get_final_transform() * position


func _touch(index: int, position: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = _to_window(position)
	event.pressed = pressed
	await _send(event)


func _drag(index: int, position: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = _to_window(position)
	await _send(event)


func _real_mouse() -> void:
	# Đợi theo giờ thật (lớp cảm ứng đo bằng Time), timer headless chạy theo delta nên có thể nhanh hơn
	var until := Time.get_ticks_msec() + int((TouchControls.layout.mouse_return_delay + 0.1) * 1000.0)
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
	await _send_real_mouse_now()


func _send_real_mouse_now() -> void:
	var event := InputEventMouseMotion.new()
	event.device = 0
	event.position = CENTER
	event.relative = Vector2(4, 0)
	await _send(event)


func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await _frames(1)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  PASS ", label)
	else:
		_fails += 1
		print("  FAIL ", label)
