extends "res://entities/enemies/_base/states/enemy_state.gd"
## Đuổi / giữ khoảng cách cho FrostCaster: có đường ngắm và đủ hồi chiêu thì chuyển sang niệm bắn IceBolt.


func enter(_previous: StringName) -> void:
	enemy.call(&"invalidate_line_of_sight")
	enemy.play_anim(ANIM_WALK)


func physics_update(delta: float) -> void:
	enemy.apply_gravity(delta)
	if enemy.should_give_up_chase():
		enemy.forget_target()
		state_machine.transition_to(PATROL)
		return
	var has_los: bool = bool(enemy.call(&"has_line_of_sight"))
	if has_los and enemy.can_attack():
		state_machine.transition_to(enemy.attack_state)
		return
	var to_target: Vector3 = enemy.direction_to_target()
	var cfg: Variant = enemy.get(&"caster_data")
	var min_range: float = float(cfg.get(&"preferred_min_range"))
	var dist: float = enemy.distance_to_target()
	var desired: Vector3 = Vector3.ZERO
	if not has_los or dist > enemy.data.attack_range * 0.85:
		desired = to_target
	elif dist < min_range:
		desired = -to_target
	enemy.move_toward_direction(desired, delta)
	enemy.play_anim(ANIM_IDLE if desired.is_zero_approx() else ANIM_WALK)
	enemy.face_direction(to_target, delta)
