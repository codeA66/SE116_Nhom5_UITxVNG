extends Node
## Test tự đi hết tuyến Map Băng Tier 3 (dùng PlayerProgress riêng, không ghi save thật).
## Kiểm tra: vào khu -> chạm checkpoint -> dọn từng trận -> mở cổng StoneGate -> đi qua cổng tới PortalTier3Exit.
## Chạy: godot --headless --path . res://tests/levels/zone_3_ice/test_walkthrough.tscn

const TIER_3: String = "res://levels/zone_3_ice/tier_3/tier_3.tscn"
const BOSS_ARENA: String = "res://levels/zone_3_ice/boss_arenas/frostguard_jarl_arena/frostguard_jarl_arena.tscn"
const HUB_SCENE: String = "res://levels/temple_center/hub/hub.tscn"

var _fails: int = 0


func _ready() -> void:
	if GameState.progress_changed.is_connected(SaveManager.save_game):
		GameState.progress_changed.disconnect(SaveManager.save_game)
	if GameState.progress_committed.is_connected(SaveManager.save_game):
		GameState.progress_committed.disconnect(SaveManager.save_game)
	_run.call_deferred()


func _run() -> void:
	GameState.replace_progress(PlayerProgress.new())
	await _walk_tier_3()
	await _check_boss_arena()
	print("RESULT fails=%d" % _fails)
	get_tree().quit(0 if _fails == 0 else 1)


func _walk_tier_3() -> void:
	var zone: Node3D = await _load_tier(TIER_3)
	if zone == null:
		return
	var p: Player = zone.get_node("Player") as Player
	_check(p != null and p.global_position.y >= -0.05 and p.global_position.y < 0.5, "T3: player xuất hiện đúng mặt sàn (y=%.2f)" % (p.global_position.y if p else -99.0))
	p.get_node("HurtboxComponent").set_invincible(9999.0)

	var gate: StoneGate = zone.get_node("GateTier3Exit") as StoneGate
	_check(not gate.is_open, "T3: cổng thoát ban đầu đóng")
	_check(await _is_blocked_north(p, gate.global_position + Vector3(0.0, 0.1, 1.5)), "T3: cổng đóng chặn đường qua Portal")

	await _touch_checkpoint(p, zone, "CheckpointHub", &"zone_3_ice.t3.cp_hub", "T3")
	await _clear_encounter(p, zone, "EncounterMain", "T3")
	await _clear_encounter(p, zone, "EncounterPillars", "T3")
	await _clear_encounter(p, zone, "EncounterIcicles", "T3")
	await _touch_checkpoint(p, zone, "CheckpointSlip", &"zone_3_ice.t3.cp_slip", "T3")
	await _clear_encounter(p, zone, "EncounterArena", "T3")
	await _clear_encounter(p, zone, "EncounterBonus", "T3")
	await _clear_encounter(p, zone, "EncounterKey", "T3")

	await _wait_gate_open(gate)
	_check(gate.is_open, "T3: sau EncounterKey cổng GateTier3Exit mở ra")
	_check(not (await _is_blocked_north(p, gate.global_position + Vector3(0.0, 0.1, 1.5))), "T3: đi xuyên qua cổng đã mở tới PortalTier3Exit không bị kẹt")

	await _touch_checkpoint(p, zone, "CheckpointBossGate", &"zone_3_ice.t3.cp_boss_gate", "T3")

	var portal: Portal = zone.get_node("PortalTier3Exit") as Portal
	_check(portal != null and portal.target_zone == BOSS_ARENA and portal.target_portal_id == &"jarl_arena_entry", "T3: PortalTier3Exit nối sang phòng boss Frostguard Jarl")
	await _unload_tier(zone)


func _check_boss_arena() -> void:
	GameState.replace_progress(PlayerProgress.new())
	var arena: Node3D = await _load_tier(BOSS_ARENA)
	if arena == null:
		return
	var p: Player = arena.get_node_or_null("Player") as Player
	_check(p != null and p.global_position.y >= -0.05 and p.global_position.y < 0.5, "BossArena: player xuất hiện đúng mặt sàn (y=%.2f)" % (p.global_position.y if p else -99.0))
	var fight: BossFight = arena.get_node_or_null("BossFight") as BossFight
	_check(fight != null and fight.persistent_id == &"zone.ice.cleared" and fight.skip_offer == null, "BossArena: BossFight gắn cờ zone.ice.cleared và không có BossSkipOffer")
	var return_reveal: FlagReveal = arena.get_node_or_null("ReturnPortal") as FlagReveal
	_check(return_reveal != null and not return_reveal.is_revealed(), "BossArena: cổng về Hub ẩn trước khi hạ boss")
	GameState.set_flag(&"zone.ice.cleared")
	await _f(2)
	var return_portal: Portal = return_reveal.get_node_or_null("Portal") as Portal if return_reveal != null else null
	_check(return_reveal != null and return_reveal.is_revealed() and return_portal != null and return_portal.target_zone == HUB_SCENE and return_portal.target_portal_id == &"ice_gate", "BossArena: hạ boss hiện ReturnPortal về Hub (ice_gate)")
	await _unload_tier(arena)


func _load_tier(path: String) -> Node3D:
	var packed: PackedScene = load(path) as PackedScene
	_check(packed != null, "tải scene %s" % path)
	if packed == null:
		return null
	var zone: Node3D = packed.instantiate() as Node3D
	zone.set(&"shader_warmup", null)
	get_tree().root.add_child(zone)
	await ZoneRoot.wait_combat_ready(zone)
	await _f(4)
	return zone


func _unload_tier(zone: Node3D) -> void:
	zone.queue_free()
	await _f(3)


func _touch_checkpoint(p: Player, zone: Node3D, node_name: String, expected_id: StringName, tag: String) -> void:
	var cp: Checkpoint = zone.get_node(node_name) as Checkpoint
	p.teleport(cp.global_position + Vector3(0.0, 0.1, 0.0), Vector3.FORWARD)
	await _f(5)
	_check(GameState.get_checkpoint_spawn_id() == expected_id, "%s: kích hoạt checkpoint %s" % [tag, String(expected_id)])


func _clear_encounter(p: Player, zone: Node3D, node_name: String, tag: String) -> void:
	var enc: Encounter = zone.get_node(node_name) as Encounter
	var cleared_events: Array[bool] = []
	enc.cleared.connect(func() -> void: cleared_events.append(true))
	p.teleport(enc.global_position + Vector3(0.0, 0.1, 0.0), Vector3.FORWARD)
	await _wait(0.35)
	var enemies_root: Node = enc.get_node("Enemies")
	for child: Node in enemies_root.get_children():
		if child is Enemy:
			var e: Enemy = child as Enemy
			if not e.is_dead():
				e.health.take_damage(e.health.current_health)
	for i: int in 25:
		if not cleared_events.is_empty():
			break
		await _wait(0.05)
	_check(not cleared_events.is_empty() and GameState.has_flag(enc.persistent_id), "%s: dọn trận %s và lưu cờ %s" % [tag, node_name, String(enc.persistent_id)])


func _wait_gate_open(gate: StoneGate) -> void:
	for i: int in 45:
		if gate.is_open:
			break
		await _wait(0.05)


func _is_blocked_north(p: Player, start_pos: Vector3) -> bool:
	p.teleport(start_pos, Vector3.FORWARD)
	await _f(4)
	return p.test_move(p.global_transform, Vector3(0.0, 0.0, -3.5))


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, true).timeout


func _f(frames: int) -> void:
	for i: int in frames:
		await get_tree().physics_frame


func _check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		_fails += 1
