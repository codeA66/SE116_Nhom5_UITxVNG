extends Node
## Test menu chính + 4 ô hồ sơ. Bấm phím thật (Input.parse_input_event), save ghi vào thư mục test riêng,
## không bao giờ đụng save thật. Chạy: mở test_main_menu.tscn rồi F6, hoặc headless.
##
## ===== USE CASE =====
## UC1  Mở menu -> màn "Nhấn phím bất kỳ"; phím bất kỳ -> menu chính, chọn sẵn "Bắt đầu".
## UC2  Cài đặt -> Esc quay về menu chính, con trỏ đứng lại ở "Cài đặt".
## UC3  Hồ sơ: ô trống ghi "Ô trống"; ô có dữ liệu ghi nơi đang đứng, tiền, hạt khu đã phá; ô trống không có nút Xóa.
## UC4  Xóa: hộp xác nhận chọn sẵn "Không" -> Enter không xóa; chọn "Xóa" -> file mất, ô thành trống; ô khác không đổi.
## UC5  Esc lùi từng màn: hồ sơ -> menu -> tiêu đề.
## UC6  Save cũ (1 file) tự chuyển sang ô 1; ô 1 đã có thì không ghi đè.
## UC7  Chọn ô trống -> chỉ còn Siêu dễ nên vào thẳng, không qua màn chọn độ khó: tiến trình trống Siêu dễ, ô đang dùng = ô
##      đó, mở intro, xem hoặc bỏ qua rồi mới tải Hub; bấm tiếp không gọi lần 2.
## UC8  Mở lại Dễ (bỏ khoá lúc chạy): ô trống -> màn chọn độ khó có Siêu dễ, Dễ, chọn sẵn Siêu dễ (mặc định), mô tả đổi
##      theo lựa chọn, mũi tên không lạc ra ngoài; Esc -> về hồ sơ, con trỏ ở ô vừa chọn, chưa vào game.
## UC9  Ô hồ sơ ghi độ khó của hồ sơ; save cũ không có độ khó ghi Siêu dễ (mặc định).
## UC10  Không bấm gì vẫn xem hết truyện. Bấm sớm hoặc giữ Bỏ qua không làm nhảy trang.
## TC10  Chạy --auto-story để đo từng trang, số lần kết thúc và thao tác sát cuối chuyển động.

const MENU := "res://ui/menus/main/main_menu.tscn"
const TEST_DIR := "user://test_main_menu_saves/"
const WIND_LEVEL := "res://levels/zone_1_wind/level_1/tiers/tier_1.tscn"

var _fails: int = 0
var _menu: MainMenu
var _real_dir: String
var _real_slot: int


func _ready() -> void:
	if GameState.progress_changed.is_connected(SaveManager.save_game):
		GameState.progress_changed.disconnect(SaveManager.save_game)
	if GameState.progress_committed.is_connected(SaveManager.save_game):
		GameState.progress_committed.disconnect(SaveManager.save_game)
	_real_dir = SaveManager.storage_dir
	_real_slot = SaveManager.current_slot
	_run.call_deferred()


func _run() -> void:
	if "--auto-story" in OS.get_cmdline_user_args():
		await _auto_story()
		print("AUTO_STORY fails=%d" % _fails)
		get_tree().quit(1 if _fails > 0 else 0)
		return
	_uc6_migrate()
	_clear_dir()
	SaveManager.use_storage_dir(TEST_DIR)
	_write_fixture(2, &"super_easy")
	_write_fixture(4, &"")
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if "--resume-story" in args:
		var pending := PlayerProgress.new()
		pending.flags[MainMenu.STORY_INTRO_REQUIRED_FLAG] = true
		SaveManager.select_slot(3)
		GameState.replace_progress(pending)
	_menu = (load(MENU) as PackedScene).instantiate() as MainMenu
	get_tree().root.add_child(_menu)
	await _wait(0.6)
	if "--auto-profile" in args:
		var intro: StoryIntro = _menu.get_node("UI/Root/StoryIntro")
		_menu.start_profile(3, &"super_easy")
		var timeout: SceneTreeTimer = get_tree().create_timer(60.0)
		while not SceneManager.is_busy() and timeout.time_left > 0.0:
			await get_tree().process_frame
		var saved: PlayerProgress = SaveManager.peek_slot(3)
		_check(SceneManager.is_busy() and intro.visible, "UC10: tự chuyển vào game")
		_check(saved != null and saved.flags.has(MainMenu.STORY_INTRO_FLAG), "UC10: lưu mốc xem hết truyện")
		print("AUTO_PROFILE fails=%d" % _fails)
		get_tree().quit(1 if _fails > 0 else 0)
		return
	await _check_locale_switch()
	if "--locale-only" in args:
		await _uc1_title()
		await _capture_menu_locale("home")
		await _action(&"ui_down")
		await _action(&"ui_accept")
		_check(_state() == &"Settings", "mở Cài đặt để kiểm tra ngôn ngữ")
		await _capture_menu_locale("settings")
		print("LOCALE_RESULT fails=%d" % _fails)
		get_tree().quit(1 if _fails > 0 else 0)
		return
	if "--skip-story-last" in args:
		# Ca dùng con trỏ chạy có cửa sổ, vào qua điểm gọi của màn chọn độ khó.
		_menu.start_profile(3, &"super_easy")
		await _check_story_intro()
	else:
		await _run_menu_cases(args)
	_clear_dir()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_DIR))
	SaveManager.storage_dir = _real_dir
	SaveManager.current_slot = _real_slot
	print("RESULT fails=%d" % _fails)
	get_tree().quit(1 if _fails > 0 else 0)


func _auto_story() -> void:
	for manual: bool in [false, true]:
		var intro: StoryIntro = preload("res://ui/transition/story_intro/story_intro.tscn").instantiate()
		intro.data = preload("res://resources/ui/intro/opening.tres")
		intro.intro_music = null
		add_child(intro)
		var endings: Array[int] = []
		intro.finished.connect(func() -> void: endings.append(1))
		_check(intro.play(), "UC10: bắt đầu truyện")
		var caption: Label = intro.get_node("Footer/Content/Caption")
		await _wait(intro.data.fade_duration + 0.08)
		if manual:
			await _wait(intro.data.pages[0].frame.motion_duration - 0.45)
			await _action_quick(&"ui_accept")
			await _wait(intro.data.fade_duration + 0.45)
			_check(caption.text == intro.data.pages[1].caption, "UC10: bấm sớm chỉ lật một trang")
			var skip: Button = intro.get_node("Skip")
			skip.grab_focus()
			_send_action(&"ui_accept", true)
			await _wait(0.7)
			_check(caption.text == intro.data.pages[1].caption, "UC10: đang giữ Bỏ qua thì chờ")
			_send_action(&"ui_accept", false)
			await _wait(intro.data.fade_duration + 0.1)
			_check(caption.text == intro.data.pages[2].caption, "UC10: nhả sớm tiếp tục lật trang")
			_send_action(&"ui_accept", true)
			await _wait(intro.data.skip_hold_duration + intro.data.fade_duration + 0.15)
			_send_action(&"ui_accept", false)
		else:
			for page: StoryPageData in intro.data.pages:
				_check(caption.text == page.caption, "UC10: tự hiện trang %d" % (intro.data.pages.find(page) + 1))
				var duration: float = page.frame.motion_duration if page.frame.motion_duration > 0.0 else intro.data.motion_duration
				await _wait(duration - 0.25)
				_check(caption.text == page.caption and endings.is_empty(), "UC10: không cắt ngắn tranh")
				await _wait(0.28 + intro.data.fade_duration)
		_check(endings.size() == 1, "UC10: kết thúc đúng một lần, bấm tay=%s" % manual)
		intro.queue_free()
		await get_tree().process_frame


func _run_menu_cases(args: PackedStringArray) -> void:
	await _uc1_title()
	if "--continue-story" in args:
		await _continue_without_story()
	elif "--resume-story" in args:
		await _action_quick(&"ui_up")
		await _action_quick(&"ui_accept")
		await _wait(_menu.home_screen.confirm_time)
		await _check_story_intro()
	else:
		await _uc2_settings()
		await _uc3_profiles()
		await _uc4_delete()
		await _uc5_back()
		await _uc7_new_game()


func _check_locale_switch() -> void:
	Settings.use_config_path(TEST_DIR + "settings.cfg")
	_check(TranslationServer.get_locale() == "en", "locale mặc định là en")
	var prompt: Label = _menu.get_node("UI/Root/TitleScreen/Prompt") as Label
	Settings.set_value(&"locale", "vi")
	await get_tree().process_frame
	_check(prompt.atr(prompt.text) == "Nhấn phím bất kỳ", "en → vi: dòng tiêu đề đổi ngay")
	await _capture_locale("title_vi")
	var config: ConfigFile = ConfigFile.new()
	_check(config.load(TEST_DIR + "settings.cfg") == OK and config.get_value("language", "locale", "") == "vi",
		"ngôn ngữ được lưu vào settings.cfg")
	Settings.load_settings()
	_check(TranslationServer.get_locale() == "vi", "đọc lại cấu hình giữ tiếng Việt")
	Settings.set_value(&"locale", "en")
	await get_tree().process_frame
	_check(prompt.atr(prompt.text) == "Press Any Key", "vi → en: dòng tiêu đề đổi lại")
	await _capture_locale("title_en")
	# Các UC sau giữ nguyên ngữ cảnh tiếng Việt như trước khi đổi mặc định
	Settings.set_value(&"locale", "vi")
	await get_tree().process_frame


func _capture_menu_locale(screen_name: String) -> void:
	Settings.set_value(&"locale", "en")
	await _wait(0.35)
	await _capture_locale(screen_name + "_en")
	Settings.set_value(&"locale", "vi")
	await get_tree().process_frame
	await _capture_locale(screen_name + "_vi")


func _capture_locale(label: String) -> void:
	if not "--capture-locale" in OS.get_cmdline_user_args() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var directory: String = "res://output/localization"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))
	var image: Image = get_viewport().get_texture().get_image()
	_check(image.save_png("%s/%s_%d.png" % [directory, label, image.get_width()]) == OK, "chụp " + label)


func _state() -> StringName:
	return (_menu.get_node("StateMachine") as StateMachine).current_state.name


func _focused() -> Control:
	return get_viewport().gui_get_focus_owner()


func _uc1_title() -> void:
	_check(_state() == &"Title" and _menu.title_screen.visible, "UC1: mở menu ở màn tiêu đề")
	var key := InputEventKey.new()
	key.keycode = KEY_SPACE
	key.pressed = true
	Input.parse_input_event(key)
	await _wait(0.5)
	_check(_state() == &"Home", "UC1: phím bất kỳ -> menu chính (%s)" % _state())
	_check(_focused() == _menu.get_node("UI/Root/HomeScreen/Items/Continue"), "UC1: hồ sơ có dữ liệu chọn sẵn 'Tiếp tục'")
	await _action(&"ui_down")
	_check(_focused() == _menu.get_node("UI/Root/HomeScreen/Items/Start"), "UC1: mũi tên xuống chọn 'Bắt đầu'")


func _uc2_settings() -> void:
	# Đi qua "Đấu Boss" và "Chơi cùng bạn" nằm giữa
	await _action(&"ui_down")
	await _action(&"ui_down")
	await _action(&"ui_down")
	_check(_focused() == _menu.get_node("UI/Root/HomeScreen/Items/Settings"), "UC2: mũi tên xuống -> Cài đặt")
	await _action(&"ui_accept")
	_check(_state() == &"Settings", "UC2: vào Cài đặt")
	await _action(&"ui_cancel")
	_check(_state() == &"Home" and _focused() == _menu.get_node("UI/Root/HomeScreen/Items/Settings"), "UC2: Esc về menu, con trỏ ở Cài đặt (%s)" % _focused())
	await _action(&"ui_up")
	await _action(&"ui_up")
	await _action(&"ui_up")


func _uc3_profiles() -> void:
	await _action(&"ui_accept")
	_check(_state() == &"Profiles", "UC3: Bắt đầu -> chọn hồ sơ")
	var slots := _slots()
	_check(_label(slots[0], "Main/Row/Info/Name") == "Ô trống", "UC3: ô 1 trống ghi 'Ô trống'")
	_check(_label(slots[1], "Main/Row/Info/Name") == "Khu Gió", "UC3: ô 2 ghi nơi đang đứng ('%s')" % _label(slots[1], "Main/Row/Info/Name"))
	_check(_label(slots[1], "Main/Row/Info/Detail").contains("120"), "UC3: ô 2 ghi số tiền ('%s')" % _label(slots[1], "Main/Row/Info/Detail"))
	_check(_label(slots[1], "Main/Row/Info/Detail").begins_with("Siêu dễ"), "UC9: ô 2 ghi độ khó Siêu dễ ('%s')" % _label(slots[1], "Main/Row/Info/Detail"))
	_check(_label(slots[3], "Main/Row/Info/Detail").begins_with("Siêu dễ"), "UC9: ô 4 save cũ ghi Siêu dễ ('%s')" % _label(slots[3], "Main/Row/Info/Detail"))
	_check(not slots[0].get_delete_button().focus_mode == Control.FOCUS_ALL and slots[1].get_delete_button().focus_mode == Control.FOCUS_ALL, "UC3: ô trống không có nút Xóa, ô có dữ liệu có")
	_check(_focused() == slots[0].get_main_button(), "UC3: chọn sẵn ô 1")


func _uc4_delete() -> void:
	var slots := _slots()
	slots[1].get_delete_button().grab_focus()
	await get_tree().process_frame
	await _action(&"ui_accept")
	_check(_state() == &"ConfirmDelete", "UC4: Xóa -> hộp xác nhận")
	_check(_focused() == _menu.get_node("UI/Root/ConfirmScreen/Box/Buttons/No"), "UC4: chọn sẵn 'Không' (%s)" % _focused())
	await _action(&"ui_down")
	_check(_focused() == _menu.get_node("UI/Root/ConfirmScreen/Box/Buttons/No"), "UC4: mũi tên xuống không lạc ra khỏi hộp")
	await _action(&"ui_accept")
	_check(_state() == &"Profiles" and SaveManager.slot_has_save(2), "UC4: Enter ở 'Không' -> giữ hồ sơ 2")
	slots[1].get_delete_button().grab_focus()
	await get_tree().process_frame
	await _action(&"ui_accept")
	await _action(&"ui_right")
	_check(_focused() == _menu.get_node("UI/Root/ConfirmScreen/Box/Buttons/Yes"), "UC4: mũi tên phải -> 'Xóa'")
	await _action(&"ui_accept")
	_check(not SaveManager.slot_has_save(2) and SaveManager.slot_has_save(4), "UC4: xóa ô 2, ô 4 còn nguyên")
	_check(_label(slots[1], "Main/Row/Info/Name") == "Ô trống", "UC4: ô 2 hiện lại là ô trống")
	_check(_focused() == slots[1].get_main_button(), "UC4: con trỏ về ô vừa xóa")


func _uc5_back() -> void:
	await _action(&"ui_cancel")
	_check(_state() == &"Home", "UC5: Esc ở hồ sơ -> menu chính")
	await _action(&"ui_cancel")
	_check(_state() == &"Title", "UC5: Esc ở menu chính -> màn tiêu đề")


func _uc6_migrate() -> void:
	var dir := "user://test_main_menu_migrate/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	SaveManager.use_storage_dir(dir)
	var legacy := dir.path_join("legacy.json")
	var file := FileAccess.open(legacy, FileAccess.WRITE)
	file.store_string(JSON.stringify(SaveManager.to_dict(_fixture())))
	file.close()
	SaveManager.migrate_legacy_save(legacy)
	_check(SaveManager.slot_has_save(1) and not FileAccess.file_exists(legacy), "UC6: save cũ chuyển sang ô 1")
	var peek := SaveManager.peek_slot(1)
	_check(peek != null and peek.currencies.get(&"soul_jade", 0) == 120, "UC6: dữ liệu ô 1 đúng sau khi chuyển")
	file = FileAccess.open(legacy, FileAccess.WRITE)
	file.store_string("{}")
	file.close()
	SaveManager.migrate_legacy_save(legacy)
	_check(SaveManager.peek_slot(1).currencies.get(&"soul_jade", 0) == 120, "UC6: ô 1 đã có -> không ghi đè")
	for name_ in ["legacy.json", "save_1.json", "save_meta.cfg"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(dir.path_join(name_)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(dir))


func _uc7_new_game() -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_ENTER
	key.pressed = true
	Input.parse_input_event(key)
	await _wait(0.5)
	# Ô 4 còn dữ liệu nên menu chọn sẵn "Tiếp tục" (như UC1): xuống một nút tới "Bắt đầu" rồi mới chọn
	await _action(&"ui_down")
	_check(_focused() == _menu.get_node("UI/Root/HomeScreen/Items/Start"), "UC7: chọn 'Bắt đầu' (%s)" % _focused())
	await _action(&"ui_accept")
	await _action(&"ui_down")
	await _action(&"ui_down")
	_check(_focused() == _slots()[2].get_main_button(), "UC7: mũi tên xuống 2 lần -> ô 3")
	await _uc8_difficulty()
	_check(_focused() == _slots()[2].get_main_button(), "UC7: đứng ở ô 3 (%s)" % _focused())
	# Chỉ còn Siêu dễ: bấm ô trống là vào thẳng, không qua màn chọn độ khó
	await _action_quick(&"ui_accept")
	_check(_state() != &"Difficulty", "UC7: chỉ còn Siêu dễ -> không hiện màn chọn độ khó (%s)" % _state())
	_check(SaveManager.current_slot == 3 and GameState.progress.flags.size() == 1
		and GameState.has_flag(MainMenu.STORY_INTRO_REQUIRED_FLAG), "UC7: hồ sơ mới có mốc chờ intro")
	_check(GameState.get_difficulty().id == &"super_easy", "UC7: hành trình mới đúng độ khó đã chọn (%s)" % GameState.get_difficulty().id)
	_check(_menu.is_launching() and not SceneManager.is_busy(), "UC7: giữ luồng khởi chạy trong lúc chiếu intro")
	_menu.start_profile(1)
	_check(SaveManager.current_slot == 3, "UC7: bấm thêm không gọi chuyển cảnh lần 2")
	await _check_story_intro()


func _check_story_intro() -> void:
	var intro: StoryIntro = _menu.get_node("UI/Root/StoryIntro")
	var backdrop: DockBackdrop = _menu.get_node("Background/MenuBackground")
	await _wait(backdrop.flare_time + backdrop.darken_time + intro.data.fade_duration + 0.15)
	var caption: Label = intro.get_node("Footer/Content/Caption")
	# Đọc khu từng phần trên luồng chính (web, hoặc threaded_loading tắt) thì không được tải ngầm: luồng nền có lúc kẹt mãi
	var in_background: bool = not SceneManager.loads_in_pieces()
	_check(SceneManager.is_zone_prefetched(SceneManager.get_new_profile_zone()) == in_background,
		"UC7: tải ngầm khu đầu của hồ sơ mới (%s) đúng theo threaded_loading (%s)" % [SceneManager.get_new_profile_zone(), in_background])
	var skip: Button = intro.get_node("Skip")
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var use_pointer: bool = "--skip-story-last" in args
	_check(intro.visible and not SceneManager.is_busy(), "UC7: intro mở lên trước Hub")
	if not use_pointer:
		_check(_focused() == intro, "UC7: trang truyện nhận focus")
	_check(caption.text == intro.data.pages[0].caption, "UC7: thao tác chọn độ khó không lướt qua trang đầu")

	var skip_first: bool = "--skip-story-first" in args or "--resume-story" in args
	if not skip_first:
		for index: int in range(1, intro.data.pages.size()):
			await _story_press_page(intro, use_pointer)
			if index == 1:
				await _story_press_page(intro, use_pointer)
			await _wait(intro.data.fade_duration + 0.08)
			_check(caption.text == intro.data.pages[index].caption, "UC7: hiện đúng trang %d" % (index + 1))
		await _capture_locale("story_page_4")
	var pending: PlayerProgress = SaveManager.peek_slot(3)
	_check(pending != null and pending.flags.has(MainMenu.STORY_INTRO_REQUIRED_FLAG)
		and not pending.flags.has(MainMenu.STORY_INTRO_FLAG), "UC7: hồ sơ tự lưu vẫn chờ intro khi chưa xem xong")

	if skip_first or use_pointer:
		if not use_pointer:
			await _action(&"ui_left")
			_check(_focused() == skip, "UC7: phím trái đưa focus đến Bỏ qua")
		var previous_caption: String = caption.text
		_send_story_input(skip, true, use_pointer)
		await _wait(intro.data.skip_hold_duration * 0.45)
		await _capture_locale("story_skip_progress")
		_send_story_input(skip, false, use_pointer)
		await _wait(intro.data.skip_hold_duration)
		_check(not SceneManager.is_busy() and caption.text == previous_caption,
			"UC7: nhả sớm thì ở nguyên trang")
		_send_story_input(skip, true, use_pointer)
		await _wait(intro.data.skip_hold_duration + intro.data.fade_duration + 0.06)
		_send_story_input(skip, false, use_pointer)
	else:
		await _action_quick(&"ui_accept")
		await _wait(intro.data.fade_duration + 0.06)

	_check(SceneManager.is_busy(), "UC7: kết thúc intro bắt đầu vào Hub")
	var saved: PlayerProgress = SaveManager.peek_slot(3)
	_check(saved != null and saved.flags.has(MainMenu.STORY_INTRO_FLAG) and saved.checkpoint_zone.is_empty(),
		"UC7: lưu mốc intro đúng hồ sơ ngay cả khi chưa có checkpoint")


func _continue_without_story() -> void:
	var intro: StoryIntro = _menu.get_node("UI/Root/StoryIntro")
	await _action_quick(&"ui_up")
	await _action_quick(&"ui_accept")
	await _wait(_menu.home_screen.confirm_time)
	# Timer cùng hạn chạy trước Tween phát tín hiệu xác nhận cuối khung hình.
	await get_tree().process_frame
	_check(not intro.visible and SceneManager.is_busy(), "Chơi tiếp: tải thẳng checkpoint của hồ sơ cũ")
	# Chờ đọc xong tài nguyên đang tải để không tắt Godot giữa lúc đọc scene.
	while ResourceLoader.load_threaded_get_status(WIND_LEVEL) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame


## Hộp chọn độ khó vẫn phải chạy đúng khi mở lại nhiều độ khó: bỏ khoá Dễ lúc chạy (không ghi file; nút trong hộp dựng một lần
## mỗi lần chạy game, đây là lần đầu hộp mở) rồi khoá lại. Đang đứng ở ô 3 trống
func _uc8_difficulty() -> void:
	var easy_data: DifficultyData = GameState.find_difficulty(&"easy")
	easy_data.locked = false
	await _action(&"ui_accept")
	_check(_state() == &"Difficulty", "UC8: mở lại Dễ -> ô trống hiện màn chọn độ khó, chưa vào game (%s)" % _state())
	_check(not _menu.is_launching(), "UC8: chưa bắt đầu chuyển cảnh")
	var screen: DifficultyScreen = _menu.difficulty_screen
	_check(screen.get_option_ids() == ([&"super_easy", &"easy"] as Array[StringName]), "UC8: có Siêu dễ, Dễ (%s)" % [screen.get_option_ids()])
	var easy := screen.get_option_button(&"easy")
	var super_easy := screen.get_option_button(&"super_easy")
	_check(_focused() == super_easy, "UC8: chọn sẵn Siêu dễ (mặc định) (%s)" % _focused())
	_check(easy != null and easy.text == "Dễ" and super_easy != null and super_easy.text == "Siêu dễ", "UC8: tên nút đúng")
	var description: Label = screen.get_node("Box/Description") as Label
	var super_text := description.text
	await _action(&"ui_down")
	_check(_focused() == easy and description.text != super_text and not description.text.is_empty(), "UC8: mô tả đổi theo lựa chọn")
	await _action(&"ui_up")
	await _action(&"ui_up")
	_check(_focused() == super_easy, "UC8: mũi tên lên ở nút đầu không lạc ra ngoài")
	await _action(&"ui_cancel")
	easy_data.locked = true
	_check(_state() == &"Profiles" and not _menu.is_launching(), "UC8: Esc -> về hồ sơ, chưa vào game")
	await get_tree().process_frame
	_check(_focused() == _slots()[2].get_main_button(), "UC8: con trỏ về ô 3 (%s)" % _focused())


func _slots() -> Array[ProfileSlot]:
	var result: Array[ProfileSlot] = []
	for child in _menu.get_node("UI/Root/ProfilesScreen/List").get_children():
		result.append(child as ProfileSlot)
	return result


func _label(slot: ProfileSlot, path: String) -> String:
	return (slot.get_node(path) as Label).text


func _fixture() -> PlayerProgress:
	var progress := PlayerProgress.new()
	progress.checkpoint_zone = WIND_LEVEL
	progress.checkpoint_spawn_id = &"start"
	progress.flags[&"zone.wind.cleared"] = true
	progress.currencies[&"soul_jade"] = 120
	progress.abilities.append(load("res://abilities/wind_blast/wind_blast.tres") as AbilityData)
	return progress


## difficulty_id rỗng = save cũ chưa có độ khó (bỏ khoá khỏi file)
func _write_fixture(slot: int, difficulty_id: StringName) -> void:
	var progress := _fixture()
	progress.difficulty_id = difficulty_id
	var data := SaveManager.to_dict(progress)
	if difficulty_id.is_empty():
		data.erase("difficulty")
	var file := FileAccess.open(SaveManager.get_slot_path(slot), FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()


func _clear_dir() -> void:
	var dir := DirAccess.open(TEST_DIR)
	if dir == null:
		return
	for f in dir.get_files():
		dir.remove(f)


func _action(action: StringName) -> void:
	var press := InputEventAction.new()
	press.action = action
	press.pressed = true
	Input.parse_input_event(press)
	await get_tree().process_frame
	var release := InputEventAction.new()
	release.action = action
	release.pressed = false
	Input.parse_input_event(release)
	await _wait(0.45)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		_fails += 1


func _action_quick(action: StringName) -> void:
	# Nút nhận ui_accept lúc NHẢ phím: phải gửi cả nhấn và nhả
	for pressed in [true, false]:
		_send_action(action, pressed)
		await get_tree().process_frame


func _send_action(action: StringName, pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	Input.parse_input_event(event)


func _story_press_page(button: Control, use_pointer: bool) -> void:
	for pressed in [true, false]:
		_send_story_input(button, pressed, use_pointer)
		await get_tree().process_frame


func _send_story_input(button: Control, pressed: bool, use_pointer: bool) -> void:
	if not use_pointer:
		_send_action(&"ui_accept", pressed)
		return
	var pointer := InputEventMouseButton.new()
	pointer.position = button.get_global_rect().get_center()
	pointer.button_index = MOUSE_BUTTON_LEFT
	pointer.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	pointer.pressed = pressed
	get_viewport().push_input(pointer, true)
