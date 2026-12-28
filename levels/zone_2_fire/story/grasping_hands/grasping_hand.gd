class_name GraspingHand
extends Node3D
## Bàn tay cháy trồi lên từ đất: tay của những người thợ từng giành nhau đốm lửa cuối cùng. Cảnh nào cần thì gọi hunt(),
## node này không biết về cảnh. Một lần trồi: sàn nứt dần, sỏi nảy, móng tay thò lên (báo trước warn_time giây) → sàn vỡ
## tung, tay đâm vọt lên xoè hết ngón → khựng lại rồi vồ xuống, quắp ngón. Chỉ gây sát thương đúng lúc đâm lên.
## Trúng một đòn là vỡ thành than.
## Hiệu năng: chỉ tween và signal, không có _process; dáng tay uốn trong shader nên mọi bàn tay dùng chung một mesh.

## Bị đánh vỡ
signal broken(hand: GraspingHand)
## Đã tới đích và nắm được thứ nó tìm
signal grabbed(hand: GraspingHand)

const HEAT: StringName = &"heat"
const CURL: StringName = &"curl"
const LEAN: StringName = &"lean"
const OPEN: StringName = &"open"
const FADE: StringName = &"fade"
const PHASE: StringName = &"phase"
const PROGRESS: StringName = &"progress"
const GLOW: StringName = &"glow"
## Vết nứt lan theo ba nấc
const CRACK_STEPS: Array[float] = [0.34, 0.68, 1.0]
## Mảng sàn lúc chưa bị đội lên: thu về giữa và chìm dưới mặt sàn
const SLAB_CLOSED: Vector3 = Vector3(0.45, 0.2, 0.45)
const SLAB_SUNK: float = -0.4

## Tắt = chỉ để diễn: không gây sát thương, không đánh được
@export var is_threat: bool = true
@export_group("Nhịp")
@export_range(0.0, 5.0, 0.05, "suffix:s") var warn_time: float = 1.0
## Đâm vọt từ dưới đất lên: chỉ lúc này mới gây sát thương
@export_range(0.05, 2.0, 0.01, "suffix:s") var rise_time: float = 0.16
## Từ xoè tay hết cỡ tới lúc vồ xuống
@export_range(0.05, 2.0, 0.01, "suffix:s") var snatch_time: float = 0.3
## Đứng chới với trên mặt đất bấy lâu rồi mới lặn xuống tiến tiếp: đây là lúc người chơi chém
@export_range(0.0, 10.0, 0.05, "suffix:s") var stay_time: float = 1.5
@export_range(0.05, 3.0, 0.05, "suffix:s") var sink_time: float = 0.45
@export_range(0.05, 3.0, 0.05, "suffix:s") var shatter_time: float = 0.45
@export_group("Dáng")
@export_range(0.5, 5.0, 0.05, "suffix:m") var buried_depth: float = 3.6
## Móng tay thò lên khỏi vết nứt ngay trước khi đâm lên
@export_range(0.0, 1.0, 0.01, "suffix:m") var peek_height: float = 0.75
@export_range(0.0, 1.0, 0.01, "suffix:m") var overshoot: float = 0.3
## Vết nứt co lại còn chừng này khi tay đã lên
@export_range(0.0, 1.0, 0.01) var crack_settled: float = 0.62
@export_range(1.0, 1.6, 0.01) var stretch: float = 1.22
## Độ quắp ngón: âm = xoè, 1 = nắm lại
@export_range(-1.0, 1.5, 0.05) var splayed: float = -0.4
@export_range(-1.0, 1.5, 0.05) var clawed: float = 0.5
@export_range(-1.0, 1.5, 0.05) var clenched: float = 1.05
## Cả cẳng tay vươn về phía mục tiêu
@export_range(0.0, 1.5, 0.01, "radians_as_degrees") var reach_lean: float = deg_to_rad(26.0)
## Nắm được lửa thì tay rực lên tới mức này (0 = than, 1 = cháy hẳn)
@export_range(0.0, 1.0, 0.01) var grabbed_heat: float = 0.85
@export_range(0.0, 1.0, 0.01) var rise_trauma: float = 0.12
@export_group("Phần tử")
@export var arm: MeshInstance3D
@export var crack: MeshInstance3D
## Mảng sàn bị đội lên quanh tay
@export var slabs: MeshInstance3D
@export var health: HealthComponent
@export var hurtbox: HurtboxComponent
@export var hurt_shape: CollisionShape3D
@export var damage_shape: CollisionShape3D
## Sỏi nảy trên vết nứt trước khi tay lên
@export var pebbles: CPUParticles3D
## Đất đá, tia lửa, bụi lúc sàn vỡ
@export var eruption: Array[CPUParticles3D] = []
## Tàn lửa bay lên khi tay còn trên mặt đất
@export var embers: CPUParticles3D
## Mảnh than và tia lửa lúc vỡ
@export var burst: Array[CPUParticles3D] = []
@export var rise_sound: AudioStreamPlayer3D
@export var break_sound: AudioStreamPlayer3D

var _tween: Tween
var _crack_tween: Tween
var _slab_tween: Tween
var _grip_tween: Tween
var _crack_spread: float = 0.0
var _hole: float = 0.0
var _arm_scale: Vector3 = Vector3.ONE
var _slab_scale: Vector3 = Vector3.ONE
var _is_up: bool = false
var _is_holding: bool = false


func _ready() -> void:
	_arm_scale = arm.scale
	_slab_scale = slabs.scale
	health.died.connect(_shatter)
	clear()


## Đang trồi trên mặt đất, đánh được
func is_up() -> bool:
	return _is_up


## Đang nắm (hoặc nắm cho tới lúc vỡ) thứ nó tìm
func was_holding() -> bool:
	return _is_holding


## Trồi lên ở from rồi lặn xuống tiến dần, sau hops chặng thì tới goal và nắm lấy (toạ độ thế giới).
## hops = 0: trồi thẳng ở goal
func hunt(from: Vector3, goal: Vector3, hops: int, look_at_point: Vector3) -> void:
	clear()
	_is_holding = false
	health.heal_full()
	_restart()
	for i: int in hops + 1:
		var spot: Vector3 = goal if hops <= 0 else from.lerp(goal, float(i) / hops)
		_tween.tween_callback(_warn.bind(spot, look_at_point))
		_append_warning()
		_append_rise()
		if i < hops:
			_tween.tween_interval(stay_time)
			_append_sink()
	_tween.tween_callback(_grab)


## Rút hết xuống đất rồi nằm yên
func withdraw() -> void:
	_set_dangerous(false)
	_restart()
	_append_sink()
	_tween.tween_callback(_rest)


## Biến mất ngay, sẵn sàng cho lần gọi sau
func clear() -> void:
	for tween: Tween in [_tween, _crack_tween, _slab_tween, _grip_tween]:
		if tween:
			tween.kill()
	_rest()
	slabs.hide()
	crack.hide()
	_set_crack(0.0)
	_set_open(0.0)


## Nửa sau của lúc báo trước: sỏi nảy, móng tay thò lên cào miệng vết nứt
func _append_warning() -> void:
	var half: float = maxf(warn_time * 0.5, 0.01)
	_tween.tween_interval(half)
	_tween.tween_callback(pebbles.set.bind(&"emitting", true))
	_tween.tween_property(arm, ^"position:y", peek_height - buried_depth, half).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _append_rise() -> void:
	_tween.tween_callback(_strike)
	_tween.tween_property(arm, ^"position:y", overshoot, rise_time).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(arm, ^"scale", _arm_scale * Vector3(1.0 / stretch, stretch, 1.0 / stretch), rise_time * 0.5)
	_tween.parallel().tween_method(_share.bind(CURL), clawed, splayed, rise_time)
	_tween.tween_callback(_set_dangerous.bind(false))
	# Vồ xuống: người chơi thấy tay hụt mồi rồi mới tới lượt chém
	_tween.tween_property(arm, ^"position:y", 0.0, snatch_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(arm, ^"scale", _arm_scale, snatch_time).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_method(_share.bind(LEAN), 0.0, reach_lean, snatch_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_method(_share.bind(CURL), splayed, clawed, snatch_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _append_sink() -> void:
	_tween.tween_callback(_close_ground)
	_tween.tween_method(_share.bind(CURL), clawed, clenched, sink_time * 0.4)
	_tween.tween_property(arm, ^"position:y", -buried_depth, sink_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	_tween.parallel().tween_method(_share.bind(LEAN), reach_lean, 0.0, sink_time)
	_tween.tween_callback(_set_targetable.bind(false))


func _warn(spot: Vector3, look_at_point: Vector3) -> void:
	global_position = spot
	var way: Vector3 = look_at_point - spot
	if not Vector2(way.x, way.z).is_zero_approx():
		# Lòng bàn tay hướng +Z
		global_rotation = Vector3(0.0, atan2(way.x, way.z), 0.0)
	reset_physics_interpolation()
	crack.show()
	crack.set_instance_shader_parameter(PHASE, fposmod(spot.x * 1.7 + spot.z * 2.3, TAU))
	_restart_crack()
	# Nứt từng nấc, mỗi nấc khựng một chút: đất bị thúc từ dưới lên chứ không phải vệt sáng to dần
	for step: float in CRACK_STEPS:
		_crack_tween.tween_method(_set_crack, maxf(step - CRACK_STEPS[0], 0.0), step, warn_time * 0.12 + 0.01).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		_crack_tween.tween_interval(warn_time * 0.2)
	arm.show()
	_share(clawed, CURL)
	_share(0.0, LEAN)


func _strike() -> void:
	_set_dangerous(true)
	_set_targetable(true)
	rise_sound.play()
	pebbles.emitting = false
	embers.emitting = true
	for particles: CPUParticles3D in eruption:
		particles.restart()
	ScreenShake.add_trauma_at(rise_trauma, global_position, 6.0, 22.0)
	_restart_crack()
	_crack_tween.tween_method(_set_open, 0.0, 1.0, snatch_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# Tay lên rồi thì vết nứt dịu lại, mắt người chơi phải nhìn vào bàn tay
	_crack_tween.tween_method(_set_crack, CRACK_STEPS[-1], crack_settled, stay_time * 0.4)
	_restart_slabs()
	slabs.show()
	slabs.scale = _slab_scale * SLAB_CLOSED
	slabs.position.y = SLAB_SUNK
	_slab_tween.tween_property(slabs, ^"scale", _slab_scale, snatch_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_slab_tween.tween_property(slabs, ^"position:y", 0.0, snatch_time * 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_slab_tween.tween_method(_set_slab_glow, 1.0, 0.45, stay_time)


func _grab() -> void:
	_is_holding = true
	_grip_tween = create_tween().set_parallel()
	_grip_tween.tween_method(_share.bind(HEAT), 0.0, grabbed_heat, snatch_time)
	_grip_tween.tween_method(_share.bind(CURL), clawed, clenched, snatch_time)
	grabbed.emit(self)


func _shatter() -> void:
	_set_dangerous(false)
	_set_targetable(false)
	embers.emitting = false
	for particles: CPUParticles3D in burst:
		particles.restart()
	break_sound.play()
	_close_ground()
	_restart()
	_tween.tween_method(_share.bind(FADE), 0.0, 1.0, shatter_time)
	_tween.tween_callback(_rest)
	broken.emit(self)


## Nằm sâu dưới đất: không thấy, không chạm, không bị nhắm
func _rest() -> void:
	_set_dangerous(false)
	_set_targetable(false)
	arm.hide()
	arm.position.y = -buried_depth
	arm.scale = _arm_scale
	pebbles.emitting = false
	embers.emitting = false
	_share(0.0, HEAT)
	_share(0.0, LEAN)
	_share(clenched, CURL)
	_share(0.0, FADE)
	_share(fposmod(float(get_instance_id()) * 0.37, TAU), PHASE)


## Tay còn dưới đất thì đòn chém và soft-lock không được bắt trúng
func _set_targetable(value: bool) -> void:
	_is_up = value
	var can_hit: bool = value and is_threat
	hurt_shape.set_deferred(&"disabled", not can_hit)
	if can_hit:
		hurtbox.add_to_group(HurtboxComponent.GROUP)
	elif hurtbox.is_in_group(HurtboxComponent.GROUP):
		hurtbox.remove_from_group(HurtboxComponent.GROUP)


func _set_dangerous(value: bool) -> void:
	damage_shape.set_deferred(&"disabled", not (value and is_threat))


## Miệng hố khép lại, mảng sàn sụp xuống
func _close_ground() -> void:
	embers.emitting = false
	_restart_crack()
	_crack_tween.tween_method(_set_open, _hole, 0.0, sink_time)
	_crack_tween.tween_method(_set_crack, _crack_spread, 0.0, sink_time)
	_crack_tween.tween_callback(crack.hide)
	_restart_slabs()
	_slab_tween.tween_property(slabs, ^"scale", _slab_scale * SLAB_CLOSED, sink_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_slab_tween.tween_property(slabs, ^"position:y", SLAB_SUNK, sink_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_slab_tween.chain().tween_callback(slabs.hide)


func _set_crack(value: float) -> void:
	_crack_spread = value
	crack.set_instance_shader_parameter(PROGRESS, value)


func _set_open(value: float) -> void:
	_hole = value
	crack.set_instance_shader_parameter(OPEN, value)


func _set_slab_glow(value: float) -> void:
	slabs.set_instance_shader_parameter(GLOW, value)


func _share(value: float, parameter: StringName) -> void:
	arm.set_instance_shader_parameter(parameter, value)


func _restart() -> void:
	if _tween:
		_tween.kill()
	# Nhịp vật lý: vùng sát thương phải khớp với tay
	_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)


func _restart_crack() -> void:
	if _crack_tween:
		_crack_tween.kill()
	_crack_tween = create_tween()


func _restart_slabs() -> void:
	if _slab_tween:
		_slab_tween.kill()
	_slab_tween = create_tween().set_parallel()
