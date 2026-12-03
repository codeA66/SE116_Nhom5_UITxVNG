class_name MovementDustComponent
extends Node3D
## Bụi dưới chân: phụt đều khi đang chạy trên đất, bung một nắm ra sau lưng khi vừa vào state lướt (dash...),
## và để lại vệt bụi dọc đường trong suốt state lướt (kiểu Death's Door: nhìn vệt bụi là đọc được quãng lộn).
## Nghe state_changed của StateMachine nên chỉ chạy _physics_process lúc đang ở state chạy.
## Tên state cấu hình bằng @export: gắn cho quái / boss chỉ cần đổi danh sách, không sửa code.

@export var body: CharacterBody3D
@export var state_machine: StateMachine
## State có bụi chân đều khi đang di chuyển trên đất
@export var run_states: Array[StringName] = [&"Run"]
## State bung bụi một lần lúc vừa vào (chỉ khi đang đứng trên đất)
@export var burst_states: Array[StringName] = [&"Dash"]
## State để lại vệt bụi dọc đường suốt thời gian ở trong state (chỉ khi vào state lúc đang đứng trên đất)
@export var trail_states: Array[StringName] = [&"Dash"]
## Tốc độ ngang tối thiểu (m/s) mới có bụi chạy: vừa nhích chân hay đang phanh thì không phụt bụi
@export var min_run_speed: float = 2.5

@export_group("Landing")
## play_landing: rơi chậm hơn ngưỡng đầu thì bụi thưa (landing_min_ratio), từ ngưỡng sau trở lên bụi dày nhất
@export var landing_light_speed: float = 3.0
@export var landing_hard_speed: float = 15.0
@export_range(0.05, 1.0) var landing_min_ratio: float = 0.4

@onready var _run_dust: GPUParticles3D = $RunDust
@onready var _burst_dust: GPUParticles3D = $BurstDust
@onready var _trail_dust: GPUParticles3D = $TrailDust
@onready var _land_dust: GPUParticles3D = $LandDust


func _ready() -> void:
	if body == null:
		body = owner as CharacterBody3D
	if body == null or state_machine == null:
		push_error("%s cần body (CharacterBody3D) và state_machine" % get_path())
		set_physics_process(false)
		return
	state_machine.state_changed.connect(_on_state_changed)
	set_physics_process(false)


func _physics_process(_delta: float) -> void:
	var speed := Vector2(body.velocity.x, body.velocity.z).length()
	_run_dust.emitting = body.is_on_floor() and speed >= min_run_speed


func _on_state_changed(_from: StringName, to: StringName) -> void:
	var running := to in run_states
	set_physics_process(running)
	if not running:
		_run_dust.emitting = false
	if to in burst_states and body.is_on_floor():
		_play_burst()
	# Hạt bụi vệt ở toạ độ thế giới (không local_coords) nên nằm lại trên đường đã lộn
	_trail_dust.emitting = to in trail_states and body.is_on_floor()


func _play_burst() -> void:
	var horizontal := Vector3(body.velocity.x, 0.0, body.velocity.z)
	if not horizontal.is_zero_approx():
		# Trục -Z của node nhìn theo hướng lướt nên bụi (bắn theo +Z cục bộ) phụt ra sau lưng
		_burst_dust.global_basis = Basis.looking_at(horizontal.normalized())
		_burst_dust.reset_physics_interpolation()
	_burst_dust.restart()


## Vòng bụi toả quanh chân lúc chạm đất. Gọi từ signal tiếp đất của body (player: hard_landed),
## không tự theo dõi mỗi frame
func play_landing(impact_speed: float) -> void:
	var t := clampf(inverse_lerp(landing_light_speed, maxf(landing_hard_speed, landing_light_speed + 0.01), impact_speed), 0.0, 1.0)
	# amount_ratio thay vì đổi amount: đổi amount làm GPUParticles dựng lại bộ đệm
	_land_dust.amount_ratio = lerpf(landing_min_ratio, 1.0, t)
	_land_dust.restart()
