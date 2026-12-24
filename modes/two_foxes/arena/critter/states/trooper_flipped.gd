extends ShieldTrooperState
## Ngã sấp lên khiên của mình, trượt đi như ván (có thể trượt luôn xuống vực), chém một nhát là xong.

const TURN_TIME := 0.18

var _elapsed: float = 0.0


func enter(_previous: StringName) -> void:
	_elapsed = 0.0
	trooper.wind_receiver.wind_multiplier = trooper.data.flipped_wind_multiplier
	trooper.anim.play(&"Flail", 0.05)
	trooper.sfx.play(&"flip")
	ScreenShake.add_trauma(0.25)


func exit() -> void:
	trooper.wind_receiver.wind_multiplier = trooper.data.shield_wind_multiplier
	trooper.shape_model.transform = Transform3D.IDENTITY


func physics_update(delta: float) -> void:
	_elapsed += delta
	trooper.apply_gravity(delta)
	trooper.slide = trooper.slide.move_toward(Vector3.ZERO, trooper.data.slide_friction * delta)
	trooper.velocity.x = trooper.slide.x
	trooper.velocity.z = trooper.slide.z
	var left := trooper.data.flipped_time - _elapsed
	var turn := minf(minf(_elapsed, left) / TURN_TIME, 1.0)
	# Lắc lư trên khiên; sắp đứng dậy thì lắc mạnh để báo trước
	var rock := sin(_elapsed * 11.0) * (0.12 if left > 0.8 else 0.3)
	trooper.shape_model.basis = Basis(Vector3.RIGHT, PI * 0.5 * turn) * Basis(Vector3.UP, rock)
	trooper.shape_model.position = trooper.data.flipped_offset * turn \
			+ Vector3.UP * sin(minf(_elapsed / 0.35, 1.0) * PI) * 0.7
	if left <= 0.0:
		state_machine.transition_to(&"Chase")
