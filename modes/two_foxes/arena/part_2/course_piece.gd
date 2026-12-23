class_name CoursePiece
extends Node3D
## Lớp gốc cho món đồ của một phòng: tự nhận màn chơi, chỉ chạy _physics_process khi phòng của nó đang được chơi.
## Thêm món mới = kế thừa lớp này, không phải sửa TwoFoxesCourse.

var course: TwoFoxesCourse


## Màn chơi gọi một lần khi mở
func setup_course(p_course: TwoFoxesCourse) -> void:
	course = p_course
	course.section_changed.connect(_on_section_changed)
	set_physics_process(false)
	_on_setup()


## Lớp con ghi đè để nối signal với cáo, dây...
func _on_setup() -> void:
	pass


func _on_section_changed(section: CourseSection) -> void:
	set_physics_process(section == owner)
