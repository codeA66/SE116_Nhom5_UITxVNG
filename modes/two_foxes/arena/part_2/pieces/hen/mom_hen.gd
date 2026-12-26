class_name MomHen
extends CoursePiece
## Gà mẹ khổng lồ: không giết được, chỉ chạy và chuyền trứng. Vừa chạy vừa đập cánh nên hố cũng không cản được.

@export var egg: RunawayEgg

@export_group("Chase")
@export var speed: float = 5.0
## Bị bỏ xa hơn chừng này thì tăng tốc, để lúc nào cũng thấy sợ
@export var far_distance: float = 13.0
@export var far_speed: float = 7.5
## Càng nhỏ quay đầu càng chậm: chuyền trứng là gà trượt quá đà
@export var accel: float = 10.0
## Trộm xong mấy giây gà mới đuổi
@export var wake_time: float = 1.1

@export_group("Peck")
@export var peck_range: float = 2.3
@export var windup_time: float = 0.5
@export var strike_time: float = 0.12
@export var peck_radius: float = 1.35
## Nhắm đón đầu bấy lâu: cứ chạy thẳng là dính, phải chuyền trứng, đổi hướng hoặc lăn
@export var lead_time: float = 0.45
## Mổ xong đứng nghỉ, tính từ lúc có đứa nhặt lại trứng để ai cũng kịp chạy trước
@export var rest_time: float = 1.0

@export_group("Look")
@export var hop_height: float = 0.55
@export var hop_rate: float = 7.0

var velocity: Vector3 = Vector3.ZERO
var peck_point: Vector3

var _home: Vector3
var _time: float = 0.0

@onready var visual: Node3D = $Visual
@onready var state_machine: StateMachine = $StateMachine
@onready var telegraph: MeshInstance3D = $Telegraph
@onready var _cluck: AudioStreamPlayer = $Cluck
@onready var _thud: AudioStreamPlayer = $Thud


func _on_setup() -> void:
	_home = global_position
	telegraph.top_level = true
	telegraph.visible = false
	egg.taken.connect(_on_egg_taken)
	egg.nested.connect(_calm_down)


func on_section_reset() -> void:
	global_position = _home
	velocity = Vector3.ZERO
	reset_physics_interpolation()
	_calm_down()


func _physics_process(delta: float) -> void:
	_time += delta
	state_machine.physics_update(delta)


## Đổi ý (rượt, mổ): chỉ chủ phòng được quyết, máy kia chờ báo sang
func decide(next: StringName) -> void:
	if not is_follower:
		state_machine.transition_to(next)


## Nhắm chỗ sẽ mổ; máy diễn theo thì giữ chỗ chủ phòng đã nhắm
func aim_peck() -> void:
	if is_follower:
		return
	var thief := egg.get_thief()
	# Vận tốc thật: đứa đang bị dây ghìm chạy tại chỗ thì không nhắm đón đầu
	var motion := _flat(thief.get_actual_velocity())
	peck_point = thief.global_position + motion * lead_time


func distance_to_thief() -> float:
	return _flat(egg.get_thief().global_position - global_position).length()


func run_toward(point: Vector3, top_speed: float, delta: float) -> void:
	var to := _flat(point - global_position)
	velocity = velocity.move_toward(to.normalized() * top_speed, accel * delta)
	global_position += velocity * delta
	visual.position.y = absf(sin(_time * hop_rate)) * hop_height
	visual.rotation.z = sin(_time * hop_rate) * 0.12
	face(velocity, delta)


func face(direction: Vector3, delta: float) -> void:
	if _flat(direction).length() > 0.1:
		visual.rotation.y = lerp_angle(visual.rotation.y, atan2(direction.x, direction.z), 1.0 - exp(-9.0 * delta))


func cluck() -> void:
	_cluck.play()


## Mổ xuống: ai trong vòng thì bẹp, đang lăn né thì thoát
func strike() -> void:
	_thud.play()
	ScreenShake.add_trauma(0.45)
	for fox: TwoFox in course.foxes:
		if not fox.is_local or fox.is_off_ground() or fox.hurtbox.is_invincible() or fox.state() is TwoFoxSquashed:
			continue
		var gap := _flat(fox.global_position - peck_point)
		if gap.length() > peck_radius:
			continue
		fox.state_machine.transition_to(&"Squashed")
		course.stats.tally("Bẹp dí", fox)


func _calm_down() -> void:
	telegraph.visible = false
	egg.warn(INF)
	if state_machine.current_state:
		state_machine.transition_to(&"Wait")


func _on_egg_taken() -> void:
	if state_machine.current_state.name == &"Wait":
		state_machine.transition_to(&"Wake")


static func _flat(value: Vector3) -> Vector3:
	return Vector3(value.x, 0.0, value.z)
