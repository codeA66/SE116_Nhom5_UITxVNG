extends EnemyState
## Chiêu giẫm 3 lần liên hoàn cho Voi Chiến Phase 2:
## Nhịp 1 bình thường -> Nhịp 2 chuẩn bị nhanh giậm nhanh -> Nhịp 3 giơ chân chậm tích lực và giậm cực mạnh gần hết phòng.

var _elephant: WarElephant
var _skill: ElephantSkill
var _data: ElephantTripleStompData
var _animation: AnimationPlayer
var _animation_mode: AnimationMixer.AnimationCallbackModeProcess
var _step: int = 0
var _impacted: bool = false
var _complete: bool = false
var _hitbox_left: float = 0.0
var _step_configs: Array[Dictionary] = []
var _step_attacks: Array[AttackData] = []


func enter(_previous: StringName) -> void:
	_elephant = enemy as WarElephant
	_skill = _elephant.pending_skill as ElephantSkill
	_data = _elephant.get_triple_stomp_data()
	_animation = _elephant.animation_player()
	_animation_mode = _animation.callback_mode_process
	_animation.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_animation.speed_scale = 1.0
	_complete = false
	_hitbox_left = 0.0

	_step_configs.clear()
	_step_attacks.clear()
	for i: int in 3:
		var cfg := _data.get_step(i)
		_step_configs.append(cfg)
		var atk := _skill.duplicate() as AttackData
		atk.damage = int(cfg[&"damage"])
		_step_attacks.append(atk)

	_elephant.face_instantly(_elephant.direction_to_target())
	_elephant.lava.set_target(_elephant.target as Player)
	_elephant.coat.set_coating(false, true, false)
	_elephant.play_sfx(&"molten_coat_ignite")
	_elephant.skill_started.emit(_skill)
	_begin_step(0)


func exit() -> void:
	if _animation != null:
		_animation.callback_mode_process = _animation_mode
	if _elephant != null:
		_elephant.hitbox.cancel()
		_elephant.stop_sfx(&"stomp_charge")
		_elephant.stop_sfx(&"p2_stomp_charge_heavy")
		_elephant.coat.set_coating(false, false)
		_elephant.coat.set_leg_heat(0.0)
		if _elephant.phase != null:
			_elephant.phase.set_charge_glow(0.0)
		_elephant.lava.cancel_stomp()
		_elephant.complete_skill(_skill, _complete)


func physics_update(delta: float) -> void:
	_elephant.apply_gravity(delta)
	_elephant.move_toward_direction(Vector3.ZERO, delta)

	if _hitbox_left > 0.0:
		_hitbox_left = maxf(_hitbox_left - delta, 0.0)
		if _hitbox_left <= 0.0:
			_elephant.lava.deactivate_stomp_hitbox()

	var cfg := _step_configs[_step]
	var frame := _animation.current_animation_position
	var speed := _speed_at_frame(frame, cfg)

	if _step == 2 and not _impacted:
		var start_f := float(cfg[&"start_frame"])
		var charge_ratio := clampf((frame - start_f) / maxf(_data.impact_frame - start_f, 0.01), 0.0, 1.0)
		var pulse := charge_ratio * (0.85 + 0.15 * sin(charge_ratio * 24.0))
		_elephant.coat.set_leg_heat(pulse)
		if _elephant.phase != null:
			_elephant.phase.set_charge_glow(pulse)

	_animation.advance(delta * speed)
	var after_frame := _animation.current_animation_position

	if not _impacted and after_frame >= _data.impact_frame:
		_trigger_impact(cfg)

	var end_frame := float(cfg[&"end_frame"])
	if _step < 2:
		if after_frame >= end_frame or not _animation.is_playing():
			_elephant.lava.deactivate_stomp_hitbox()
			_begin_step(_step + 1)
	else:
		var clip_len := _animation.current_animation_length if _animation.has_animation(_skill.animation) else end_frame
		if not _animation.is_playing() or after_frame >= minf(end_frame, clip_len):
			_finish()


func _begin_step(index: int) -> void:
	_step = index
	_impacted = false
	_hitbox_left = 0.0
	_elephant.lava.deactivate_stomp_hitbox()
	var cfg := _step_configs[_step]
	var start_frame := float(cfg[&"start_frame"])
	var blend := float(cfg[&"blend"])
	var radius := float(cfg[&"radius"])
	var before_hit := _data.get_anticipation_duration(_step)

	_animation.play(_skill.animation, blend)
	_animation.advance(0.0)
	if start_frame > 0.0:
		_animation.seek(start_frame, true)

	_elephant.lava.warn_stomp(_elephant.global_position, radius, before_hit)
	_elephant.coat.set_leg_heat(0.15 if _step == 1 else 0.0)
	if _elephant.phase != null and _step < 2:
		_elephant.phase.set_charge_glow(0.0)

	match _step:
		0:
			_elephant.play_sfx(&"stomp_charge")
		1:
			_elephant.play_sfx(&"stomp_charge", 0.5, 0.14)
		_:
			_elephant.play_phase_sfx(&"p2_stomp_charge_heavy", &"stomp_charge", 1.5, -0.14)


func _speed_at_frame(frame: float, cfg: Dictionary) -> float:
	if frame < _data.windup_start_frame:
		return float(cfg[&"raise_speed"])
	if frame < _data.windup_end_frame:
		return float(cfg[&"hold_speed"])
	if frame < _data.impact_frame:
		return float(cfg[&"slam_speed"])
	return float(cfg[&"recovery_speed"])


func _trigger_impact(cfg: Dictionary) -> void:
	_impacted = true
	_elephant.stop_sfx(&"stomp_charge")
	_elephant.stop_sfx(&"p2_stomp_charge_heavy")
	_elephant.coat.set_leg_heat(0.0)
	if _elephant.phase != null:
		_elephant.phase.set_charge_glow(0.0)

	var radius := float(cfg[&"radius"])
	var triggers_pools := bool(cfg[&"trigger_pools"])
	var vfx_intensity := float(cfg[&"vfx_intensity"])
	var shake := float(cfg[&"screen_shake"])

	if _step == 0:
		_elephant.play_sfx_at(&"stomp_impact", _elephant.global_position)
	elif _step == 1:
		_elephant.play_sfx_at(&"stomp_impact", _elephant.global_position, 0.8, 0.10)
	else:
		_elephant.play_phase_sfx_at(&"p2_stomp_impact_mega", &"stomp_impact", _elephant.global_position, 3.0, -0.14)

	_elephant.lava.erupt_stomp_pulse(_elephant.global_position, radius, _step_attacks[_step], triggers_pools, vfx_intensity, _data.active_duration)
	_hitbox_left = _data.active_duration
	ScreenShake.add_trauma(shake)
	_elephant.stomp_impacted.emit(_step, radius, triggers_pools)


func _finish() -> void:
	_complete = true
	state_machine.transition_to(IDLE)
