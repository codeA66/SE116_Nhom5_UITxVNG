class_name SmithSoul
extends MemoryShade
## Linh hồn một thợ rèn bị kẹt trong xương và lửa: hiện ra đen như muội than (called = 1), nhận mồi lửa thì ấm lại.
## Cảnh nào cần gì thì gọi hàm ở đây, node này không biết về cảnh.

@export_range(0.05, 5.0, 0.05, "suffix:s") var rise_time: float = 0.7
@export_range(0.05, 5.0, 0.05, "suffix:s") var warm_time: float = 0.8
@export var heart_offset: Vector3 = Vector3(0.0, 0.95, 0.4)
@export_group("Lùi lại")
@export_range(0.0, 5.0, 0.05, "suffix:m") var shrink_distance: float = 0.9
@export_range(0.0, 60.0, 1.0, "radians_as_degrees") var shrink_lean: float = deg_to_rad(14.0)
@export_range(0.05, 3.0, 0.05, "suffix:s") var shrink_time: float = 0.45
@export_group("Ra đi")
@export_range(0.05, 5.0, 0.05, "suffix:s") var leave_time: float = 1.5
@export_range(0.0, 10.0, 0.1, "suffix:m") var leave_height: float = 2.6


## Hiện ra tại chỗ, mặt nhìn về toward (toạ độ thế giới)
func rise(toward: Vector3) -> void:
	_restart_tween()
	var way: Vector3 = get_parent_node_3d().to_local(toward) - position
	rotation = Vector3(0.0, atan2(way.x, way.z), 0.0)
	called = 1.0
	fade = 1.0
	show()
	_tween.tween_property(self, ^"fade", 0.0, rise_time)


## Ngực người thợ (toạ độ thế giới): nơi mồi lửa bay vào
func heart() -> Vector3:
	return to_global(heart_offset)


## Mồi lửa đã vào ngực: muội than rút đi, còn lại một người
func warm() -> void:
	_restart_tween()
	_tween.tween_property(self, ^"called", 0.0, warm_time).set_trans(Tween.TRANS_SINE)


## Lửa rời khỏi người: nguội lại thành than
func cool(time: float) -> void:
	_restart_tween()
	_tween.tween_property(self, ^"called", 1.0, time).set_trans(Tween.TRANS_SINE)


## Chìm xuống đất, chỉ còn bàn tay với lên
func sink(depth: float, time: float) -> void:
	_restart_tween()
	_tween.tween_property(self, ^"position:y", position.y - depth, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_callback(hide)


## Không dám nhận: lùi khỏi thứ đang tới, người ngả ra sau
func shrink_from(point: Vector3) -> void:
	_restart_tween()
	var away: Vector3 = position - get_parent_node_3d().to_local(point)
	away.y = 0.0
	_tween.set_parallel()
	_tween.tween_property(self, ^"position", position + away.normalized() * shrink_distance, shrink_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, ^"rotation:x", -shrink_lean, shrink_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## Bước tới point (toạ độ thế giới), người thẳng lại
func step_to(point: Vector3, time: float) -> Tween:
	_restart_tween()
	_tween.set_parallel()
	_tween.tween_property(self, ^"global_position", point, time).set_trans(Tween.TRANS_SINE)
	_tween.tween_property(self, ^"rotation:x", 0.0, time).set_trans(Tween.TRANS_SINE)
	return _tween


## Nhẹ bẫng bay lên rồi tan
func depart() -> void:
	_restart_tween()
	_tween.set_parallel()
	_tween.tween_property(self, ^"position:y", position.y + leave_height, leave_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_property(self, ^"fade", 1.0, leave_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.chain().tween_callback(hide)
