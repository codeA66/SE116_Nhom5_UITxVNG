class_name TwoFoxWhirl
extends TwoFoxState
## Chạy vòng quanh bạn đang ghì để lấy đà: giữ phím đi nào cũng được, càng chạy càng nhanh.
## Bạn thả tay thì báo ra ngoài, món đồ trong màn quyết định quăng đi đâu.

signal released(runner: TwoFox, direction: Vector3, speed: float)

const MIN_RADIUS := 1.5

var speed: float = 0.0

var _angle: float = 0.0
var _spin: float = 1.0
var _radius: float = 0.0


func enter(_previous: StringName) -> void:
	var offset := fox.global_position - fox.link.get_partner(fox).global_position
	_radius = maxf(Vector2(offset.x, offset.z).length(), MIN_RADIUS)
	_angle = atan2(offset.z, offset.x)
	var along := fox.velocity.dot(_tangent())
	_spin = 1.0 if along >= 0.0 else -1.0
	speed = maxf(absf(along), fox.tuning.whirl_start_speed)
	fox.external_forces_enabled = false
	fox.visual.play_loop(&"Run")


func exit() -> void:
	fox.external_forces_enabled = true


func takes_rope_pull() -> bool:
	return false


func get_direction() -> Vector3:
	return _tangent() * _spin


func physics_update(delta: float) -> void:
	var partner := fox.link.get_partner(fox)
	if partner.is_off_ground():
		fox.leave_ground()
		return
	if not partner.is_anchored():
		var direction := get_direction()
		var launch_speed := speed
		to_ground_state()
		released.emit(fox, direction, launch_speed)
		return
	var tuning := fox.tuning
	var holding := not fox.get_move_direction().is_zero_approx()
	speed = move_toward(speed, tuning.whirl_max_speed if holding else 0.0, (tuning.whirl_accel if holding else tuning.whirl_brake) * delta)
	if speed < tuning.whirl_start_speed * 0.6:
		to_ground_state()
		return
	_radius = move_toward(_radius, fox.link.settings.length * tuning.whirl_radius_ratio, tuning.swing_extend_speed * delta)
	_angle += _spin * speed / _radius * delta
	var target := partner.global_position + Vector3(cos(_angle), 0.0, sin(_angle)) * _radius
	fox.velocity = ((target - fox.global_position) / delta).limit_length(tuning.whirl_max_speed * 1.8)
	fox.face_direction(get_direction(), delta)


func _tangent() -> Vector3:
	return Vector3(-sin(_angle), 0.0, cos(_angle))
