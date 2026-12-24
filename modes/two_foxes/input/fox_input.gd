class_name FoxInput
extends Node
## Nguồn điều khiển một con cáo. Cáo chỉ hỏi lớp này, không biết lệnh tới từ bàn phím, máy khác hay kịch bản thử.
## Thêm nguồn mới (mạng, bot) = thêm lớp con, không sửa cáo.

enum Command { BRACE, SKILL, ROLL }

## Bấm sớm bấy nhiêu giây vẫn được tính (đang lăn mà bấm chém thì lăn xong chém ngay)
@export var buffer_time: float = 0.2

var _buffers: Dictionary[Command, float] = {Command.BRACE: 0.0, Command.SKILL: 0.0, Command.ROLL: 0.0}


## Cáo gọi mỗi khung vật lý, trước khi state chạy
func tick(delta: float) -> void:
	for button: Command in _buffers:
		_buffers[button] = buffer_time if _is_just_pressed(button) else maxf(_buffers[button] - delta, 0.0)


## Hướng đi: x = phải, y = xuống màn hình. Độ dài <= 1
func get_move() -> Vector2:
	return Vector2.ZERO


## Hướng ngắm trên mặt đất (chuột). ZERO = nguồn này không ngắm, cáo tự lấy hướng đi hoặc hướng đang nhìn
func get_aim_direction() -> Vector3:
	return Vector3.ZERO


func is_held(_button: Command) -> bool:
	return false


## Có lệnh đang chờ thì nhận và xoá luôn, để một lần bấm không ra hai đòn
func consume(button: Command) -> bool:
	if _buffers[button] <= 0.0:
		return false
	_buffers[button] = 0.0
	return true


func clear() -> void:
	for button: Command in _buffers:
		_buffers[button] = 0.0


## Tên phím để hiện lên màn hình; rỗng = nguồn này không có phím
func get_key_label(_button: Command) -> String:
	return ""


func _is_just_pressed(_button: Command) -> bool:
	return false
