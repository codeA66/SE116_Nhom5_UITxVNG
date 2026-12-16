extends Node
## UC1 Gặp người giữ đèn. TC1 Hủy giữa chừng, nói hết, quay lại, kiểm tra cổng của tier kia.
## UC2 Đi qua cổng. TC2 Đi bộ từ hành lang tới NPC, qua cổng, chạm vùng chiến đấu.
## UC3 Nhận thưởng. TC3 Thắng, chưa nhặt, nhặt và trở về.
## UC4 Save cũ chưa có cờ NPC. TC4 Phân biệt đã thắng và đã nhặt thưởng.
## UC5 Gọi checkpoint sau khi nói chuyện. TC5 Chưa nói chuyện -> checkpoint ẩn, chạm không lưu; hủy thoại -> vẫn ẩn; nói hết -> trồi lên nhưng chưa tự lưu; chạm vào -> lưu đúng checkpoint_id và tìm thấy SpawnPoint.
## UC6 NPC quay mặt đúng về phía người chơi. TC6 Sau khi lại gần và nói chuyện, hướng nhìn (visual.global_basis.z) hướng thẳng về Foxy (dot > 0.95).

const TIER_PATH: String = "res://levels/zone_1_wind/level_1/tiers/tier_%d.tscn"
const WIND: AbilityData = preload("res://abilities/wind_blast/wind_blast.tres")
const ROOMS: Array[String] = ["RhinoKeeper", "BearKeeper"]
const ARENAS: Array[String] = ["Room08RelicRoom", "T2Room26Treasure"]
const BATTLES: Array[String] = ["WolfFight", "BearFight"]
const PORTALS: Array[StringName] = [&"zone_1_wind.t1.rhino_portal", &"zone_1_wind.t2.bear_portal"]
const CHECKPOINTS: Array[StringName] = [&"zone_1_wind.t1.rhino_keeper", &"zone_1_wind.t2.bear_keeper"]
const REWARDS: Array[StringName] = [&"level_1.wolf_key", &"level_1.bear_wind_seal"]
const GATES: Array[Vector3] = [Vector3(-32, 3.6, -30), Vector3(-24, 19.62, -206)]
const MAX_STEPS: int = 300
const ACQUIRE_TIMEOUT_MS: int = 15000

var _fails: int = 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	SaveManager.use_storage_dir("user://wind_keeper_test")
	for i: int in ROOMS.size():
		GameState.replace_progress(PlayerProgress.new())
		GameState.unlock_ability(WIND)
		GameState.unlock_tutorial(&"checkpoint", false)
		GameState.set_flag(&"level_1.enc_corridor_fight")
		GameState.set_flag(&"level_1.enc_arena_wave_1")
		GameState.set_flag(&"level_1.enc_arena_wave2")
		GameState.set_flag(&"level_1.t2_treasure_gate")
		var zone: ZoneRoot = await _load_zone(i)
		var rooms: Node = zone.get_node("Rooms/Tier%d" % (i + 1))
		var room: Node3D = rooms.get_node_or_null(ROOMS[i]) as Node3D
		_check(room != null, "TC1 có phòng " + ROOMS[i])
		if room != null:
			await _exercise(i, zone, room, rooms.get_node(ARENAS[i]) as Node3D)
			_check_legacy(i, room, rooms.get_node(ARENAS[i]) as Node3D)
		zone.queue_free()
		await get_tree().process_frame
	print("WIND KEEPERS fails=", _fails)
	get_tree().quit(int(_fails > 0))


func _load_zone(i: int) -> ZoneRoot:
	var packed: PackedScene = load(TIER_PATH % (i + 1)) as PackedScene
	var zone: ZoneRoot = packed.instantiate() as ZoneRoot
	zone.shader_warmup = null
	zone.prefetch_zones = []
	add_child(zone)
	await ZoneRoot.wait_combat_ready(zone)
	return zone


func _exercise(i: int, zone: ZoneRoot, room: Node3D, arena: Node3D) -> void:
	var player: Player = zone.get_node("Player")
	var npc: Npc = room.get_node("Keeper")
	var portal: WarpPortal = room.get_node("Portal")
	var checkpoint: Checkpoint = room.get_node_or_null("Checkpoint") as Checkpoint
	var battle: Encounter = arena.get_node(BATTLES[i])
	var exit: ArenaWarp = arena.get_node(BATTLES[i] + "ExitWarp")
	var intro: Dialogue = npc.pick_dialogue(Npc.CONTEXT_GREETING)
	_check(intro.flag_on_finish == PORTALS[i] and not portal.is_active(), "TC1 khóa đúng cổng")
	_check(npc.get_service() == null, "TC1 không thu phí thuyền")
	_check(checkpoint != null, "TC5 có checkpoint trong phòng " + ROOMS[i])
	if checkpoint != null:
		_check(not checkpoint.visible and not checkpoint.is_summoned(), "TC5 chưa nói chuyện thì checkpoint ẩn")
		player.teleport(checkpoint.global_position + Vector3(0, 0.1, 0), Vector3.LEFT)
		await _frames(4)
		_check(GameState.get_checkpoint_spawn_id() != CHECKPOINTS[i], "TC5 checkpoint ẩn không lưu khi đứng lên")
	player.teleport(GATES[i] + Vector3(2, 0.1, 0), Vector3.LEFT)
	await _frames(8)
	await _walk(player, npc.global_position + Vector3(1, 0, 0))
	var interact: InteractableComponent = npc.get_node("InteractableComponent")
	var interactor: InteractorComponent = player.get_node("Interactor")
	_check(interactor.current == interact and interactor.try_interact(), "TC2 đi qua cửa tới NPC")
	await _frames(3)
	var box: DialogueBox = npc.get_dialogue_box()
	_check(box.is_open(), "TC1 bắt đầu hội thoại")
	await _tap(&"ui_cancel")
	_check(not portal.is_active() and not npc.is_busy(), "TC1 thoát không mở cổng")
	if checkpoint != null:
		_check(not checkpoint.visible and not checkpoint.is_summoned(), "TC5 thoát thoại không gọi checkpoint")
	interactor.try_interact()
	await _frames(3)
	await _frames(20)
	var to_player: Vector3 = (player.global_position - npc.global_position).slide(Vector3.UP).normalized()
	var npc_facing: Vector3 = npc.visual.global_basis.z.slide(Vector3.UP).normalized()
	_check(npc_facing.dot(to_player) > 0.95, "TC6 NPC quay mặt về phía người chơi (dot=%.2f)" % npc_facing.dot(to_player))
	for step: int in intro.lines.size() * 2 + 2:
		if not box.is_open():
			break
		await _tap(&"interact")
	_check(portal.is_active() and not GameState.has_flag(PORTALS[1 - i]), "TC1 chỉ mở cổng đã nói hết")
	if checkpoint != null:
		_check(checkpoint.visible and checkpoint.is_summoned(), "TC5 nói chuyện xong gọi checkpoint lên")
		_check(not checkpoint.is_active() and GameState.get_checkpoint_spawn_id() != CHECKPOINTS[i], "TC5 miếu chỉ trồi lên, chưa tự lưu")
		await _frames(50)
		_check(absf(checkpoint.position.y) < 0.05, "TC5 miếu trồi đúng mặt sàn")
		await _walk(player, npc.global_position + Vector3(0, 0, 2.0))
		await _walk(player, checkpoint.global_position)
		await _frames(4)
		_check(checkpoint.is_active() and GameState.get_checkpoint_spawn_id() == CHECKPOINTS[i], "TC5 chạm checkpoint thì lưu đúng id")
		_check(SpawnPoint.find_in(zone, CHECKPOINTS[i]) != null, "TC5 tìm thấy SpawnPoint hồi sinh")
	var hint: Dialogue = npc.pick_dialogue(Npc.CONTEXT_GREETING)
	_check(hint != intro and not npc.is_busy(), "TC1 gặp lại đổi lời dặn")
	if not portal.is_active():
		return
	await _walk(player, portal.global_position)
	await _frames(90)
	_check(battle.is_running() and player.is_on_floor(), "TC2 dịch chuyển vào trận và đứng trên sàn")
	if not battle.is_running():
		return
	await _wait_for_controls(player)
	var boss: Enemy = battle.get_node("Enemies").get_child(0) as Enemy
	boss.health.take_damage(boss.health.max_health)
	for step: int in MAX_STEPS:
		if GameState.has_flag(battle.persistent_id):
			break
		await get_tree().physics_frame
	await _frames(36)
	await _wait_for_controls(player)
	var reminder: Dialogue = npc.pick_dialogue(Npc.CONTEXT_GREETING)
	_check(reminder != hint and not GameState.has_flag(REWARDS[i]), "TC3 nhắc nhặt thưởng")
	var loot: Pickup
	for child: Node in arena.get_children():
		if child is Pickup and (child as Pickup).persistent_id == REWARDS[i]:
			loot = child as Pickup
	_check(loot != null, "TC3 boss rơi đúng vật phẩm")
	if loot == null:
		return
	player.teleport(loot.global_position + Vector3(0, 0.1, 0.6))
	await _frames(6)
	_check(interactor.current == loot.get_node("InteractableComponent") and interactor.try_interact(), "TC3 tiếp cận và nhặt qua Interactor")
	# Hiệu ứng nhận Ấn Gió dùng đồng hồ thực, kể cả khi chạy với --fixed-fps.
	var deadline: int = Time.get_ticks_msec() + ACQUIRE_TIMEOUT_MS
	while Time.get_ticks_msec() < deadline:
		if GameState.has_flag(REWARDS[i]) and player.controls_enabled and not get_tree().paused:
			break
		if GameState.has_flag(REWARDS[i]) and is_instance_valid(loot) and loot is AbilityPickup:
			loot.get_node("AbilityAcquireVfx").close_reveal()
		await _frames(3)
	_check(GameState.has_flag(REWARDS[i]) and exit.is_active(), "TC3 nhận thưởng và mở đường về")
	if i == 1:
		_check(GameState.get_ability_level(WIND) == 2, "TC3 nhận Lốc xoáy")
	else:
		var door: RedKeyDoor = zone.find_child("WolfRouteGate", true, false) as RedKeyDoor
		_check(door != null and door.has_key(), "TC3 chìa đúng cửa tím")
	_check(npc.pick_dialogue(Npc.CONTEXT_GREETING) != reminder, "TC3 đã nhận thưởng đổi lời thoại")
	player.teleport(exit.global_position + Vector3.UP * 0.1)
	await _frames(160)
	_check(player.global_position.distance_to(GATES[i] + Vector3.RIGHT * 4) < 1.0, "TC3 về hành lang cũ")


func _wait_for_controls(player: Player) -> void:
	for frame: int in MAX_STEPS * 2:
		if player.controls_enabled and not get_tree().paused and not SceneManager.is_busy():
			return
		await get_tree().physics_frame


func _check_legacy(i: int, room: Node3D, arena: Node3D) -> void:
	var npc: Npc = room.get_node("Keeper")
	var battle: Encounter = arena.get_node(BATTLES[i])
	var progress: PlayerProgress = PlayerProgress.new()
	progress.flags[battle.persistent_id] = true
	GameState.replace_progress(progress)
	var reminder: Dialogue = npc.pick_dialogue(Npc.CONTEXT_GREETING)
	_check(reminder.flag_on_finish == PORTALS[i] and reminder.priority > 0, "TC4 có đường quay lại nhặt thưởng")
	GameState.set_flag(REWARDS[i])
	var thanks: Dialogue = npc.pick_dialogue(Npc.CONTEXT_GREETING)
	_check(thanks != reminder and thanks.flag_on_finish.is_empty(), "TC4 không bắt đánh lại boss")


func _walk(player: Player, target: Vector3) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var right: Vector3 = camera.global_basis.x.slide(Vector3.UP).normalized()
	var back: Vector3 = camera.global_basis.z.slide(Vector3.UP).normalized()
	for step: int in MAX_STEPS:
		var offset: Vector3 = (target - player.global_position).slide(Vector3.UP)
		if offset.length() < 0.3 or SceneManager.is_busy():
			break
		var dir: Vector3 = offset.normalized()
		_axis(&"move_right", &"move_left", dir.dot(right))
		_axis(&"move_back", &"move_forward", dir.dot(back))
		await get_tree().physics_frame
	_axis(&"move_right", &"move_left", 0.0)
	_axis(&"move_back", &"move_forward", 0.0)
	await _frames(10)
	print("WALK ", target, " -> ", player.global_position)


func _axis(positive: StringName, negative: StringName, value: float) -> void:
	Input.action_release(positive)
	Input.action_release(negative)
	if absf(value) > 0.01:
		Input.action_press(positive if value > 0 else negative, absf(value))


func _tap(action: StringName) -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = action
	event.pressed = true
	get_viewport().push_input(event)
	event.pressed = false
	get_viewport().push_input(event)
	await _frames(3)


func _frames(count: int) -> void:
	for frame: int in count:
		await get_tree().physics_frame


func _check(ok: bool, label: String) -> void:
	if not ok:
		_fails += 1
	print("PASS " if ok else "FAIL ", label)
