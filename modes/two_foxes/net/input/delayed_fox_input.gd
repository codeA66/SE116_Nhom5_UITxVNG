class_name DelayedFoxInput
extends FoxInput
## Đọc một nguồn điều khiển khác rồi trả lại trễ đi: giả lập người chơi ở máy bên kia đường truyền.
## Cáo không biết mình đang bị trễ, nên thử được mọi phòng mà không phải sửa gì.

## Đủ cho 1 giây ở 60 khung vật lý
const CAPACITY := 64

@export var source: FoxInput
@export_range(0.0, 1000.0, 1.0, "suffix:ms") var delay_ms: float = 0.0

var _moves: PackedVector2Array = []
## Bit thứ n = lệnh n đang giữ / vừa bấm
var _held: PackedInt32Array = []
var _pressed: PackedInt32Array = []
var _write: int = 0
var _read: int = 0


func _init() -> void:
	_moves.resize(CAPACITY)
	_held.resize(CAPACITY)
	_pressed.resize(CAPACITY)


func tick(delta: float) -> void:
	source.tick(delta)
	_write = (_write + 1) % CAPACITY
	_moves[_write] = source.get_move()
	var held := 0
	var pressed := 0
	for command: Command in _buffers:
		if source.is_held(command):
			held |= 1 << command
		if source.consume(command):
			pressed |= 1 << command
	_held[_write] = held
	_pressed[_write] = pressed
	_read = posmod(_write - get_delay_ticks(delta), CAPACITY)
	super(delta)


func get_delay_ticks(delta: float) -> int:
	return clampi(roundi(delay_ms * 0.001 / delta), 0, CAPACITY - 1)


## Đổi mức trễ giữa chừng: bỏ phím đang đi trên đường để không bấm lại hai lần
func set_delay(milliseconds: float) -> void:
	delay_ms = milliseconds
	clear()


func get_move() -> Vector2:
	return _moves[_read]


func is_held(button: Command) -> bool:
	return (_held[_read] & (1 << button)) != 0


func clear() -> void:
	super()
	source.clear()
	_moves.fill(Vector2.ZERO)
	_held.fill(0)
	_pressed.fill(0)


func get_key_label(button: Command) -> String:
	return source.get_key_label(button)


func _is_just_pressed(button: Command) -> bool:
	return (_pressed[_read] & (1 << button)) != 0
