class_name SeesawRaft
extends CoursePiece
## Tấm ván trôi qua vực, nghiêng theo sức nặng hai bên. Đứng đủ hai bên thì mới chạy.
## Một đứa rớt mà đứa kia không ghì thì đầu ván bật lên, hất tung đứa còn lại.

@export var half_width: float = 4.5
@export var half_depth: float = 1.6
## Quãng đường trôi theo trục -Z của món này (m)
@export var travel: float = 32.8
@export var speed: float = 1.9
## Đứng xa giữa ván hơn chừng này mới tính là đã vào bên
@export var side_start: float = 1.2

@export_group("Tilt")
## Gia tốc nghiêng cho mỗi mét lệch (rad/s²)
@export var load_gain: float = 0.42
@export var spring: float = 2.4
@export var damping: float = 1.7
@export_range(0.0, 60.0) var max_angle: float = 32.0
@export_range(0.0, 30.0) var grip_angle: float = 4.0
## Tốc độ trượt khi ván dựng đứng; nghiêng ít thì trượt chậm theo sin
@export var slide_speed: float = 13.0
## Tốc độ ván tự cân lại khi có người rớt hoặc khi cập bờ (rad/s)
@export var level_speed: float = 1.5

@export_group("Catapult")
@export var fling_up: float = 12.0
@export var fling_inward: float = 2.5

var _angle: float = 0.0
var _rate: float = 0.0
var _moved: float = 0.0
var _running: bool = false
var _aboard: Dictionary[TwoFox, bool] = {}

@onready var _board: AnimatableBody3D = $Board
@onready var _rings: Node3D = $Board/Rings


func _ready() -> void:
	# Sau khi dây đặt lại lực kéo, trước khi cáo di chuyển
	process_physics_priority = -5


func on_section_reset() -> void:
	_angle = 0.0
	_rate = 0.0
	_moved = 0.0
	_running = false
	_aboard.clear()
	_rings.visible = true
	_apply_pose()
	_board.reset_physics_interpolation()


func is_aboard(fox: TwoFox) -> bool:
	return _aboard.get(fox, false)


func is_running() -> bool:
	return _running


func get_board_pose() -> Transform3D:
	return _get_pose()


func get_tilt() -> Vector2:
	return Vector2(_angle, _rate)


func get_moved() -> float:
	return _moved


## Ván hai máy lệch nhau: kéo dần về số của chủ phòng, không giật chân người đứng trên
func align(tilt: Vector2, moved: float, running: bool, weight: float) -> void:
	_running = running
	_rings.visible = not running and moved <= 0.0
	_angle = lerpf(_angle, tilt.x, weight)
	_rate = lerpf(_rate, tilt.y, weight)
	_moved = lerpf(_moved, moved, weight)
	if not running:
		_apply_pose()


func has_arrived() -> bool:
	return _moved >= travel


func _physics_process(delta: float) -> void:
	var load_sum := 0.0
	var left := false
	var right := false
	for fox: TwoFox in course.foxes:
		var x := _get_side(fox)
		if is_nan(x):
			if _running and not has_arrived() and _aboard.get(fox, false) and fox.is_off_ground():
				_catapult(course.link.get_partner(fox))
			_aboard[fox] = false
			continue
		_aboard[fox] = true
		load_sum += x
		left = left or x < -side_start
		right = right or x > side_start
	if not _running:
		_running = left and right and _moved <= 0.0 and not is_follower
		_rings.visible = not _running and _moved <= 0.0
		return
	# Có người đang treo hoặc đang bay: ván dừng và tự cân lại cho họ đáp xuống, kéo nhau lên
	for fox: TwoFox in course.foxes:
		if fox.is_off_ground():
			_level(delta)
			_apply_pose()
			return
	if has_arrived():
		_settle(delta)
	else:
		_moved = minf(_moved + speed * delta, travel)
		_rate += (load_sum * load_gain - _angle * spring - _rate * damping) * delta
		_angle = clampf(_angle + _rate * delta, -deg_to_rad(max_angle), deg_to_rad(max_angle))
		_slide_foxes()
	_apply_pose()


## Vị trí ngang trên ván (dương = phải); NAN nếu không đứng trên ván
func _get_side(fox: TwoFox) -> float:
	if fox.is_off_ground():
		return NAN
	var spot := _get_pose().affine_inverse() * fox.global_position
	if absf(spot.x) > half_width + 0.3 or absf(spot.z) > half_depth + 0.3:
		return NAN
	return spot.x


func _slide_foxes() -> void:
	if absf(_angle) < deg_to_rad(grip_angle):
		return
	var slide := global_basis.x.normalized() * sin(_angle) * slide_speed
	for fox: TwoFox in _aboard:
		# Cộng vào lực dây: cáo đang ghì bỏ qua lực này nên bám được trên ván nghiêng
		if _aboard[fox]:
			fox.rope_pull += slide


func _level(delta: float) -> void:
	_rate = 0.0
	_angle = move_toward(_angle, 0.0, level_speed * delta)


func _settle(delta: float) -> void:
	_level(delta)
	if is_zero_approx(_angle):
		_running = false


func _catapult(fox: TwoFox) -> void:
	if not fox.is_local or fox.is_off_ground() or fox.is_anchored():
		return
	var x := _get_side(fox)
	if is_nan(x):
		return
	TwoFoxTossed.launch(fox, Vector3(-signf(x) * fling_inward, fling_up, 0.0))
	ScreenShake.add_trauma(0.4)


func _get_pose() -> Transform3D:
	return global_transform * Transform3D(Basis(Vector3.BACK, -_angle), Vector3.FORWARD * _moved)


func _apply_pose() -> void:
	_board.global_transform = _get_pose()
