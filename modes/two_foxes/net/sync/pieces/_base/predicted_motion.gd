class_name PredictedMotion
extends RefCounted
## Đường đi của một món đồ do máy kia tính: đoán tới lúc này theo vận tốc, chỗ đoán sai thì nắn dần về.

## Mạng quá tệ thì đoán xa tới đây thôi (ms)
const MAX_AHEAD := 250.0
const CORRECTION_RATE := 11.0
const SNAP_DISTANCE := 5.0

var velocity: Vector3 = Vector3.ZERO

var _position: Vector3
var _time: float = -1.0
var _error: Vector3 = Vector3.ZERO


func has_data() -> bool:
	return _time >= 0.0


## Lần tới nhảy thẳng tới chỗ mới
func forget() -> void:
	_time = -1.0
	_error = Vector3.ZERO


## shown: chỗ đang hiện trên máy này
func push(time: float, position: Vector3, p_velocity: Vector3, now: float, shown: Vector3) -> void:
	var is_first := not has_data()
	_time = time
	_position = position
	velocity = p_velocity
	_error = Vector3.ZERO if is_first else shown - _guess(now)
	if _error.length() > SNAP_DISTANCE:
		_error = Vector3.ZERO


func advance(now: float, delta: float) -> Vector3:
	_error *= exp(-CORRECTION_RATE * delta)
	return _guess(now) + _error


func _guess(now: float) -> Vector3:
	return _position + velocity * clampf(now - _time, 0.0, MAX_AHEAD) * 0.001
