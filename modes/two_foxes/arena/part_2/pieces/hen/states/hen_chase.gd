extends HenState
## Rượt đứa đang ôm trứng.


func physics_update(delta: float) -> void:
	var thief := hen.egg.get_thief()
	var distance := hen.distance_to_thief()
	hen.egg.warn(distance)
	hen.run_toward(thief.global_position, hen.far_speed if distance > hen.far_distance else hen.speed, delta)
	if distance <= hen.peck_range and not thief.is_off_ground():
		state_machine.transition_to(&"Peck")
