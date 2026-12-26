extends PieceAdapter
## Tấm ván bập bênh: hai máy cùng tự nghiêng và trôi, máy kia nắn dần theo chủ phòng.
## Cáo đứng trên ván được gửi theo toạ độ của ván nên không bị trượt ra ngoài khi ván hai máy lệch nhau một chút.

const MAX_AGE := 0.25
const PULL := 0.3
const SNAP_DISTANCE := 2.0

var _raft: SeesawRaft


func fits(candidate: Node3D) -> bool:
	return candidate is SeesawRaft


func _on_attached() -> void:
	_raft = node as SeesawRaft
	_raft.is_follower = not session.is_host()


func has_state() -> bool:
	return true


func write_state(out: StreamPeerBuffer) -> void:
	var tilt := _raft.get_tilt()
	out.put_u8(int(_raft.is_running()))
	out.put_float(_raft.get_moved())
	out.put_half(tilt.x)
	out.put_half(tilt.y)


func read_state(from: StreamPeerBuffer, time: float) -> void:
	var is_running := from.get_u8() != 0
	var moved := from.get_float()
	var tilt := Vector2(from.get_half(), from.get_half())
	var age := clampf((session.host_time() - time) * 0.001, 0.0, MAX_AGE)
	if is_running and not course.foxes[0].is_off_ground() and not course.foxes[1].is_off_ground():
		moved = minf(moved + _raft.speed * age, _raft.travel)
		tilt.x += tilt.y * age
	_raft.align(tilt, moved, is_running, PULL if absf(moved - _raft.get_moved()) < SNAP_DISTANCE else 1.0)


func carries(fox: TwoFox) -> bool:
	return _raft.is_aboard(fox)


func get_carrier_pose() -> Transform3D:
	return _raft.get_board_pose()
