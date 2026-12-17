extends Node
## Test tích hợp điều khiển tay cầm với Player thật: 2 kiểu ngắm (twin_stick & hold_release),
## AimIndicator, huỷ bằng nút B, kỹ năng giữ sẵn FireRain, kéo cung, soft-lock và Chiêu cuối SkystrikeCast.
##
## ===== USE CASE =====
## UC1  Chế độ twin_stick: bấm nút kỹ năng là tung ngay theo hướng Right Stick.
## UC2  Chế độ hold_release: giữ nút kỹ năng để hiện AimIndicator và chọn hướng bằng Right Stick;
##      thả nút mới tung chiêu theo hướng đó.
## UC3  Chế độ hold_release + Huỷ: đang giữ ngắm rồi bấm B -> huỷ, AimIndicator ẩn, thả nút không tung chiêu,
##      không tốn năng lượng và không tính hồi chiêu.
## UC4  Mưa Hỏa Tiễn (FireRain) kiểu 2 (2 bước): bấm RB -> đặt điểm đầu bằng Right Stick -> bấm RB/A chốt ->
##      xoay hướng đường lửa 360° bằng Right Stick -> bấm RB/A tung; bấm B huỷ không tốn năng lượng và không Dash.
## UC5  Kéo cung (aim = LT): chỉ xoay cung bằng Right Stick (Left Stick không xoay cung), thả sau min_draw_to_shoot thì bắn.
## UC6  Soft-lock tay cầm khi không đẩy Right Stick: dùng gamepad_lock_range / gamepad_lock_angle
##      (cả giá trị cực đoan 0 và 180).
## UC7  Chiêu cuối (CharmUltimate / SkystrikeCast): ở chế độ tay cầm đọc điểm ngắm từ Right Stick, không đọc chuột.
##
## UC8  Mở InventoryMenu ở checkpoint / trong màn chơi -> khoá tương tác, di chuyển, dash, skill, aim trên tay cầm.
## UC9  Minigame ném chuối vào sao (BakaWeapon): khi bật camera nhìn trên xuống vẫn nhận hướng ngắm từ Right Stick,
##      không bị chuột ghi đè.
##
## ===== TEST CASE =====
## T1 UC1  twin_stick: đẩy Right Stick phải + bấm LB -> WindBlast quay mặt sang +X (> 0.9).
## T2 UC2  hold_release: giữ LB -> còn ở Idle, is_aiming() & AimIndicator hiện; đẩy Right Stick trái -> thả LB ->
##         WindBlast quay mặt sang -X (< -0.9), AimIndicator ẩn.
## T3 UC3  hold_release: giữ LB -> bấm B -> aim_cancelled(&"skill") + AimIndicator ẩn; thả LB -> vẫn Idle,
##         energy và cooldown không đổi.
## T4 UC4  nâng cấp Phun lửa -> FireRainData, giữ RB -> vào state FireRainState; thả RB -> phóng mưa.
## T5 UC5  giữ LT + Right Stick xuống -> cung quay về +Z; thả LT -> bắn tên (giảm năng lượng / có bow_cooldown).
## T6 UC6  bù nhìn cách 4.5 m lệch 70 độ -> bấm X quay về bù nhìn; lock_angle=0 không khoá; lock_angle=180 khoá sau lưng.
## T7 UC7  đeo bùa Thiên Kích, nạp đầy, đẩy Right Stick phải + bấm Y -> đáp bằng A về phía +X.
## T8 UC8  đứng cạnh vật tương tác + mở InventoryMenu -> A/LeftStick/LB/B không kích hoạt thế giới ngoài UI.
## T9 UC9  BakaWeapon khi _camera_active == true ở chế độ tay cầm -> bắn theo hướng Right Stick (+X),
##         bỏ qua vị trí chuột (0, 0).

const SETTINGS_PATH := "user://test_gamepad_aim_settings.cfg"
const PLAYER_SCENE: PackedScene = preload("res://entities/player/player.tscn")
const DUMMY_SCENE: PackedScene = preload("res://objects/combat/training_dummy/training_dummy.tscn")
const SWORD: WeaponData = preload("res://resources/combat/weapons/sword.tres")
const BOW: BowData = preload("res://resources/combat/weapons/bow.tres")
const WIND_PATH := "res://abilities/wind_blast/wind_blast.tres"
const FIRE_PATH := "res://abilities/flame_breath/flame_breath.tres"
const CHARM_PATH := "res://resources/player/items/charms/special/timebreak_charm.tres"
const CHARM_ID: StringName = &"skystrike_charm"

var _fails: int = 0
var _player: Player
var _dummy: Node3D
var _cancelled: Array[StringName] = []


func _enter_tree() -> void:
	SaveManager.use_storage_dir("user://test_gamepad_aim_save")


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	Settings.use_config_path(SETTINGS_PATH)
	GamepadControls.aim_cancelled.connect(func(action: StringName) -> void: _cancelled.append(action))
	await _setup_world()
	await _t1_twin_stick_skill()
	await _t2_hold_release_skill()
	await _t3_hold_release_cancel()
	await _t4_fire_rain_no_double_hold()
	await _t5_bow_aim()
	await _t6_gamepad_soft_lock()
	await _t7_charm_ultimate()
	await _t8_inventory_blocks_gameplay_at_checkpoint()
	await _t9_baka_weapon_gamepad_aim()
	await _cleanup()
	print("RESULT fails=%d" % _fails)
	get_tree().quit(1 if _fails > 0 else 0)


func _setup_world() -> void:
	_box(Vector3(0, -0.5, 0), Vector3(80, 1, 80))
	GameState.replace_progress(PlayerProgress.new())
	GameState.add_weapon(SWORD)
	GameState.add_weapon(BOW)
	GameState.set_weapon(SWORD)
	for path: String in [WIND_PATH, FIRE_PATH]:
		GameState.unlock_ability(load(path) as AbilityData)
	_player = PLAYER_SCENE.instantiate() as Player
	add_child(_player)
	_dummy = DUMMY_SCENE.instantiate() as Node3D
	add_child(_dummy)
	_dummy.global_position = Vector3(30, 0, 30)
	await _frames(10)
	# Vào chế độ tay cầm bằng nút A
	await _joy_button(JOY_BUTTON_A, true)
	await _joy_button(JOY_BUTTON_A, false)
	await _frames(3)


func _t1_twin_stick_skill() -> void:
	Settings.set_value(&"gamepad_aim_mode", "twin_stick")
	await _joy_axis(JOY_AXIS_RIGHT_X, 1.0)
	await _joy_axis(JOY_AXIS_RIGHT_Y, 0.0)
	await _joy_button(JOY_BUTTON_LEFT_SHOULDER, true)
	await _frames(3)
	_check(_player.state_machine.current_state.name == &"WindBlast",
			"T1 twin_stick: bấm LB vào thẳng WindBlast (có %s)" % _player.state_machine.current_state.name)
	_check(_player.get_facing_direction().x > 0.9,
			"T1 twin_stick: quay về hướng Right Stick +X (có %s)" % _player.get_facing_direction())
	await _joy_button(JOY_BUTTON_LEFT_SHOULDER, false)
	await _joy_axis(JOY_AXIS_RIGHT_X, 0.0)
	await _wait_idle_and_refill()


func _t2_hold_release_skill() -> void:
	Settings.set_value(&"gamepad_aim_mode", "hold_release")
	await _joy_axis(JOY_AXIS_RIGHT_X, 0.0)
	await _joy_axis(JOY_AXIS_RIGHT_Y, 0.0)
	await _joy_button(JOY_BUTTON_LEFT_SHOULDER, true)
	await _frames(3)
	var indicator := _indicator()
	_check(_player.state_machine.current_state.name == PlayerState.IDLE,
			"T2 hold_release: giữ LB chưa tung chiêu (state %s)" % _player.state_machine.current_state.name)
	_check(GamepadControls.is_aiming() and indicator != null and indicator.visible,
			"T2 hold_release: hiện AimIndicator khi đang giữ LB")
	await _joy_axis(JOY_AXIS_RIGHT_X, -1.0)
	await _joy_axis(JOY_AXIS_LEFT_X, 1.0)
	await _frames(2)
	await _joy_button(JOY_BUTTON_LEFT_SHOULDER, false)
	await _frames(4)
	_check(_player.state_machine.current_state.name == &"WindBlast",
			"T2 hold_release: thả LB mới vào WindBlast (có %s)" % _player.state_machine.current_state.name)
	_check(_player.get_facing_direction().x < -0.9,
			"T2 hold_release: chỉ xoay theo Right Stick -X dù Left Stick đang kéo +X (có %s)" % _player.get_facing_direction())
	_check(not GamepadControls.is_aiming() and (indicator == null or not indicator.visible),
			"T2 hold_release: thả xong ẩn AimIndicator")
	await _joy_axis(JOY_AXIS_LEFT_X, 0.0)
	await _joy_axis(JOY_AXIS_RIGHT_X, 0.0)
	await _wait_idle_and_refill()


func _t3_hold_release_cancel() -> void:
	Settings.set_value(&"gamepad_aim_mode", "hold_release")
	_cancelled.clear()
	var energy_before := _player.energy.current
	await _joy_button(JOY_BUTTON_LEFT_SHOULDER, true)
	await _frames(3)
	var indicator := _indicator()
	_check(GamepadControls.is_aiming() and indicator != null and indicator.visible, "T3 đang giữ ngắm trước khi huỷ")
	await _joy_button(JOY_BUTTON_B, true)
	await _joy_button(JOY_BUTTON_B, false)
	await _frames(2)
	_check(not GamepadControls.is_aiming() and (indicator == null or not indicator.visible),
			"T3 bấm B: tắt ngắm và ẩn AimIndicator")
	_check(_cancelled == [&"skill"], "T3 phát aim_cancelled(&\"skill\") (có %s)" % [_cancelled])
	await _joy_button(JOY_BUTTON_LEFT_SHOULDER, false)
	await _frames(4)
	_check(_player.state_machine.current_state.name == PlayerState.IDLE, "T3 thả LB sau khi huỷ: không tung chiêu")
	_check(_player.energy.current == energy_before and _player.can_wind_blast() == false,
			"T3 huỷ không mất năng lượng")
	# Kiểm tra có thể bấm lại bình thường ngay sau huỷ (không kẹt cooldown)
	await _joy_axis(JOY_AXIS_RIGHT_X, 1.0)
	await _joy_button(JOY_BUTTON_LEFT_SHOULDER, true)
	await _joy_button(JOY_BUTTON_LEFT_SHOULDER, false)
	await _frames(3)
	_check(_player.state_machine.current_state.name == &"WindBlast",
			"T3 sau huỷ vẫn bấm dùng lại được ngay (không tính cooldown)")
	await _joy_axis(JOY_AXIS_RIGHT_X, 0.0)
	await _wait_idle_and_refill()


func _t4_fire_rain_no_double_hold() -> void:
	Settings.set_value(&"gamepad_aim_mode", "hold_release")
	var fire := load(FIRE_PATH) as AbilityData
	GameState.grant_ability_level(fire, 2)
	var rain_state := _player.state_machine.get_node(^"FireRain")

	# Bước 1: bấm RB -> vào FireRain ở pha đặt điểm đầu (PLACE_START)
	await _joy_axis(JOY_AXIS_RIGHT_X, 1.0)
	await _joy_axis(JOY_AXIS_RIGHT_Y, 0.0)
	await _joy_button(JOY_BUTTON_RIGHT_SHOULDER, true)
	await _joy_button(JOY_BUTTON_RIGHT_SHOULDER, false)
	await _frames(3)
	_check(_player.state_machine.current_state.name == &"FireRain",
			"T4 FireRain 2 bước: vào thẳng FireRain (có %s)" % _player.state_machine.current_state.name)
	_check(int(rain_state.call(&"get_aim_step")) == 1, "T4 FireRain đang ở bước 1 (PLACE_START)")
	var start_pos := rain_state.call(&"get_line_start") as Vector3
	_check(start_pos.x > _player.global_position.x + 5.0,
			"T4 FireRain bước 1: điểm đầu đặt theo Right Stick +X (có %s)" % start_pos)

	# Bấm RB lần nữa -> chốt điểm đầu, chuyển sang bước 2 (ROTATE_DIRECTION)
	await _joy_button(JOY_BUTTON_RIGHT_SHOULDER, true)
	await _joy_button(JOY_BUTTON_RIGHT_SHOULDER, false)
	await _frames(2)
	_check(int(rain_state.call(&"get_aim_step")) == 2, "T4 FireRain chốt điểm đầu -> bước 2 (ROTATE_DIRECTION)")

	# Xoay Right Stick xuống +Z -> điểm đầu giữ nguyên, hướng đường lửa xoay vuông góc về +Z
	await _joy_axis(JOY_AXIS_RIGHT_X, 0.0)
	await _joy_axis(JOY_AXIS_RIGHT_Y, 1.0)
	await _frames(3)
	var locked_start := rain_state.call(&"get_line_start") as Vector3
	var line_dir := rain_state.call(&"get_line_direction") as Vector3
	_check(locked_start.distance_to(start_pos) < 0.1, "T4 FireRain bước 2: điểm đầu giữ nguyên")
	_check(line_dir.z > 0.9, "T4 FireRain bước 2: xoay đường lửa 90° về +Z bằng Right Stick (có %s)" % line_dir)

	# Bấm A xác nhận tung mưa
	var energy_before := _player.energy.current
	await _joy_button(JOY_BUTTON_A, true)
	await _joy_button(JOY_BUTTON_A, false)
	await _frames(4)
	_check(_player.energy.current < energy_before, "T4 FireRain bấm A bước 2: tung chiêu tốn năng lượng")
	await _joy_axis(JOY_AXIS_RIGHT_Y, 0.0)
	await _wait_idle_and_refill()

	# Thử huỷ bằng B ở bước 1 -> không tốn năng lượng, không Dash nhầm
	energy_before = _player.energy.current
	await _joy_button(JOY_BUTTON_RIGHT_SHOULDER, true)
	await _joy_button(JOY_BUTTON_RIGHT_SHOULDER, false)
	await _frames(3)
	await _joy_button(JOY_BUTTON_B, true)
	await _joy_button(JOY_BUTTON_B, false)
	await _frames(4)
	_check(_player.state_machine.current_state.name == PlayerState.IDLE,
			"T4 FireRain bấm B huỷ: về Idle không Dash (có %s)" % _player.state_machine.current_state.name)
	_check(_player.energy.current == energy_before, "T4 FireRain huỷ không tốn năng lượng")
	await _wait_idle_and_refill()


func _t5_bow_aim() -> void:
	_player.face_instantly(Vector3.FORWARD)
	await _frames(2)
	var energy_before := _player.energy.current
	await _joy_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await _joy_axis(JOY_AXIS_RIGHT_X, 0.0)
	await _joy_axis(JOY_AXIS_RIGHT_Y, 0.0)
	await _joy_axis(JOY_AXIS_LEFT_X, -1.0) # Đẩy cần trái không được xoay cung
	await _frames(6)
	_check(_player.state_machine.current_state.name == PlayerState.BOW_AIM,
			"T5 giữ LT: vào BowAim (có %s)" % _player.state_machine.current_state.name)
	_check(_player.get_bow_aim_direction().z < -0.9,
			"T5 đẩy Left Stick khi Right Stick đứng yên: cung giữ hướng cũ, không xoay theo Left Stick (%s)" % _player.get_bow_aim_direction())
	await _joy_axis(JOY_AXIS_LEFT_X, 0.0)
	await _joy_axis(JOY_AXIS_RIGHT_Y, 1.0) # hướng +Z
	# Đợi đủ thời gian kéo cung tối thiểu
	var wait_sec := BOW.draw_time * BOW.min_draw_to_shoot + 0.12
	var wait_frames := ceili(wait_sec * float(Engine.physics_ticks_per_second))
	await _frames(wait_frames)
	var bow_dir := _player.get_bow_aim_direction()
	_check(bow_dir.z > 0.85, "T5 kéo cung xoay theo Right Stick +Z (có %s)" % bow_dir)
	await _joy_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	await _frames(5)
	_check(_player.energy.current < energy_before, "T5 thả LT: bắn tên tốn năng lượng")
	await _joy_axis(JOY_AXIS_RIGHT_Y, 0.0)
	await _wait_idle_and_refill()


func _t6_gamepad_soft_lock() -> void:
	await _joy_axis(JOY_AXIS_RIGHT_X, 0.0)
	await _joy_axis(JOY_AXIS_RIGHT_Y, 0.0)
	_player.face_instantly(Vector3.FORWARD)
	var forward := _player.get_facing_direction()
	# Đặt bù nhìn cách 4.5 m, lệch 70 độ (ngoài soft_lock_range=4.0/angle=60, trong gamepad_lock_range=5.0/angle=90)
	var target_dir := forward.rotated(Vector3.UP, deg_to_rad(70.0)).normalized()
	_dummy.global_position = _player.global_position + target_dir * 4.5
	await _frames(4)
	_check(_player.find_attack_direction(forward).dot(target_dir) > 0.95,
			"T6 soft-lock tay cầm (4.5m, 70°): tự khoá về bù nhìn")

	await _joy_button(JOY_BUTTON_X, true)
	await _joy_button(JOY_BUTTON_X, false)
	await _frames(5)
	_check(_player.get_facing_direction().dot(target_dir) > 0.9,
			"T6 bấm X không đẩy Right Stick: cáo quay về bù nhìn (dot %.2f)" % _player.get_facing_direction().dot(target_dir))
	await _wait_idle_and_refill()

	# Giá trị cực đoan: angle = 0 -> không khoá lệch; angle = 180 -> khoá cả sau lưng
	var saved_angle := _player.gamepad_lock_angle
	_player.gamepad_lock_angle = 0.0
	_dummy.global_position = _player.global_position + target_dir * 3.0
	_check(_player.find_attack_direction(forward).dot(forward) > 0.99,
			"T6 cực đoan gamepad_lock_angle=0: không khoá lệch")
	_player.gamepad_lock_angle = 180.0
	_dummy.global_position = _player.global_position - forward * 3.0
	_check(_player.find_attack_direction(forward).dot(-forward) > 0.95,
			"T6 cực đoan gamepad_lock_angle=180: khoá cả mục tiêu sau lưng")
	_player.gamepad_lock_angle = saved_angle
	_dummy.global_position = Vector3(30, 0, 30)


func _t7_charm_ultimate() -> void:
	Settings.set_value(&"gamepad_aim_mode", "twin_stick")
	var charm := load(CHARM_PATH) as CharmData
	GameState.add_charm(charm)
	GameState.enter_charm_station()
	GameState.equip_charm(CHARM_ID)
	await _frames(10)
	var ultimate := _player.get_node_or_null(^"CharmUltimate") as CharmUltimate
	if ultimate == null:
		_check(false, "T7 thiếu CharmUltimate trên Player")
		return
	for _i in ultimate.get_capacity():
		_player.bow_enemy_hit.emit()
	await _frames(2)

	await _joy_axis(JOY_AXIS_RIGHT_X, 1.0)
	await _joy_axis(JOY_AXIS_RIGHT_Y, 0.0)
	await _joy_button(JOY_BUTTON_Y, true)
	await _joy_button(JOY_BUTTON_Y, false)
	await _frames(4)
	_check(ultimate.is_casting(), "T7 bấm Y: bắt đầu SkystrikeCast")
	var cursor_pos := ultimate.get_cursor()
	var projected := _player.project_cursor_to_height(cursor_pos, _player.global_position.y)
	_check(projected.is_finite() and projected.x > _player.global_position.x + 1.0,
			"T7 SkystrikeCast đọc điểm ngắm từ Right Stick (+X), không đọc chuột (có %s)" % projected)
	# Đợi bay lên pha AIM rồi bấm A xác nhận đáp
	await _frames(40)
	await _joy_button(JOY_BUTTON_A, true)
	await _joy_button(JOY_BUTTON_A, false)
	await _frames(50)
	_check(not ultimate.is_casting(), "T7 bấm A xác nhận và đáp xong")
	await _joy_axis(JOY_AXIS_RIGHT_X, 0.0)


func _t8_inventory_blocks_gameplay_at_checkpoint() -> void:
	await _wait_idle_and_refill()
	Settings.set_value(&"gamepad_aim_mode", "hold_release")
	var interactable := InteractableComponent.new()
	interactable.collision_layer = 32
	interactable.collision_mask = 0
	var col := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 2.0
	col.shape = shape
	interactable.add_child(col)
	add_child(interactable)
	interactable.global_position = _player.global_position + Vector3(0.0, 0.9, 0.0)
	var interacted_count := [0]
	interactable.interacted.connect(func(_who: Node3D) -> void: interacted_count[0] += 1)
	await _frames(4)
	_check(_player.interactor.current == interactable, "T8 đứng cạnh vật tương tác (checkpoint/Thỏ Ngọc)")

	var inv := _player.get_node_or_null(^"MenuLayer/InventoryMenu") as InventoryMenu
	_check(inv != null, "T8 tìm thấy InventoryMenu trên Player")
	if inv:
		inv.open(InventoryMenu.Mode.TAB)
		await _frames(4)
		# Bấm A trong túi không được kích hoạt tương tác bên ngoài
		await _joy_button(JOY_BUTTON_A, true)
		await _joy_button(JOY_BUTTON_A, false)
		await _frames(2)
		_check(interacted_count[0] == 0, "T8 mở túi + bấm A: không tương tác Thỏ Ngọc bên ngoài (count %d)" % interacted_count[0])

		# Đẩy Left Stick trong túi không làm cáo chạy
		await _joy_axis(JOY_AXIS_LEFT_X, 1.0)
		_check(_player.get_move_direction().is_zero_approx(), "T8 mở túi + đẩy Left Stick: không chạy khỏi checkpoint")
		await _joy_axis(JOY_AXIS_LEFT_X, 0.0)

		# Bấm LB đổi trang trong túi không tung chiêu và không bật AimIndicator
		await _joy_button(JOY_BUTTON_LEFT_SHOULDER, true)
		await _joy_button(JOY_BUTTON_LEFT_SHOULDER, false)
		await _frames(2)
		_check(not GamepadControls.is_aiming() and _player.state_machine.current_state.name == PlayerState.IDLE,
				"T8 mở túi + bấm LB: không bật ngắm hay tung chiêu")

		# Bấm B đóng túi không tự Dash
		await _joy_button(JOY_BUTTON_B, true)
		await _joy_button(JOY_BUTTON_B, false)
		await _frames(4)
		_check(not _player.is_attack_blocked_by_ui(), "T8 bấm B: đóng túi (nhả khoá UI)")
		_check(_player.state_machine.current_state.name == PlayerState.IDLE,
				"T8 bấm B đóng túi: không tự Dash (state %s)" % _player.state_machine.current_state.name)
		await _frames(20)
		_check(not inv.visible, "T8 sau hiệu ứng mờ: túi đã ẩn hoàn toàn")

		# Đóng túi xong bấm A tương tác bình thường
		await _joy_button(JOY_BUTTON_A, true)
		await _joy_button(JOY_BUTTON_A, false)
		await _frames(2)
		_check(interacted_count[0] == 1, "T8 sau khi đóng túi + bấm A: tương tác hoạt động lại (count %d)" % interacted_count[0])

	interactable.queue_free()


func _t9_baka_weapon_gamepad_aim() -> void:
	var saved_pos: Vector3 = _player.global_position
	var arena := FakeRicochetRange.new()
	var gun_pickup := Node3D.new()
	gun_pickup.name = "GunPickup"
	var dummy_interactable := InteractableComponent.new()
	dummy_interactable.name = "InteractableComponent"
	gun_pickup.add_child(dummy_interactable)
	arena.add_child(gun_pickup)
	add_child(arena)
	arena.global_position = Vector3.ZERO
	_player.global_position = Vector3(0.0, 0.0, 6.5)
	await _frames(3)

	var weapon := BakaWeapon.new()
	weapon.arena = arena
	_player.add_child(weapon)
	await _frames(10)
	_check(weapon.get(&"_camera_active") == true,
			"T9 BakaWeapon: bật camera góc nhìn phòng bắn")

	# Đẩy Right Stick sang phải (+X); chuột mặc định ở (0, 0) chiếu về góc -X/-Z
	await _joy_axis(JOY_AXIS_RIGHT_X, 1.0)
	await _joy_axis(JOY_AXIS_RIGHT_Y, 0.0)
	await _frames(15)
	await _joy_button(JOY_BUTTON_X, true)
	await _joy_button(JOY_BUTTON_X, false)
	await _frames(2)
	_check(arena.fired_directions.size() == 1,
			"T9 BakaWeapon: bấm X bắn chuối lần 1 (đã bắn %d)" % arena.fired_directions.size())
	if arena.fired_directions.size() >= 1:
		_check(arena.fired_directions[0].x > 0.9,
				"T9 BakaWeapon: bắn theo Right Stick +X, không theo chuột (hướng %s)" % arena.fired_directions[0])

	# Thả Right Stick và chờ hết hồi bắn 0.24s -> giữ nguyên hướng đang nhìn thay vì giật theo chuột
	await _joy_axis(JOY_AXIS_RIGHT_X, 0.0)
	await _joy_axis(JOY_AXIS_RIGHT_Y, 0.0)
	await _frames(20)
	await _joy_button(JOY_BUTTON_X, true)
	await _joy_button(JOY_BUTTON_X, false)
	await _frames(2)
	_check(arena.fired_directions.size() == 2,
			"T9 BakaWeapon: bấm X bắn chuối lần 2 (đã bắn %d)" % arena.fired_directions.size())
	if arena.fired_directions.size() >= 2:
		_check(arena.fired_directions[1].x > 0.9,
				"T9 BakaWeapon: thả Right Stick vẫn giữ hướng +X, không giật về chuột (hướng %s)" % arena.fired_directions[1])

	var saved_cam := weapon.get(&"_saved_camera") as Camera3D
	if is_instance_valid(saved_cam):
		saved_cam.make_current()
	weapon.set_active(false)
	var weapon_cam := weapon.get(&"_camera") as Node
	if is_instance_valid(weapon_cam):
		weapon_cam.queue_free()
	var laser := weapon.get(&"_laser") as Node
	if is_instance_valid(laser):
		laser.queue_free()
	var hold := weapon.get(&"_hold") as Node
	if is_instance_valid(hold):
		hold.queue_free()
	weapon.queue_free()
	arena.queue_free()
	_player.global_position = saved_pos
	await _frames(2)


# ---------- tiện ích ----------

func _wait_idle_and_refill() -> void:
	for _i in 240:
		if _player.state_machine.current_state.name == PlayerState.IDLE:
			break
		await _frames(1)
	_player.energy.set_current(_player.energy.get_max())
	_player.set(&"_bow_cooldown_timer", 0.0)
	var cds := _player.get(&"_skill_cooldowns") as Dictionary
	if cds != null:
		cds.clear()
	await _frames(2)


func _indicator() -> AimIndicator:
	for child: Node in GamepadControls.get_children():
		if child is AimIndicator:
			return child as AimIndicator
	for child: Node in _player.get_children():
		if child is AimIndicator:
			return child as AimIndicator
	return null


func _box(at: Vector3, dimensions: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = at
	body.collision_layer = 1
	body.collision_mask = 0
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = dimensions
	collision.shape = shape
	body.add_child(collision)
	add_child(body)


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


func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await _frames(2)


func _frames(count: int) -> void:
	for _i in count:
		await get_tree().physics_frame


func _cleanup() -> void:
	for axis: JoyAxis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y, JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
		await _joy_axis(axis, 0.0)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_W
	key.pressed = true
	await _send(key)
	key.pressed = false
	await _send(key)
	if FileAccess.file_exists(SETTINGS_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_PATH))
	Settings.use_config_path(Settings.DEFAULT_PATH)


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  PASS ", label)
	else:
		_fails += 1
		print("  FAIL ", label)


class FakeRicochetRange extends BananaRicochetRange:
	var fired_directions: Array[Vector3] = []

	func _ready() -> void:
		pass

	func make_held_gun() -> Node3D:
		return Node3D.new()

	func fire(_at: Vector3, direction: Vector3) -> bool:
		fired_directions.append(direction)
		return true
