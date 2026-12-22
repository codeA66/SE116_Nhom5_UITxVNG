extends EnemyState
## Chiêu 1 Vân Hùng Linh Thủ: Chưởng Gió Móng Vuốt.
## - Pha 1: cào 2 nhịp (wave_width 4.0, wave_range 14.5).
## - Pha 2: nâng cấp cào 4 nhịp, GIỮ NGUYÊN tốc độ, slash dài/rộng hơn một chút (wave_width 5.2, wave_range 18.5).
## - Toàn bộ lưỡi gió bắn ra dùng `BearGaleWave` -> người chơi dùng chiêu E phản lại thành đạn cam!

enum Phase { ANTICIPATION, SWIPE, RECOVER }

const SWIPE_STRIKE_CLIP_TIME: float = 0.62
const SWIPE_FOLLOWUP_END_CLIP_TIME: float = 1.38
const SWIPE_FINAL_END_CLIP_TIME: float = 1.84

var _bear: WindBear
var _anim: AnimationPlayer
var _skill: WindBeastSkill
var _phase: Phase = Phase.ANTICIPATION
var _timer: float = 0.0
var _ant_duration: float = 0.56
var _aim_dir: Vector3 = Vector3.BACK
var _swipes_done: int = 0
var _total_swipes: int = 2
var _wave_width: float = 4.0
var _wave_range: float = 14.5
var _active_clip: StringName = &"Bear_Attack2"
var _wave_fired_in_swipe: bool = false


func enter(_previous: StringName) -> void:
	_bear = enemy as WindBear
	_anim = _bear.animation_player()
	_skill = _bear.pending_skill as WindBeastSkill
	if _skill == null:
		state_machine.transition_to(&"Idle")
		return
	_swipes_done = 0
	_total_swipes = _bear.get_gale_swipe_count(_skill)
	_wave_width = _bear.get_gale_wave_width(_skill)
	_wave_range = _bear.get_gale_wave_range(_skill)
	_aim_dir = _aim_direction()
	_bear.face_instantly(_aim_dir)
	_bear.velocity.x = 0.0
	_bear.velocity.z = 0.0
	_begin_anticipation()


func exit() -> void:
	if _anim != null:
		_anim.speed_scale = 1.0
	if _bear == null:
		return
	_bear.stop_sfx(&"gale_charge")
	_bear.fx.hide_telegraph()
	_bear.vfx.set_claw_charge(0.0)


func is_actively_attacking() -> bool:
	return _phase == Phase.SWIPE


func physics_update(delta: float) -> void:
	_bear.apply_gravity(delta)
	_bear.velocity.x = move_toward(_bear.velocity.x, 0.0, 22.0 * delta)
	_bear.velocity.z = move_toward(_bear.velocity.z, 0.0, 22.0 * delta)
	_bear.move_and_slide()

	var pace := _bear.pace_scale()
	_timer += delta

	match _phase:
		Phase.ANTICIPATION:
			var u := clampf(_timer / maxf(_ant_duration, 0.05), 0.0, 1.0)
			if u <= _skill.track_ratio and _bear.has_target():
				var turn_rate := 6.5 if _swipes_done == 0 else 8.5
				_aim_dir = _aim_dir.lerp(_aim_direction(), clampf(delta * turn_rate, 0.0, 1.0)).normalized()
				_bear.face_instantly(_aim_dir)
			_bear.vfx.set_claw_charge(lerpf(0.35 if _swipes_done == 0 else 0.55, 1.45, u))
			if _timer >= _ant_duration:
				_start_swipe()

		Phase.SWIPE:
			var clip_len := _anim.get_animation(_active_clip).length if _anim.has_animation(_active_clip) else 2.25
			var in_clip := _anim.current_animation == _active_clip
			var pos_t := _anim.current_animation_position if in_clip else clip_len
			if not _wave_fired_in_swipe and pos_t >= SWIPE_STRIKE_CLIP_TIME:
				_wave_fired_in_swipe = true
				_fire_claw_wave(_swipes_done)

			var is_last := (_swipes_done + 1) >= _total_swipes
			var target_end := SWIPE_FINAL_END_CLIP_TIME if is_last else SWIPE_FOLLOWUP_END_CLIP_TIME
			if not in_clip or not _anim.is_playing() or pos_t >= minf(target_end, clip_len - 0.04):
				if not _wave_fired_in_swipe:
					_wave_fired_in_swipe = true
					_fire_claw_wave(_swipes_done)
				_swipes_done += 1
				if _swipes_done < _total_swipes:
					_begin_anticipation()
				else:
					_begin_recover()

		Phase.RECOVER:
			var rec_dur := maxf(_skill.recover_time / pace, 0.22)
			_bear.vfx.set_claw_charge(lerpf(0.75, 0.0, clampf(_timer / rec_dur, 0.0, 1.0)))
			if _timer >= rec_dur:
				_bear.complete_skill(_skill, true)
				if not _bear.is_previewing_move():
					if _bear.consume_pending_phase_transition():
						return
					state_machine.transition_to(_bear.chase_state if _bear.has_target() else &"Idle")


func _begin_anticipation() -> void:
	_phase = Phase.ANTICIPATION
	_timer = 0.0
	var pace := _bear.pace_scale()
	if _swipes_done == 0:
		_ant_duration = maxf(_skill.anticipation_time / pace, 0.20)
	else:
		var follow_base := _skill.followup_anticipation_time if _skill.followup_anticipation_time > 0.0 else _skill.anticipation_time * 0.72
		_ant_duration = maxf(follow_base / pace, 0.18)
	var ant_clip: StringName = _skill.anticipation_animation if not _skill.anticipation_animation.is_empty() else &"Bear_IdleCombat"
	_bear.play_action(ant_clip, 1.0, 0.14)
	_bear.play_sfx(&"gale_charge", 0.0, 0.06 if _swipes_done > 0 else 0.0)
	_bear.vfx.set_claw_charge(0.35 if _swipes_done == 0 else 0.55)


func _start_swipe() -> void:
	_phase = Phase.SWIPE
	_timer = 0.0
	_wave_fired_in_swipe = false
	_active_clip = &"Bear_Attack2" if _swipes_done % 2 == 0 else &"Bear_Attack1"
	if _swipes_done == 0 and not _skill.animation.is_empty():
		_active_clip = _skill.animation
	_bear.play_action(_active_clip, _skill.anim_speed * _bear.pace_scale(), 0.08)
	_bear.velocity.x = _aim_dir.x * 4.8
	_bear.velocity.z = _aim_dir.z * 4.8


func _fire_claw_wave(swipe_idx: int) -> void:
	ScreenShake.add_trauma(_skill.camera_trauma)
	var origin := _bear.global_position + _aim_dir * 2.5 + Vector3(0.0, 1.0, 0.0)
	_bear.play_sfx_at(&"gale_swipe_wave", origin, 0.0, 0.07 if swipe_idx % 2 == 1 else 0.0)
	var tilt := 0.24 if swipe_idx % 2 == 0 else -0.24
	_bear.spawn_gale_wave(
		origin, _aim_dir, _skill.wave_speed, _wave_range,
		_wave_width, _skill.wave_height, _skill.damage, _skill.knockback,
		_skill.vfx_color_primary, _skill.vfx_color_secondary, tilt
	)
	_bear.fx.spawn_wind_shard_burst(
		_bear.global_position + _aim_dir * 2.1 + Vector3(0.0, 1.15, 0.0),
		_aim_dir, 9, 10.5, 0.34, _skill.vfx_color_secondary, 0.95, 1.65
	)
	_bear.fx.spawn_impact_burst(
		_bear.global_position + _aim_dir * 2.2,
		5, 4.4, 0.30, _skill.vfx_color_secondary, 0.55, 1.15
	)


func _begin_recover() -> void:
	_phase = Phase.RECOVER
	_timer = 0.0
	_bear.play_anim(&"Idle")


func _aim_direction() -> Vector3:
	if _bear.has_target():
		var d := (_bear.target.global_position - _bear.global_position).slide(Vector3.UP)
		if d.length_squared() > 0.001:
			return d.normalized()
	return _bear.forward_flat()
