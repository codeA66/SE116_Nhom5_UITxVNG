extends TwoFoxState
## Chém: lướt tới một chút, hitbox chỉ bật trong khung ra đòn, bấm tiếp thì nối đòn sau.

var _attack: AttackData
var _index: int = 0
var _elapsed: float = 0.0
var _direction: Vector3


func enter(previous: StringName) -> void:
	_index = 0 if previous != name else (_index + 1) % fox.tuning.strikes.size()
	_attack = fox.tuning.strikes[_index]
	_elapsed = 0.0
	_direction = fox.input.get_aim_direction()
	if _direction.is_zero_approx():
		var move := fox.get_move_direction()
		var wanted := fox.get_facing_direction() if move.is_zero_approx() else move.normalized()
		_direction = fox.link.assist_aim(fox, wanted) if fox.link else wanted
	fox.face_instantly(_direction)
	fox.visual.play_strike(_index, _attack.anim_speed)
	fox.sfx.play(&"swing")


func exit() -> void:
	if fox.hitbox.is_active():
		fox.hitbox.cancel()


func physics_update(delta: float) -> void:
	_elapsed += delta
	fox.apply_gravity(delta)
	var lunging := _elapsed < _attack.lunge_time
	fox.velocity.x = _direction.x * _attack.lunge_speed if lunging else 0.0
	fox.velocity.z = _direction.z * _attack.lunge_speed if lunging else 0.0
	if not fox.has_ground():
		fox.leave_ground()
		return
	var hitting := _elapsed >= _attack.active_start and _elapsed < _attack.active_end
	if hitting and not fox.hitbox.is_active():
		fox.hitbox.activate(_attack, _attack.active_end - _attack.active_start)
	elif not hitting and fox.hitbox.is_active():
		fox.hitbox.deactivate()
	if _elapsed < _attack.cancel_start:
		return
	if fox.input.consume(FoxInput.Command.ROLL) and fox.can_roll():
		state_machine.transition_to(&"Roll")
	elif fox.input.consume(FoxInput.Command.SKILL):
		state_machine.transition_to(name)
	elif _elapsed >= _attack.duration or (_elapsed >= _attack.move_cancel_start and _attack.move_cancel_start >= 0.0 \
			and not fox.get_move_direction().is_zero_approx()):
		to_ground_state()
