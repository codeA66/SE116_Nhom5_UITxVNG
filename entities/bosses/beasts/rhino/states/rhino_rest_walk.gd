extends EnemyState
## Trạng thái nghỉ giữa 2 lần húc của Phong Tê Cổ Đại:
## - Nếu chưa diễn Intro mở màn thì chuyển ngay sang RhinoIntro
## - Đi bộ thường (`Walk`) tiến về phía player trong đúng `rest_walk_duration` (mặc định 2.0 giây)
## - Hết thời gian nghỉ thì lập tức vào đòn húc duy nhất (`RhinoGaleCharge`).

var _rhino: WindRhino
var _rest_timer: float = 0.0


func enter(_previous: StringName) -> void:
	_rhino = enemy as WindRhino
	_rest_timer = _rhino.get_rest_walk_duration()
	if _rhino.intro_pending():
		state_machine.transition_to(&"RhinoIntro")


func physics_update(delta: float) -> void:
	_rhino.apply_gravity(delta)
	if _rhino.should_give_up_chase():
		_rhino.forget_target()
		state_machine.transition_to(IDLE)
		return
	if _rhino.intro_pending():
		state_machine.transition_to(&"RhinoIntro")
		return

	_rest_timer -= delta
	var to_target := _rhino.direction_to_target()
	_rhino.face_direction(to_target, delta)

	var dist := _rhino.distance_to_target()
	if dist > _rhino.wildlife.approach_stop_distance:
		_rhino.play_anim(ANIM_WALK)
		_rhino.move_toward_direction(to_target, delta)
	else:
		_rhino.play_anim(ANIM_IDLE)
		_rhino.move_toward_direction(Vector3.ZERO, delta)

	if _rest_timer <= 0.0:
		_rhino.begin_charge_attack()
