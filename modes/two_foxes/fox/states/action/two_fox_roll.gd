extends TwoFoxState
## Lăn né. Lăn ra khỏi mép lúc bạn đang ghì thì thành cú đu nhanh.

var _direction: Vector3
var _elapsed: float = 0.0


func enter(_previous: StringName) -> void:
	var move := fox.get_move_direction()
	_direction = fox.get_facing_direction() if move.is_zero_approx() else move.normalized()
	_elapsed = 0.0
	fox.start_roll_cooldown()
	fox.hurtbox.set_invincible(fox.tuning.roll_time)
	fox.dash_wind_only = true
	fox.face_instantly(_direction)
	fox.visual.play_roll(fox.tuning.roll_time)
	fox.sfx.play(&"roll")


func exit() -> void:
	fox.dash_wind_only = false
	fox.visual.stop_roll()


func physics_update(delta: float) -> void:
	_elapsed += delta
	fox.apply_gravity(delta)
	fox.velocity.x = _direction.x * fox.tuning.roll_speed
	fox.velocity.z = _direction.z * fox.tuning.roll_speed
	if not fox.has_ground():
		fox.leave_ground()
		return
	if _elapsed >= fox.tuning.roll_time:
		fox.velocity *= fox.tuning.roll_exit_ratio
		to_ground_state()
