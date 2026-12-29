class_name ElephantShade
extends Node3D
## Bóng con voi kéo quặng ngày xưa, dùng cho mọi cảnh truyện ở tầng 2: đứng, đi, nằm xuống, đứng dậy, bị lửa trói, tan đi.
## Dùng chung model với boss nhưng là hình thuần: không va chạm, không máu, không biết về cảnh. Việc sau cắt ngang việc trước.
## Clip nằm trong bộ riêng (elephant_moves.res): boss sửa thẳng clip gốc lúc chạy, dùng chung thì dáng nằm bị trượt.
## Hiệu năng: chỉ dùng tween và AnimationPlayer; ẩn thì dừng luôn hoạt ảnh.

const FADE: StringName = &"fade"
const BOUND: StringName = &"bound"
const PHASE: StringName = &"phase"
const BLEND: float = 0.35

const SLEEP: StringName = &"moves/sleep"
const WAKE: StringName = &"moves/wake"
const LIE: StringName = &"moves/lie"
const WALK: StringName = &"moves/walk"
const STAND: StringName = &"moves/stand"
const CALL: StringName = &"moves/call"

## 0 = nguyên dáng, 1 = tan hết
@export_range(0.0, 1.0, 0.01) var fade: float = 0.0:
	set(value):
		fade = value
		_share(FADE, value)
## 0 = con voi ngày xưa, 1 = lửa đã trói kín người, thành voi chiến
@export_range(0.0, 1.0, 0.01) var bound: float = 0.0:
	set(value):
		bound = value
		_share(BOUND, value)
		if _glow != null:
			_glow.visible = value > glow_from
@export var rig: Node3D
@export var animator: AnimationPlayer
@export var soul_material: Material
@export var ash: SoulAsh
## Lửa trói kín tới mức này thì than và chậu lửa trên giáp mới cháy
@export_range(0.0, 1.0, 0.01) var glow_from: float = 0.7
@export_group("Cử động")
@export_range(0.2, 10.0, 0.1, "suffix:m/s") var walk_speed: float = 2.0
## Tốc độ đi mà bàn chân trong clip bám đất
@export_range(0.2, 10.0, 0.1, "suffix:m/s") var stride_speed: float = 1.6
@export_range(0.0, 3.0, 0.05, "suffix:s") var turn_time: float = 0.7
@export_range(0.1, 4.0, 0.05) var rise_rate: float = 1.35
@export_range(0.1, 4.0, 0.05) var lie_rate: float = 1.8

var _body: MeshInstance3D
var _glow: MeshInstance3D
var _tween: Tween
var _fade_tween: Tween


func _ready() -> void:
	_body = rig.find_child("WarElephant_Body", true, false) as MeshInstance3D
	_glow = rig.find_child("WarElephant_Glow", true, false) as MeshInstance3D
	_body.material_override = soul_material
	_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_share(PHASE, fposmod(position.x * 1.7 + position.z * 2.3, TAU))
	fade = fade
	bound = bound
	visibility_changed.connect(_on_visibility_changed)
	_on_visibility_changed()


func appear(time: float) -> Tween:
	show()
	ash.burst()
	_restart_fade()
	_fade_tween.tween_property(self, ^"fade", 0.0, time).from(1.0).set_trans(Tween.TRANS_SINE)
	return _fade_tween


func vanish(time: float) -> Tween:
	ash.burst()
	_restart_fade()
	_fade_tween.tween_property(self, ^"fade", 1.0, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_fade_tween.tween_callback(hide)
	return _fade_tween


func stand() -> void:
	animator.play(STAND, BLEND)


func sleep() -> void:
	animator.play(SLEEP, BLEND)


## Đang nằm thì chống chân đứng dậy. Trả về số giây
func get_up() -> float:
	animator.play(WAKE, BLEND, rise_rate)
	animator.queue(STAND)
	return animator.get_animation(WAKE).length / rise_rate


## Khuỵu chân nằm xuống rồi ngủ. Trả về số giây
func lie_down() -> float:
	_stop_walking()
	animator.clear_queue()
	animator.play(LIE, BLEND, lie_rate)
	animator.queue(SLEEP)
	return animator.get_animation(LIE).length / lie_rate


## Giơ vòi kêu một tiếng rồi đứng yên
func call_out() -> float:
	animator.play(CALL, BLEND)
	animator.queue(STAND)
	return animator.get_animation(CALL).length


## Đi tới point (toạ độ thế giới), mặt nhìn theo hướng đi
func walk_to(point: Vector3) -> Tween:
	_stop_walking()
	var goal: Vector3 = get_parent_node_3d().to_local(point)
	var way: Vector3 = goal - position
	way.y = 0.0
	_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	animator.clear_queue()
	animator.play(WALK, BLEND, walk_speed / stride_speed)
	_tween.tween_property(self, ^"position", goal, maxf(way.length() / walk_speed, 0.01)).set_trans(Tween.TRANS_SINE)
	if not way.is_zero_approx():
		_tween.parallel().tween_property(self, ^"rotation:y", _turned(atan2(way.x, way.z)), turn_time).set_trans(Tween.TRANS_SINE)
	_tween.tween_callback(stand)
	return _tween


## Quay cả người về phía một điểm (toạ độ thế giới)
func face(point: Vector3) -> Tween:
	_stop_walking()
	var way: Vector3 = get_parent_node_3d().to_local(point) - position
	_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tween.tween_property(self, ^"rotation:y", _turned(atan2(way.x, way.z)), turn_time).set_trans(Tween.TRANS_SINE)
	return _tween


## Lửa bò lên tới mức amount
func bind_fire(amount: float, time: float) -> Tween:
	ash.burst()
	_restart_fade()
	_fade_tween.tween_property(self, ^"bound", amount, time).set_trans(Tween.TRANS_SINE)
	return _fade_tween


func _turned(angle: float) -> float:
	return rotation.y + angle_difference(rotation.y, angle)


func _stop_walking() -> void:
	if _tween:
		_tween.kill()


func _restart_fade() -> void:
	if _fade_tween:
		_fade_tween.kill()
	_fade_tween = create_tween()


func _share(parameter: StringName, value: float) -> void:
	if _body != null:
		_body.set_instance_shader_parameter(parameter, value)


func _on_visibility_changed() -> void:
	animator.active = is_visible_in_tree()
