extends Node
## Test hồi quy lỗi xoay ngược 180° trong phòng thử Boss Gió (WindBossLab) và phòng AnimationLab.
## Chạy headless:
##   godot --headless --path . res://tests/enemies/new_enemy_test/wind_boss_lab/verify/test_wind_boss_lab.tscn
##
## ===== USE CASE =====
## UC1  Vào phòng thử Boss Gió và spawn boss/quái bất kỳ: anchor không xoay, boss/quái sinh ra quay mặt đúng về phía player.
## UC2  Bật AI cho quái vừa spawn: quái quay đầu nhìn đúng player và lao/di chuyển tiến về phía player (không đi ngược).
## UC3  Kể cả khi spawn_point_override bị xoay góc bất kỳ (180°, 90°, -135°), AnimationLab vẫn cô lập gốc _slot ở Basis.IDENTITY để quái không bị lật hướng.
## UC4  Phòng AnimationLab chuẩn trong new_enemy_test.tscn không bị ảnh hưởng khi vào thử quái.
##
## ===== TEST CASE =====
## TC1 (UC1)  Anchors/BossSpawn trong wind_boss_lab.tscn có global_basis == Basis.IDENTITY.
## TC2 (UC1)  Spawn AshwingDrake qua BossLab._replace_enemy: _slot và enemy giữ Basis.IDENTITY, model.global_basis.z hướng về player (dot > 0.99).
## TC3 (UC2)  Đặt player phía trước BossSpawn (+10 m), spawn Werewolf và bật AI -> sau 35 frame vật lý, quái tiến gần player (> 0.5 m), mặt nhìn player và hướng chạy cùng chiều mặt (dot > 0.9).
## TC4 (UC3)  Xoay BossSpawn lần lượt PI, PI * 0.5, -2.356194 rad rồi spawn -> mỗi lần _slot vẫn giữ Basis.IDENTITY, đúng vị trí BossSpawn, làm con trực tiếp của BossLab và mặt hướng về player (dot > 0.99).
## TC5 (UC4)  Nạp new_enemy_test.tscn, đặt player tới Arrival, spawn qua AnimationLab -> _slot đúng vị trí EnemySpawn, giữ Basis.IDENTITY và quay mặt về player (dot > 0.99).

const WIND_BOSS_LAB_PATH := "res://tests/enemies/new_enemy_test/wind_boss_lab/wind_boss_lab.tscn"
const NEW_ENEMY_TEST_PATH := "res://tests/enemies/new_enemy_test/new_enemy_test.tscn"
const ASHWING_PATH := "res://entities/bosses/dragons/ashwing_drake.tscn"
const BEAR_PATH := "res://entities/enemies/wildlife/armored_polar_bear/armored_polar_bear.tscn"
const WOLF_PATH := "res://entities/enemies/wildlife/werewolf/werewolf.tscn"

var _fails: int = 0


func _ready() -> void:
	if GameState.progress_changed.is_connected(SaveManager.save_game):
		GameState.progress_changed.disconnect(SaveManager.save_game)
	if GameState.progress_committed.is_connected(SaveManager.save_game):
		GameState.progress_committed.disconnect(SaveManager.save_game)
	_run.call_deferred()


func _run() -> void:
	var ashwing_scene: PackedScene = load(ASHWING_PATH) as PackedScene
	var bear_scene: PackedScene = load(BEAR_PATH) as PackedScene
	var wolf_scene: PackedScene = load(WOLF_PATH) as PackedScene
	_check(ashwing_scene != null and bear_scene != null and wolf_scene != null, "Nạp được scene AshwingDrake, ArmoredPolarBear và Werewolf")
	if ashwing_scene == null or bear_scene == null or wolf_scene == null:
		_finish()
		return

	var lab_root: Node3D = await _instantiate_scene(WIND_BOSS_LAB_PATH)
	_check(lab_root != null, "Nạp được wind_boss_lab.tscn")
	if lab_root == null:
		_finish()
		return

	var boss_lab: Node = lab_root.get_node_or_null("BossLab")
	var boss_spawn: Marker3D = lab_root.get_node_or_null("Anchors/BossSpawn") as Marker3D
	var lab_player: Player = lab_root.get_node_or_null("Player") as Player
	_check(boss_lab != null and boss_spawn != null and lab_player != null, "Đủ node BossLab, BossSpawn, Player")
	if boss_lab == null or boss_spawn == null or lab_player == null:
		await _free_scene(lab_root)
		_finish()
		return

	# TC1: Anchor không được mang góc xoay vì Character tính model.rotation.y theo hướng thế giới.
	_check(boss_spawn.global_basis.is_equal_approx(Basis.IDENTITY), "TC1 BossSpawn.global_basis == Basis.IDENTITY")

	# TC2: Spawn boss AshwingDrake và kiểm tra hướng nhìn về Player.
	var ashwing: Enemy = await _spawn_in_lab(boss_lab, ashwing_scene)
	var ashwing_slot: Node3D = boss_lab.get("_slot") as Node3D
	_check(ashwing != null and ashwing_slot != null, "TC2 Spawn được AshwingDrake")
	if ashwing != null and ashwing_slot != null:
		_check(ashwing_slot.global_basis.is_equal_approx(Basis.IDENTITY), "TC2 _slot.global_basis == Basis.IDENTITY")
		_check(ashwing.global_basis.is_equal_approx(Basis.IDENTITY), "TC2 enemy.global_basis == Basis.IDENTITY")
		_check(boss_lab.is_ancestor_of(ashwing), "TC2 BossLab là tổ tiên của enemy")
		var dot_ashwing: float = _flat_facing(ashwing).dot(_flat_to_target(ashwing, lab_player))
		_check(dot_ashwing > 0.99, "TC2 AshwingDrake quay mặt về phía Player (dot=%.4f)" % dot_ashwing)

	# TC3: Đặt player ở +10 m trước BossSpawn, spawn Werewolf (cận chiến) và bật AI -> quái nhìn đúng & chạy thẳng tới player.
	lab_player.teleport(Vector3(0.0, 0.08, 7.0), Vector3.FORWARD)
	await _frames(3)
	var wolf: Enemy = await _spawn_in_lab(boss_lab, wolf_scene)
	_check(wolf != null, "TC3 Spawn được Werewolf")
	if wolf != null:
		var start_pos: Vector3 = wolf.global_position
		var start_dist: float = _flat_distance(start_pos, lab_player.global_position)
		boss_lab.call("_set_ai", true)
		await _physics_frames(35)
		var end_pos: Vector3 = wolf.global_position
		var end_dist: float = _flat_distance(end_pos, lab_player.global_position)
		var move_delta := Vector3(end_pos.x - start_pos.x, 0.0, end_pos.z - start_pos.z)
		var move_dir: Vector3 = move_delta.normalized() if move_delta.length() > 0.01 else Vector3.ZERO
		var wolf_face: Vector3 = _flat_facing(wolf)
		var to_player: Vector3 = _flat_to_target(wolf, lab_player)
		_check(end_dist < start_dist - 0.5, "TC3 AI tiến gần Player (%.2fm -> %.2fm)" % [start_dist, end_dist])
		_check(wolf_face.dot(to_player) > 0.9, "TC3 Mặt quái hướng về Player (dot=%.4f)" % wolf_face.dot(to_player))
		_check(move_dir.dot(wolf_face) > 0.9, "TC3 Quãng di chuyển cùng chiều mặt nhìn (dot=%.4f)" % move_dir.dot(wolf_face))

	# TC4: Kiểm tra trường hợp cực đoan khi spawn_point_override bị xoay (180°, 90°, -135°).
	var original_rot: Vector3 = boss_spawn.rotation
	for angle: float in [PI, PI * 0.5, -2.356194]:
		boss_spawn.rotation = Vector3(0.0, angle, 0.0)
		var rotated_enemy: Enemy = await _spawn_in_lab(boss_lab, bear_scene)
		var slot: Node3D = boss_lab.get("_slot") as Node3D
		var deg: int = roundi(rad_to_deg(angle))
		var ok_slot: bool = slot != null and slot.global_basis.is_equal_approx(Basis.IDENTITY)
		var ok_pos: bool = slot != null and slot.global_position.distance_to(boss_spawn.global_position) < 0.01
		var ok_face: bool = rotated_enemy != null and _flat_facing(rotated_enemy).dot(_flat_to_target(rotated_enemy, lab_player)) > 0.99
		_check(ok_slot and rotated_enemy != null and boss_lab.is_ancestor_of(rotated_enemy) and ok_pos and ok_face,
			"TC4 Cô lập hướng khi BossSpawn xoay %d°" % deg)
	boss_spawn.rotation = original_rot
	await _free_scene(lab_root)

	# TC5: Kiểm tra không làm hỏng AnimationLab chuẩn trong new_enemy_test.tscn.
	var test_arena: Node3D = await _instantiate_scene(NEW_ENEMY_TEST_PATH)
	_check(test_arena != null, "TC5 Nạp được new_enemy_test.tscn")
	if test_arena != null:
		var anim_lab: Node = test_arena.get_node_or_null("AnimationLab")
		var arena_player: Player = test_arena.get_node_or_null("Player") as Player
		var arrival: Marker3D = test_arena.get_node_or_null("AnimationLab/Arrival") as Marker3D
		var enemy_spawn: Marker3D = test_arena.get_node_or_null("AnimationLab/EnemySpawn") as Marker3D
		if anim_lab != null and arena_player != null and arrival != null and enemy_spawn != null:
			arena_player.teleport(arrival.global_position, arrival.global_basis.z)
			await _frames(3)
			var lab_enemy: Enemy = await _spawn_in_lab(anim_lab, bear_scene)
			var lab_slot: Node3D = anim_lab.get("_slot") as Node3D
			var ok_lab_slot: bool = lab_slot != null and lab_slot.global_basis.is_equal_approx(Basis.IDENTITY)
			var ok_lab_pos: bool = lab_slot != null and lab_slot.global_position.distance_to(enemy_spawn.global_position) < 0.01
			var dot_lab: float = _flat_facing(lab_enemy).dot(_flat_to_target(lab_enemy, arena_player)) if lab_enemy != null else -1.0
			_check(ok_lab_slot and ok_lab_pos and dot_lab > 0.99,
				"TC5 AnimationLab giữ đúng vị trí và hướng mặt về Player (dot=%.4f)" % dot_lab)
		else:
			_check(false, "TC5 Đủ node kiểm tra AnimationLab")
		await _free_scene(test_arena)

	_finish()


func _instantiate_scene(scene_path: String) -> Node3D:
	var packed: PackedScene = load(scene_path) as PackedScene
	if packed == null:
		return null
	var instance: Node3D = packed.instantiate() as Node3D
	if instance == null:
		return null
	get_tree().root.add_child(instance)
	await _frames(4)
	await _physics_frames(2)
	return instance


func _free_scene(node: Node) -> void:
	if not is_instance_valid(node):
		return
	node.queue_free()
	await _frames(3)


func _spawn_in_lab(lab: Node, enemy_scene: PackedScene) -> Enemy:
	lab.call("_replace_enemy", enemy_scene)
	var deadline: int = Time.get_ticks_msec() + 10000
	while bool(lab.get("_swapping")) and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	await _physics_frames(2)
	return lab.get("_controlled") as Enemy


func _flat_facing(enemy: Enemy) -> Vector3:
	var forward := Vector3(enemy.model.global_basis.z.x, 0.0, enemy.model.global_basis.z.z)
	return forward.normalized() if forward.length() > 0.0001 else Vector3.ZERO


func _flat_to_target(from_node: Node3D, to_node: Node3D) -> Vector3:
	var delta := to_node.global_position - from_node.global_position
	delta.y = 0.0
	return delta.normalized() if delta.length() > 0.0001 else Vector3.ZERO


func _flat_distance(a: Vector3, b: Vector3) -> float:
	var delta := b - a
	delta.y = 0.0
	return delta.length()


func _frames(count: int) -> void:
	for _i: int in count:
		await get_tree().process_frame


func _physics_frames(count: int) -> void:
	for _i: int in count:
		await get_tree().physics_frame


func _check(ok: bool, label: String) -> void:
	print("%s %s" % ["PASS" if ok else "FAIL", label])
	if not ok:
		_fails += 1


func _finish() -> void:
	print("WIND BOSS LAB RESULT fails=", _fails)
	get_tree().quit(0 if _fails == 0 else 1)
