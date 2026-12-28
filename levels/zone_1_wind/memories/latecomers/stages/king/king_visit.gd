class_name KingVisit
extends Node3D
## Khỉ Vương ghé sảnh: đặt trái thứ ba thì nó nhảy qua tường vào, gầm một tiếng cả sảnh tối sầm, nhìn từng người như đang tìm
## ai, không thấy, cúi đầu rồi nhảy về. Nó đi thì đèn tự sáng lại.
## Đây là hình diễn riêng, không phải con quái: không gây sát thương, không bị đánh. Không giữ điều khiển của người chơi.
## Chỉ diễn một lần (cờ lưu). Hiệu năng: chỉ nghe signal và tween, ẩn và tắt hẳn khi không diễn.

signal landed
signal left

const NECK: StringName = &"CATRigNeck"
const IDLE: StringName = &"Monkey_Chieftain_Idle"
const LEAP: StringName = &"Monkey_Chieftain_Leap_Claw_Attack"
const ROAR: StringName = &"Gorilla_ChestBeat_Roar"

@export var blackout: HallBlackout
@export var visited_flag: StringName = &"level_1.t3.king_visited"
## Đặt tới trái thứ mấy thì nó tới
@export_range(1, 5) var visit_at: int = 3

@export_group("Nhảy")
## Đợi ánh sáng của trái vừa đặt bay lên xong
@export_range(0.0, 5.0, 0.05, "suffix:s") var arrive_delay: float = 0.8
@export_range(0.1, 3.0, 0.05, "suffix:s") var leap_time: float = 0.7
@export_range(0.0, 20.0, 0.1, "suffix:m") var leap_height: float = 8.8
## Đoạn đang ở trên không trong động tác nhảy vồ
@export var leap_airborne: Vector2 = Vector2(0.85, 1.45)
## Cáo đứng gần chỗ đáp hơn bấy nhiêu thì đáp chỗ khác
@export_range(0.0, 20.0, 0.1, "suffix:m") var safe_distance: float = 5.0
@export_range(0.0, 3.0, 0.05, "suffix:s") var settle_time: float = 0.15
## Nhẹ thôi: đây là cảnh truyện, không phải đòn đánh
@export_range(0.0, 1.0, 0.01) var land_trauma: float = 0.2
@export_range(-40.0, 6.0, 0.5, "suffix:dB") var land_volume: float = -9.0

@export_group("Gầm")
@export var roar_section: Vector2 = Vector2(0.2, 2.2)
@export_range(0.2, 4.0, 0.05) var roar_speed: float = 1.8
## Đèn tắt sau khi bắt đầu gầm bấy lâu
@export_range(0.0, 5.0, 0.05, "suffix:s") var snuff_delay: float = 0.3
@export_range(-40.0, 6.0, 0.5, "suffix:dB") var roar_volume: float = -7.0
@export_range(0.0, 1.0, 0.01) var roar_trauma: float = 0.12

@export_group("Tìm người")
## Nhìn nhiều nhất bấy nhiêu người, đông hơn thì cảnh bị dài
@export_range(1, 5) var look_count: int = 3
@export_range(0.05, 3.0, 0.05, "suffix:s") var look_turn: float = 0.2
@export_range(0.0, 3.0, 0.05, "suffix:s") var look_hold: float = 0.1
@export_range(0.5, 6.0, 0.1) var look_spread: float = 2.6
@export_range(0.0, 90.0, 1.0, "radians_as_degrees") var head_drop: float = deg_to_rad(38.0)
@export_range(0.05, 3.0, 0.05, "suffix:s") var drop_time: float = 0.3
@export_range(0.0, 5.0, 0.05, "suffix:s") var drop_hold: float = 0.4

var _hall: HallGathering
var _pedestals: Array[OfferingPedestal] = []
var _player: Player
var _called_off: bool = false
var _visiting: bool = false
var _head_rest: Quaternion

@onready var _animation: AnimationPlayer = $AnimationPlayer
@onready var _model: Node3D = $Model
@onready var _sfx: ActionSfxComponent = $ActionSfxComponent
@onready var _dust: CPUParticles3D = $Dust
@onready var _solid: CollisionShape3D = $Body/Shape
@onready var _landings: Node3D = $Landings
## Nó nhảy từ đây vào và nhảy về đây: phía sau tường
@onready var _origin: Node3D = $Origin
@onready var _skeleton: Skeleton3D = $Model/Visual/Rig.find_children("*", "Skeleton3D", true, false)[0]


func _ready() -> void:
	_rest()


func begin(pedestals: Array[OfferingPedestal], hall: HallGathering) -> void:
	if GameState.has_flag(visited_flag):
		return
	_hall = hall
	_pedestals = pedestals
	for pedestal: OfferingPedestal in pedestals:
		pedestal.activated.connect(_try_visit)
	# Đặt xong đi ra ngay thì chờ cáo quay lại sảnh mới diễn
	hall.body_entered.connect(_try_visit.unbind(1))


func is_visiting() -> bool:
	return _model.visible


## Cáo đã vào trận thật: bỏ ngang, trả mọi thứ về yên
func call_off() -> void:
	_called_off = true
	blackout.lift()
	_rest()


func _try_visit() -> void:
	if _visiting or _called_off or GameState.has_flag(visited_flag) or _count_offered() < visit_at:
		return
	_player = HallGathering.find_fox(get_tree())
	if _player == null:
		return
	_visiting = true
	await _pause(arrive_delay)
	await _hall.settled()
	if _called_off or _hall.is_gate_open() or not _hall.is_watched():
		_visiting = false
		return
	GameState.set_flag(visited_flag)
	await _visit()
	_visiting = false


func _visit() -> void:
	var landing: Marker3D = _pick_landing()
	var spot: Vector3 = landing.global_position
	# Vào thẳng từ phía sau tường, ngay chỗ đáp
	_origin.global_position.x = spot.x
	_model.process_mode = Node.PROCESS_MODE_INHERIT
	_model.show()
	_sfx.play(&"leap_charge_jump", land_volume)
	await _leap(_origin.global_position, spot)
	if _called_off:
		return
	_land()
	_hall.take_shelter(_player.global_position, _model.global_position)
	await _pause(settle_time)
	if _called_off:
		return
	await _roar()
	for soul: LatecomerSoul in _hall.get_present().slice(0, look_count):
		if _called_off:
			return
		await _look_at(soul.global_position)
	if _called_off:
		return
	await _lose_heart()
	if _called_off:
		return
	_solid.set_deferred(&"disabled", true)
	await _turn_to(_origin.global_position, look_turn)
	_sfx.play(&"leap_charge_jump", land_volume)
	# Vừa bật nhảy là trời sáng dần: lúc nó khuất sau tường thì đã sáng hẳn
	blackout.lift()
	await _leap(_model.global_position, _origin.global_position)
	if _called_off:
		return
	_rest()
	_hall.recover()
	left.emit()


func _leap(from: Vector3, to: Vector3) -> void:
	_model.global_position = from
	_model.global_rotation.y = _yaw(from, to)
	_model.reset_physics_interpolation()
	_animation.play(LEAP, 0.05, (leap_airborne.y - leap_airborne.x) / leap_time)
	_animation.seek(leap_airborne.x, true)
	var tween: Tween = _step()
	tween.tween_method(_fly.bind(from, to), 0.0, 1.0, leap_time)
	await tween.finished


func _fly(weight: float, from: Vector3, to: Vector3) -> void:
	_model.global_position = from.lerp(to, weight) + Vector3.UP * (4.0 * weight * (1.0 - weight) * leap_height)


func _land() -> void:
	_animation.play(IDLE, 0.3)
	_dust.global_position = _model.global_position + Vector3.UP * 0.1
	_dust.reset_physics_interpolation()
	_dust.restart()
	_sfx.play(&"earth_slam", land_volume)
	ScreenShake.add_trauma(land_trauma)
	_solid.get_parent_node_3d().global_position = _model.global_position
	# Cáo lỡ chạy tới đúng chỗ đáp thì không đẩy, không kẹt
	if _flat_distance(_player.global_position) > 1.6:
		_solid.set_deferred(&"disabled", false)
	landed.emit()


func _roar() -> void:
	_model.global_rotation.y = _yaw(_model.global_position, _player.global_position)
	_animation.play_section(ROAR, roar_section.x, roar_section.y, 0.15, roar_speed)
	_sfx.play(&"chest_beat_roar", roar_volume)
	await _pause(snuff_delay)
	if _called_off:
		return
	ScreenShake.add_trauma(roar_trauma)
	blackout.fall()
	_hall.go_dark()
	await _pause((roar_section.y - roar_section.x) / roar_speed - snuff_delay)
	_animation.play(IDLE, 0.3)


## Ai cũng nấp sau lưng cáo nên hướng nhìn gần trùng nhau: xoay quá tay để thấy rõ nó soi từng người
func _look_at(point: Vector3) -> void:
	var center: float = _yaw(_model.global_position, _player.global_position)
	var aside: float = angle_difference(center, _yaw(_model.global_position, point)) * look_spread
	await _turn_to(_model.global_position + Vector3(sin(center + aside), 0.0, cos(center + aside)), look_turn)
	await _pause(look_hold)


## Không thấy người cần tìm: đầu gục xuống
func _lose_heart() -> void:
	# Dừng động tác thì xương cổ mới giữ được góc gục
	_animation.pause()
	_sfx.play(&"hurt_grunt", -4.0, -0.35, 0.0, false)
	var neck: int = _skeleton.find_bone(NECK)
	_head_rest = _skeleton.get_bone_pose_rotation(neck)
	var above: Basis = _skeleton.global_basis * _skeleton.get_bone_global_pose(_skeleton.get_bone_parent(neck)).basis
	var axis: Vector3 = (above.orthonormalized().inverse() * _model.global_basis.x).normalized()
	var tween: Tween = _step()
	tween.tween_method(_bend_neck.bind(neck, axis), 0.0, head_drop, drop_time).set_trans(Tween.TRANS_SINE)
	tween.tween_interval(maxf(drop_hold, 0.01))
	await tween.finished


func _bend_neck(angle: float, neck: int, axis: Vector3) -> void:
	_skeleton.set_bone_pose_rotation(neck, Quaternion(axis, angle) * _head_rest)


func _turn_to(point: Vector3, time: float) -> void:
	var from: float = _model.global_rotation.y
	var to: float = from + angle_difference(from, _yaw(_model.global_position, point))
	var tween: Tween = _step()
	tween.tween_property(_model, ^"global_rotation:y", to, maxf(time, 0.01)).set_trans(Tween.TRANS_SINE)
	await tween.finished


func _rest() -> void:
	_solid.set_deferred(&"disabled", true)
	_animation.stop()
	_model.hide()
	_model.process_mode = Node.PROCESS_MODE_DISABLED


## Không bao giờ rơi trúng người chơi: chỗ giữa mà gần cáo quá thì chọn chỗ khác xa hơn
func _pick_landing() -> Marker3D:
	var best: Marker3D = _landings.get_child(0) as Marker3D
	for child: Node in _landings.get_children():
		var spot: Marker3D = child as Marker3D
		var gain: float = spot.global_position.distance_to(_player.global_position) - best.global_position.distance_to(_player.global_position)
		# Giữa sảnh là chỗ đẹp nhất: chỉ sang bên khi cáo đứng sát đó
		if gain > 0.0 and best.global_position.distance_to(_player.global_position) < safe_distance:
			best = spot
	return best


func _count_offered() -> int:
	return _pedestals.filter(func(pedestal: OfferingPedestal) -> bool: return pedestal.is_active()).size()


func _flat_distance(point: Vector3) -> float:
	return Vector2(point.x - _model.global_position.x, point.z - _model.global_position.z).length()


func _yaw(from: Vector3, to: Vector3) -> float:
	return atan2(to.x - from.x, to.z - from.z)


func _step() -> Tween:
	# Nhịp vật lý: node nội suy vật lý mà dời theo khung hình thì bị giật
	return create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)


func _pause(time: float) -> void:
	var tween: Tween = create_tween()
	tween.tween_interval(maxf(time, 0.01))
	await tween.finished
