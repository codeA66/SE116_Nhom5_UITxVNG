class_name CourseTrigger
extends Node3D
## Lớp gốc cho thứ phải làm xong mới mở đường (hai bệ, ổ cầu, bầy bọ). Cầu nối thẳng tới một trigger qua @export.

signal solved

var is_solved: bool = false


func solve() -> void:
	if is_solved:
		return
	is_solved = true
	solved.emit()


## Hai cáo vừa hồi sinh ở phòng này
func on_section_reset() -> void:
	pass
