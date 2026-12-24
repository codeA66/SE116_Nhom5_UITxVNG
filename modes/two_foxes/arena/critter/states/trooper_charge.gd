extends ShieldTrooperState
## Húc thẳng, không nhìn vực. Hết đà thì đứng thở: lúc đó dễ quét nhất.

var _elapsed: float = 0.0
var _direction: Vector3
var _hit: Array[TwoFox] = []


func enter(_previous: StringName) -> void:
	_elapsed = 0.0
	_direction = trooper.get_facing_direction()
	_hit.clear()
	trooper.start_charge_cooldown()
	trooper.anim.play(&"Walk", 0.05, 4.0)
	trooper.sfx.play(&"charge")


func physics_update(delta: float) -> void:
	_elapsed += delta
	trooper.apply_gravity(delta)
	var data := trooper.data
	if _elapsed >= data.charge_time:
		trooper.move_toward_direction(Vector3.ZERO, delta)
		if _elapsed >= data.charge_time + data.recover_time:
			state_machine.transition_to(&"Chase")
		return
	trooper.velocity.x = _direction.x * data.charge_speed
	trooper.velocity.z = _direction.z * data.charge_speed
	for fox: TwoFox in trooper.foxes:
		if fox not in _hit and trooper.distance_to(fox) <= data.hit_radius:
			_hit.append(fox)
			if fox.stun(_direction * data.hit_push):
				ScreenShake.add_trauma(0.35)
