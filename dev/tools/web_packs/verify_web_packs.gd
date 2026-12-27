extends SceneTree
## Kiểm tra bản web đã chia gói, chạy giống lúc người chơi mới vào: chỉ có core.pck, vào menu, rồi nạp từng gói khu
## theo thứ tự prefetch, vào scene chính của khu và nạp MỌI tài nguyên trong gói. Thiếu file ở giai đoạn nào thì báo
## FAIL kèm giai đoạn đó (vd. menu cần file nằm trong gói khu). Chạy trên máy (không cần trình duyệt), sau split:
##   Godot --main-pack D:/FoxyWeb/core.pck -s <đường dẫn tuyệt đối tới file này> -- D:/FoxyWeb
## Nên đặt APPDATA sang thư mục tạm để không đụng save thật. In "RESULT fails=N"; N > 0 thì không được đóng gói.

## Lỗi nạp tài nguyên (thiếu file trong gói đang có); lỗi khác chỉ in ra để xem
const MISSING_PATTERNS: PackedStringArray = [
	"Cannot open file", "Failed loading resource", "No loader found", "Resource file not found",
	"Can't load dependency", "Failed to load script",
]
const REGISTRY_PATH := "res://resources/world/zones/zone_registry.tres"
## Số frame chờ mỗi giai đoạn (menu dựng xong, khu tải xong và ZoneRoot đặt player)
const SETTLE_FRAMES := 600
## Group của màn nhận thưởng (RewardAcquireScreen.PRESENTER_GROUP), ghi lại ở đây để tool không phụ thuộc class trong gói
const REWARD_GROUP := &"reward_presenter"
## Phím xác nhận màn nhận thưởng, bấm lại sau mỗi chừng này frame vì màn chỉ nhận phím khi bảng đã hiện xong
const CONFIRM_ACTION := &"interact"
const CONFIRM_EVERY_FRAMES := 30
## Header pck định dạng 4: 6 số u32 rồi file_base, dir_offset (u64); mỗi mục: độ dài, đường dẫn, offset, size, md5, cờ
const PCK_DIR_OFFSET_POS := 32
const PCK_ENTRY_TAIL_BYTES := 8 + 8 + 16 + 4

var _fails: int = 0
var _stage: String = ""
var _logger: StageLogger


## Gom lỗi engine theo giai đoạn. Logger có thể được gọi từ luồng khác nên khoá lại
class StageLogger extends Logger:
	var errors: PackedStringArray = []
	var _mutex := Mutex.new()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, _error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		_mutex.lock()
		errors.append("%s %s (%s:%d %s)" % [code, rationale, file, line, function])
		_mutex.unlock()

	func take() -> PackedStringArray:
		_mutex.lock()
		var taken := errors.duplicate()
		errors.clear()
		_mutex.unlock()
		return taken


func _init() -> void:
	_logger = StageLogger.new()
	OS.add_logger(_logger)
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		_check(false, "Cách dùng: Godot --main-pack <dir>/core.pck -s <file này> -- <dir>")
		_finish()
		return
	var pack_dir := args[0]
	var manifest: Variant = JSON.parse_string(FileAccess.get_file_as_string(pack_dir.path_join("web_packs.json")))
	if not manifest is Dictionary:
		_check(false, "Không đọc được web_packs.json trong %s" % pack_dir)
		_finish()
		return
	_stage = "menu"
	var main_scene := str(ProjectSettings.get_setting("application/run/main_scene"))
	change_scene_to_file(main_scene)
	await _settle()
	_check(current_scene != null, "menu: scene chính %s chạy được" % main_scene)
	_report_stage()
	var entries := _zone_entries(manifest)
	for zone: String in manifest.get("prefetch", []):
		_stage = zone
		var file: String = manifest["zones"][zone]["file"]
		_check(ProjectSettings.load_resource_pack(pack_dir.path_join(file), false), "%s: nạp được %s" % [zone, file])
		var entry: String = entries.get(zone, "")
		# Phần còn lại của khu chia chặng (gói có requires, không có scene đầu chặng) không có cửa vào riêng: chỉ nạp thử
		if not entry.is_empty() or manifest["zones"][zone].get("requires", []).is_empty():
			_check(not entry.is_empty() and ResourceLoader.exists(entry), "%s: có scene chính '%s'" % [zone, entry])
		if not entry.is_empty():
			root.get_node(^"SceneManager").call(&"change_zone", entry)
			await _settle()
			var now := current_scene.scene_file_path if current_scene != null else ""
			_check(now == entry, "%s: đã vào %s (đang ở '%s')" % [zone, entry, now])
			await _close_reward()
			_check(not paused, "%s: game không còn bị dừng, sang khu khác được" % zone)
		var paths := _pack_resources(pack_dir.path_join(file))
		var failed := 0
		for path: String in paths:
			if ResourceLoader.load(path) == null:
				failed += 1
		_check(paths.size() > 0 and failed == 0, "%s: nạp %d tài nguyên trong gói, %d lỗi" % [zone, paths.size(), failed])
		_report_stage()
	_finish()


## Gói -> scene chính: gói chặng là chính scene đầu chặng, gói khu lấy từ zone_registry (khu có nhiều scene chính thì lấy
## scene đầu tiên khớp thư mục mà chưa thuộc gói chặng nào)
func _zone_entries(manifest: Dictionary) -> Dictionary:
	var result := {}
	for zone: String in manifest["zones"]:
		for folder: String in manifest["zones"][zone]["folders"]:
			if not folder.ends_with("/"):
				result[zone] = folder
	var registry: Resource = load(REGISTRY_PATH)
	var zones: Array = [registry.get(&"hub")] + Array(registry.get(&"element_zones"))
	for zone_data: Resource in zones:
		if zone_data == null:
			continue
		var scene_path: String = zone_data.get(&"scene_path")
		for zone: String in manifest["zones"]:
			for folder: String in manifest["zones"][zone]["folders"]:
				if scene_path.begins_with(folder) and not result.has(zone) and not result.values().has(scene_path):
					result[zone] = scene_path
	return result


func _settle() -> void:
	for i in SETTLE_FRAMES:
		await process_frame


## Khu tặng vũ khí lúc vào lần đầu (Lửa) thì dừng game chờ bấm OK: bấm như người chơi. Bỏ qua thì game dừng mãi và
## lần đổi khu sau đứng im ở màn mờ đen
func _close_reward() -> void:
	var screen := get_first_node_in_group(REWARD_GROUP)
	if screen == null:
		return
	for i in SETTLE_FRAMES:
		if not screen.call(&"is_busy"):
			return
		if i % CONFIRM_EVERY_FRAMES == 0:
			_tap(CONFIRM_ACTION)
		await process_frame


func _tap(action: StringName) -> void:
	for is_down: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = is_down
		Input.parse_input_event(event)


func _report_stage() -> void:
	var missing := 0
	for line: String in _logger.take():
		var is_missing := false
		for pattern: String in MISSING_PATTERNS:
			if line.contains(pattern):
				is_missing = true
				break
		if is_missing:
			missing += 1
			print("  [%s] THIẾU: %s" % [_stage, line])
		else:
			print("  [%s] lỗi khác (không tính): %s" % [_stage, line])
	_check(missing == 0, "%s: không thiếu file (%d lỗi thiếu)" % [_stage, missing])


## Đường dẫn tài nguyên gốc trong gói, đọc từ danh mục pck (mục .remap / .import và file thường). Tự đọc danh mục,
## không dùng WebPackSplitter để tool này không phụ thuộc vào thứ nó đang kiểm tra
func _pack_resources(pack_path: String) -> PackedStringArray:
	var result := PackedStringArray()
	var file := FileAccess.open(pack_path, FileAccess.READ)
	if file == null:
		return result
	file.seek(PCK_DIR_OFFSET_POS)
	file.seek(file.get_64())
	for i in file.get_32():
		var raw := file.get_buffer(file.get_32())
		var zero := raw.find(0)
		var path := (raw if zero < 0 else raw.slice(0, zero)).get_string_from_utf8()
		file.get_buffer(PCK_ENTRY_TAIL_BYTES)
		if path.begins_with(".godot/") or path.ends_with(".gdc"):
			continue
		path = "res://" + path.trim_suffix(".remap").trim_suffix(".import")
		if ResourceLoader.exists(path):
			result.append(path)
	return result


func _check(ok: bool, message: String) -> void:
	if ok:
		print("PASS ", message)
	else:
		_fails += 1
		print("FAIL ", message)


func _finish() -> void:
	print("RESULT fails=%d" % _fails)
	quit(1 if _fails > 0 else 0)
