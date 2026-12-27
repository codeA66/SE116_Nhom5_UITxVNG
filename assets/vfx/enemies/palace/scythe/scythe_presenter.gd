class_name ScythePresenter
extends Node3D
## Diễn hình cho đòn lướt chém của con liềm: loé lưỡi lúc khoá hướng, vệt gió khi lướt, vệt chém, đất văng khi liềm
## cắm sàn và khi nhổ lên. Chỉ nghe signal của state, không đổi gì tới sát thương hay nhịp đòn.
## Tắt nội suy vật lý cho cả bộ (scene): hiệu ứng nhảy thẳng tới chỗ mới, bật nội suy thì bị kéo vệt từ chỗ cũ.
## Mỗi quái giữ đúng một bộ hiệu ứng dùng lại: hồi chiêu dài hơn mọi hiệu ứng nên không bao giờ cần hai bộ.

const DASH_SLASH = preload("res://entities/enemies/_base/states/attack/dash_slash.gd")
## Hiệu ứng loé: phình nhanh rồi tắt, xoay nhẹ
const GLINT_SPIN := 0.9

@export var actor: Enemy
@export var state: DASH_SLASH
@export var state_machine: StateMachine
@export var hitbox: HitboxComponent
## Node lưỡi liềm trong model; điểm loé và chỗ đất văng tính theo mũi lưỡi
@export var blade: Node3D
@export var blade_tip: Vector3 = Vector3(-0.72, -0.44, 0.33)
@export_group("Glint")
@export var glint_size: float = 1.3
@export_range(0.01, 1.0) var glint_time: float = 0.2
@export_group("Ground")
## Thời điểm trong clip chém (s) liềm cắm sàn và nhổ lên, khớp enemy_1_animations
@export var stuck_time: float = 0.24
@export var pull_time: float = 0.57

var _phase: int = -1
var _time: float = 0.0
var _previous: float = 0.0
var _glint_age: float = -1.0

@onready var _arc: ScytheArc = $Arc
@onready var _rush: ScytheRush = $Rush
@onready var _glint: MeshInstance3D = $Glint
@onready var _launch_dust: CPUParticles3D = $LaunchDust
@onready var _ground_dust: CPUParticles3D = $GroundDust
@onready var _chips: CPUParticles3D = $Chips
@onready var _glint_material: ShaderMaterial = _glint.material_override as ShaderMaterial


func _ready() -> void:
	set_process(false)
	_glint.visible = false
	if actor == null or state == null or state_machine == null or hitbox == null or blade == null:
		push_error("%s thiếu node gán trong Inspector" % get_path())
		return
	var grow := FxUtil.make_curve([Vector2(0.0, 0.45), Vector2(1.0, 1.0)])
	var ramp := FxUtil.make_alpha_gradient([[0.0, 0.0], [0.12, 1.0], [1.0, 0.0]])
	for dust: CPUParticles3D in [_launch_dust, _ground_dust]:
		dust.scale_amount_curve = grow
		dust.color_ramp = ramp
	_chips.color_ramp = FxUtil.make_alpha_gradient([[0.0, 1.0], [0.7, 1.0], [1.0, 0.0]])
	state.phase_started.connect(_on_phase_started)
	state_machine.state_changed.connect(_on_state_changed)


func _on_phase_started(phase: int) -> void:
	_phase = phase
	_time = 0.0
	_previous = -1.0
	match phase:
		DASH_SLASH.Phase.DASH:
			_rush.begin(actor)
			_burst(_launch_dust, actor.global_position)
		DASH_SLASH.Phase.SLASH:
			_rush.release()
	set_process(true)


## Rời đòn vì bất cứ lý do gì (xong, choáng, đóng băng, chết): không ra thêm mốc nào nữa, thứ đang hiện tự tan
func _on_state_changed(from: StringName, _to: StringName) -> void:
	if from != state.name:
		return
	_phase = -1
	_glint_age = -1.0
	_glint.visible = false
	_rush.release()
	set_process(false)


func _process(delta: float) -> void:
	_previous = _time if _previous >= 0.0 else -1.0
	_time += delta
	match _phase:
		DASH_SLASH.Phase.WINDUP:
			if _passed(state.data.track_time):
				_glint_age = 0.0
		DASH_SLASH.Phase.SLASH:
			if _passed(actor.data.attack.active_start):
				_arc.play(actor.model.global_transform, hitbox.get_reach())
			if _passed(stuck_time):
				_burst_at_blade(_ground_dust)
				_burst_at_blade(_chips)
			if _passed(pull_time):
				_burst_at_blade(_chips)
	_previous = _time
	if _glint_age >= 0.0:
		_update_glint(delta)


## Mốc vừa bị vượt qua trong frame này (frame dài vẫn không bỏ sót mốc)
func _passed(mark: float) -> bool:
	return _previous < mark and _time >= mark


func _update_glint(delta: float) -> void:
	_glint_age += delta
	var t := _glint_age / glint_time
	_glint.visible = t < 1.0
	if not _glint.visible:
		_glint_age = -1.0
		return
	_glint.global_position = blade.get_global_transform_interpolated() * blade_tip
	_glint.scale = Vector3.ONE * glint_size * maxf(sin(PI * pow(t, 0.6)), 0.01)
	_glint_material.set_shader_parameter(&"spin", t * GLINT_SPIN)


func _burst(particles: CPUParticles3D, at: Vector3) -> void:
	particles.global_position = at + Vector3.UP * 0.08
	particles.restart()


func _burst_at_blade(particles: CPUParticles3D) -> void:
	var tip := blade.global_transform * blade_tip
	tip.y = actor.global_position.y
	_burst(particles, tip)
