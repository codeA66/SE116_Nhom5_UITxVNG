class_name AshwingBiteCone
extends EnemyState
## Đòn Bite nâng cấp: kéo dài pha ngẩng đầu gồng cầu xoáy cố định kích thước -> dừng 0.2s trên đỉnh -> ngoạm xuống đất bung sóng gió hình nón.

const CLIP: StringName = &"bite"
const PEAK_POS: float = 0.333
const SLAM_POS: float = 0.50

enum BitePhase { LIFT, HOLD, SNAP, RECOVER }

var _drake: AshwingDrake
var _anim: AnimationPlayer
var _phase: BitePhase = BitePhase.LIFT
var _hold_left: float = 0.0
var _cone_fired: bool = false
var _clip_len: float = 1.20


func enter(_previous: StringName) -> void:
	_drake = enemy as AshwingDrake
	_anim = _drake.animation_player()
	_phase = BitePhase.LIFT
	_cone_fired = false
	_drake.velocity = Vector3.ZERO
	var d := _drake.phase1_data
	_hold_left = d.bite_peak_hold
	_clip_len = _anim.get_animation(CLIP).length if _anim.has_animation(CLIP) else 1.20
	_drake.play_action(CLIP, 1.0, 0.08)
	_anim.speed_scale = d.bite_anticipation_speed
	_drake.play_sfx(&"bite_charge")


func exit() -> void:
	if _anim != null:
		_anim.speed_scale = 1.0
	if is_instance_valid(_drake):
		_drake.stop_sfx(&"bite_charge")
		if _drake.wind_field != null:
			_drake.wind_field.beam.hide_bite_charge()


func physics_update(delta: float) -> void:
	if _drake == null or _drake.is_dead():
		return
	_drake.apply_gravity(delta)
	_drake.velocity.x = 0.0
	_drake.velocity.z = 0.0

	var d := _drake.phase1_data
	var pos_t := _anim.current_animation_position if _anim.current_animation == CLIP else _clip_len
	var mouth := _drake.get_mouth_charge_position()

	match _phase:
		BitePhase.LIFT:
			_drake.turn_toward_target(delta, 1.15)
			_anim.speed_scale = d.bite_anticipation_speed
			_drake.wind_field.beam.show_bite_charge(mouth, delta)
			_drake.wind_field.steer_player_wind(_drake.global_position, d.bite_charge_pull_radius, d.bite_charge_pull_speed, delta)
			if pos_t >= PEAK_POS:
				_anim.seek(PEAK_POS, true)
				_anim.speed_scale = 0.0
				_phase = BitePhase.HOLD
		BitePhase.HOLD:
			_anim.speed_scale = 0.0
			_drake.wind_field.beam.show_bite_charge(mouth, delta * 1.4)
			_drake.wind_field.steer_player_wind(_drake.global_position, d.bite_charge_pull_radius, d.bite_charge_pull_speed, delta)
			_hold_left -= delta
			if _hold_left <= 0.0:
				_phase = BitePhase.SNAP
				_anim.speed_scale = d.bite_snap_speed
		BitePhase.SNAP:
			_anim.speed_scale = d.bite_snap_speed
			if not _cone_fired:
				_drake.wind_field.beam.show_bite_charge(mouth, delta)
			if not _cone_fired and pos_t >= SLAM_POS:
				_cone_fired = true
				_drake.wind_field.beam.fire_bite_cone(mouth, _drake.get_facing_direction())
			if pos_t >= 0.72:
				_phase = BitePhase.RECOVER
				_anim.speed_scale = 0.85
		BitePhase.RECOVER:
			_anim.speed_scale = 0.85
			if _anim.current_animation != CLIP or pos_t >= _clip_len - 0.04:
				_drake.finish_phase1_move()
