extends Node
## Unit test độ khó Siêu dễ / Dễ (viết TRƯỚC khi code, TDD). Save ghi vào thư mục test riêng, không đụng save thật.
## Chạy: mở tests/project/difficulty/test_difficulty.tscn rồi F6, hoặc headless:
##   Godot --headless --path . res://tests/project/difficulty/test_difficulty.tscn
##
## ===== USE CASE =====
## UC1  Danh sách độ khó: menu chỉ có Siêu dễ; Dễ và Khó có dữ liệu nhưng khoá nên ẩn (13/12/2026); id lạ / rỗng -> Siêu dễ.
## UC2  Độ khó gắn với hồ sơ: hồ sơ mới mặc định Siêu dễ; ghi file rồi đọc lại giữ đúng; save cũ không có độ khó -> Siêu dễ;
##      bản chụp checkpoint giữ độ khó (chết không đổi độ khó).
## UC3  Dễ (đã ẩn nhưng hồ sơ Dễ cũ vẫn chạy luật Dễ): thay đổi tiến trình (cờ, tiền) không ghi file; chết -> mất thay đổi chưa qua checkpoint;
##      chạm checkpoint -> ghi file, chết không mất.
## UC4  Siêu dễ tự lưu: thay đổi (cờ, tiền) -> chết vẫn giữ; ghi file luôn, không chờ checkpoint; checkpoint
##      (khu, điểm xuất hiện) vẫn là checkpoint thật; mở lại game (đọc file) giữ mọi thứ và về checkpoint thật.
## UC5  Siêu dễ gộp ghi file: nhiều thay đổi cùng frame -> 1 lần ghi; đổi liên tục -> tối đa 1 lần mỗi min_save_interval,
##      thay đổi cuối vẫn được ghi; khoảng 0 (cực nhỏ) và 3 s (lớn) đều đúng; chết lúc đang chờ ghi file vẫn giữ.
## UC6  Đổi hồ sơ: đang Siêu dễ nạp hồ sơ Dễ -> luật tự lưu tắt ngay, lần ghi đang chờ bị huỷ; nạp lại Siêu dễ -> bật lại.
##
## ===== TEST CASE =====
## TC1  (UC1)  get_selectable() = [super_easy]; find(easy).locked, find(hard).locked; find(bogus) / find("") = super_easy.
## TC2  (UC2)  PlayerProgress mới -> get_difficulty() = super_easy; to_dict/from_dict giữ easy; dict không có khoá -> super_easy;
##             snapshot() giữ difficulty_id.
## TC3  (UC3)  Dễ: set_flag + add_currency, chờ 0.3 s -> 0 lần ghi; restore_checkpoint -> mất cờ, giữ tiền.
## TC4  (UC3)  Dễ: set_checkpoint -> 1 lần ghi; restore_checkpoint -> giữ.
## TC5  (UC4)  Siêu dễ: set_flag + add_currency -> sau 2 frame: 1 lần ghi; file có cờ + tiền; restore_checkpoint giữ;
##             checkpoint_changed không phát, khu / điểm xuất hiện không đổi.
## TC6  (UC4)  Siêu dễ mở lại game: xoá tiến trình trong bộ nhớ, load_game -> có cờ, tiền, checkpoint thật, độ khó super_easy.
## TC7  (UC5)  Khoảng 0.5 s: 5 cờ cùng frame -> 1 lần ghi; đổi lúc 0.1 s và 0.2 s -> chưa ghi thêm; sau 0.5 s -> lần ghi thứ 2,
##             file có cờ cuối; 1 s sau đó không ghi thêm.
## TC8  (UC5)  Khoảng 0: mỗi frame có đổi -> 1 lần ghi (3 frame -> 3 lần); 3 cờ cùng frame -> 1 lần.
## TC9  (UC5)  Khoảng 3 s: lần ghi thứ 2 chưa có ở 1.5 s, có ở 3.3 s; chết lúc đang chờ -> cờ vẫn còn (bản chụp đã chốt).
## TC10 (UC6)  Siêu dễ đang chờ ghi -> replace_progress(Dễ): 0 lần ghi sau 3.5 s; Dễ set_flag không ghi;
##             replace_progress(Siêu dễ) -> set_flag ghi.

const TEST_DIR := "user://test_difficulty_saves/"
const ZONE := "res://levels/zone_1_wind/level_1/tiers/tier_1.tscn"
const SPAWN := &"cp_test"
const JADE := &"soul_jade"

var _fails: int = 0
var _saves: int = 0
var _checkpoint_moves: int = 0
var _real_dir: String
var _real_slot: int
var _rule: AutoCommitRule
var _real_interval: float


func _ready() -> void:
	_real_dir = SaveManager.storage_dir
	_real_slot = SaveManager.current_slot
	_run.call_deferred()


func _run() -> void:
	_clear_dir()
	SaveManager.use_storage_dir(TEST_DIR)
	SaveManager.select_slot(1)
	SaveManager.saved.connect(func() -> void: _saves += 1)
	GameState.checkpoint_changed.connect(func(_zone: String, _spawn: StringName) -> void: _checkpoint_moves += 1)
	var super_easy := GameState.find_difficulty(&"super_easy")
	_rule = _find_auto_commit(super_easy)
	_check(_rule != null, "setup: Siêu dễ có luật AutoCommitRule")
	if _rule == null:
		_finish()
		return
	_real_interval = _rule.min_save_interval
	_tc1_registry()
	_tc2_profile()
	await _tc3_easy_no_save()
	await _tc4_easy_checkpoint()
	await _tc5_super_easy_commit()
	await _tc6_super_easy_reopen()
	await _tc7_coalesce()
	await _tc8_interval_zero()
	await _tc9_interval_large()
	await _tc10_switch_profile()
	_finish()


func _tc1_registry() -> void:
	var registry := GameState.get_difficulty_registry()
	var ids: Array[StringName] = []
	for difficulty: DifficultyData in registry.get_selectable():
		ids.append(difficulty.id)
	_check(ids == ([&"super_easy"] as Array[StringName]), "TC1: menu chỉ có Siêu dễ (%s)" % [ids])
	var easy := registry.find(&"easy")
	_check(easy != null and easy.id == &"easy" and easy.locked, "TC1: Dễ có dữ liệu nhưng khoá (ẩn khỏi menu)")
	var hard := registry.find(&"hard")
	_check(hard != null and hard.id == &"hard" and hard.locked, "TC1: Khó có dữ liệu nhưng khoá")
	_check(registry.find(&"bogus").id == &"super_easy" and registry.find(&"").id == &"super_easy", "TC1: id lạ / rỗng -> Siêu dễ")
	for difficulty: DifficultyData in registry.difficulties:
		_check(not difficulty.display_name.is_empty() and not difficulty.description.is_empty(), "TC1: '%s' có tên và mô tả" % difficulty.id)


func _tc2_profile() -> void:
	GameState.replace_progress(PlayerProgress.new())
	_check(GameState.get_difficulty().id == &"super_easy", "TC2: hồ sơ mới mặc định Siêu dễ")
	_check(GameState.find_difficulty(&"easy").id == &"easy", "TC2: hồ sơ Dễ cũ vẫn giữ luật Dễ dù Dễ đã ẩn")
	var progress := _progress(&"super_easy")
	var data := SaveManager.to_dict(progress)
	var reloaded := SaveManager.from_dict(JSON.parse_string(JSON.stringify(data)) as Dictionary)
	_check(reloaded.difficulty_id == &"super_easy", "TC2: ghi file rồi đọc lại giữ Siêu dễ (%s)" % reloaded.difficulty_id)
	data.erase("difficulty")
	var legacy := SaveManager.from_dict(data)
	_check(GameState.find_difficulty(legacy.difficulty_id).id == &"super_easy", "TC2: save cũ không có độ khó -> Siêu dễ")
	_check(progress.snapshot().difficulty_id == &"super_easy", "TC2: bản chụp checkpoint giữ độ khó")


func _tc3_easy_no_save() -> void:
	await _start(&"easy")
	GameState.set_flag(&"test.easy_flag")
	GameState.add_currency(JADE, 30)
	await _wait(0.3)
	_check(_saves == 0, "TC3: Dễ đổi cờ + tiền không ghi file (%d lần)" % _saves)
	GameState.restore_checkpoint()
	_check(not GameState.has_flag(&"test.easy_flag") and GameState.get_currency(JADE) == 30, "TC3: Dễ chết -> mất cờ chưa qua checkpoint, giữ Ngọc Hồn")


func _tc4_easy_checkpoint() -> void:
	await _start(&"easy")
	GameState.set_flag(&"test.easy_checkpoint")
	GameState.set_checkpoint(ZONE, SPAWN)
	await _frames(2)
	_check(_saves == 1, "TC4: Dễ chạm checkpoint -> ghi file 1 lần (%d)" % _saves)
	GameState.restore_checkpoint()
	_check(GameState.has_flag(&"test.easy_checkpoint"), "TC4: Dễ chết sau checkpoint vẫn giữ cờ")


func _tc5_super_easy_commit() -> void:
	_rule.min_save_interval = 0.5
	await _start(&"super_easy")
	GameState.set_flag(&"test.rhino_defeated")
	GameState.add_currency(JADE, 45)
	await _frames(2)
	_check(_saves == 1, "TC5: Siêu dễ ghi file luôn, gộp cờ + tiền cùng frame thành 1 lần (%d)" % _saves)
	var on_disk := SaveManager.peek_slot(1)
	_check(on_disk != null and on_disk.flags.has(&"test.rhino_defeated") and on_disk.currencies.get(JADE, 0) == 45, "TC5: file có cờ và tiền")
	GameState.restore_checkpoint()
	_check(GameState.has_flag(&"test.rhino_defeated") and GameState.get_currency(JADE) == 45, "TC5: Siêu dễ chết vẫn giữ cờ và tiền")
	_check(_checkpoint_moves == 0 and GameState.get_checkpoint_zone() == ZONE and GameState.get_checkpoint_spawn_id() == SPAWN,
		"TC5: tự lưu không đổi checkpoint thật")


func _tc6_super_easy_reopen() -> void:
	await _wait(0.6)
	var on_disk := SaveManager.peek_slot(1)
	_check(on_disk != null and on_disk.difficulty_id == &"super_easy" and on_disk.checkpoint_spawn_id == SPAWN, "TC6: file giữ độ khó và checkpoint thật")
	# Giả lập mở lại game: bộ nhớ trống, không phát signal (replace_progress phát tutorials_changed -> ghi đè file)
	GameState.progress = PlayerProgress.new()
	_check(SaveManager.load_game(), "TC6: đọc lại file hồ sơ")
	_check(GameState.has_flag(&"test.rhino_defeated") and GameState.get_currency(JADE) == 45, "TC6: mở lại game còn cờ và tiền")
	_check(GameState.get_checkpoint_zone() == ZONE and GameState.get_checkpoint_spawn_id() == SPAWN, "TC6: mở lại game về checkpoint thật")
	_check(GameState.get_difficulty().id == &"super_easy", "TC6: mở lại game vẫn Siêu dễ")


func _tc7_coalesce() -> void:
	_rule.min_save_interval = 0.5
	await _start(&"super_easy")
	await _wait(0.6)
	_saves = 0
	for i in 5:
		GameState.set_flag(StringName("test.burst_%d" % i))
	await _frames(2)
	_check(_saves == 1, "TC7: 5 cờ cùng frame -> 1 lần ghi (%d)" % _saves)
	await _wait(0.1)
	GameState.set_flag(&"test.after_100ms")
	await _wait(0.1)
	GameState.set_flag(&"test.after_200ms")
	await _frames(2)
	_check(_saves == 1, "TC7: đổi trong 0.5 s sau lần ghi -> chưa ghi thêm (%d)" % _saves)
	await _wait(0.45)
	_check(_saves == 2, "TC7: hết 0.5 s -> ghi lần 2 (%d)" % _saves)
	var on_disk := SaveManager.peek_slot(1)
	_check(on_disk != null and on_disk.flags.has(&"test.after_200ms"), "TC7: lần ghi sau có thay đổi cuối cùng")
	await _wait(1.0)
	_check(_saves == 2, "TC7: không đổi gì thì không ghi thêm (%d)" % _saves)


func _tc8_interval_zero() -> void:
	_rule.min_save_interval = 0.0
	await _start(&"super_easy")
	_saves = 0
	for i in 3:
		GameState.set_flag(StringName("test.frame_%d" % i))
		await _frames(2)
	_check(_saves == 3, "TC8: khoảng 0 -> mỗi frame có đổi ghi 1 lần (%d/3)" % _saves)
	_saves = 0
	for i in 3:
		GameState.set_flag(StringName("test.same_frame_%d" % i))
	await _frames(2)
	_check(_saves == 1, "TC8: khoảng 0, 3 cờ cùng frame -> 1 lần (%d)" % _saves)


func _tc9_interval_large() -> void:
	_rule.min_save_interval = 3.0
	await _start(&"super_easy")
	var before := _saves
	GameState.set_flag(&"test.large_first")
	var first_ok := await _wait_until(func() -> bool: return _saves == before + 1, 3.5)
	_check(first_ok, "TC9: khoảng 3 s, lần ghi đầu có (%d)" % (_saves - before))
	GameState.set_flag(&"test.large_second")
	await _frames(2)
	GameState.restore_checkpoint()
	_check(GameState.has_flag(&"test.large_second"), "TC9: chết lúc đang chờ ghi file -> cờ vẫn còn")
	# Chết (restore_checkpoint) tự ghi file qua tutorials_changed như game gốc: đếm luật từ sau bước này
	await _frames(1)
	before = _saves
	await _wait(1.3)
	_check(_saves == before, "TC9: 1.5 s sau chưa ghi lần 2 (%d)" % (_saves - before))
	await _wait(2.0)
	_check(_saves == before + 1, "TC9: 3.3 s sau đã ghi lần 2 (%d)" % (_saves - before))
	var on_disk := SaveManager.peek_slot(1)
	_check(on_disk != null and on_disk.flags.has(&"test.large_second"), "TC9: file có cờ thứ hai")


func _tc10_switch_profile() -> void:
	_rule.min_save_interval = 3.0
	await _start(&"super_easy")
	GameState.set_flag(&"test.switch_first")
	await _frames(2)
	GameState.set_flag(&"test.switch_pending")
	await _frames(2)
	GameState.replace_progress(_progress(&"easy"))
	# Nạp hồ sơ tự ghi lại hồ sơ vừa nạp qua tutorials_changed như game gốc: đếm luật từ sau bước này
	await _frames(1)
	var before := _saves
	await _wait(3.5)
	_check(_saves == before, "TC10: nạp hồ sơ Dễ -> lần ghi đang chờ bị huỷ (%d)" % (_saves - before))
	GameState.set_flag(&"test.easy_after_switch")
	await _wait(0.3)
	_check(_saves == before, "TC10: Dễ sau khi đổi hồ sơ không tự ghi (%d)" % (_saves - before))
	GameState.replace_progress(_progress(&"super_easy"))
	await _frames(1)
	before = _saves
	GameState.set_flag(&"test.super_easy_again")
	var saved := await _wait_until(func() -> bool: return _saves == before + 1, 3.5)
	_check(saved, "TC10: nạp lại Siêu dễ -> tự lưu bật lại")


## Bắt đầu hồ sơ ở checkpoint thật (ZONE, SPAWN). Không tính lần ghi của bước chuẩn bị
func _start(difficulty_id: StringName) -> void:
	GameState.replace_progress(_progress(difficulty_id))
	GameState.set_checkpoint(ZONE, SPAWN)
	await _frames(2)
	_saves = 0
	_checkpoint_moves = 0


func _progress(difficulty_id: StringName) -> PlayerProgress:
	var progress := PlayerProgress.new()
	progress.difficulty_id = difficulty_id
	progress.checkpoint_zone = ZONE
	progress.checkpoint_spawn_id = SPAWN
	return progress


func _find_auto_commit(difficulty: DifficultyData) -> AutoCommitRule:
	if difficulty == null:
		return null
	for rule: DifficultyRule in difficulty.rules:
		if rule is AutoCommitRule:
			return rule as AutoCommitRule
	return null


func _finish() -> void:
	if _rule:
		_rule.min_save_interval = _real_interval
	GameState.replace_progress(PlayerProgress.new())
	_clear_dir()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_DIR))
	SaveManager.storage_dir = _real_dir
	SaveManager.current_slot = _real_slot
	print("RESULT fails=%d" % _fails)
	get_tree().quit(1 if _fails > 0 else 0)


func _clear_dir() -> void:
	var dir := DirAccess.open(TEST_DIR)
	if dir == null:
		return
	for file_name in dir.get_files():
		dir.remove(file_name)


func _check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		_fails += 1


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _wait_until(condition: Callable, seconds: float) -> bool:
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < seconds * 1000.0:
		if condition.call():
			return true
		await get_tree().process_frame
	return false
