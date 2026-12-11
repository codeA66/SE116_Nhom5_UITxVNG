extends DevCheat
## Giả lập cảm ứng: chuột thành ngón tay và giữ UI cảm ứng luôn hiện, để xem / thử điều khiển điện thoại ngay trong
## editor. Chỉ đổi lúc chạy, không sửa project.godot. Chuột chỉ là một ngón: không giữ cần và bấm nút cùng lúc được.

var _was_emulating: bool = false


func _init() -> void:
	title = "Giả lập cảm ứng"
	group = "5. Giao diện"
	kind = Kind.TOGGLE
	order = 0
	# Chỉ đổi cách điều khiển, không ảnh hưởng tiến trình nên vẫn cho lưu
	blocks_saving = false


func apply(_console: DevConsole) -> void:
	_was_emulating = Input.emulate_touch_from_mouse
	Input.emulate_touch_from_mouse = true
	TouchControls.force_touch_mode(true)


func remove(_console: DevConsole) -> void:
	Input.emulate_touch_from_mouse = _was_emulating
	TouchControls.force_touch_mode(false)
