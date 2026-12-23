class_name SharedCamera
extends Node3D
## Một camera cho cả hai: bám điểm giữa, nhìn trước về phía đang đi. Dây ngắn nên hai cáo luôn nằm trong khung.

@export var foxes: Array[TwoFox] = []
@export var follow_speed: float = 5.5
## Luôn nhìn lệch về phía đích để thấy chỗ sắp tới
@export var forward_bias: Vector3 = Vector3(0.0, 0.0, -2.2)
@export var lookahead: float = 1.8
@export var lookahead_full_speed: float = 6.0
@export var lookahead_response: float = 2.5

var _ahead: Vector3 = Vector3.ZERO
## Cáo rơi xuống mây thì camera không lao theo
var _floor_y: float = 0.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	snap()


func _process(delta: float) -> void:
	var motion := Vector3.ZERO
	for fox: TwoFox in foxes:
		motion += fox.velocity / foxes.size()
	motion.y = 0.0
	var wanted := (motion / lookahead_full_speed).limit_length(1.0) * lookahead
	_ahead = _ahead.lerp(wanted, 1.0 - exp(-lookahead_response * delta))
	global_position = global_position.lerp(_middle() + forward_bias + _ahead, 1.0 - exp(-follow_speed * delta))


func snap() -> void:
	_ahead = Vector3.ZERO
	global_position = _middle() + forward_bias


func _middle() -> Vector3:
	var sum := Vector3.ZERO
	for fox: TwoFox in foxes:
		sum += fox.get_global_transform_interpolated().origin / foxes.size()
	sum.y = _floor_y
	return sum
