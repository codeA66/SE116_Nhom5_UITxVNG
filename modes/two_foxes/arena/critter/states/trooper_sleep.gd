extends ShieldTrooperState
## Đứng sẵn trong phòng, cáo tới gần mới dậy.


func enter(_previous: StringName) -> void:
	trooper.anim.play(&"Walk", 0.1, 0.35)


func physics_update(delta: float) -> void:
	trooper.apply_gravity(delta)
	trooper.move_toward_direction(Vector3.ZERO, delta)
	for fox: TwoFox in trooper.foxes:
		if trooper.distance_to(fox) <= trooper.data.wake_range:
			state_machine.transition_to(&"Chase")
			return
