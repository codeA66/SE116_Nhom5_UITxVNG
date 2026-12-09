extends Node
## Test: chạy bất kỳ scene nào trong res://tests/ thì SaveManager tự dùng thư mục save riêng, không đụng save thật.
## TC1 storage_dir là TEST_STORAGE_DIR ngay khi vào test (trước khi test tự gọi gì)
## TC2 save_game() ghi vào thư mục test, không ghi user://save_<ô>.json
## TC3 hàm nhận diện: đường dẫn trong tests/ -> true; game thật / scene ngoài tests/ -> false
## Chạy: godot --headless --path . res://tests/project/save_isolation/test_save_isolation.tscn

var _failed: bool = false


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	_check(SaveManager.storage_dir == SaveManager.TEST_STORAGE_DIR, "TC1 vào test thì dùng thư mục %s (%s)" % [SaveManager.TEST_STORAGE_DIR, SaveManager.storage_dir])
	var real_path := "user://".path_join(SaveManager.SLOT_FILE_FORMAT % SaveManager.current_slot)
	var real_before := FileAccess.get_modified_time(real_path) if FileAccess.file_exists(real_path) else -1
	var real_hash := FileAccess.get_md5(real_path) if FileAccess.file_exists(real_path) else ""
	var ok := SaveManager.save_game()
	_check(ok and FileAccess.file_exists(SaveManager.get_slot_path(SaveManager.current_slot)), "TC2 save_game ghi được vào thư mục test")
	var real_after := FileAccess.get_modified_time(real_path) if FileAccess.file_exists(real_path) else -1
	var hash_after := FileAccess.get_md5(real_path) if FileAccess.file_exists(real_path) else ""
	_check(real_before == real_after and real_hash == hash_after, "TC2 save thật không đổi")
	_check(SaveManager.is_test_run(PackedStringArray(["--headless", "res://tests/a/b.tscn"])), "TC3 scene trong tests/ -> chạy test")
	_check(SaveManager.is_test_run(PackedStringArray(["--path", ".", "--scene", "res://tests/x.tscn"])), "TC3 có cờ --scene -> chạy test")
	_check(not SaveManager.is_test_run(PackedStringArray([])), "TC3 game thật (không tham số) -> không phải test")
	_check(not SaveManager.is_test_run(PackedStringArray(["res://levels/hub.tscn"])), "TC3 scene ngoài tests/ -> không phải test")
	_check(not SaveManager.is_test_run(PackedStringArray(["res://levels/my_tests/a.tscn"])), "TC3 chỉ khớp đúng thư mục gốc tests/")
	print("SAVE_ISOLATION " + ("FAILED" if _failed else "PASSED"))
	get_tree().quit(1 if _failed else 0)


func _check(ok: bool, label: String) -> void:
	print(("  OK   " if ok else "  FAIL ") + label)
	if not ok:
		_failed = true
