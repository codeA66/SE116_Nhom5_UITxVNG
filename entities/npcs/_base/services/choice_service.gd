class_name ChoiceService
extends NpcService
## Hỏi người chơi muốn làm gì rồi mở service được chọn (vd. Thỏ Ngọc: "Nâng cấp" / "Mang bùa").
## Đặt làm con ĐẦU TIÊN của Npc, các service lựa chọn là anh em phía sau nó. Npc.get_service() lấy service mở được
## đầu tiên: khi chỉ còn dưới min_choices lựa chọn mở được thì service này tự nhường, Npc mở thẳng lựa chọn kế tiếp.
## Thêm lựa chọn mới = thêm service mới (có choice_label) vào ô Choices, không sửa file này.

@export var question: String = "Ngươi cần gì?"
## Các service lựa chọn, theo thứ tự nút
@export var choices: Array[NpcService] = []
## Ít hơn chừng này lựa chọn mở được thì không hỏi
@export_range(1, 8) var min_choices: int = 2
## Nút thoát cuối danh sách; để trống = không có nút (vẫn thoát bằng Esc)
@export var leave_label: String = "Thôi"

var _current: NpcService


func is_available() -> bool:
	return _available_choices().size() >= min_choices


func _on_open() -> void:
	var available := _available_choices()
	var labels := PackedStringArray()
	for service: NpcService in available:
		labels.append(service.choice_label if not service.choice_label.is_empty() else String(service.name))
	if not leave_label.is_empty():
		labels.append(leave_label)
	var choice: int = await npc.ask(question, labels)
	if not is_active():
		return
	if choice == DialogueBox.RESULT_CANCELLED or choice < 0:
		finish(true)
		return
	if choice >= available.size():
		finish()
		return
	_current = available[choice]
	if not _current.keep_dialogue_open:
		npc.close_dialogue()
	_current.closed.connect(_on_choice_closed, CONNECT_ONE_SHOT)
	_current.open(npc, player)


func _on_close() -> void:
	# Bị đóng từ ngoài (NPC bị xoá, đổi khu) khi lựa chọn còn mở: đóng luôn lựa chọn đó
	if _current == null:
		return
	var current := _current
	_current = null
	if current.closed.is_connected(_on_choice_closed):
		current.closed.disconnect(_on_choice_closed)
	current.finish(true)


func _on_choice_closed(cancelled: bool) -> void:
	_current = null
	finish(cancelled)


func _available_choices() -> Array[NpcService]:
	var result: Array[NpcService] = []
	for service: NpcService in choices:
		if service and service != self and service.enabled and service.is_available():
			result.append(service)
	return result
