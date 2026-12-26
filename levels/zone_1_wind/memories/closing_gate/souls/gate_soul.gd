class_name GateSoul
extends MemoryPassenger
## Một người chạy trốn tiếng gọi: chạy từ cầu tới trước cổng (seat), khe đủ rộng thì lọt vào, về chỗ của mình trong sân
## và thắp đèn. Đứng chờ ngoài cổng thì mực bò dần lên người. Người đã vào có thể trở ra ghé vai giữ cánh cổng.
## Mỗi việc cắt ngang việc trước (tween của MemoryShade); cảnh ClosingGate quyết định lúc nào làm việc gì.

## Đã vào tới nơi, đèn đã sáng
signal saved(soul: GateSoul)
## Đã ghé vai vào cánh cổng
signal braced

## Chỗ đứng trong sân và đèn của người này
@export var stand: Marker3D
@export var stand_lamp: BoatLamp
## Chỗ đứng khi trở ra giữ cổng, là con của cánh cổng; để trống = người này không trở ra
@export var brace_spot: Marker3D
## Với người bị gọi: chạy tới đây thì hoá quái (trùng chỗ quái hiện ra)
@export var caught_at: Marker3D

@export_group("Trước cổng")
@export_range(0.5, 40.0, 0.1, "suffix:m/s") var run_speed: float = 5.6
## Mực bò lên tới mức này khi phải chờ quá lâu
@export_range(0.0, 1.0, 0.01) var strain: float = 0.75
@export_range(0.1, 30.0, 0.1, "suffix:s") var strain_time: float = 7.0
@export_range(0.05, 3.0, 0.05, "suffix:s") var relief_time: float = 0.3
## Ghé vai đẩy: người ngả về phía cánh cổng
@export_range(0.0, 60.0, 1.0, "radians_as_degrees") var lean_angle: float = deg_to_rad(22.0)

var _home: Node3D
var _ink: Tween


## Chạy tới trước cổng rồi báo boarded. Dừng ở caught_at nếu là người bị gọi
func run_in() -> void:
	fade = 1.0
	show()
	create_tween().tween_property(self, ^"fade", 0.0, relief_time)
	walk_speed = run_speed
	if caught_at == null:
		board()
		return
	var points: Array[Vector3] = []
	for marker: Marker3D in route:
		points.append(marker.global_position)
	points.append(caught_at.global_position)
	walk_to(points)


func wait_outside() -> void:
	_tint(strain, strain_time)


func go_in(threshold: Vector3) -> void:
	_tint(0.0, relief_time)
	walk_speed = run_speed
	await walk_to([threshold, stand.global_position]).finished
	await face(threshold).finished
	stand_lamp.lit = true
	saved.emit(self)


## Trở ra qua khe cổng, ghé vai vào cánh cổng; từ đó đi theo cánh
func brace(threshold: Vector3) -> void:
	walk_speed = run_speed
	await walk_to([threshold, brace_spot.global_position]).finished
	_home = get_parent_node_3d()
	reparent(brace_spot)
	_restart_tween()
	_tween.tween_property(self, ^"transform", Transform3D(Basis(Vector3.RIGHT, lean_angle), Vector3.ZERO), turn_time)
	await _tween.finished
	braced.emit()


## Buông cánh cổng, quay vào chỗ của mình
func let_go(threshold: Vector3) -> void:
	if _home != null:
		reparent(_home)
		rotation = Vector3(0.0, rotation.y, 0.0)
		_home = null
	await walk_to([threshold, stand.global_position]).finished
	face(threshold)


func _tint(value: float, time: float) -> void:
	if _ink:
		_ink.kill()
	_ink = create_tween()
	_ink.tween_property(self, ^"called", value, time)
