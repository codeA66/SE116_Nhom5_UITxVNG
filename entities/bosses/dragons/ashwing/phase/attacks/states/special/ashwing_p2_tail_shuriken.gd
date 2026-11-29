class_name AshwingP2TailShuriken
extends EnemyState
## Đòn Phase 2 P2-6: giữ nguyên hướng thân rồng, uốn đuôi mượt 360° bắn 4 phát Rasenshuriken, giữ 0.8s rồi trả đuôi về chậm.

const P2_DATA := preload("res://entities/bosses/dragons/ashwing/phase/attacks/ashwing_phase2_data.gd")

enum Phase { FIRING, FINISH_WAIT, RETURNING }

var _drake: AshwingDrake
var _phase: Phase = Phase.FIRING
var _shots_left: int = 0
var _shot_timer: float = 0.0


func enter(_previous: StringName) -> void:
	_drake = enemy as AshwingDrake
	var p2: P2_DATA = _drake.phase2_data
	_shots_left = maxi(p2.p2_tail_first_cast_shots, 1)
	_shot_timer = 0.0
	_phase = Phase.FIRING
	_drake.velocity = Vector3.ZERO
	_drake.play_anim(ANIM_IDLE)


func physics_update(delta: float) -> void:
	if _drake == null or _drake.is_dead():
		return
	_drake.apply_gravity(delta)
	_drake.velocity.x = 0.0
	_drake.velocity.z = 0.0
	var p2: P2_DATA = _drake.phase2_data
	var tail_fx := _drake.phase2_field.tail_fx if _drake.phase2_field != null else null

	match _phase:
		Phase.FIRING:
			if tail_fx != null and tail_fx.is_aiming_or_charging():
				return
			_shot_timer -= delta
			if _shot_timer <= 0.0 and _shots_left > 0:
				_shots_left -= 1
				_shot_timer = maxf(p2.p2_tail_first_cast_interval, 0.20)
				if tail_fx != null:
					tail_fx.fire_single_shot(p2, true)
				if _shots_left <= 0:
					_phase = Phase.FINISH_WAIT
		Phase.FINISH_WAIT:
			if tail_fx == null or not tail_fx.is_aiming_or_charging():
				# Sau 4 phát lần đầu bật đuôi tự động mỗi 10s, giữ đuôi 0.8s rồi mới trả về chậm.
				if _drake.phase2_field != null:
					_drake.phase2_field.set_autonomous_tail_enabled(true)
				if tail_fx != null:
					tail_fx.end_sequence_and_return(p2.p2_tail_hold_after_last)
				_phase = Phase.RETURNING
		Phase.RETURNING:
			if tail_fx == null or tail_fx.is_tail_idle():
				_drake.finish_phase2_move()
