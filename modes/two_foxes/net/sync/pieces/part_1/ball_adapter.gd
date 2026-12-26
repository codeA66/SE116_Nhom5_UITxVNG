extends PieceAdapter
## Quả chuông gió: hai máy cùng tự lăn (dây và gió của mình đẩy là thấy lăn ngay), máy kia nắn dần theo chủ phòng.

const MAX_AGE := 0.25
const CORRECTION_RATE := 5.0
const VELOCITY_PULL := 0.35
const SNAP_DISTANCE := 3.0

var _egg: WindEgg
var _error: Vector3 = Vector3.ZERO


func fits(candidate: Node3D) -> bool:
	return candidate is WindEgg


func _on_attached() -> void:
	_egg = node as WindEgg
	_egg.is_follower = not session.is_host()


func has_state() -> bool:
	return true


func write_state(out: StreamPeerBuffer) -> void:
	put_vector(out, _egg.global_position)
	put_vector(out, _egg.velocity)


func read_state(from: StreamPeerBuffer, time: float) -> void:
	var position := get_vector(from)
	var velocity := get_vector(from)
	if _egg.is_held():
		return
	var age := clampf((session.host_time() - time) * 0.001, 0.0, MAX_AGE)
	_error = position + Vector3(velocity.x, 0.0, velocity.z) * age - _egg.global_position
	_egg.velocity = _egg.velocity.lerp(velocity, VELOCITY_PULL)
	if _error.length() > SNAP_DISTANCE:
		_egg.global_position = position
		_egg.velocity = velocity
		_egg.reset_physics_interpolation()
		_error = Vector3.ZERO


func follow(delta: float) -> void:
	if _egg.is_held():
		return
	var step := _error * (1.0 - exp(-CORRECTION_RATE * delta))
	_egg.global_position += step
	_error -= step


func restart() -> void:
	_error = Vector3.ZERO
