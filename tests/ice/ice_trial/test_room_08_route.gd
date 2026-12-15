extends Node
## Test tự đi tuyến đảo thử thách Băng Giá trên map tier 1 thật (docs/map_building_rules.md mục 6.1).
## Tuyến: đảo 03 (có Chuông Phà) -> thuyền bến đông -> đảo 08 -> bấm tượng -> trận triệu hồi (rào dâng) -> hạ đủ quái
## (take_damage; đánh nhau có test riêng) -> rào hạ -> bấm tượng nhận Băng Giá -> bấm V ra chiêu -> thuyền về hub.
## Đi bằng phím di chuyển thật, bấm phím "interact" thật. Save: thư mục riêng + chặn ghi, không đụng save thật.
## Chạy: godot --headless --path . res://tests/ice/ice_trial/test_room_08_route.tscn

const LEVEL_PATH := "res://levels/zone_3_ice/tier_1/tier_1.tscn"
const REACH: float = 0.6

var _failed: bool = false
var _level: ZoneRoot
var _player: Player


func _ready() -> void:
	for progress_signal: Signal in [GameState.progress_changed, GameState.progress_committed]:
		if progress_signal.is_connected(SaveManager.save_game):
			progress_signal.disconnect(SaveManager.save_game)
	SaveManager.use_storage_dir("user://test_ice_room_08/")
	SaveManager.block_saving()
	GameState.replace_progress(PlayerProgress.new())
	_level = (load(LEVEL_PATH) as PackedScene).instantiate() as ZoneRoot
	_level.player_spawned.connect(func(p: Player) -> void: _player = p)
	add_child(_level)
	_run.call_deferred()


func _run() -> void:
	if not _level.is_combat_ready():
		await _level.combat_ready
	await _frames(10)
	_check(_player != null, "vào khu: có player")
	if _player == null:
		_finish()
		return
	var room3 := _level.find_child("Room03Combat", true, false) as Node3D
	var room8 := _level.find_child("Room08IceTrial", true, false) as Node3D
	_check(room3 != null and room8 != null, "có đảo 03 và đảo 08 trong tier 1")
	if room3 == null or room8 == null:
		_finish()
		return
	# ---- đảo 03: thuyền bến đông khoá tới khi có Chuông Phà ----
	_player.teleport(room3.to_global(Vector3(19.5, 3.1, -2)))
	await _secs(0.5)
	var boat := room3.get_node("BoatEast") as Node3D
	var boat_int := boat.get_node("InteractableComponent") as InteractableComponent
	_check(not boat_int.can_interact(_player), "03 chưa có Chuông Phà: thuyền bến đông khoá")
	GameState.set_flag(&"zone_3_ice.t1.ferry_bell")
	_check(boat_int.can_interact(_player), "03 có Chuông Phà: thuyền mở")
	await _press_interact()
	var arrive := room8.get_node("ArriveI8South") as Node3D
	await _wait_near(arrive.global_position, 25.0)
	_check(_near(_player.global_position, arrive.global_position, 1.5), "thuyền bến đông đảo 03 đưa tới bến đảo 08 (%s)" % _player.global_position)
	# ---- đảo 08 ----
	var trial := room8.get_node("Trial") as SummonTrialEncounter
	var barrier := room8.get_node("DockBarrier") as IceCombatBarrier
	var altar := room8.get_node("IceTrialAltar") as IceTrialAltar
	_check(not trial.is_running() and not barrier.is_raised(), "08 lên đảo: chưa có trận, rào hạ")
	await _go([room8.to_global(Vector3(0, 0, 6)), room8.to_global(Vector3(0, 0, 1.6))], "08 đi tới tượng")
	await _secs(1.0)
	_check(not trial.is_running(), "08 đứng cạnh tượng chưa bấm: trận chưa bắt đầu")
	await _press_interact()
	await _secs(0.8)
	_check(trial.is_running(), "08 bấm tượng: trận bắt đầu")
	_check(barrier.is_raised(), "08 rào bến dâng lên")
	var cleared: Array[bool] = [false]
	trial.cleared.connect(func() -> void: cleared[0] = true, CONNECT_ONE_SHOT)
	var peak := 0
	var on_island := true
	var t := 0.0
	while not cleared[0] and t < 120.0:
		_player.health.heal_full()
		var alive := 0
		for e: Enemy in _enemies_under(trial):
			if e.is_dead():
				continue
			alive += 1
			var local := room8.to_local(e.global_position)
			on_island = on_island and absf(local.x) < 11.5 and absf(local.z) < 11.5 and local.y > 2.0
			e.health.take_damage(999999)
		peak = maxi(peak, alive)
		await _secs(0.5)
		t += 0.5
	_check(cleared[0], "08 hạ đủ quái thì thắng (%.0f s)" % t)
	_check(trial.get_summoned_count() == trial.total_to_summon, "08 triệu hồi đủ %d quái (%d)" % [trial.total_to_summon, trial.get_summoned_count()])
	_check(peak <= trial.max_alive, "08 không quá %d quái cùng lúc (đỉnh %d)" % [trial.max_alive, peak])
	_check(on_island, "08 quái đều xuất hiện trên đảo")
	await _secs(1.2)
	_check(not barrier.is_raised(), "08 thắng xong rào hạ")
	# ---- nhận kỹ năng ----
	_check(not GameState.has_ability(IceAgeData.ID), "08 chưa bấm tượng thì chưa có Băng Giá")
	await _press_interact()
	var acquire := altar.get_node_or_null("AbilityAcquireVfx")
	t = 0.0
	while not GameState.has_ability(IceAgeData.ID) and t < 10.0:
		await _secs(0.1)
		t += 0.1
	while acquire != null and not bool(acquire.call(&"is_idle")) and t < 20.0:
		acquire.call(&"close_reveal")
		await _secs(0.1)
		t += 0.1
	get_tree().paused = false
	await _frames(5)
	_check(GameState.has_ability(IceAgeData.ID), "08 bấm tượng nhận Băng Giá")
	_check(GameState.has_flag(&"zone_3_ice.t1.room_08_ice_altar"), "08 lưu cờ đã nhận")
	# ---- dùng kỹ năng ----
	_player.energy.set_current(_player.energy.get_max())
	Input.action_press(&"skill_ice")
	await _frames(2)
	Input.action_release(&"skill_ice")
	await _frames(2)
	_check(_player.state_machine.current_state.name == &"IceAge", "bấm V ra chiêu Băng Giá (%s)" % _player.state_machine.current_state.name)
	await _secs(1.5)
	# ---- về hub ----
	await _go([room8.to_global(Vector3(0, 0, 8)), room8.to_global(Vector3(0, 0, 15.6))], "08 ra bến")
	var hub_arrive := _level.find_child("ArriveHubWest", true, false) as Node3D
	await _press_interact()
	await _wait_near(hub_arrive.global_position, 25.0)
	_check(_near(_player.global_position, hub_arrive.global_position, 1.5), "thuyền đảo 08 về hub (%s)" % _player.global_position)
	_finish()


func _enemies_under(n: Node) -> Array[Enemy]:
	var out: Array[Enemy] = []
	var stack: Array[Node] = [n]
	while not stack.is_empty():
		var c: Node = stack.pop_back()
		if c is Enemy:
			out.append(c as Enemy)
		stack.append_array(c.get_children())
	return out


func _wait_near(target: Vector3, max_time: float) -> void:
	var t := 0.0
	while t < max_time and not _near(_player.global_position, target, 1.5):
		await _secs(0.2)
		t += 0.2
	await _secs(1.0)


func _go(points: Array[Vector3], label: String) -> void:
	for p: Vector3 in points:
		_player.health.heal_full()
		var ok := await _walk_to(p, 10.0)
		if not ok:
			_check(false, "%s: kẹt trên đường tới %s (đang ở %s)" % [label, p, _player.global_position])
			return
	_check(true, label)


func _walk_to(target: Vector3, max_time: float) -> bool:
	var t := 0.0
	var reached := false
	while t < max_time:
		var flat := Vector2(target.x - _player.global_position.x, target.z - _player.global_position.z)
		if flat.length() < REACH:
			reached = true
			break
		var cam_basis := get_viewport().get_camera_3d().global_basis
		var right := Vector3(cam_basis.x.x, 0.0, cam_basis.x.z).normalized()
		var forward := Vector3(-cam_basis.z.x, 0.0, -cam_basis.z.z).normalized()
		var d := Vector3(flat.x, 0.0, flat.y).normalized()
		_axis(&"move_right", &"move_left", d.dot(right))
		_axis(&"move_back", &"move_forward", -d.dot(forward))
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	for a: StringName in [&"move_left", &"move_right", &"move_forward", &"move_back"]:
		Input.action_release(a)
	await _frames(3)
	return reached


func _axis(positive: StringName, negative: StringName, value: float) -> void:
	if value > 0.05:
		Input.action_press(positive, clampf(value, 0.0, 1.0))
		Input.action_release(negative)
	elif value < -0.05:
		Input.action_press(negative, clampf(-value, 0.0, 1.0))
		Input.action_release(positive)
	else:
		Input.action_release(positive)
		Input.action_release(negative)


func _press_interact() -> void:
	await _frames(3)
	Input.action_press(&"interact")
	await _frames(2)
	Input.action_release(&"interact")
	await _frames(2)


func _finish() -> void:
	print("ICE_ROOM_08_ROUTE " + ("FAILED" if _failed else "PASSED"))
	get_tree().quit(1 if _failed else 0)


func _near(a: Vector3, b: Vector3, eps: float) -> bool:
	return Vector2(a.x - b.x, a.z - b.z).length() <= eps


func _check(ok: bool, label: String) -> void:
	print(("  OK   " if ok else "  FAIL ") + label)
	if not ok:
		_failed = true


func _secs(s: float) -> void:
	await get_tree().create_timer(s, true, true).timeout


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
