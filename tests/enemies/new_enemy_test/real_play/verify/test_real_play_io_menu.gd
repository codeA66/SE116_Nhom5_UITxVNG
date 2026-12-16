extends Node
## TDD cho menu I & O trong phòng Chơi thật (RealPlaySession):
## - Tự bind boss mặc định của phòng ngay khi vào và nạp đủ chiêu thức vào Menu O (kể cả boss đứng chờ PROCESS_MODE_DISABLED).
## - Bật/tắt AI trong Menu O đánh thức / đóng băng boss mặc định mượt mà mà không kích trùng cắt cảnh.
## - Spawn boss từ Menu I thay thế hoàn toàn boss mặc định của phòng (luôn đúng 1 boss, không bao giờ 2 boss).
## - Dọn phòng xóa sạch cả boss spawn và boss mặc định của phòng.
## - Bước vào trigger bình thường vẫn chạy trận thật & tự bind boss cho Menu O.

const SABRETOOTH_PATH := "res://entities/bosses/fire/fire_sabretooth.tscn"
const PYRALON_PATH := "res://entities/bosses/fire/pyralon.tscn"

var _fails: int = 0
var _detached: bool = false
var _saved_fade: float = 0.25


func _ready() -> void:
	if GameState.progress_changed.is_connected(SaveManager.save_game):
		GameState.progress_changed.disconnect(SaveManager.save_game)
	if GameState.progress_committed.is_connected(SaveManager.save_game):
		GameState.progress_committed.disconnect(SaveManager.save_game)
	call_deferred(&"_detach_and_run")


func _detach_and_run() -> void:
	if _detached:
		return
	_detached = true
	var root := get_tree().root
	if get_parent() != root:
		reparent(root, false)
	var tree := root.get_tree()
	_saved_fade = SceneManager.fade_duration
	SceneManager.fade_duration = 0.01
	await _run_tests()
	_cleanup_session()
	SceneManager.fade_duration = _saved_fade
	print("RESULT fails=%d" % _fails)
	tree.quit(0 if _fails == 0 else 1)


func _cleanup_session() -> void:
	var session := get_tree().root.get_node_or_null(^"RealPlaySession") as RealPlaySession
	if is_instance_valid(session):
		session._close_catalog()
		session._teardown_lab_menu()
		session.queue_free()


func _launch_preset(preset_id: StringName, extra_set_flags: Array[StringName] = []) -> RealPlaySession:
	_cleanup_session()
	await _wait_frames(3)
	var preset := _find_preset(preset_id)
	_check(preset != null, "Tìm thấy preset %s" % preset_id)
	if preset == null:
		return null
	var copy := RealBossPreset.new()
	copy.id = preset.id
	copy.title = preset.title
	copy.subtitle = preset.subtitle
	copy.zone_group = preset.zone_group
	copy.zone_path = preset.zone_path
	copy.spawn_id = preset.spawn_id
	copy.anchor_node_path = preset.anchor_node_path
	copy.fallback_anchor_path = preset.fallback_anchor_path
	copy.anchor_offset = preset.anchor_offset
	copy.fallback_offset = preset.fallback_offset
	copy.facing = preset.facing
	copy.weapons = preset.weapons.duplicate()
	copy.abilities = preset.abilities.duplicate()
	copy.charms = preset.charms.duplicate()
	copy.set_flags = preset.set_flags.duplicate()
	copy.clear_flags = preset.clear_flags.duplicate()
	copy.boss_hint_path = preset.boss_hint_path
	for fl: StringName in extra_set_flags:
		if not copy.set_flags.has(fl):
			copy.set_flags.append(fl)
		copy.clear_flags.erase(fl)

	var session := RealPlaySession.launch(get_tree(), copy, false)
	var timer := 0.0
	while timer < 20.0:
		await get_tree().process_frame
		timer += get_process_delta_time()
		var scene := get_tree().current_scene
		if scene != null and scene.scene_file_path == copy.zone_path and not SceneManager.is_busy() and not session.is_warping():
			break
	await _wait_frames(4)
	return session


func _find_preset(preset_id: StringName) -> RealBossPreset:
	for p: RealBossPreset in RealBossCatalog.get_presets():
		if p.id == preset_id:
			return p
	return null


func _run_tests() -> void:
	await _tc1_default_room_boss_bound_and_ai_toggle()
	await _tc2_spawn_replaces_default_boss_only_one_boss()
	await _tc3_clear_removes_spawned_and_default_boss()
	await _tc4_walk_in_trigger_binds_boss_and_keeps_real_fight()


func _tc1_default_room_boss_bound_and_ai_toggle() -> void:
	# Pyralon (BossFight visible_before_start = true -> PROCESS_MODE_DISABLED khi vừa vào)
	var session := await _launch_preset(&"pyralon")
	var arena := get_tree().current_scene
	var fight := arena.get_node_or_null(^"PyralonFight") as BossFight
	_check(fight != null and fight.boss is Pyralon, "TC1a: Phòng Pyralon có boss mặc định đứng sẵn")
	if session == null or fight == null or fight.boss == null:
		return

	_check(fight.boss.process_mode == Node.PROCESS_MODE_DISABLED, "TC1b: trước khi đánh thức, boss mặc định vẫn giữ ngủ yên không hỏng walk-in")
	_check(session._controlled == fight.boss, "TC1c: RealPlaySession tự bind sẵn boss mặc định ngay khi vào phòng")
	_check(session._menu != null and session._menu._moves.item_count > 1, "TC1d: Menu O của Pyralon có danh sách chiêu (%d mục)" % (session._menu._moves.item_count if session._menu else 0))

	# Mở menu O (tương đương nhấn O) và bật AI -> boss phải tỉnh dậy thật sự!
	session._toggle_clips_bar()
	_check(session._menu._moves.item_count > 1, "TC1e: mở Menu O giữ đủ danh sách chiêu thức Pyralon")
	session._on_ai_changed(true)
	await _wait_frames(3)
	_check(fight.boss.process_mode == Node.PROCESS_MODE_INHERIT, "TC1f: Bật AI đưa boss từ DISABLED sang INHERIT")
	_check(fight.boss.is_physics_processing() and not (fight.boss as Enemy).is_dormant(), "TC1g: Bật AI đánh thức vật lý và thoát dormant")
	_check((fight.boss as Enemy).target != null, "TC1h: Bật AI gán mục tiêu player cho boss")

	# Tắt AI -> đóng băng boss & khóa sát thương thử nghiệm
	session._on_ai_changed(false)
	await _wait_frames(3)
	_check(not fight.boss.is_physics_processing() and (fight.boss as Enemy).hurtbox.invulnerable, "TC1i: Tắt AI dừng vật lý và bật bất tử để test clip/chiêu")

	# WarElephant (cùng pattern BossFight visible_before_start = true)
	var ele_session := await _launch_preset(&"war_elephant")
	var ele_arena := get_tree().current_scene
	var ele_fight := ele_arena.get_node_or_null(^"ElephantFight") as BossFight
	_check(ele_fight != null and ele_fight.boss is WarElephant, "TC1j: Phòng Voi có boss mặc định")
	_check(ele_session != null and ele_session._controlled == ele_fight.boss, "TC1k: RealPlaySession tự bind sẵn Voi mặc định")
	_check(ele_session != null and ele_session._menu != null and ele_session._menu._moves.item_count > 1, "TC1l: Menu O của Voi có đủ chiêu (%d mục)" % (ele_session._menu._moves.item_count if ele_session and ele_session._menu else 0))


func _tc2_spawn_replaces_default_boss_only_one_boss() -> void:
	var session := await _launch_preset(&"pyralon")
	var arena := get_tree().current_scene
	var fight := arena.get_node_or_null(^"PyralonFight") as BossFight
	var sabretooth_scene := load(SABRETOOTH_PATH) as PackedScene
	var pyralon_scene := load(PYRALON_PATH) as PackedScene
	if session == null or fight == null or sabretooth_scene == null or pyralon_scene == null:
		_check(false, "TC2: đủ dữ liệu test spawn")
		return

	session._on_spawn_selected(sabretooth_scene)
	await _wait_frames(4)
	var live_enemies := _live_enemies()
	_check(live_enemies.size() == 1, "TC2a: Spawn từ Menu I thay thế boss mặc định -> chỉ có đúng 1 boss trong phòng (thực tế: %d)" % live_enemies.size())
	_check(session._controlled is FireSabretooth, "TC2b: _controlled là Hổ mới spawn")
	_check(fight.boss == null, "TC2c: Boss mặc định của BossFight đã được dọn sạch")
	_check(session._menu != null and session._menu._moves.item_count > 1, "TC2d: Boss mới spawn từ I có đủ chiêu trong Menu O (%d mục)" % (session._menu._moves.item_count if session._menu else 0))

	# Spawn lần thứ 2 -> vẫn chỉ có đúng 1 boss
	session._on_spawn_selected(pyralon_scene)
	await _wait_frames(4)
	live_enemies = _live_enemies()
	_check(live_enemies.size() == 1, "TC2e: Spawn lần 2 từ Menu I thay thế con trước -> chỉ có đúng 1 boss (thực tế: %d)" % live_enemies.size())
	_check(session._controlled is Pyralon, "TC2f: _controlled chuyển sang Pyralon mới spawn")


func _tc3_clear_removes_spawned_and_default_boss() -> void:
	var session := await _launch_preset(&"pyralon")
	var arena := get_tree().current_scene
	var fight := arena.get_node_or_null(^"PyralonFight") as BossFight
	if session == null or fight == null:
		_check(false, "TC3: đủ dữ liệu test dọn phòng")
		return

	# Dọn ngay khi phòng đang chỉ có boss mặc định (chưa spawn con nào từ I)
	session._on_clear_selected()
	await _wait_frames(4)
	_check(_live_enemies().is_empty(), "TC3a: Dọn phòng xóa sạch cả boss mặc định (còn %d)" % _live_enemies().size())
	_check(session._controlled == null and fight.boss == null, "TC3b: _controlled == null và fight.boss == null")

	# Spawn rồi dọn lại một lần nữa
	session._on_spawn_selected(load(SABRETOOTH_PATH) as PackedScene)
	await _wait_frames(3)
	_check(_live_enemies().size() == 1, "TC3c: Spawn lại sau Dọn phòng có 1 boss")
	session._on_clear_selected()
	await _wait_frames(4)
	_check(_live_enemies().is_empty() and session._controlled == null, "TC3d: Dọn phòng lần 2 xóa sạch (còn %d)" % _live_enemies().size())


func _tc4_walk_in_trigger_binds_boss_and_keeps_real_fight() -> void:
	var session := await _launch_preset(&"pyralon", [&"zone_2_fire.t3.pyralon_intro_seen"])
	var arena := get_tree().current_scene
	var fight := arena.get_node_or_null(^"PyralonFight") as BossFight
	var inside := arena.get_node_or_null(^"Anchors/ArenaInside") as Node3D
	var player := session._find_player() if session != null else null
	if session == null or fight == null or inside == null or player == null:
		_check(false, "TC4: đủ dữ liệu test walk-in")
		return

	player.teleport(inside.global_position, Vector3.FORWARD)
	await _wait_time(0.45)
	_check(fight.is_running() and is_instance_valid(fight.boss), "TC4a: Đi bộ vào trigger bình thường vẫn chạy trận BossFight thật")
	_check(session._controlled == fight.boss and session._ai_enabled, "TC4b: Sau khi trận chạy, Menu O tự đồng bộ đang Bật AI đúng với boss thật")


func _live_enemies() -> Array[Enemy]:
	var result: Array[Enemy] = []
	var scene := get_tree().current_scene
	if scene == null:
		return result
	for node: Node in scene.find_children("*", "Enemy", true, false):
		var e := node as Enemy
		if is_instance_valid(e) and not e.is_queued_for_deletion() and not e.is_dead():
			result.append(e)
	return result


func _wait_frames(count: int) -> void:
	for _i: int in count:
		await get_tree().process_frame


func _wait_time(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		_fails += 1
