class_name LittleKing
extends Node3D
## Khỉ Vương hồi còn bé: từ cổng gió chạy ra, đội chiếc vòng ngọc rộng quá cỡ, trả lại cho người làm vườn; người làm vườn đội
## lại cho nó rồi xoa đầu. Cảnh gọi từng bước (come_to, give_ring_to, get_patted, bow, go_home), mỗi bước chờ xong được.
## Hiệu năng: tween, không có _process; lúc ẩn thì bộ xương cũng ngủ.

const TINT: StringName = &"tint"
const APPEARANCE: StringName = &"appearance"
const BASE: StringName = &"base"
const RUN: StringName = &"Gorilla_Quadrupedal_Run_Fast"
const IDLE: StringName = &"Monkey_Grunt_Idle"
const HEAD: StringName = &"CATRigHub005"

@export var ghost_shader: Shader
@export var tint: Color = Color(1.0, 0.72, 0.36)
## Tên mesh có chữ này thì giấu: con khỉ bé chưa có dao, chưa đeo xương, chưa nhăn mặt
@export var hidden_parts: Array[String] = ["knife", "trophies", "brass", "creases"]
## Trẻ con thì đầu to so với người
@export_range(1.0, 3.0, 0.05) var head_size: float = 1.8

@export_group("Đi")
@export_range(0.5, 20.0, 0.1, "suffix:m/s") var run_speed: float = 4.6
@export_range(0.1, 4.0, 0.05) var run_animation_speed: float = 1.1
@export_range(0.05, 3.0, 0.05, "suffix:s") var turn_time: float = 0.25
@export_range(0.05, 5.0, 0.05, "suffix:s") var fade_time: float = 0.7

@export_group("Chiếc vòng")
@export_range(0.05, 3.0, 0.05, "suffix:s") var hand_time: float = 0.55
@export_range(0.0, 3.0, 0.05, "suffix:s") var hold_time: float = 0.9
## Vòng dừng trước ngực người làm vườn: cao bấy nhiêu, cách người bấy nhiêu
@export var hold_offset: Vector2 = Vector2(1.45, 0.8)
@export_range(-90.0, 90.0, 1.0, "radians_as_degrees") var hold_tilt: float = deg_to_rad(55.0)

@export_group("Xoa đầu")
@export_range(1, 6) var pats: int = 3
@export_range(0.05, 1.0, 0.01, "suffix:s") var pat_time: float = 0.17
@export_range(0.5, 1.0, 0.01) var pat_squash: float = 0.86

## Mỗi mảng màu của con khỉ một material, để còn thấy mắt mũi
var _materials: Array[ShaderMaterial] = []
var _tween: Tween
var _worn: Transform3D

@onready var _model: Node3D = $Model
@onready var _animation: AnimationPlayer = $AnimationPlayer
@onready var _head: Node3D = $Model/Visual/Head
@onready var _ring: Node3D = $Model/Visual/Head/Ring


func _ready() -> void:
	_worn = _ring.transform
	for node: Node in $Model/Visual/Rig.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		mesh.material_override = _soften(mesh.get_active_material(0) as BaseMaterial3D)
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.visible = not hidden_parts.any(func(part: String) -> bool: return mesh.name.contains(part))
	var skeleton := $Model/Visual/Rig.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	skeleton.set_bone_pose_scale(skeleton.find_bone(HEAD), Vector3.ONE * head_size)
	_sleep()


## Hiện ra ở from rồi chạy tới at, nhìn về toward (toạ độ thế giới)
func come_to(from: Vector3, at: Vector3, toward: Vector3) -> void:
	global_position = from
	rotation.y = _yaw(from, at)
	reset_physics_interpolation()
	_set_presence(0.0)
	process_mode = Node.PROCESS_MODE_INHERIT
	show()
	await _run_to(at, 0.0, 1.0, fade_time)
	_tween = _step()
	_turn_step(toward)
	await _tween.finished


## Tháo vòng đưa cho keeper, keeper ngắm một lúc rồi đội lại cho nó
func give_ring_to(keeper: Node3D) -> void:
	var at: Vector3 = keeper.global_position
	var way: Vector3 = global_position - at
	way.y = 0.0
	var held: Vector3 = at + way.normalized() * hold_offset.y + Vector3.UP * hold_offset.x
	_ring.reparent(self)
	# Mặt vòng nghiêng về phía camera (camera luôn nhìn từ phía nam xuống): lúc này mới thấy rõ đó là chiếc vòng
	var shown := Transform3D(Basis(Vector3.RIGHT, hold_tilt).scaled(_ring.global_basis.get_scale()), held)
	_tween = _step()
	_tween.tween_method(_hand_over.bind(_ring.global_transform, shown), 0.0, 1.0, hand_time).set_trans(Tween.TRANS_SINE)
	_tween.tween_interval(maxf(hold_time, 0.01))
	await _tween.finished
	_tween = _step()
	_tween.tween_method(_put_back.bind(_ring.global_transform), 0.0, 1.0, hand_time).set_trans(Tween.TRANS_SINE)
	await _tween.finished
	_ring.reparent(_head)
	_ring.transform = _worn


func get_patted() -> void:
	_tween = _step()
	for i: int in pats:
		_tween.tween_property(_model, ^"scale", Vector3(1.06, pat_squash, 1.06), pat_time).set_trans(Tween.TRANS_SINE)
		_tween.tween_property(_model, ^"scale", Vector3.ONE, pat_time * 1.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await _tween.finished


func bow(angle: float, time: float, hold: float) -> void:
	_tween = _step()
	_tween.tween_property(_model, ^"rotation:x", angle, time).set_trans(Tween.TRANS_SINE)
	_tween.tween_interval(maxf(hold, 0.01))
	_tween.tween_property(_model, ^"rotation:x", 0.0, time).set_trans(Tween.TRANS_SINE)


func face(point: Vector3) -> void:
	_tween = _step()
	_turn_step(point)


## Đi cạnh người làm vườn vào through, cùng tan trong time giây
func go_home(through: Vector3, time: float) -> void:
	await _run_to(through, 1.0, 0.0, time, time)
	_sleep()


## time = 0 thì đi theo run_speed
func _run_to(at: Vector3, from_presence: float, to_presence: float, presence_time: float, time: float = 0.0) -> void:
	var travel: float = time if time > 0.0 else maxf(global_position.distance_to(at) / run_speed, 0.05)
	_animation.play(RUN, 0.15, run_animation_speed)
	_tween = _step()
	_turn_step(at)
	_tween.parallel().tween_property(self, ^"global_position", at, travel)
	_tween.parallel().tween_method(_set_presence, from_presence, to_presence, minf(presence_time, travel))
	await _tween.finished
	_animation.play(IDLE, 0.25)


func _hand_over(weight: float, from: Transform3D, to: Transform3D) -> void:
	_ring.global_transform = from.interpolate_with(to, weight)


## Con khỉ đang thở nên chỗ trên đầu nhích liên tục: bám theo đầu, không theo điểm cố định
func _put_back(weight: float, held: Transform3D) -> void:
	_ring.global_transform = held.interpolate_with(_head.global_transform * _worn, weight)


func _soften(from: BaseMaterial3D) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = ghost_shader
	material.set_shader_parameter(TINT, tint)
	if from != null:
		material.set_shader_parameter(BASE, from.albedo_color)
	_materials.append(material)
	return material


func _set_presence(value: float) -> void:
	for material: ShaderMaterial in _materials:
		material.set_shader_parameter(APPEARANCE, value)
	_ring.visible = value > 0.25


func _turn_step(point: Vector3) -> void:
	_tween.tween_property(self, ^"rotation:y", rotation.y + angle_difference(rotation.y, _yaw(global_position, point)), turn_time) \
		.set_trans(Tween.TRANS_SINE)


func _sleep() -> void:
	hide()
	_animation.stop()
	process_mode = Node.PROCESS_MODE_DISABLED


func _yaw(from: Vector3, to: Vector3) -> float:
	var parent: Node3D = get_parent_node_3d()
	var way: Vector3 = parent.to_local(to) - parent.to_local(from)
	return atan2(way.x, way.z)


## Nhịp vật lý: node nội suy vật lý mà dời theo khung hình thì bị giật
func _step() -> Tween:
	if _tween:
		_tween.kill()
	return create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
