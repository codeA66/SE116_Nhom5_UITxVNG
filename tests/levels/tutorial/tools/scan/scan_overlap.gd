extends Node
## Quét vệt loang (z-fighting) toàn khu tutorial theo docs/map_building_rules.md mục 4.
## Duyệt mọi GeometryInstance3D đang hiện; với từng cặp chồng nhau trên mặt bằng (x, z) báo nếu mặt trên hoặc mặt dưới
## lệch dưới 2 cm; với cặp chồng nhau theo chiều cao báo nếu hai mặt đứng song song (cùng phía) lệch dưới 2 cm.
## Cặp chỉ chạm mép (vật đặt lên mặt vật khác: đáy A = đỉnh B) không phải chồng mặt, in riêng để thấy lý do bỏ qua.

const ZONE_PATH: String = "res://levels/tutorial/tutorial.tscn"
const EPS: float = 0.02
## Chồng nhau ít hơn mức này (m) coi là chạm mép
const MIN_OVERLAP: float = 0.02
## Mặt sàn khu (đỉnh viên lát)
const FLOOR_TOP: float = 0.0
## Model / scene do khu này làm (còn lại là đồ có sẵn của nhóm)
const OWN_PREFIXES: Array[String] = ["res://levels/tutorial/", "res://assets/models/tutorial/"]

var _pairs: int = 0


func _ready() -> void:
	SaveManager.block_saving()
	_run.call_deferred()


func _run() -> void:
	GameState.replace_progress(PlayerProgress.new())
	var zone := (load(ZONE_PATH) as PackedScene).instantiate() as Node3D
	get_tree().root.add_child(zone)
	await get_tree().process_frame
	var items: Array[Dictionary] = []
	for node: Node in zone.find_children("*", "GeometryInstance3D", true, false):
		var g := node as GeometryInstance3D
		if not g.is_visible_in_tree() or g is Label3D or g is Sprite3D:
			continue
		if g.get_parent() is Player or _under_player(g):
			continue
		var aabb: AABB = g.global_transform * g.get_aabb()
		if aabb.size.length() < 0.01:
			continue
		items.append({"path": str(zone.get_path_to(g)), "aabb": aabb, "model": _model_root(g, zone)})
	var skipped: int = 0
	var reasons: Dictionary[String, int] = {}
	for i in items.size():
		for j in range(i + 1, items.size()):
			var a: AABB = items[i]["aabb"]
			var b: AABB = items[j]["aabb"]
			var ox := minf(a.end.x, b.end.x) - maxf(a.position.x, b.position.x)
			var oy := minf(a.end.y, b.end.y) - maxf(a.position.y, b.position.y)
			var oz := minf(a.end.z, b.end.z) - maxf(a.position.z, b.position.z)
			if ox < MIN_OVERLAP or oz < MIN_OVERLAP:
				continue
			var top := absf(a.end.y - b.end.y) < EPS and a.size.y > 0.001 and b.size.y > 0.001
			var bottom := absf(a.position.y - b.position.y) < EPS and a.size.y > 0.001 and b.size.y > 0.001
			var flat_a := a.size.y < 0.001
			var flat_b := b.size.y < 0.001
			if flat_a or flat_b:
				# Mặt phẳng mỏng (nền đất): so với đỉnh / đáy vật kia
				var y := a.position.y if flat_a else b.position.y
				var other := b if flat_a else a
				top = absf(other.end.y - y) < EPS
				bottom = absf(other.position.y - y) < EPS
			var same_model: bool = items[i]["model"] == items[j]["model"] and items[i]["model"] != zone
			if (top or bottom or oy >= MIN_OVERLAP) and same_model and String(items[i]["path"]).contains("/dress"):
				_skip(reasons, "cùng một model edge_dress: đá + cỏ đan nhau khi dựng, mặt cong không phẳng")
				continue
			if String(items[i]["path"]).contains("BlobShadow") or String(items[j]["path"]).contains("BlobShadow"):
				_skip(reasons, "bóng tròn dưới chân (BlobShadow) tự nâng surface_offset 3 cm khi chạy")
				continue
			if same_model and not _is_own((items[i]["model"] as Node).scene_file_path):
				_skip(reasons, "các mảnh bên trong model có sẵn của nhóm (bù nhìn, quái), không thuộc phần dựng khu")
				continue
			if bottom and not top and maxf(a.position.y, b.position.y) <= FLOOR_TOP + EPS:
				_skip(reasons, "chỉ trùng đáy, đáy nằm trên sàn / dưới đất nên bị che")
				continue
			if top or bottom:
				_report("ngang", items[i], items[j], "đỉnh %.3f/%.3f đáy %.3f/%.3f" % [a.end.y, b.end.y, a.position.y, b.position.y])
			elif oy >= MIN_OVERLAP:
				var faces: Array[String] = []
				if absf(a.position.x - b.position.x) < EPS: faces.append("x-")
				if absf(a.end.x - b.end.x) < EPS: faces.append("x+")
				if absf(a.position.z - b.position.z) < EPS: faces.append("z-")
				if absf(a.end.z - b.end.z) < EPS: faces.append("z+")
				if not faces.is_empty():
					_report("đứng " + ",".join(faces), items[i], items[j], "")
			elif oy > -EPS:
				skipped += 1
	print("SCAN geometry=%d pairs=%d touching_skipped=%d" % [items.size(), _pairs, skipped])
	for reason: String in reasons:
		print("SKIP %d: %s" % [reasons[reason], reason])
	print("OVERLAP RESULT pairs=%d" % _pairs)
	get_tree().quit(0 if _pairs == 0 else 1)


func _under_player(n: Node) -> bool:
	var p := n.get_parent()
	while p != null:
		if p is Player:
			return true
		p = p.get_parent()
	return false


func _report(kind: String, a: Dictionary, b: Dictionary, extra: String) -> void:
	_pairs += 1
	print("PAIR [%s] %s <-> %s %s" % [kind, a["path"], b["path"], extra])


func _skip(reasons: Dictionary[String, int], reason: String) -> void:
	reasons[reason] = reasons.get(reason, 0) + 1


## Gốc model (instance GLB / scene) chứa mesh, để biết hai mesh có cùng một model không
func _model_root(n: Node, zone: Node) -> Node:
	var cur := n
	while cur.get_parent() != null and cur.get_parent() != zone:
		if not cur.scene_file_path.is_empty():
			return cur
		cur = cur.get_parent()
	return cur


func _is_own(path: String) -> bool:
	for prefix: String in OWN_PREFIXES:
		if path.begins_with(prefix):
			return true
	return false
