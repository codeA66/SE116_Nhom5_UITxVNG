extends TwoFoxState


func enter(_previous: StringName) -> void:
	fox.visual.play_loop(&"Idle")


func physics_update(delta: float) -> void:
	fox.apply_gravity(delta)
	fox.move_toward_direction(Vector3.ZERO, delta)
	if try_ground_actions():
		return
	if not fox.get_move_direction().is_zero_approx():
		state_machine.transition_to(&"Run")
