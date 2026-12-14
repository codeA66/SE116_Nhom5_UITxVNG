extends Node
## Test chơi xuyên suốt khu tutorial: đi bộ thật bằng Input, chém / bắn / lướt thật; chỗ khó giả lập (quái đánh tới
## 0 máu, hạ quái, chết) thì gọi thẳng. Chạy --headless: không có chuột nên chém / bắn theo hướng mặt (như tay cầm);
## chạy cửa sổ thì hướng lấy theo chuột thật, cửa sổ nền không dời chuột được. Save ghi thư mục test riêng.
##
## ===== TEST CASE =====
## TC01 Vào khu: màn chọn hiện, chọn Học -> có bài movement.
## TC02 Đi tới trước cổng 1 -> cổng mở.
## TC03 Nhặt kiếm, chém trúng bù nhìn 3 lần -> cổng 2 mở, có bài sword.
## TC04 Lướt né tia 2 lần -> cổng 3 mở, máu không đổi.
## TC05 Lính canh đánh trúng, rồi trúng tới 0 máu -> còn 1, có bài health; hạ lính -> cổng 4 mở.
## TC06 Nhặt cung, bắn khi hết năng lượng -> có bài energy; chém bù nhìn -> năng lượng tăng; bắn trúng bia -> cổng 5 mở.
## TC07 Chạm miếu -> máu đầy, có bài checkpoint, chưa có checkpoint lưu.
## TC08 Chết ở chặng 6 -> hồi sinh ở miếu, không tải lại khu, cổng 1-5 vẫn mở.
## TC10 Dòng mục tiêu: đầu khu là "Đi tới cổng đá", trước khi nhặt kiếm có mũi tên trên kiếm, nhặt xong sang chém bù nhìn.
## TC11 Tia khoá lần 1 và lần 2: thời gian chậm, hiện "Lướt né!"; bấm lướt thì thời gian chạy lại. Đúng 2 lần.
## TC12 Người chơi đang chạy qua lại lúc tượng ngắm: tia khoá đúng chỗ người chơi đứng (lệch < 0.5 m); bài
##      "dodge" vào sổ khi cảnh chậm mở. Trận lính canh không còn cảnh chậm.
## TC13 Chọn Học: giải thích thanh máu rồi năng lượng (game dừng), bấm Đã hiểu 2 lần thì chơi tiếp, rồi mới bài movement.
## TC14 Nhặt cung rồi bắn: hiện năng lượng tụt; chém bù nhìn: hiện năng lượng hồi.
## TC09 Hạ 2 lính -> cổng cuối mở -> đi vào cổng vết nứt -> sang Hub với kiếm + cung, có tutorial.done.

const DEADLINE_MS: int = 300_000

var _fails: int = 0
var _deadline: int
var _zone: ZoneRoot
var _player: Player


func _ready() -> void:
	SaveManager.use_storage_dir("user://tutorial_flow_tests")
	_run.call_deferred()


func _run() -> void:
	_deadline = Time.get_ticks_msec() + DEADLINE_MS
	var placeholder := Node.new()
	get_tree().root.add_child(placeholder)
	get_tree().current_scene = placeholder
	SaveManager.delete_slot(SaveManager.current_slot)
	GameState.replace_progress(PlayerProgress.new())
	SceneManager.go_to_last_checkpoint()
	if not await _wait_zone(SceneManager.TUTORIAL_ZONE):
		_check(false, "TC01 không vào được khu tutorial")
		return _finish()
	_zone = get_tree().current_scene as ZoneRoot
	_player = _zone.get_node(^"Player") as Player

	# TC01
	var choice := _zone.get_node(^"IntroChoice") as IntroChoice
	await _until(func() -> bool: return choice.visible, 300)
	_check(choice.visible and get_tree().paused, "TC01 màn chọn hiện, game dừng")
	choice.get_learn_button().pressed.emit()
	await _frames(5)
	var explainer := _zone.get_node(^"HudExplainer") as HudExplainer
	_check(explainer.is_open() and get_tree().paused and explainer.get_current().id == &"health", "TC13 chọn Học thì giải thích thanh máu, game dừng")
	_check(not GameState.has_tutorial(&"movement"), "TC13 chưa hiện bài movement khi đang giải thích")
	explainer.get_ok_button().pressed.emit()
	await get_tree().process_frame
	_check(explainer.get_current() != null and explainer.get_current().id == &"energy", "TC13 Đã hiểu thì sang thanh năng lượng")
	explainer.get_ok_button().pressed.emit()
	await _frames(5)
	_check(not explainer.is_open() and not get_tree().paused, "TC13 Đã hiểu lần 2 thì chơi tiếp")
	_check(GameState.has_tutorial(&"movement"), "TC01 chọn Học thì mở bài movement")
	var track := _zone.get_node(^"ObjectiveTrack") as ObjectiveTrack
	_check(track.get_current() != null and track.get_current().name == &"WalkToGate", "TC10 mục tiêu đầu là đi tới cổng")

	# TC02
	await _walk_to(Vector3(0, 0, -3.6))
	_check(await _gate_opens("Stage1"), "TC02 đi tới trước cổng 1 thì cổng mở")

	# TC03
	await _walk_to(Vector3(0, 0, -7.5))
	await _walk_to(Vector3(-2.5, 0, -9.0))
	_check(track.get_current().name == &"TakeSword" and track.get_marker().visible, "TC10 mục tiêu nhặt kiếm có mũi tên")
	# Mũi tên dạng chữ "▼" mất trên web (font mặc định thiếu ký tự, web không mượn được font máy): phải là khối 3D
	var marker: Node3D = track.get_marker()
	_check(marker is MeshInstance3D and (marker as MeshInstance3D).mesh != null, "TC10 mũi tên là khối 3D, không phụ thuộc font")
	await _press(&"interact")
	await _wait(2.5)
	_check(GameState.get_weapon_in_slot(WeaponData.Slot.SWORD) != null, "TC03 nhặt được kiếm")
	_check(track.get_current().name == &"HitDummy", "TC10 nhặt xong thì sang chém bù nhìn")
	var dummy := _zone.get_node(^"Stage2/Dummy") as Node3D
	await _walk_to(dummy.global_position + Vector3(0, 0, 1.4))
	var step2 := _zone.get_node(^"Stage2/Step") as CourseStep
	for i in 10:
		if step2.is_active():
			break
		await _strike(dummy)
	_check(step2.is_active(), "TC03 chém bù nhìn đủ 3 lần (đếm %d)" % step2.count)
	_check(await _gate_opens("Stage2"), "TC03 cổng 2 mở")
	_check(GameState.has_tutorial(&"sword"), "TC03 có bài sword")

	# TC04
	await _walk_to(Vector3(0, 0, -16.5))
	await _walk_to(Vector3(0, 0, -20.0))
	await _walk_to(Vector3(-1.5, 0, -24.0))
	var hp := _player.health.current_health
	var statue := _zone.get_node(^"Stage3/Statue") as LaserStatue
	var step3 := _zone.get_node(^"Stage3/Step") as CourseStep
	var slow_beam := _zone.get_node(^"SlowMoBeam") as SlowMoDashPrompt
	var slow_count: Array[int] = [0]
	slow_beam.opened.connect(func() -> void: slow_count[0] += 1)
	var drill_deadline := Time.get_ticks_msec() + 45_000
	while not step3.is_active() and Time.get_ticks_msec() < drill_deadline:
		var locked: Array[bool] = [false]
		var lock_gap: Array[float] = [INF]
		statue.locked.connect(func(c: Vector3) -> void:
			locked[0] = true
			lock_gap[0] = Vector2(c.x - _player.global_position.x, c.z - _player.global_position.z).length(), CONNECT_ONE_SHOT)
		if slow_count[0] == 0:
			# Lần đầu: chạy qua lại dọc hành lang trong lúc tượng ngắm, để kiểm tia khoá đúng chỗ đang đứng
			var forward := true
			for i in 600:
				if locked[0] or step3.is_active():
					break
				if _player.global_position.z > -22.5:
					forward = true
				elif _player.global_position.z < -29.5:
					forward = false
				_set_action(&"move_forward", forward)
				_set_action(&"move_back", not forward)
				await get_tree().physics_frame
			Input.action_release(&"move_forward")
			Input.action_release(&"move_back")
		await _until(func() -> bool: return locked[0] or step3.is_active(), 600)
		if step3.is_active():
			break
		if not locked[0]:
			_check(false, "TC04 tượng không khoá mục tiêu trong 10 s")
			break
		var line := statue.line_direction()
		var side := Vector3(-line.z, 0, line.x)
		# Lướt về phía giữa hành lang để không đâm tường
		if side.dot(Vector3(0, 0, -26.0) - _player.global_position) < 0.0:
			side = -side
		await get_tree().process_frame
		if slow_beam.is_open():
			_check(Engine.time_scale < 0.2, "TC11 tia khoá lần đầu thì thời gian chậm")
			_check(lock_gap[0] < 0.5, "TC12 đang chạy mà tia vẫn khoá đúng chỗ người chơi (lệch %.2f m)" % lock_gap[0])
			_check(GameState.has_tutorial(&"dodge"), "TC12 bài dodge vào sổ khi cảnh chậm mở")
			await _wait(0.6)
			_check(slow_beam.is_open(), "TC11 chưa bấm thì vẫn chờ")
		else:
			_player.face_instantly(side)
		await _press(&"dash")
		await get_tree().process_frame
		_check(not slow_beam.is_open() and Engine.time_scale == 1.0, "TC11 bấm lướt thì thời gian chạy lại")
		await _wait(statue.data.sweep_time + 0.4)
	_check(slow_count[0] == 2, "TC11 chậm cả lần 1 và lần 2 (%d lần)" % slow_count[0])
	_check(step3.is_active(), "TC04 lướt né đủ 2 lần (đếm %d)" % step3.count)
	_check(_player.health.current_health == hp, "TC04 máu không đổi (%d -> %d)" % [hp, _player.health.current_health])
	_check(await _gate_opens("Stage3"), "TC04 cổng 3 mở")

	# TC05
	await _walk_to(Vector3(0, 0, -32.5))
	await _walk_to(Vector3(0, 0, -37.0))
	_check(_zone.get_node_or_null(^"SlowMoGuard") == null, "TC12 trận lính canh không còn cảnh chậm")
	var hit: Array[bool] = [false]
	_player.health.damaged.connect(func(_a: int) -> void: hit[0] = true, CONNECT_ONE_SHOT)
	await _until(func() -> bool: return hit[0], 900)
	_check(hit[0], "TC05 lính canh đánh trúng thật")
	await _wait(1.2)
	_player.health.take_damage(99)
	await _frames(3)
	_check(_player.health.current_health == 1 and _player.state_machine.current_state.name != PlayerState.DEAD, "TC05 trúng tới 0 máu vẫn còn 1")
	_check(GameState.has_tutorial(&"health"), "TC05 có bài health")
	_kill(_zone.get_node(^"Stage4/Encounter/Enemies/Guard"))
	_check(await _gate_opens("Stage4"), "TC05 hạ lính thì cổng 4 mở")
	_player.health.heal_full()

	# TC06
	await _walk_to(Vector3(0, 0, -48.5))
	await _walk_to(Vector3(-2.0, 0, -51.5))
	await _walk_to(Vector3(-3.0, 0, -53.0))
	await _press(&"interact")
	await _wait(2.5)
	_check(GameState.get_weapon_in_slot(WeaponData.Slot.BOW) != null, "TC06 nhặt được cung")
	var energy_shown: Array[StringName] = []
	(_zone.get_node(^"EnergyFeedback") as EnergyFeedback).shown.connect(func(kind: StringName, _a: int) -> void: energy_shown.append(kind))
	var target := _zone.get_node(^"Stage5/Target") as ArcheryTarget
	_player.energy.set_current(0)
	await _shoot(target)
	_check(GameState.has_tutorial(&"energy"), "TC06 bắn khi hết năng lượng thì có bài energy")
	var dummy5 := _zone.get_node(^"Stage5/Dummy") as Node3D
	await _walk_to(dummy5.global_position + Vector3(0, 0, 1.4))
	for i in 3:
		await _strike(dummy5)
	_check(_player.energy.current > 0, "TC06 chém bù nhìn nạp năng lượng (%d)" % _player.energy.current)
	_check(energy_shown.has(&"gain"), "TC14 chém trúng thì hiện năng lượng hồi (%s)" % [energy_shown])
	await _walk_to(Vector3(2.5, 0, -57.0))
	_player.energy.set_current(_player.energy.get_max())
	for i in 3:
		if target.is_active():
			break
		await _shoot(target)
	_check(target.is_active(), "TC06 bắn trúng bia")
	_check(energy_shown.has(&"drain"), "TC14 bắn thì hiện năng lượng tụt (%s)" % [energy_shown])
	_check(await _gate_opens("Stage5"), "TC06 cổng 5 mở")

	# TC07
	_player.health.take_damage(2)
	await _walk_to(Vector3(-4.0, 0, -64.5))
	await _walk_to(Vector3(-4.0, 0, -68.0), 0.5, 3.0, false)
	# Bài checkpoint là bảng giữa màn, dừng game tới khi bấm OK (như người chơi)
	var modal := _player.get_node(^"HUD/TutorialModal") as TutorialModal
	await _until(func() -> bool: return modal.is_open(), 120)
	_check(modal.is_open(), "TC07 chạm miếu hiện bảng giải thích checkpoint")
	modal.close()
	await _frames(10)
	_check(_player.health.current_health == _player.health.max_health, "TC07 chạm miếu thì máu đầy")
	_check(GameState.has_tutorial(&"checkpoint"), "TC07 có bài checkpoint")
	_check(not GameState.has_checkpoint(), "TC07 chưa có checkpoint lưu")

	# TC08
	var revived: Array[bool] = [false]
	(_zone.get_node(^"TutorialCourse") as TutorialCourse).player_revived.connect(func() -> void: revived[0] = true, CONNECT_ONE_SHOT)
	await _wait(1.5)
	_player.health.take_damage(99)
	await _until(func() -> bool: return revived[0], 900)
	var respawn := _zone.get_node(^"Stage6/Respawn") as Marker3D
	_check(revived[0] and _player.global_position.distance_to(respawn.global_position) < 0.6, "TC08 chết thì hồi sinh ở miếu")
	_check(get_tree().current_scene == _zone, "TC08 không tải lại khu")
	var all_open := true
	for stage: String in ["Stage1", "Stage2", "Stage3", "Stage4", "Stage5"]:
		all_open = all_open and (_zone.get_node(stage + "/Gate") as StoneGate).is_open
	_check(all_open, "TC08 cổng 1-5 vẫn mở")
	await _wait(2.5)

	# TC09
	var encounter := _zone.get_node(^"Stage6/Encounter") as Encounter
	await _walk_to(Vector3(-1.0, 0, -73.0))
	await _until(func() -> bool: return encounter.is_running(), 300)
	_check(encounter.is_running(), "TC09 bước vào thì trận 2 lính bắt đầu")
	await _wait(1.0)
	_kill(_zone.get_node(^"Stage6/Encounter/Enemies/GuardA"))
	_kill(_zone.get_node(^"Stage6/Encounter/Enemies/GuardB"))
	_check(await _gate_opens("Stage6"), "TC09 hạ 2 lính thì cổng cuối mở")
	await _walk_to(Vector3(0, 0, -80.5))
	await _walk_to(Vector3(0, 0, -84.0))
	_check((_zone.get_node(^"ExitRift") as Node3D).visible, "TC09 cổng vết nứt cuối khu đang hiện")
	await _walk_to(Vector3(0, 0, -88.5))
	_check(await _wait_zone(SceneManager.START_ZONE), "TC09 đi vào lối ra thì sang Hub")
	_check(GameState.get_weapon_in_slot(WeaponData.Slot.SWORD) != null and GameState.get_weapon_in_slot(WeaponData.Slot.BOW) != null, "TC09 vào Hub với kiếm + cung")
	_check(GameState.has_flag(&"tutorial.done"), "TC09 có cờ tutorial.done")
	_finish()


func _finish() -> void:
	for action: StringName in [&"move_forward", &"move_back", &"move_left", &"move_right", &"aim", &"attack"]:
		Input.action_release(action)
	print("TUTORIAL_FLOW RESULT fails=%d" % _fails)
	get_tree().paused = false
	get_tree().quit(0 if _fails == 0 else 1)


# ---------- thao tác ----------

func _walk_to(point: Vector3, tolerance: float = 0.5, max_seconds: float = 10.0, must_arrive: bool = true) -> void:
	var end := Time.get_ticks_msec() + int(max_seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		# Vào cổng là đổi khu: player cũ bị giải phóng giữa đường
		if not is_instance_valid(_player):
			break
		var d := point - _player.global_position
		d.y = 0.0
		if d.length() < tolerance:
			break
		_set_action(&"move_right", d.x > 0.2)
		_set_action(&"move_left", d.x < -0.2)
		_set_action(&"move_back", d.z > 0.2)
		_set_action(&"move_forward", d.z < -0.2)
		await get_tree().physics_frame
		if get_tree().paused:
			break
	for action: StringName in [&"move_forward", &"move_back", &"move_left", &"move_right"]:
		Input.action_release(action)
	await get_tree().process_frame
	if not get_tree().paused:
		await _frames(6)
	if not is_instance_valid(_player):
		return
	var left := (point - _player.global_position) * Vector3(1, 0, 1)
	if must_arrive and left.length() >= tolerance * 2.0:
		_check(false, "đi tới %s bị kẹt ở %s" % [point, _player.global_position])
		_player.teleport(point, -_player.global_basis.z)
		await _frames(4)


func _set_action(action: StringName, on: bool) -> void:
	if on:
		Input.action_press(action)
	else:
		Input.action_release(action)


func _strike(target: Node3D) -> void:
	_aim_at(target.global_position)
	await _press(&"attack")
	await _wait(0.55)


func _shoot(target: Node3D) -> void:
	_aim_at(target.global_position)
	Input.action_press(&"aim")
	await _wait(_player.get_bow().draw_time + 0.25)
	# Không xoay lại giữa lúc kéo dây: BowAim đã quay người theo thế đứng nghiêng của cung
	Input.action_release(&"aim")
	await _wait(0.8)


func _aim_at(point: Vector3) -> void:
	var direction := point - _player.global_position
	direction.y = 0.0
	_player.face_instantly(direction.normalized())
	var camera := get_viewport().get_camera_3d()
	if camera:
		get_viewport().warp_mouse(camera.unproject_position(Vector3(point.x, _player.global_position.y, point.z)))


func _kill(enemy: Node) -> void:
	var health := enemy.get_node(^"HealthComponent") as HealthComponent
	health.take_damage(health.current_health)


func _gate_opens(stage: String) -> bool:
	var gate := _zone.get_node(stage + "/Gate") as StoneGate
	await _until(func() -> bool: return gate.is_open, 120)
	await _wait(1.6)
	return gate.is_open


func _press(action: StringName) -> void:
	Input.action_press(action)
	await _frames(2)
	Input.action_release(action)


func _until(done: Callable, max_frames: int) -> void:
	for i in max_frames:
		if done.call():
			return
		await get_tree().physics_frame


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


func _wait_zone(expected: String) -> bool:
	await _frames(10)
	while Time.get_ticks_msec() < _deadline:
		var zone := get_tree().current_scene as ZoneRoot
		if not SceneManager.is_busy() and zone != null and zone.is_combat_ready():
			return zone.scene_file_path == expected
		await get_tree().create_timer(0.1, true, false, true).timeout
	return false


func _check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		_fails += 1
