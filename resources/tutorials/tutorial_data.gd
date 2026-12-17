class_name TutorialData
extends Resource
## Dữ liệu bài hướng dẫn: hiển thị ở cửa sổ Popup khi nhận lần đầu và lưu vào trang Hướng dẫn (màn Tab / phím H).
## Thêm hướng dẫn mới = tạo file .tres gán vào TutorialCatalog, không sửa code.

@export var id: StringName
@export var title: String = ""
@export var category: String = "Cơ bản"
@export var icon: Texture2D
@export var art_texture: Texture2D
@export var art_ability: AbilityData
## Danh sách các action trong InputMap để đọc phím động ({key1}, {key2}, {key3}...)
@export var input_actions: Array[StringName] = []
## Action đơn lẻ (dành cho bài chỉ có 1 phím hoặc tương thích ngược)
@export var input_action: StringName = &""
## Mẫu câu hướng dẫn chứa token {key}, {key1}, {key2}... hoặc {action:name}
@export var prompt_template: String = ""
## Tóm tắt ngắn gọn dùng cho Popup nổi 1 lần trên màn hình
@export_multiline var summary: String = ""
## Tóm tắt khi chơi cảm ứng (trống = dùng summary). Viết khi summary nhắc phím / chuột
@export_multiline var touch_summary: String = ""
## Nội dung chi tiết các phần: mảng Dictionary [{"heading": "...", "text": "...", "warning": bool}].
## Thêm khoá "touch_text" khi "text" nhắc phím / chuột: chơi cảm ứng thì hiện câu đó thay cho "text"
@export var sections: Array[Dictionary] = []
## Gợi ý phím tắt ở cuối bảng (ví dụ: "[W, A, S, D] Di chuyển")
@export var hint: String = ""
## Gợi ý cuối bảng khi chơi cảm ứng (trống = dùng hint)
@export var touch_hint: String = ""
## Câu ghi chú / mẹo nhỏ ở đáy bảng
@export_multiline var lore: String = ""
## Thứ tự sắp xếp hiển thị
@export var order: int = 0

@export_group("Gợi ý trong lúc chơi")
@export var wait_for_action: bool = false
@export var completion_state: StringName
@export var complete_on_bow_shot: bool = false
@export var completion_skill: StringName
@export var show_after_acquire: bool = false
## Gợi ý giữ trên màn hình (cần wait_for_action) cho tới khi người chơi đeo bùa có id này
@export var completion_charm: StringName

@export_group("Màn hướng dẫn")
## Bật: hiện ở giữa màn hình, dừng game tới khi người chơi bấm OK (TutorialModal) thay vì gợi ý nhỏ ở góc
@export var pause_game: bool = false
## Khác rỗng: lúc hiện bài thì làm tối màn hình, chỉ chừa phần HUD này (khoá trong TutorialPopup.focus_targets,
## vd. &"health", &"energy")
@export var hud_focus: StringName = &""


## Tóm tắt theo chế độ đang chơi (touch = cảm ứng)
func get_summary(touch: bool = false) -> String:
	return touch_summary if touch and not touch_summary.is_empty() else summary


## Tạo DetailEntry để đổ sang DetailPanel của màn Tab; touch = chơi cảm ứng thì lấy câu riêng cho cảm ứng
func create_detail_entry(touch: bool = false) -> DetailEntry:
	var entry := DetailEntry.new()
	entry.title = title
	entry.subtitle = tr(category).to_upper()
	entry.art_ability = art_ability
	entry.art_texture = art_texture if art_texture else icon
	entry.sections = sections.duplicate(true)
	if touch:
		for section: Dictionary in entry.sections:
			if section.has("touch_text"):
				section["text"] = section["touch_text"]
	entry.lore = lore
	entry.hint = touch_hint if touch and not touch_hint.is_empty() else hint
	return entry


## Lấy danh sách đầy đủ tất cả actions được gán
func get_all_actions() -> Array[StringName]:
	var result: Array[StringName] = input_actions.duplicate()
	if not input_action.is_empty() and not result.has(input_action):
		result.insert(0, input_action)
	return result


## Lấy tên phím theo thứ tự (index bắt đầu từ 0)
func get_key_at(index: int) -> String:
	var actions := get_all_actions()
	if index >= 0 and index < actions.size():
		return get_action_key_name(actions[index])
	return ""


## Lấy tên phím đầu tiên (tương thích hàm cũ)
func get_key_display_name() -> String:
	return get_key_at(0)


## Hàm tiện ích đọc tên phím / nút hiển thị từ bất kỳ action nào trong InputMap
static func get_action_key_name(action: StringName) -> String:
	if action.is_empty() or not InputMap.has_action(action):
		return ""
	if GamepadControls.is_gamepad_mode():
		var joy := Settings.get_primary_gamepad_event(action)
		if joy != null:
			return Settings.describe_event(joy)
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey:
			var key := event as InputEventKey
			var code := key.physical_keycode if key.physical_keycode != 0 else key.keycode
			return OS.get_keycode_string(code)
		elif event is InputEventMouseButton:
			var mouse := event as InputEventMouseButton
			match mouse.button_index:
				MOUSE_BUTTON_LEFT:
					return "LMB"
				MOUSE_BUTTON_RIGHT:
					return "RMB"
				MOUSE_BUTTON_MIDDLE:
					return "MMB"
	return ""
