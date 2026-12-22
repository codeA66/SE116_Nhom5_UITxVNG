class_name RhinoPillarController
extends Node
## Tự liên kết và điều phối các cột có thể húc vỡ / tua ngược thời gian trong đấu trường của Tê Giác.
## Không cần sửa file nhị phân room_08_relic_room.scn: hoạt động đồng nhất ở cả tier_1.tscn và wind_rhino_lab.tscn.

const PILLAR_NAME_PREFIX := "PAL_pillar_octagonal_4m"
const PILLAR_GROUP := &"destructible_boss_pillar"
const MATCH_HORIZONTAL_RADIUS: float = 0.42

var _pillars: Array[DestructiblePillar] = []
var _bound: bool = false


func _exit_tree() -> void:
	# Đảm bảo khi đổi boss trong phòng test (Menu I) các cột được khôi phục nguyên vẹn ngay lập tức.
	reset_all_immediate()


func bind_arena_pillars(owner_boss: Node3D, anchor_pos: Vector3, search_radius: float = 18.0) -> int:
	if _bound or owner_boss == null or not owner_boss.is_inside_tree():
		return _pillars.size()
	_bound = true
	var root := _find_arena_search_root(owner_boss)
	if root == null:
		return 0

	var visual_candidates: Array[Node3D] = []
	for node: Node in root.find_children("*", "Node3D", true, false):
		var n3 := node as Node3D
		if n3 == null or n3.is_in_group(&"player"):
			continue
		if not (n3.name.begins_with(PILLAR_NAME_PREFIX) or n3.is_in_group(PILLAR_GROUP)):
			continue
		var delta := n3.global_position - anchor_pos
		if absf(delta.y) > 3.0:
			continue
		var flat_dist := Vector2(delta.x, delta.z).length()
		if flat_dist <= search_radius:
			visual_candidates.append(n3)

	var all_bodies_cache: Dictionary[int, Array] = {}
	var idx := 0
	for visual: Node3D in visual_candidates:
		var colliders := _collect_pillar_colliders(visual, all_bodies_cache)
		if colliders.is_empty():
			continue
		idx += 1
		var pillar := DestructiblePillar.new()
		pillar.name = "DestructiblePillar_%d" % idx
		add_child(pillar)
		pillar.setup(visual, colliders, 1007 + idx * 73)
		_pillars.append(pillar)
	return _pillars.size()


func get_pillar_from_collider(collider: Object) -> DestructiblePillar:
	if collider is Node:
		var node := collider as Node
		if node.has_meta(&"rhino_destructible_pillar"):
			var p: Variant = node.get_meta(&"rhino_destructible_pillar")
			if p is DestructiblePillar and is_instance_valid(p):
				return p as DestructiblePillar
	return null


func get_pillar_count() -> int:
	return _pillars.size()


func get_broken_count() -> int:
	var count := 0
	for p: DestructiblePillar in _pillars:
		if is_instance_valid(p) and p.is_broken():
			count += 1
	return count


func get_pillars() -> Array[DestructiblePillar]:
	return _pillars


func has_broken_pillars() -> bool:
	for p: DestructiblePillar in _pillars:
		if is_instance_valid(p) and p.is_broken():
			return true
	return false


func is_rewinding() -> bool:
	for p: DestructiblePillar in _pillars:
		if is_instance_valid(p) and p.is_rewinding():
			return true
	return false


func rewind_all_broken(duration: float, glow_color: Color) -> bool:
	var started := false
	for p: DestructiblePillar in _pillars:
		if is_instance_valid(p) and p.is_broken():
			if p.begin_rewind(duration, glow_color):
				started = true
	return started


func reset_all_immediate() -> void:
	for p: DestructiblePillar in _pillars:
		if is_instance_valid(p):
			p.reset_immediate()


func _find_arena_search_root(owner_boss: Node) -> Node:
	var cur: Node = owner_boss
	while cur != null:
		if cur is ZoneRoot or cur is BossRoomLab:
			return cur
		if cur.name == &"Room08RelicRoom" or cur.name == &"Room":
			return cur
		cur = cur.get_parent()
	return owner_boss.get_tree().current_scene


func _collect_pillar_colliders(visual: Node3D, cache: Dictionary[int, Array]) -> Array[StaticBody3D]:
	var result: Array[StaticBody3D] = []
	# 1) Collider con nằm trực tiếp trong model cột (AutoCollision).
	for child: Node in visual.find_children("*", "StaticBody3D", true, false):
		var sb := child as StaticBody3D
		if sb != null and not result.has(sb):
			result.append(sb)

	# 2) Collider anh em nằm trong cùng node World (PalaceWall25..30 đặt cùng tọa độ X/Z).
	var world_parent := visual.get_parent()
	if world_parent == null:
		return result
	var pid := world_parent.get_instance_id()
	if not cache.has(pid):
		var list: Array[StaticBody3D] = []
		for sib: Node in world_parent.get_children():
			if sib is StaticBody3D:
				list.append(sib as StaticBody3D)
		cache[pid] = list
	var siblings: Array = cache[pid]
	var vpos := visual.global_position
	for entry: Variant in siblings:
		var sb := entry as StaticBody3D
		if sb == null or result.has(sb):
			continue
		var delta := sb.global_position - vpos
		var flat_dist := Vector2(delta.x, delta.z).length()
		if flat_dist <= MATCH_HORIZONTAL_RADIUS and absf(delta.y) <= 4.5:
			result.append(sb)
	return result
