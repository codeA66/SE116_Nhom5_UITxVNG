extends TwoFoxState
## Bị húc văng: trượt theo cú húc rồi choáng. Văng ra khỏi mép thì bạn vẫn cứu được.

var _elapsed: float = 0.0


func enter(_previous: StringName) -> void:
	_elapsed = 0.0
	fox.velocity.x = fox.knockback.x
	fox.velocity.z = fox.knockback.z
	fox.face_instantly(-fox.knockback)
	fox.visual.play_hurt()
	fox.sfx.play(&"hurt")


func physics_update(delta: float) -> void:
	_elapsed += delta
	fox.apply_gravity(delta)
	var slide := Vector3(fox.velocity.x, 0.0, fox.velocity.z).move_toward(Vector3.ZERO, fox.tuning.stun_brake * delta)
	fox.velocity.x = slide.x
	fox.velocity.z = slide.z
	if not fox.has_ground():
		fox.leave_ground()
	elif _elapsed >= fox.tuning.stun_time:
		to_ground_state()
