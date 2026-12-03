class_name SnowmanKite
extends State
## Người tuyết đánh xa: luôn quay mặt về cáo, trượt giữ khoảng cách (lùi / tiến / đi ngang vòng quanh)
## và đứng lại lúc vụt tay ném. Không trượt khỏi mép sàn: dò sàn phía trước, gặp mép thì đổi chiều ngang.
## Tên node giữ là SnowmanGuard để chase_state / attack_state / slip recovery cũ vẫn trỏ đúng.

enum Phase { AIM, WINDUP, THROW }

@export var data: SnowmanKiteData

var _mob: Snowman
var _phase: Phase = Phase.AIM
var _remaining: float = 0.0
var _strafe_sign: float = 1.0
var _switch_left: float = 0.0
var _ray: PhysicsRayQueryParameters3D


func _ready() -> void:
	_mob = owner as Snowman
	# Một query dùng lại mỗi frame thay vì tạo mới khi dò mép
	_ray = PhysicsRayQueryParameters3D.new()
	_ray.collision_mask = data.ground_mask
	_ray.exclude = [_mob.get_rid()]


func enter(_previous: StringName) -> void:
	_phase = Phase.AIM
	_strafe_sign = 1.0 if randf() < 0.5 else -1.0
	_switch_left = _next_switch()
	_mob.play_anim(&"Idle")


func physics_update(delta: float) -> void:
	_mob.apply_gravity(delta)
	if _mob.should_give_up_chase():
		_mob.forget_target()
		_mob.move_toward_direction(Vector3.ZERO, delta)
		state_machine.transition_to(&"Idle")
		return
	var to_target := _mob.direction_to_target()
	var desired := Vector3.ZERO if _phase != Phase.AIM else _kite_direction(to_target, delta)
	# move_toward_direction xoay model theo hướng trượt; người tuyết phải luôn nhìn cáo nên giữ lại góc cũ
	var yaw := _mob.model.rotation.y
	_mob.move_toward_direction(desired, delta)
	_mob.model.rotation.y = yaw
	_mob.face_direction(to_target, delta)
	_update_attack(delta)


func _kite_direction(to_target: Vector3, delta: float) -> Vector3:
	_switch_left -= delta
	if _switch_left <= 0.0:
		_strafe_sign = -_strafe_sign
		_switch_left = _next_switch()
	var distance := _mob.distance_to_target()
	var radial := 0.0
	if distance < data.min_distance:
		radial = -1.0
	elif distance > data.max_distance:
		radial = 1.0
	var side := to_target.cross(Vector3.UP) * _strafe_sign * data.strafe_factor
	if _mob.is_on_wall() or (not side.is_zero_approx() and not _ground_ahead(side.normalized())):
		_strafe_sign = -_strafe_sign
		side = -side
		_switch_left = _next_switch()
	if not side.is_zero_approx() and not _ground_ahead(side.normalized()):
		side = Vector3.ZERO
	var forward := to_target * radial
	if not forward.is_zero_approx() and not _ground_ahead(forward.normalized()):
		forward = Vector3.ZERO
	var desired := forward + side
	return desired.limit_length(1.0)


func _update_attack(delta: float) -> void:
	_remaining -= delta
	match _phase:
		Phase.AIM:
			if _mob.can_attack():
				_mob.start_attack_cooldown()
				_phase = Phase.WINDUP
				_remaining = Snowman.WINDUP_TIME
				_mob.play_action(&"Windup", 1.0, 0.0)
		Phase.WINDUP:
			if _remaining <= 0.0:
				_phase = Phase.THROW
				_mob.play_action(&"Throw", 1.0, 0.0)
		Phase.THROW:
			if not _mob.is_action_playing():
				_phase = Phase.AIM
				_mob.play_anim(&"Idle")


## Có sàn ngay phía trước theo hướng dir không (dò một tia từ trên xuống)
func _ground_ahead(dir: Vector3) -> bool:
	var ahead := _mob.global_position + dir * data.ledge_probe_ahead
	_ray.from = ahead + Vector3.UP * 0.5
	_ray.to = ahead - Vector3.UP * data.ledge_probe_depth
	return not _mob.get_world_3d().direct_space_state.intersect_ray(_ray).is_empty()


func _next_switch() -> float:
	var lo := maxf(minf(data.strafe_switch_time.x, data.strafe_switch_time.y), 0.01)
	var hi := maxf(data.strafe_switch_time.x, data.strafe_switch_time.y)
	return randf_range(lo, maxf(hi, lo))
