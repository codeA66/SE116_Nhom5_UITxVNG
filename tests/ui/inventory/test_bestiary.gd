extends Node
## Unit test Sổ Quái Vật (trang Quái của màn Tab, đếm số lần hạ, lưu / đọc, banner lần đầu hạ).
## Viết TRƯỚC khi code: chưa có code thì FAIL, code xong phải PASS hết.
## Chạy có cửa sổ, APPDATA riêng; không ghi save thật. Kết quả: PASS / FAIL từng dòng, cuối "RESULT fails=N".
##
## ===== USE CASE =====
## UC1 Danh mục có đủ 19 con của khu Gió và khu Lửa (chưa có khu Băng); id không trùng; con nào cũng có truyện,
##     ghi chép của Cáo và bản tiếng Anh. Mỗi file dữ liệu quái trong game trỏ đúng id trong danh mục.
## UC2 Hạ một con quái thật (máu về 0): số lần hạ của con đó tăng 1.
## UC3 Một con phát died hai lần (boss nhiều phase, đường chết phụ) vẫn chỉ tính 1.
## UC4 Lần đầu hạ một loài: báo trang mới (một lần) và hiện banner có dòng tiêu đề Sổ Quái Vật; lần sau không báo.
## UC5 Chết trước checkpoint: sổ vẫn giữ số lần hạ và trang đã xem (kiến thức không mất khi chết).
## UC6 Lưu / đọc giữ số lần hạ và trang đã xem; save cũ (version 8) đọc được, sổ trống.
## UC7 Màn Tab có 4 trang theo thứ tự Bùa, Quái, Nguyên tố, Vũ khí; không còn trang Vật phẩm.
## UC8 Trang Quái: chưa hạ con nào thì hiện dòng trống; hạ một con khu Gió thì hiện cả khu Gió (đủ ô, con chưa hạ
##     là ô khóa), khu Lửa chưa hiện. Chi tiết con đã hạ có tên, số lần hạ, truyện, ghi chép; con chưa hạ ghi "???".
## UC9 Ô vừa mở có chấm "mới"; chọn ô đó thì chấm tắt và ghi nhớ đã xem.
## UC10 Cực đoan: khu có 40 con, tên và truyện rất dài -> không lỗi, đủ ô, ô không đè lên bảng chi tiết.
##
## ===== TEST CASE =====
## TC1 (UC1) BESTIARY có 2 khu, 19 con, id không trùng, story / fox_note khác rỗng; en.po có msgid cho tên, truyện,
##     ghi chép. 19 file EnemyData có bestiary_id nằm trong danh mục.
## TC2 (UC2) Tạo enemy_1.tscn, gây sát thương đủ chết -> get_kill_count(&"enemy_1") == 1.
## TC3 (UC3) Phát died thêm lần nữa trên chính con đó -> vẫn 1.
## TC4 (UC4) Lần hạ đầu: bestiary_entry_discovered phát 1 lần, notice_announced phát 1 lần với tiêu đề của danh mục
##     và tên con quái. Hạ con thứ hai cùng loài: count 2, không phát thêm.
## TC5 (UC5) commit (chưa hạ), hạ 1 con, restore_checkpoint -> count vẫn 1, trang đã xem vẫn còn.
## TC6 (UC6) to_dict / from_dict giữ {enemy_1: 3, bear: 1} và seen; dict version 8 không có khóa -> rỗng.
##     SAVE_VERSION >= 9.
## TC7 (UC7) Tên các trang Tab = [Bùa, Quái, Nguyên tố, Vũ khí]; không có node ItemsPage.
## TC8 (UC8) Tiến trình trống: dòng trống hiện, 0 ô. Hạ enemy_1: 10 ô (khu Gió), 1 ô mở; khu Lửa ẩn.
##     Chi tiết enemy_1: tên đúng, có "TRUYỆN", "GHI CHÉP CỦA CÁO", số lần hạ. Ô khóa: tiêu đề "???", không lộ truyện.
## TC9 (UC9) Hạ xong chưa mở sổ: enemy_1 chưa xem (chấm mới); chọn ô -> is_new false, GameState.is_bestiary_seen(&"enemy_1").
## TC10 (UC10) Khu thử 40 con tên dài, đã hạ hết: 40 ô; ô cuối nằm bên trái bảng chi tiết.

const MENU := "res://ui/menus/inventory/inventory_menu.tscn"
const ENEMY_1 := "res://entities/enemies/palace/enemy_1/enemy_1.tscn"
const PO := "res://resources/localization/en.po"
## File dữ liệu của mọi con có trong sổ: id trong file phải trỏ đúng danh mục
const DATA_FILES: PackedStringArray = [
	"res://resources/enemies/enemy_1/enemy_1.tres",
	"res://resources/enemies/wisp_caster/wisp_caster.tres",
	"res://resources/enemies/wind_archer/wind_archer.tres",
	"res://entities/enemies/wildlife/monkey_grunt/monkey_grunt_data.tres",
	"res://entities/enemies/wildlife/variants/banana_bomber/config/banana_bomber_data.tres",
	"res://resources/enemies/roof_banana_grunt/roof_banana_grunt.tres",
	"res://entities/enemies/wildlife/monkey_chieftain/monkey_chieftain_data.tres",
	"res://resources/enemies/bosses/beasts/bear.tres",
	"res://resources/enemies/bosses/beasts/rhino.tres",
	"res://resources/enemies/bosses/dragons/ashwing_drake.tres",
	"res://resources/enemies/volcano/fire_caster/fire_caster.tres",
	"res://resources/enemies/volcano/fire_spider/fire_spider.tres",
	"res://resources/enemies/volcano/lava_slime/lava_slime.tres",
	"res://resources/enemies/volcano/lava_slime/lava_slime_mother.tres",
	"res://resources/enemies/volcano/shadow_wolf/shadow_wolf.tres",
	"res://resources/enemies/volcano/soul_mask/soul_mask.tres",
	"res://resources/enemies/fire_bosses/fire_sabretooth.tres",
	"res://resources/enemies/fire_bosses/war_elephant.tres",
	"res://resources/enemies/fire_bosses/pyralon.tres",
]

var _fails: int = 0
var _menu: InventoryMenu
var _world: Node3D
var _discovered: int = 0
var _notices: Array[PackedStringArray] = []


func _ready() -> void:
	if GameState.progress_committed.is_connected(SaveManager.save_game):
		GameState.progress_committed.disconnect(SaveManager.save_game)
	_run.call_deferred()


func _run() -> void:
	var saved := GameState.progress
	GameState.replace_progress(PlayerProgress.new())
	_world = Node3D.new()
	add_child(_world)
	var layer := CanvasLayer.new()
	add_child(layer)
	_menu = (load(MENU) as PackedScene).instantiate() as InventoryMenu
	layer.add_child(_menu)
	await _frames(3)
	_tc1_catalog()
	if not ("BESTIARY" in GameState):
		_check(false, "GameState chưa có BESTIARY: dừng các test còn lại")
		_finish(saved)
		return
	GameState.bestiary_entry_discovered.connect(func(_e: Resource) -> void: _discovered += 1)
	GameState.notice_announced.connect(func(h: String, n: String, _i: Texture2D) -> void: _notices.append(PackedStringArray([h, n])))
	await _tc8_empty_page()
	await _tc2_to_tc4_kills()
	_check(not GameState.is_bestiary_seen(&"enemy_1"), "TC9 hạ xong, chưa mở sổ: enemy_1 chưa xem (ô sẽ có chấm mới)")
	await _tc8_page_after_kill()
	await _tc9_new_mark()
	await _tc5_death_keeps()
	_tc6_save()
	_tc7_order()
	await _tc10_extreme()
	_finish(saved)


func _finish(saved: PlayerProgress) -> void:
	if _menu.visible:
		_menu.close()
	await _wait(0.3)
	GameState.replace_progress(saved)
	print("RESULT fails=%d" % _fails)
	get_tree().quit(1 if _fails > 0 else 0)


func _tc1_catalog() -> void:
	var catalog: Variant = GameState.get(&"BESTIARY")
	_check(catalog != null, "TC1 GameState.BESTIARY có danh mục")
	if catalog == null:
		return
	var regions: Array = catalog.regions
	_check(regions.size() == 2, "TC1 có 2 khu (Gió, Lửa), không có Băng (%d)" % regions.size())
	var ids: Dictionary = {}
	var po := FileAccess.get_file_as_string(PO)
	var missing_po := PackedStringArray()
	var total := 0
	for region: Variant in regions:
		for entry: Variant in region.entries:
			total += 1
			ids[entry.id] = true
			_check(not entry.story.is_empty() and not entry.fox_note.is_empty(), "TC1 %s có truyện và ghi chép" % entry.id)
			for text: String in [entry.display_name, entry.story, entry.fox_note]:
				if not po.contains("msgid \"%s\"" % text.replace("\\", "\\\\").replace("\"", "\\\"")):
					missing_po.append(text.left(30))
	_check(total == 19 and ids.size() == 19, "TC1 19 con, id không trùng (%d / %d)" % [total, ids.size()])
	_check(missing_po.is_empty(), "TC1 en.po có đủ bản dịch (thiếu: %s)" % " | ".join(missing_po))
	var bad := PackedStringArray()
	for path: String in DATA_FILES:
		var data := load(path) as EnemyData
		var id: StringName = data.get(&"bestiary_id") if data else &""
		if data == null or not ids.has(id):
			bad.append(path.get_file())
	_check(bad.is_empty(), "TC1 19 file dữ liệu quái trỏ đúng id (sai: %s)" % ", ".join(bad))


func _spawn_enemy_1() -> Enemy:
	var enemy := (load(ENEMY_1) as PackedScene).instantiate() as Enemy
	_world.add_child(enemy)
	return enemy


func _kill(enemy: Enemy) -> void:
	enemy.health.take_damage(enemy.health.max_health + 100)
	await _frames(2)


func _tc2_to_tc4_kills() -> void:
	var first := _spawn_enemy_1()
	await _frames(2)
	await _kill(first)
	_check(GameState.get_kill_count(&"enemy_1") == 1, "TC2 hạ enemy_1 -> đếm 1 (%d)" % GameState.get_kill_count(&"enemy_1"))
	first.died.emit(first)
	_check(GameState.get_kill_count(&"enemy_1") == 1, "TC3 phát died lần hai vẫn đếm 1 (%d)" % GameState.get_kill_count(&"enemy_1"))
	_check(_discovered == 1, "TC4 báo trang mới đúng 1 lần (%d)" % _discovered)
	var header: String = GameState.BESTIARY.discovery_header
	_check(_notices.size() == 1 and _notices[0][0] == header and _notices[0][1] == "Liềm gió tha hoá",
		"TC4 banner đúng tiêu đề và tên (%s)" % str(_notices))
	var second := _spawn_enemy_1()
	await _frames(2)
	await _kill(second)
	_check(GameState.get_kill_count(&"enemy_1") == 2, "TC4 con thứ hai -> đếm 2")
	_check(_discovered == 1 and _notices.size() == 1, "TC4 lần hạ sau không báo thêm")
	for node: Node in _world.get_children():
		node.queue_free()
	await _frames(2)


func _page() -> MenuPage:
	return _menu.find_child("BestiaryPage", true, false) as MenuPage


func _open_page() -> MenuPage:
	if not _menu.visible:
		_menu.open()
		await _wait(0.4)
	for _i: int in range(6):
		if _menu.get_current_page() == _page():
			break
		await _action(&"menu_next_page")
		await _wait(0.3)
	return _page()


func _close() -> void:
	_menu.close()
	await _wait(0.3)


func _tc8_empty_page() -> void:
	var page := await _open_page()
	_check(page != null, "TC8 có trang BestiaryPage")
	if page == null:
		await _close()
		return
	var tiles: Array = page.get(&"_tiles")
	var empty := page.find_child("Empty", true, false) as Label
	_check(tiles.filter(func(t: Control) -> bool: return t.visible).is_empty(), "TC8 chưa hạ con nào: 0 ô")
	_check(empty != null and empty.visible, "TC8 chưa hạ con nào: dòng trống hiện")
	await _close()


func _visible_tiles(page: MenuPage) -> Array:
	var tiles: Array = page.get(&"_tiles")
	return tiles.filter(func(t: Control) -> bool: return t.is_visible_in_tree())


func _tc8_page_after_kill() -> void:
	var page := await _open_page()
	if page == null:
		return
	var tiles := _visible_tiles(page)
	var unlocked := tiles.filter(func(t: Control) -> bool: return t.get(&"kills") > 0)
	_check(tiles.size() == 10, "TC8 hạ 1 con Gió: hiện 10 ô khu Gió, khu Lửa ẩn (%d)" % tiles.size())
	_check(unlocked.size() == 1, "TC8 đúng 1 ô đã mở (%d)" % unlocked.size())
	if unlocked.is_empty() or tiles.size() < 2:
		await _close()
		return
	var detail: DetailEntry = unlocked[0].get_detail()
	var text := _detail_text(detail)
	_check(detail.title == "Liềm gió tha hoá", "TC8 tên con đã hạ (%s)" % detail.title)
	_check(text.contains("TRUYỆN") and text.contains("GHI CHÉP CỦA CÁO") and text.contains("2"),
		"TC8 chi tiết có truyện, ghi chép, số lần hạ (%s)" % text.left(160))
	var locked: Control = tiles.filter(func(t: Control) -> bool: return t.get(&"kills") == 0)[0]
	var locked_detail: DetailEntry = locked.get_detail()
	_check(locked_detail.title == "???" and not _detail_text(locked_detail).contains(locked.get(&"entry").story),
		"TC8 ô khóa ghi ??? và không lộ truyện")
	await _close()


func _detail_text(entry: DetailEntry) -> String:
	var parts := PackedStringArray([entry.title, entry.subtitle, entry.lore])
	for section: Dictionary in entry.sections:
		parts.append(str(section.get("heading", "")).to_upper())
		parts.append(str(section.get("text", "")))
	for stat: Dictionary in entry.stats:
		parts.append("%s %s" % [stat.get("label", ""), stat.get("value", "")])
	return " ".join(parts)


func _tc9_new_mark() -> void:
	# Mở trang thì con trỏ vào ô đầu (MenuPage.focus_default); ô vừa mở là ô đầu nên được chọn và tắt chấm ngay.
	# Chấm "mới" trước khi mở đã đo bằng cờ đã xem ở trên, ở đây đo chọn ô thì chấm tắt và ghi đã xem
	var page := await _open_page()
	if page == null:
		return
	var tile: Control = null
	for t: Control in _visible_tiles(page):
		if t.get(&"kills") > 0:
			tile = t
	_check(tile != null, "TC9 có ô đã mở")
	if tile:
		tile.grab_focus()
		await _frames(3)
		_check(tile.get(&"is_new") == false and GameState.is_bestiary_seen(&"enemy_1"), "TC9 chọn ô thì chấm tắt, ghi đã xem")
	await _close()


func _tc5_death_keeps() -> void:
	GameState.commit_progress()
	var enemy := _spawn_enemy_1()
	await _frames(2)
	await _kill(enemy)
	var before := GameState.get_kill_count(&"enemy_1")
	GameState.restore_checkpoint()
	_check(GameState.get_kill_count(&"enemy_1") == before and before == 3, "TC5 chết vẫn giữ số lần hạ (%d)" % GameState.get_kill_count(&"enemy_1"))
	_check(GameState.is_bestiary_seen(&"enemy_1"), "TC5 chết vẫn giữ trang đã xem")
	enemy.queue_free()
	await _frames(2)


func _tc6_save() -> void:
	_check(SaveManager.SAVE_VERSION >= 9, "TC6 SAVE_VERSION >= 9 (%d)" % SaveManager.SAVE_VERSION)
	var progress := PlayerProgress.new()
	progress.bestiary_kills[&"enemy_1"] = 3
	progress.bestiary_kills[&"bear"] = 1
	progress.bestiary_seen.append(&"bear")
	var copy := SaveManager.from_dict(JSON.parse_string(JSON.stringify(SaveManager.to_dict(progress))))
	_check(copy.bestiary_kills.get(&"enemy_1", 0) == 3 and copy.bestiary_kills.get(&"bear", 0) == 1,
		"TC6 lưu / đọc giữ số lần hạ (%s)" % str(copy.bestiary_kills))
	_check(copy.bestiary_seen.has(&"bear") and copy.bestiary_seen.size() == 1, "TC6 lưu / đọc giữ trang đã xem")
	var snap := progress.snapshot()
	snap.bestiary_kills[&"enemy_1"] = 99
	_check(progress.bestiary_kills[&"enemy_1"] == 3 and snap.bestiary_seen.has(&"bear"), "TC6 snapshot chép riêng sổ")
	var old := SaveManager.from_dict({"version": 8, "flags": []})
	_check(old.bestiary_kills.is_empty() and old.bestiary_seen.is_empty(), "TC6 save version 8 đọc được, sổ trống")


func _tc7_order() -> void:
	var titles := PackedStringArray()
	for page: MenuPage in _menu._tab_pages:
		if page.is_available():
			titles.append(page.page_title)
	_check(titles == PackedStringArray(["Bùa", "Quái", "Nguyên tố", "Vũ khí"]), "TC7 thứ tự trang (%s)" % ", ".join(titles))
	_check(_menu.find_child("ItemsPage", true, false) == null, "TC7 không còn trang Vật phẩm")


func _tc10_extreme() -> void:
	var catalog := GameState.BESTIARY
	var region := catalog.regions[0].duplicate() as BestiaryRegion
	region.id = &"test_extreme"
	region.display_name = "Khu thử có cái tên rất rất dài để xem tiêu đề có tràn không"
	# Mảng mới: không sửa nhầm danh sách của khu gốc
	var entries: Array[BestiaryEntryData] = []
	var template := catalog.regions[0].entries[0]
	for index in 40:
		var entry := template.duplicate() as BestiaryEntryData
		entry.id = StringName("test_extreme_%d" % index)
		entry.display_name = "Quái thử có cái tên rất rất rất dài số %d để xem chữ có tràn" % index
		entry.story = "Một đoạn truyện rất dài. ".repeat(60)
		entries.append(entry)
		GameState.progress.bestiary_kills[entry.id] = index + 1
	region.entries = entries
	catalog.regions.append(region)
	var page := await _open_page()
	if page:
		var tiles := _visible_tiles(page).filter(func(t: Control) -> bool: return str(t.get(&"entry").id).begins_with("test_extreme"))
		_check(tiles.size() == 40, "TC10 khu 40 con hiện đủ ô (%d)" % tiles.size())
		var detail := _menu.find_child("Detail", true, false) as Control
		if tiles.size() == 40 and detail:
			var last: Control = tiles[39]
			_check(last.get_global_rect().end.x <= detail.get_global_rect().position.x + 1.0, "TC10 ô cuối không đè lên bảng chi tiết")
			last.grab_focus()
			await _frames(3)
			_check(last.get_detail() != null, "TC10 chọn ô tên dài không lỗi")
	catalog.regions.erase(region)
	await _close()


func _action(action: StringName) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)
		await get_tree().process_frame


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		_fails += 1
