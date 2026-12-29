class_name StoryEmber
extends Node3D
## Một mồi lửa của cốt truyện khu Lửa: nằm trên tay, bay sang chỗ khác, hay cháy nhỏ dưới sàn. Cảnh nào cần thì gọi
## fly / resize / flare, node này không biết về cảnh. Không gây sát thương, không va chạm.
## Hiệu năng: chỉ dùng tween, tàn lửa chỉ phát trong lúc bay.

const PHASE: StringName = &"phase"
const TRAIL: StringName = &"trail"
const AMOUNT: StringName = &"amount"

## Cỡ ngọn lửa, 0 = tắt
@export_range(0.0, 4.0, 0.01) var size: float = 1.0:
	set(value):
		size = value
		if is_node_ready():
			_refresh()
@export_group("Bùng lên")
@export_range(1.0, 4.0, 0.05) var flare_gain: float = 1.7
@export_range(0.02, 2.0, 0.01, "suffix:s") var flare_time: float = 0.5

@export_group("Đuôi lửa lúc bay")
## Đuôi dài bằng quãng đường bay trong bấy nhiêu giây
@export_range(0.0, 0.5, 0.01, "suffix:s") var tail_time: float = 0.16
@export_range(0.0, 6.0, 0.1, "suffix:m") var tail_max: float = 2.4

var _flight: Tween
var _growth: Tween

@onready var _flame: MeshInstance3D = $Flame
@onready var _tail: MeshInstance3D = $Tail
@onready var _sparks: CPUParticles3D = $Sparks


func _ready() -> void:
	_flame.set_instance_shader_parameter(PHASE, fposmod(float(get_instance_id()) * 0.37, TAU))
	_refresh()


## Bay tới to (toạ độ thế giới), đường bay cong lên arc mét. Trả về tween để người gọi chờ
func fly(to: Vector3, time: float, arc: float = 0.0, ease_type: Tween.EaseType = Tween.EASE_IN_OUT) -> Tween:
	if _flight:
		_flight.kill()
	_sparks.emitting = true
	_tail.show()
	var step: Callable = _follow.bind(global_position, to, arc)
	_flight = create_tween()
	_flight.tween_method(step, 0.0, 1.0, maxf(time, 0.01)).set_trans(Tween.TRANS_SINE).set_ease(ease_type)
	_flight.tween_callback(_land)
	return _flight


func resize(to: float, time: float) -> Tween:
	if _growth:
		_growth.kill()
	_growth = create_tween()
	_growth.tween_property(self, ^"size", to, maxf(time, 0.01)).set_trans(Tween.TRANS_SINE)
	return _growth


## Bùng lên rồi trở lại đúng cỡ cũ
func flare() -> void:
	var rest: float = size
	if _growth:
		_growth.kill()
	_growth = create_tween()
	_growth.tween_property(self, ^"size", rest * flare_gain, flare_time * 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_growth.tween_property(self, ^"size", rest, flare_time * 0.7).set_trans(Tween.TRANS_SINE)


func _follow(weight: float, from: Vector3, to: Vector3, arc: float) -> void:
	var next: Vector3 = from.lerp(to, weight) + Vector3.UP * sin(weight * PI) * arc
	var back: Vector3 = (global_position - next) * (tail_time / maxf(get_process_delta_time(), 0.001))
	_tail.set_instance_shader_parameter(TRAIL, back.limit_length(tail_max))
	global_position = next


func _land() -> void:
	_sparks.emitting = false
	_tail.hide()


func _refresh() -> void:
	_flame.visible = size > 0.01
	_flame.scale = Vector3.ONE * maxf(size, 0.01)
	_tail.set_instance_shader_parameter(AMOUNT, size)
