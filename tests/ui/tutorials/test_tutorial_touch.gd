extends Node
## Test gợi ý hướng dẫn khi chơi cảm ứng: popup vẽ nút cảm ứng thay cho phím, Sổ và bảng dừng game dùng câu riêng
## cho cảm ứng. Chạy: mở test_tutorial_touch.tscn rồi F6, hoặc chạy scene bằng dòng lệnh.
##
## ===== USE CASE =====
## UC1  Chơi cảm ứng, hiện gợi ý có phím: thấy đúng nút trên màn (biểu tượng nút), không thấy tên phím bàn phím.
## UC2  Gợi ý di chuyển (4 phím): thấy cần gạt thay cho W A S D.
## UC3  Đổi chế độ (chạm màn / dùng lại chuột) lúc gợi ý đang hiện: gợi ý vẽ lại theo chế độ mới.
## UC4  Mở Sổ Hướng Dẫn / bảng dừng game khi chơi cảm ứng: chữ không nhắc phím, chuột của bàn phím.
## UC5  Chơi bàn phím: mọi thứ như cũ.
##
## ===== TEST CASE =====
## TC01 cảm ứng + bài Lướt né: ô đầu là nút dash (đúng biểu tượng của bố cục), không còn chữ "Shift"
## TC02 cảm ứng + bài Di chuyển: ô đầu là cần gạt, không còn chữ W A S D
## TC03 cảm ứng + bài Cung: ô đầu là nút aim; về bàn phím thì hiện lại phím
## TC04 đang hiện bài Lướt bằng phím, bật cảm ứng: popup vẽ lại thành nút dash
## TC05 cảm ứng: mọi bài trong danh mục, chữ Sổ (mục, gợi ý cuối) và tóm tắt không có phím / chuột
## TC06 bàn phím: chữ Sổ giữ nguyên chữ gốc
## TC07 thẻ trong Sổ (TutorialCard) lấy đúng bản theo chế độ đang chơi
## TC08 bảng dừng game hiện tóm tắt cảm ứng khi chơi cảm ứng

const POPUP_SCENE := preload("res://ui/hud/tutorials/tutorial_popup.tscn")
const MODAL_SCENE := preload("res://ui/hud/tutorials/tutorial_modal/tutorial_modal.tscn")
const TUT_DODGE := preload("res://resources/tutorials/data/tut_dodge.tres")
const TUT_DASH := preload("res://resources/tutorials/data/tut_dash.tres")
const TUT_MOVEMENT := preload("res://resources/tutorials/data/tut_movement.tres")
const TUT_BOW := preload("res://resources/tutorials/data/tut_bow.tres")
## Chữ chỉ có ở bàn phím / chuột: thấy khi chơi cảm ứng là sai
const KEYBOARD_WORDS: Array[String] = ["Shift", "Space", "Tab", "LMB", "RMB", "chuột", "Chuột", "phím", "Phím",
	"mouse", "Mouse", "key ", "Key "]

var _fails: int = 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	print("--- BẮT ĐẦU TEST TUTORIAL CẢM ỨNG ---")
	await _test_popup_touch()
	await _test_popup_mode_switch()
	_test_detail_text()
	_test_card()
	await _test_modal()
	TouchControls.force_touch_mode(false)
	print("TUTORIAL_TOUCH RESULT fails=%d" % _fails)
	get_tree().quit(_fails)


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS %s" % message)
	else:
		print("FAIL %s" % message)
		_fails += 1


func _popup_with(tutorial: TutorialData) -> TutorialPopup:
	var popup: TutorialPopup = POPUP_SCENE.instantiate()
	add_child(popup)
	popup.show_tutorial(tutorial)
	return popup


func _prompt_texts(popup: TutorialPopup) -> Array[String]:
	var texts: Array[String] = []
	for node: Node in popup.find_children("*", "Label", true, false):
		texts.append((node as Label).text)
	return texts


func _expected_icon(action: StringName) -> Texture2D:
	var button: TouchButtonData = TouchControls.get_layout().find_button(action)
	return button.icon if button else null


func _test_popup_touch() -> void:
	TouchControls.force_touch_mode(true)
	var popup := _popup_with(TUT_DODGE)
	var glyph: Control = popup.get_first_key_glyph()
	_check(glyph != null and glyph.get(&"action") == &"dash", "TC01 ô đầu là nút dash (%s)" % [glyph.get(&"action") if glyph else null])
	_check(glyph != null and glyph.get(&"icon") == _expected_icon(&"dash") and _expected_icon(&"dash") != null,
		"TC01 đúng biểu tượng nút dash của bố cục")
	_check(not _prompt_texts(popup).has("Shift"), "TC01 không còn chữ Shift (%s)" % [_prompt_texts(popup)])
	popup.queue_free()

	popup = _popup_with(TUT_MOVEMENT)
	glyph = popup.get_first_key_glyph()
	_check(glyph != null and glyph.get(&"action") == &"move", "TC02 ô đầu là cần gạt (%s)" % [glyph.get(&"action") if glyph else null])
	var texts := _prompt_texts(popup)
	_check(not (texts.has("W") or texts.has("A") or texts.has("S") or texts.has("D")), "TC02 không còn W A S D (%s)" % [texts])
	popup.queue_free()

	popup = _popup_with(TUT_BOW)
	glyph = popup.get_first_key_glyph()
	_check(glyph != null and glyph.get(&"action") == &"aim" and glyph.get(&"icon") == _expected_icon(&"aim"), "TC03 ô đầu là nút cung")
	TouchControls.force_touch_mode(false)
	await get_tree().process_frame
	glyph = popup.get_first_key_glyph()
	_check(glyph != null and glyph.get(&"action") == null, "TC03 về bàn phím thì hiện lại phím (%s)" % [glyph.get_class() if glyph else null])
	popup.queue_free()


func _test_popup_mode_switch() -> void:
	TouchControls.force_touch_mode(false)
	var popup := _popup_with(TUT_DASH)
	var glyph: Control = popup.get_first_key_glyph()
	_check(glyph != null and glyph.get(&"text") == "Shift", "TC04 bàn phím hiện Shift")
	TouchControls.force_touch_mode(true)
	await get_tree().process_frame
	glyph = popup.get_first_key_glyph()
	_check(glyph != null and glyph.get(&"action") == &"dash", "TC04 bật cảm ứng thì vẽ lại thành nút dash")
	_check(not _prompt_texts(popup).has("Shift"), "TC04 không còn chữ Shift")
	popup.queue_free()


func _keyboard_words_in(text: String) -> Array[String]:
	var found: Array[String] = []
	for word: String in KEYBOARD_WORDS:
		if text.contains(word):
			found.append(word)
	# Ô phím kiểu [W], [Shift], [W, A, S, D]
	var bracket := RegEx.create_from_string(r"\[[^\]]{1,12}\]")
	for m: RegExMatch in bracket.search_all(text):
		found.append(m.get_string())
	return found


func _entry_texts(tutorial: TutorialData, touch: bool) -> Array[String]:
	var entry: DetailEntry = tutorial.create_detail_entry(touch)
	var texts: Array[String] = [entry.hint, tutorial.get_summary(touch)]
	for section: Dictionary in entry.sections:
		texts.append(String(section.get("text", "")))
	return texts


func _test_detail_text() -> void:
	for tutorial: TutorialData in GameState.TUTORIALS.tutorials:
		var bad: Array[String] = []
		for text: String in _entry_texts(tutorial, true):
			bad.append_array(_keyboard_words_in(text))
		_check(bad.is_empty(), "TC05 cảm ứng: bài %s không nhắc phím / chuột %s" % [tutorial.id, bad])
	var keyboard: Array[String] = _entry_texts(TUT_DASH, false)
	_check(keyboard.has(TUT_DASH.hint) and keyboard.has(String(TUT_DASH.sections[0]["text"])) and keyboard.has(TUT_DASH.summary),
		"TC06 bàn phím: bài dash giữ chữ gốc")


func _test_card() -> void:
	var card := TutorialCard.new()
	card.setup(TUT_DASH)
	TouchControls.force_touch_mode(true)
	_check(card.get_detail().hint == TUT_DASH.touch_hint and not TUT_DASH.touch_hint.is_empty(), "TC07 thẻ Sổ khi cảm ứng dùng gợi ý cảm ứng")
	TouchControls.force_touch_mode(false)
	_check(card.get_detail().hint == TUT_DASH.hint, "TC07 thẻ Sổ khi bàn phím dùng gợi ý gốc")
	card.free()


func _test_modal() -> void:
	var data := TutorialData.new()
	data.id = &"touch_modal_test"
	data.title = "Thử"
	data.summary = "Nhấn [Shift] để lướt"
	data.touch_summary = "Chạm nút Lướt để lướt"
	data.pause_game = true
	TouchControls.force_touch_mode(true)
	var modal: Node = MODAL_SCENE.instantiate()
	add_child(modal)
	modal.call(&"show_tutorial", data)
	var body := modal.get_node(^"%Body") as Label
	_check(body != null and body.text == data.touch_summary, "TC08 bảng dừng game hiện tóm tắt cảm ứng (%s)" % [body.text if body else null])
	get_tree().paused = false
	modal.queue_free()
	TouchControls.force_touch_mode(false)
	await get_tree().process_frame
