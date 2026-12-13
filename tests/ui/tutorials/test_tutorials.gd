extends Node
## Test tự động hệ thống Tutorials: Popup 1 lần, Sổ Hướng Dẫn (màn Tab / phím H), và lưu tiến trình.

const TUTORIAL_DATA := preload("res://resources/tutorials/data/tut_movement.tres")
const TUTORIAL_DASH := preload("res://resources/tutorials/data/tut_dash.tres")
const MENU_SCENE := preload("res://ui/menus/inventory/inventory_menu.tscn")
const POPUP_SCENE := preload("res://ui/hud/tutorials/tutorial_popup.tscn")

var _fails: int = 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	print("--- BẮT ĐẦU TEST TUTORIALS ---")
	_test_progress_and_snapshot()
	await _test_unlock_once()
	await _test_popup()
	await _test_menu_and_help_key()
	await _test_hub_and_trigger()
	_test_new_tutorials_and_skill_acquire()
	await _test_category_hierarchy_and_navigation()
	_test_tutorial_save_and_load()
	
	if _fails == 0:
		print("=== TẤT CẢ TEST TUTORIALS THÀNH CÔNG! ===")
	else:
		push_error("=== TEST TUTORIALS CÓ %d LỖI ===" % _fails)
	get_tree().quit(_fails)


func _assert(condition: bool, message: String) -> void:
	if condition:
		print("  [PASS] %s" % message)
	else:
		push_error("  [FAIL] %s" % message)
		_fails += 1


func _test_progress_and_snapshot() -> void:
	print("\nTest 1: PlayerProgress snapshot & lưu trữ")
	var p := PlayerProgress.new()
	p.unlocked_tutorials = [&"movement", &"dash"]
	var snap := p.snapshot()
	_assert(snap.unlocked_tutorials.size() == 2, "Snapshot sao chép đúng số lượng tutorial")
	_assert(snap.unlocked_tutorials[0] == &"movement" and snap.unlocked_tutorials[1] == &"dash", "Thứ tự tutorial giữ nguyên")
	
	# Đảm bảo là bản sao sâu độc lập
	snap.unlocked_tutorials.append(&"combat")
	_assert(p.unlocked_tutorials.size() == 2, "Sửa bản snapshot không ảnh hưởng bản gốc")


func _test_unlock_once() -> void:
	print("\nTest 2: Mở khóa 1 lần duy nhất qua GameState")
	GameState.progress = PlayerProgress.new()
	_assert(not GameState.has_tutorial(&"movement"), "Ban đầu chưa có tutorial movement")
	
	var first_unlock := GameState.unlock_tutorial(TUTORIAL_DATA)
	_assert(first_unlock, "Mở khóa lần đầu trả về true")
	_assert(GameState.has_tutorial(&"movement"), "has_tutorial trả về true")
	_assert(GameState.has_flag(&"tut_movement"), "Cờ thế giới tut_movement được bật")
	
	var second_unlock := GameState.unlock_tutorial(TUTORIAL_DATA)
	_assert(not second_unlock, "Mở khóa lần hai trả về false (không trùng lặp)")
	_assert(GameState.progress.unlocked_tutorials.size() == 1, "Mảng vẫn chỉ có 1 phần tử")


func _test_popup() -> void:
	print("\nTest 3: Gợi ý Di chuyển → Lướt")
	var popup: TutorialPopup = POPUP_SCENE.instantiate()
	add_child(popup)
	var opened: Array[TutorialData] = []
	popup.popup_opened.connect(func(tutorial: TutorialData) -> void: opened.append(tutorial))
	popup.show_tutorial(TUTORIAL_DATA)
	GameState.unlock_tutorial(TUTORIAL_DASH)

	_assert(popup.visible and opened == [TUTORIAL_DATA], "Hiện Di chuyển trước")
	var key_node: Control = popup.get_first_key_glyph()
	_assert(key_node != null and key_node.get(&"text") == "W", "Hiện đúng phím đầu từ Input Map")
	popup._on_state_changed(&"Idle", &"Jump")
	await get_tree().create_timer(0.3).timeout
	_assert(opened.size() == 1, "Nhảy không bỏ qua gợi ý Di chuyển")

	popup._on_state_changed(&"Idle", &"Run")
	await get_tree().create_timer(0.3).timeout
	_assert(opened == [TUTORIAL_DATA, TUTORIAL_DASH], "Đã di chuyển thì hiện Lướt")
	key_node = popup.get_first_key_glyph()
	_assert(key_node != null and key_node.get(&"text") == "Shift", "Hiện đúng phím Lướt")
	popup._on_state_changed(&"Run", &"Dash")
	await get_tree().create_timer(0.3).timeout
	_assert(not popup.visible, "Lướt xong thì gợi ý tự ẩn")
	popup.queue_free()


func _test_menu_and_help_key() -> void:
	print("\nTest 4: Mở menu Tab và phím H (help)")
	var menu: InventoryMenu = MENU_SCENE.instantiate()
	add_child(menu)
	await get_tree().process_frame
	
	_assert(not menu.visible, "Menu ban đầu đóng")
	
	# Giả lập mở thẳng trang TutorialsPage
	menu.open_to_page_type(TutorialsPage)
	await get_tree().process_frame
	
	_assert(menu.visible, "Menu mở ra thành công")
	var current := menu.get_current_page()
	_assert(current is TutorialsPage, "Trang hiện tại là TutorialsPage")
	
	menu.close()
	await get_tree().create_timer(0.25).timeout
	_assert(not menu.visible, "Menu đóng lại thành công")
	menu.queue_free()


func _test_hub_and_trigger() -> void:
	print("\nTest 5: Hub scene và TutorialTrigger chờ cutscene")
	const HUB_SCENE := preload("res://levels/temple_center/hub/hub.tscn")
	var hub := HUB_SCENE.instantiate()
	_assert(hub != null, "Load và instantiate hub.tscn thành công")
	
	var trigger: TutorialTrigger = hub.get_node_or_null(^"IntroTutorialTrigger") as TutorialTrigger
	_assert(trigger != null, "Tìm thấy IntroTutorialTrigger trong Hub")
	_assert(trigger.tutorial != null and trigger.tutorial.id == &"movement", "Trigger gán đúng tutorial movement")
	# Bài lướt đã dạy ở khu Bãi Tập (chặng tia laze): Hub chỉ còn nhắc di chuyển
	_assert(trigger.tutorials.size() == 1 and not trigger.tutorials.has(TUTORIAL_DASH), "Trigger chỉ còn tutorial movement, không còn bài lướt (Shift)")
	_assert(is_zero_approx(trigger.delay_after_cutscene), "Hiện gợi ý ngay sau cutscene")
	_assert(trigger.wait_for_cutscene != null, "Trigger liên kết đúng với IntroCutscene")
	hub.queue_free()


func _test_new_tutorials_and_skill_acquire() -> void:
	print("\nTest 6: Kiểm tra các tutorial mới (sword, bow, inventory, skill)")
	var catalog: TutorialCatalog = GameState.TUTORIALS
	_assert(catalog.get_tutorial(&"sword") != null, "Tìm thấy tutorial sword trong catalog")
	_assert(catalog.get_tutorial(&"bow") != null, "Tìm thấy tutorial bow trong catalog")
	_assert(catalog.get_tutorial(&"inventory") != null, "Tìm thấy tutorial inventory trong catalog")
	_assert(catalog.get_tutorial(&"wind_blast") != null, "Tìm thấy tutorial wind_blast trong catalog")
	_assert(catalog.get_tutorial(&"flame_breath") != null, "Tìm thấy tutorial flame_breath trong catalog")
	
	# Test mở khóa skill âm thầm lưu vào Sổ Hướng Dẫn
	var wind_skill: AbilityData = preload("res://abilities/wind_blast/wind_blast.tres")
	GameState.unlock_ability(wind_skill)
	_assert(GameState.has_tutorial(&"wind_blast"), "Nhặt skill mới tự động lưu tutorial vào Sổ Hướng Dẫn")


func _test_category_hierarchy_and_navigation() -> void:
	print("\nTest 7: Màn Tab (Bùa, Vật phẩm, Nguyên tố; Z / C) và Sổ tay riêng (H)")
	var menu: InventoryMenu = MENU_SCENE.instantiate()
	add_child(menu)
	await get_tree().process_frame

	# 1. Tab: một tầng trang, không có Sổ tay / Cài đặt / Thoát
	menu.open(InventoryMenu.Mode.TAB)
	await get_tree().process_frame
	_assert(menu.visible, "Menu mở ra ở màn Tab")
	_assert(menu._mode == InventoryMenu.Mode.TAB, "Đang ở màn Tab")
	_assert(menu._currency_counter.visible, "Tiền Soul Jade hiển thị ở màn Tab")
	var tab_pages := menu._tab_pages
	_assert(tab_pages.size() == 4, "Màn Tab có đúng 4 trang")
	_assert(tab_pages.size() == 4 and tab_pages[0] is CharmsPage and tab_pages[1] is ItemsPage and tab_pages[2] is ElementsPage 		and tab_pages[3] is WeaponsPage, "Thứ tự trang: Bùa, Vật phẩm, Nguyên tố, Vũ khí")
	for p: MenuPage in tab_pages:
		_assert(not (p is TutorialsPage), "Sổ tay KHÔNG nằm trong vòng trang Tab")

	# 2. Đổi trang trong Tab (E)
	var before := menu.get_current_page()
	menu._change_page(1)
	await get_tree().process_frame
	_assert(menu.get_current_page() != before and menu._mode == InventoryMenu.Mode.TAB, "E đổi sang trang khác, vẫn ở màn Tab")

	# 3. H khi đang mở Tab: chuyển sang Sổ tay
	menu.open_to_page_type(TutorialsPage)
	await get_tree().process_frame
	_assert(menu._mode == InventoryMenu.Mode.HELP, "Chuyển sang Sổ tay")
	_assert(menu.get_current_page() is TutorialsPage, "Trang đang xem là Sổ tay")
	_assert(not menu._currency_counter.visible, "Tiền Soul Jade ẩn ở Sổ tay")
	_assert(menu._help_pages.size() == 1, "Sổ tay chỉ có trang hướng dẫn (không còn Cài đặt / Thoát)")
	menu._change_page(1)
	await get_tree().process_frame
	_assert(menu.get_current_page() is TutorialsPage, "Z / C ở Sổ tay không nhảy sang trang khác")

	menu.close()
	await get_tree().create_timer(0.25).timeout
	_assert(not menu.visible, "Menu đóng thành công")

	# 4. Mở lại bằng Tab: về màn Tab, không kẹt ở Sổ tay
	menu.open(InventoryMenu.Mode.TAB)
	await get_tree().process_frame
	_assert(menu._mode == InventoryMenu.Mode.TAB and not (menu.get_current_page() is TutorialsPage), "Tab mở lại màn đồ, không phải Sổ tay")
	menu.close()
	await get_tree().create_timer(0.25).timeout
	menu.queue_free()


func _test_tutorial_save_and_load() -> void:
	print("\nTest 8: Lưu & nạp tiến trình hướng dẫn qua SaveManager")
	var p := PlayerProgress.new()
	p.unlocked_tutorials = [&"movement", &"dash", &"sword"]
	
	# 1. Kiểm tra serialize to_dict
	var dict := SaveManager.to_dict(p)
	_assert(dict.has("tutorials"), "File save chứa khóa 'tutorials'")
	var saved_tuts: Array = dict.get("tutorials", [])
	_assert(saved_tuts.size() == 3, "Lưu đủ 3 bài hướng dẫn")
	_assert(saved_tuts[0] == "movement" and saved_tuts[1] == "dash" and saved_tuts[2] == "sword", "Thứ tự hướng dẫn giữ nguyên khi ghi file")
	
	# 2. Kiểm tra deserialize from_dict
	var loaded := SaveManager.from_dict(dict)
	_assert(loaded.unlocked_tutorials.size() == 3, "Nạp lại đủ 3 hướng dẫn từ save")
	_assert(loaded.unlocked_tutorials[0] == &"movement" and loaded.unlocked_tutorials[2] == &"sword", "ID hướng dẫn nạp lại đúng kiểu StringName")
	_assert(loaded.flags.has(&"tut_movement"), "Cờ thế giới tut_movement được khôi phục")
	_assert(loaded.flags.has(&"tut_dash"), "Cờ thế giới tut_dash được khôi phục")
	_assert(loaded.flags.has(&"tut_sword"), "Cờ thế giới tut_sword được khôi phục")
	
	# 3. Kiểm tra hồi sinh checkpoint giữ lại hướng dẫn
	GameState.progress = PlayerProgress.new()
	GameState.set_checkpoint("res://levels/temple_center/hub/hub.tscn", &"default")
	_assert(GameState.progress.unlocked_tutorials.is_empty(), "Ban đầu chưa có tutorial")
	GameState.unlock_tutorial(TUTORIAL_DATA, false)
	_assert(GameState.has_tutorial(&"movement"), "Vừa mở khóa movement trước khi chết")
	GameState.restore_checkpoint()
	_assert(GameState.has_tutorial(&"movement"), "Chết hồi sinh checkpoint VẪN GIỮ tutorial movement trong Sổ Hướng Dẫn")
