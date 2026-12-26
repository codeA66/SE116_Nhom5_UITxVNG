class_name MemoryShade
extends MeshInstance3D
## Linh hồn một người xưa: thân (mesh này) và quầng sáng. Dáng chọn bằng mesh; mọi linh hồn dùng chung hai material,
## khác nhau qua instance uniform.
## Biết đi, quay mặt, cúi người (walk_to, face, bow): mỗi việc trả về tween để người gọi chờ xong rồi diễn tiếp. Việc sau
## cắt ngang việc trước. Hiệu năng: tween theo điểm có sẵn, không có _process, không dò đường.

const CALLED: StringName = &"called"
const FADE: StringName = &"fade"
const DRIFT: StringName = &"drift"
const PHASE: StringName = &"phase"

## 0 = còn tỉnh, sáng ấm; 1 = mực đã bò lên tới đỉnh mũ
@export_range(0.0, 1.0, 0.01) var called: float = 0.0:
	set(value):
		called = value
		_share(CALLED, value)
## 0 = nguyên dáng, 1 = tan hết
@export_range(0.0, 1.0, 0.01) var fade: float = 0.0:
	set(value):
		fade = value
		_share(FADE, value)
## 1 = đang đi, gấu áo kéo lê phía sau
@export_range(0.0, 1.0, 0.01) var drift: float = 0.0:
	set(value):
		drift = value
		set_instance_shader_parameter(DRIFT, value)

@export_group("Cử động")
@export_range(0.2, 40.0, 0.1, "suffix:m/s") var walk_speed: float = 2.6
@export_range(0.0, 3.0, 0.05, "suffix:s") var turn_time: float = 0.45

var _tween: Tween

@onready var _halo: MeshInstance3D = $Halo


func _ready() -> void:
	# Quầng cao theo dáng: trẻ con thấp hơn thì quầng cũng thấp
	_halo.position.y = get_aabb().get_center().y
	_share(CALLED, called)
	_share(FADE, fade)
	# Lệch nhịp theo chỗ đứng để cả nhóm không nhún cùng lúc
	_share(PHASE, fposmod(position.x * 1.7 + position.z * 2.3, TAU))


## Đi qua lần lượt từng điểm (toạ độ thế giới), mặt nhìn theo hướng đi
func walk_to(points: Array[Vector3]) -> Tween:
	_restart_tween()
	_tween.tween_property(self, ^"drift", 1.0, turn_time * 0.5)
	_append_steps(points, rotation.y)
	_tween.tween_property(self, ^"drift", 0.0, turn_time)
	return _tween


## Quay mặt về phía một điểm (toạ độ thế giới)
func face(point: Vector3) -> Tween:
	_restart_tween()
	var way: Vector3 = get_parent_node_3d().to_local(point) - position
	_tween.tween_property(self, ^"rotation:y", _turned(rotation.y, atan2(way.x, way.z)), turn_time).set_trans(Tween.TRANS_SINE)
	_settle()
	return _tween


## Cúi xuống, giữ nguyên hold giây rồi đứng lên
func bow(angle: float, time: float, hold: float = 0.0) -> Tween:
	_restart_tween()
	_tween.tween_property(self, ^"rotation:x", angle, time).set_trans(Tween.TRANS_SINE)
	_settle()
	_tween.tween_interval(hold)
	_tween.tween_property(self, ^"rotation:x", 0.0, time).set_trans(Tween.TRANS_SINE)
	return _tween


## Nối thêm các chặng đi vào _tween; yaw = hướng mặt lúc bắt đầu, trả về hướng mặt lúc tới nơi
func _append_steps(points: Array[Vector3], yaw: float) -> float:
	var parent: Node3D = get_parent_node_3d()
	var at: Vector3 = position
	for point: Vector3 in points:
		var stop: Vector3 = parent.to_local(point)
		var way: Vector3 = stop - at
		if not Vector2(way.x, way.z).is_zero_approx():
			yaw = _turned(yaw, atan2(way.x, way.z))
		_tween.tween_property(self, ^"position", stop, maxf(way.length() / walk_speed, 0.01))
		_tween.parallel().tween_property(self, ^"rotation:y", yaw, turn_time)
		at = stop
	return yaw


## Vừa đi vừa bị gọi làm việc khác thì gấu áo phải rũ xuống, không kéo lê mãi
func _settle() -> void:
	_tween.parallel().tween_property(self, ^"drift", 0.0, turn_time)


func _restart_tween() -> void:
	if _tween:
		_tween.kill()
	# Nhịp vật lý: node nội suy vật lý mà dời theo khung hình thì bị giật
	_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)


## Góc đích quay theo chiều ngắn nhất
func _turned(from: float, to: float) -> float:
	return from + angle_difference(from, to)


func _share(parameter: StringName, value: float) -> void:
	set_instance_shader_parameter(parameter, value)
	if _halo != null:
		_halo.set_instance_shader_parameter(parameter, value)
