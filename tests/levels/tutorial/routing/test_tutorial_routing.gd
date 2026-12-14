extends Node
## Test luồng hồ sơ mới qua khu tutorial. Chạy: mở test_tutorial_routing.tscn rồi F6, hoặc chạy scene bằng dòng lệnh.
## Ghi save vào thư mục test riêng, không đụng save thật.
##
## ===== USE CASE =====
## UC1  Hồ sơ mới (chưa checkpoint, chưa xong tutorial) -> vào khu tutorial, không vào thẳng Hub.
## UC2  Học xong: tặng kiếm + cung, đặt cờ xong / chỗ nhặt map Gió, checkpoint về Hub, ghi file, sang Hub.
## UC3  Chết sau khi rời khu -> hồi sinh ở Hub, không về khu tutorial, vẫn còn vũ khí.
## UC4  Bỏ qua: như học xong, thêm cờ tutorial.skipped, các bài khu dạy được mở im lặng vào Sổ.
## UC5  Đã xong tutorial nhưng chưa có checkpoint -> vào Hub.
## UC6  Mở lại game (đọc file lưu) sau khi bỏ qua -> vào Hub, còn kiếm + cung.
## UC7  Rời khu (học xong hay bỏ qua) không mang gì của khu tập: vào Hub đầy máu, đầy năng lượng, không còn tiền nhặt trong khu.

const DEADLINE_MS: int = 120_000
const SWORD: WeaponData = preload("res://resources/combat/weapons/sword.tres")
const BOW: WeaponData = preload("res://resources/combat/weapons/bow.tres")

var _fails: int = 0
var _deadline: int


func _ready() -> void:
	SaveManager.use_storage_dir("user://tutorial_routing_tests")
	_run.call_deferred()


func _run() -> void:
	_deadline = Time.get_ticks_msec() + DEADLINE_MS
	# Node chạy test nằm riêng ở root; SceneManager chỉ thay scene hiện tại (node giả này)
	var placeholder := Node.new()
	get_tree().root.add_child(placeholder)
	get_tree().current_scene = placeholder
	_new_profile()
	SceneManager.go_to_last_checkpoint()
	_check(await _wait_zone(SceneManager.TUTORIAL_ZONE), "TC01 hồ sơ mới vào khu tutorial")

	_spend_in_course()
	TutorialExit.finish(false)
	_check(await _wait_zone(SceneManager.START_ZONE), "TC02 học xong thì sang Hub")
	_check_rewards("TC02")
	_check(not GameState.has_flag(&"tutorial.skipped"), "TC02 học xong không có cờ bỏ qua")
	await _check_fresh_in_hub("TC02")

	SceneManager.respawn_at_checkpoint()
	_check(await _wait_zone(SceneManager.START_ZONE), "TC03 chết sau khi rời khu: hồi sinh ở Hub")
	_check(GameState.get_weapon_in_slot(WeaponData.Slot.SWORD) == SWORD and GameState.get_weapon_in_slot(WeaponData.Slot.BOW) == BOW,
		"TC03 hồi sinh vẫn còn kiếm + cung")

	_new_profile()
	_spend_in_course()
	TutorialExit.finish(true)
	_check(await _wait_zone(SceneManager.START_ZONE), "TC04 bỏ qua thì sang Hub")
	_check_rewards("TC04")
	_check(GameState.has_flag(&"tutorial.skipped"), "TC04 có cờ tutorial.skipped")
	await _check_fresh_in_hub("TC04")
	for id: StringName in [&"movement", &"health", &"energy", &"dodge", &"checkpoint"]:
		_check(GameState.has_tutorial(id), "TC04 bỏ qua vẫn có bài %s trong Sổ" % id)

	# UC6: đọc lại đúng file vừa ghi (như mở lại game)
	var saved: PlayerProgress = SaveManager.from_dict(SaveManager.call(&"_read_dict", SaveManager.get_slot_path(SaveManager.current_slot)))
	GameState.replace_progress(saved)
	_check(GameState.has_flag(&"tutorial.done") and GameState.get_weapon_in_slot(WeaponData.Slot.BOW) == BOW,
		"TC06 file lưu sau khi bỏ qua còn cờ xong + cung")
	_check(GameState.has_tutorial(&"movement") and GameState.has_tutorial(&"checkpoint"),
		"TC06 file lưu sau khi bỏ qua còn bài trong Sổ")
	_check(GameState.get_currency(GameState.UPGRADE_CURRENCY) == 0, "TC06 file lưu sau khi bỏ qua không còn ngọc nhặt trong khu")
	SceneManager.go_to_last_checkpoint()
	_check(await _wait_zone(SceneManager.START_ZONE), "TC06 mở lại game sau khi bỏ qua vào Hub")

	_new_profile()
	GameState.set_flag(&"tutorial.done")
	_check(SceneManager.get_new_profile_zone() == SceneManager.START_ZONE, "TC05 đã xong tutorial, chưa checkpoint: vào Hub")

	print("TUTORIAL_ROUTING RESULT fails=%d" % _fails)
	get_tree().quit(0 if _fails == 0 else 1)


func _new_profile() -> void:
	SaveManager.delete_slot(SaveManager.current_slot)
	GameState.replace_progress(PlayerProgress.new())


## Giả lập trong khu: bị đánh mất máu, dùng hết năng lượng, nhặt ngọc
func _spend_in_course() -> void:
	GameState.set_player_health(1)
	GameState.set_player_energy(0)
	GameState.add_currency(GameState.UPGRADE_CURRENCY, 25)


func _check_fresh_in_hub(tc: String) -> void:
	await get_tree().process_frame
	var player := get_tree().current_scene.find_child("Player", true, false) as Player
	_check(player != null, "%s Hub có player" % tc)
	if player == null:
		return
	_check(player.health.current_health == player.health.max_health, "%s vào Hub đầy máu (%d/%d)" % [tc, player.health.current_health, player.health.max_health])
	_check(player.energy.current == player.energy.get_max(), "%s vào Hub đầy năng lượng (%d/%d)" % [tc, player.energy.current, player.energy.get_max()])
	_check(GameState.get_currency(GameState.UPGRADE_CURRENCY) == 0, "%s không mang ngọc nhặt trong khu sang Hub" % tc)


func _check_rewards(tc: String) -> void:
	_check(GameState.get_weapon_in_slot(WeaponData.Slot.SWORD) == SWORD, "%s có kiếm" % tc)
	_check(GameState.get_weapon_in_slot(WeaponData.Slot.BOW) == BOW, "%s có cung" % tc)
	for flag: StringName in [&"tutorial.done", &"level_1.sword", &"level_1.bow"]:
		_check(GameState.has_flag(flag), "%s có cờ %s" % [tc, flag])
	_check(GameState.get_checkpoint_zone() == SceneManager.START_ZONE, "%s checkpoint ở Hub" % tc)
	_check(FileAccess.file_exists(SaveManager.get_slot_path(SaveManager.current_slot)), "%s đã ghi file lưu" % tc)


func _wait_zone(expected: String) -> bool:
	# Chờ bắt đầu chuyển khu rồi chờ khu mới sẵn sàng
	for i in 10:
		await get_tree().process_frame
	while Time.get_ticks_msec() < _deadline:
		var zone := get_tree().current_scene as ZoneRoot
		if not SceneManager.is_busy() and zone != null and zone.is_combat_ready():
			return zone.scene_file_path == expected
		await get_tree().create_timer(0.1).timeout
	return false


func _check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		_fails += 1
