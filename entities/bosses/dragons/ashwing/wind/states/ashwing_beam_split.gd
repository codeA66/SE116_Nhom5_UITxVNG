class_name AshwingBeamSplit
extends EnemyState
## Đòn Attack 4: giữ nguyên file GLB attack_4 cho Phase 2, tự điều tiết tốc độ ở code:
## ngẩng đầu chậm ngắm Player + gồng cầu lõi -> khóa 0.3s -> há mồm giữ tia beam chạm tường 2.0s;
## trúng thì tắt ngay (0 tách orb), trượt hết 2.0s tách 4 cục trắng xoáy cong đuổi từ tường.

const CLIP: StringName = &"attack_4"
const LOCK_POS: float = 1.00
const FIRE_POS: float = 1.48
const HOLD_START: float = 1.50
const HOLD_END: float = 3.50
const END_POS: float = 4.60

enum BeamPhase { TRACK_LIFT, LOCK_HOLD, FIRE, HOLD_BEAM, RECOVER }

var _drake: AshwingDrake
var _anim: AnimationPlayer
var _phase: BeamPhase = BeamPhase.TRACK_LIFT
var _hold_left: float = 0.0
var _fired: bool = false
var _locked_aim_pos: Vector3 = Vector3.ZERO


func enter(_previous: StringName) -> void:
	_drake = enemy as AshwingDrake
	_anim = _drake.animation_player()
	_phase = BeamPhase.TRACK_LIFT
	_fired = false
	_drake.velocity = Vector3.ZERO
	var d := _drake.phase1_data
	_hold_left = d.beam_lock_hold
	_locked_aim_pos = _drake.target.global_position if is_instance_valid(_drake.target) else _drake.global_position + _drake.get_facing_direction() * 8.0
	_drake.play_action(CLIP, 1.0, 0.10)
	_anim.speed_scale = d.beam_anticipation_speed
	_drake.play_sfx(&"beam_charge")


func exit() -> void:
	if _anim != null:
		_anim.speed_scale = 1.0
	if is_instance_valid(_drake):
		_drake.stop_sfx(&"beam_charge")
		if _drake.wind_field != null:
			_drake.wind_field.beam.hide_beam_charge()


func physics_update(delta: float) -> void:
	if _drake == null or _drake.is_dead():
		return
	_drake.apply_gravity(delta)
	_drake.velocity.x = 0.0
	_drake.velocity.z = 0.0

	var d := _drake.phase1_data
	var pos_t := _anim.current_animation_position if _anim.current_animation == CLIP else END_POS
	var mouth := _drake.get_mouth_charge_position()

	match _phase:
		BeamPhase.TRACK_LIFT:
			_anim.speed_scale = d.beam_anticipation_speed
			_drake.turn_toward_target(delta, 1.35)
			if is_instance_valid(_drake.target):
				_locked_aim_pos = _drake.target.global_position
			_drake.wind_field.beam.show_beam_charge(mouth, delta)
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
				_anim.speed_scale = 1.85
		BeamPhase.FIRE:
			_anim.speed_scale = 1.85
			if not _fired:
				_drake.wind_field.beam.show_beam_charge(mouth, delta)
			if not _fired and pos_t >= FIRE_POS:
				_fired = true
				var origin := _drake.get_mouth_beam_origin()
				var facing := _drake.get_facing_direction()
				var flat_dir := (_locked_aim_pos - origin).slide(Vector3.UP)
				if flat_dir.length_squared() < 0.05:
					flat_dir = facing
				else:
					flat_dir = flat_dir.normalized()
					var yaw_diff := wrapf(atan2(flat_dir.x, flat_dir.z) - atan2(facing.x, facing.z), -PI, PI)
					var clamped_yaw := atan2(facing.x, facing.z) + clampf(yaw_diff, -deg_to_rad(7.0), deg_to_rad(7.0))
					flat_dir = Vector3(sin(clamped_yaw), 0.0, cos(clamped_yaw))
				_drake.wind_field.beam.fire_wind_beam(origin, flat_dir)
			elif _fired:
				_drake.wind_field.beam.update_beam_origin(_drake.get_mouth_beam_origin())
			if pos_t >= HOLD_START:
				_phase = BeamPhase.HOLD_BEAM
				_anim.speed_scale = (HOLD_END - HOLD_START) / maxf(d.beam_hold_duration, 0.25)
		BeamPhase.HOLD_BEAM:
			_anim.speed_scale = (HOLD_END - HOLD_START) / maxf(d.beam_hold_duration, 0.25)
			_drake.wind_field.beam.update_beam_origin(_drake.get_mouth_beam_origin())
			if not _drake.wind_field.beam._beam_active or pos_t >= HOLD_END:
				_phase = BeamPhase.RECOVER
				_anim.speed_scale = 1.6
		BeamPhase.RECOVER:
			_anim.speed_scale = 1.6
			if _anim.current_animation != CLIP or pos_t >= END_POS - 0.05:
				_drake.play_anim(&"Idle")
				_drake.finish_phase1_move()
