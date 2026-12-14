extends Node
## Test màn chọn đầu khu tutorial (IntroChoice).
##
## ===== TEST CASE =====
## TC01 Vào khu lần đầu: màn chọn hiện, game dừng, nút "Học cách chơi" đang được chọn.
## TC02 Bấm "Học cách chơi": màn ẩn, có cờ tutorial.started; màn giải thích HUD mở (dừng game), bấm Đã hiểu hết thì
##      hết dừng (màn chọn không giữ trạng thái dừng).
## TC03 Hồ sơ mới khác, bấm "Bỏ qua": sang Hub, có kiếm + cung + tutorial.done.
## TC05 Bấm nhanh "Bỏ qua" (thả trước thời gian giữ): không bỏ qua, màn vẫn mở, vẫn ở khu tutorial.
## TC04 Đã có cờ tutorial.started (vào lại khu): màn chọn không hiện, game không dừng.

const DEADLINE_MS: int = 90_000

var _fails: int = 0
var _deadline: int


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	SaveManager.use_storage_dir("user://tutorial_intro_tests")
	_run.call_deferred()


func _run() -> void:
	_deadline = Time.get_ticks_msec() + DEADLINE_MS
	var placeholder := Node.new()
	get_tree().root.add_child(placeholder)
	get_tree().current_scene = placeholder

	_new_profile()
	SceneManager.change_zone(SceneManager.TUTORIAL_ZONE)
	var choice := await _wait_choice()
	_check(choice != null and choice.visible, "TC01 màn chọn hiện")
	_check(get_tree().paused, "TC01 game dừng")
	if choice:
		_check(choice.get_learn_button().has_focus(), "TC01 nút Học đang được chọn")
		choice.get_learn_button().pressed.emit()
		await get_tree().process_frame
		_check(not choice.visible, "TC02 màn chọn ẩn")
		var explainer := get_tree().current_scene.get_node_or_null(^"HudExplainer") as HudExplainer
		_check(explainer != null and explainer.is_open(), "TC02 màn giải thích HUD mở")
		while explainer != null and explainer.is_open():
			explainer.confirm()
			await get_tree().process_frame
		_check(not get_tree().paused, "TC02 hết dừng")
		_check(GameState.has_flag(&"tutorial.started"), "TC02 có cờ tutorial.started")

	SceneManager.change_zone(SceneManager.TUTORIAL_ZONE)
	await _wait_zone(SceneManager.TUTORIAL_ZONE)
	var again := get_tree().current_scene.find_child("IntroChoice", true, false) as IntroChoice
	_check(again == null or not again.visible, "TC04 vào lại khu không hiện màn chọn")
	_check(not get_tree().paused, "TC04 game không dừng")

	_new_profile()
	SceneManager.change_zone(SceneManager.TUTORIAL_ZONE)
	choice = await _wait_choice()
	if choice:
		var skip := choice.get_skip_button()
		skip.button_down.emit()
		await get_tree().create_timer(0.15, true, false, true).timeout
		skip.button_up.emit()
		skip.pressed.emit()
		await get_tree().create_timer(choice.skip_hold_time + 0.3, true, false, true).timeout
		_check(choice.visible and not GameState.has_flag(&"tutorial.done"), "TC05 bấm nhanh Bỏ qua thì chưa bỏ qua")
		skip.button_down.emit()
		await get_tree().create_timer(choice.skip_hold_time + 0.3, true, false, true).timeout
	_check(await _wait_zone(SceneManager.START_ZONE), "TC03 bỏ qua thì sang Hub")
	_check(GameState.get_weapon_in_slot(WeaponData.Slot.SWORD) != null and GameState.get_weapon_in_slot(WeaponData.Slot.BOW) != null,
		"TC03 có kiếm + cung")
	_check(GameState.has_flag(&"tutorial.done"), "TC03 có cờ tutorial.done")
	_check(not get_tree().paused, "TC03 không còn dừng game ở Hub")

	print("INTRO_CHOICE RESULT fails=%d" % _fails)
	get_tree().paused = false
	get_tree().quit(0 if _fails == 0 else 1)


func _new_profile() -> void:
	get_tree().paused = false
	SaveManager.delete_slot(SaveManager.current_slot)
	GameState.replace_progress(PlayerProgress.new())


func _wait_choice() -> IntroChoice:
	if not await _wait_zone(SceneManager.TUTORIAL_ZONE):
		return null
	while Time.get_ticks_msec() < _deadline:
		var c := get_tree().current_scene.find_child("IntroChoice", true, false) as IntroChoice
		if c and c.visible:
			return c
		await get_tree().process_frame
	return null


func _wait_zone(expected: String) -> bool:
	for i in 10:
		await get_tree().process_frame
	while Time.get_ticks_msec() < _deadline:
		var zone := get_tree().current_scene as ZoneRoot
		if not SceneManager.is_busy() and zone != null and zone.is_combat_ready():
			return zone.scene_file_path == expected
		await get_tree().create_timer(0.1, true, false, true).timeout
	return false


func _check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		_fails += 1
