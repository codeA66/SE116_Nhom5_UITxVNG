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
## TC06 Nhặt cung, bắn khi hết năng lượng -> có bài energy; bắn trúng bia mà chưa chém hồi năng lượng thì cổng 5 còn
##      đóng; chém bù nhìn -> năng lượng tăng -> cổng 5 mở.
## TC07 Chạm miếu -> máu đầy, có bài checkpoint, chưa có checkpoint lưu.
## TC08 Chết ở chặng 6 -> hồi sinh ở miếu, không tải lại khu, cổng 1-5 vẫn mở.
## TC10 Dòng mục tiêu: đầu khu là "Đi tới cổng đá", trước khi nhặt kiếm có mũi tên trên kiếm, nhặt xong sang chém bù nhìn.
## TC11 Tia khoá lần 1 và lần 2: thời gian chậm, hiện "Lướt né!"; bấm lướt thì thời gian chạy lại. Đúng 2 lần.
## TC12 Người chơi đang chạy qua lại lúc tượng ngắm: tia khoá đúng chỗ người chơi đứng (lệch < 0.5 m); bài
##      "dodge" vào sổ khi cảnh chậm mở. Trận lính canh không còn cảnh chậm.
## TC13 Chọn Học: giải thích thanh máu rồi năng lượng (game dừng), bấm Đã hiểu 2 lần thì chơi tiếp, rồi mới bài movement.
## TC14 Nhặt cung rồi bắn: hiện năng lượng tụt; chém bù nhìn: hiện năng lượng hồi.
## TC19 Phòng 6 chưa có bùa: Thỏ mở thẳng nâng cấp, nâng cấp xong cổng 6 mở. Phòng 7: bùa nằm sẵn, nhặt không bật
##      popup; gọi Thỏ ở miếu phòng 7 thì hiện ngay "Nâng cấp / Mang bùa"; Mang bùa mở trang Bùa, đeo được; đeo xong cổng 7 mở.
## TC09 Hạ 2 lính -> cổng cuối mở -> đi vào cổng vết nứt -> sang Hub với kiếm + cung, có tutorial.done.

const DEADLINE_MS: int = 300_000

const FIRST_UPGRADE: UpgradeData = preload("res://resources/player/currency/upgrades/max_health.tres")
const FIRST_CHARM: StringName = &"heart_charm"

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
	await _wait(explainer.input_guard_time + 0.1)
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
	# Viên Ngọc Hồn đầu tiên: tối màn, khoanh sáng ô Ngọc Hồn, dừng game tới khi bấm Đã hiểu
	var first_jade := _zone.get_node(^"FirstJadeExplainer") as HudExplainer
	await _until(func() -> bool: return first_jade.is_open(), 400)
	var first_counter := _player.get_node(^"HUD/CurrencyCounter") as Control
	_check(first_jade.is_open() and GameState.has_tutorial(&"soul_jade"), "TC15 nhặt Ngọc Hồn đầu tiên thì mở màn làm nổi")
	_check(first_jade.get_focus_rect().encloses(first_counter.get_global_rect()), "TC15 khung sáng ôm đúng ô Ngọc Hồn")
	first_jade.get_ok_button().pressed.emit()
	_check(first_jade.is_open(), "TC15 bấm nhầm ngay lúc vừa mở thì không bị tắt")
	await _shot_to("first_jade")
	await _wait(0.7)
	first_jade.get_ok_button().pressed.emit()
	_check(not first_jade.is_open(), "TC15 bấm Đã hiểu thì đóng")
	await _until(func() -> bool: return not get_tree().paused, 120)

	# TC06
	await _walk_to(Vector3(0, 0, -48.5))
	await _walk_to(Vector3(-2.0, 0, -51.5))
	await _walk_to(Vector3(-3.0, 0, -53.0))
	# Đầy năng lượng trước khi nhặt cung (EnergyFeedback chỉ bật sau khi nhặt): nạp lúc đã bật sẽ tính là "chém hồi"
	_player.energy.set_current(_player.energy.get_max())
	await _press(&"interact")
	await _wait(2.5)
	_check(GameState.get_weapon_in_slot(WeaponData.Slot.BOW) != null, "TC06 nhặt được cung")
	var energy_shown: Array[StringName] = []
	(_zone.get_node(^"EnergyFeedback") as EnergyFeedback).shown.connect(func(kind: StringName, _a: int) -> void: energy_shown.append(kind))
	var target := _zone.get_node(^"Stage5/Target") as ArcheryTarget
	await _walk_to(Vector3(2.5, 0, -57.0))
	for i in 3:
		if target.is_active():
			break
		await _shoot(target)
	_check(target.is_active(), "TC06 bắn trúng bia")
	_check(energy_shown.has(&"drain"), "TC14 bắn thì hiện năng lượng tụt (%s)" % [energy_shown])
	_player.energy.set_current(0)
	await _shoot(target)
	_check(GameState.has_tutorial(&"energy"), "TC06 bắn khi hết năng lượng thì có bài energy")
	await _wait(1.6)
	_check(not (_zone.get_node(^"Stage5/Gate") as StoneGate).is_open, "TC06 bắn trúng bia mà chưa chém hồi năng lượng thì cổng 5 còn đóng")
	_check((_zone.get_node(^"ObjectiveTrack") as ObjectiveTrack).get_current().name == &"RechargeEnergy", "TC06 bắn xong thì mục tiêu là chém bù nhìn nạp năng lượng")
	var dummy5 := _zone.get_node(^"Stage5/Dummy") as Node3D
	await _walk_to(dummy5.global_position + Vector3(0, 0, 1.4))
	var before := _player.energy.current
	for i in 3:
		await _strike(dummy5)
	_check(_player.energy.current > before, "TC06 chém bù nhìn nạp năng lượng (%d -> %d)" % [before, _player.energy.current])
	_check(energy_shown.has(&"gain"), "TC14 chém trúng thì hiện năng lượng hồi (%s)" % [energy_shown])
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

	# TC16: chưa gọi Thỏ Ngọc thì chưa có quái, đi ngang cũng không có trận
	var encounter := _zone.get_node(^"Stage6/Encounter") as Encounter
	var objectives := _zone.get_node(^"ObjectiveTrack") as ObjectiveTrack
	var summon := _zone.get_node(^"Stage6/SpiritSummon") as SpiritSummon
	var enemies := _zone.get_node(^"Stage6/Encounter/Enemies")
	await _walk_to(Vector3(-1.0, 0, -76.0))
	await _wait(0.5)
	_check(not encounter.is_running() and enemies.get_child_count() == 0, "TC16 chưa gọi Thỏ Ngọc thì chưa có quái")
	_check(objectives.get_current().name == &"CallSpirit", "TC16 mục tiêu là gọi Thỏ Ngọc")
	await _walk_to(Vector3(-4.1, 0, -68.9))
	await _press(&"interact")
	await _wait(0.5)
	_check(summon.get_spirit() != null, "TC16 gọi được Thỏ Ngọc")
	await _until(func() -> bool: return modal.is_open(), 300)
	_check(modal.is_open() and GameState.has_tutorial(&"jade_spirit"), "TC16 Thỏ tan thì hiện bảng giải thích")
	_check(GameState.get_upgrade_level(FIRST_UPGRADE) == 0, "TC16 lần gọi đầu chỉ hướng dẫn")
	modal.close()
	await _until(func() -> bool: return not get_tree().paused, 120)

	# TC09
	await _until(func() -> bool: return enemies.get_child_count() >= 2, 300)
	_check(encounter.is_running() and enemies.has_node(^"GuardA") and enemies.has_node(^"GuardB"), "TC09 Thỏ tan thì 2 lính xuất hiện")
	_check(objectives.get_current().name == &"BeatGuards", "TC09 mục tiêu là hạ 2 lính")
	_check(not summon.get_node(^"InteractableComponent").can_interact(_player), "TC16 đang đánh thì không gọi được Thỏ")
	await _wait(0.5)
	_kill(_zone.get_node(^"Stage6/Encounter/Enemies/GuardA"))
	_kill(_zone.get_node(^"Stage6/Encounter/Enemies/GuardB"))
	await _wait(1.5)
	_check(not (_zone.get_node(^"Stage6/Gate") as StoneGate).is_open, "TC17 hạ 2 lính mà chưa nâng cấp thì cổng cuối còn đóng")

	# TC17: thắng thì có tiền, gọi Thỏ lần nữa để nâng cấp đầu tiên
	await _until(func() -> bool: return GameState.get_currency(&"soul_jade") >= 35, 600)
	_check(GameState.get_currency(&"soul_jade") >= 35, "TC17 thắng trận đủ Ngọc Hồn cho một món (%d)" % GameState.get_currency(&"soul_jade"))
	# TC18: đủ tiền thì tối màn, khoanh sáng ô Ngọc Hồn
	var jade_explainer := _zone.get_node(^"JadeExplainer") as HudExplainer
	var counter := _player.get_node(^"HUD/CurrencyCounter") as CurrencyCounter
	await _until(func() -> bool: return jade_explainer.is_open(), 300)
	_check(jade_explainer.is_open() and get_tree().paused, "TC18 nhận đủ Ngọc Hồn thì mở màn làm nổi và dừng game")
	_check(jade_explainer.get_focus_rect().encloses(counter.get_global_rect()) and counter.get_global_rect().has_area(), "TC18 khung sáng ôm đúng ô Ngọc Hồn")
	_check(counter.get_displayed_value() == GameState.get_currency(&"soul_jade"), "TC18 số trên ô đã đếm xong")
	await _wait(0.6)
	await _shot_to("jade_ready")
	jade_explainer.confirm()
	await _frames(2)
	_check(not jade_explainer.is_open() and not get_tree().paused, "TC18 bấm Đã hiểu thì chơi tiếp")
	# TC17: chưa có bùa nên Thỏ mở thẳng màn nâng cấp (không hỏi lựa chọn)
	_check(objectives.get_current().name == &"FirstUpgrade", "TC17 mục tiêu là gọi Thỏ để nâng cấp")
	_check(not GameState.owns_charm(FIRST_CHARM), "TC19 phòng 6 chưa có bùa")
	await _walk_to(Vector3(-4.1, 0, -68.9))
	await _press(&"interact")
	await _wait(0.5)
	var spirit := summon.get_spirit()
	var service := spirit.get_node(^"UpgradeService")
	_check(not (spirit.get_node(^"ChoiceService") as ChoiceService).is_available(), "TC19 chưa có bùa thì Thỏ không hỏi lựa chọn")
	_check(service.get_child_count() > 0 and (service.get_child(0) as UpgradeMenu).visible, "TC17 Thỏ mở thẳng màn nâng cấp")
	_check(GameState.buy_upgrade(FIRST_UPGRADE), "TC17 luyện được món đầu tiên")
	if service.get_child_count() > 0:
		(service.get_child(0) as UpgradeMenu).close()
	await _wait(0.3)
	await _until(func() -> bool: return not summon.is_busy(), 120)
	_check(not summon.is_busy(), "TC17 đóng nâng cấp không cần bấm qua lời tạm biệt")
	_check(await _gate_opens("Stage6"), "TC17 nâng cấp xong thì cổng phòng 6 mở")
	_check(not (_zone.get_node(^"Stage7/Gate") as StoneGate).is_open, "TC19 chưa đeo bùa thì cổng phòng 7 còn đóng")
	# TC19: phòng 7 - nhặt bùa, gọi Thỏ ở miếu phòng 7, chọn Mang bùa, đeo
	await _until(func() -> bool: return objectives.get_current().name == &"TakeCharm", 120)
	_check(objectives.get_current().name == &"TakeCharm", "TC19 nâng cấp xong thì mục tiêu là nhặt Bùa Tâm Cáo")
	var charm := _zone.get_node(^"Stage7/HeartCharm") as CharmPickup
	_check(charm.visible, "TC19 Bùa Tâm Cáo nằm sẵn trong phòng 7")
	await _walk_to(Vector3(0, 0, -80.5))
	await _walk_to(Vector3(0, 0, -84.0))
	await _walk_to(charm.global_position, 0.8)
	for step in 10:
		if GameState.owns_charm(FIRST_CHARM):
			break
		await _press(&"interact")
		await _wait(0.3)
	_check(GameState.owns_charm(FIRST_CHARM), "TC19 nhặt được Bùa Tâm Cáo")
	_check(not GameState.is_charm_equipped(FIRST_CHARM), "TC19 nhặt xong chưa tự đeo")
	var popup := _player.get_node(^"HUD/TutorialPopup") as TutorialPopup
	_check(popup.get_current() == null or popup.get_current().id != &"charm", "TC19 nhặt bùa không bật popup bùa")
	await _until(func() -> bool: return objectives.get_current().name == &"EquipCharm", 60)
	_check(objectives.get_current().name == &"EquipCharm", "TC19 nhặt xong thì mục tiêu là đeo bùa")
	var summon7 := _zone.get_node(^"Stage7/SpiritSummon") as SpiritSummon
	await _walk_to(Vector3(-3.1, 0, -88.4))
	_check(GameState.can_change_charms(), "TC19 đứng ở miếu phòng 7 thì đổi bùa được")
	await _press(&"interact")
	await _wait(0.5)
	_check(summon7.is_busy(), "TC19 gọi được Thỏ ở miếu phòng 7")
	_check((summon7.get_spirit().get_node(^"ChoiceService") as ChoiceService).is_available(), "TC19 có bùa thì Thỏ hỏi Nâng cấp / Mang bùa")
	var inventory := get_tree().get_first_node_in_group(InventoryMenu.GROUP) as InventoryMenu
	var box := summon7.get_spirit().get_dialogue_box()
	var equip: Button = null
	for button: Button in box.find_children("*", "Button", true, false):
		if button.is_visible_in_tree() and button.text.contains(tr("Mang bùa")):
			equip = button
	_check(equip != null, "TC19 gọi Thỏ hiện ngay nút Mang bùa")
	if equip == null:
		return _finish()
	# Nhấn lại F khi Nâng cấp đang được chọn sẵn, rồi khi trỏ tới Mang bùa.
	await _tap_key(KEY_F)
	_check(equip.is_visible_in_tree(), "TC19 F không mở Nâng cấp mặc định")
	if not equip.is_visible_in_tree():
		return _finish()
	equip.grab_focus()
	for key: Key in [KEY_F, KEY_F, KEY_ENTER, KEY_SPACE]:
		await _tap_key(key)
	_check(equip.is_visible_in_tree() and not inventory.visible, "TC19 phím không xác nhận nút đang chọn")
	for i in 5:
		await _click(Vector2(5, 5))
	_check(equip.is_visible_in_tree() and not inventory.visible, "TC19 bấm ngoài liên tục vẫn ở menu chọn")
	await _click(equip.get_global_rect().get_center())
	await _frames(5)
	_check(inventory.visible, "TC19 bấm Mang bùa mở Túi Đồ")
	_check(not (_zone.get_node(^"Stage7/Gate") as StoneGate).is_open, "TC19 mở trang Bùa chưa mở cổng")
	_check(inventory.get_current_page() is CharmsPage, "TC19 Túi Đồ mở đúng trang Bùa")
	_check(GameState.equip_charm(FIRST_CHARM), "TC19 đứng ở miếu đeo được Bùa Tâm Cáo")
	inventory.close()
	await _wait(0.5)
	await _until(func() -> bool: return not summon7.is_busy(), 120)
	_check(not summon7.is_busy(), "TC19 đóng Túi Đồ không cần bấm qua lời tạm biệt")
	_check(await _gate_opens("Stage7"), "TC19 đeo bùa xong thì cổng phòng 7 mở")
	_check(objectives.get_current().name == &"Leave", "TC17 xong hết thì mục tiêu là rời khu")
	await _wait(1.0)
	await _walk_to(Vector3(0, 0, -92.5))
	await _walk_to(Vector3(0, 0, -96.0))
	_check((_zone.get_node(^"ExitRift") as Node3D).visible, "TC09 cổng vết nứt cuối khu đang hiện")
	await _walk_to(Vector3(0, 0, -100.5))
	_check(await _wait_zone(SceneManager.START_ZONE), "TC09 đi vào lối ra thì sang Hub")
	_check(GameState.get_weapon_in_slot(WeaponData.Slot.SWORD) != null and GameState.get_weapon_in_slot(WeaponData.Slot.BOW) != null, "TC09 vào Hub với kiếm + cung")
	_check(GameState.has_flag(&"tutorial.done"), "TC09 có cờ tutorial.done")
	_check(GameState.get_upgrade_level(FIRST_UPGRADE) == 1 and GameState.get_currency(&"soul_jade") == 0, "TC17 vào Hub giữ nâng cấp đầu tiên, không mang tiền thừa")
	var hub_player: Player = null
	for body: Node in get_tree().current_scene.find_children("*", "CharacterBody3D", true, false):
		if body is Player:
			hub_player = body as Player
	# 3 máu gốc + 1 Tôi Thể Đan + 1 Bùa Tâm Cáo (đang đeo)
	_check(GameState.is_charm_equipped(FIRST_CHARM), "TC19 vào Hub vẫn đeo Bùa Tâm Cáo")
	_check(hub_player != null and hub_player.health.max_health == 5 and hub_player.health.current_health == 5, "TC17 ban đầu 3 máu, luyện + đeo bùa xong sang Hub có 5 và đầy máu")
	_finish()


func _finish() -> void:
	for action: StringName in [&"move_forward", &"move_back", &"move_left", &"move_right", &"aim", &"attack"]:
		Input.action_release(action)
	print("TUTORIAL_FLOW RESULT fails=%d" % _fails)
	get_tree().paused = false
	get_tree().quit(0 if _fails == 0 else 1)


# ---------- thao tác ----------

## Chụp màn hình khi chạy có cửa sổ và có tham số --capture-dir=
func _shot_to(shot: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			await _wait(0.12)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(arg.trim_prefix("--capture-dir=").path_join(shot + ".png"))


func _tap_key(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = pressed
		get_viewport().push_input(event)
		await _frames(2)


func _click(at: Vector2) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = at
		event.global_position = at
		event.pressed = pressed
		get_viewport().push_input(event, true)
		await _frames(2)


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
