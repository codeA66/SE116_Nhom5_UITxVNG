extends ShellBeetleState
## Đứng sẵn trong phòng, cáo tới gần mới dậy.


func enter(_previous: StringName) -> void:
	beetle.beetle_anim.play(&"Idle", 0.1, 0.35)


func physics_update(delta: float) -> void:
	beetle.apply_gravity(delta)
	beetle.move_toward_direction(Vector3.ZERO, delta)
	for fox: TwoFox in beetle.foxes:
		if beetle.distance_to(fox) <= beetle.data.wake_range:
			state_machine.transition_to(&"Chase")
			return
