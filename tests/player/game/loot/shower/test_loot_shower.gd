extends Node
## Unit test mưa tiền của boss (LootShower): tiền không mất, không chen vào camera hay quà thưởng. Phần nhìn kiểm bằng ảnh chụp.
## Chạy: mở scene cùng tên rồi F6, hoặc headless.
##
## UC1 Hạ boss -> mưa nhiều viên, tổng tiền đúng bằng bảng rơi, xong thì tự dọn.      TC1 (40), TC2 (70), TC3 (1 và 3 đồng)
## UC2 Đang mưa mà rời khu / chết -> phần còn lại vẫn vào ví đúng một lần.             TC4, TC5
## UC3 Camera đang ở cảnh khác -> chờ; bị mượn giữa chừng -> ngưng hút, trả lại thì tiếp. TC6, TC7
## UC4 Boss bị xoá ngay sau khi chết -> mưa vẫn diễn đủ.                                TC8
## UC5 Quà và cảnh truyện chờ mưa xong; không có mưa thì hiện ngay.                     TC9
## UC6 Thông số cực đoan không làm mất tiền hay treo.                                   TC10
## UC7 Quái thường vẫn rơi một viên; thưởng một lần đã nhận thì không mưa nữa.          TC11, TC12
## UC8 Camera không bao giờ về -> quá max_wait thì vẫn diễn.                            TC13
## UC9 HUD hiện +N rồi tự ẩn.                                                           TC1

const SANDBOX := "res://tests/fire/sandbox/fire_sandbox.tscn"
const ENEMY := "res://entities/enemies/palace/enemy_1/enemy_1.tscn"
const BOSS := preload("res://resources/enemies/loot/drop_boss.tres")
const FINAL := preload("res://resources/enemies/loot/drop_final_boss.tres")
const JADE := preload("res://resources/player/currency/soul_jade.tres")

var _fails: int = 0
var _checks: int = 0
var _level: Node
var _player: Player


func _ready() -> void:
	if GameState.progress_committed.is_connected(SaveManager.save_game):
		GameState.progress_committed.disconnect(SaveManager.save_game)
	_run.call_deferred()


func _run() -> void:
	GameState.replace_progress(PlayerProgress.new())
	await _open_level()
	await _tc_full(BOSS, 40, "TC1")
	await _tc_full(FINAL, 70, "TC2")
	await _tc_full(_table(3), 3, "TC3a")
	await _tc_full(_table(1), 1, "TC3b")
	await _tc6_camera_away()
	await _tc7_camera_borrowed()
	await _tc8_body_gone()
	await _tc9_rewards_wait()
	await _tc10_extremes()
	await _tc11_normal_enemy()
	await _tc12_claimed()
	await _tc13_camera_never_back()
	await _tc4_leave_zone()
	await _tc5_player_dies()
	print("RESULT checks=%d fails=%d" % [_checks, _fails])
	get_tree().quit(0 if _fails == 0 else 1)


func _tc_full(table: DropTable, amount: int, label: String) -> void:
	var before: int = _money()
	var drop: int = _drops()
	_kill(_spawn(), table)
	var shower: LootShower = LootShower.running(get_tree())
	_check(shower != null, label + ": có mưa")
	_check(_drops() == drop, label + ": không rơi thêm viên kiểu cũ")
	var gain := _player.find_child("Gain", true, false) as CurrencyGain
	while amount >= 40 and shower.step != LootShower.Step.FINALE:
		await get_tree().process_frame
	if amount >= 40:
		_check(_money() > before and _money() < before + amount, label + ": tiền về dần từng viên (%d)" % (_money() - before))
		_check(gain.visible, label + ": HUD hiện khoản cộng")
	await LootShower.when_done(get_tree())
	_check(_money() == before + amount, "%s: đúng +%d (%d)" % [label, amount, _money() - before])
	_check(gain.text == "+%d" % amount, label + ": HUD ghi " + gain.text)
	await _wait(2.0)
	_check(not is_instance_valid(shower), label + ": mưa đã tự xoá")
	_check(LootShower.running(get_tree()) == null and not gain.visible, label + ": không sót gì")
	_check(is_equal_approx(Engine.time_scale, 1.0), label + ": tốc độ game về bình thường")


func _tc4_leave_zone() -> void:
	for moment: float in [0.05, 1.2, 2.4]:
		var before: int = _money()
		_kill(_spawn(), BOSS)
		await _wait(moment)
		_level.queue_free()
		await _wait(0.3)
		_check(_money() == before + 40, "TC4 rời khu lúc %.2fs: +40 (%d)" % [moment, _money() - before])
		await _open_level()


func _tc5_player_dies() -> void:
	var before: int = _money()
	_kill(_spawn(), BOSS)
	await _wait(1.0)
	_player.health.take_damage(99999)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(_player.health.is_dead(), "TC5: người chơi đã chết")
	_check(_money() == before + 40 and LootShower.running(get_tree()) == null, "TC5: chết giữa mưa vẫn +40 (%d)" % (_money() - before))


func _tc6_camera_away() -> void:
	var before: int = _money()
	var other: Camera3D = _borrow_camera()
	_kill(_spawn(), BOSS)
	await _wait(2.0)
	var shower: LootShower = LootShower.running(get_tree())
	_check(shower.step == LootShower.Step.WAITING and not shower.visible and _money() == before, "TC6: camera ở chỗ khác thì chờ, chưa hiện gì")
	_return_camera(other)
	await LootShower.when_done(get_tree())
	_check(_money() == before + 40, "TC6: camera về thì mưa đủ +40")


func _tc7_camera_borrowed() -> void:
	var before: int = _money()
	_kill(_spawn(), BOSS)
	var shower: LootShower = LootShower.running(get_tree())
	while shower.step != LootShower.Step.RESTING:
		await get_tree().process_frame
	var other: Camera3D = _borrow_camera()
	await _wait(1.5)
	_check(shower.step == LootShower.Step.RESTING and _money() == before, "TC7: camera bị mượn thì ngọc nằm đợi")
	_return_camera(other)
	while _money() == before:
		await get_tree().process_frame
	other = _borrow_camera()
	await _wait(1.0)
	var held: int = _money()
	await _wait(1.0)
	_check(_money() == held and held < before + 40, "TC7: mượn lần nữa lúc đang hút cũng ngưng (%d)" % (held - before))
	_return_camera(other)
	await LootShower.when_done(get_tree())
	_check(_money() == before + 40, "TC7: xong đủ +40")


func _tc8_body_gone() -> void:
	var before: int = _money()
	var enemy: Node = _spawn()
	_kill(enemy, BOSS)
	enemy.queue_free()
	await LootShower.when_done(get_tree())
	_check(_money() == before + 40, "TC8: boss bị xoá ngay vẫn +40")


func _tc9_rewards_wait() -> void:
	for with_shower: bool in [true, false]:
		var flag := StringName("test.reveal_%s" % with_shower)
		var reveal := FlagReveal.new()
		reveal.flag = flag
		reveal.after_loot_shower = true
		var gift := Node3D.new()
		reveal.add_child(gift)
		_level.add_child(reveal)
		if with_shower:
			_kill(_spawn(), BOSS)
		GameState.set_flag(flag)
		_check(gift.is_inside_tree() != with_shower, "TC9: có mưa=%s thì quà hiện ngay=%s" % [with_shower, not with_shower])
		await LootShower.when_done(get_tree())
		await get_tree().process_frame
		_check(gift.is_inside_tree(), "TC9: mưa xong quà hiện")
		reveal.queue_free()


func _tc10_extremes() -> void:
	for case: Dictionary in [
		{&"piece_count": 1}, {&"piece_count": 64, &"pulses": 1}, {&"finale_share": 0.0}, {&"finale_share": 1.0},
		{&"charge_time": 0.0, &"spray_time": 0.0, &"bounce_time": 0.0, &"rest_time": 0.0, &"pull_time": 0.0, &"finale_delay": 0.0, &"flight_time": Vector2.ZERO, &"home_time": 0.05},
		{&"land_radius": Vector2(0.0, 60.0), &"apex_height": Vector2(0.0, 30.0), &"beam_height": 30.0},
		{&"note_steps": PackedInt32Array(), &"note_sound": null, &"burst_sound": null},
	]:
		var table: DropTable = _table(40)
		table.shower = table.shower.duplicate() as LootShowerData
		for key: StringName in case:
			table.shower.set(key, case[key])
		var before: int = _money()
		_kill(_spawn(), table)
		var started: int = Time.get_ticks_msec()
		await LootShower.when_done(get_tree())
		_check(_money() == before + 40 and Time.get_ticks_msec() - started < 9000, "TC10: %s -> +%d" % [case.keys(), _money() - before])


func _tc11_normal_enemy() -> void:
	var before: int = _money()
	var enemy: Node = _spawn()
	(enemy.get_node("HealthComponent") as HealthComponent).take_damage(99999)
	_check(LootShower.running(get_tree()) == null and _drops() == 1, "TC11: quái thường rơi 1 viên, không mưa")
	await _wait(3.0)
	_check(_money() == before + 2, "TC11: +2")


func _tc12_claimed() -> void:
	for turn: int in 2:
		var before: int = _money()
		var enemy: Node = _spawn()
		(enemy.get_node("LootDropComponent") as LootDropComponent).once_id = &"test.boss_once"
		_kill(enemy, BOSS)
		await LootShower.when_done(get_tree())
		_check(_money() - before == (40 if turn == 0 else 0), "TC12 lần %d: +%d" % [turn + 1, _money() - before])


func _tc13_camera_never_back() -> void:
	var before: int = _money()
	var table: DropTable = _table(5)
	table.shower = table.shower.duplicate() as LootShowerData
	table.shower.max_wait = 1.0
	var other: Camera3D = _borrow_camera()
	_kill(_spawn(), table)
	await _wait(1.6)
	_check(LootShower.running(get_tree()).step != LootShower.Step.WAITING, "TC13: quá max_wait thì vẫn bắt đầu")
	_return_camera(other)
	await LootShower.when_done(get_tree())
	_check(_money() == before + 5, "TC13: +5")


func _open_level() -> void:
	_level = (load(SANDBOX) as PackedScene).instantiate()
	get_tree().root.add_child(_level)
	await _wait(1.0)
	_player = _level.get_node("Player") as Player


func _spawn() -> Node:
	var enemy: Node3D = (load(ENEMY) as PackedScene).instantiate() as Node3D
	_level.add_child(enemy)
	enemy.global_position = _player.global_position + Vector3(2.0, 0.0, -4.0)
	enemy.set_physics_process(false)
	enemy.get_node("StateMachine").process_mode = Node.PROCESS_MODE_DISABLED
	return enemy


func _kill(enemy: Node, table: DropTable) -> void:
	(enemy.get_node("LootDropComponent") as LootDropComponent).drop_table = table
	(enemy.get_node("HealthComponent") as HealthComponent).take_damage(99999)


func _table(amount: int) -> DropTable:
	var table := DropTable.new()
	var entry := DropEntry.new()
	entry.currency = JADE
	entry.amount = amount
	table.entries.append(entry)
	table.shower = BOSS.shower
	return table


func _borrow_camera() -> Camera3D:
	var camera := Camera3D.new()
	_level.add_child(camera)
	camera.make_current()
	return camera


func _return_camera(camera: Camera3D) -> void:
	var rig: Node = get_tree().get_first_node_in_group(CameraRig.GROUP)
	(rig.get_node("Camera3D") as Camera3D).make_current()
	camera.queue_free()


func _drops() -> int:
	return (_player.find_child("PickupCollector", true, false) as PickupCollector).get_active_count()


func _money() -> int:
	return GameState.get_currency(JADE.id)


func _wait(time: float) -> void:
	await get_tree().create_timer(time).timeout


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
	print("%s %s" % ["PASS" if ok else "FAIL", label])
