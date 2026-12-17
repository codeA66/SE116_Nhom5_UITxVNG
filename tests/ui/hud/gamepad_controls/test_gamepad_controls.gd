extends Node
## Unit test cho hệ thống điều khiển tay cầm (GamepadControls, GamepadGlyphs, Settings, HUD prompts).
## Bắn sự kiện thật qua Input.parse_input_event(), kiểm tra trạng thái thật và lưu/đọc Settings cô lập.
##
## ===== USE CASE =====
## UC1  Khởi động mặc định (chưa dùng tay cầm): không ở chế độ tay cầm, không chạy _process / _physics_process.
## UC2  Chuyển chế độ thiết bị: nhiễu stick nhỏ dưới deadzone không bật chế độ tay cầm; bấm nút / đẩy stick vượt
##      ngưỡng thì bật chế độ tay cầm; chuột rung nhẹ giữ nguyên, chuột di chuyển thật hoặc bấm phím thì về bàn phím;
##      chạm màn hình chuyển sang cảm ứng và ngược lại.
## UC3  Di chuyển Left Stick chuẩn hoá hướng chéo <= 1; bật/tắt di chuyển bằng D-Pad (tắt thì D-Pad không di
##      chuyển nhân vật nhưng vẫn điều hướng menu ui_*).
## UC4  Ngắm kiểu twin_stick qua AimCursor: chỉ Right Stick xoay/đặt điểm ngắm; trong vùng chết hoặc chỉ đẩy Left Stick trả ZERO / fallback.
## UC5  Rung tay cầm (Rumble): tắt rung khi đánh thường; chỉ rung khi cutscene có cảnh rung (controls_enabled == false)
##      hoặc Player bị trúng đòn (hurt_received); gamepad_rumble = 0 thì tắt rung; đổi về bàn phím dừng rung ngay.
## UC6  Settings lưu/đọc/tương thích ngược file cũ; rebind và swap riêng cho tay cầm không đụng phím bàn phím;
##      reset riêng tay cầm; xử lý giá trị lệch / cực đoan.
## UC7  GamepadGlyphs & hiển thị UI: Xbox / PlayStation; Settings.get_display_event, TutorialData, InteractionPrompt,
##      SkillCluster/SkillSlot, SpecialChargeRing, InventoryMenu/PageTabs, TutorialPopup tự cập nhật khi đổi chế độ.
## UC8  Đứng yên ở chế độ tay cầm: không bật _process / _physics_process.
##
## ===== TEST CASE =====
## T1 UC1  is_gamepad_mode() == false, not is_processing(), not is_physics_processing().
## T2 UC2  stick 0.10 không bật; JOY_BUTTON_A bật và phát mode_changed(true); chuột relative (1,0) giữ nguyên;
##         chuột relative (20,0) tắt và phát mode_changed(false); KEY_W tắt; touch <-> gamepad chuyển qua lại đúng.
## T3 UC3  Left Stick (1,1) -> vector length <= 1.0001; D-Pad bật -> move_right > 0.5; D-Pad tắt -> move_right == 0
##         nhưng ui_right vẫn bấm được.
## T4 UC4  Right Stick (1,0) -> aim_dir.x > 0.9, ground_point cách đúng tầm +- 0.05; (0.05,0) -> ZERO.
## T5 UC5  screen_shake=0 & gamepad_rumble=1 -> add_trauma(0.6) tạo rung > 0; gamepad_rumble=0 -> == 0;
##         về bàn phím -> dừng rung ngay.
## T6 UC6  save/load giữ joypad + key/mouse; file cũ thiếu joypad vẫn giữ mặc định; rebind_gamepad swap Y <-> X
##         không mất chuột/phím attack; reset_gamepad_bindings trả về mặc định; clamp -5 -> 0, 99 -> 1, aim_mode sai -> twin_stick.
## T7 UC7  GamepadGlyphs Xbox/PS; các UI prompt đổi giữa nút tay cầm và phím bàn phím theo mode_changed.
## T8 UC8  sau khi thả stick & hết rung ở gamepad mode: không chạy _process / _physics_process.

const SETTINGS_PATH := "user://test_gamepad_controls_settings.cfg"
const PROMPT_SCENE := preload("res://ui/hud/prompt/interaction_prompt.tscn")
const CLUSTER_SCENE := preload("res://ui/hud/skills/skill_cluster.tscn")
const RING_SCENE := preload("res://ui/hud/energy/special/special_charge_ring.tscn")
const INVENTORY_SCENE := preload("res://ui/menus/inventory/inventory_menu.tscn")
const POPUP_SCENE := preload("res://ui/hud/tutorials/tutorial_popup.tscn")
const TUT_DASH := preload("res://resources/tutorials/data/tut_dash.tres")
const TUT_MOVEMENT := preload("res://resources/tutorials/data/tut_movement.tres")
const SETTINGS_PANEL_SCENE := preload("res://ui/menus/settings/settings_panel.tscn")
const PLAYER_SCENE := preload("res://entities/player/player.tscn")

var _fails: int = 0
var _mode_events: Array[bool] = []
var _mouse_pos: Vector2 = Vector2(640, 360)


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	Settings.use_config_path(SETTINGS_PATH)
	GamepadControls.mode_changed.connect(func(on: bool) -> void: _mode_events.append(on))
	await _t1_default_idle()
	await _t2_mode_switching()
	await _t3_left_stick_and_dpad()
	await _t4_twin_stick_aim()
	await _t5_rumble()
	await _t6_settings_rebind_and_edges()
	await _t7_glyphs_and_ui()
	await _t8_idle_processing()
	await _t9_ui_accept_cancel_and_settings_panel()
	await _release_all_inputs()
	var abs_path := ProjectSettings.globalize_path(SETTINGS_PATH)
	if FileAccess.file_exists(SETTINGS_PATH):
		DirAccess.remove_absolute(abs_path)
	Settings.use_config_path(Settings.DEFAULT_PATH)
	print("RESULT fails=%d" % _fails)
	get_tree().quit(1 if _fails > 0 else 0)


func _t1_default_idle() -> void:
	await _frames(2)
	_check(not GamepadControls.is_gamepad_mode(), "T1 mặc định: chưa ở chế độ tay cầm")
	_check(not GamepadControls.is_processing() and not GamepadControls.is_physics_processing(),
			"T1 mặc định: không xử lý mỗi frame")


func _t2_mode_switching() -> void:
	_mode_events.clear()
	# Đặt vị trí chuột ban đầu trước khi vào chế độ tay cầm để lần rung nhẹ không bị tính nhảy từ (0, 0)
	await _mouse_motion(Vector2.ZERO)
	await _joy_axis(JOY_AXIS_LEFT_X, 0.10)
	_check(not GamepadControls.is_gamepad_mode(), "T2 nhiễu stick 0.10: không bật chế độ tay cầm")
	await _joy_axis(JOY_AXIS_LEFT_X, 0.0)

	await _joy_button(JOY_BUTTON_A, true)
	await _joy_button(JOY_BUTTON_A, false)
	_check(GamepadControls.is_gamepad_mode(), "T2 bấm nút A: bật chế độ tay cầm")
	_check(_mode_events == [true], "T2 phát mode_changed(true) (%s)" % [_mode_events])

	# Chuột rung nhẹ không thoát chế độ tay cầm
	await _mouse_motion(Vector2(1.0, 0.0))
	_check(GamepadControls.is_gamepad_mode(), "T2 chuột rung nhẹ (1, 0): giữ nguyên chế độ tay cầm")

	# Chuột di chuyển thật thoát chế độ tay cầm
	await _mouse_motion(Vector2(20.0, 0.0))
	_check(not GamepadControls.is_gamepad_mode(), "T2 chuột di chuyển thật (20, 0): về chế độ bàn phím")
	_check(_mode_events == [true, false], "T2 phát mode_changed(false) (%s)" % [_mode_events])

	# Đẩy stick vượt ngưỡng bật lại, rồi nhấn phím bàn phím tắt
	await _joy_axis(JOY_AXIS_LEFT_X, 0.6)
	await _joy_axis(JOY_AXIS_LEFT_X, 0.0)
	_check(GamepadControls.is_gamepad_mode(), "T2 đẩy stick 0.6: bật lại chế độ tay cầm")
	await _key(KEY_W, true)
	await _key(KEY_W, false)
	_check(not GamepadControls.is_gamepad_mode(), "T2 bấm phím W: về chế độ bàn phím")

	# Chuyển qua lại giữa cảm ứng và tay cầm
	await _touch(0, Vector2(400, 300), true)
	await _touch(0, Vector2(400, 300), false)
	_check(TouchControls.is_touch_mode() and not GamepadControls.is_gamepad_mode(), "T2 chạm màn hình: bật cảm ứng")
	await _joy_button(JOY_BUTTON_B, true)
	await _joy_button(JOY_BUTTON_B, false)
	_check(GamepadControls.is_gamepad_mode() and not TouchControls.is_touch_mode(),
			"T2 bấm tay cầm khi đang cảm ứng: tắt cảm ứng, bật tay cầm")
	await _touch(1, Vector2(400, 300), true)
	await _touch(1, Vector2(400, 300), false)
	_check(TouchControls.is_touch_mode() and not GamepadControls.is_gamepad_mode(),
			"T2 chạm màn hình khi đang tay cầm: tắt tay cầm, bật cảm ứng")
	# Trả về bàn phím
	await _key(KEY_W, true)
	await _key(KEY_W, false)
	TouchControls.force_touch_mode(false)


func _t3_left_stick_and_dpad() -> void:
	await _joy_axis(JOY_AXIS_LEFT_X, 1.0)
	await _joy_axis(JOY_AXIS_LEFT_Y, 1.0)
	var diag := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	_check(diag.length() <= 1.0001 and diag.length() > 0.9,
			"T3 Left Stick chéo chuẩn hoá <= 1 (có %.4f)" % diag.length())
	await _joy_axis(JOY_AXIS_LEFT_X, 0.0)
	await _joy_axis(JOY_AXIS_LEFT_Y, 0.0)

	Settings.set_value(&"gamepad_dpad_move", true)
	await _joy_button(JOY_BUTTON_DPAD_RIGHT, true)
	_check(Input.get_action_strength(&"move_right") > 0.5, "T3 D-Pad bật: bấm D-Pad phải có move_right > 0.5")
	await _joy_button(JOY_BUTTON_DPAD_RIGHT, false)
	_check(is_zero_approx(Input.get_action_strength(&"move_right")), "T3 thả D-Pad phải: move_right == 0")

	Settings.set_value(&"gamepad_dpad_move", false)
	await _joy_button(JOY_BUTTON_DPAD_RIGHT, true)
	_check(is_zero_approx(Input.get_action_strength(&"move_right")),
			"T3 D-Pad tắt: bấm D-Pad phải không tạo move_right")
	_check(Input.is_action_pressed(&"ui_right"), "T3 D-Pad tắt: ui_right vẫn hoạt động cho menu")
	await _joy_button(JOY_BUTTON_DPAD_RIGHT, false)
	Settings.set_value(&"gamepad_dpad_move", true)


func _t4_twin_stick_aim() -> void:
	Settings.set_value(&"gamepad_aim_mode", "twin_stick")
	var camera := Camera3D.new()
	add_child(camera)
	camera.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-50.0)), Vector3(0, 29.11, 24.43))
	camera.make_current()
	await _frames(1)

	await _joy_axis(JOY_AXIS_RIGHT_X, 1.0)
	await _joy_axis(JOY_AXIS_RIGHT_Y, 0.0)
	var aim_dir := GamepadControls.get_aim_direction()
	_check(aim_dir.x > 0.9, "T4 Right Stick phải: hướng ngắm về +X (có %s)" % aim_dir)
	var point := GamepadControls.get_aim_ground_point(Vector3.ZERO, Vector3.FORWARD, 8.0)
	_check(point.is_finite() and absf(point.length() - 8.0) < 0.05 and point.x > 7.0,
			"T4 điểm ngắm Right Stick cách đúng tầm 8m (có %s)" % point)

	await _joy_axis(JOY_AXIS_RIGHT_X, 0.05)
	_check(GamepadControls.get_aim_direction().is_zero_approx(), "T4 Right Stick trong deadzone 0.05: hướng ngắm ZERO")
	await _joy_axis(JOY_AXIS_RIGHT_X, 0.0)

	# Đẩy Left Stick mạnh KHÔNG được làm lệch hướng ngắm hay điểm ngắm
	await _joy_axis(JOY_AXIS_LEFT_X, -1.0)
	_check(GamepadControls.get_aim_direction().is_zero_approx(),
			"T4 chỉ đẩy Left Stick: get_aim_direction() vẫn ZERO (không xoay bằng cần trái)")
	var fallback_pt := GamepadControls.get_aim_ground_point(Vector3.ZERO, Vector3.FORWARD, 8.0)
	_check(fallback_pt.z < -4.0 and is_zero_approx(fallback_pt.x),
			"T4 chỉ đẩy Left Stick: get_aim_ground_point() dùng fallback phía trước, không lệch trái (%s)" % fallback_pt)
	await _joy_axis(JOY_AXIS_LEFT_X, 0.0)
	camera.queue_free()


func _t5_rumble() -> void:
	SaveManager.use_storage_dir("user://test_gamepad_controls_save")
	GameState.replace_progress(PlayerProgress.new())
	var player := PLAYER_SCENE.instantiate() as Player
	add_child(player)
	await _frames(4)

	await _joy_button(JOY_BUTTON_A, true)
	await _joy_button(JOY_BUTTON_A, false)
	Settings.set_value(&"screen_shake", 0.0)
	Settings.set_value(&"gamepad_rumble", 1.0)

	# Đang điều khiển đánh nhau bình thường (controls_enabled == true): ScreenShake KHÔNG làm rung tay cầm
	player.set_controls_enabled(true)
	ScreenShake.add_trauma(0.7)
	_check(not GamepadControls.is_rumbling(), "T5 khi đánh thường (controls_enabled=true): ScreenShake không rung tay cầm")

	# Cutscene (controls_enabled == false): ScreenShake CÓ rung tay cầm (kể cả khi screen_shake == 0)
	player.set_controls_enabled(false)
	ScreenShake.add_trauma(0.6)
	_check(GamepadControls.is_rumbling() and GamepadControls.get_last_rumble_strength() > 0.0,
			"T5 cutscene (controls_enabled=false, screen_shake=0): tay cầm rung (%.2f)" % GamepadControls.get_last_rumble_strength())
	player.set_controls_enabled(true)

	# Chuyển về bàn phím khi đang rung phải dừng rung ngay
	await _key(KEY_W, true)
	await _key(KEY_W, false)
	_check(not GamepadControls.is_rumbling(), "T5 đổi về bàn phím khi đang rung: dừng rung ngay")

	# Player bị trúng đòn (hurt_received) khi controls_enabled == true: CÓ rung tay cầm
	await _joy_button(JOY_BUTTON_A, true)
	await _joy_button(JOY_BUTTON_A, false)
	player.hurt_received.emit(null, 1)
	_check(GamepadControls.is_rumbling() and GamepadControls.get_last_rumble_strength() > 0.0,
			"T5 Player bị trúng đòn: tay cầm rung (%.2f)" % GamepadControls.get_last_rumble_strength())
	GamepadControls.stop_rumble()

	# Tắt rung trong cài đặt -> cả cutscene lẫn trúng đòn đều không rung
	Settings.set_value(&"gamepad_rumble", 0.0)
	player.set_controls_enabled(false)
	ScreenShake.add_trauma(0.8)
	_check(not GamepadControls.is_rumbling(), "T5 gamepad_rumble=0 (cutscene): không rung")
	player.set_controls_enabled(true)
	player.hurt_received.emit(null, 1)
	_check(not GamepadControls.is_rumbling(), "T5 gamepad_rumble=0 (trúng đòn): không rung")

	player.queue_free()
	await _frames(2)
	Settings.set_value(&"screen_shake", 1.0)
	Settings.set_value(&"gamepad_rumble", 1.0)


func _t6_settings_rebind_and_edges() -> void:
	# Lưu và đọc lại giữ nguyên event tay cầm + bàn phím/chuột
	Settings.save_settings()
	Settings.load_settings()
	_check(_has_joy_event(&"attack"), "T6 save/load giữ event tay cầm của attack")
	_check(_has_joy_event(&"aim"), "T6 save/load giữ trigger tay cầm của aim")
	_check(_has_mouse_event(&"attack"), "T6 save/load giữ event chuột của attack")

	# Tương thích ngược file settings.cfg cũ (chỉ lưu type=key/mouse, thiếu joypad)
	var old_cfg := ConfigFile.new()
	old_cfg.load(SETTINGS_PATH)
	old_cfg.set_value("controls", "attack", [{"type": "key", "code": KEY_K}])
	old_cfg.save(SETTINGS_PATH)
	Settings.load_settings()
	_check(_has_joy_event(&"attack"), "T6 file cũ không có joypad: vẫn giữ nút tay cầm mặc định của attack")
	var kb_attack := Settings.get_primary_event(&"attack") as InputEventKey
	_check(kb_attack != null and kb_attack.physical_keycode == KEY_K, "T6 file cũ: vẫn đọc phím K của attack")
	Settings.reset_bindings()

	# Rebind tay cầm (swap X <-> Y giữa attack và charm_ultimate) không đụng bàn phím/chuột
	var new_y := InputEventJoypadButton.new()
	new_y.button_index = JOY_BUTTON_Y
	var swapped := Settings.rebind_gamepad(&"attack", new_y)
	_check(swapped == &"charm_ultimate", "T6 rebind_gamepad attack -> Y: đổi chỗ với charm_ultimate (có %s)" % swapped)
	var attack_pad := Settings.get_primary_gamepad_event(&"attack") as InputEventJoypadButton
	var ult_pad := Settings.get_primary_gamepad_event(&"charm_ultimate") as InputEventJoypadButton
	_check(attack_pad != null and attack_pad.button_index == JOY_BUTTON_Y, "T6 attack tay cầm là Y")
	_check(ult_pad != null and ult_pad.button_index == JOY_BUTTON_X, "T6 charm_ultimate tay cầm đổi thành X")
	_check(_has_mouse_event(&"attack"), "T6 rebind_gamepad không làm mất chuột trái của attack")

	# Đổi phím bàn phím trước khi reset_gamepad_bindings để kiểm chứng độc lập
	var key_u := InputEventKey.new()
	key_u.physical_keycode = KEY_U
	Settings.rebind(&"dash", key_u)
	Settings.reset_gamepad_bindings()
	attack_pad = Settings.get_primary_gamepad_event(&"attack") as InputEventJoypadButton
	_check(attack_pad != null and attack_pad.button_index == JOY_BUTTON_X, "T6 reset_gamepad_bindings trả attack về X")
	var dash_kb := Settings.get_primary_event(&"dash") as InputEventKey
	_check(dash_kb != null and dash_kb.physical_keycode == KEY_U, "T6 reset_gamepad_bindings giữ nguyên phím bàn phím đã đổi")
	Settings.reset_bindings()

	# Giá trị cực đoan / sai kiểu
	Settings.set_value(&"gamepad_rumble", -5.0)
	_check(is_zero_approx(float(Settings.get_value(&"gamepad_rumble"))), "T6 rumble -5.0 bị kẹp về 0.0")
	Settings.set_value(&"gamepad_rumble", 99.0)
	_check(is_equal_approx(float(Settings.get_value(&"gamepad_rumble")), 1.0), "T6 rumble 99.0 bị kẹp về 1.0")
	Settings.set_value(&"gamepad_aim_mode", "invalid_mode")
	_check(Settings.get_value(&"gamepad_aim_mode") == "twin_stick", "T6 aim_mode không hợp lệ về mặc định twin_stick")


func _t7_glyphs_and_ui() -> void:
	var btn_a := InputEventJoypadButton.new()
	btn_a.button_index = JOY_BUTTON_A
	var btn_x := InputEventJoypadButton.new()
	btn_x.button_index = JOY_BUTTON_X
	var btn_lb := InputEventJoypadButton.new()
	btn_lb.button_index = JOY_BUTTON_LEFT_SHOULDER
	var trig_l := InputEventJoypadMotion.new()
	trig_l.axis = JOY_AXIS_TRIGGER_LEFT
	trig_l.axis_value = 1.0

	_check(GamepadGlyphs.describe(btn_a, GamepadGlyphs.Family.XBOX) == "A", "T7 Xbox A")
	_check(GamepadGlyphs.describe(btn_x, GamepadGlyphs.Family.XBOX) == "X", "T7 Xbox X")
	_check(GamepadGlyphs.describe(btn_lb, GamepadGlyphs.Family.XBOX) == "LB", "T7 Xbox LB")
	_check(GamepadGlyphs.describe(trig_l, GamepadGlyphs.Family.XBOX) == "LT", "T7 Xbox LT")
	_check(GamepadGlyphs.describe(btn_a, GamepadGlyphs.Family.PLAYSTATION) == "✕", "T7 PS Cross")
	_check(GamepadGlyphs.describe(btn_x, GamepadGlyphs.Family.PLAYSTATION) == "□", "T7 PS Square")
	_check(GamepadGlyphs.describe(btn_lb, GamepadGlyphs.Family.PLAYSTATION) == "L1", "T7 PS L1")
	_check(GamepadGlyphs.describe(trig_l, GamepadGlyphs.Family.PLAYSTATION) == "L2", "T7 PS L2")

	# Chuyển sang chế độ tay cầm (Xbox) và kiểm tra UI tự cập nhật
	GamepadControls.set_family_override(GamepadGlyphs.Family.XBOX)
	await _joy_button(JOY_BUTTON_A, true)
	await _joy_button(JOY_BUTTON_A, false)

	_check(Settings.get_display_event(&"interact") is InputEventJoypadButton, "T7 get_display_event trả nút tay cầm")
	_check(TutorialData.get_action_key_name(&"dash") == "B", "T7 TutorialData đọc nút tay cầm B cho dash")

	var prompt := PROMPT_SCENE.instantiate() as InteractionPrompt
	add_child(prompt)
	var cluster := CLUSTER_SCENE.instantiate() as SkillCluster
	add_child(cluster)
	var ring := RING_SCENE.instantiate()
	add_child(ring)
	var inv := INVENTORY_SCENE.instantiate() as InventoryMenu
	add_child(inv)
	var popup := POPUP_SCENE.instantiate() as TutorialPopup
	add_child(popup)
	await _frames(2)

	var prompt_key := (prompt.get_node(^"%KeyLabel") as Label).text
	_check(prompt_key == "A", "T7 InteractionPrompt ở chế độ tay cầm hiện A (có %s)" % prompt_key)

	var skill_slot := cluster.get_node(^"SkillSlot") as SkillSlot
	_check(skill_slot.get(&"_key_label") == "LB", "T7 SkillSlot Gió hiện LB (có %s)" % skill_slot.get(&"_key_label"))
	var bow_slot := cluster.get_node(^"BowSlot") as SkillSlot
	_check(bow_slot.get(&"_key_label") == "LT" and bow_slot.get(&"_mouse_button") == MOUSE_BUTTON_NONE,
			"T7 BowSlot ở tay cầm hiện LT không hiện icon chuột (có %s)" % bow_slot.get(&"_key_label"))

	var ring_key := ring.get_node(^"Key") as KeyGlyph
	_check(ring_key.text == "Y", "T7 SpecialChargeRing hiện Y (có %s)" % ring_key.text)

	var prev_key := inv.get_node(^"Header/Tabs/Previous/Key") as KeyGlyph
	var next_key := inv.get_node(^"Header/Tabs/Next/Key") as KeyGlyph
	_check(prev_key.text == "LB" and next_key.text == "RB",
			"T7 PageTabs ở tay cầm hiện LB / RB (có %s / %s)" % [prev_key.text, next_key.text])

	popup.show_tutorial(TUT_MOVEMENT)
	var move_glyph := popup.get_first_key_glyph()
	_check(move_glyph != null and move_glyph.get(&"action") == &"move",
			"T7 TutorialPopup bài Di chuyển ở tay cầm hiện icon cần gạt")
	popup.dismiss()
	await _frames(2)

	# Chuyển về bàn phím: toàn bộ UI đổi ngược lại ngay
	await _key(KEY_W, true)
	await _key(KEY_W, false)
	await _frames(2)
	_check((prompt.get_node(^"%KeyLabel") as Label).text == "F", "T7 về bàn phím: InteractionPrompt hiện F")
	_check(skill_slot.get(&"_key_label") == "E", "T7 về bàn phím: SkillSlot Gió hiện E")
	_check(bow_slot.get(&"_mouse_button") == MOUSE_BUTTON_RIGHT, "T7 về bàn phím: BowSlot hiện chuột phải")
	_check(ring_key.text == "R", "T7 về bàn phím: SpecialChargeRing hiện R")
	_check(prev_key.text == "Z" and next_key.text == "C", "T7 về bàn phím: PageTabs hiện Z / C")

	for node: Node in [prompt, cluster, ring, inv, popup]:
		node.queue_free()
	GamepadControls.set_family_override(-1)


func _t8_idle_processing() -> void:
	await _joy_button(JOY_BUTTON_A, true)
	await _joy_button(JOY_BUTTON_A, false)
	await _frames(4)
	_check(GamepadControls.is_gamepad_mode(), "T8 đang ở chế độ tay cầm")
	_check(not GamepadControls.is_processing() and not GamepadControls.is_physics_processing(),
			"T8 đứng yên: GamepadControls không chạy process / physics_process")


func _t9_ui_accept_cancel_and_settings_panel() -> void:
	_check(_has_joy_button(&"ui_accept", JOY_BUTTON_A), "T9 ui_accept có JOY_BUTTON_A")
	_check(_has_joy_button(&"ui_cancel", JOY_BUTTON_B), "T9 ui_cancel có JOY_BUTTON_B")

	var panel := SETTINGS_PANEL_SCENE.instantiate() as SettingsPanel
	panel.custom_minimum_size = Vector2(760, 500)
	add_child(panel)
	await _frames(2)
	panel.focus_default()
	await _frames(2)

	# Đổi tab bằng RB / LB
	for _i in 3:
		await _joy_button(JOY_BUTTON_RIGHT_SHOULDER, true)
		await _joy_button(JOY_BUTTON_RIGHT_SHOULDER, false)
	_check(panel.get_active_tab().text == "Tay cầm",
			"T9 bấm RB 3 lần: sang tab Tay cầm (có %s)" % panel.get_active_tab().text)
	await _joy_button(JOY_BUTTON_LEFT_SHOULDER, true)
	await _joy_button(JOY_BUTTON_LEFT_SHOULDER, false)
	_check(panel.get_active_tab().text == "Điều khiển",
			"T9 bấm LB: lùi về tab Điều khiển (có %s)" % panel.get_active_tab().text)
	await _joy_button(JOY_BUTTON_RIGHT_SHOULDER, true)
	await _joy_button(JOY_BUTTON_RIGHT_SHOULDER, false)

	# Tìm dòng ToggleRow (gamepad_dpad_move) và KeybindRow đầu tiên trong tab Tay cầm
	var dpad_toggle: ToggleRow = null
	var first_keybind: KeybindRow = null
	for row: Node in panel.find_children("*", "SettingRow", true, false):
		if row is ToggleRow and (row as ToggleRow).key == &"gamepad_dpad_move":
			dpad_toggle = row as ToggleRow
		elif row is KeybindRow and (row as KeybindRow).gamepad_mode and first_keybind == null:
			first_keybind = row as KeybindRow

	_check(dpad_toggle != null and first_keybind != null, "T9 tìm thấy dòng D-Pad và dòng rebind tay cầm")
	if dpad_toggle:
		dpad_toggle.get_focus_control().grab_focus()
		await _frames(2)
		var before := bool(Settings.get_value(&"gamepad_dpad_move"))
		await _joy_button(JOY_BUTTON_A, true)
		await _joy_button(JOY_BUTTON_A, false)
		var after := bool(Settings.get_value(&"gamepad_dpad_move"))
		_check(after != before, "T9 bấm A lên ToggleRow D-Pad: đổi giá trị (%s -> %s)" % [before, after])
		await _joy_button(JOY_BUTTON_A, true)
		await _joy_button(JOY_BUTTON_A, false)

	if first_keybind:
		first_keybind.get_focus_control().grab_focus()
		await _frames(2)
		await _joy_button(JOY_BUTTON_A, true)
		await _joy_button(JOY_BUTTON_A, false)
		_check(panel.is_listening(), "T9 bấm A lên KeybindRow: vào trạng thái chờ nút mới")
		await _joy_button(JOY_BUTTON_START, true)
		await _joy_button(JOY_BUTTON_START, false)
		_check(not panel.is_listening(), "T9 bấm Start khi đang chờ nút: huỷ chờ")

	await _joy_button(JOY_BUTTON_B, true)
	_check(Input.is_action_pressed(&"ui_cancel"), "T9 bấm B kích hoạt ui_cancel")
	await _joy_button(JOY_BUTTON_B, false)
	panel.queue_free()


func _has_joy_button(action: StringName, button: JoyButton) -> bool:
	for event: InputEvent in InputMap.action_get_events(action):
		var btn := event as InputEventJoypadButton
		if btn and btn.button_index == button:
			return true
	return false


# ---------- tiện ích ----------

func _has_joy_event(action: StringName) -> bool:
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventJoypadButton or event is InputEventJoypadMotion:
			return true
	return false


func _has_mouse_event(action: StringName) -> bool:
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventMouseButton:
			return true
	return false


func _joy_button(button: JoyButton, pressed: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.device = 0
	event.button_index = button
	event.pressed = pressed
	await _send(event)


func _joy_axis(axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = 0
	event.axis = axis
	event.axis_value = value
	await _send(event)


func _key(keycode: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = keycode
	event.pressed = pressed
	await _send(event)


func _mouse_motion(relative: Vector2) -> void:
	_mouse_pos += relative
	var xf := get_viewport().get_final_transform()
	var event := InputEventMouseMotion.new()
	event.device = 0
	event.position = xf * _mouse_pos
	event.relative = xf.basis_xform(relative)
	await _send(event)


func _touch(index: int, pos: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = get_viewport().get_final_transform() * pos
	event.pressed = pressed
	await _send(event)


func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await _frames(2)


func _release_all_inputs() -> void:
	await _key(KEY_W, false)
	for axis: JoyAxis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y, JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
		await _joy_axis(axis, 0.0)


func _frames(count: int) -> void:
	for _i in count:
		await get_tree().physics_frame


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  PASS ", label)
	else:
		_fails += 1
		print("  FAIL ", label)
