class_name MemoryPassenger
extends MemoryShade
## Một người chờ thuyền: tự lên chỗ ngồi thì đèn trước chỗ đó sáng. Người có enemy bị gió gọi, tan vào mực thành con quái
## đó; hạ quái thì họ tỉnh lại ngay chỗ quái gục rồi mới lên thuyền.
## Hiệu năng: đi bằng tween theo điểm có sẵn, không có _process, không dò đường.

signal boarded(passenger: MemoryPassenger)

const CONTORTED: Vector3 = Vector3(0.7, 1.4, 0.7)
const COLLAPSED: Vector3 = Vector3(1.4, 0.15, 1.4)

## Con quái người này biến thành; để trống = không bị gọi
@export var enemy: Enemy
@export var seat: Marker3D
@export var lamp: BoatLamp
## Các điểm đi qua trước khi tới chỗ ngồi
@export var route: Array[Marker3D] = []

@export_group("Nhịp")
@export_range(0.2, 40.0, 0.1, "suffix:m/s") var walk_speed: float = 2.6
@export_range(0.0, 3.0, 0.05, "suffix:s") var turn_time: float = 0.45
## Bị gọi: quay về phía cung điện và nguội dần trong bấy lâu
@export_range(0.0, 5.0, 0.05, "suffix:s") var called_time: float = 1.2
## Mực phủ kín rồi thì thân méo dài ra và sụp xuống trong bấy lâu (khớp ShadeTurn.morph_delay)
@export_range(0.05, 3.0, 0.01, "suffix:s") var contort_time: float = 0.4
## Chờ vỏ quái nứt xong rồi linh hồn mới hiện (khớp SpiritRelease.crack_time)
@export_range(0.0, 3.0, 0.01, "suffix:s") var wake_delay: float = 0.42
@export_range(0.05, 3.0, 0.05, "suffix:s") var fade_time: float = 0.7
## Linh hồn vừa được thả nhấc lên khỏi sàn bấy nhiêu mét
@export_range(0.0, 3.0, 0.05, "suffix:m") var rise_height: float = 0.55
## Cúi chào người cứu mình trước khi đi
@export_range(0.0, 60.0, 1.0, "radians_as_degrees") var bow_angle: float = deg_to_rad(24.0)
@export_range(0.0, 3.0, 0.05, "suffix:s") var bow_time: float = 0.35


var _tween: Tween


## Gió gọi: quay về phía toward, mực bò lên tới đỉnh mũ; sau vanish_after giây thì thân méo rồi sụp, khối mực đó thành quái
func answer_call(toward: Vector3, vanish_after: float) -> void:
	_restart_tween()
	var way: Vector3 = toward - global_position
	_tween.tween_property(self, ^"rotation:y", _turned(rotation.y, atan2(way.x, way.z)), called_time)
	_tween.parallel().tween_property(self, ^"called", 1.0, called_time)
	_tween.tween_interval(maxf(vanish_after - called_time, 0.0))
	_tween.tween_property(self, ^"scale", CONTORTED, contort_time * 0.65).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, ^"scale", COLLAPSED, contort_time * 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_callback(hide)


## Được thả tại at (toạ độ thế giới): nhấc lên, cúi chào savior rồi lên thuyền
func wake(at: Vector3, savior: Node3D) -> void:
	_restart_tween()
	global_position = at
	reset_physics_interpolation()
	scale = Vector3.ONE
	called = 0.0
	fade = 1.0
	show()
	var ground: float = position.y
	var way: Vector3 = savior.global_position - at
	_tween.tween_interval(wake_delay)
	_tween.tween_property(self, ^"fade", 0.0, fade_time)
	_tween.parallel().tween_property(self, ^"position:y", ground + rise_height, fade_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(self, ^"rotation:y", _turned(rotation.y, atan2(way.x, way.z)), fade_time)
	_tween.tween_property(self, ^"rotation:x", bow_angle, bow_time).set_trans(Tween.TRANS_SINE)
	_tween.tween_property(self, ^"rotation:x", 0.0, bow_time).set_trans(Tween.TRANS_SINE)
	_tween.parallel().tween_property(self, ^"position:y", ground, bow_time)
	_append_walk(atan2(way.x, way.z))


func board() -> void:
	_restart_tween()
	_append_walk(rotation.y)


## yaw = hướng mặt lúc bắt đầu đi
func _append_walk(yaw: float) -> void:
	var parent: Node3D = get_parent_node_3d()
	var goal: Vector3 = parent.to_local(seat.global_position)
	var at: Vector3 = position
	var stops: Array[Vector3] = []
	for marker: Marker3D in route:
		stops.append(parent.to_local(marker.global_position))
	stops.append(goal)
	_tween.tween_property(self, ^"drift", 1.0, turn_time * 0.5)
	for stop: Vector3 in stops:
		# Quái gục ở quá điểm này rồi thì khỏi quay lại
		if stop != goal and at.distance_to(goal) <= stop.distance_to(goal):
			continue
		var way: Vector3 = stop - at
		yaw = _turned(yaw, atan2(way.x, way.z))
		_tween.tween_property(self, ^"position", stop, maxf(way.length() / walk_speed, 0.01))
		_tween.parallel().tween_property(self, ^"rotation:y", yaw, turn_time)
		at = stop
	_tween.tween_property(self, ^"rotation:y", _turned(yaw, seat.rotation.y), turn_time)
	_tween.parallel().tween_property(self, ^"drift", 0.0, turn_time)
	_tween.tween_callback(_sit)


func _sit() -> void:
	if lamp != null:
		lamp.lit = true
	boarded.emit(self)


func _restart_tween() -> void:
	if _tween:
		_tween.kill()
	# Nhịp vật lý: node nội suy vật lý mà dời theo khung hình thì bị giật
	_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)


## Góc đích quay theo chiều ngắn nhất
func _turned(from: float, to: float) -> float:
	return from + angle_difference(from, to)
