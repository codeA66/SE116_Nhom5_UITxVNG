extends TwoFoxState


func enter(_previous: StringName) -> void:
	fox.visual.play_loop(&"Run")


func physics_update(delta: float) -> void:
	var direction := fox.get_move_direction()
	fox.apply_gravity(delta)
	fox.move_toward_direction(direction, delta)
	if try_ground_actions():
		return
	if direction.is_zero_approx():
		state_machine.transition_to(&"Idle")
