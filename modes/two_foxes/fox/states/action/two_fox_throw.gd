class_name TwoFoxThrow
extends TwoFoxState
## Vung tay ném món đang ôm cho bạn. Món đồ tự nghe state này để bay đi.

var _elapsed: float = 0.0


func enter(_previous: StringName) -> void:
	_elapsed = 0.0
	fox.face_instantly(fox.link.direction_to_partner(fox))
	fox.visual.play_strike(0, 1.6)
	fox.sfx.play(&"swing")


func physics_update(delta: float) -> void:
	_elapsed += delta
	fox.apply_gravity(delta)
	fox.move_toward_direction(fox.get_move_direction(), delta)
	if not fox.has_ground():
		fox.leave_ground()
	elif _elapsed >= fox.tuning.throw_time:
		to_ground_state()
