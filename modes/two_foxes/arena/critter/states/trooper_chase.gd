extends ShieldTrooperState


func enter(_previous: StringName) -> void:
	trooper.anim.play(&"Walk", 0.1, 2.2)


func physics_update(delta: float) -> void:
	trooper.apply_gravity(delta)
	var fox := trooper.pick_target()
	if fox == null:
		trooper.move_toward_direction(Vector3.ZERO, delta)
		return
	var direction := trooper.direction_to(fox)
	if trooper.can_charge() and trooper.distance_to(fox) <= trooper.data.charge_range:
		state_machine.transition_to(&"Windup")
		return
	if trooper.has_ground_ahead(direction):
		trooper.move_toward_direction(direction, delta)
	else:
		trooper.move_toward_direction(Vector3.ZERO, delta)
		trooper.face_direction(direction, delta)
