extends EnemyState
## Chiêu 1 Vân Hùng Linh Thủ: Chưởng Gió Móng Vuốt (Gale-Palm Crescent Sweeps).
## 1) Anticipation: xoáy gió cẳng tay & đầu vuốt sáng rực, quạt cảnh báo cung chém lấp đầy dần
## 2) Active: vung móng (Bear_Attack2 -> bồi thêm Bear_Attack1 nếu wave_count >= 2), phóng lưỡi gió trăng khuyết!
## 3) Recover: thu tay nghỉ ngắn tạo cửa sổ phản công.

enum Phase { ANTICIPATION, SWIPE, RECOVER }

var _bear: WindBear
var _skill: WindBeastSkill
var _phase: Phase = Phase.ANTICIPATION
var _timer: float = 0.0
var _aim_dir: Vector3 = Vector3.BACK
var _swipes_done: int = 0
var _wave_fired_in_swipe: bool = false


func enter(_previous: StringName) -> void:
	_bear = enemy as WindBear
	_skill = _bear.pending_skill as WindBeastSkill
	if _skill == null:
		state_machine.transition_to(&"Idle")
		return
	_phase = Phase.ANTICIPATION
	_timer = 0.0
	_swipes_done = 0
	_wave_fired_in_swipe = false
	_aim_dir = _aim_direction()
	_bear.face_instantly(_aim_dir)
	_bear.velocity.x = 0.0
	_bear.velocity.z = 0.0

	_bear.play_action(_skill.anticipation_animation if not _skill.anticipation_animation.is_empty() else &"Bear_IdleCombat", 1.0, 0.12)
	_bear.fx.show_telegraph_arc(
		_bear.global_position, _aim_dir,
		_skill.area_radius, _skill.arc_degrees,
		_skill.vfx_color_primary, _skill.vfx_color_secondary
	)
	_bear.vfx.set_claw_charge(0.45)


func exit() -> void:
	if _bear == null:
		return
	_bear.fx.hide_telegraph()
	_bear.vfx.set_claw_charge(0.0)
	if _bear.hitbox.is_active():
		_bear.hitbox.deactivate()


func physics_update(delta: float) -> void:
	_bear.apply_gravity(delta)
	_bear.velocity.x = move_toward(_bear.velocity.x, 0.0, 22.0 * delta)
	_bear.velocity.z = move_toward(_bear.velocity.z, 0.0, 22.0 * delta)
	_bear.move_and_slide()

	var pace := _bear.pace_scale()
	_timer += delta

	match _phase:
		Phase.ANTICIPATION:
			var dur := maxf(_skill.anticipation_time / pace, 0.18)
			var u := clampf(_timer / dur, 0.0, 1.0)
			if u <= _skill.track_ratio and _bear.has_target():
				_aim_dir = _aim_dir.lerp(_aim_direction(), clampf(delta * 6.0, 0.0, 1.0)).normalized()
				_bear.face_instantly(_aim_dir)
				_bear.fx.show_telegraph_arc(
					_bear.global_position, _aim_dir,
					_skill.area_radius, _skill.arc_degrees,
					_skill.vfx_color_primary, _skill.vfx_color_secondary
				)
			_bear.fx.set_telegraph_progress(u)
			_bear.vfx.set_claw_charge(lerpf(0.45, 1.4, u))
			if _timer >= dur:
				_start_swipe()

		Phase.SWIPE:
			var swipe_dur := maxf(_skill.active_time / pace, 0.45)
			var fire_at := swipe_dur * 0.40
			if not _wave_fired_in_swipe and _timer >= fire_at:
				_wave_fired_in_swipe = true
				_fire_claw_wave(_swipes_done)
			if _timer >= swipe_dur:
				_swipes_done += 1
				var total_swipes := maxi(_skill.wave_count, 1)
				if _swipes_done < total_swipes:
					_aim_dir = _aim_direction()
					_bear.face_instantly(_aim_dir)
					_start_swipe()
				else:
					_begin_recover()

		Phase.RECOVER:
			var rec_dur := maxf(_skill.recover_time / pace, 0.22)
			_bear.vfx.set_claw_charge(lerpf(0.85, 0.0, clampf(_timer / rec_dur, 0.0, 1.0)))
			if _timer >= rec_dur:
				_bear.complete_skill(_skill, true)
				if not _bear.is_previewing_move():
					state_machine.transition_to(_bear.chase_state if _bear.has_target() else &"Idle")


func _start_swipe() -> void:
	_phase = Phase.SWIPE
	_timer = 0.0
	_wave_fired_in_swipe = false
	_bear.fx.hide_telegraph()
	var clip: StringName = &"Bear_Attack2" if _swipes_done % 2 == 0 else &"Bear_Attack1"
	if _swipes_done == 0 and not _skill.animation.is_empty():
		clip = _skill.animation
	_bear.play_action(clip, _skill.anim_speed * _bear.pace_scale(), 0.08)
	# Bước nhích nhẹ về phía trước khi vung tay cho cảm giác có trọng lượng.
	_bear.velocity.x = _aim_dir.x * 4.5
	_bear.velocity.z = _aim_dir.z * 4.5

	var collision := _bear.hitbox.get_node("CollisionShape3D") as CollisionShape3D
	collision.position = Vector3(0.0, 1.35, 2.35)
	if collision.shape is BoxShape3D:
		(collision.shape as BoxShape3D).size = Vector3(_skill.wave_width * 0.9, 2.2, 2.9)
	_bear.hitbox.activate(_skill, 0.35)


func _fire_claw_wave(swipe_idx: int) -> void:
	ScreenShake.add_trauma(_skill.camera_trauma)
	var origin := _bear.global_position + _aim_dir * 2.6 + Vector3(0.0, 1.0, 0.0)
	var tilt := 0.22 if swipe_idx % 2 == 0 else -0.22
	_bear.fx.spawn_crescent_wave(
		origin, _aim_dir, _skill.wave_speed, _skill.wave_range,
		_skill.wave_width, _skill.wave_height, _skill.damage, _skill.knockback,
		_skill.vfx_color_primary, _skill.vfx_color_secondary, tilt
	)
	_bear.fx.spawn_impact_burst(
		_bear.global_position + _aim_dir * 2.2,
		5, 4.2, 0.32, _skill.vfx_color_secondary, 0.58, 1.05
	)


func _begin_recover() -> void:
	_phase = Phase.RECOVER
	_timer = 0.0
	if _bear.hitbox.is_active():
		_bear.hitbox.deactivate()
	_bear.play_anim(&"Idle")


func _aim_direction() -> Vector3:
	if _bear.has_target():
		var d := (_bear.target.global_position - _bear.global_position).slide(Vector3.UP)
		if d.length_squared() > 0.001:
			return d.normalized()
	return _bear.forward_flat()
