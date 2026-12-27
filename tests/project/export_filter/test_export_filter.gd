extends Node
## File bị loại khỏi bản export (exclude_filter trong export_presets.cfg) thì không được có file nào trong game còn dùng.
## Lỗi 26/12/2026: cối gió bến phà dùng lại script từng bị loại vì "không ai dùng"; editor chạy bình thường, bản web
## thiếu script, còn bản Windows vẫn build xanh. Test này báo đỏ ngay ở PR thay vì sau khi merge.
##
## ===== USE CASE =====
## UC1  Cấu hình export hiện tại không loại nhầm file đang dùng, ở mọi preset.
## UC2  Script dùng class hoặc đường dẫn của file bị loại -> báo lỗi.
## UC3  Tên class / đường dẫn chỉ nằm trong comment, đường dẫn node ($A/TenClass) hay chuỗi thường -> bỏ qua.
## UC4  File bị loại ở gói Web chính nhưng có trong gói Web phụ (Web Extra Pack) -> hợp lệ.
## UC5  Nơi dùng cũng bị loại -> hợp lệ.
##
## ===== TEST CASE =====
## TC1 (UC2)  Mẫu dùng class, preload đường dẫn -> tìm ra đủ hai file.
## TC2 (UC3)  Mẫu chỉ nhắc trong comment, $Node, chuỗi -> không tìm ra file nào.
## TC3 (UC2, UC4, UC5)  Ba file mẫu, đổi danh sách loại -> đúng số lỗi từng trường hợp.
## TC4 (UC1)  Quét project với từng preset: 0 lỗi, và quét được đủ nhiều file.

const PRESETS_PATH := "res://export_presets.cfg"
## Không nằm trong game: test, công cụ dựng, bản xuất, dữ liệu của editor
const SKIP_DIRS: PackedStringArray = ["res://tests", "res://dev", "res://output", "res://.godot", "res://.claude"]
const RESOURCE_TYPES: PackedStringArray = ["tscn", "scn", "tres", "res"]
const TEXT_TYPES: PackedStringArray = ["gd", "gdshader", "gdshaderinc"]
## Quét được ít hơn mức này nghĩa là đường quét hỏng chứ không phải project sạch
const MIN_FILES: int = 1000

var _fails: int = 0
var _class_paths: Dictionary[StringName, String] = {}
var _path_pattern := RegEx.create_from_string("(?:res|uid)://[^\"'\\s]+")
var _word_pattern := RegEx.create_from_string("\\b[A-Z]\\w+")
var _node_path_pattern := RegEx.create_from_string("\\$[\\w/%]+")


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	_tc1_script_uses()
	_tc2_only_mentioned()
	_tc3_filter_rules()
	_tc4_project()
	print("RESULT fails=%d" % _fails)
	get_tree().quit()


func _tc1_script_uses() -> void:
	_class_paths = {&"SampleThing": "res://sample_thing.gd"}
	var found := _script_uses("extends SampleThing\nconst A := preload(\"res://sample.tscn\")\n")
	_check(found.size() == 2 and found.has("res://sample_thing.gd") and found.has("res://sample.tscn"),
		"TC1: tìm ra class và đường dẫn đang dùng %s" % [found.keys()])


func _tc2_only_mentioned() -> void:
	_class_paths = {&"SampleThing": "res://sample_thing.gd"}
	var found := _script_uses("## SampleThing, res://sample.tscn\n@onready var a: Node = $Box/SampleThing\nvar b := \"SampleThing\"\n")
	_check(found.is_empty(), "TC2: chỉ nhắc tên thì không tính %s" % [found.keys()])


func _tc3_filter_rules() -> void:
	var uses := {"res://a.gd": {"res://b.gd": true}, "res://b.gd": {}, "res://c.gd": {"res://b.gd": true}}
	_check(_find_missing(uses, ["b.gd"], {}).size() == 1, "TC3: file bị loại còn nơi dùng thì báo lỗi")
	_check(_find_missing(uses, ["b.gd"], {"res://b.gd": true}).is_empty(), "TC3: có trong gói phụ thì hợp lệ")
	_check(_find_missing(uses, ["b.gd", "a.*", "c.gd"], {}).is_empty(), "TC3: nơi dùng cũng bị loại thì hợp lệ")


func _tc4_project() -> void:
	_class_paths.clear()
	for entry: Dictionary in ProjectSettings.get_global_class_list():
		_class_paths[entry["class"]] = entry["path"]
	var uses := {}
	_collect("res://", uses)
	_check(uses.size() >= MIN_FILES, "TC4: quét %d file (cần >= %d)" % [uses.size(), MIN_FILES])
	var presets := ConfigFile.new()
	_check(presets.load(PRESETS_PATH) == OK, "TC4: đọc được %s" % PRESETS_PATH)
	var checked := 0
	for section: String in presets.get_sections():
		# Preset "resources" là gói phụ đi kèm gói chính cùng nền tảng, không phải một bản game đứng riêng
		if section.ends_with(".options") or presets.get_value(section, "export_filter", "") != "all_resources":
			continue
		checked += 1
		var extra := _companion_files(presets, str(presets.get_value(section, "platform", "")), uses)
		var missing := _find_missing(uses, _filters(presets, section), extra)
		for path: String in missing:
			print("   %s bị loại nhưng còn dùng ở %s" % [path, missing[path]])
		_check(missing.is_empty(), "TC4: bản %s không loại nhầm file đang dùng (%d file)"
			% [presets.get_value(section, "name", section), missing.size()])
	_check(checked > 0, "TC4: có %d bản game để kiểm tra" % checked)


## File bị loại -> một nơi còn dùng nó trong bản game
func _find_missing(uses: Dictionary, filters: PackedStringArray, extra: Dictionary) -> Dictionary:
	var excluded := {}
	for path: String in uses:
		if not extra.has(path) and _is_excluded(path, filters):
			excluded[path] = true
	var checked: Dictionary[String, bool] = {}
	var missing := {}
	for user: String in uses:
		if excluded.has(user):
			continue
		for path: String in uses[user]:
			# Đường dẫn thư mục (save_manager nhận biết test bằng "res://tests/") không phải là một file được nạp
			if extra.has(path) or path == user or path.ends_with("/"):
				continue
			if not checked.has(path):
				checked[path] = _is_excluded(path, filters)
			if checked[path] and not missing.has(path):
				missing[path] = user
	return missing


## Mọi file nằm trong các gói phụ của một nền tảng: file được chọn và những thứ chúng kéo theo, trừ file gói đó loại
func _companion_files(presets: ConfigFile, platform: String, uses: Dictionary) -> Dictionary:
	var result := {}
	for section: String in presets.get_sections():
		if presets.get_value(section, "export_filter", "") != "resources" \
				or presets.get_value(section, "platform", "") != platform:
			continue
		var filters := _filters(presets, section)
		var queue: Array = Array(presets.get_value(section, "export_files", PackedStringArray()))
		while not queue.is_empty():
			var path: String = queue.pop_back()
			if result.has(path) or _is_excluded(path, filters):
				continue
			result[path] = true
			queue.append_array((uses.get(path, {}) as Dictionary).keys())
	return result


func _filters(presets: ConfigFile, section: String) -> PackedStringArray:
	var result: PackedStringArray = []
	for part: String in str(presets.get_value(section, "exclude_filter", "")).split(",", false):
		result.append(part.strip_edges())
	return result


## Khớp như Godot lúc export: không phân biệt hoa thường, thử cả đường dẫn có và không có res://
func _is_excluded(path: String, filters: PackedStringArray) -> bool:
	var short := path.trim_prefix("res://")
	for filter: String in filters:
		if short.matchn(filter) or path.matchn(filter):
			return true
	return false


func _collect(dir_path: String, uses: Dictionary) -> void:
	if SKIP_DIRS.has(dir_path.trim_suffix("/")) or FileAccess.file_exists(dir_path.path_join(".gdignore")):
		return
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	for file: String in dir.get_files():
		var path := dir_path.path_join(file)
		var type := file.get_extension().to_lower()
		if RESOURCE_TYPES.has(type):
			uses[path] = _resource_uses(path)
		elif TEXT_TYPES.has(type):
			uses[path] = _script_uses(FileAccess.get_file_as_string(path))
	for sub: String in dir.get_directories():
		_collect(dir_path.path_join(sub), uses)


## Hỏi thẳng engine nên đọc được cả scene nhị phân (.scn)
func _resource_uses(path: String) -> Dictionary:
	var result := {}
	for dependency: String in ResourceLoader.get_dependencies(path):
		# Dạng "uid::loại::đường dẫn" hoặc chỉ có đường dẫn
		var target := _to_path(dependency.get_slice("::", 0))
		if not target.begins_with("res://"):
			target = dependency.get_slice("::", dependency.get_slice_count("::") - 1)
		result[target] = true
	return result


func _script_uses(source: String) -> Dictionary:
	var result := {}
	for line: String in source.split("\n"):
		var parts := _split_line(line)
		for m: RegExMatch in _path_pattern.search_all(parts[1]):
			result[_to_path(m.get_string())] = true
		for m: RegExMatch in _word_pattern.search_all(_node_path_pattern.sub(parts[0], "", true)):
			var word := StringName(m.get_string())
			if _class_paths.has(word):
				result[_class_paths[word]] = true
	return result


func _to_path(reference: String) -> String:
	if not reference.begins_with("uid://"):
		return reference
	var id := ResourceUID.text_to_id(reference)
	return ResourceUID.get_id_path(id) if ResourceUID.has_id(id) else ""


## Tách một dòng thành [phần lệnh, phần chữ trong chuỗi], bỏ comment
func _split_line(line: String) -> PackedStringArray:
	var code := ""
	var text := ""
	var quote := ""
	for c: String in line:
		if quote.is_empty():
			if c == "#":
				break
			if c == "\"" or c == "'":
				quote = c
			else:
				code += c
		elif c == quote:
			quote = ""
			text += "\n"
		else:
			text += c
	return [code, text]


func _check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		_fails += 1
