extends TwoFoxState
## Đu: bạn ghì làm trục, mình bay vòng quanh theo dây rồi đáp xuống chỗ có đất.

## Chưa rời mép đủ lâu thì chưa xét đáp, không thì vừa bước ra đã dính lại mép cũ
const MIN_AIR_TIME := 0.12
## Bị vật cản chặn còn dưới tỉ lệ này của quãng cần đi thì mất đà
const BLOCKED_RATIO := 0.35
const MIN_RADIUS := 1.2

var _angle: float = 0.0
var _spin: float = 1.0
var _speed: float = 0.0
var _radius: float = 0.0
var _floor_y: float = 0.0
var _elapsed: float = 0.0
var _last_position: Vector3
var _expected_step: float = 0.0


func enter(_previous: StringName) -> void:
	var offset := fox.global_position - fox.link.get_pivot(fox)
	offset.y = 0.0
	_radius = maxf(offset.length(), MIN_RADIUS)
	_angle = atan2(offset.z, offset.x)
	var along := fox.velocity.dot(_tangent())
	_spin = 1.0 if along >= 0.0 else -1.0
	_speed = clampf(absf(along), fox.tuning.swing_launch_speed, fox.tuning.swing_max_speed)
	_floor_y = fox.link.get_partner(fox).global_position.y
	_elapsed = 0.0
	_expected_step = 0.0
	_last_position = fox.global_position
	fox.external_forces_enabled = false
	fox.wind_receiver.clear_push()
	fox.wind_receiver.pushed.connect(_on_gust)
	fox.visual.play_swing()
	fox.sfx.play(&"swing_rope")
	fox.swing_started.emit()


func exit() -> void:
	fox.external_forces_enabled = true
	fox.wind_receiver.clear_push()
	fox.wind_receiver.pushed.disconnect(_on_gust)


func takes_rope_pull() -> bool:
	return false


func is_off_ground() -> bool:
	return true


func physics_update(delta: float) -> void:
	_elapsed += delta
	var partner := fox.link.get_partner(fox)
	if partner.is_off_ground():
		state_machine.transition_to(&"Plunge")
		return
	if _elapsed > MIN_AIR_TIME and _try_land():
		return
	var moved := fox.global_position - _last_position
	moved.y = 0.0
	var blocked := _expected_step > 0.0 and moved.length() < _expected_step * BLOCKED_RATIO
	if not partner.is_anchored() or blocked or _elapsed > fox.tuning.swing_max_time or _speed < fox.tuning.swing_min_speed:
		state_machine.transition_to(&"Hang")
		return
	_advance(delta)


func _advance(delta: float) -> void:
	var tuning := fox.tuning
	_speed += fox.get_move_direction().dot(_tangent() * _spin) * tuning.swing_steer_accel * delta
	_speed = minf(_speed - tuning.swing_drag * delta, tuning.swing_max_speed)
	_radius = move_toward(_radius, fox.link.get_free_length(fox), tuning.swing_extend_speed * delta)
	_angle += _spin * _speed / _radius * delta
	var target := fox.link.get_pivot(fox) + Vector3(cos(_angle), 0.0, sin(_angle)) * _radius
	target.y = _floor_y + 0.12 + tuning.swing_hop * sin(minf(_elapsed / 0.9, 1.0) * PI)
	_last_position = fox.global_position
	var step := target - fox.global_position
	fox.velocity = (step / delta).limit_length(tuning.swing_max_speed * 1.8)
	_expected_step = Vector2(step.x, step.z).length()
	fox.face_direction(_tangent() * _spin, delta)


func _try_land() -> bool:
	var ground := fox.link.find_ground(fox.global_position, _floor_y)
	if not ground.is_finite():
		return false
	fox.global_position.y = ground.y + 0.02
	fox.velocity = _tangent() * _spin * _speed * 0.6
	fox.sfx.play(&"land")
	fox.swing_landed.emit()
	state_machine.transition_to(&"Run")
	return true


## Hướng tiếp tuyến khi góc tăng
func _tangent() -> Vector3:
	return Vector3(-sin(_angle), 0.0, cos(_angle))


func _on_gust(impulse: Vector3) -> void:
	_speed = minf(_speed + impulse.dot(_tangent() * _spin) * fox.tuning.swing_gust_gain, fox.tuning.swing_max_speed)
	_elapsed = minf(_elapsed, fox.tuning.swing_max_time * 0.4)
