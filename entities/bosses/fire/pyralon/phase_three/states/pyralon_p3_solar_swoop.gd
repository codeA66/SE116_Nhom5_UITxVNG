class_name PyralonP3SolarSwoop
extends EnemyState
## Đòn 3 (đòn cuối) Phase 3 — Thiên Phượng Lao Chéo & 4 Đợt Lướt Hỏa Tốc:
## 1) Bay lên góc cao đối diện đấu trường (giữ trên không mượt, không teleport) rồi nghiêng người cảnh báo
##    kèm tia đường chéo + vòng tròn lửa tại vị trí player (bám nhẹ nửa đầu rồi khóa hướng nửa cuối);
## 2) Lao chéo xuống nổ vòng tròn gây sát thương & rải lông vàng dọc đường bay (tự nổ sau 1.0s);
## 3) Thực hiện 4 đợt lướt ngang mặt đất khóa hướng như Gấu Bắc Cực (mở đường băng cảnh báo -> lướt xuyên thân
##    với vệt lửa cánh & dư ảnh -> rải lông vàng tự nổ sau 1.0s trên đường bay) -> bay về tâm -> PyralonP3Kneel.

enum Stage {
	IDLE,
	ASCEND_SKY,
	AERIAL_WARN,
	AERIAL_SWOOP,
	SWOOP_LAND_PAUSE,
	DASH_WARN,
	DASH_GLIDE,
	DASH_RECOVER,
	RETURN_CENTER,
}

const WALL_LAYER_MASK: int = 1
const PLAYER_BODY_LAYER: int = 2
const WALL_CLEARANCE: float = 1.65

var _bird: Pyralon
var _animator: AnimationPlayer
var _visual: Node3D
var _fx: PyralonP3SwoopFx

var _stage: Stage = Stage.IDLE
var _timer: float = 0.0
var _arena_center: Vector3 = Vector3.ZERO
var _start_origin: Vector3 = Vector3.ZERO
var _perch_floor: Vector3 = Vector3.ZERO
var _impact_spot: Vector3 = Vector3.ZERO
var _swoop_gold_sent: int = 0
var _swoop_ghosts_sent: int = 0
var _aerial_lock_flashed: bool = false

var _dash_index: int = 0
var _dash_origin: Vector3 = Vector3.ZERO
var _dash_dir: Vector3 = Vector3.BACK
var _dash_dist: float = 12.0
var _dash_gold_sent: int = 0
var _dash_ghosts_sent: int = 0
var _dash_lock_flashed: bool = false
var _dash_hits: Array[HurtboxComponent] = []
var _prev_dash_pos: Vector3 = Vector3.ZERO
var _saved_collision_mask: int = 0
var _body_ghosted: bool = false

# Tái sử dụng truy vấn vật lý để không cấp phát trong _physics_process.
var _box := BoxShape3D.new()
var _shape_query := PhysicsShapeQueryParameters3D.new()


func _ready() -> void:
	super()
	_bird = enemy as Pyralon
	_shape_query.shape = _box
	_shape_query.collision_mask = PLAYER_BODY_LAYER
	_shape_query.collide_with_areas = true
	_shape_query.collide_with_bodies = false
	_ensure_fx()


func _ensure_fx() -> void:
	if _fx == null:
		_fx = PyralonP3SwoopFx.new()
		_fx.name = &"P3SolarSwoopFx"
		add_child(_fx)


func enter(_previous: StringName) -> void:
	_bird = enemy as Pyralon
	_animator = _bird.animation_player()
	_visual = _bird.get_node_or_null(^"Model/Visual") as Node3D
	_ensure_fx()

	_bird.hitbox.cancel()
	_bird.velocity = Vector3.ZERO
	if _bird.phase_three != null and not _bird.phase_three.is_in_phase_three:
		_bird.phase_three.set_phase_three_form(true, true)

	_saved_collision_mask = _bird.collision_mask
	_body_ghosted = false
	_arena_center = _bird.get_p3_arena_center()
	_start_origin = _bird.field.floor_at(_bird.global_position)
	_bird.global_position = _start_origin
	if _visual != null:
		_visual.position = Vector3.ZERO
	_bird.hurtbox.invulnerable = true
	_bird.set_air_pose(false)
	_begin_ascend_sky()


func exit() -> void:
	cleanup_immediate()
	if _bird != null and not _bird.is_dead():
		_bird.hurtbox.invulnerable = false
	if _animator != null:
		_animator.speed_scale = 1.0


func cleanup_immediate() -> void:
	_stage = Stage.IDLE
	_restore_player_body_collision()
	if is_instance_valid(_fx):
		_fx.clear_all()
	if is_instance_valid(_visual):
		_visual.position = Vector3.ZERO
	if is_instance_valid(_bird):
		_bird.set_air_pose(false)
		_bird.velocity = Vector3.ZERO


func get_stage_name() -> StringName:
	match _stage:
		Stage.ASCEND_SKY: return &"ASCEND_SKY"
		Stage.AERIAL_WARN: return &"AERIAL_WARN"
		Stage.AERIAL_SWOOP: return &"AERIAL_SWOOP"
		Stage.SWOOP_LAND_PAUSE: return &"SWOOP_LAND_PAUSE"
		Stage.DASH_WARN: return &"DASH_WARN"
		Stage.DASH_GLIDE: return &"DASH_GLIDE"
		Stage.DASH_RECOVER: return &"DASH_RECOVER"
		Stage.RETURN_CENTER: return &"RETURN_CENTER"
	return &"IDLE"


func get_fx() -> PyralonP3SwoopFx:
	return _fx


func physics_update(delta: float) -> void:
	_timer += delta
	_bird.hurtbox.invulnerable = true
	_bird.pose.update_bones()
	if _bird.phase_three != null:
		_bird.phase_three.sync_aura()

	var cfg := _bird.profile
	match _stage:
		Stage.ASCEND_SKY:
			_step_ascend_sky(cfg)
		Stage.AERIAL_WARN:
			_step_aerial_warn(delta, cfg)
		Stage.AERIAL_SWOOP:
			_step_aerial_swoop(cfg)
		Stage.SWOOP_LAND_PAUSE:
			_bird.velocity = Vector3.ZERO
			if _timer >= 0.24:
				_dash_index = 0
				_begin_dash_warn(cfg)
		Stage.DASH_WARN:
			_step_dash_warn(delta, cfg)
		Stage.DASH_GLIDE:
			_step_dash_glide(delta, cfg)
		Stage.DASH_RECOVER:
			_bird.velocity = Vector3.ZERO
			if _timer >= maxf(cfg.p3_swoop_dash_recover_time, 0.08):
				_dash_index += 1
				if _dash_index < maxi(1, cfg.p3_swoop_dash_count):
					_begin_dash_warn(cfg)
				else:
					_begin_return_center(cfg)
		Stage.RETURN_CENTER:
			_step_return_center(cfg)


func _begin_ascend_sky() -> void:
	_stage = Stage.ASCEND_SKY
	_timer = 0.0
	var cfg := _bird.profile
	_impact_spot = _sample_target_floor()
	_perch_floor = _compute_perch_floor(_impact_spot, cfg)
	var look := (_impact_spot - _perch_floor).slide(Vector3.UP)
	if look.length_squared() > 0.01:
		_bird.face_instantly(look.normalized())

	var dur := maxf(cfg.p3_swoop_ascend_time, 0.20)
	if _animator != null:
		_animator.speed_scale = PyralonPhaseThreeRig.SLOW_ASCEND_LEN / dur
		_animator.play(PyralonPhaseThreeRig.SLOW_ASCEND, 0.12)
	_bird.play_sfx(&"wing_beat_heavy", 0.0, 1.08)


func _step_ascend_sky(cfg: PyralonData) -> void:
	var dur := maxf(cfg.p3_swoop_ascend_time, 0.20)
	var u := clampf(_timer / dur, 0.0, 1.0)
	var s := smoothstep(0.0, 1.0, u)
	_bird.velocity = Vector3.ZERO
	_bird.global_position = _start_origin.lerp(_perch_floor, s)
	if _visual != null:
		_visual.position = Vector3(0.0, lerpf(0.0, cfg.p3_swoop_aerial_height, s), 0.0)
	_bird.set_air_pose(_bird.pose.displacement().y > 0.14 or u >= 0.25)
	_face_flat((_impact_spot - _bird.global_position))
	if u >= 1.0:
		_begin_aerial_warn(cfg)


func _begin_aerial_warn(cfg: PyralonData) -> void:
	_stage = Stage.AERIAL_WARN
	_timer = 0.0
	_aerial_lock_flashed = false
	_bird.global_position = _perch_floor
	if _visual != null:
		_visual.position = Vector3(0.0, cfg.p3_swoop_aerial_height, 0.0)
	_bird.set_air_pose(true)
	if _animator != null:
		_animator.speed_scale = 1.0
		_animator.play(PyralonPhaseThreeRig.SWOOP_TILT, 0.12)
	_play_p3_or_fallback(&"p3_sky_swoop_lock", &"skydive_warn", _sky_center_pos(cfg), 0.0, 1.0, false)


func _step_aerial_warn(delta: float, cfg: PyralonData) -> void:
	var dur := maxf(cfg.p3_swoop_warn_time, 0.20)
	var u := clampf(_timer / dur, 0.0, 1.0)
	var track_ratio := clampf(cfg.p3_swoop_track_ratio, 0.10, 0.90)
	_bird.velocity = Vector3.ZERO
	if u < track_ratio and _bird.has_target():
		var want := _sample_target_floor()
		var next_xz := _impact_spot.slide(Vector3.UP).move_toward(want.slide(Vector3.UP), 11.0 * delta)
		var cand := _bird.field.floor_at(Vector3(next_xz.x, _arena_center.y, next_xz.z))
		if _bird.field.wall_between(_arena_center + Vector3.UP * 0.8, cand + Vector3.UP * 0.8).is_empty():
			_impact_spot = cand
	else:
		if not _aerial_lock_flashed:
			_aerial_lock_flashed = true
			_fx.flash_lock_glint(_sky_center_pos(cfg))
	_face_flat(_impact_spot - _perch_floor)
	var lock_u := clampf((u - track_ratio) / maxf(1.0 - track_ratio, 0.05), 0.0, 1.0)
	_fx.show_aerial_telegraph(_sky_center_pos(cfg), _impact_spot, cfg.p3_swoop_impact_radius, u, lock_u)
	if u >= 1.0:
		_begin_aerial_swoop(cfg)


func _begin_aerial_swoop(cfg: PyralonData) -> void:
	_stage = Stage.AERIAL_SWOOP
	_timer = 0.0
	_swoop_gold_sent = 0
	_swoop_ghosts_sent = 0
	_fx.hide_aerial_telegraph()
	var sky_from := _perch_floor + Vector3.UP * (cfg.p3_swoop_aerial_height + 1.1)
	_fx.spawn_flight_trail(sky_from, _impact_spot + Vector3.UP * 0.45, maxf(cfg.p3_swoop_dash_width * 1.15, 2.2), 0.56)
	_face_flat(_impact_spot - _perch_floor)
	if _animator != null:
		_animator.speed_scale = 1.25
		_animator.play(PyralonPhaseThreeRig.DASH_GLIDE, 0.06)
	_play_p3_or_fallback(&"p3_flame_dash_glide", &"wing_beat_heavy", sky_from, 0.0, 1.12, true)


func _step_aerial_swoop(cfg: PyralonData) -> void:
	var dur := maxf(cfg.p3_swoop_dive_time, 0.10)
	var u := clampf(_timer / dur, 0.0, 1.0)
	var ease_u := u * u
	_bird.velocity = Vector3.ZERO
	_bird.global_position = _perch_floor.lerp(_impact_spot, ease_u)
	var h_now := lerpf(cfg.p3_swoop_aerial_height, 0.0, ease_u)
	if _visual != null:
		_visual.position = Vector3(0.0, h_now, 0.0)
	_bird.set_air_pose(u < 0.92)

	var sky_from := _perch_floor + Vector3.UP * (cfg.p3_swoop_aerial_height + 1.2)
	var sky_to := _impact_spot + Vector3.UP * 0.65
	_swoop_gold_sent = _drop_gold_along_segment(sky_from, sky_to, u, _swoop_gold_sent, cfg.p3_swoop_gold_count, 0.22, cfg)
	if _swoop_ghosts_sent < 3 and u >= float(_swoop_ghosts_sent + 1) * 0.26:
		_swoop_ghosts_sent += 1
		_fx.spawn_afterimage(_bird.global_position + Vector3.UP * (h_now + 0.5), (_impact_spot - _perch_floor), 0.40)

	if u >= 1.0:
		_land_aerial_swoop(cfg)


func _land_aerial_swoop(cfg: PyralonData) -> void:
	_bird.global_position = _impact_spot
	if _visual != null:
		_visual.position = Vector3.ZERO
	_bird.set_air_pose(false)
	_bird.reset_physics_interpolation()
	# Đảm bảo đủ số lông vàng nếu frame bước nhảy qua cuối đoạn lao.
	var sky_from := _perch_floor + Vector3.UP * (cfg.p3_swoop_aerial_height + 1.2)
	_swoop_gold_sent = _drop_gold_along_segment(sky_from, _impact_spot + Vector3.UP * 0.65, 1.0, _swoop_gold_sent, cfg.p3_swoop_gold_count, 0.22, cfg)

	_bird.field.explode_with_damage(
		_impact_spot + Vector3.UP * 0.5,
		_impact_spot,
		maxf(cfg.p3_swoop_impact_radius, 1.2),
		maxi(1, cfg.p3_swoop_damage),
		PyralonFireFx.Kind.METEOR_CRATER,
		0.92
	)
	_bird.field.effect(PyralonFireFx.Kind.RESONANCE_WAVE, _impact_spot, Vector3.ZERO, Vector2.ONE * (cfg.p3_swoop_impact_radius * 1.35), 0.48)
	ScreenShake.add_trauma_at(0.58, _impact_spot, 10.0, 26.0)
	_play_p3_or_fallback(&"p3_sky_swoop_dive", &"skydive_impact", _impact_spot, 0.5, 1.0, false)

	_stage = Stage.SWOOP_LAND_PAUSE
	_timer = 0.0
	if _animator != null:
		_animator.speed_scale = 1.0
		_animator.play(PyralonPhaseThreeRig.IDLE_UPRIGHT, 0.12)


func _begin_dash_warn(cfg: PyralonData) -> void:
	_stage = Stage.DASH_WARN
	_timer = 0.0
	_dash_lock_flashed = false
	_bird.set_air_pose(false)
	_bird.velocity = Vector3.ZERO
	_dash_origin = _bird.field.floor_at(_bird.global_position)
	_bird.global_position = _dash_origin
	_dash_dir = _compute_target_dash_dir()
	_bird.face_instantly(_dash_dir)
	_dash_dist = _compute_target_dash_distance(_dash_dir, cfg)
	if _animator != null:
		var dur := maxf(cfg.p3_swoop_dash_warn_time, 0.18)
		_animator.speed_scale = PyralonPhaseThreeRig.DASH_WINDUP_LEN / dur
		_animator.play(PyralonPhaseThreeRig.DASH_WINDUP, 0.08)


func _step_dash_warn(delta: float, cfg: PyralonData) -> void:
	var dur := maxf(cfg.p3_swoop_dash_warn_time, 0.18)
	var u := clampf(_timer / dur, 0.0, 1.0)
	var track_ratio := clampf(cfg.p3_swoop_dash_track_ratio, 0.10, 0.90)
	_bird.velocity = Vector3.ZERO
	if u < track_ratio and _bird.has_target():
		_bird.face_direction(_compute_target_dash_dir(), delta)
		_dash_dir = _bird.get_facing_direction().slide(Vector3.UP)
		_dash_dir = _dash_dir.normalized() if _dash_dir.length_squared() > 0.001 else Vector3.BACK
		_dash_dist = _compute_target_dash_distance(_dash_dir, cfg)
	else:
		if not _dash_lock_flashed:
			_dash_lock_flashed = true
			_fx.flash_lock_glint(_bird.global_position + Vector3.UP * 1.4)
			_play_p3_or_fallback(&"p3_sky_swoop_lock", &"skydive_warn", _bird.global_position, -2.5, 1.15, false)
	var lock_u := clampf((u - track_ratio) / maxf(1.0 - track_ratio, 0.05), 0.0, 1.0)
	var reveal_u := clampf(u / maxf(track_ratio * 0.80, 0.15), 0.12, 1.0)
	_fx.show_dash_lane(_dash_origin, _dash_dir, _dash_dist, cfg.p3_swoop_dash_width, reveal_u, lock_u)
	if u >= 1.0:
		_begin_dash_glide(cfg)


func _begin_dash_glide(cfg: PyralonData) -> void:
	_stage = Stage.DASH_GLIDE
	_timer = 0.0
	_dash_gold_sent = 0
	_dash_ghosts_sent = 0
	_dash_hits.clear()
	_fx.hide_dash_lane()

	_dash_origin = _bird.global_position
	_dash_dist = _measure_safe_dash_space(_dash_origin, _dash_dir, _dash_dist)
	_prev_dash_pos = _dash_origin
	if _dash_dist < 0.8:
		_enter_dash_recover()
		return

	# Tạm tắt va chạm thân với Player (layer 2) để lướt xuyên ngọt qua sau lưng Player như Gấu Bắc Cực.
	_saved_collision_mask = _bird.collision_mask
	_bird.collision_mask = _saved_collision_mask & ~PLAYER_BODY_LAYER
	_body_ghosted = true

	var end_pos := _dash_origin + _dash_dir * _dash_dist
	_fx.spawn_flight_trail(_dash_origin + Vector3.UP * 1.05, end_pos + Vector3.UP * 1.05, maxf(cfg.p3_swoop_dash_width, 1.6), 0.48)
	_fx.spawn_afterimage(_dash_origin + Vector3.UP * 0.85, _dash_dir, 0.42)
	_dash_ghosts_sent = 1
	if _animator != null:
		_animator.speed_scale = 1.35
		_animator.play(PyralonPhaseThreeRig.DASH_GLIDE, 0.05)
	_play_p3_or_fallback(&"p3_flame_dash_glide", &"wing_beat_heavy", _dash_origin, 0.0, 1.08 + float(_dash_index) * 0.04, true)
	ScreenShake.add_trauma_at(0.26, _dash_origin, 8.0, 20.0)


func _step_dash_glide(_delta: float, cfg: PyralonData) -> void:
	var dur := maxf(cfg.p3_swoop_dash_duration, 0.08)
	var u := clampf(_timer / dur, 0.0, 1.0)
	var eased := 1.0 - pow(1.0 - u, 2.2)
	var next_pos := _dash_origin + _dash_dir * (_dash_dist * eased)
	_bird.velocity = Vector3.ZERO
	_bird.global_position = _bird.field.floor_at(next_pos)
	_sweep_dash_damage(_prev_dash_pos, _bird.global_position, cfg)
	_prev_dash_pos = _bird.global_position

	var trail_from := _dash_origin + Vector3.UP * 1.5
	var trail_to := _dash_origin + _dash_dir * _dash_dist + Vector3.UP * 1.5
	_dash_gold_sent = _drop_gold_along_segment(trail_from, trail_to, u, _dash_gold_sent, cfg.p3_swoop_dash_gold_count, 0.18, cfg)
	if _dash_ghosts_sent < 3 and u >= float(_dash_ghosts_sent) * 0.34:
		_dash_ghosts_sent += 1
		_fx.spawn_afterimage(_bird.global_position + Vector3.UP * 0.85, _dash_dir, 0.38)

	if u >= 1.0:
		_dash_gold_sent = _drop_gold_along_segment(trail_from, trail_to, 1.0, _dash_gold_sent, cfg.p3_swoop_dash_gold_count, 0.18, cfg)
		_enter_dash_recover()


func _enter_dash_recover() -> void:
	_restore_player_body_collision()
	_stage = Stage.DASH_RECOVER
	_timer = 0.0
	_bird.velocity = Vector3.ZERO
	if _animator != null:
		_animator.speed_scale = 1.0
		_animator.play(PyralonPhaseThreeRig.IDLE_UPRIGHT, 0.10)


func _begin_return_center(cfg: PyralonData) -> void:
	_restore_player_body_collision()
	_stage = Stage.RETURN_CENTER
	_timer = 0.0
	_start_origin = _bird.field.floor_at(_bird.global_position)
	var dur := maxf(cfg.p3_swoop_return_time, 0.25)
	if _animator != null:
		_animator.speed_scale = PyralonPhaseThreeRig.SLOW_ASCEND_LEN / dur
		_animator.play(PyralonPhaseThreeRig.SLOW_ASCEND, 0.14)
	_bird.play_sfx(&"wing_beat_heavy", -1.0, 1.0)


func _step_return_center(cfg: PyralonData) -> void:
	var dur := maxf(cfg.p3_swoop_return_time, 0.25)
	var u := clampf(_timer / dur, 0.0, 1.0)
	_bird.velocity = Vector3.ZERO
	_bird.global_position = _start_origin.lerp(_arena_center, smoothstep(0.0, 1.0, u))
	_bird.set_air_pose(_bird.pose.displacement().y > 0.14 or u >= 0.25)
	_bird.lock_p3_gate_facing()
	if u >= 1.0:
		_bird.global_position = _arena_center
		_bird.lock_p3_gate_facing()
		_bird.reset_physics_interpolation()
		_finish_move()


func _finish_move() -> void:
	cleanup_immediate()
	if _bird.is_previewing() and _bird.get_active_preview_id() == Pyralon.P3_SOLAR_SWOOP:
		_bird.end_move_preview()
		return
	state_machine.transition_to(&"PyralonP3Kneel")


func _sweep_dash_damage(from_pos: Vector3, to_pos: Vector3, cfg: PyralonData) -> void:
	var world := _bird.get_world_3d()
	if world == null:
		return
	var seg := (to_pos - from_pos).slide(Vector3.UP)
	var seg_len := seg.length()
	var width := maxf(cfg.p3_swoop_dash_width, 1.4)
	_box.size = Vector3(width, 2.5, maxf(seg_len + 1.4, 1.6))
	var mid := (from_pos + to_pos) * 0.5 + Vector3.UP * 1.2
	var yaw := atan2(_dash_dir.x, _dash_dir.z)
	_shape_query.transform = Transform3D(Basis(Vector3.UP, yaw), mid)
	for hit: Dictionary in world.direct_space_state.intersect_shape(_shape_query, 6):
		var hb := hit["collider"] as HurtboxComponent
		if hb != null and hb.owner is Player and not hb in _dash_hits:
			_dash_hits.append(hb)
			var side := Vector3(-_dash_dir.z, 0.0, _dash_dir.x).normalized()
			var p_node := hb.owner as Node3D
			var sign_side := 1.0 if (p_node != null and (p_node.global_position - mid).dot(side) >= 0.0) else -1.0
			var push := (side * sign_side * 0.8 + _dash_dir * 0.2).normalized()
			_bird.field.hit_damage(hb, maxi(1, cfg.p3_swoop_dash_damage), push, 1.0)


func _drop_gold_along_segment(from_air: Vector3, to_air: Vector3, progress: float, sent_so_far: int, target_total: int, drop_dur: float, cfg: PyralonData) -> int:
	if target_total <= 0:
		return sent_so_far
	var sent := sent_so_far
	var auto_delay := maxf(cfg.phase_three_gold_auto_detonate_delay, 0.20)
	while sent < target_total:
		var thresh := (float(sent) + 0.5) / float(target_total)
		if progress + 0.001 < thresh:
			break
		var pos_air := from_air.lerp(to_air, thresh)
		var lateral := Vector3(-_dash_dir.z, 0.0, _dash_dir.x) * (0.45 if (sent % 2 == 0) else -0.45)
		var land := _bird.field.floor_at(pos_air + lateral)
		_bird.field.drop_gold_auto(pos_air, land, auto_delay, drop_dur)
		sent += 1
	return sent


func _compute_perch_floor(impact: Vector3, cfg: PyralonData) -> Vector3:
	var dir := (_arena_center - impact).slide(Vector3.UP)
	if dir.length_squared() < 0.04:
		dir = Vector3.FORWARD
	else:
		dir = dir.normalized()
	var want_dist := clampf(cfg.p3_swoop_perch_radius, 5.0, 14.0)
	var candidate := impact + dir * want_dist
	var from_c := candidate - _arena_center
	if from_c.length() > 13.5:
		candidate = _arena_center + from_c.normalized() * 13.5
	candidate = _bird.field.floor_at(candidate)
	var wall_hit := _bird.field.wall_between(_arena_center + Vector3.UP * 1.1, candidate + Vector3.UP * 1.1)
	if not wall_hit.is_empty():
		var wp := wall_hit["position"] as Vector3
		var inward := (_arena_center - wp).slide(Vector3.UP).normalized()
		candidate = _bird.field.floor_at(wp + inward * 2.2)
	return candidate


func _compute_target_dash_dir() -> Vector3:
	if _bird.has_target():
		var to_p := (_bird.target.global_position - _bird.global_position).slide(Vector3.UP)
		if to_p.length_squared() > 0.01:
			return to_p.normalized()
	var away := (_arena_center - _bird.global_position).slide(Vector3.UP)
	return away.normalized() if away.length_squared() > 0.01 else Vector3.BACK


func _compute_target_dash_distance(dir: Vector3, cfg: PyralonData) -> float:
	var min_d := maxf(cfg.p3_swoop_dash_min_dist, 4.0)
	var max_d := maxf(cfg.p3_swoop_dash_max_dist, min_d)
	var want_d := min_d
	if _bird.has_target():
		var to_p := (_bird.target.global_position - _bird.global_position).slide(Vector3.UP)
		var proj := to_p.dot(dir)
		if proj > 0.4:
			want_d = clampf(maxf(min_d, proj + 4.2), min_d, max_d)
	return _measure_safe_dash_space(_bird.global_position, dir, want_d)


func _measure_safe_dash_space(origin: Vector3, dir_flat: Vector3, want_dist: float) -> float:
	if want_dist <= 0.1 or _bird.get_world_3d() == null:
		return want_dist
	var dir := Vector3(dir_flat.x, 0.0, dir_flat.z).normalized()
	if dir.is_zero_approx():
		return 0.0
	var space := _bird.get_world_3d().direct_space_state
	var from_p := origin + Vector3.UP * 1.15
	var to_p := from_p + dir * (want_dist + WALL_CLEARANCE)
	var wall_q := PhysicsRayQueryParameters3D.create(from_p, to_p, WALL_LAYER_MASK)
	wall_q.collide_with_areas = false
	wall_q.collide_with_bodies = true
	var wall_hit := space.intersect_ray(wall_q)
	var max_clear := want_dist
	if not wall_hit.is_empty():
		var hp := wall_hit["position"] as Vector3
		var hit_d := Vector2(hp.x - origin.x, hp.z - origin.z).length()
		max_clear = clampf(hit_d - WALL_CLEARANCE, 0.0, want_dist)
	return max_clear


func _restore_player_body_collision() -> void:
	if _body_ghosted and is_instance_valid(_bird):
		_bird.collision_mask = _saved_collision_mask
		_body_ghosted = false


func _sample_target_floor() -> Vector3:
	var raw := _bird.target.global_position if _bird.has_target() else _arena_center
	return _bird.field.floor_at(raw)


func _sky_center_pos(cfg: PyralonData) -> Vector3:
	return _bird.global_position + Vector3.UP * (cfg.p3_swoop_aerial_height + 2.35)


func _face_flat(vec: Vector3) -> void:
	var flat := vec.slide(Vector3.UP)
	if flat.length_squared() > 0.01:
		_bird.face_instantly(flat.normalized())


func _play_p3_or_fallback(primary: StringName, fallback: StringName, world_pos: Vector3, vol_db: float, pitch: float, rand_pitch: bool) -> void:
	if _bird == null:
		return
	if _bird.sfx != null and _bird.sfx.sfx != null and _bird.sfx.sfx.get_stream(primary) != null:
		_bird.play_sfx_at(primary, world_pos, vol_db, pitch, 0.0, rand_pitch)
	else:
		_bird.play_sfx_at(fallback, world_pos, vol_db, pitch, 0.0, rand_pitch)
