extends TwoFoxState
## Thổi gió: đẩy mọi thứ trước mặt, kể cả bạn mình. Thổi trúng bạn đang đu thì bạn bay nhanh hơn.

@export var data: WindBlastData

var _elapsed: float = 0.0
var _blasted: bool = false


func enter(_previous: StringName) -> void:
	_elapsed = 0.0
	_blasted = false
	var aim := fox.input.get_aim_direction()
	fox.face_instantly(aim if not aim.is_zero_approx() else fox.get_move_direction())
	fox.wind_blast.begin_charge(data)
	fox.visual.play_strike(0, data.anim_speed)


func exit() -> void:
	if fox.wind_blast.is_active():
		fox.wind_blast.deactivate()


func physics_update(delta: float) -> void:
	_elapsed += delta
	fox.apply_gravity(delta)
	fox.move_toward_direction(Vector3.ZERO, delta)
	if not fox.has_ground():
		fox.leave_ground()
		return
	if not _blasted and _elapsed >= data.active_start:
		_blasted = true
		fox.wind_blast.activate(data)
	elif fox.wind_blast.is_active() and _elapsed >= data.active_start + data.active_time:
		fox.wind_blast.deactivate()
	if _elapsed >= data.duration:
		to_ground_state()
