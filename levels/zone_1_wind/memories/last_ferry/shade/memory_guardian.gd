class_name MemoryGuardian
extends MemoryShade
## Người thứ sáu, người lớn của đứa trẻ trên thuyền. Đưa nó ra thuyền, cúi xuống bên nó, đợi nó ngồi yên rồi quay vào gọi
## những người còn lại, và không bao giờ trở ra: họ cũng bị gió gọi vào cung điện. Kể bằng cử chỉ, không có chữ.
## Mỗi hàm là một đoạn diễn nối bằng await trên tween của chính node: gỡ cảnh giữa chừng thì tween chết theo, không chạy sót.

signal reached_post
## Đã đi khuất sau cổng
signal gone_in

@export_group("Đưa con ra thuyền")
@export var child: MemoryPassenger
@export var child_stop: Marker3D
@export var own_stop: Marker3D
## Đợi người chơi nhìn thấy cảnh rồi hai người mới đi
@export_range(0.0, 5.0, 0.05, "suffix:s") var start_delay: float = 1.3
## Cúi xuống ngang tầm đứa trẻ
@export_range(0.0, 90.0, 1.0, "radians_as_degrees") var stoop_angle: float = deg_to_rad(30.0)
@export_range(0.05, 3.0, 0.05, "suffix:s") var stoop_time: float = 0.55
@export_range(0.0, 5.0, 0.05, "suffix:s") var stoop_hold: float = 0.9
## Đường quay vào sân; điểm cuối là chỗ đứng chờ dưới chân bậc thềm
@export var way_back: Array[Marker3D] = []

@export_group("Bị gọi đi")
## Lên bậc thềm; điểm cuối là ngưỡng cổng
@export var way_up: Array[Marker3D] = []
## Chỗ khuất sau cổng
@export var inside: Marker3D
## Nơi họ ngoái nhìn lại lần cuối
@export var look_back: Marker3D
@export_range(0.2, 10.0, 0.1, "suffix:m/s") var called_speed: float = 1.7
## Mực rút xuống còn chừng này trong thoáng tỉnh lại
@export_range(0.0, 1.0, 0.01) var remember: float = 0.12
@export_range(0.05, 5.0, 0.05, "suffix:s") var remember_time: float = 0.8
@export_range(0.0, 5.0, 0.05, "suffix:s") var look_back_time: float = 1.1
@export_range(0.05, 5.0, 0.05, "suffix:s") var forget_time: float = 0.6

var _at_post: bool = false


func see_off() -> void:
	await _pause(start_delay)
	child.walk_to([child_stop.global_position])
	await walk_to([own_stop.global_position]).finished
	child.face(global_position)
	await face(child.global_position).finished
	await bow(stoop_angle, stoop_time, stoop_hold).finished
	child.board()
	await child.boarded
	await walk_to(_points(way_back)).finished
	_at_post = true
	reached_post.emit()


func is_at_post() -> bool:
	return _at_post


## Đi theo tiếng gió: lên thềm, tới ngưỡng cổng thì nhớ ra, ngoái lại, rồi lại bị gọi
func answer_call() -> void:
	if not _at_post:
		await reached_post
	walk_speed = called_speed
	await walk_to(_points(way_up)).finished
	_ink(remember, remember_time)
	await face(look_back.global_position).finished
	await _pause(remember_time)
	await bow(stoop_angle * 0.5, stoop_time, look_back_time).finished
	_ink(1.0, forget_time)
	await face(inside.global_position).finished
	await walk_to([inside.global_position]).finished
	hide()
	gone_in.emit()


func _ink(value: float, time: float) -> void:
	create_tween().tween_property(self, ^"called", value, time).set_trans(Tween.TRANS_SINE)


## Chờ bằng tween của chính node thay vì timer của cây: node bị gỡ thì khỏi chạy tiếp
func _pause(time: float) -> void:
	_restart_tween()
	_tween.tween_interval(time)
	await _tween.finished


func _points(markers: Array[Marker3D]) -> Array[Vector3]:
	var points: Array[Vector3] = []
	for marker: Marker3D in markers:
		points.append(marker.global_position)
	return points
