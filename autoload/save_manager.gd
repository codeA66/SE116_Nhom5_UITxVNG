extends Node
## Autoload "SaveManager": ghi/đọc tiến trình ra file JSON. Các lần lưu giữa checkpoint giữ nguyên điểm hồi sinh.
## Có SLOT_COUNT ô hồ sơ, mỗi ô một file; mọi hàm đọc/ghi làm trên ô đang chọn (current_slot).
## Lưu đường dẫn res:// thay vì file .tres: đọc .tres từ bên ngoài có thể chạy script nhúng trong đó.
## Phải đứng sau GameState trong danh sách autoload.

signal saved
signal loaded
signal slot_changed(slot: int)
signal slot_deleted(slot: int)

const SLOT_COUNT := 4
const SLOT_FILE_FORMAT := "save_%d.json"
const TEMP_SUFFIX := ".tmp"
## Bản lưu ngay trước bản hiện tại: file chính hỏng thì đọc bản này
const BACKUP_SUFFIX := ".bak"
## File hỏng được cất sang tên này khi đã phục hồi từ bản .bak, không bị ghi đè
const CORRUPT_SUFFIX := ".corrupt"
## Ghi nhớ ô dùng lần cuối: chạy thẳng một khu bằng F6 vẫn nạp đúng hồ sơ đang chơi
const META_FILE := "save_meta.cfg"
## File save trước khi có nhiều ô: tự chuyển sang ô 1 lần đầu chạy bản mới
const LEGACY_PATH := "user://savegame.json"
const PHYSICS_DRAIN := preload("res://ui/transition/scene_physics_drain.gd")
const ZONE_REGISTRY_PATH := "res://resources/world/zones/zone_registry.tres"
## Tăng khi đổi định dạng file, kèm xử lý chuyển đổi trong from_dict
const SAVE_VERSION := 9
## Chạy scene trong thư mục này (test, sandbox) thì tự dùng TEST_STORAGE_DIR, không bao giờ đụng save thật
const TEST_SCENE_PREFIX := "res://tests/"
const TEST_STORAGE_DIR := "user://test_runs/"

var current_slot: int = 1
## Thư mục chứa các file hồ sơ. Test đổi sang thư mục riêng để không bao giờ đụng save thật của người chơi
var storage_dir: String = "user://"
var _resetting: bool = false
## Đã dùng cheat dev: tiến trình trong bộ nhớ không còn thật, không ghi đè save tới khi tắt game
var _saving_blocked: bool = false
## Số chế độ chơi riêng (Boss Rush...) đang tạm dừng ghi save; > 0 = không ghi
var _suspend_count: int = 0
## Ô vừa nạp có file nhưng không đọc được bản nào; không ghi đè cho tới khi người chơi xoá ô. 0 = không có
var _unreadable_slot: int = 0


func _ready() -> void:
	# Phải đổi thư mục trước mọi lần đọc/ghi: test quên block_saving() từng ghi đè save thật của người chơi
	if is_test_run(OS.get_cmdline_args()):
		use_storage_dir(TEST_STORAGE_DIR)
	else:
		migrate_legacy_save(LEGACY_PATH)
	current_slot = _read_last_slot()
	load_game()
	GameState.progress_committed.connect(save_game)
	GameState.knowledge_committed.connect(_save_committed)


func _unhandled_input(event: InputEvent) -> void:
	# Phím xóa save chỉ có trong bản debug, bản export không bị ảnh hưởng
	if OS.is_debug_build() and event.is_action_pressed(&"debug_reset_save") and not event.is_echo():
		reset_game()


## args có scene nằm trong TEST_SCENE_PREFIX (chạy test từ dòng lệnh hoặc F6 trong editor)
func is_test_run(args: PackedStringArray) -> bool:
	for arg in args:
		if arg.begins_with(TEST_SCENE_PREFIX):
			return true
	return false


## Đổi thư mục chứa hồ sơ (test dùng thư mục riêng). Đọc lại ô dùng lần cuối trong thư mục đó
func use_storage_dir(dir: String) -> void:
	storage_dir = dir
	_unreadable_slot = 0
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	current_slot = _read_last_slot()


## Chọn ô hồ sơ để đọc/ghi từ giờ (menu chọn hồ sơ gọi). Không tự nạp: nơi gọi quyết định nạp hay bắt đầu mới
func select_slot(slot: int) -> void:
	current_slot = clampi(slot, 1, SLOT_COUNT)
	_write_last_slot(current_slot)
	slot_changed.emit(current_slot)


func get_slot_path(slot: int) -> String:
	return storage_dir.path_join(SLOT_FILE_FORMAT % clampi(slot, 1, SLOT_COUNT))


## Ô có file (kể cả file hỏng: xem is_slot_corrupt)
func slot_has_save(slot: int) -> bool:
	return FileAccess.file_exists(_existing_slot_path(slot))


## Ô có file nhưng cả bản chính lẫn bản .bak đều không đọc được
func is_slot_corrupt(slot: int) -> bool:
	return slot_has_save(slot) and _read_slot(slot).is_empty()


## Đọc tiến trình của một ô để hiện trên menu, KHÔNG nạp vào GameState. Ô trống / hỏng trả về null
func peek_slot(slot: int) -> PlayerProgress:
	var data := _read_slot(slot)
	return from_dict(data) if not data.is_empty() else null


func delete_slot(slot: int) -> void:
	var path := get_slot_path(slot)
	for suffix: String in [BACKUP_SUFFIX, TEMP_SUFFIX, CORRUPT_SUFFIX, ""]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	if slot == _unreadable_slot:
		_unreadable_slot = 0
	slot_deleted.emit(slot)


## Ô cho nút "Tiếp tục" của menu chính: ô dùng lần cuối nếu còn đọc được, không thì ô đọc được có file mới nhất; 0 = không có
func get_continue_slot() -> int:
	var last := _read_last_slot()
	if _is_slot_readable(last):
		return last
	var best := 0
	var best_time := -1
	for slot in range(1, SLOT_COUNT + 1):
		if not _is_slot_readable(slot):
			continue
		var time := FileAccess.get_modified_time(_existing_slot_path(slot))
		if time > best_time:
			best_time = time
			best = slot
	return best


func has_save() -> bool:
	return slot_has_save(current_slot)


## Chặn ghi save tới hết phiên chơi (không mở lại được: cheat đã sửa tiến trình trong bộ nhớ)
func block_saving() -> void:
	_saving_blocked = true


func is_saving_blocked() -> bool:
	return _saving_blocked


## Tạm dừng ghi save (chế độ chơi riêng thay tiến trình tạm vào GameState). Mỗi lần gọi phải có một resume_saving()
func suspend_saving() -> void:
	_suspend_count += 1


func resume_saving() -> void:
	_suspend_count = maxi(_suspend_count - 1, 0)


func is_saving_suspended() -> bool:
	return _suspend_count > 0


func save_game() -> bool:
	if not _write_progress(GameState.progress):
		return false
	saved.emit()
	return true


## Chỉ áp giao dịch vào phiên chơi sau khi bản lưu mới đã thay file cũ.
func save_upgrade_transaction(candidate: PlayerProgress, apply: Callable) -> bool:
	if not apply.is_valid() or not _write_progress(candidate):
		return false
	apply.call()
	saved.emit()
	return true


## false = ô trống hoặc hỏng (is_slot_corrupt), GameState giữ nguyên
func load_game() -> bool:
	_unreadable_slot = 0
	var data := _read_slot(current_slot)
	if data.is_empty():
		if slot_has_save(current_slot):
			_unreadable_slot = current_slot
		return false
	_set_aside_corrupt_main(current_slot)
	GameState.replace_progress(from_dict(data))
	loaded.emit()
	return true


func delete_save() -> void:
	delete_slot(current_slot)


## Xóa save, về tiến trình trống và tải lại scene hiện tại
func reset_game() -> void:
	var tree := get_tree()
	var scene := tree.current_scene
	if _resetting or SceneManager.is_busy() or scene == null:
		return
	_resetting = true
	var physics_drain := PHYSICS_DRAIN.new()
	await physics_drain.prepare(scene)
	delete_save()
	GameState.replace_progress(PlayerProgress.new())
	var error := tree.reload_current_scene()
	if error == OK:
		physics_drain.clear()
		await tree.scene_changed
	else:
		await physics_drain.restore()
		push_error("SaveManager: không tải lại được scene (%s)" % error)
	_resetting = false


## Tiến trình -> từ điển ghi file JSON (public để test kiểm định dạng mà không ghi file thật)
func to_dict(progress: PlayerProgress) -> Dictionary:
	var weapon_paths: Array[String] = []
	for weapon in progress.weapons:
		weapon_paths.append(weapon.resource_path)
	var ability_paths: Array[String] = []
	for ability in progress.abilities:
		ability_paths.append(ability.resource_path)
	var flag_ids: Array[String] = []
	for flag in progress.flags:
		flag_ids.append(String(flag))
	return {
		"version": SAVE_VERSION,
		"weapon": progress.weapon.resource_path if progress.weapon else "",
		"weapons": weapon_paths,
		# Vũ khí đã nhặt nhưng không trang bị (thiếu khóa = save cũ, chỉ có vũ khí đang trang bị)
		"weapon_collection": _serialize_paths(progress.weapon_collection),
		"abilities": ability_paths,
		"flags": flag_ids,
		# Từ version 4: nguyên tố đang ghép ở từng ô vũ khí (ô -> id nguyên tố)
		"fusions": _serialize_fusions(progress),
		"checkpoint": {"zone": progress.checkpoint_zone, "spawn": String(progress.checkpoint_spawn_id)},
		# Từ version 5: tiền theo loại (CurrencyData.id -> số)
		"currencies": _serialize_currencies(progress),
		# Từ version 6: vật phẩm đếm số lượng, cấp kỹ năng, bùa
		"items": _serialize_counts(progress.items),
		"ability_levels": _serialize_counts(progress.ability_levels),
		"charms": _serialize_ids(progress.charms),
		"equipped_charms": _serialize_ids(progress.equipped_charms),
		"charm_notches": progress.charm_notches,
		"upgrade_levels": _serialize_counts(progress.upgrade_levels),
		# Hướng dẫn đã mở khóa
		"tutorials": _serialize_ids(progress.unlocked_tutorials),
		# Từ version 8: độ khó của hồ sơ (thiếu khoá = save cũ, chơi độ khó mặc định)
		"difficulty": String(progress.difficulty_id),
		# Từ version 9: Sổ Quái Vật (id loài -> số lần hạ) và trang đã xem
		"bestiary": _serialize_counts(progress.bestiary_kills),
		"bestiary_seen": _serialize_ids(progress.bestiary_seen),
	}


## Từ điển đọc từ file (có thể là save cũ / sửa tay) -> tiến trình hợp lệ
func from_dict(data: Dictionary) -> PlayerProgress:
	var progress := PlayerProgress.new()
	if int(data.get("version", 0)) > SAVE_VERSION:
		push_warning("SaveManager: file save được tạo từ phiên bản game mới hơn")

	progress.weapon = _load_resource(str(data.get("weapon", ""))) as WeaponData
	var weapon_paths: Variant = data.get("weapons", [])
	if weapon_paths is Array:
		for path: Variant in weapon_paths:
			var weapon := _load_resource(str(path)) as WeaponData
			if weapon and progress.get_weapon_in_slot(weapon.slot) == null:
				progress.weapons.append(weapon)
	# Save v1/v2: vũ khí đang cầm cũng là vũ khí đã sở hữu.
	if progress.weapon:
		var owned := progress.get_weapon_in_slot(progress.weapon.slot)
		if owned == null:
			progress.weapons.append(progress.weapon)
		else:
			progress.weapon = owned

	var collection_paths: Variant = data.get("weapon_collection", [])
	if collection_paths is Array:
		for path: Variant in collection_paths:
			var weapon := _load_resource(str(path)) as WeaponData
			if weapon and not progress.weapon_collection.has(weapon):
				progress.weapon_collection.append(weapon)

	var ability_paths: Variant = data.get("abilities", [])
	if ability_paths is Array:
		for path: Variant in ability_paths:
			var ability := _load_resource(str(path)) as AbilityData
			if ability:
				progress.abilities.append(ability)

	var flag_ids: Variant = data.get("flags", [])
	if flag_ids is Array:
		for flag: Variant in flag_ids:
			progress.flags[StringName(str(flag))] = true

	# Ghép nguyên tố vào vũ khí đã bỏ: save cũ có "fusions" thì bỏ qua, kỹ năng nguyên tố dùng lại bình thường

	# Từ version 2. Save version 1 không có checkpoint: bắt đầu ở khu đầu tiên
	var checkpoint: Variant = data.get("checkpoint", {})
	if checkpoint is Dictionary:
		var spawn := StringName(str((checkpoint as Dictionary).get("spawn", "")))
		# Map đã tách theo tier: save cũ lưu scene gộp thì đổi sang scene tier chứa checkpoint đó
		var zone := _zone_registry().resolve_checkpoint_zone(str((checkpoint as Dictionary).get("zone", "")), spawn)
		if _is_valid_scene_path(zone):
			progress.checkpoint_zone = zone
			progress.checkpoint_spawn_id = spawn
	# Save cũ chưa có tiền: bắt đầu từ 0
	var currencies: Variant = data.get("currencies", {})
	if currencies is Dictionary:
		for id: Variant in currencies:
			_read_currency(progress, StringName(str(id)), (currencies as Dictionary)[id])
	# Save cũ chưa có vật phẩm / cấp / bùa: để trống (cấp 1, chưa có bùa, số ô khắc theo NewGameData)
	_read_counts(data.get("items", {}), progress.items)
	_read_counts(data.get("ability_levels", {}), progress.ability_levels)
	_read_counts(data.get("upgrade_levels", {}), progress.upgrade_levels)
	_read_ids(data.get("charms", []), progress.charms)
	_read_ids(data.get("equipped_charms", []), progress.equipped_charms)
	# Hướng dẫn đã mở khóa
	_read_ids(data.get("tutorials", []), progress.unlocked_tutorials)
	for tut: StringName in progress.unlocked_tutorials:
		progress.flags[StringName("tut_" + String(tut))] = true
	# Save trước version 9 chưa có sổ: để trống
	_read_counts(data.get("bestiary", {}), progress.bestiary_kills)
	_read_ids(data.get("bestiary_seen", []), progress.bestiary_seen)
	var notches: Variant = data.get("charm_notches", -1)
	if notches is int or notches is float:
		progress.charm_notches = maxi(int(notches), -1)
	# Bản thử trước khi có từ điển tiền lưu riêng khoá "soul_jade"
	if data.has("soul_jade") and not progress.currencies.has(&"soul_jade"):
		_read_currency(progress, &"soul_jade", data["soul_jade"])
	# Id lạ giữ nguyên: GameState.find_difficulty tự về độ khó mặc định
	var difficulty: Variant = data.get("difficulty", "")
	if difficulty is String:
		progress.difficulty_id = StringName(difficulty)
	return progress


## Mở hướng dẫn / hồi sinh: chỉ ghi bản chụp checkpoint, tiến trình đang chơi dở vẫn chờ checkpoint
func _save_committed() -> void:
	if _write_progress(GameState.get_committed_progress()):
		saved.emit()


func _existing_slot_path(slot: int) -> String:
	var path := get_slot_path(slot)
	return path if FileAccess.file_exists(path) else path + BACKUP_SUFFIX


func _is_slot_readable(slot: int) -> bool:
	return not _read_slot(slot).is_empty()


## Dữ liệu của ô: bản chính, hỏng / mất thì bản .bak. Rỗng = không đọc được bản nào
func _read_slot(slot: int) -> Dictionary:
	var path := get_slot_path(slot)
	var data := _read_dict(path)
	return data if not data.is_empty() else _read_dict(path + BACKUP_SUFFIX)


## Đã nạp được từ .bak mà bản chính hỏng: cất bản hỏng đi, không thì lần lưu kế tiếp đẩy nó đè lên .bak còn tốt
func _set_aside_corrupt_main(slot: int) -> void:
	var path := get_slot_path(slot)
	if not FileAccess.file_exists(path) or not _read_dict(path).is_empty():
		return
	var corrupt := path + CORRUPT_SUFFIX
	if FileAccess.file_exists(corrupt):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(corrupt))
	var error := DirAccess.rename_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(corrupt))
	if error != OK:
		push_error("SaveManager: không cất được file save hỏng (lỗi %d)" % error)


func _write_progress(progress: PlayerProgress) -> bool:
	if _saving_blocked or _suspend_count > 0:
		return false
	if current_slot == _unreadable_slot:
		push_warning("SaveManager: ô %d hỏng, không ghi đè" % current_slot)
		return false
	var path := get_slot_path(current_slot)
	var temp := path + TEMP_SUFFIX
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		push_error("SaveManager: không ghi được file tạm (lỗi %d)" % FileAccess.get_open_error())
		return false
	var written: bool = file.store_string(JSON.stringify(to_dict(progress), "\t"))
	file.flush()
	var error := file.get_error()
	file.close()
	if not written or error != OK:
		push_error("SaveManager: ghi file save chưa hoàn tất (lỗi %d)" % error)
		return false
	var dir := DirAccess.open(path.get_base_dir())
	if dir == null:
		return false
	var filename := path.get_file()
	var backup := filename + BACKUP_SUFFIX
	# Bản cũ thành .bak và được giữ lại: phục hồi được cả khi game tắt giữa hai lần đổi tên lẫn khi file chính hỏng sau này
	if dir.file_exists(filename):
		if dir.file_exists(backup):
			dir.remove(backup)
		error = dir.rename(filename, backup)
		if error != OK:
			push_error("SaveManager: không giữ được file save cũ (lỗi %d)" % error)
			return false
	error = dir.rename(temp.get_file(), filename)
	if error != OK:
		if dir.file_exists(backup):
			dir.rename(backup, filename)
		push_error("SaveManager: không đổi tên file save (lỗi %d)" % error)
		return false
	return true


func _serialize_counts(counts: Dictionary[StringName, int]) -> Dictionary:
	var result := {}
	for id: StringName in counts:
		result[String(id)] = counts[id]
	return result


func _serialize_ids(ids: Array[StringName]) -> Array[String]:
	var result: Array[String] = []
	for id: StringName in ids:
		result.append(String(id))
	return result


## Từ điển id -> số đọc từ file: chỉ nhận số dương (JSON đọc số thành float), sai kiểu thì bỏ qua
func _read_counts(source: Variant, target: Dictionary[StringName, int]) -> void:
	if not source is Dictionary:
		return
	for key: Variant in source:
		var value: Variant = (source as Dictionary)[key]
		if (value is int or value is float) and int(value) > 0 and not str(key).is_empty():
			target[StringName(str(key))] = int(value)


func _read_ids(source: Variant, target: Array[StringName]) -> void:
	if not source is Array:
		return
	for value: Variant in source:
		var id := StringName(str(value))
		if not id.is_empty() and not target.has(id):
			target.append(id)


func _serialize_currencies(progress: PlayerProgress) -> Dictionary:
	var result := {}
	for id: StringName in progress.currencies:
		result[String(id)] = progress.currencies[id]
	return result


## Một mục tiền đọc từ file: chỉ nhận số (JSON đọc số thành float), âm thì về 0, chữ / sai kiểu thì bỏ qua
func _read_currency(progress: PlayerProgress, id: StringName, value: Variant) -> void:
	if id.is_empty() or not (value is int or value is float):
		return
	progress.currencies[id] = maxi(int(value), 0)


func _serialize_fusions(progress: PlayerProgress) -> Dictionary:
	var result := {}
	for slot: int in progress.fusions:
		result[str(slot)] = String(progress.fusions[slot])
	return result


## Chỉ nạp tài nguyên nằm trong project; kiểu dữ liệu được kiểm tra ở nơi gọi bằng "as"
func _serialize_paths(resources: Array) -> Array[String]:
	var paths: Array[String] = []
	for resource: Resource in resources:
		if resource and not resource.resource_path.is_empty():
			paths.append(resource.resource_path)
	return paths


func _load_resource(path: String) -> Resource:
	if path.is_empty():
		return null
	if not path.begins_with("res://") or not ResourceLoader.exists(path):
		push_warning("SaveManager: bỏ qua đường dẫn không hợp lệ '%s'" % path)
		return null
	return load(path)


## Danh sách khu, chỉ cần khi đọc save nên tải lúc dùng (autoload không giữ thêm tài nguyên)
func _zone_registry() -> ZoneRegistry:
	return load(ZONE_REGISTRY_PATH) as ZoneRegistry


func _is_valid_scene_path(path: String) -> bool:
	return path.begins_with("res://") and path.ends_with(".tscn") and ResourceLoader.exists(path)


## File không có / hỏng / sai định dạng -> từ điển rỗng
func _read_dict(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		push_warning("SaveManager: file save '%s' hỏng hoặc sai định dạng, bỏ qua" % path)
		return {}
	return parsed as Dictionary


## Save trước khi có nhiều ô -> ô 1 (chỉ khi ô 1 còn trống). Public để test chạy với file giả
func migrate_legacy_save(legacy_path: String) -> void:
	if not FileAccess.file_exists(legacy_path) or slot_has_save(1):
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(storage_dir))
	var error := DirAccess.rename_absolute(ProjectSettings.globalize_path(legacy_path), ProjectSettings.globalize_path(get_slot_path(1)))
	if error != OK:
		push_error("SaveManager: không chuyển được save cũ sang ô 1 (lỗi %d)" % error)


func _read_last_slot() -> int:
	var config := ConfigFile.new()
	if config.load(storage_dir.path_join(META_FILE)) != OK:
		return 1
	return clampi(int(config.get_value("slots", "last", 1)), 1, SLOT_COUNT)


func _write_last_slot(slot: int) -> void:
	var config := ConfigFile.new()
	config.load(storage_dir.path_join(META_FILE))
	config.set_value("slots", "last", slot)
	config.save(storage_dir.path_join(META_FILE))
