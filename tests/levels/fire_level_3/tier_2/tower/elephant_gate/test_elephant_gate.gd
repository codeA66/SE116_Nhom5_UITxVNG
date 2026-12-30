extends Node
## Đỉnh tháp tier 2 (T6) thành chỗ nghỉ: checkpoint + người chèo đò mở cổng sang đấu trường voi (scene riêng).
## Không kiểm trận đánh voi (theo người dùng), chỉ kiểm luồng: T6 -> nói chuyện -> cổng -> dịch chuyển thật tới đấu
## trường -> voi chết -> rơi Bùa Phẫn Nộ + cổng sang tier 3. Đổi khu thật qua SceneManager, save riêng của test.
##
## ===== USE CASE =====
## UC1  T6 không còn trận bò tót; có checkpoint và người chèo đò trong phòng T6; cổng sang đấu trường voi chưa hiện.
## UC2  Nói chuyện với người chèo đò -> cổng hiện (giữ luôn), trỏ tới đấu trường voi. Không hỏi gọi thuyền.
## UC3  Nạp lại tier 2 sau khi đã nói chuyện -> cổng hiện sẵn.
## UC4  Đi bộ thật vào cổng -> dịch chuyển tới đấu trường voi, đứng ở mốc vào.
## UC5  Đấu trường: có trận voi (war_elephant), chưa có Bùa Phẫn Nộ, chưa có cổng tier 3. Voi chết -> lưu
##      level_3.t2_boss_defeated, Bùa Phẫn Nộ rơi ra đất, cổng sang tier 3 hiện ngay.
## UC6  Vào lại đấu trường sau khi thắng: không còn voi, cổng tier 3 hiện sẵn.
##
## ===== TEST CASE =====
## TC1 (UC1)  Tier2Fights/T2BossFight không còn; T6Checkpoint (checkpoint) và T6Keeper (Npc) nằm trong phòng T6;
##            ElephantPortalReveal/Portal chưa trong cây.
## TC2 (UC2)  talk_requested + bấm interact hết câu -> cờ level_3.t2_elephant_gate; Portal trong cây, target_zone là
##            đấu trường voi, target_portal_id = elephant_arena_entry; hộp thoại đóng, trả điều khiển.
## TC3 (UC3)  Đổi khu lại vào tier 2 -> Portal hiện ngay.
## TC4 (UC4)  Đi bộ thật vào Portal -> current_scene là đấu trường voi, player cách mốc elephant_arena_entry < 1 m.
## TC5 (UC5)  ElephantFight là BossFight với boss_scene war_elephant; pickup + cổng tier 3 chưa có; bước vào sân ->
##            trận chạy; boss phát died -> cờ, CharmPickup wrath_charm trong cây, Tier3Portal trong cây trỏ tier 3.
## TC6 (UC6)  Đổi khu lại vào đấu trường -> không có boss, Tier3Portal trong cây.

const TIER_2 := "res://levels/zone_2_fire/tier_2/tier_2.tscn"
const ARENA := "res://levels/zone_2_fire/tier_2/elephant_arena/elephant_arena.tscn"
const TIER_3 := "res://levels/zone_2_fire/level_3/rooms/tier_3/tier_3_walkthrough.tscn"
const ELEPHANT := "res://entities/bosses/fire/war_elephant.tscn"
const GATE_FLAG := &"level_3.t2_elephant_gate"
const BOSS_FLAG := &"level_3.t2_boss_defeated"
## Phòng T6 trong toạ độ thế giới (Rooms / Tier2Links lệch (-206, -4.32, -50.6) so với gốc tier 2):
## tâm (180, 23.68, -52.6), 28 x 28 m; x, z nhỏ nhất / rộng / dài và cao độ sàn
const T6_RECT := Rect2(166.0, -66.6, 28.0, 28.0)
const T6_FLOOR_Y := 24.0
## Đứng gần chỗ đáp T6 (vào tier 2 rồi đưa thẳng lên đây, không leo tháp)
const T6_SPAWN := Vector3(180.0, 24.1, -63.0)

var _fails: int = 0


func _ready() -> void:
	if GameState.progress_changed.is_connected(SaveManager.save_game):
		GameState.progress_changed.disconnect(SaveManager.save_game)
	if GameState.progress_committed.is_connected(SaveManager.save_game):
		GameState.progress_committed.disconnect(SaveManager.save_game)
	_run.call_deferred()


func _run() -> void:
	get_tree().create_timer(240.0, true, true).timeout.connect(func() -> void:
		print("RESULT fails=TIMEOUT")
		get_tree().quit(2))
	var stand_in := Node.new()
	get_tree().root.add_child.call_deferred(stand_in)
	await get_tree().process_frame
	get_tree().current_scene = stand_in
	reparent(get_tree().root)
	GameState.replace_progress(PlayerProgress.new())
	var zone := await _enter(TIER_2, &"start")
	if zone == null:
		_finish()
		return
	var player := zone.get_node("Player") as Player
	player.get_node("HurtboxComponent").set_invincible(9999.0)
	_tc1_summit(zone)
	await _tc2_talk(zone, player)
	zone = await _enter(TIER_2, &"start")
	_check(_portal(zone) != null and _portal(zone).is_inside_tree(), "TC3: vào lại tier 2 -> cổng sang đấu trường voi hiện sẵn")
	await _tc4_walk(zone)
	await _tc5_arena()
	var arena := await _enter(ARENA, &"elephant_arena_entry")
	var fight := arena.get_node_or_null("ElephantFight") as BossFight if arena else null
	_check(fight != null and fight.boss == null, "TC6: vào lại sau khi thắng -> không còn voi")
	_check(_tier3_portal(arena) != null and _tier3_portal(arena).is_inside_tree(), "TC6: cổng sang tier 3 hiện sẵn")
	_finish()


func _finish() -> void:
	print("RESULT fails=%d" % _fails)
	get_tree().quit(0 if _fails == 0 else 1)


func _tc1_summit(zone: Node) -> void:
	_check(zone.get_node_or_null("Tier2Fights/T2BossFight") == null, "TC1: T6 không còn trận bò tót")
	var checkpoint := zone.get_node_or_null("Tier2Links/T6Checkpoint") as Node3D
	_check(checkpoint != null and _in_t6(checkpoint.global_position) and checkpoint.get(&"checkpoint_id") != null, "TC1: có checkpoint trong phòng T6 (%s)" % (checkpoint.global_position if checkpoint else "null"))
	var keeper := zone.get_node_or_null("Tier2Links/T6Keeper") as Npc
	_check(keeper != null and _in_t6(keeper.global_position), "TC1: có người chèo đò trong phòng T6 (%s)" % (keeper.global_position if keeper else "null"))
	_check(zone.get_node_or_null("Tier2Links/ElephantPortalReveal") != null and (_portal(zone) == null or not _portal(zone).is_inside_tree()), "TC1: cổng sang đấu trường voi chưa hiện")


func _tc2_talk(zone: Node, player: Player) -> void:
	var keeper := zone.get_node_or_null("Tier2Links/T6Keeper") as Npc
	if keeper == null:
		return
	player.teleport(keeper.global_position + Vector3(0.0, 0.1, -1.2), Vector3.BACK)
	await _wait(0.4)
	keeper.talk_requested.emit(player)
	await _wait(0.3)
	await _finish_lines(keeper)
	await _wait(0.5)
	_check(GameState.has_flag(GATE_FLAG), "TC2: nói chuyện xong -> lưu cờ mở cổng")
	_check(not keeper.get_dialogue_box().is_open() and player.controls_enabled, "TC2: không hỏi gọi thuyền, hộp thoại đóng, trả điều khiển")
	var portal := _portal(zone)
	_check(portal != null and portal.is_inside_tree(), "TC2: cổng sang đấu trường voi hiện")
	_check(portal != null and portal.target_zone == ARENA and portal.target_portal_id == &"elephant_arena_entry", "TC2: cổng trỏ tới đấu trường voi / elephant_arena_entry")


func _tc4_walk(zone: Node) -> void:
	var portal := _portal(zone)
	var player := zone.get_node("Player") as Player
	if portal == null:
		return
	var inward := -portal.global_basis.z
	player.teleport(portal.global_position - inward * 2.0, inward)
	await _frames(10)
	var t := 0.0
	while t < 3.0 and not SceneManager.is_busy():
		_hold_toward(inward)
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	_release()
	_check(SceneManager.is_busy(), "TC4: đi bộ vào cổng -> bắt đầu dịch chuyển (sau %.2f s)" % t)
	await _wait_idle()
	var arena := get_tree().current_scene
	_check(arena != null and arena.scene_file_path == ARENA, "TC4: đã tới đấu trường voi (%s)" % (arena.scene_file_path if arena else "null"))
	if arena == null:
		return
	var entry := SpawnPoint.find_in(arena, &"elephant_arena_entry")
	var p := arena.get_node_or_null("Player") as Player
	_check(entry != null and p != null and p.global_position.distance_to(entry.global_position) < 1.0, "TC4: player đứng ở mốc vào đấu trường")


func _tc5_arena() -> void:
	var arena := get_tree().current_scene
	if arena == null or arena.scene_file_path != ARENA:
		return
	var fight := arena.get_node_or_null("ElephantFight") as BossFight
	_check(fight != null and fight.boss_scene != null and fight.boss_scene.resource_path == ELEPHANT, "TC5: trận voi dùng war_elephant")
	_check(_charm_drop(arena) == null or not _charm_drop(arena).is_inside_tree(), "TC5: chưa thắng -> chưa có Bùa Phẫn Nộ")
	_check(_tier3_portal(arena) == null or not _tier3_portal(arena).is_inside_tree(), "TC5: chưa thắng -> chưa có cổng tier 3")
	if fight == null:
		return
	var player := arena.get_node("Player") as Player
	player.get_node("HurtboxComponent").set_invincible(9999.0)
	player.teleport((arena.get_node("Anchors/ArenaInside") as Node3D).global_position, Vector3.RIGHT)
	var t := 0.0
	while not fight.is_running() and t < 6.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	_check(fight.is_running() and fight.boss != null, "TC5: bước vào sân -> trận voi bắt đầu")
	if fight.boss == null:
		return
	fight.boss.emit_signal(&"died", fight.boss)
	# Bùa và cổng chờ mưa tiền của voi rơi hết
	await LootShower.when_done(get_tree())
	await _wait(1.0)
	_check(GameState.has_flag(BOSS_FLAG), "TC5: voi chết -> lưu cờ level_3.t2_boss_defeated")
	var drop := _charm_drop(arena)
	_check(drop != null and drop.is_inside_tree() and drop.get(&"charm") != null and (drop.get(&"charm") as CharmData).id == &"wrath_charm", "TC5: Bùa Phẫn Nộ rơi ra đất")
	var portal := _tier3_portal(arena)
	_check(portal != null and portal.is_inside_tree() and portal.target_zone == TIER_3, "TC5: cổng sang tier 3 hiện ngay khi voi chết")


func _enter(path: String, spawn: StringName) -> Node:
	if path == TIER_2 and spawn == &"start":
		pass
	SceneManager.change_zone(path, spawn)
	await _wait_idle()
	var zone := get_tree().current_scene
	_check(zone != null and zone.scene_file_path == path, "Vào được %s" % path)
	if zone != null and path == TIER_2:
		var p := zone.get_node_or_null("Player") as Player
		if p:
			p.teleport(T6_SPAWN, Vector3.BACK)
			await _frames(20)
	return zone


func _portal(zone: Node) -> Portal:
	return zone.get_node_or_null("Tier2Links/ElephantPortalReveal/Portal") as Portal if zone else null


func _tier3_portal(arena: Node) -> Portal:
	return arena.get_node_or_null("ExitReveal/Tier3Portal") as Portal if arena else null


func _charm_drop(arena: Node) -> Node3D:
	return arena.get_node_or_null("ExitReveal/CharmPickup") as Node3D if arena else null


func _in_t6(p: Vector3) -> bool:
	return T6_RECT.has_point(Vector2(p.x, p.z)) and absf(p.y - T6_FLOOR_Y) < 2.0


func _finish_lines(npc: Npc) -> void:
	for index in 20:
		var box := npc.get_dialogue_box()
		if not box.is_open() or box._mode != DialogueBox.Mode.LINES:
			break
		box._reveal_all()
		await _press(&"interact")
		await get_tree().process_frame


func _press(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)
	await get_tree().process_frame
	event = InputEventAction.new()
	event.action = action
	event.pressed = false
	Input.parse_input_event(event)
	await get_tree().process_frame


func _hold_toward(world_dir: Vector3) -> void:
	var d := Vector3(world_dir.x, 0.0, world_dir.z).normalized()
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var cb := cam.global_basis
	var forward := Vector3(-cb.z.x, 0.0, -cb.z.z).normalized()
	var right := Vector3(cb.x.x, 0.0, cb.x.z).normalized()
	_release()
	var x := d.dot(right)
	var y := -d.dot(forward)
	if x > 0.05: Input.action_press(&"move_right", clampf(x, 0.0, 1.0))
	elif x < -0.05: Input.action_press(&"move_left", clampf(-x, 0.0, 1.0))
	if y > 0.05: Input.action_press(&"move_back", clampf(y, 0.0, 1.0))
	elif y < -0.05: Input.action_press(&"move_forward", clampf(-y, 0.0, 1.0))


func _release() -> void:
	for a: StringName in [&"move_right", &"move_left", &"move_forward", &"move_back"]:
		Input.action_release(a)


func _wait_idle() -> void:
	var t := 0.0
	while SceneManager.is_busy() and t < 20.0:
		await get_tree().create_timer(0.1).timeout
		t += 0.1
	await _frames(30)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		_fails += 1
