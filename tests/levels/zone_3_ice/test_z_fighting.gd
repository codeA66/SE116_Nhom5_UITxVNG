extends Node
## Quét chống vệt loang (z-fighting) Map Băng Tier 3 (pháo đài) theo luật mục 4 trong docs/map_building_rules.md.
## Kiểm tra mọi GeometryInstance3D đang hiện trong tier_3: báo nếu mặt ngang/đứng lệch < 2 cm.
## Chạy: godot --headless --path . res://tests/levels/zone_3_ice/test_z_fighting.tscn

const TIERS: Array[String] = [
	"res://levels/zone_3_ice/tier_3/tier_3.tscn",
]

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
				print("ZFIGHT [%s] %s" % [tier_path.get_file(), msg])
				violations += 1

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
	var cur: Node = node
	while cur != null and cur != root:
		if cur is Checkpoint or cur is Portal or cur is StoneGate or cur is Enemy or cur is IcePillar or cur is AbilityChest:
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


func _check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		_fails += 1
