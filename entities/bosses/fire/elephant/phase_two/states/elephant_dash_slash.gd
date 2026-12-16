extends EnemyState
## Chiêu Lướt nhanh · Tụ lực vòi chói sáng · Quật after-slash dung nham vàng-cam (4 lần) cho Voi Chiến Phase 2.
## Phase 1 Kind.CHARGE vẫn chạy ở SkillAttack; state này không bao giờ bắn ra tia sóng mặt đất.

enum SubPhase { PRE_CHARGE, DASH, CHARGE_HOLD, WHIP_SLASH, PAUSE, RECOVERY }

const SLASH_CLIP := &"attack"
const VFX_SCRIPT := preload("res://assets/vfx/enemies/fire/war_elephant/elephant_trunk_slash_vfx.gd")
const VFX_POOL_SIZE: int = 2

var _elephant: WarElephant
var _skill: ElephantSkill
var _data: ElephantDashSlashData
var _animation: AnimationPlayer
var _animation_mode: AnimationMixer.AnimationCallbackModeProcess
var _hit_center: Vector3
var _hit_size: Vector3
var _slash_attack: AttackData
var _slash_index: int = 0
var _sub_phase: SubPhase = SubPhase.PRE_CHARGE
var _sub_time: float = 0.0
var _pre_charge_duration: float = 0.45
var _ready_emitted: bool = false
var _glint_fired: bool = false
var _hitbox_left: float = 0.0
var _hold_frame: float = 0.62
var _whip_end_frame: float = 0.94
var _locked_heading: Vector3 = Vector3.BACK
var _trail_at: Vector3 = Vector3.ZERO
var _slash_vfx_pool: Array[ElephantTrunkSlashVfx] = []
var _vfx_cursor: int = 0
var _complete: bool = false


func enter(_previous: StringName) -> void:
	_elephant = enemy as WarElephant
	_skill = _elephant.pending_skill as ElephantSkill
	_data = _elephant.get_dash_slash_data()
	_animation = _elephant.animation_player()
	_animation_mode = _animation.callback_mode_process
	_animation.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_animation.speed_scale = 1.0
	_complete = false
	_hitbox_left = 0.0

	var hit := _elephant.attack_collision
	_hit_center = hit.position
	_hit_size = (hit.shape as BoxShape3D).size

	_slash_attack = _skill.duplicate() as AttackData
	_slash_attack.damage = _data.slash_damage
	_slash_attack.knockback = _data.slash_knockback

	_ensure_vfx_pool()
	_elephant.lava.set_target(_elephant.target as Player)
	_elephant.coat.set_coating(true, true, true)
	_elephant.coat.set_trunk_glow(true)
	_elephant.coat.set_trunk_glint_scale(_data.glint_scale)
	_elephant.play_sfx(&"molten_coat_ignite")
	_elephant.skill_started.emit(_skill)

	_elephant.face_instantly(_resolve_heading())
	_start_pre_charge(0)


func exit() -> void:
	if _animation != null:
		_animation.callback_mode_process = _animation_mode
	if _elephant != null:
		_elephant.hitbox.cancel()
		var hit := _elephant.attack_collision
		if hit != null:
			hit.position = _hit_center
			if hit.shape is BoxShape3D:
				(hit.shape as BoxShape3D).size = _hit_size
		_elephant.stop_sfx(&"p2_dash_burst")
		_elephant.stop_sfx(&"p2_trunk_energy_charge")
		_elephant.stop_sfx(&"trunk_windup")
		_elephant.coat.reset_trunk_charge()
		_elephant.coat.set_coating(false, false)
		_elephant.coat.set_trunk_glow(false)
		if _elephant.phase != null:
			_elephant.phase.set_charge_glow(0.0)
		_elephant.velocity.x = 0.0
		_elephant.velocity.z = 0.0
	if not _complete:
		for vfx: ElephantTrunkSlashVfx in _slash_vfx_pool:
			if is_instance_valid(vfx):
				vfx.cancel()
	if _elephant != null:
		_elephant.complete_skill(_skill, _complete)


func physics_update(delta: float) -> void:
	_elephant.apply_gravity(delta)
	_sub_time += delta

	if _hitbox_left > 0.0:
		_hitbox_left = maxf(_hitbox_left - delta, 0.0)
		if _hitbox_left <= 0.0:
			_elephant.hitbox.deactivate()

	match _sub_phase:
		SubPhase.PRE_CHARGE:
			_update_pre_charge(delta)
		SubPhase.DASH:
			_update_dash(delta)
		SubPhase.CHARGE_HOLD:
			_update_charge_hold(delta)
		SubPhase.WHIP_SLASH:
			_update_whip_slash(delta)
		SubPhase.PAUSE:
			_brake_horizontal(delta, _data.dash_brake_decel)
			if _sub_time >= _data.between_slash_pause:
				_start_pre_charge(_slash_index + 1)
		SubPhase.RECOVERY:
			_brake_horizontal(delta, _data.dash_brake_decel)
			var fade := 1.0 - clampf(_sub_time / maxf(_data.end_recovery_time, 0.01), 0.0, 1.0)
			_elephant.coat.set_trunk_charge_state(ElephantTrunkChargeVfx.ChargeStage.OFF, fade * 0.20, 0.0, 0.0)
			if _elephant.phase != null:
				_elephant.phase.set_charge_glow(fade * 0.35)
			if _sub_time >= _data.end_recovery_time:
				_elephant.coat.reset_trunk_charge()
				_complete = true
				state_machine.transition_to(IDLE)


func _start_pre_charge(index: int) -> void:
	_slash_index = index
	_ready_emitted = false
	_pre_charge_duration = _data.initial_charge_duration if index == 0 else _data.followup_implode_duration
	if _pre_charge_duration <= 0.01:
		_emit_charge_ready(index)
		_start_dash(index)
		return
	_sub_phase = SubPhase.PRE_CHARGE
	_sub_time = 0.0
	var windup_clip := WarElephant.CHARGE_WINDUP if _animation.has_animation(WarElephant.CHARGE_WINDUP) else _elephant.wildlife.run_animation
	_animation.play(windup_clip, 0.12)
	_animation.advance(0.0)
	_elephant.play_phase_sfx(&"p2_trunk_energy_charge", &"trunk_windup", 0.5, 0.05 * index)
	var dir := _resolve_heading()
	if index == 0:
		_elephant.coat.set_trunk_charge_state(ElephantTrunkChargeVfx.ChargeStage.GATHERING, 0.18, 1.0, 0.0, dir, 0.0)
	else:
		_emit_charge_ready(index)
		_elephant.coat.set_trunk_charge_state(ElephantTrunkChargeVfx.ChargeStage.IMPLODE_READY, 0.55, -1.35, 0.0, dir, 0.1)


func _update_pre_charge(delta: float) -> void:
	_brake_horizontal(delta, _data.dash_brake_decel * 1.15)
	var dir := _resolve_heading()
	_elephant.face_direction(dir, delta * 3.0)
	_animation.advance(delta * 0.35)

	var ratio := clampf(_sub_time / maxf(_pre_charge_duration, 0.01), 0.0, 1.0)
	if _slash_index == 0:
		var split := 1.0 - clampf(_data.implode_snap_fraction, 0.15, 0.65)
		if ratio < split:
			var gather_u := clampf(ratio / maxf(split, 0.01), 0.0, 1.0)
			_elephant.coat.set_trunk_charge_state(
				ElephantTrunkChargeVfx.ChargeStage.GATHERING,
				lerpf(0.18, 0.80, gather_u),
				1.0,
				0.0,
				dir,
				0.0
			)
			if _elephant.phase != null:
				_elephant.phase.set_charge_glow(lerpf(0.20, 0.52, gather_u))
		else:
			_emit_charge_ready(_slash_index)
			var snap_u := clampf((ratio - split) / maxf(1.0 - split, 0.01), 0.0, 1.0)
			_elephant.coat.set_trunk_charge_state(
				ElephantTrunkChargeVfx.ChargeStage.IMPLODE_READY,
				lerpf(0.80, 1.0, snap_u),
				-1.35,
				0.28 * snap_u,
				dir,
				snap_u
			)
			if _elephant.phase != null:
				_elephant.phase.set_charge_glow(lerpf(0.52, 0.82, snap_u))
	else:
		_emit_charge_ready(_slash_index)
		_elephant.coat.set_trunk_charge_state(
			ElephantTrunkChargeVfx.ChargeStage.IMPLODE_READY,
			lerpf(0.55, 1.0, ratio),
			-1.35,
			0.25 * ratio,
			dir,
			ratio
		)
		if _elephant.phase != null:
			_elephant.phase.set_charge_glow(lerpf(0.42, 0.78, ratio))

	if _sub_time >= _pre_charge_duration:
		_start_dash(_slash_index)


func _emit_charge_ready(index: int) -> void:
	if _ready_emitted:
		return
	_ready_emitted = true
	_elephant.dash_charge_ready.emit(index)


func _start_dash(index: int) -> void:
	_slash_index = index
	_sub_phase = SubPhase.DASH
	_sub_time = 0.0
	_glint_fired = false
	_trail_at = _elephant.global_position
	var dash_clip := WarElephant.CHARGE_WINDUP if _animation.has_animation(WarElephant.CHARGE_WINDUP) else _elephant.wildlife.run_animation
	_animation.play(dash_clip, 0.12)
	_animation.advance(0.0)
	_elephant.play_phase_sfx(&"p2_dash_burst", &"charge_snort", 0.5, 0.05 * index)


func _update_dash(delta: float) -> void:
	var dir := _resolve_heading()
	var horiz := Vector3(_elephant.velocity.x, 0.0, _elephant.velocity.z)
	horiz = horiz.move_toward(dir * _data.dash_speed, _data.dash_accel * delta)
	_elephant.velocity.x = horiz.x
	_elephant.velocity.z = horiz.z
	_elephant.face_direction(dir, delta * 2.4)
	_animation.advance(delta * _data.dash_anim_speed)
	_elephant.play_sfx(&"heavy_footstep", 0.5, 0.14, 0.24)

	var dash_t := clampf(_sub_time / maxf(_data.max_dash_time, 0.01), 0.0, 1.0)
	_elephant.coat.set_trunk_charge_state(
		ElephantTrunkChargeVfx.ChargeStage.DASH_SURGE,
		lerpf(0.72, 0.90, dash_t),
		-0.95,
		0.0,
		dir,
		0.0
	)
	if _elephant.phase != null:
		_elephant.phase.set_charge_glow(0.48)

	if _data.leave_lava_trail and _elephant.lava != null:
		var at := _elephant.global_position
		if at.distance_squared_to(_trail_at) >= _data.trail_spacing * _data.trail_spacing:
			_elephant.lava.leave_trail(at)
			_trail_at = at

	var reached_target := _elephant.distance_to_target() <= _data.slash_trigger_distance
	if _sub_time >= _data.min_dash_time and (reached_target or _sub_time >= _data.max_dash_time):
		_start_charge_hold()


func _start_charge_hold() -> void:
	_sub_phase = SubPhase.CHARGE_HOLD
	_sub_time = 0.0
	_glint_fired = false
	var is_even := (_slash_index % 2) == 0
	_hold_frame = _data.even_hold_frame if is_even else _data.odd_hold_frame
	_whip_end_frame = _data.even_whip_end_frame if is_even else _data.odd_whip_end_frame

	var clip := SLASH_CLIP if _animation.has_animation(SLASH_CLIP) else _skill.animation
	_animation.play(clip, 0.14)
	_animation.advance(0.0)
	_animation.seek(clampf(_hold_frame, 0.0, _animation.current_animation_length), true)
	_elephant.play_phase_sfx(&"p2_trunk_energy_charge", &"trunk_windup", 0.5, 0.07 * _slash_index)


func _update_charge_hold(delta: float) -> void:
	_brake_horizontal(delta, _data.dash_brake_decel)
	_animation.advance(delta * 0.06)

	var hold_total := maxf(_data.charge_hold_duration, 0.05)
	var ratio := clampf(_sub_time / hold_total, 0.0, 1.0)

	if not _glint_fired:
		var dir := _resolve_heading()
		_elephant.face_direction(dir, delta * 2.5)
		var lead := maxf(hold_total - _data.glint_lead_time, 0.01)
		var implode_u := clampf(_sub_time / lead, 0.0, 1.0)
		_elephant.coat.set_trunk_charge_state(
			ElephantTrunkChargeVfx.ChargeStage.IMPLODE_READY,
			lerpf(0.82, 1.0, implode_u),
			-1.55,
			0.35 * implode_u,
			dir,
			implode_u
		)
		if _elephant.phase != null:
			_elephant.phase.set_charge_glow(lerpf(0.55, 0.95, implode_u))
		if _data.show_ground_telegraph:
			_elephant.coat.show_slash_telegraph(
				_elephant.global_position,
				dir,
				_data.slash_reach,
				_data.slash_arc_degrees,
				implode_u * 0.72,
				false,
				_data.ground_telegraph_opacity
			)
		if hold_total - _sub_time <= _data.glint_lead_time:
			_fire_glint()
	else:
		var flash_u := clampf((_sub_time - (hold_total - _data.glint_lead_time)) / maxf(_data.glint_lead_time, 0.01), 0.0, 1.0)
		_elephant.coat.set_trunk_charge_state(
			ElephantTrunkChargeVfx.ChargeStage.PRE_WHIP_FLASH,
			1.0,
			-1.8,
			_data.pre_whip_flash_boost,
			_locked_heading,
			1.0
		)
		if _data.show_ground_telegraph:
			_elephant.coat.show_slash_telegraph(
				_elephant.global_position,
				_locked_heading,
				_data.slash_reach,
				_data.slash_arc_degrees,
				lerpf(0.75, 1.0, flash_u),
				true,
				_data.ground_telegraph_opacity
			)

	if _sub_time >= hold_total:
		if not _glint_fired:
			_fire_glint()
		_start_whip_slash()


func _fire_glint() -> void:
	_glint_fired = true
	_locked_heading = _resolve_heading()
	_elephant.face_instantly(_locked_heading)
	_elephant.coat.set_trunk_charge_state(
		ElephantTrunkChargeVfx.ChargeStage.PRE_WHIP_FLASH,
		1.0,
		-1.8,
		_data.pre_whip_flash_boost,
		_locked_heading,
		1.0
	)
	_elephant.coat.trigger_trunk_glint(_data.glint_lead_time + 0.09)
	if _data.show_ground_telegraph:
		_elephant.coat.show_slash_telegraph(
			_elephant.global_position,
			_locked_heading,
			_data.slash_reach,
			_data.slash_arc_degrees,
			0.78,
			true,
			_data.ground_telegraph_opacity
		)
	_elephant.play_phase_sfx(&"p2_trunk_charge_flash", &"molten_coat_ignite", 1.5, 0.22)
	_elephant.dash_glint_flashed.emit(_slash_index)


func _start_whip_slash() -> void:
	_sub_phase = SubPhase.WHIP_SLASH
	_sub_time = 0.0
	_elephant.stop_sfx(&"p2_trunk_energy_charge")
	_elephant.stop_sfx(&"trunk_windup")
	_elephant.coat.hide_slash_telegraph()

	var hit := _elephant.attack_collision
	hit.position = _data.slash_hitbox_offset
	(hit.shape as BoxShape3D).size = _data.slash_hitbox_size
	_elephant.hitbox.activate(_slash_attack, _data.slash_active_duration)
	_hitbox_left = _data.slash_active_duration

	_elephant.coat.set_trunk_charge_state(ElephantTrunkChargeVfx.ChargeStage.OFF, 0.22, 0.4, 0.0, _locked_heading, 0.0)
	if _elephant.phase != null:
		_elephant.phase.set_charge_glow(0.55)

	var origin := _elephant.global_position + Vector3.UP * 1.25
	var sweep_sign := 1.0 if (_slash_index % 2) == 0 else -1.0
	_acquire_slash_vfx().play(
		origin,
		_locked_heading,
		sweep_sign,
		_data.slash_reach,
		_data.slash_arc_degrees,
		_data.slash_tilt_degrees,
		_data.after_slash_duration
	)
	_elephant.play_phase_sfx_at(&"p2_lava_after_slash", &"lava_wave_slash", origin, 1.8, 0.06 * _slash_index)
	ScreenShake.add_trauma(_data.screen_shake)
	_elephant.dash_slash_executed.emit(_slash_index, origin, _locked_heading)


func _update_whip_slash(delta: float) -> void:
	_brake_horizontal(delta, _data.dash_brake_decel * 1.4)
	_animation.advance(delta * _data.slash_anim_speed)
	var frame := _animation.current_animation_position
	if frame >= _whip_end_frame or not _animation.is_playing() or _sub_time >= 0.45:
		if _elephant.hitbox.is_active():
			_elephant.hitbox.deactivate()
		_hitbox_left = 0.0
		if _slash_index + 1 < _data.slash_count:
			_sub_phase = SubPhase.PAUSE
			_sub_time = 0.0
		else:
			_sub_phase = SubPhase.RECOVERY
			_sub_time = 0.0


func _brake_horizontal(delta: float, decel: float) -> void:
	var horiz := Vector3(_elephant.velocity.x, 0.0, _elephant.velocity.z)
	horiz = horiz.move_toward(Vector3.ZERO, decel * delta)
	_elephant.velocity.x = horiz.x
	_elephant.velocity.z = horiz.z


func _resolve_heading() -> Vector3:
	if _elephant.has_target():
		var dir := _elephant.direction_to_target()
		if not dir.is_zero_approx():
			return dir
	return _elephant.get_facing_direction()


func _ensure_vfx_pool() -> void:
	if _slash_vfx_pool.size() >= VFX_POOL_SIZE:
		return
	for _i: int in VFX_POOL_SIZE - _slash_vfx_pool.size():
		var vfx := VFX_SCRIPT.new() as ElephantTrunkSlashVfx
		_elephant.add_child(vfx)
		_slash_vfx_pool.append(vfx)


func _acquire_slash_vfx() -> ElephantTrunkSlashVfx:
	var vfx := _slash_vfx_pool[_vfx_cursor]
	_vfx_cursor = (_vfx_cursor + 1) % _slash_vfx_pool.size()
	return vfx
