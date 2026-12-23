extends ShellBeetleState
## Ngửa bụng: trượt theo cú hất (có thể trượt luôn xuống vực), chém một nhát là xong.

const TURN_TIME := 0.18

var _elapsed: float = 0.0


func enter(_previous: StringName) -> void:
	_elapsed = 0.0
	beetle.wind_receiver.wind_multiplier = beetle.data.flipped_wind_multiplier
	beetle.beetle_anim.play(&"Attack", 0.05, 1.8)
	beetle.sfx.play(&"flip")
	ScreenShake.add_trauma(0.25)


func exit() -> void:
	beetle.wind_receiver.wind_multiplier = beetle.data.shell_wind_multiplier
	beetle.shape_model.transform = Transform3D.IDENTITY


func physics_update(delta: float) -> void:
	_elapsed += delta
	beetle.apply_gravity(delta)
	beetle.slide = beetle.slide.move_toward(Vector3.ZERO, beetle.data.slide_friction * delta)
	beetle.velocity.x = beetle.slide.x
	beetle.velocity.z = beetle.slide.z
	var left := beetle.data.flipped_time - _elapsed
	var turn := minf(minf(_elapsed, left) / TURN_TIME, 1.0)
	# Lắc lư trên mai; sắp lật dậy thì lắc mạnh để báo trước
	var rock := sin(_elapsed * 11.0) * (0.12 if left > 0.8 else 0.3)
	beetle.shape_model.rotation.z = PI * turn + rock
	beetle.shape_model.position.y = 0.95 * turn + sin(minf(_elapsed / 0.35, 1.0) * PI) * 0.7
	if not beetle.beetle_anim.is_playing():
		beetle.beetle_anim.play(&"Attack", 0.05, 1.8)
	if left <= 0.0:
		state_machine.transition_to(&"Chase")
