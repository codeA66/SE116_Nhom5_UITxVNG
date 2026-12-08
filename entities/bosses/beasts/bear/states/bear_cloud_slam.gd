extends EnemyState
## Chiêu 3 Vân Hùng Linh Thủ: Mây Trời Giáng Thế.
## 1) Anticipation: thu người lấy đà, vòng cảnh báo tròn rõ nét dưới điểm đáp.
## 2) Leap: nhảy vòng cung tới điểm đáp đã khóa.
## 3) Impact + Recover: nổ vòng mây & mảnh gió va chạm gọn đẹp (KHÔNG bắn slash gió),
##    sau đó chạy TRỌN VẸN hết animation đập đất -> đứng dậy của `Bear_Attack5`, không ngắt giữa chừng.

enum Phase { ANTICIPATION, LEAP, RECOVER }

const SLAM_ANIM := &"Bear_Attack5"
const SLAM_IMPACT_SEEK: float = 1.08
const SLAM_RECOVER_SPEED: float = 1.15

var _bear: WindBear
var _anim: AnimationPlayer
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
	_anim = _bear.animation_player()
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
	_bear.vfx.set_fujin_charge(0.45)
	_bear.vfx.set_claw_charge(0.45)
	_bear.play_sfx(&"gale_charge", -2.0, -0.08)


func exit() -> void:
	if _anim != null:
		_anim.speed_scale = 1.0
	if _bear == null:
		return
	_bear.stop_sfx(&"gale_charge")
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
			_bear.vfx.set_fujin_charge(lerpf(0.45, 1.40, u))
			_bear.vfx.set_claw_charge(lerpf(0.45, 1.40, u))
			if _timer >= dur:
				_begin_leap()

		Phase.LEAP:
			var leap_dur := maxf(_skill.active_time / pace, 0.45)
			var u := clampf(_timer / leap_dur, 0.0, 1.0)
			var next_xz := _start_pos.lerp(_landing_pos, u)
			var step_vel := (next_xz - _bear.global_position) / maxf(delta, 0.0001)
			_bear.velocity = Vector3(step_vel.x, 0.0, step_vel.z)
			_bear.move_and_slide()
			_bear.model.position.y = sin(u * PI) * _skill.leap_height
			_bear.fx.set_telegraph_progress(1.0)
			if u >= 1.0:
				_on_slam_impact()

		Phase.RECOVER:
			_bear.apply_gravity(delta)
			_bear.velocity.x = 0.0
			_bear.velocity.z = 0.0
			_bear.move_and_slide()
			var clip_len := _anim.get_animation(SLAM_ANIM).length if _anim.has_animation(SLAM_ANIM) else 2.79
			var rem := maxf(clip_len - SLAM_IMPACT_SEEK, 0.6) / SLAM_RECOVER_SPEED
			var fade := 1.0 - clampf(_timer / rem, 0.0, 1.0)
			_bear.vfx.set_fujin_charge(fade * 0.9)
			_bear.vfx.set_claw_charge(fade * 0.9)
			var pos_t := _anim.current_animation_position if _anim.current_animation == SLAM_ANIM else clip_len
			if _anim.current_animation != SLAM_ANIM or not _anim.is_playing() or pos_t >= clip_len - 0.04:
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
	_bear.stop_sfx(&"gale_charge")
	_bear.play_sfx(&"cloud_leap")
	_bear.play_action(clip, _skill.anim_speed * _bear.pace_scale(), 0.06)
	_bear.fx.spawn_impact_burst(_start_pos, 6, 4.2, 0.34, Color(0.88, 0.98, 0.98), 0.72, 0.75)


func _on_slam_impact() -> void:
	_bear.model.position.y = 0.0
	_bear.fx.hide_telegraph()
	_bear.velocity = Vector3.ZERO
	var impact_pos := _bear.global_position
	ScreenShake.add_trauma(_skill.camera_trauma * 1.25)
	_bear.play_sfx_at(&"cloud_slam", impact_pos)

	# Sát thương vùng giáng xuống + hiệu ứng va chạm nhiều tầng gọn sạch (không bắn slash gió).
	_bear.fx.deal_radial_damage(impact_pos, _skill.area_radius, 1.9, _skill.damage, _skill.push_force)
	_bear.fx.spawn_shockwave_ring(
		impact_pos, 1.15, _skill.area_radius * 1.38, 12.5,
		maxf(_skill.ring_thickness, 1.15), maxf(_skill.wave_height, 1.15),
		_skill.damage, _skill.push_force * 0.8,
		_skill.vfx_color_primary, _skill.vfx_color_secondary
	)
	_bear.fx.spawn_shockwave_ring(
		impact_pos + Vector3(0.0, 0.12, 0.0), 0.75, _skill.area_radius * 1.08, 14.5,
		0.72, 0.65, 0, 0.0, Color(0.95, 0.99, 0.98), Color(0.98, 0.88, 0.46)
	)
	_bear.fx.spawn_wind_shard_burst(
		impact_pos + Vector3(0.0, 0.42, 0.0),
		Vector3.UP, 16, 10.5, 0.44, _skill.vfx_color_secondary, 1.12, 1.75
	)
	_bear.fx.spawn_impact_burst(impact_pos, 10, 6.2, 0.50, Color(0.92, 0.98, 0.99), 0.95, 1.05)

	_phase = Phase.RECOVER
	_timer = 0.0
	_bear.play_action(SLAM_ANIM, SLAM_RECOVER_SPEED * _bear.pace_scale(), 0.06)
	if _anim != null and _anim.has_animation(SLAM_ANIM):
		_anim.seek(SLAM_IMPACT_SEEK, true)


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
