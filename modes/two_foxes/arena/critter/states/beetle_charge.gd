extends ShellBeetleState
## Húc thẳng, không nhìn vực. Hết đà thì đứng thở: lúc đó dễ quét nhất.

var _elapsed: float = 0.0
var _direction: Vector3
var _hit: Array[TwoFox] = []


func enter(_previous: StringName) -> void:
	_elapsed = 0.0
	_direction = beetle.get_facing_direction()
	_hit.clear()
	beetle.start_charge_cooldown()
	beetle.beetle_anim.play(&"Idle", 0.05, 4.0)
	beetle.sfx.play(&"charge")


func physics_update(delta: float) -> void:
	_elapsed += delta
	beetle.apply_gravity(delta)
	var data := beetle.data
	if _elapsed >= data.charge_time:
		beetle.move_toward_direction(Vector3.ZERO, delta)
		if _elapsed >= data.charge_time + data.recover_time:
			state_machine.transition_to(&"Chase")
		return
	beetle.velocity.x = _direction.x * data.charge_speed
	beetle.velocity.z = _direction.z * data.charge_speed
	for fox: TwoFox in beetle.foxes:
		if fox not in _hit and beetle.distance_to(fox) <= data.hit_radius:
			_hit.append(fox)
			if fox.stun(_direction * data.hit_push):
				ScreenShake.add_trauma(0.35)
