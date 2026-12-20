extends Node
## Quét chống vệt loang (z-fighting) khu tutorial (Bãi Tập) theo luật mục 4 trong docs/map_building_rules.md.
## Kiểm tra mọi GeometryInstance3D đang hiện trong khu: báo nếu mặt ngang/đứng lệch < 2 cm.
## Bỏ qua cặp nằm trong cùng một model/prefab (mesh con của một .glb hay một scene instance): đó là hình do người
## làm model ghép sẵn, không phải chỗ đặt trong map. In riêng số cặp trong vùng REGION_Z (phòng đang sửa).
## Chạy: godot --headless --path . res://tests/levels/tutorial/zfight/test_tutorial_z_fighting.tscn
## Chụp ảnh camera game phòng bùa + hành lang ra (cần cửa sổ, không headless):
##   godot --path . res://tests/levels/tutorial/zfight/test_tutorial_z_fighting.tscn -- --capture=<thư mục tuyệt đối>

const TIERS: Array[String] = [
	"res://levels/tutorial/tutorial.tscn",
]

## Chỗ đứng của Foxy khi chụp ảnh (tên ảnh -> vị trí)
const SHOTS: Dictionary[String, Vector3] = {
	"room1_gate1": Vector3(0, 0, -3.0),
	"room2_gate2": Vector3(0, 0, -15.0),
	"room3": Vector3(0, 0, -27.0),
	"room4": Vector3(0, 0, -39.0),
	"room5": Vector3(0, 0, -55.0),
	"room6": Vector3(0, 0, -70.0),
	"room7_gate6": Vector3(0, 0, -81.0),
	"room7_center": Vector3(0, 0, -88.0),
	"room7_shrine": Vector3(-3.0, 0, -89.0),
	"room7_gate7": Vector3(0, 0, -92.5),
	"exit_corridor": Vector3(0, 0, -98.0),
}

## Vùng báo riêng theo trục z (phòng bùa + hành lang ra Hub)
const REGION_Z: Vector2 = Vector2(-103.0, -80.5)

const MIN_OVERLAP: float = 0.015
const ZFIGHT_TOLERANCE: float = 0.02

var _fails: int = 0


func _ready() -> void:
	if GameState.progress_changed.is_connected(SaveManager.save_game):
		GameState.progress_changed.disconnect(SaveManager.save_game)
	if GameState.progress_committed.is_connected(SaveManager.save_game):
		GameState.progress_committed.disconnect(SaveManager.save_game)
	_run.call_deferred()


func _run() -> void:
	GameState.replace_progress(PlayerProgress.new())
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="):
			await _capture(arg.trim_prefix("--capture="))
			get_tree().quit(0)
			return
	for tier_path: String in TIERS:
		await _scan_tier(tier_path)
	print("RESULT fails=%d" % _fails)
	get_tree().quit(0 if _fails == 0 else 1)


func _scan_tier(tier_path: String) -> void:
	var packed: PackedScene = load(tier_path) as PackedScene
	_check(packed != null, "tải được %s" % tier_path)
	if packed == null:
		return
	var zone: Node = packed.instantiate()
	# Tắt shader_warmup khi quét hình học thuần trong headless
	zone.set(&"shader_warmup", null)
	get_tree().root.add_child(zone)
	await ZoneRoot.wait_combat_ready(zone)
	await get_tree().physics_frame

	var items: Array[Dictionary] = []
	_collect_geometry(zone, zone, items)

	var violations: int = 0
	var region: int = 0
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
				var in_region := _in_region(box_a) or _in_region(box_b)
				print("ZFIGHT [%s]%s %s" % [tier_path.get_file(), " [REGION]" if in_region else "", msg])
				violations += 1
				if in_region:
					region += 1

	_check(region == 0, "%s: vùng z %.1f..%.1f -> 0 cặp vệt loang (vi phạm=%d)" % [tier_path.get_file(), REGION_Z.x, REGION_Z.y, region])
	_check(violations == 0, "%s: quét %d GeometryInstance3D -> 0 cặp vệt loang (vi phạm=%d)" % [tier_path.get_file(), items.size(), violations])
	zone.queue_free()
	await get_tree().physics_frame
	await get_tree().physics_frame


func _collect_geometry(node: Node, root: Node, out: Array[Dictionary]) -> void:
	if node is Player:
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
	# Gốc instance gần nhất (model .glb, prefab .tscn): mesh trong cùng một instance không so với nhau
	var cur: Node = node
	while cur != null and cur != root:
		if not cur.scene_file_path.is_empty():
			return cur
		cur = cur.get_parent()
	return null


func _in_region(box: AABB) -> bool:
	var cz: float = box.get_center().z
	return cz >= REGION_Z.x and cz <= REGION_Z.y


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


func _check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		_fails += 1


func _capture(folder: String) -> void:
	SaveManager.use_storage_dir("user://tutorial_zfight_capture")
	# Đổi khu gỡ current_scene: đặt node giữ chỗ để node test này không bị gỡ theo
	var placeholder := Node.new()
	get_tree().root.add_child(placeholder)
	get_tree().current_scene = placeholder
	SaveManager.delete_slot(SaveManager.current_slot)
	GameState.replace_progress(PlayerProgress.new())
	# Bỏ màn chọn đầu khu để ảnh không bị che
	GameState.set_flag(&"tutorial.started")
	# Bài checkpoint mở bằng popup dừng game khi chạm miếu: mở sẵn (im lặng) để ảnh không bị che
	GameState.unlock_tutorial(&"checkpoint", false)
	SceneManager.go_to_last_checkpoint()
	var zone: ZoneRoot = null
	for i: int in 600:
		zone = get_tree().current_scene as ZoneRoot
		if zone != null and not SceneManager.is_busy() and zone.is_combat_ready():
			break
		await get_tree().physics_frame
	var player: Player = zone.get_node_or_null(^"Player") as Player if zone else null
	if player == null:
		_check(false, "có player để chụp ảnh")
		return
	for i: int in 30:
		await get_tree().physics_frame
	DirAccess.make_dir_recursive_absolute(folder)
	for shot: String in SHOTS:
		player.teleport(SHOTS[shot], Vector3(0, 0, -1))
		for i: int in 45:
			await get_tree().physics_frame
		await RenderingServer.frame_post_draw
		var path := folder.path_join(shot + ".png")
		get_viewport().get_texture().get_image().save_png(path)
		print("SHOT ", path)
