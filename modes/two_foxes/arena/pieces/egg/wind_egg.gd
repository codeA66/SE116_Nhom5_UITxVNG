class_name WindEgg
extends CharacterBody3D
## Quả chuông gió tròn lăn trên sàn: người đẩy không nổi, chỉ dây hoặc gió làm nó lăn. Rơi thì về
## chặng gần nhất đã lùa qua, không bắt làm lại từ đầu.

signal lost
signal settled

const LIP_PROBES := 8
const REST_SPEED := 0.02

@export var radius: float = 0.95
@export var friction: float = 7.0
@export var max_speed: float = 9.0
@export var lost_depth: float = 6.0
## Dây ôm vào thì quả cầu nhận bấy nhiêu phần tốc độ dây
@export var rope_grip: float = 1.05
@export var gravity: float = 28.0
## Tâm đã ra ngoài mép thì đổ xuống nhanh chừng này (m/s²), không nằm kẹt lơ lửng ở rìa đảo
@export var tip_accel: float = 14.0
## Gờ mép đảo: cầu còn cách rìa chừng này mét thì bị lăn ngược vào trong, chừa chỗ cho cáo đứng phía ngoài.
## Húc nhanh hoặc bị đẩy tiếp thì vẫn vượt gờ mà rơi
@export var lip_reach: float = 1.9
@export var lip_accel: float = 9.0
## Các chặng dọc đường, theo thứ tự
@export var stages: Array[Marker3D] = []
@export var stage_radius: float = 3.0

## Chơi online ở máy của người vào phòng: vẫn tự lăn cho mượt, nhưng rơi hay chưa là do chủ phòng
var is_follower: bool = false

var _home: Vector3
var _next_stage: int = 0
var _held: bool = false
var _on_lip: bool = false

@onready var _ball: Node3D = $Ball
@onready var _target: RopeTarget = $RopeTarget
@onready var _receiver: WindReceiverComponent = $WindReceiverComponent
@onready var _sound: AudioStreamPlayer3D = $Sound


func _ready() -> void:
	_home = global_position
	_target.touched.connect(_on_rope)
	_receiver.pushed.connect(_on_gust)


func _physics_process(delta: float) -> void:
	if _held:
		return
	var before := global_position
	velocity.y = -1.0 if is_on_floor() else velocity.y - gravity * delta
	var roll := Vector3(velocity.x, 0.0, velocity.z)
	if is_on_floor():
		roll = roll.move_toward(Vector3.ZERO, friction * delta)
		if not _has_ground(Vector3.ZERO):
			roll += _get_tip_direction(roll) * tip_accel * delta
		elif _on_lip or roll.length() > REST_SPEED:
			# Chỉ dò khi đang lăn hoặc đang nằm trên gờ, cầu đứng yên giữa sàn thì không tốn tia nào
			var inward := _get_lip_direction()
			_on_lip = not inward.is_zero_approx()
			roll += inward * lip_accel * delta
	roll += _receiver.get_wind() * delta * 2.0
	roll = roll.limit_length(max_speed)
	velocity.x = roll.x
	velocity.z = roll.z
	move_and_slide()
	_roll_visual(global_position - before)
	_check_stage()
	if not is_follower and global_position.y < _home.y - lost_depth:
		lost.emit()
		reset_home()


func reset_home() -> void:
	_held = false
	_target.enabled = true
	global_position = _home + Vector3.UP * 3.0
	velocity = Vector3.ZERO
	reset_physics_interpolation()


func is_held() -> bool:
	return _held


## Rơi vào ổ: nằm yên ở đó
func settle(at: Vector3) -> void:
	_held = true
	_target.enabled = false
	velocity = Vector3.ZERO
	var tween := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_property(self, "global_position", at, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	settled.emit()


func _check_stage() -> void:
	if _next_stage >= stages.size() or not is_on_floor():
		return
	var spot := stages[_next_stage].global_position
	if Vector2(spot.x - global_position.x, spot.z - global_position.z).length() < stage_radius:
		_home = spot
		_next_stage += 1


func _has_ground(offset: Vector3) -> bool:
	var from := global_position + offset
	var query := PhysicsRayQueryParameters3D.create(from + Vector3.UP * 0.5, from + Vector3.DOWN * 0.5, collision_mask, [get_rid()])
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## Tổng các hướng ngược với phía hụt đất: ở hành lang hẹp hai bên tự triệt tiêu nhau
func _get_lip_direction() -> Vector3:
	var inward := Vector3.ZERO
	for i in LIP_PROBES:
		var direction := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / LIP_PROBES)
		if not _has_ground(direction * lip_reach):
			inward -= direction
	return inward.normalized() if inward.length() > 0.1 else Vector3.ZERO


## Hướng từ chỗ còn chạm mép ra tâm quả cầu
func _get_tip_direction(roll: Vector3) -> Vector3:
	var contact := get_last_slide_collision()
	var away := global_position - contact.get_position() if contact else roll
	away.y = 0.0
	return away.normalized()


func _roll_visual(step: Vector3) -> void:
	step.y = 0.0
	if step.length_squared() < 0.000001:
		return
	_ball.global_basis = (Basis(Vector3.UP.cross(step.normalized()), step.length() / radius) * _ball.global_basis).orthonormalized()


func _on_rope(normal: Vector3, speed: float, depth: float) -> void:
	var current := velocity.dot(normal)
	# Dây lia tới thì kéo theo; dây đứng yên thì chặn lại như lan can
	var wanted := maxf(speed * rope_grip, 0.0) + depth * 6.0
	if wanted > current:
		if wanted - current > 3.0:
			_sound.play()
		velocity += normal * (wanted - current)


func _on_gust(impulse: Vector3) -> void:
	velocity += impulse * 0.55
	_receiver.clear_push()
