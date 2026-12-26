class_name PieceAdapter
extends RefCounted
## Cầu nối giữa một món đồ trong màn và phần mạng. Món đồ không biết gì về mạng.
## Chủ phòng tính món đồ rồi gửi trạng thái đều nhịp, máy kia hiện lại; việc xảy ra một lần thì gửi bằng event.
## Món mới = thêm một lớp con và một dòng trong PieceSync.ADAPTERS.

## Việc vừa xảy ra ở máy này, cần báo sang máy kia
@warning_ignore("unused_signal")
signal event_raised(data: PackedByteArray)

var node: Node3D
var course: TwoFoxesCourse
var session: NetSession


## Lớp này lo loại món đồ nào
func fits(_candidate: Node3D) -> bool:
	return false


func attach(p_node: Node3D, p_course: TwoFoxesCourse, p_session: NetSession) -> void:
	node = p_node
	course = p_course
	session = p_session
	_on_attached()


## Lớp con ghi đè: nối signal, tắt phần tự tính ở máy không làm chủ phòng
func _on_attached() -> void:
	pass


## Có trạng thái phải gửi đều nhịp không
func has_state() -> bool:
	return false


## Chủ phòng ghi. read_state phải đọc đúng bấy nhiêu byte
func write_state(_out: StreamPeerBuffer) -> void:
	pass


## time: đồng hồ chung lúc chủ phòng ghi
func read_state(_from: StreamPeerBuffer, _time: float) -> void:
	pass


## Hai cáo vừa về đầu phòng
func restart() -> void:
	pass


## Mỗi khung vật lý ở máy không làm chủ phòng
func follow(_delta: float) -> void:
	pass


func receive(_data: PackedByteArray) -> void:
	pass


## Món đồ đang chở con cáo này đi theo
func carries(_fox: TwoFox) -> bool:
	return false


func get_carrier_pose() -> Transform3D:
	return Transform3D.IDENTITY


static func put_vector(out: StreamPeerBuffer, value: Vector3) -> void:
	for axis in 3:
		out.put_float(value[axis])


static func get_vector(from: StreamPeerBuffer) -> Vector3:
	return Vector3(from.get_float(), from.get_float(), from.get_float())
