extends Node
## Test tự đi hết tuyến map Băng tier 2 (docs/map_building_rules.md mục 6.1). Người chơi đi bằng phím di chuyển thật
## (va chạm thật), bấm tương tác bằng phím "interact" thật. Trận đánh: vào vùng kích hoạt thật, quái bị hạ bằng
## take_damage (đánh nhau đã có test riêng của từng loại quái), kiểm rào chặn dâng / hạ và cờ thắng trận.
## Tuyến: C1 (checkpoint) -> C2 (trận 2 đợt) -> C3 (cửa băng đóng chặn) -> quay về C1 -> C4 (trận) -> C5 (lính canh)
## -> C6 (bật nguồn, phá vách tắt, đi thử đường tắt) -> C5 (xoay 3 gương, phá vách tây) -> tia tới bệ nhận, cửa C3 mở
## -> C3 -> C7 (checkpoint, trận 3 đợt, lan can hồ chặn) -> C8 -> C9 (checkpoint, trận boss tạm).
## Chưa có cổng sang tier 3 (người dùng chốt nối sau) nên dừng ở C9.
## Save: thư mục riêng user://test_ice_t2/ + chặn ghi, không đụng save thật.
## Chạy: godot --headless --path . res://tests/levels/ice_tier_2/full_route_test.tscn

const LEVEL_PATH := "res://levels/zone_3_ice/tier_2/tier_2.tscn"
const T2 := "zone_3_ice.t2."
## Đứng cách đích dưới mức này thì coi là tới (m)
const REACH: float = 0.6

var _failed: bool = false
var _level: ZoneRoot
var _player: Player


func _ready() -> void:
	if GameState.progress_changed.is_connected(SaveManager.save_game):
		GameState.progress_changed.disconnect(SaveManager.save_game)
	if GameState.progress_committed.is_connected(SaveManager.save_game):
		GameState.progress_committed.disconnect(SaveManager.save_game)
	SaveManager.use_storage_dir("user://test_ice_t2/")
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
	_check(_near(_player.global_position, Vector3(0, 0, 5), 1.0), "vào khu: player ở StartSpawn C1 (%s)" % _player.global_position)

	# ---- C1 ----
	await _go([Vector3(-6, 0, 2.5)], "C1 tới checkpoint")
	_check(GameState.get_checkpoint_spawn_id() == StringName(T2 + "hub"), "C1 chạm checkpoint 1 (%s)" % GameState.get_checkpoint_spawn_id())

	# ---- C2 ----
	await _go([Vector3(0, 0, -4), Vector3(0, 0, -16), Vector3(0, 0, -24)], "C1 -> hầm -> C2")
	await _fight("Room02IcicleHall", 2)

	# ---- C3: cửa băng đóng ----
	await _go([Vector3(0, 0, -44), Vector3(0, 0, -58), Vector3(0, 0, -70)], "C2 -> hầm -> C3")
	await _walk_to(Vector3(0, 0, -80), 2.5)
	_check(_player.global_position.z > -74.3, "C3 cửa băng đóng chặn lối bắc (z %.2f)" % _player.global_position.z)

	# ---- về C1 -> C4 ----
	await _go([Vector3(0, 0, -58), Vector3(0, 0, -44), Vector3(0, 0, -14), Vector3(0, 0, -2), Vector3(10, 0, 0),
			Vector3(16, 0, 0), Vector3(24, 0, -6)], "C3 -> C1 -> hầm đông -> C4")
	await _fight("Room04Tunnel", 1)

	# ---- C5 lính canh ----
	await _go([Vector3(22, 0, -8), Vector3(20.5, 0, -12), Vector3(20.5, 0, -21), Vector3(24, 0, -24),
			Vector3(24, 0, -30), Vector3(24, 0, -40)], "C4 -> hầm bắc -> C5")
	await _fight("Room05MirrorCourt", 1, "Guards", false)

	# ---- C6: bật nguồn + đường tắt ----
	await _go([Vector3(34, 0, -38), Vector3(40, 0, -36), Vector3(40, 0, -28), Vector3(40, 0, -22)], "C5 -> hầm -> C6")
	var source := _level.find_child("LightSource", true, false) as LightSource
	_check(not source.is_on(), "C6 nguồn chưa bật")
	await _walk_to(Vector3(40, 0, -19), 1.5)
	await _press_interact()
	await _secs(0.3)
	_check(GameState.has_flag(StringName(T2 + "light_source_on")) and source.is_on(), "C6 bấm bệ: nguồn bật")
	_check(source.get_path_points().size() >= 3, "C6 tia ra khỏi phòng, chạm gương M1 (%d điểm)" % source.get_path_points().size())
	await _go([Vector3(37, 0, -21), Vector3(36.3, 0, -20.3)], "C6 tới vách tắt")
	await _press_interact()
	await _secs(1.5)
	_check(GameState.has_flag(StringName(T2 + "c6_shortcut")), "C6 bấm vách tắt: đặt cờ")
	await _go([Vector3(27, 0, -20)], "C6 -> đường tắt -> C4")
	_check(_player.global_position.x < 29.0, "đường tắt mở: sang được C4 (x %.2f)" % _player.global_position.x)
	await _go([Vector3(37, 0, -21), Vector3(40, 0, -23), Vector3(40, 0, -30), Vector3(40, 0, -40)], "C4 -> đường tắt -> C6 -> C5")

	# ---- C5: xoay gương ----
	await _turn_mirror("MirrorM1", [Vector3(41.5, 0, -46), Vector3(41.5, 0, -51)])
	await _turn_mirror("MirrorM2", [Vector3(41.5, 0, -46), Vector3(31.5, 0, -46), Vector3(31.5, 0, -51)])
	await _turn_mirror("MirrorM3", [Vector3(31.5, 0, -63)])
	var receiver := _level.find_child("Receiver", true, false) as LightReceiver
	var west := _level.find_child("WestWall", true, false) as IceLightDoor
	_check(west.get_node_or_null(^"InteractableComponent") == null, "C5 vách tây không có nút phá tay")
	await _secs(0.6)
	_check(not GameState.has_flag(StringName(T2 + "c5_wall")) and not receiver.is_lit(),
			"C5 tia đỏ mới chạm vách tây: chưa tan, chưa tới bệ nhận")
	await _secs(3.0)
	_check(GameState.has_flag(StringName(T2 + "c5_wall")), "C5 tia đỏ chiếu đủ lâu: vách tây tan (đặt cờ)")
	await _go([Vector3(31.5, 0, -60), Vector3(17, 0, -60), Vector3(16.3, 0, -64)], "C5 tới vách tây đã tan")
	_check(receiver.is_lit() and receiver.is_solved(), "tia qua 3 gương sang C3 tới bệ nhận, giải xong")
	var door := _level.find_child("LightDoor", true, false) as IceLightDoor
	_check(door.is_open() and GameState.has_flag(StringName(T2 + "light_door")), "cửa băng C3 mở")

	# ---- C3 -> C7 ----
	await _go([Vector3(11, 0, -64), Vector3(7, 0, -60), Vector3(0, 0, -62), Vector3(0, 0, -72), Vector3(0, 0, -80),
			Vector3(-3.5, 0, -84)], "C5 -> vách đã phá -> C3 -> cửa băng -> C7")
	_check(GameState.get_checkpoint_spawn_id() == StringName(T2 + "lake"), "C7 chạm checkpoint 2 (%s)" % GameState.get_checkpoint_spawn_id())
	await _go([Vector3(0, 0, -88)], "C7 vào trận")
	await _fight("Room07Lake", 3)
	await _go([Vector3(-4, 0, -92)], "C7 tới mép hồ")
	await _walk_to(Vector3(-10, 0, -92), 2.0)
	_check(_player.global_position.x > -6.6, "C7 lan can chặn, không xuống hồ (x %.2f)" % _player.global_position.x)

	# ---- C8 -> C9 ----
	await _go([Vector3(0, 0, -92), Vector3(0, 0, -101), Vector3(0, 0, -108), Vector3(0, 0, -112), Vector3(2.5, 0, -114),
			Vector3(2.5, 0, -118.5), Vector3(0, 0, -121.5), Vector3(0, 0, -128), Vector3(6, 0, -133)], "C7 -> C8 lửa trại -> C9")
	_check(GameState.get_checkpoint_spawn_id() == StringName(T2 + "boss"), "C9 chạm checkpoint 3 (%s)" % GameState.get_checkpoint_spawn_id())
	await _go([Vector3(0, 0, -138)], "C9 vào trận")
	await _fight("Room09Boss", 2)
	_finish()


# ---------- bước tuyến ----------
func _go(points: Array[Vector3], label: String) -> void:
	for p: Vector3 in points:
		_player.health.heal_full()
		var ok := await _walk_to(p, 10.0)
		if not ok:
			_check(false, "%s: kẹt trên đường tới %s (đang ở %s)" % [label, p, _player.global_position])
			_player.teleport(p + Vector3(0, 0.1, 0))
			await _frames(5)
			return
	_check(true, label)


func _fight(room: String, waves: int, enc_name: String = "Encounter", has_barriers: bool = true) -> void:
	var room_node := _level.find_child(room, true, false)
	var enc := room_node.get_node(NodePath(enc_name)) as Encounter
	var cleared: Array[bool] = [false]
	enc.cleared.connect(func() -> void: cleared[0] = true, CONNECT_ONE_SHOT)
	var t := 0.0
	while not enc.is_running() and not cleared[0] and t < 3.0:
		await _frames(1)
		t += get_physics_process_delta_time()
	_check(enc.is_running(), "%s: trận bắt đầu khi player bước vào" % room)
	var barriers: Array[IceCombatBarrier] = []
	for c: Node in room_node.get_children():
		if c is IceCombatBarrier:
			barriers.append(c as IceCombatBarrier)
	if has_barriers:
		await _secs(0.6)
		_check(not barriers.is_empty() and barriers.all(func(b: IceCombatBarrier) -> bool: return b.is_raised()),
				"%s: %d rào chặn dâng lên" % [room, barriers.size()])
	var started_waves: Array[int] = [1]
	if enc is WaveEncounter:
		(enc as WaveEncounter).wave_started.connect(func(_i: int) -> void: started_waves[0] += 1)
	t = 0.0
	while not cleared[0] and t < 40.0:
		_player.health.heal_full()
		for e: Enemy in _enemies_under(enc):
			if not e.is_dead():
				e.health.take_damage(999999)
		await _secs(0.4)
		t += 0.4
	_check(cleared[0] and GameState.has_flag(enc.persistent_id), "%s: hạ hết quái, thắng trận (cờ %s)" % [room, enc.persistent_id])
	if enc is WaveEncounter:
		_check(started_waves[0] >= waves, "%s: đủ %d đợt (%d)" % [room, waves, started_waves[0]])
	if has_barriers:
		await _secs(1.0)
		_check(barriers.all(func(b: IceCombatBarrier) -> bool: return not b.is_raised()), "%s: thắng xong rào hạ, mở lối" % room)


func _turn_mirror(mirror_name: String, path: Array[Vector3]) -> void:
	var mirror := _level.find_child(mirror_name, true, false) as IceMirror
	await _go(path, "C5 tới gương " + mirror_name)
	var presses := 0
	while mirror.get_step() % 4 != 3 and presses < 8:
		await _press_interact()
		await _secs(0.45)
		presses += 1
	_check(mirror.get_step() % 4 == 3, "C5 bấm %d lần: %s về nấc đúng (%d)" % [presses, mirror_name, mirror.get_step()])


func _enemies_under(n: Node) -> Array[Enemy]:
	var out: Array[Enemy] = []
	var stack: Array[Node] = [n]
	while not stack.is_empty():
		var c: Node = stack.pop_back()
		if c is Enemy:
			out.append(c as Enemy)
		stack.append_array(c.get_children())
	return out


# ---------- điều khiển ----------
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


# ---------- tiện ích ----------
func _finish() -> void:
	print("ICE_T2_FULL_ROUTE " + ("FAILED" if _failed else "PASSED"))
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
