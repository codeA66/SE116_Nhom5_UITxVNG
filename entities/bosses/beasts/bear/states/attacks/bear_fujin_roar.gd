extends EnemyState
## Chiêu 2 Vân Hùng Linh Thủ: Gầm Bão Fujin.
## - Pha 1: 3 đợt sóng cách nhau 0.8s; dải hitbox mỏng forgiving (nhỏ hơn visual, ngắt trước khi mờ).
## - Pha 3 tiến hóa: sóng lan CHẬM (~6.8 m/s) phủ TOÀN BỘ arena tới tận tường buộc player lướt xuyên qua;
##   chỉ khi sóng trước chạm tường xong mới chờ nhịp thở ngắn rồi tung đợt tiếp theo (đủ 3 đợt).

enum Phase { ANTICIPATION, ROAR, RECOVER }

const ROAR_CLIP := &"Bear_Buff"
const ROAR_HOLD_START_POS: float = 1.25
const ROAR_HOLD_END_POS: float = 1.80
const POST_WAVE_HOLD: float = 0.22
const P1_DAMAGE_RADIUS_RATIO: float = 0.88
const P1_HIT_BAND_RATIO: float = 0.28
const P3_HIT_BAND_RATIO: float = 0.24

var _bear: WindBear
var _anim: AnimationPlayer
var _skill: WindBeastSkill
var _phase: Phase = Phase.ANTICIPATION
var _timer: float = 0.0
var _rings_emitted: int = 0
var _ring_timer: float = 0.0
var _windup_started: bool = false
var _full_arena: bool = false
var _arena_max_radius: float = 26.0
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
	_rings_emitted = 0
	_ring_timer = 0.0
	_windup_started = false
	_full_arena = _bear.is_fujin_roar_full_arena()
	_arena_max_radius = _measure_arena_wall_radius() if _full_arena else _skill.area_radius
	_bear.velocity.x = 0.0
	_bear.velocity.z = 0.0
	if _bear.has_target():
		var d := (_bear.target.global_position - _bear.global_position).slide(Vector3.UP)
		if d.length_squared() > 0.001:
			_bear.face_instantly(d.normalized())

	_bear.play_action(_skill.anticipation_animation if not _skill.anticipation_animation.is_empty() else &"Bear_IdleCombat", 1.0, 0.12)
	var col_a := Color(1.0, 0.86, 0.36, 1.0) if _full_arena else _skill.vfx_color_primary
	_bear.fx.show_telegraph_circle(
		_bear.global_position, _arena_max_radius if _full_arena else _skill.area_radius,
		col_a, _skill.vfx_color_secondary
	)
	_bear.vfx.set_fujin_charge(0.55 if _full_arena else 0.45)
	_bear.play_sfx(&"fujin_roar_charge")


func exit() -> void:
	if _anim != null:
		_anim.speed_scale = 1.0
	if _bear == null:
		return
	_bear.stop_sfx(&"fujin_roar_charge")
	_bear.fx.hide_telegraph()
	_bear.vfx.set_roar_vortex_active(false)
	_bear.vfx.set_fujin_charge(_bear.get_phase_idle_glow())


func is_actively_attacking() -> bool:
	return _phase == Phase.ROAR


func physics_update(delta: float) -> void:
	_bear.apply_gravity(delta)
	_bear.velocity.x = 0.0
	_bear.velocity.z = 0.0
	_bear.move_and_slide()

	var pace := _bear.pace_scale()
	_timer += delta

	match _phase:
		Phase.ANTICIPATION:
			var dur := maxf(_skill.anticipation_time / pace, 0.30)
			var u := clampf(_timer / dur, 0.0, 1.0)
			_bear.fx.set_telegraph_progress(u)
			_bear.vfx.set_fujin_charge(lerpf(0.45, 1.48, u))
			if not _windup_started and u >= 0.48:
				_windup_started = true
				var remaining := maxf(dur * 0.52, 0.15)
				var prep_speed := 0.90 / remaining
				_bear.play_action(ROAR_CLIP, clampf(prep_speed, 0.8, 2.2), 0.14)
			if _timer >= dur:
				_begin_roar()

		Phase.ROAR:
			var total_rings := maxi(_skill.wave_count, 1)
			var pos_t := _anim.current_animation_position if _anim.current_animation == ROAR_CLIP else ROAR_HOLD_END_POS
			if pos_t >= ROAR_HOLD_START_POS and pos_t < ROAR_HOLD_END_POS:
				_anim.speed_scale = 0.08
			elif pos_t >= ROAR_HOLD_END_POS:
				_anim.seek(ROAR_HOLD_START_POS, true)
				_anim.speed_scale = 0.08
			else:
				_anim.speed_scale = 1.45 * pace

			if _full_arena and _bear.is_fujin_roar_wait_for_wall():
				# Pha 3: chỉ khi sóng trước đã chạm tường xong mới chờ khoảng nghỉ ngắn rồi tung sóng mới.
				if _rings_emitted == 0:
					_emit_typhoon_ring(0)
					_rings_emitted = 1
					_ring_timer = 0.0
				elif not _bear.fx.has_active_damaging_ring():
					_ring_timer += delta
					if _rings_emitted < total_rings and _ring_timer >= _bear.get_fujin_roar_wall_pause():
						_ring_timer = 0.0
						_emit_typhoon_ring(_rings_emitted)
						_rings_emitted += 1
					elif _rings_emitted >= total_rings and _ring_timer >= POST_WAVE_HOLD:
						_begin_recover()
			else:
				var interval := maxf(_skill.wave_interval, 0.25)
				_ring_timer += delta
				if _rings_emitted < total_rings and (_rings_emitted == 0 or _ring_timer >= interval):
					_ring_timer = 0.0
					_emit_typhoon_ring(_rings_emitted)
					_rings_emitted += 1
				if _rings_emitted >= total_rings and _ring_timer >= POST_WAVE_HOLD:
					_begin_recover()

		Phase.RECOVER:
			var clip_len := _anim.get_animation(ROAR_CLIP).length if _anim.has_animation(ROAR_CLIP) else 3.0
			var pos_t := _anim.current_animation_position if _anim.current_animation == ROAR_CLIP else clip_len
			_bear.vfx.set_fujin_charge(lerpf(1.1, _bear.get_phase_idle_glow(), clampf(_timer / 0.65, 0.0, 1.0)))
			if _anim.current_animation != ROAR_CLIP or not _anim.is_playing() or pos_t >= clip_len - 0.05:
				_bear.complete_skill(_skill, true)
				if not _bear.is_previewing_move():
					if _bear.consume_pending_phase_transition():
						return
					state_machine.transition_to(_bear.chase_state if _bear.has_target() else &"Idle")


func _begin_roar() -> void:
	_phase = Phase.ROAR
	_timer = 0.0
	_ring_timer = 0.0
	_bear.stop_sfx(&"fujin_roar_charge")
	_bear.fx.hide_telegraph()
	_bear.vfx.set_roar_vortex_active(true)
	if _anim.current_animation != ROAR_CLIP:
		_bear.play_action(ROAR_CLIP, 1.45 * _bear.pace_scale(), 0.08)
		_anim.seek(0.92, true)
	else:
		_anim.speed_scale = 1.45 * _bear.pace_scale()


func _emit_typhoon_ring(index: int) -> void:
	ScreenShake.add_trauma(_skill.camera_trauma * (1.0 if index == 0 else 0.72))
	_bear.play_sfx(&"fujin_ring_blast", 0.0, float(index) * 0.04)
	var col_a := Color(1.0, 0.86, 0.38, 1.0) if (_full_arena and index % 2 == 0) else (_skill.vfx_color_primary if index % 2 == 0 else _skill.vfx_color_secondary)
	var col_b := _skill.vfx_color_primary if (_full_arena and index % 2 == 0) else (_skill.vfx_color_secondary if index % 2 == 0 else _skill.vfx_color_primary)

	var max_rad := _arena_max_radius if _full_arena else _skill.area_radius
	var speed := _bear.get_fujin_roar_wave_speed(_skill)
	var dmg_max := max_rad * (0.96 if _full_arena else P1_DAMAGE_RADIUS_RATIO)
	var band_ratio := P3_HIT_BAND_RATIO if _full_arena else P1_HIT_BAND_RATIO
	var height := maxf(_skill.wave_height, 1.35 if _full_arena else 1.25)

	_bear.fx.spawn_shockwave_ring(
		_bear.global_position,
		1.55, max_rad, speed,
		_skill.ring_thickness, height,
		_skill.damage, _skill.push_force, col_a, col_b,
		Basis.IDENTITY, dmg_max, band_ratio
	)
	_bear.fx.spawn_shockwave_ring(
		_bear.global_position + Vector3(0.0, 0.14, 0.0),
		1.10, max_rad * 0.94, speed * 0.97,
		_skill.ring_thickness * 0.58, maxf(height * 0.72, 0.85),
		0, 0.0, col_b, Color.WHITE
	)
	_bear.fx.spawn_wind_shard_burst(
		_bear.global_position + Vector3(0.0, 0.85, 0.0),
		Vector3.UP, 10, 7.5, 0.42, col_b, 1.05, 1.65
	)
	_bear.fx.spawn_impact_burst(_bear.global_position, 8, 5.4, 0.40, col_b, 0.80, 1.15)


func _begin_recover() -> void:
	_phase = Phase.RECOVER
	_timer = 0.0
	_bear.vfx.set_roar_vortex_active(false)
	if _anim.current_animation == ROAR_CLIP:
		_anim.seek(maxf(_anim.current_animation_position, ROAR_HOLD_END_POS), true)
		_anim.speed_scale = 1.25 * _bear.pace_scale()
	else:
		_bear.play_anim(&"Idle")


## Đo khoảng cách tới tường xa nhất quanh Gấu bằng 8 tia ngang để sóng Pha 3 phủ trọn arena tới khi chạm tường.
func _measure_arena_wall_radius() -> float:
	if not _bear.is_inside_tree():
		return 26.0
	var space := _bear.get_world_3d().direct_space_state
	var origin := Vector3(_bear.global_position.x, _bear.global_position.y + 1.0, _bear.global_position.z)
	var max_dist := 16.0
	for i: int in 8:
		var ang := TAU * float(i) / 8.0
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		_ray_query.from = origin
		_ray_query.to = origin + dir * 36.0
		var hit := space.intersect_ray(_ray_query)
		if not hit.is_empty():
			var hit_pos: Vector3 = hit["position"]
			var d: float = (hit_pos - origin).slide(Vector3.UP).length()
			if d > max_dist:
				max_dist = d
	return clampf(max_dist + 0.6, 16.0, 34.0)
