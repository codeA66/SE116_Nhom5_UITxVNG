class_name AshwingP2SweepBeam
extends EnemyState
## Đòn Phase 2 P2-2: Bắn 3 đợt beam theo dõi vị trí Player trước mỗi phát; đợt 2 & 3 windup nhanh hơn, chỉ đợt cuối tách 10 ribbon orbs.

const CLIP: StringName = &"attack_4"
const LOCK_POS: float = 1.00
const FIRE_POS: float = 1.48
const HOLD_START: float = 1.50
const HOLD_END: float = 3.50
const END_POS: float = 4.60
const P2_DATA := preload("res://entities/bosses/dragons/ashwing/phase/attacks/ashwing_phase2_data.gd")

enum BeamPhase { TRACK_LIFT, LOCK_HOLD, FIRE, HOLD_BEAM, RECOVER }

var _drake: AshwingDrake
var _anim: AnimationPlayer
var _phase: BeamPhase = BeamPhase.TRACK_LIFT
var _hold_left: float = 0.0
var _fired: bool = false
var _shot_index: int = 0
var _total_shots: int = 3
var _shots_fired_total: int = 0
var _locked_aim_pos: Vector3 = Vector3.ZERO


func enter(_previous: StringName) -> void:
	_drake = enemy as AshwingDrake
	_anim = _drake.animation_player()
	_drake.velocity = Vector3.ZERO
	var p2: P2_DATA = _drake.phase2_data
	_total_shots = maxi(p2.p2_beam_burst_count, 1) if p2 != null else 3
	_shots_fired_total = 0
	_begin_shot(0)


func exit() -> void:
	if _anim != null:
		_anim.speed_scale = 1.0
	if is_instance_valid(_drake):
		_drake.stop_sfx(&"beam_charge")
		if _drake.wind_field != null:
			_drake.wind_field.beam.hide_beam_charge()


func get_shots_fired_count() -> int:
	return _shots_fired_total


func get_current_shot_index() -> int:
	return _shot_index


func _begin_shot(shot_idx: int) -> void:
	_shot_index = shot_idx
	_phase = BeamPhase.TRACK_LIFT
	_fired = false
	var d := _drake.phase1_data
	var p2: P2_DATA = _drake.phase2_data
	_hold_left = d.beam_lock_hold if shot_idx == 0 else p2.p2_beam_followup_lock_hold
	_locked_aim_pos = _drake.target.global_position if is_instance_valid(_drake.target) else _drake.global_position + _drake.get_facing_direction() * 8.0
	_drake.play_action(CLIP, 1.0, 0.10)
	_anim.seek(0.0, true)
	_anim.speed_scale = _windup_speed(d, p2)
	_drake.play_sfx(&"beam_charge", 0.0, float(shot_idx) * 0.06)


func _windup_speed(d: AshwingPhase1Data, p2: P2_DATA) -> float:
	if _shot_index == 0 or p2 == null:
		return d.beam_anticipation_speed
	return maxf(p2.p2_beam_followup_anticipation_speed, 0.5)


func physics_update(delta: float) -> void:
	if _drake == null or _drake.is_dead():
		return
	_drake.apply_gravity(delta)
	_drake.velocity.x = 0.0
	_drake.velocity.z = 0.0

	var d := _drake.phase1_data
	var p2: P2_DATA = _drake.phase2_data
	var pos_t := _anim.current_animation_position if _anim.current_animation == CLIP else END_POS
	var mouth := _drake.get_mouth_charge_position()

	match _phase:
		BeamPhase.TRACK_LIFT:
			_anim.speed_scale = _windup_speed(d, p2)
			_drake.turn_toward_target(delta, 1.45 if _shot_index == 0 else 3.2)
			if is_instance_valid(_drake.target):
				_locked_aim_pos = _drake.target.global_position
			_drake.wind_field.beam.show_beam_charge(mouth, delta * (1.0 if _shot_index == 0 else 1.5))
			if pos_t >= LOCK_POS:
				_anim.seek(LOCK_POS, true)
				_anim.speed_scale = 0.0
				_phase = BeamPhase.LOCK_HOLD
		BeamPhase.LOCK_HOLD:
			_anim.speed_scale = 0.0
			_drake.wind_field.beam.show_beam_charge(mouth, delta * 1.6)
			_hold_left -= delta
			if _hold_left <= 0.0:
				_phase = BeamPhase.FIRE
				_anim.speed_scale = 1.85 if _shot_index == 0 else 2.25
		BeamPhase.FIRE:
			_anim.speed_scale = 1.85 if _shot_index == 0 else 2.25
			if not _fired:
				_drake.wind_field.beam.show_beam_charge(mouth, delta)
			if not _fired and pos_t >= FIRE_POS:
				_fired = true
				_shots_fired_total += 1
				var origin := _drake.get_mouth_beam_origin()
				var facing := _drake.get_facing_direction()
				var flat_dir := (_locked_aim_pos - origin).slide(Vector3.UP)
				if flat_dir.length_squared() < 0.05:
					flat_dir = facing
				else:
					flat_dir = flat_dir.normalized()
					var max_yaw := deg_to_rad(7.0 if _shot_index == 0 else 14.0)
					var yaw_diff := wrapf(atan2(flat_dir.x, flat_dir.z) - atan2(facing.x, facing.z), -PI, PI)
					var clamped_yaw := atan2(facing.x, facing.z) + clampf(yaw_diff, -max_yaw, max_yaw)
					flat_dir = Vector3(sin(clamped_yaw), 0.0, cos(clamped_yaw))
				var is_final := _shot_index >= _total_shots - 1
				var hold_dur := p2.p2_beam_hold_duration if is_final else p2.p2_beam_early_hold_duration
				_drake.wind_field.beam.fire_phase2_wind_beam(origin, flat_dir, p2, is_final, hold_dur)
			elif _fired:
				_drake.wind_field.beam.update_beam_origin(_drake.get_mouth_beam_origin())
			if pos_t >= HOLD_START:
				var is_final := _shot_index >= _total_shots - 1
				var hold_dur := p2.p2_beam_hold_duration if is_final else p2.p2_beam_early_hold_duration
				_phase = BeamPhase.HOLD_BEAM
				_anim.speed_scale = (HOLD_END - HOLD_START) / maxf(hold_dur, 0.25)
		BeamPhase.HOLD_BEAM:
			var is_final := _shot_index >= _total_shots - 1
			var hold_dur := p2.p2_beam_hold_duration if is_final else p2.p2_beam_early_hold_duration
			_anim.speed_scale = (HOLD_END - HOLD_START) / maxf(hold_dur, 0.25)
			_drake.wind_field.beam.update_beam_origin(_drake.get_mouth_beam_origin())
			if not _drake.wind_field.beam._beam_active:
				if _shot_index < _total_shots - 1:
					_begin_shot(_shot_index + 1)
				else:
					_phase = BeamPhase.RECOVER
					_anim.speed_scale = 1.6
		BeamPhase.RECOVER:
			_anim.speed_scale = 1.6
			if _anim.current_animation != CLIP or pos_t >= END_POS - 0.05:
				_drake.play_anim(&"Idle")
				_drake.finish_phase2_move()
