extends EnemyState
## Đòn tấn công duy nhất của Phong Tê Cổ Đại: Lao Phản Lực Gió (Gale Jet-Charge).
## 1) Anticipation: hạ đầu cào đất (Eats), hiện làn gió cảnh báo lấp đầy dần.
##    Thời gian cảnh báo giảm 0.1s sau mỗi lần húc (từ 1.0s xuống tối thiểu 0.6s).
## 2) Charge: lao thẳng tốc độ cao kèm mũi khoan gió 3 lớp hướng chuẩn về trước + trail gió động nhiều tầng.
##    Đâm trúng tường / vật cản -> bật lùi nhẹ, nổ gió không sát thương tại điểm tiếp xúc, chạy Get_Hit + chờ 0.5s.
## 3) Recover: phanh ngắn khi hết tầm húc -> quay về nghỉ đi bộ 2.0s.

enum Phase { ANTICIPATION, CHARGE, RECOVER }

var _rhino: WindRhino
var _skill: WindBeastSkill
var _phase: Phase = Phase.ANTICIPATION
var _timer: float = 0.0
var _anticipation_dur: float = 1.0
var _charge_dir: Vector3 = Vector3.BACK
var _traveled: float = 0.0
var _is_aim_locked: bool = false


func enter(_previous: StringName) -> void:
	_rhino = enemy as WindRhino
	_skill = _rhino.pending_skill as WindBeastSkill
	if _skill == null:
		state_machine.transition_to(&"Idle")
		return
	_phase = Phase.ANTICIPATION
	_timer = 0.0
	_traveled = 0.0
	_is_aim_locked = false
	_anticipation_dur = _rhino.get_charge_anticipation_time(_skill)
	_charge_dir = _aim_direction()
	_rhino.face_instantly(_charge_dir)
	_rhino.velocity.x = 0.0
	_rhino.velocity.z = 0.0

	var windup_clip := _skill.anticipation_animation if not _skill.anticipation_animation.is_empty() else &"Eats"
	_rhino.play_action(windup_clip, 1.35, 0.12)
	_show_lane()
	_rhino.vfx.set_charge_intensity(0.35)
	_rhino.play_sfx(&"charge_windup")


func is_actively_charging() -> bool:
	return _phase == Phase.CHARGE or _phase == Phase.RECOVER


## Chốt hướng húc từ bên ngoài (đấu trường online: theo hướng của chủ phòng), không ngắm theo mục tiêu nữa
func lock_aim(direction: Vector3) -> void:
	_is_aim_locked = true
	if _phase == Phase.RECOVER:
		return
	_charge_dir = direction
	_rhino.face_instantly(_charge_dir)
	if _phase == Phase.ANTICIPATION:
		_show_lane()


func exit() -> void:
	if _rhino == null:
		return
	_rhino.stop_sfx(&"charge_windup")
	_rhino.stop_sfx(&"charge_rush")
	_rhino.fx.hide_telegraph()
	_rhino.vfx.set_charge_vfx_active(false)
	_rhino.vfx.set_charge_intensity(0.0)
	if _rhino.hitbox.is_active():
		_rhino.hitbox.deactivate()


func physics_update(delta: float) -> void:
	_rhino.apply_gravity(delta)
	_timer += delta

	match _phase:
		Phase.ANTICIPATION:
			var u := clampf(_timer / maxf(_anticipation_dur, 0.15), 0.0, 1.0)
			# Khóa dần hướng trong phần đầu anticipation để người chơi đọc hướng và né công bằng.
			if not _is_aim_locked and u > _skill.track_ratio:
				_is_aim_locked = true
				_rhino.charge_aimed.emit(_charge_dir)
			if not _is_aim_locked and _rhino.has_target():
				var want := _aim_direction()
				_charge_dir = _charge_dir.lerp(want, clampf(delta * 5.8, 0.0, 1.0)).normalized()
				_rhino.face_instantly(_charge_dir)
				_show_lane()
			_rhino.fx.set_telegraph_progress(u)
			_rhino.vfx.set_charge_intensity(lerpf(0.35, 1.35, u))
			_rhino.velocity.x = 0.0
			_rhino.velocity.z = 0.0
			_rhino.move_and_slide()
			if _timer >= _anticipation_dur + _rhino.get_charge_launch_delay():
				_begin_charge()

		Phase.CHARGE:
			var speed := _rhino.get_charge_move_speed(_skill)
			_rhino.velocity.x = _charge_dir.x * speed
			_rhino.velocity.z = _charge_dir.z * speed
			var prev_pos := _rhino.global_position
			_rhino.move_and_slide()
			_traveled += (_rhino.global_position - prev_pos).slide(Vector3.UP).length()

			var wall_col := _find_front_wall_collision()
			if wall_col != null:
				_on_wall_impact(wall_col)
				return

			var max_time := maxf(_skill.active_time, 0.35)
			if _traveled >= _skill.move_distance or _timer >= max_time:
				_begin_recover()

		Phase.RECOVER:
			_rhino.velocity.x = move_toward(_rhino.velocity.x, 0.0, 34.0 * delta)
			_rhino.velocity.z = move_toward(_rhino.velocity.z, 0.0, 34.0 * delta)
			_rhino.move_and_slide()
			var rec_dur := maxf(_skill.recover_time, 0.15)
			_rhino.vfx.set_charge_intensity(lerpf(0.70, 0.0, clampf(_timer / rec_dur, 0.0, 1.0)))
			if _timer >= rec_dur:
				_rhino.complete_skill(_skill, true)
				if not _rhino.is_previewing_move():
					if _rhino.consume_pending_phase_transition():
						return
					state_machine.transition_to(_rhino.chase_state if _rhino.has_target() else &"Idle")


func _show_lane() -> void:
	var colors := _rhino.get_charge_colors(_skill)
	_rhino.fx.show_telegraph_lane(
		_rhino.global_position, _charge_dir,
		_skill.lane_width, _rhino.get_lane_length(_skill, _charge_dir),
		colors[0], colors[1]
	)


func _begin_charge() -> void:
	_phase = Phase.CHARGE
	_timer = 0.0
	_rhino.stop_sfx(&"charge_windup")
	_rhino.play_sfx(&"charge_rush")
	_rhino.fx.hide_telegraph()
	_rhino.vfx.set_charge_vfx_active(true)
	_rhino.vfx.set_charge_intensity(1.45)
	_rhino.play_action(_skill.animation if not _skill.animation.is_empty() else &"Run", _skill.anim_speed, 0.08)
	ScreenShake.add_trauma(_skill.camera_trauma * 0.65)

	var collision := _rhino.hitbox.get_node("CollisionShape3D") as CollisionShape3D
	collision.position = Vector3(0.0, 1.35, 1.65)
	if collision.shape is BoxShape3D:
		(collision.shape as BoxShape3D).size = Vector3(_skill.lane_width * 0.85, 2.2, 2.8)
	_rhino.hitbox.activate(_skill, maxf(_skill.active_time, 1.2))


func _begin_recover() -> void:
	_phase = Phase.RECOVER
	_timer = 0.0
	_rhino.stop_sfx(&"charge_rush")
	_rhino.record_charge_completed()
	_rhino.vfx.set_charge_vfx_active(false)
	if _rhino.hitbox.is_active():
		_rhino.hitbox.deactivate()
	_rhino.play_anim(&"Idle")


func _find_front_wall_collision() -> KinematicCollision3D:
	for i: int in _rhino.get_slide_collision_count():
		var col := _rhino.get_slide_collision(i)
		# Không coi va chạm vào chính Player là đâm tường.
		if col.get_collider() is Player:
			continue
		var normal := col.get_normal()
		if absf(normal.y) > 0.45:
			continue
		var flat_n := Vector3(normal.x, 0.0, normal.z)
		if flat_n.length_squared() < 0.0001:
			continue
		if flat_n.normalized().dot(_charge_dir) < -0.50:
			return col
	return null


func _on_wall_impact(col: KinematicCollision3D) -> void:
	# Ngắt ngay tiếng lao gió để tiếng đập tường trong RhinoStunned vang gọn, không bị chồng âm.
	_rhino.stop_sfx(&"charge_rush")
	var hit_pos := col.get_position()
	var hit_normal := col.get_normal()
	var bounce_dir := Vector3(hit_normal.x, 0.0, hit_normal.z)
	if bounce_dir.length_squared() > 0.001:
		bounce_dir = bounce_dir.normalized()
	else:
		bounce_dir = -_charge_dir
	var bounce_speed := maxf(_skill.wall_bounce_speed, 2.5)
	_rhino.velocity.x = bounce_dir.x * bounce_speed
	_rhino.velocity.z = bounce_dir.z * bounce_speed

	var colors := _rhino.get_charge_colors(_skill)
	var broke_pillar := false
	if _rhino.pillars != null and _rhino.can_break_pillars():
		var pillar := _rhino.pillars.get_pillar_from_collider(col.get_collider())
		if pillar != null and pillar.shatter(_charge_dir, hit_pos, colors[2], colors[3]):
			broke_pillar = true
			_rhino.play_sfx(&"pillar_break")

	ScreenShake.add_trauma(_skill.camera_trauma * (1.85 if broke_pillar else 1.45))
	_rhino.fx.spawn_wall_impact_explosion(hit_pos, hit_normal, colors[2], colors[3])
	_rhino.record_charge_completed()
	if not _rhino.is_previewing_move():
		_rhino.start_skill_cooldown(_skill)
		_rhino.last_skill_id = _skill.skill_id
	_rhino.pending_skill = null
	if not _rhino.is_previewing_move() and _rhino.consume_pending_phase_transition():
		return
	_rhino.enter_wall_stun(_rhino.get_wall_hit_extra_wait(_skill))


func _aim_direction() -> Vector3:
	if _rhino.has_target():
		var d := (_rhino.target.global_position - _rhino.global_position).slide(Vector3.UP)
		if d.length_squared() > 0.001:
			return d.normalized()
	return _rhino.forward_flat()
