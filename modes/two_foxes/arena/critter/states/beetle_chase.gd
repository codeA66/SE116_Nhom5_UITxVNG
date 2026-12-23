extends ShellBeetleState


func enter(_previous: StringName) -> void:
	beetle.beetle_anim.play(&"Idle", 0.1, 2.2)


func physics_update(delta: float) -> void:
	beetle.apply_gravity(delta)
	var fox := beetle.pick_target()
	if fox == null:
		beetle.move_toward_direction(Vector3.ZERO, delta)
		return
	var direction := beetle.direction_to(fox)
	if beetle.can_charge() and beetle.distance_to(fox) <= beetle.data.charge_range:
		state_machine.transition_to(&"Windup")
		return
	if beetle.has_ground_ahead(direction):
		beetle.move_toward_direction(direction, delta)
	else:
		beetle.move_toward_direction(Vector3.ZERO, delta)
		beetle.face_direction(direction, delta)
