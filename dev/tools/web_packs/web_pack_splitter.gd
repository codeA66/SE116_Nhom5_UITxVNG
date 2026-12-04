class_name WebPackSplitter
extends RefCounted
## Chia dữ liệu bản web thành gói chung (tải trước menu) và gói từng khu (tải khi cần), theo WebPackLayout.
## split_web_packs.gd gọi split() sau khi xuất; tests/project/web_packs kiểm tra từng bước ở đây.
##
## Luật chia:
## - Gói chung = bao đóng phụ thuộc của scene chính, autoload, core_roots, MỌI script (kèm preload) và mọi tài nguyên
##   mà script trỏ tới bằng đường dẫn chữ ("res://...", "uid://...", thư mục quét bằng list_directory).
## - Phần còn lại trong bao đóng của scene trong thư mục một khu -> gói khu đó. Hai khu trở lên cùng dùng -> gói chung.
## - Script luôn ở gói chung: class_name và preload phải có sẵn trước khi khu nào được tải.
## - Bảng UID (.godot/uid_cache.bin) của mọi gói nguồn được gộp vào gói chung: game chỉ đọc bảng của gói chính lúc
##   khởi động, gói Web Extra Pack có bảng riêng nên không gộp thì file của nó báo "Invalid UID".

const MANIFEST_FILE := "web_packs.json"
## Bảng UID -> đường dẫn mà Godot đọc lúc khởi động (đường dẫn trong pck, không có res://)
const UID_CACHE_PATH := ".godot/uid_cache.bin"
## Mỗi mục bảng UID: id (s64) + độ dài đường dẫn (u32), rồi tới chuỗi UTF-8
const UID_ENTRY_HEAD := 12
const PCK_MAGIC := 0x43504447
const PCK_FORMAT := 4
const PACK_DIR_ENCRYPTED := 1
const PACK_FILE_ENCRYPTED := 1
## Header pck: magic, format, major, minor, patch, flags (u32) rồi file_base, dir_offset (u64)
const PCK_HEADER_U32_COUNT := 6
const MB := 1048576.0
## Tên file đã xuất mang md5 của đường dẫn gốc: export-<md5>-x.scn, x.png-<md5>.s3tc.ctex
const HASHED_NAME := "(?:export-([0-9a-f]{32})-)|(?:-([0-9a-f]{32})\\.[^/]*$)"
const LITERAL := "(?:res|uid)://[^\"'\\s)%]+"
## File phụ đi kèm tài nguyên, không phải tài nguyên (script luôn ở gói chung nên cũng bỏ)
const IGNORED_EXTENSIONS: Array[String] = ["import", "uid", "gd", "md"]
const SCENE_EXTENSIONS: Array[String] = ["tscn", "scn"]
const SCRIPT_SUFFIXES: Array[String] = [".gdc", ".gd", ".gd.remap"]

## Thông báo lỗi của lần chạy gần nhất
var errors: PackedStringArray = []
## Bao đóng của gói chung ở lần label_files() gần nhất (res_path -> true)
var core_files: Dictionary = {}

var _layout: WebPackLayout
var _deps_cache: Dictionary = {}
var _hashed := RegEx.create_from_string(HASHED_NAME)
var _literal := RegEx.create_from_string(LITERAL)


func _init(layout: WebPackLayout) -> void:
	_layout = layout


## Chia gói trong thư mục bản web đã xuất, ghi core.pck, zone_<khu>.pck và web_packs.json
func split(export_dir: String) -> Error:
	errors.clear()
	var labels := label_files()
	var hashes := hash_index(labels)
	var entries := read_pck_entries_from(export_dir)
	if entries.is_empty():
		return _fail("Không đọc được gói nguồn trong %s" % export_dir)
	var uid_cache := merge_uid_caches(export_dir)
	if not errors.is_empty():
		return FAILED
	for entry: Dictionary in entries:
		if entry["path"] == UID_CACHE_PATH:
			entry["data"] = encode_uid_cache(uid_cache)
			print("Bảng UID gộp: %d mục" % uid_cache.size())
	var by_pack := {}
	for entry: Dictionary in entries:
		var zone := zone_for_entry(entry["path"], labels, hashes)
		if not by_pack.has(zone):
			by_pack[zone] = []
		by_pack[zone].append(entry)
	var manifest := {"main": _layout.core_pack_file, "zones": {}, "prefetch": []}
	for zone: StringName in by_pack:
		var file := pack_file_name(zone)
		var path := export_dir.path_join(file)
		if write_pack(path, by_pack[zone]) != OK:
			return FAILED
		var size_mb := _file_size(path) / MB
		print("%-16s %4d file %7.1f MB" % [file, by_pack[zone].size(), size_mb])
		if size_mb > _layout.max_pack_mb:
			return _fail("%s nặng %.1f MB, vượt %.0f MB" % [file, size_mb, _layout.max_pack_mb])
		if not zone.is_empty():
			manifest["zones"][String(zone)] = {"file": file, "folders": Array(_layout.zone_folders[zone])}
	for zone: StringName in _layout.prefetch_order:
		if manifest["zones"].has(String(zone)):
			manifest["prefetch"].append(String(zone))
	var out := FileAccess.open(export_dir.path_join(MANIFEST_FILE), FileAccess.WRITE)
	if out == null:
		return _fail("Không ghi được %s" % MANIFEST_FILE)
	out.store_string(JSON.stringify(manifest, "\t"))
	out.close()
	return OK


func pack_file_name(zone: StringName) -> String:
	return _layout.core_pack_file if zone.is_empty() else "zone_%s.pck" % zone


## res_path -> khu. File không có trong bảng thuộc gói chung. Ghi lại bao đóng gói chung vào core_files
func label_files() -> Dictionary:
	var scripts: Array[String] = []
	_collect("res://", [".gd"], scripts)
	var sources := {}
	for script_path: String in scripts:
		sources[script_path] = FileAccess.get_file_as_string(script_path)
	var core_roots: Array[String] = [str(ProjectSettings.get_setting("application/run/main_scene"))]
	for property: Dictionary in ProjectSettings.get_property_list():
		var name: String = property["name"]
		if name.begins_with("autoload/"):
			core_roots.append(str(ProjectSettings.get_setting(name)).trim_prefix("*"))
	core_roots.append_array(Array(_layout.core_roots))
	core_roots.append_array(scripts)
	core_roots.append_array(Array(literal_roots(sources)))
	core_files = closure(core_roots)
	var labels := {}
	var shared := {}
	for zone: StringName in _layout.zone_folders:
		var roots: Array[String] = []
		for folder: String in _layout.zone_folders[zone]:
			_collect(folder, SCENE_EXTENSIONS.map(func(ext: String) -> String: return "." + ext), roots)
		for path: String in closure(roots):
			if core_files.has(path) or shared.has(path):
				continue
			if labels.has(path) and labels[path] != zone:
				labels.erase(path)
				shared[path] = true
			else:
				labels[path] = zone
	return labels


## Tài nguyên script trỏ tới bằng đường dẫn chữ, phải nằm ở gói chung vì script có thể tải bất cứ lúc nào.
## Bỏ qua scene của khu (vào khu qua SceneManager.change_zone, nó chờ gói tải xong) và file thuộc chính khu chứa script
func literal_roots(script_sources: Dictionary) -> PackedStringArray:
	var result := PackedStringArray()
	var added := {}
	for script_path: String in script_sources:
		var owner_zone := _layout.zone_of(script_path)
		for found: RegExMatch in _literal.search_all(script_sources[script_path]):
			for target: String in literal_targets(found.get_string()):
				var target_zone := _layout.zone_of(target)
				if added.has(target):
					continue
				if target_zone != &"" and (target_zone == owner_zone or target.get_extension() in SCENE_EXTENSIONS):
					continue
				added[target] = true
				result.append(target)
	return result


## Một đường dẫn chữ -> các file tài nguyên nó trỏ tới. Thư mục (quét bằng list_directory, hoặc phần đầu của đường
## dẫn ghép kiểu <thư mục>/%s.png) thì lấy mọi tài nguyên bên trong, trừ thư mục chứa / nằm trong thư mục khu
## (vd. thư mục levels của bảng dịch chuyển: lấy hết thì cả game dồn vào gói chung).
## Chữ trong comment cũng bị tính: thừa thì chỉ làm gói chung nặng hơn, không làm hỏng game
func literal_targets(text: String) -> Array[String]:
	var targets: Array[String] = []
	var path := text
	if path.begins_with("uid://"):
		var id := ResourceUID.text_to_id(path)
		path = ResourceUID.get_id_path(id) if ResourceUID.has_id(id) else ""
	if path.is_empty():
		return targets
	if DirAccess.dir_exists_absolute(path):
		if not _touches_zone_folder(path):
			_collect_resources(path.trim_suffix("/"), targets)
	elif ResourceLoader.exists(path):
		targets.append(path)
	return targets


func _touches_zone_folder(dir_path: String) -> bool:
	var dir_slash := dir_path.trim_suffix("/") + "/"
	for zone: StringName in _layout.zone_folders:
		for folder: String in _layout.zone_folders[zone]:
			if folder.begins_with(dir_slash) or dir_slash.begins_with(folder):
				return true
	return false


func _collect_resources(dir_path: String, out: Array[String]) -> void:
	var files: Array[String] = []
	_collect(dir_path, [""], files)
	for file: String in files:
		if not file.get_extension() in IGNORED_EXTENSIONS and ResourceLoader.exists(file):
			out.append(file)


## md5 của đường dẫn -> đường dẫn, để nhận ra file đã xuất (tên mang md5)
static func hash_index(labels: Dictionary) -> Dictionary:
	var hashes := {}
	for path: String in labels:
		hashes[path.md5_text()] = path
	return hashes


## Mục trong pck đã xuất -> khu (rỗng = gói chung)
func zone_for_entry(entry_path: String, labels: Dictionary, hashes: Dictionary) -> StringName:
	for suffix: String in SCRIPT_SUFFIXES:
		if entry_path.ends_with(suffix):
			return &""
	var found := _hashed.search(entry_path)
	if found != null:
		var digest := found.get_string(1) if not found.get_string(1).is_empty() else found.get_string(2)
		if hashes.has(digest):
			return labels[hashes[digest]]
	var source := "res://" + entry_path.trim_prefix("res://")
	source = source.trim_suffix(".remap").trim_suffix(".import")
	return labels.get(source, &"")


## Gộp danh mục các gói nguồn trong thư mục; trùng đường dẫn thì lấy gói đứng trước
func read_pck_entries_from(export_dir: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var seen := {}
	for pack_name: String in _layout.source_packs:
		var entries := read_pck_entries(export_dir.path_join(pack_name))
		if entries.is_empty():
			return []
		for entry: Dictionary in entries:
			if not seen.has(entry["path"]):
				seen[entry["path"]] = true
				result.append(entry)
	return result


## Danh mục một file pck: [{path, source, offset, size}], rỗng nếu lỗi (ghi vào errors)
func read_pck_entries(pack_path: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var file := FileAccess.open(pack_path, FileAccess.READ)
	if file == null:
		_fail("Không mở được %s" % pack_path)
		return result
	var header := PackedInt64Array()
	for i in PCK_HEADER_U32_COUNT:
		header.append(file.get_32())
	if header[0] != PCK_MAGIC or header[1] != PCK_FORMAT:
		_fail("%s không phải pck định dạng %d" % [pack_path, PCK_FORMAT])
		return result
	if header[5] & PACK_DIR_ENCRYPTED:
		_fail("%s mã hoá danh mục, tool chưa hỗ trợ" % pack_path)
		return result
	var file_base := file.get_64()
	file.seek(file.get_64())
	var count := file.get_32()
	for i in count:
		var raw := file.get_buffer(file.get_32())
		var zero := raw.find(0)
		var path := (raw if zero < 0 else raw.slice(0, zero)).get_string_from_utf8()
		var offset := file.get_64()
		var size := file.get_64()
		file.get_buffer(16)
		if file.get_32() & PACK_FILE_ENCRYPTED:
			_fail("%s có file mã hoá (%s), tool chưa hỗ trợ" % [pack_path, path])
			return []
		result.append({"path": path, "source": pack_path, "offset": file_base + offset, "size": size})
	return result


## Gộp bảng UID của mọi gói nguồn (id -> đường dẫn). Một id trỏ hai đường dẫn khác nhau thì báo lỗi vào errors
func merge_uid_caches(export_dir: String) -> Dictionary:
	var merged := {}
	for pack_name: String in _layout.source_packs:
		for entry: Dictionary in read_pck_entries(export_dir.path_join(pack_name)):
			if entry["path"] != UID_CACHE_PATH:
				continue
			var cache := decode_uid_cache(read_entry_bytes(entry))
			for id: int in cache:
				if merged.has(id) and merged[id] != cache[id]:
					_fail("UID %s trỏ hai đường dẫn: %s và %s (%s)" % [ResourceUID.id_to_text(id), merged[id], cache[id], pack_name])
					return {}
				merged[id] = cache[id]
	return merged


## Định dạng giống ResourceUID.save_to_cache: số mục (u32), rồi từng mục id (s64), độ dài (u32), đường dẫn UTF-8
func encode_uid_cache(cache: Dictionary) -> PackedByteArray:
	var bytes := PackedByteArray()
	bytes.resize(4)
	bytes.encode_u32(0, cache.size())
	for id: int in cache:
		var path := str(cache[id]).to_utf8_buffer()
		var head := PackedByteArray()
		head.resize(UID_ENTRY_HEAD)
		head.encode_s64(0, id)
		head.encode_u32(8, path.size())
		bytes.append_array(head)
		bytes.append_array(path)
	return bytes


## Ngược lại encode_uid_cache. Dữ liệu cụt / hỏng thì báo lỗi vào errors và trả rỗng
func decode_uid_cache(bytes: PackedByteArray) -> Dictionary:
	var result := {}
	if bytes.size() < 4:
		_fail("Bảng UID rỗng hoặc hỏng (%d byte)" % bytes.size())
		return result
	var count := bytes.decode_u32(0)
	var pos := 4
	for i in count:
		if pos + UID_ENTRY_HEAD > bytes.size():
			_fail("Bảng UID bị cụt ở mục %d/%d" % [i, count])
			return {}
		var id := bytes.decode_s64(pos)
		var length := bytes.decode_u32(pos + 8)
		pos += UID_ENTRY_HEAD
		if pos + length > bytes.size():
			_fail("Bảng UID bị cụt ở mục %d/%d" % [i, count])
			return {}
		result[id] = bytes.slice(pos, pos + length).get_string_from_utf8()
		pos += length
	return result


## Nội dung một mục đọc được từ read_pck_entries
func read_entry_bytes(entry: Dictionary) -> PackedByteArray:
	var file := FileAccess.open(entry["source"], FileAccess.READ)
	if file == null:
		_fail("Không mở được %s" % entry["source"])
		return PackedByteArray()
	file.seek(entry["offset"])
	return file.get_buffer(entry["size"])


## Mục có "data" (vd. bảng UID đã gộp) ghi nội dung đó thay cho byte trong gói nguồn
func write_pack(pack_path: String, entries: Array) -> Error:
	var packer := PCKPacker.new()
	var error := packer.pck_start(pack_path)
	if error != OK:
		return _fail("Không tạo được %s (%s)" % [pack_path, error_string(error)])
	var sources := {}
	for entry: Dictionary in entries:
		if entry.has("data"):
			error = packer.add_file_from_buffer("res://" + entry["path"], entry["data"])
			if error != OK:
				return _fail("Không thêm được %s (%s)" % [entry["path"], error_string(error)])
			continue
		if not sources.has(entry["source"]):
			sources[entry["source"]] = FileAccess.open(entry["source"], FileAccess.READ)
		var source: FileAccess = sources[entry["source"]]
		if source == null:
			return _fail("Không mở được %s" % entry["source"])
		source.seek(entry["offset"])
		error = packer.add_file_from_buffer("res://" + entry["path"], source.get_buffer(entry["size"]))
		if error != OK:
			return _fail("Không thêm được %s (%s)" % [entry["path"], error_string(error)])
	error = packer.flush()
	if error != OK:
		return _fail("Không ghi xong %s (%s)" % [pack_path, error_string(error)])
	return OK


func closure(roots: Array[String]) -> Dictionary:
	var seen := {}
	var stack: Array[String] = roots.duplicate()
	while not stack.is_empty():
		var path: String = stack.pop_back()
		if path.is_empty() or seen.has(path):
			continue
		seen[path] = true
		for dep: String in dependencies(path):
			if not seen.has(dep):
				stack.append(dep)
	return seen


func dependencies(path: String) -> Array[String]:
	if _deps_cache.has(path):
		return _deps_cache[path]
	var result: Array[String] = []
	if ResourceLoader.exists(path):
		for raw: String in ResourceLoader.get_dependencies(path):
			# Dạng "uid://...::Type::res://path" hoặc chỉ đường dẫn
			var dep: String = raw.get_slice("::", raw.get_slice_count("::") - 1)
			if dep.begins_with("uid://"):
				var id := ResourceUID.text_to_id(dep)
				dep = ResourceUID.get_id_path(id) if ResourceUID.has_id(id) else ""
			if not dep.is_empty():
				result.append(dep)
	_deps_cache[path] = result
	return result


func _collect(dir_path: String, extensions: Array, out: Array[String]) -> void:
	for folder: String in _layout.skip_folders:
		if (dir_path + "/").begins_with(folder):
			return
	var dir := DirAccess.open(dir_path)
	# Thư mục có .gdignore (vd. docs/) Godot không nhập, không xuất: script trong đó không chạy trong game
	if dir == null or dir.file_exists(".gdignore"):
		return
	for sub: String in dir.get_directories():
		_collect(dir_path.path_join(sub), extensions, out)
	for file: String in dir.get_files():
		for extension: String in extensions:
			if file.ends_with(extension):
				out.append(dir_path.path_join(file))
				break


func _file_size(path: String) -> int:
	var file := FileAccess.open(path, FileAccess.READ)
	return file.get_length() if file != null else 0


func _fail(message: String) -> Error:
	errors.append(message)
	push_error("[WebPackSplitter] " + message)
	return FAILED
