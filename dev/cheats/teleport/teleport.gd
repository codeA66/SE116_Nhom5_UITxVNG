extends DevCheat
## Dịch chuyển tới bất kỳ checkpoint nào của game với tiến trình y như chơi thật tới đó: đồ, kỹ năng, cổng, boss trước
## chỗ đó đã xong, phía sau còn nguyên. Giống bấm "Chơi tiếp" từ một bản save lưu ở checkpoint ấy.
## Danh sách và tiến trình nằm ở routes/*.tres (DevRoute). Scene khu không thuộc tuyến nào là phòng thử: xếp cuối,
## vào thẳng và giữ nguyên tiến trình đang có.

const ROUTES_DIR := "res://dev/cheats/teleport/routes/"
const LEVELS_DIR := "res://levels/"
const ZONE_SCRIPT := "res://levels/_base/zone_root.gd"
const TEST_ZONE_LABEL := "Phòng thử, không phải game thật: %s"
## Dòng "extends" nằm ở đầu script (sau class_name nếu có): chừng này dòng là đủ
const SCRIPT_HEAD_LINES := 5

## Mọi chỗ của mọi tuyến theo thứ tự chơi
var _steps: Array[DevRouteStep] = []
var _test_zones: PackedStringArray = []
var _script_path_regex: RegEx
## Tiến trình chờ khu mới vào cây mới áp; null = không chờ
var _pending: PlayerProgress


func _init() -> void:
	title = "Dịch chuyển"
	group = "4. Di chuyển"
	kind = Kind.CHOICE
	order = 0


func get_choices(_console: DevConsole) -> PackedStringArray:
	if _steps.is_empty():
		_steps = _load_steps()
		_test_zones = _find_test_zones()
	var choices := PackedStringArray()
	for step: DevRouteStep in _steps:
		choices.append(step.title)
	for zone: String in _test_zones:
		choices.append(TEST_ZONE_LABEL % zone.get_file().get_basename())
	return choices


func choose(console: DevConsole, index: int) -> void:
	if index < 0 or SceneManager.is_busy():
		return
	# Lượt đấu boss giữ một bản tiến trình riêng và sẽ trả nó về khi kết thúc: đóng lượt trước để không đè lên
	if BossRush.is_active():
		BossRush.abort()
	if index < _steps.size():
		_enter_step(console, index)
	elif index - _steps.size() < _test_zones.size():
		SceneManager.change_zone(_test_zones[index - _steps.size()])


func _enter_step(console: DevConsole, index: int) -> void:
	var step: DevRouteStep = _steps[index]
	_pending = _build_progress(index)
	console.get_tree().node_added.connect(_on_node_added)
	SceneManager.zone_change_failed.connect(_on_zone_change_failed)
	SceneManager.change_zone(step.zone_path, step.spawn_id)


func _build_progress(index: int) -> PlayerProgress:
	var progress := PlayerProgress.new()
	progress.difficulty_id = GameState.progress.difficulty_id
	for i: int in index + 1:
		_steps[i].add_to(progress)
	return progress


## Gốc khu mới vừa vào cây: khu cũ đã bị xoá, con của khu mới chưa chạy _ready. Đổi tiến trình sớm hơn thì cổng, trận
## và cắt cảnh của khu cũ phản ứng theo cờ mới, có thể ghi thêm cờ sai vào tiến trình vừa dựng
func _on_node_added(node: Node) -> void:
	if not node is ZoneRoot or node.get_parent() != node.get_tree().root:
		return
	var progress: PlayerProgress = _pending
	_stop_waiting()
	GameState.replace_progress(progress)


func _on_zone_change_failed(_zone_path: String) -> void:
	_stop_waiting()


## node_added bắn cho mọi node vào cây nên chỉ nghe trong lúc chờ
func _stop_waiting() -> void:
	_pending = null
	var tree := Engine.get_main_loop() as SceneTree
	if tree.node_added.is_connected(_on_node_added):
		tree.node_added.disconnect(_on_node_added)
	if SceneManager.zone_change_failed.is_connected(_on_zone_change_failed):
		SceneManager.zone_change_failed.disconnect(_on_zone_change_failed)


func _load_steps() -> Array[DevRouteStep]:
	var routes: Array[DevRoute] = []
	for file: String in DirAccess.get_files_at(ROUTES_DIR):
		# Bản export debug đổi .tres thành .tres.remap
		var route := load(ROUTES_DIR + file.trim_suffix(".remap")) as DevRoute
		if route:
			routes.append(route)
	routes.sort_custom(func(a: DevRoute, b: DevRoute) -> bool: return a.order < b.order)
	var result: Array[DevRouteStep] = []
	for route: DevRoute in routes:
		result.append_array(route.steps)
	return result


func _find_test_zones() -> PackedStringArray:
	var routed := PackedStringArray()
	for step: DevRouteStep in _steps:
		routed.append(step.zone_path)
	var result := PackedStringArray()
	for zone: String in _find_zones(LEVELS_DIR):
		if not routed.has(zone):
			result.append(zone)
	return result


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


## Script khai báo "extends ZoneRoot" ở mấy dòng đầu (chỉ đọc đầu file, không biên dịch script). Đọc theo dòng, không
## theo số byte: cắt giữa một chữ tiếng Việt thì Godot báo lỗi Unicode
func _extends_zone_root(script_path: String) -> bool:
	var file := FileAccess.open(script_path, FileAccess.READ)
	if file == null:
		return false
	for i: int in SCRIPT_HEAD_LINES:
		var line := file.get_line()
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
