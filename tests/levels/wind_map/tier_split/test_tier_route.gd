extends Node
## Tự đi tuyến map Gió sau khi tách tier: vào tier 1 -> qua các phòng, chạm checkpoint -> gọi thuyền, đi thuyền sang
## tier 2 -> qua các phòng, chạm checkpoint -> đi bộ qua sân rùa sang tier 3, quay lại tier 2, sang lại tier 3 ->
## chạm checkpoint -> chết và hồi sinh trong tier 3 -> cảnh hồn 3 boss mở cổng boss cuối -> save cũ vào đúng tier.
## Trận đánh / câu đố không đổi khi tách nên được đánh dấu xong bằng cờ (đã có test riêng); test này kiểm những gì
## việc tách tier ảnh hưởng: tải khu, ranh giới, điểm xuất hiện, checkpoint, hồi sinh, không tải ngầm, cắt cảnh liên tier.
## Đo thêm thời gian vào khu / qua ranh giới và frame dài nhất sau khi vào tier 1. Không ghi save thật (thư mục save riêng).
## Chạy (cửa sổ, APPDATA riêng): godot --path . res://tests/levels/wind_map/tier_split/test_tier_route.tscn

const TIER_1 := "res://levels/zone_1_wind/level_1/tiers/tier_1.tscn"
const TIER_2 := "res://levels/zone_1_wind/level_1/tiers/tier_2.tscn"
const TIER_3 := "res://levels/zone_1_wind/level_1/tiers/tier_3.tscn"
const LEGACY := "res://levels/zone_1_wind/level_1/level_1.tscn"
const DASH: AbilityData = preload("res://abilities/dash/dash.tres")
const FERRY_LANDING := &"zone_1_wind.t2.ferry_landing"
const FERRY_INPUT_FRAMES: int = 18
const FERRY_MAX_DRIFT: float = 0.03
const FERRY_MIN_TURN_DEGREES: float = 15.0
const FERRY_MAX_FACING_ERROR_DEGREES: float = 1.0
const FERRY_PIER_OFFSET := Vector3(0.0, 0.6, 3.0)
const FERRY_DECK_TEST_OFFSET := Vector3(0.55, 0.6, 0.45)
const COURT_ARRIVAL := &"zone_1_wind.t3.court_arrival"
const COURT_RETURN := &"zone_1_wind.t2.court_return"
const BOSS_FLAGS: Array[StringName] = [&"level_1.secret_wolf_defeated", &"level_1.enc_bear_miniboss", &"level_1.monkey_king_defeated"]
const PORTAL_FLAG := &"level_1.t3.wind_final_portal_open"
const T1_POINTS: Array[StringName] = [&"start", &"test_02", &"test_03", &"test_04", &"test_05", &"test_06", &"test_07",
	&"test_08", &"test_09", &"test_10"]
const T2_POINTS: Array[StringName] = [&"test_22", &"test_23", &"test_24", &"test_25", &"test_26", &"test_27", &"test_2a",
	&"test_2b", &"test_2c"]
## Hồi sinh / qua ranh giới chậm hơn mức này thì báo
const MAX_TRANSFER_MS := 15000

var _failed: int = 0
var _checks: int = 0
var _report: Array[String] = []


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	# Test phải sống qua các lần đổi khu: nhường vai current_scene cho một node giữ chỗ (đổi khu giải phóng node đó)
	var placeholder := Node.new()
	get_tree().root.add_child(placeholder)
	get_tree().current_scene = placeholder
	get_tree().create_timer(900.0, true, true).timeout.connect(func() -> void:
		print("TIER ROUTE RESULT: TIMEOUT")
		get_tree().quit(2))
	SaveManager.use_storage_dir("user://test_tier_route")
	if GameState.progress_committed.is_connected(SaveManager.save_game):
		GameState.progress_committed.disconnect(SaveManager.save_game)
	GameState.replace_progress(PlayerProgress.new())
	if not ResourceLoader.exists(TIER_1):
		_expect(false, "R0 có scene tier 1")
		_finish()
		return
	# R1: vào tier 1 (tải nguội)
	var ms := await _change(TIER_1, &"")
	_expect(_zone_path() == TIER_1, "R1 vào tier 1")
	_report.append("vào tier 1 (nguội): %d ms" % ms)
	_set_god_mode()
	# Tải ngầm đã tắt (thoát game lúc đã tải ngầm thỉnh thoảng crash): sang tier kế dùng màn tải thường
	_expect(not SceneManager.call(&"is_zone_prefetched", TIER_2), "R1 tier 1 không tải ngầm tier 2")
	var spikes := await _frame_spikes(180)
	_report.append("frame dài nhất 3 s đầu tier 1: %.1f ms, số frame > 50 ms: %d" % spikes)
	# R2: qua các phòng tier 1
	for id: StringName in T1_POINTS:
		_expect(await _stand_at(id), "R2 tier 1: đứng được ở %s" % id)
	_expect(await _touch_checkpoint(&"level_1_foyer"), "R2 chạm checkpoint sảnh -> lưu tier 1")
	_expect(await _touch_checkpoint(&"level_1.wind_trial_gate"), "R2 chạm checkpoint Thử Thách Gió -> lưu tier 1")
	# R3: gọi thuyền, lên thuyền, sang tier 2
	ms = await _ride_ferry()
	_expect(_zone_path() == TIER_2, "R3 đi thuyền sang tier 2")
	_report.append("thuyền -> tier 2 (từ lúc chạm ranh giới tới khi chơi được): %d ms" % ms)
	_expect(ms >= 0 and ms < MAX_TRANSFER_MS, "R3 chuyển tier không quá %d ms" % MAX_TRANSFER_MS)
	_expect(_near_spawn(FERRY_LANDING), "R3 xuất hiện ở bến đáp")
	var ferry := _scene().get_node_or_null(^"Rooms/Tier1/Room10Tier2Gate/SkyFerry") as Node3D
	_expect(ferry != null and ferry.visible and (ferry.get(&"state_machine") as StateMachine).current_state.name == &"Arrived",
		"R3 thuyền đậu sẵn ở bến đáp")
	if _zone_path() == TIER_2:
		await _check_ferry_landing_controls()
	var tier2_zone := _scene().get_node_or_null(^"Tier2Zone") as TierZone
	if tier2_zone and tier2_zone.sun:
		_expect(is_equal_approx(tier2_zone.sun.light_energy, tier2_zone.inside_sun_energy), "R3 ánh sáng tier 2 đúng ngay khi màn sáng")
	# R4: qua các phòng tier 2
	for id: StringName in T2_POINTS:
		_expect(await _stand_at(id), "R4 tier 2: đứng được ở %s" % id)
	_expect(await _touch_checkpoint(&"level_1.t2_laser_court"), "R4 chạm checkpoint sân laser -> lưu tier 2")
	_expect(await _touch_checkpoint(&"level_1.t2.bear_exit"), "R4 chạm checkpoint ra phòng gấu -> lưu tier 2")
	_expect(not SceneManager.call(&"is_zone_prefetched", TIER_3), "R4 tier 2 không tải ngầm tier 3")
	# R5-R6: đi bộ qua sân rùa sang tier 3, quay lại, sang lại
	_teleport(Vector3(-8, 21.7, -350))
	ms = await _walk_until_zone(&"move_forward", TIER_3)
	_expect(_zone_path() == TIER_3 and _near_spawn(COURT_ARRIVAL), "R5 đi bộ qua sân rùa sang tier 3")
	_report.append("sân rùa -> tier 3: %d ms" % ms)
	ms = await _walk_until_zone(&"move_back", TIER_2)
	_expect(_zone_path() == TIER_2 and _near_spawn(COURT_RETURN), "R6 đi ngược sân rùa về tier 2")
	_report.append("sân rùa -> tier 2: %d ms" % ms)
	await _walk_until_zone(&"move_forward", TIER_3)
	_expect(_zone_path() == TIER_3, "R6 sang lại tier 3")
	# R7: checkpoint + hồi sinh trong tier 3. Đã hạ đủ 3 boss từ trước (như save thật): cờ được checkpoint lưu lại,
	# nạp lại tier 3 thì trận vua khỉ coi như đã xong và cảnh hồn báo tải sẵn phòng sói / gấu ngay lúc vào khu
	for flag: StringName in BOSS_FLAGS:
		GameState.set_flag(flag)
	_expect(await _touch_checkpoint(&"level_1.tier3_entry"), "R7 chạm checkpoint vào tier 3 -> lưu tier 3")
	ms = await _die_and_respawn()
	_expect(_zone_path() == TIER_3 and _near_spawn(&"level_1.tier3_entry"), "R7 chết trong tier 3 hồi sinh ở checkpoint tier 3")
	_report.append("hồi sinh tier 3: %d ms" % ms)
	# R8: cảnh hồn 3 boss tải phòng sói + gấu từ tier khác rồi mở cổng
	await _soul_sequence()
	# R9: save cũ trỏ level_1.tscn
	var progress: PlayerProgress = SaveManager.from_dict({"version": SaveManager.SAVE_VERSION,
		"checkpoint": {"zone": LEGACY, "spawn": "level_1.t2.bear_exit"}})
	GameState.replace_progress(progress)
	var ready_at := Time.get_ticks_msec()
	SceneManager.go_to_last_checkpoint()
	await _wait_zone_ready()
	_expect(_zone_path() == TIER_2 and _near_spawn(&"level_1.t2.bear_exit"), "R9 save cũ (level_1 + bear_exit) vào tier 2 đúng checkpoint")
	_report.append("tiếp tục save cũ vào tier 2: %d ms" % (Time.get_ticks_msec() - ready_at))
	_finish()


# ---------- Các bước ----------

func _ride_ferry() -> int:
	var ferry := _scene().find_child("SkyFerry", true, false) as SkyFerry
	if ferry == null:
		_expect(false, "R3 có thuyền ở tier 1")
		return -1
	var boarding := ferry.get_node_or_null(^"BoardingInteraction") as InteractableComponent
	_expect(boarding != null and not boarding.enabled, "R3 thuyền chưa tới thì chưa thể bấm Vào thuyền")
	# Gọi thuyền = thắp đủ đèn bến bằng gió, không trả ngọc
	var harbor := _scene().find_child("HarborLights", true, false) as HarborLights
	_expect(harbor != null, "R3 có màn thắp đèn bến phà")
	if harbor:
		for mill: BeaconMill in harbor.mills:
			(mill.get_node(^"Windmill/WindReceiver") as WindReceiverComponent).push(Vector3.RIGHT * 12.0)
		_expect(await _until(harbor.fare.has_called, 25000), "R3 thắp đủ đèn thì thuyền tới")
		await _until(func() -> bool: return not harbor.cutscene.is_processing(), 15000)
	var machine := ferry.state_machine
	if not await _until(func() -> bool: return machine.current_state.name == &"Waiting", 20000):
		_expect(false, "R3 thuyền tới bến đón")
		return -1
	if not await _board_ferry_from_pier(ferry, boarding):
		return -1
	if not await _until(func() -> bool: return machine.current_state.name == &"Travelling", 12000):
		_expect(false, "R3 thuyền cất cánh sau khi Foxy bấm F")
		return -1
	var scene := _scene()
	await _check_ferry_passenger_lock(ferry)
	var started := Time.get_ticks_msec() if SceneManager.is_busy() else -1
	var deadline := Time.get_ticks_msec() + 60000
	while Time.get_ticks_msec() < deadline:
		await get_tree().physics_frame
		if started < 0 and SceneManager.is_busy():
			started = Time.get_ticks_msec()
		if _scene() != scene and not SceneManager.is_busy() and _zone_ready():
			return Time.get_ticks_msec() - started
	return -1


func _board_ferry_from_pier(ferry: SkyFerry, boarding: InteractableComponent) -> bool:
	var player := _player()
	# Đứng trên boong lâu hơn thời gian chờ để bắt lại lỗi tự khởi hành.
	_teleport(ferry.to_global(FERRY_DECK_TEST_OFFSET))
	await _frames(ceili(ferry.data.board_delay * Engine.physics_ticks_per_second) + FERRY_INPUT_FRAMES)
	var still_docked := ferry.state_machine.current_state.name == &"Waiting" and not player.root_locked()
	_expect(still_docked, "R3 thuyền vẫn chờ dù Foxy đã đứng trên boong")
	if not still_docked or boarding == null:
		return false
	_teleport(ferry.global_position + FERRY_PIER_OFFSET)
	var available := await _until(func() -> bool:
		return player.interactor.current == boarding and player.state_machine.current_state is PlayerGroundState, 3000)
	_expect(available and boarding.prompt_text == "Vào thuyền", "R3 hiện Vào thuyền khi Foxy đứng ở cầu bến")
	if not available:
		return false
	GameState.unlock_ability(DASH)
	var press := InputEventKey.new()
	press.physical_keycode = KEY_F
	press.pressed = true
	Input.parse_input_event(press)
	await _frames(4)
	var release := InputEventKey.new()
	release.physical_keycode = KEY_F
	Input.parse_input_event(release)
	var anchor := ferry.get_node(^"FerryPassenger") as Node3D
	var docked_and_locked := ferry.state_machine.current_state.name == &"Waiting" and player.root_locked()
	var drift := player.global_position.distance_to(anchor.global_position)
	_expect(docked_and_locked and drift <= FERRY_MAX_DRIFT,
		"R3 bấm F đưa Foxy vào giữa boong trước khi cất cánh (lệch %.3f m)" % drift)
	return docked_and_locked


func _check_ferry_passenger_lock(ferry: SkyFerry) -> void:
	var player := _player()
	var anchor := ferry.get_node(^"FerryPassenger") as Node3D
	var initial_heading := ferry.global_basis.z
	var max_drift: float = 0.0
	var max_turn: float = 0.0
	var max_facing_error: float = 0.0
	var dashed: bool = false
	var frames_checked: int = 0
	Input.action_press(&"move_right")
	Input.action_press(&"dash")
	var deadline := Time.get_ticks_msec() + 20000
	while Time.get_ticks_msec() < deadline:
		await get_tree().physics_frame
		Input.action_release(&"dash")
		if not is_instance_valid(player) or not is_instance_valid(ferry) or SceneManager.is_busy() \
				or ferry.state_machine.current_state.name != &"Travelling":
			break
		frames_checked += 1
		if frames_checked == FERRY_INPUT_FRAMES:
			Input.action_release(&"move_right")
		var heading := ferry.global_basis.z
		max_drift = maxf(max_drift, anchor.global_position.distance_to(player.global_position))
		max_turn = maxf(max_turn, rad_to_deg(initial_heading.angle_to(heading)))
		max_facing_error = maxf(max_facing_error, rad_to_deg(player.get_facing_direction().angle_to(heading)))
		dashed = dashed or player.state_machine.current_state.name == PlayerState.DASH
	Input.action_release(&"move_right")
	_expect(frames_checked >= FERRY_INPUT_FRAMES and not dashed and max_drift <= FERRY_MAX_DRIFT,
		"R3 giữ vị trí trên boong khi bấm chạy và dash (%d frame, lệch %.3f m, dash=%s)"
		% [frames_checked, max_drift, dashed])
	_expect(max_turn >= FERRY_MIN_TURN_DEGREES and max_facing_error <= FERRY_MAX_FACING_ERROR_DEGREES,
		"R3 Foxy nhìn về mũi thuyền qua khúc cua (thuyền xoay %.1f°, lệch hướng %.2f°)"
		% [max_turn, max_facing_error])


func _check_ferry_landing_controls() -> void:
	var player := _player()
	var before := player.global_position
	Input.action_press(&"move_forward")
	await _frames(FERRY_INPUT_FRAMES)
	Input.action_release(&"move_forward")
	var walked: float = Vector2(player.global_position.x - before.x, player.global_position.z - before.z).length()
	_expect(player.controls_enabled and walked > FERRY_MAX_DRIFT, "R3 Foxy đi bộ được sau khi cập bến (%.3f m)" % walked)


func _walk_until_zone(action: StringName, target: String) -> int:
	var scene := _scene()
	var started := -1
	Input.action_press(action)
	var deadline := Time.get_ticks_msec() + 40000
	while Time.get_ticks_msec() < deadline:
		await get_tree().physics_frame
		if started < 0 and SceneManager.is_busy():
			started = Time.get_ticks_msec()
			Input.action_release(action)
		if _scene() != scene and not SceneManager.is_busy() and _zone_ready():
			Input.action_release(action)
			_expect(_zone_path() == target, "đi bộ tới %s" % target.get_file())
			await _frames(10)
			return Time.get_ticks_msec() - started
	Input.action_release(action)
	return -1


func _die_and_respawn() -> int:
	_set_god_mode(false)
	var player := _player()
	# So bằng instance id: scene cũ bị xoá khi hồi sinh, lambda giữ tham chiếu node đã xoá sẽ báo lỗi
	var scene_id := _scene().get_instance_id()
	var started := Time.get_ticks_msec()
	player.health.take_damage(player.health.current_health)
	var ok := await _until(func() -> bool: return _scene() != null and _scene().get_instance_id() != scene_id 		and not SceneManager.is_busy() and _zone_ready(), 30000)
	await _frames(30)
	_set_god_mode()
	return Time.get_ticks_msec() - started if ok else -1


func _soul_sequence() -> void:
	var sequence := _scene().get_node_or_null(^"WindSoulSequence")
	if sequence == null:
		_expect(false, "R8 có cảnh hồn ở tier 3")
		return
	sequence.set(&"phase_time_scale", 0.25)
	var shots: Array[StringName] = []
	var rooms_seen := {}
	sequence.shot_started.connect(func(shot: StringName) -> void:
		shots.append(shot)
		var view: Node = sequence.get(&"wolf_room") if shot == &"wolf" else (sequence.get(&"bear_room") if shot == &"bear" else null)
		if view:
			rooms_seen[shot] = view.get_child_count() == 1 and (view.get_child(0) as Node3D).is_visible_in_tree())
	var begun: bool = sequence.call(&"try_begin", _player())
	_expect(begun, "R8 đủ 3 cờ thì cảnh hồn chạy")
	var done := await _until(func() -> bool: return GameState.has_flag(PORTAL_FLAG) and _player().controls_enabled, 60000)
	_expect(done, "R8 cảnh hồn chạy xong, mở cổng, trả điều khiển")
	_expect(shots.has(&"wolf") and shots.has(&"bear"), "R8 có cảnh quay phòng sói và phòng gấu (%s)" % [shots])
	_expect(rooms_seen.get(&"wolf", false) and rooms_seen.get(&"bear", false), "R8 phòng sói / gấu đã được tải và hiện lúc quay")
	await _frames(5)
	var wolf: Node = sequence.get(&"wolf_room")
	_expect(wolf != null and wolf.get_child_count() == 0, "R8 xong cảnh thì gỡ phòng mượn")
	# Phòng nền bên cạnh cũng phải gỡ, biển (TierZone đang ẩn) trả lại trạng thái ẩn
	var backdrop: Array = sequence.get(&"wolf_backdrop")
	var leftovers: int = 0
	for item: Node3D in backdrop:
		if item is RemoteRoomView:
			leftovers += item.get_child_count()
		elif item.visible:
			leftovers += 1
	_expect(not backdrop.is_empty() and leftovers == 0, "R8 xong cảnh thì gỡ phòng nền, ẩn lại biển (%d sót)" % leftovers)


# ---------- Tiện ích ----------

func _change(path: String, spawn_id: StringName) -> int:
	var started := Time.get_ticks_msec()
	SceneManager.change_zone(path, spawn_id)
	await _wait_zone_ready()
	return Time.get_ticks_msec() - started


func _wait_zone_ready() -> void:
	await get_tree().process_frame
	await _until(func() -> bool: return not SceneManager.is_busy() and _zone_ready(), 120000)
	await _frames(20)


func _zone_ready() -> bool:
	var zone := _scene() as ZoneRoot
	return zone != null and zone.is_combat_ready()


func _scene() -> Node:
	return get_tree().current_scene


func _zone_path() -> String:
	return _scene().scene_file_path if _scene() else ""


func _player() -> Player:
	return _scene().get_node_or_null(^"Player") as Player


func _teleport(at: Vector3) -> void:
	var player := _player()
	if player:
		player.teleport(at + Vector3(0, 0.2, 0))


func _point(id: StringName) -> Node3D:
	for node: Node in get_tree().get_nodes_in_group(SpawnPoint.GROUP):
		if (node as SpawnPoint).spawn_id == id and _scene().is_ancestor_of(node):
			return node as Node3D
	return null


func _near_spawn(id: StringName) -> bool:
	var spawn := _point(id)
	var player := _player()
	return spawn != null and player != null and player.global_position.distance_to(spawn.global_position) < 2.5


## Dịch chuyển tới điểm, chờ rơi xuống: còn đứng trên sàn và không bị tải lại khu (rơi vực) thì đạt
func _stand_at(id: StringName) -> bool:
	var spawn := _point(id)
	if spawn == null:
		return false
	var scene := _scene()
	_teleport(spawn.global_position)
	await _frames(45)
	return _scene() == scene and _player().is_on_floor() and _player().global_position.distance_to(spawn.global_position) < 3.0


func _touch_checkpoint(id: StringName) -> bool:
	var spawn := _point(id)
	if spawn == null:
		return false
	_teleport(spawn.global_position + Vector3(0.6, 0, 0.6))
	await _frames(30)
	return GameState.get_checkpoint_zone() == _zone_path() and GameState.get_checkpoint_spawn_id() == id


func _set_god_mode(on: bool = true) -> void:
	var dev := get_node_or_null(^"/root/Dev")
	if dev == null:
		return
	for cheat: Variant in dev.get(&"cheats"):
		if cheat.get(&"title") == "Bất tử" and cheat.get(&"enabled") != on:
			cheat.set(&"enabled", on)
			cheat.call(&"apply", dev)


func _frame_spikes(frames: int) -> Array:
	var worst := 0.0
	var over := 0
	var last := Time.get_ticks_usec()
	for i in frames:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var dt := (now - last) / 1000.0
		last = now
		worst = maxf(worst, dt)
		if dt > 50.0:
			over += 1
	return [worst, over]


func _until(condition: Callable, timeout_ms: int) -> bool:
	var deadline := Time.get_ticks_msec() + timeout_ms
	while Time.get_ticks_msec() < deadline:
		if condition.call():
			return true
		await get_tree().process_frame
	return false


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _expect(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		print("FAIL: %s" % what)
	else:
		print("PASS: %s" % what)


func _finish() -> void:
	for line in _report:
		print("ĐO: %s" % line)
	print("TIER ROUTE RESULT: %s" % ("OK (%d checks)" % _checks if _failed == 0 else "%d FAIL / %d" % [_failed, _checks]))
	get_tree().quit(1 if _failed > 0 else 0)
