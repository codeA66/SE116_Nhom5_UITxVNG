extends Node
## Quét vệt loang (z-fighting) toàn bộ map Băng tier 2 theo docs/map_building_rules.md mục 4.
## Đo trên tam giác thật của mọi mesh đang hiện (không dò bằng hộp bao): hai tam giác thuộc HAI node khác nhau,
## cùng hướng (|góc lệch| < ~2,5°), hai mặt phẳng lệch nhau dưới MAX_GAP và hình chiếu lên mặt phẳng chồng nhau
## sâu hơn MIN_OVERLAP thì tính là một cặp loang. Mặt quay lưng vào nhau (pháp tuyến ngược chiều) bị cull mặt sau
## nên không loang, không tính. Áp dụng cho mọi hướng: mặt ngang (sàn, nắp vách) lẫn mặt đứng (vách sát vách, khung cửa).
## Phần 2 (mục 4.5, hình khớp va chạm): mọi đỉnh của vách / khung cửa (Visual/Walls, trừ góc cong vốn lượn vào góc phòng)
## ở độ cao 0,1..4,8 m (cả nắp vách) không được nằm sâu trong vùng sàn đi được (hộp va chạm Floor) quá WALL_TOLERANCE: vách xoay sai
## (lật mặt vào trong phòng) thì hình thò vào chỗ player đi trong khi va chạm vẫn ở ngoài.
## Không ghi save thật. Chạy: godot --headless --path . res://tests/levels/ice_tier_2/zfight_scan_test.tscn

const LEVEL_PATH := "res://levels/zone_3_ice/tier_2/tier_2.tscn"
## Hai mặt phẳng song song lệch nhau dưới mức này thì coi là trùng (m)
const MAX_GAP: float = 0.02
## Hai tam giác phải chồng nhau sâu hơn mức này mới tính (chạm mép không tính)
const MIN_OVERLAP: float = 0.02
const PARALLEL_DOT: float = 0.999
## Ô lưới băm không gian (m)
const CELL: float = 2.0
## Mặt trong vách lồi vào phòng tối đa ~0,18 m, má cửa 0,35 m
const WALL_TOLERANCE: float = 0.4
## Trên đầu player (> 2 m): đèn tinh thể trên khung cửa được thò vào tới 0,6 m; vách lật sai thì nắp thò vào 1,6 m
const OVERHEAD_Y: float = 2.0
const OVERHEAD_TOLERANCE: float = 0.6

var _level: Node


func _ready() -> void:
	if GameState.progress_changed.is_connected(SaveManager.save_game):
		GameState.progress_changed.disconnect(SaveManager.save_game)
	if GameState.progress_committed.is_connected(SaveManager.save_game):
		GameState.progress_committed.disconnect(SaveManager.save_game)
	SaveManager.block_saving()
	GameState.replace_progress(PlayerProgress.new())
	_level = (load(LEVEL_PATH) as PackedScene).instantiate()
	add_child(_level)
	_run.call_deferred()


func _run() -> void:
	for _i: int in range(20):
		await get_tree().physics_frame
	var owners: Array[GeometryInstance3D] = []
	var tris: Array[PackedVector3Array] = []
	var normals: PackedVector3Array = PackedVector3Array()
	var dists: PackedFloat32Array = PackedFloat32Array()
	var owner_of: PackedInt32Array = PackedInt32Array()
	var grid: Dictionary[Vector3i, PackedInt32Array] = {}
	var meshes: Array[GeometryInstance3D] = []
	_collect(_level, meshes)
	for gi: GeometryInstance3D in meshes:
		var oid := owners.size()
		owners.append(gi)
		for faces: PackedVector3Array in _world_faces(gi):
			for t: int in range(0, faces.size(), 3):
				var a := faces[t]
				var b := faces[t + 1]
				var c := faces[t + 2]
				var n := (b - a).cross(c - a)
				if n.length() < 1e-4:
					continue
				n = n.normalized()
				var idx := tris.size()
				tris.append(PackedVector3Array([a, b, c]))
				normals.append(n)
				dists.append(n.dot(a))
				owner_of.append(oid)
				var lo := Vector3i((a.min(b).min(c) / CELL).floor())
				var hi := Vector3i((a.max(b).max(c) / CELL).floor())
				for x: int in range(lo.x, hi.x + 1):
					for y: int in range(lo.y, hi.y + 1):
						for z: int in range(lo.z, hi.z + 1):
							var key := Vector3i(x, y, z)
							if not grid.has(key):
								grid[key] = PackedInt32Array()
							grid[key].append(idx)
	var pairs: Dictionary[String, String] = {}
	var checked: Dictionary[int, bool] = {}
	for key: Vector3i in grid:
		var list := grid[key]
		for i: int in list.size():
			var ti := list[i]
			for j: int in range(i + 1, list.size()):
				var tj := list[j]
				if owner_of[ti] == owner_of[tj]:
					continue
				var pk := mini(ti, tj) * 1000003 + maxi(ti, tj)
				if checked.has(pk):
					continue
				checked[pk] = true
				if normals[ti].dot(normals[tj]) < PARALLEL_DOT:
					continue
				# đo khoảng cách thật từ đỉnh tam giác này tới mặt phẳng tam giác kia (so hệ số d ở gốc toạ độ thì
				# hai mặt gần song song ở xa gốc, ví dụ z -160, lệch nghiêng chút xíu cũng ra khác vài chục cm)
				if absf(dists[ti] - dists[tj]) >= MAX_GAP + 0.05 * tris[ti][0].length():
					continue
				var far := false
				for v: Vector3 in tris[tj]:
					if absf(normals[ti].dot(v) - dists[ti]) >= MAX_GAP:
						far = true
						break
				if far:
					continue
				if not _overlap(tris[ti], tris[tj], normals[ti]):
					continue
				var na := str(owners[owner_of[ti]].get_path())
				var nb := str(owners[owner_of[tj]].get_path())
				var name := na + " <> " + nb if na < nb else nb + " <> " + na
				if not pairs.has(name):
					pairs[name] = "n=%s h=%.3f tại %s" % [normals[ti].snappedf(0.01), dists[ti], tris[ti][0].snappedf(0.01)]
	print("Quét %d mesh, %d tam giác" % [owners.size(), tris.size()])
	for name: String in pairs:
		print("  LOANG ", name, "  ", pairs[name])
	print("ZFIGHT SCAN RESULT: %d cặp" % pairs.size())
	var intrusions := _wall_intrusions()
	for line: String in intrusions:
		print("  LECH ", line)
	print("WALL VS COLLISION RESULT: %d vách lấn vào sàn" % intrusions.size())
	get_tree().quit(0 if pairs.is_empty() and intrusions.is_empty() else 1)


func _inside_solid(v: Vector3, solids: Array[CollisionShape3D]) -> bool:
	for cs: CollisionShape3D in solids:
		var half := (cs.shape as BoxShape3D).size * 0.5 + Vector3.ONE * 0.05
		var lp := cs.global_transform.affine_inverse() * v
		if absf(lp.x) <= half.x and absf(lp.y) <= half.y + 10.0 and absf(lp.z) <= half.z:
			return true
	return false


func _wall_intrusions() -> Array[String]:
	var rects: Array[Rect2] = []
	var stack: Array[Node] = [_level]
	var walls: Array[Node3D] = []
	var solids: Array[CollisionShape3D] = []
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is CollisionShape3D and n.name.begins_with("Floor") and (n as CollisionShape3D).shape is BoxShape3D:
			var cs := n as CollisionShape3D
			var size := (cs.shape as BoxShape3D).size
			var c := cs.global_position
			rects.append(Rect2(c.x - size.x / 2 + WALL_TOLERANCE, c.z - size.z / 2 + WALL_TOLERANCE,
					size.x - 2 * WALL_TOLERANCE, size.z - 2 * WALL_TOLERANCE))
		elif n is CollisionShape3D and (n as CollisionShape3D).shape is BoxShape3D:
			solids.append(n as CollisionShape3D)
		if n.name == &"Walls" and n.get_parent() and n.get_parent().name == &"Visual":
			for w: Node in n.get_children():
				if w is Node3D and not String(w.name).begins_with("cave_wall_corner"):
					walls.append(w as Node3D)
			continue
		stack.append_array(n.get_children())
	var out: Array[String] = []
	for w: Node3D in walls:
		var metas: Array[GeometryInstance3D] = []
		_collect(w, metas)
		var hit := false
		for gi: GeometryInstance3D in metas:
			for faces: PackedVector3Array in _world_faces(gi):
				for v: Vector3 in faces:
					if v.y < 0.1 or v.y > 4.8:
						continue
					for r0: Rect2 in rects:
						var r := r0 if v.y <= OVERHEAD_Y else r0.grow(WALL_TOLERANCE - OVERHEAD_TOLERANCE)
						# đỉnh trên sàn đi được mà không nằm trong thân va chạm nào (má cửa thò ra trên sàn hầm có hộp riêng)
						if r.has_point(Vector2(v.x, v.z)) and not _inside_solid(v, solids):
							out.append("%s đỉnh %s" % [w.get_path(), v.snappedf(0.01)])
							hit = true
							break
					if hit:
						break
				if hit:
					break
			if hit:
				break
	return out


## Mọi mesh đang hiện, trừ nhân vật (player, quái) và vật tạo lúc chạy (tia sáng)
func _collect(n: Node, out: Array[GeometryInstance3D]) -> void:
	if n is CharacterBody3D or n is LightSource:
		return
	if n is GeometryInstance3D and (n as GeometryInstance3D).is_visible_in_tree():
		out.append(n as GeometryInstance3D)
	for c: Node in n.get_children():
		_collect(c, out)


func _world_faces(gi: GeometryInstance3D) -> Array[PackedVector3Array]:
	var out: Array[PackedVector3Array] = []
	var mesh: Mesh = null
	var xforms: Array[Transform3D] = []
	if gi is MeshInstance3D:
		mesh = (gi as MeshInstance3D).mesh
		xforms.append(gi.global_transform)
	elif gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh:
		var mm := (gi as MultiMeshInstance3D).multimesh
		mesh = mm.mesh
		for k: int in mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count:
			xforms.append(gi.global_transform * mm.get_instance_transform(k))
	if mesh == null:
		return out
	var local := mesh.get_faces()
	for xf: Transform3D in xforms:
		var w := PackedVector3Array()
		w.resize(local.size())
		for k: int in local.size():
			w[k] = xf * local[k]
		out.append(w)
	return out


## SAT 2D trên mặt phẳng chung: chồng thật khi mọi trục cạnh đều chồng sâu hơn MIN_OVERLAP
func _overlap(a: PackedVector3Array, b: PackedVector3Array, n: Vector3) -> bool:
	var u := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := n.cross(u)
	var pa: Array[Vector2] = []
	var pb: Array[Vector2] = []
	for p: Vector3 in a:
		pa.append(Vector2(p.dot(u), p.dot(v)))
	for p: Vector3 in b:
		pb.append(Vector2(p.dot(u), p.dot(v)))
	for poly: Array[Vector2] in [pa, pb]:
		for k: int in 3:
			var e := poly[(k + 1) % 3] - poly[k]
			var axis := Vector2(-e.y, e.x)
			if axis.length() < 1e-6:
				continue
			axis = axis.normalized()
			var mina := INF
			var maxa := -INF
			var minb := INF
			var maxb := -INF
			for p: Vector2 in pa:
				mina = minf(mina, p.dot(axis))
				maxa = maxf(maxa, p.dot(axis))
			for p: Vector2 in pb:
				minb = minf(minb, p.dot(axis))
				maxb = maxf(maxb, p.dot(axis))
			if minf(maxa, maxb) - maxf(mina, minb) < MIN_OVERLAP:
				return false
	return true
