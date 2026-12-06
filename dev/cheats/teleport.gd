extends DevCheat
## Dịch chuyển: danh sách gồm các khu (scene gốc là ZoneRoot, tự tìm trong levels/) và các checkpoint của khu đang
## đứng. Chọn khu thì đổi khu (vào điểm xuất hiện mặc định); chọn checkpoint thì dịch chuyển trong khu, không tải lại.

const LEVELS_DIR := "res://levels/"
const ZONE_SCRIPT := "res://levels/_base/zone_root.gd"
## Dòng "extends" nằm ở đầu script (sau class_name nếu có): chừng này byte là đủ
const SCRIPT_HEAD_BYTES := 512

var _zones: PackedStringArray = []
var _checkpoints: Array[Checkpoint] = []
var _script_path_regex: RegEx


func _init() -> void:
	title = "Dịch chuyển"
	group = "4. Di chuyển"
	kind = Kind.CHOICE
	order = 0


func get_choices(console: DevConsole) -> PackedStringArray:
	if _zones.is_empty():
		_zones = _find_zones(LEVELS_DIR)
	_checkpoints.clear()
	var choices := PackedStringArray()
	var scene := console.get_tree().current_scene
	if scene:
		for node in scene.find_children("*", "Checkpoint", true, false):
			var checkpoint := node as Checkpoint
			if not checkpoint.checkpoint_id.is_empty():
				_checkpoints.append(checkpoint)
				choices.append("Checkpoint: %s" % checkpoint.checkpoint_id)
	for zone in _zones:
		choices.append("Khu: %s" % zone.trim_prefix(LEVELS_DIR))
	return choices


func choose(console: DevConsole, index: int) -> void:
	if index < _checkpoints.size():
		var checkpoint := _checkpoints[index]
		var player := console.find_player()
		if not is_instance_valid(checkpoint) or player == null:
			return
		var spawn := SpawnPoint.find_in(console.get_tree().current_scene, checkpoint.checkpoint_id)
		var target := spawn.global_position if spawn else checkpoint.global_position
		SceneManager.warp_player(player, target)
		return
	var zone_index := index - _checkpoints.size()
	if zone_index >= 0 and zone_index < _zones.size():
		SceneManager.change_zone(_zones[zone_index])


func _find_zones(root: String) -> PackedStringArray:
	var result := PackedStringArray()
	var dir := DirAccess.open(root)
	if dir == null:
		return result
	for file in dir.get_files():
		if file.ends_with(".tscn") and _is_zone(root.path_join(file)):
			result.append(root.path_join(file))
	for sub in dir.get_directories():
		result.append_array(_find_zones(root.path_join(sub)))
	return result


## Scene khu = file .tscn có tham chiếu script ZoneRoot, hoặc script kế thừa ZoneRoot (đấu trường boss Gió...).
## Chỉ đọc các dòng ext_resource ở đầu file thay vì load cả scene (nhanh hơn nhiều)
func _is_zone(path: String) -> bool:
	var header := _read_ext_resources(path)
	if header.contains(ZONE_SCRIPT):
		return true
	if _script_path_regex == null:
		_script_path_regex = RegEx.create_from_string("\\[ext_resource type=\"Script\"[^\\]]*path=\"([^\"]+\\.gd)\"")
	for found: RegExMatch in _script_path_regex.search_all(header):
		if _extends_zone_root(found.get_string(1)):
			return true
	return false


## Script khai báo "extends ZoneRoot" ở mấy dòng đầu (chỉ đọc đầu file, không biên dịch script)
func _extends_zone_root(script_path: String) -> bool:
	for line: String in _read_head(script_path, SCRIPT_HEAD_BYTES).split("\n"):
		if line.begins_with("extends "):
			return line.strip_edges() == "extends ZoneRoot"
	return false


## Các dòng [ext_resource] của file .tscn. Godot luôn ghi chúng trước sub_resource / node nên dừng ở đó.
## Không đọc theo số byte cố định: scene nhiều tài nguyên (khu Lửa tier 1) có script gốc nằm sau 8 KB đầu
func _read_ext_resources(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	var lines := PackedStringArray()
	while not file.eof_reached():
		var line := file.get_line()
		if line.begins_with("[sub_resource") or line.begins_with("[node"):
			break
		if line.begins_with("[ext_resource"):
			lines.append(line)
	return "\n".join(lines)


func _read_head(path: String, bytes: int) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	return file.get_buffer(bytes).get_string_from_utf8()
