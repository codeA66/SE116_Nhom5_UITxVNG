extends EnemyState
## Chiêu 3 Vân Hùng Linh Thủ: Mây Trời Giáng Thế (Sky-Cloud Cyclone Slam).
## 1) Anticipation: thu người lấy đà, vòng tròn mục tiêu lấp đầy dần dưới chân Foxy (bám 55% đầu rồi khóa điểm đáp!)
## 2) Active Leap: nhảy vòng cung bọc gió mây (Bear_Jump_Notransform) lao tới đúng điểm đáp đã khóa!
## 3) Impact + Recover: chạm đất bung vòng mây trắng 360° + 6 lưỡi gió tỏa tròn -> nghỉ hồi sức rõ ràng!

enum Phase { ANTICIPATION, LEAP, RECOVER }

var _bear: WindBear
var _skill: WindBeastSkill
var _phase: Phase = Phase.ANTICIPATION
var _timer: float = 0.0
var _start_pos: Vector3 = Vector3.ZERO
var _landing_pos: Vector3 = Vector3.ZERO
var _ray_query := PhysicsRayQueryParameters3D.new()


func _ready() -> void:
	super()
	_ray_query.collision_mask = WindBeastFx.LAYER_WORLD
	_ray_query.collide_with_areas = false
	_ray_query.collide_with_bodies = true


func enter(_previous: StringName) -> void:
	_bear = enemy as WindBear
	_skill = _bear.pending_skill as WindBeastSkill
	if _skill == null:
		state_machine.transition_to(&"Idle")
		return
	_phase = Phase.ANTICIPATION
	_timer = 0.0
	_start_pos = _bear.global_position
	_landing_pos = _pick_landing_point()
	_face_point(_landing_pos)
	_bear.velocity = Vector3.ZERO

	_bear.play_action(_skill.anticipation_animation if not _skill.anticipation_animation.is_empty() else &"Bear_Sit", 1.2, 0.14)
	_bear.fx.show_telegraph_circle(
		_landing_pos, _skill.area_radius,
		_skill.vfx_color_primary, _skill.vfx_color_secondary
	)
	_bear.vfx.set_fujin_charge(0.4)
	_bear.vfx.set_claw_charge(0.4)


func exit() -> void:
	if _bear == null:
		return
	_bear.fx.hide_telegraph()
	_bear.vfx.set_fujin_charge(0.0)
	_bear.vfx.set_claw_charge(0.0)
	_bear.model.position.y = 0.0


func physics_update(delta: float) -> void:
	var pace := _bear.pace_scale()
	_timer += delta

	match _phase:
		Phase.ANTICIPATION:
			_bear.apply_gravity(delta)
			_bear.velocity.x = 0.0
			_bear.velocity.z = 0.0
			_bear.move_and_slide()
			var dur := maxf(_skill.anticipation_time / pace, 0.25)
			var u := clampf(_timer / dur, 0.0, 1.0)
			if u <= _skill.track_ratio and _bear.has_target():
				var want := _pick_landing_point()
				_landing_pos = _landing_pos.lerp(want, clampf(delta * 5.0, 0.0, 1.0))
				_face_point(_landing_pos)
				_bear.fx.show_telegraph_circle(
					_landing_pos, _skill.area_radius,
					_skill.vfx_color_primary, _skill.vfx_color_secondary
				)
			_bear.fx.set_telegraph_progress(u)
			_bear.vfx.set_fujin_charge(lerpf(0.4, 1.35, u))
			_bear.vfx.set_claw_charge(lerpf(0.4, 1.35, u))
			if _timer >= dur:
				_begin_leap()

		Phase.LEAP:
			var leap_dur := maxf(_skill.active_time / pace, 0.45)
			var u := clampf(_timer / leap_dur, 0.0, 1.0)
			var next_xz := _start_pos.lerp(_landing_pos, u)
			var step_vel := (next_xz - _bear.global_position) / maxf(delta, 0.0001)
			_bear.velocity = Vector3(step_vel.x, 0.0, step_vel.z)
			_bear.move_and_slide()
			# Nhấc mượt phần hình ảnh theo cung parabol để va chạm ngang vẫn giữ chuẩn trên sàn!
			_bear.model.position.y = sin(u * PI) * _skill.leap_height
			_bear.fx.set_telegraph_progress(1.0)
			if u >= 1.0:
				_on_slam_impact()

		Phase.RECOVER:
			_bear.apply_gravity(delta)
			_bear.velocity.x = 0.0
			_bear.velocity.z = 0.0
			_bear.move_and_slide()
			var rec_dur := maxf(_skill.recover_time / pace, 0.30)
			_bear.vfx.set_fujin_charge(lerpf(0.9, 0.0, clampf(_timer / rec_dur, 0.0, 1.0)))
			_bear.vfx.set_claw_charge(lerpf(0.9, 0.0, clampf(_timer / rec_dur, 0.0, 1.0)))
			if _timer >= rec_dur:
				_bear.complete_skill(_skill, true)
				if not _bear.is_previewing_move():
					state_machine.transition_to(_bear.chase_state if _bear.has_target() else &"Idle")


func _begin_leap() -> void:
	_phase = Phase.LEAP
	_timer = 0.0
	_start_pos = _bear.global_position
	_landing_pos = _clamp_landing_by_walls(_start_pos, _landing_pos)
	_face_point(_landing_pos)
	_bear.fx.show_telegraph_circle(
		_landing_pos, _skill.area_radius,
		_skill.vfx_color_primary, _skill.vfx_color_secondary
	)
	var clip := _skill.animation if not _skill.animation.is_empty() else &"Bear_Jump_Notransform"
	_bear.play_action(clip, _skill.anim_speed * _bear.pace_scale(), 0.06)
	_bear.fx.spawn_impact_burst(_start_pos, 6, 4.0, 0.36, Color(0.88, 0.96, 0.98), 0.72, 0.65)


func _on_slam_impact() -> void:
	_bear.model.position.y = 0.0
	_bear.fx.hide_telegraph()
	_bear.velocity = Vector3.ZERO
	var impact_pos := _bear.global_position
	ScreenShake.add_trauma(_skill.camera_trauma * 1.25)

	# Gây sát thương vùng chạm đất + bung vòng mây trắng 360° đặc trưng!
	_bear.fx.deal_radial_damage(impact_pos, _skill.area_radius, 1.8, _skill.damage, _skill.push_force)
	_bear.fx.spawn_impact_burst(impact_pos, 12, 7.2, 0.56, Color(0.92, 0.98, 0.99), 1.15, 0.85)
	_bear.fx.spawn_shockwave_ring(
		impact_pos, 1.2, _skill.area_radius * 1.35, 11.5,
		_skill.ring_thickness, _skill.wave_height,
		_skill.damage, _skill.push_force * 0.8,
		_skill.vfx_color_primary, _skill.vfx_color_secondary
	)

	# Tỏa các lưỡi gió ngọc lam theo vòng tròn 360° quanh miệng hố mây!
	var blade_count := maxi(_skill.wave_count, 4)
	var base_yaw := _bear.model.rotation.y
	for i: int in blade_count:
		var ang := base_yaw + TAU * float(i) / float(blade_count)
		var dir := Vector3(sin(ang), 0.0, cos(ang))
		_bear.fx.spawn_crescent_wave(
			impact_pos + dir * 1.6 + Vector3(0.0, 0.72, 0.0),
			dir, _skill.wave_speed, _skill.wave_range,
			_skill.wave_width, _skill.wave_height, _skill.damage, _skill.knockback,
			_skill.vfx_color_primary, _skill.vfx_color_secondary, 0.0
		)

	_phase = Phase.RECOVER
	_timer = 0.0
	_bear.play_action(&"Bear_Attack5", 1.1, 0.05)


func _pick_landing_point() -> Vector3:
	if not _bear.has_target():
		return _bear.global_position + _bear.forward_flat() * minf(_skill.move_distance, 7.0)
	var delta_vec := (_bear.target.global_position - _bear.global_position).slide(Vector3.UP)
	var dist := delta_vec.length()
	if dist <= 0.1:
		return _bear.global_position
	var clamped := minf(dist, _skill.move_distance)
	var p := _bear.global_position + (delta_vec / dist) * clamped
	p.y = _bear.global_position.y
	return p


func _clamp_landing_by_walls(from_pos: Vector3, to_pos: Vector3) -> Vector3:
	if not _bear.is_inside_tree():
		return to_pos
	var space := _bear.get_world_3d().direct_space_state
	_ray_query.from = Vector3(from_pos.x, from_pos.y + 1.0, from_pos.z)
	_ray_query.to = Vector3(to_pos.x, from_pos.y + 1.0, to_pos.z)
	var hit := space.intersect_ray(_ray_query)
	if hit.is_empty():
		return to_pos
	var hit_p: Vector3 = hit["position"]
	var back_dir := (from_pos - to_pos).slide(Vector3.UP).normalized()
	return Vector3(hit_p.x, from_pos.y, hit_p.z) + back_dir * 2.2


func _face_point(p: Vector3) -> void:
	var d := (p - _bear.global_position).slide(Vector3.UP)
	if d.length_squared() > 0.001:
		_bear.face_instantly(d.normalized())
