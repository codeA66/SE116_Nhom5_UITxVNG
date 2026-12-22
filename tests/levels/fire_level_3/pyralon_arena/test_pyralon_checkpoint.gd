extends Node
## Kiểm tra checkpoint tại hành lang lối vào đấu trường boss chim lửa Pyralon:
##
## ===== USE CASE =====
## UC1  Hành lang lối vào PyralonArena có một FireCheckpoint ngoài EntryGate và ngoài vùng kích hoạt PyralonFight.
## UC2  Khi vào phòng ở pyralon_arena_entry, player đứng vững trên bệ checkpoint, checkpoint tự kích hoạt, đèn/lửa sáng;
##      khi bị thương và rời bệ rồi đi bộ quay lại chạm miếu thì hồi đầy máu.
## UC3  Hồi sinh tại SpawnPoint của checkpoint: player đứng vững, không kẹt trụ đèn hay tường, EntryGate vẫn mở.
## UC4  Quét chống vệt loang (z-fighting) toàn PyralonArena (gồm FireCheckpoint và Architecture): 0 cặp mặt chồng lệch < 2 cm.
##
## Chạy: godot --headless --path . res://tests/levels/fire_level_3/pyralon_arena/test_pyralon_checkpoint.tscn

const ARENA_PATH: String = "res://levels/zone_2_fire/level_3/pyralon_arena/pyralon_arena.tscn"
const EXPECTED_ID: StringName = &"zone_2_fire.t3.pyralon_entrance"
const MIN_OVERLAP: float = 0.015
const ZFIGHT_TOLERANCE: float = 0.02

var _fails: int = 0
var _zone: Node3D
var _player: Player


func _ready() -> void:
	if GameState.progress_changed.is_connected(SaveManager.save_game):
		GameState.progress_changed.disconnect(SaveManager.save_game)
	if GameState.progress_committed.is_connected(SaveManager.save_game):
		GameState.progress_committed.disconnect(SaveManager.save_game)
	GameState.replace_progress(PlayerProgress.new())
	_run.call_deferred()


func _run() -> void:
	await _load_arena()
	if _zone == null or _player == null:
		_check(false, "TC0: khởi tạo được PyralonArena và Player")
		_finish()
		return

	if "--capture-before" in OS.get_cmdline_user_args():
		await _frames(30)
		await _capture("pyralon_hall_before.png")

	var cp: Checkpoint = _zone.get_node_or_null("FireCheckpoint") as Checkpoint
	_tc1_presence_and_placement(cp)
	if cp != null:
		await _tc2_activate_and_heal(cp)
		await _tc3_respawn_spawn_point(cp)
	await _tc4_scan_z_fighting()
	_finish()


func _finish() -> void:
	print("RESULT fails=%d" % _fails)
	get_tree().quit(0 if _fails == 0 else 1)


func _load_arena() -> void:
	var packed: PackedScene = load(ARENA_PATH) as PackedScene
	_check(packed != null, "TC0: nạp được %s" % ARENA_PATH)
	if packed == null:
		return
	_zone = packed.instantiate() as Node3D
	_zone.set(&"shader_warmup", null)
	(_zone as ZoneRoot).player_spawned.connect(func(p: Player) -> void: _player = p)
	add_child(_zone)
	await ZoneRoot.wait_combat_ready(_zone)
	await _frames(20)


func _tc1_presence_and_placement(cp: Checkpoint) -> void:
	_check(cp != null, "TC1: tồn tại node FireCheckpoint kiểu Checkpoint trong PyralonArena")
	if cp == null:
		return
	_check(cp.checkpoint_id == EXPECTED_ID, "TC1: checkpoint_id == %s (thực tế: %s)" % [EXPECTED_ID, cp.checkpoint_id])
	var pos: Vector3 = cp.global_position
	var in_hall: bool = absf(pos.x) < 2.4 and pos.z > 18.8 and pos.z < 26.0
	_check(in_hall, "TC1: vị trí nằm trong hành lang lối vào ngoài cổng (pos=%s)" % pos)


func _tc2_activate_and_heal(cp: Checkpoint) -> void:
	await _frames(20)
	var light: OmniLight3D = cp.get_node_or_null("FireShrineVisual/Light") as OmniLight3D
	var model: Node = cp.get_node_or_null("FireShrineVisual/Model")
	var flame: Node3D = model.find_child("Flame*", true, false) as Node3D if model != null else null

	_check(_player.is_on_floor(), "TC2: lúc vào phòng player đứng vững trên mặt bệ/sàn (y=%.2f)" % _player.global_position.y)
	_check(
		GameState.get_checkpoint_spawn_id() == EXPECTED_ID and cp.is_active(),
		"TC2: tự kích hoạt checkpoint %s (active=%s)" % [GameState.get_checkpoint_spawn_id(), cp.is_active()]
	)
	await _frames(45)
	_check(
		light != null and light.visible and light.light_energy > 2.0,
		"TC2: đèn miếu sáng (energy=%.2f)" % (light.light_energy if light != null else -1.0)
	)
	_check(flame != null and flame.visible, "TC2: ngọn lửa miếu hiện")
	await _capture("pyralon_checkpoint_lit.png")

	# Gây sát thương, đi bộ ra phía cổng rồi quay lại chạm bệ để kiểm tra hồi máu
	_player.health.take_damage(2)
	var hurt_hp: int = _player.health.current_health
	_check(hurt_hp < _player.health.max_health, "TC2: giảm máu trước khi thử hồi (%d/%d)" % [hurt_hp, _player.health.max_health])
	await _walk_toward(Vector3(0.0, 0.32, 20.2), 2.5)
	await _frames(10)
	await _walk_toward(cp.global_position, 3.0)
	await _frames(30)
	_check(
		_player.health.current_health == _player.health.max_health,
		"TC2: đi bộ quay lại chạm miếu -> hồi đầy máu (%d -> %d)" % [hurt_hp, _player.health.current_health]
	)


func _tc3_respawn_spawn_point(cp: Checkpoint) -> void:
	var spawn: SpawnPoint = SpawnPoint.find_in(_zone, EXPECTED_ID)
	_check(spawn != null and spawn == cp.get_node_or_null("Spawn"), "TC3: SpawnPoint.find_in tìm đúng FireCheckpoint/Spawn")
	if spawn == null:
		return

	_player.teleport(spawn.global_position + Vector3(0.0, 0.1, 0.0), spawn.get_facing())
	await _frames(45)
	var flat_dist: float = Vector2(
		_player.global_position.x - spawn.global_position.x,
		_player.global_position.z - spawn.global_position.z
	).length()
	_check(
		_player.is_on_floor() and flat_dist < 0.35 and absf(_player.global_position.y - spawn.global_position.y) < 0.3,
		"TC3: hồi sinh tại Spawn đứng vững, không kẹt (pos=%s, spawn=%s, lệch=%.2f)" % [_player.global_position, spawn.global_position, flat_dist]
	)
	var gate: Node = _zone.get_node_or_null("EntryGate")
	var fight: BossFight = _zone.get_node_or_null("PyralonFight") as BossFight
	_check(gate != null and not gate.call(&"is_closed"), "TC3: EntryGate vẫn mở tại điểm hồi sinh")
	_check(fight != null and not fight.is_running(), "TC3: trận Pyralon chưa chạy tại điểm hồi sinh")


func _tc4_scan_z_fighting() -> void:
	var items: Array[Dictionary] = []
	_collect_geometry(_zone, _zone, items)
	var violations: Array[String] = []
	for i: int in items.size():
		var a: Dictionary = items[i]
		var box_a: AABB = a["aabb"] as AABB
		var owner_a: Node = a["group_owner"] as Node
		for j: int in range(i + 1, items.size()):
			var b: Dictionary = items[j]
			if owner_a != null and owner_a == b["group_owner"]:
				continue
			var box_b: AABB = b["aabb"] as AABB
			var msg: String = _check_pair(String(a["path"]), box_a, String(b["path"]), box_b)
			if not msg.is_empty():
				print("ZFIGHT %s" % msg)
				violations.append(msg)
	_check(
		violations.is_empty(),
		"TC4: quét %d GeometryInstance3D toàn PyralonArena -> 0 cặp vệt loang (vi phạm=%d)" % [items.size(), violations.size()]
	)


func _collect_geometry(node: Node, root: Node, out: Array[Dictionary]) -> void:
	if node is Player or node is Pyralon:
		return
	if node is Node3D and not (node as Node3D).visible:
		return
	if node is GeometryInstance3D:
		var geo: GeometryInstance3D = node as GeometryInstance3D
		var local_aabb: AABB = geo.get_aabb()
		if local_aabb.size.length_squared() > 0.0001:
			var world_aabb: AABB = geo.global_transform * local_aabb
			out.append({
				"path": String(root.get_path_to(geo)),
				"aabb": world_aabb,
				"group_owner": _prefab_owner(geo, root),
			})
	for child: Node in node.get_children():
		_collect_geometry(child, root, out)


func _prefab_owner(node: Node, root: Node) -> Node:
	var cur: Node = node
	while cur != null and cur != root:
		if cur is Checkpoint or cur is Portal:
			return cur
		# Hai QuadMesh bắt chéo 90 độ của cùng một ngọn đuốc trong ArenaPresentation không phải z-fighting
		if cur.get_parent() != null and cur.get_parent().name == &"ArenaPresentation" and not (cur is VisualInstance3D):
			return cur
		if cur.name == &"ArenaModel" or cur.name == &"EntryGate":
			return cur
		cur = cur.get_parent()
	return null


func _check_pair(path_a: String, a: AABB, path_b: String, b: AABB) -> String:
	var ox: float = minf(a.end.x, b.end.x) - maxf(a.position.x, b.position.x)
	var oy: float = minf(a.end.y, b.end.y) - maxf(a.position.y, b.position.y)
	var oz: float = minf(a.end.z, b.end.z) - maxf(a.position.z, b.position.z)

	if ox > MIN_OVERLAP and oz > MIN_OVERLAP:
		var top_diff: float = absf(a.end.y - b.end.y)
		var bot_diff: float = absf(a.position.y - b.position.y)
		if top_diff < ZFIGHT_TOLERANCE or bot_diff < ZFIGHT_TOLERANCE:
			return "ngang: %s (y=%.3f..%.3f) vs %s (y=%.3f..%.3f)" % [
				path_a, a.position.y, a.end.y, path_b, b.position.y, b.end.y
			]

	if oy > MIN_OVERLAP and oz > MIN_OVERLAP:
		var dx0: float = absf(a.position.x - b.position.x)
		var dx1: float = absf(a.end.x - b.end.x)
		if dx0 < ZFIGHT_TOLERANCE or dx1 < ZFIGHT_TOLERANCE:
			return "đứng-X: %s (x=%.3f..%.3f) vs %s (x=%.3f..%.3f)" % [
				path_a, a.position.x, a.end.x, path_b, b.position.x, b.end.x
			]

	if oy > MIN_OVERLAP and ox > MIN_OVERLAP:
		var dz0: float = absf(a.position.z - b.position.z)
		var dz1: float = absf(a.end.z - b.end.z)
		if dz0 < ZFIGHT_TOLERANCE or dz1 < ZFIGHT_TOLERANCE:
			return "đứng-Z: %s (z=%.3f..%.3f) vs %s (z=%.3f..%.3f)" % [
				path_a, a.position.z, a.end.z, path_b, b.position.z, b.end.z
			]

	return ""


func _walk_toward(target: Vector3, max_seconds: float) -> void:
	var t: float = 0.0
	while t < max_seconds:
		var flat: Vector2 = Vector2(target.x - _player.global_position.x, target.z - _player.global_position.z)
		if flat.length() < 0.55:
			break
		var cam: Camera3D = get_viewport().get_camera_3d()
		if cam == null:
			break
		var cam_basis: Basis = cam.global_basis
		var right: Vector3 = Vector3(cam_basis.x.x, 0.0, cam_basis.x.z).normalized()
		var forward: Vector3 = Vector3(-cam_basis.z.x, 0.0, -cam_basis.z.z).normalized()
		var d: Vector3 = Vector3(flat.x, 0.0, flat.y).normalized()
		_axis(&"move_right", &"move_left", d.dot(right))
		_axis(&"move_back", &"move_forward", -d.dot(forward))
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	for action: StringName in [&"move_left", &"move_right", &"move_forward", &"move_back"]:
		Input.action_release(action)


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


func _capture(filename: String) -> void:
	var out_dir: String = ""
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--capture":
			out_dir = "user://"
		elif arg.begins_with("--capture-dir="):
			out_dir = arg.trim_prefix("--capture-dir=")
	if out_dir.is_empty():
		return
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	if image != null:
		image.save_png(out_dir.path_join(filename))


func _frames(count: int) -> void:
	for _i: int in range(count):
		await get_tree().physics_frame


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
	print("%s %s" % ["PASS" if ok else "FAIL", what])
