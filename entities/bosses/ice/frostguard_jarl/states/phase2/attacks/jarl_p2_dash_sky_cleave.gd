class_name JarlP2DashSkyCleave
extends EnemyState
## Đòn Phase 2 #3 — 2H Lướt Bổ Rìu & Chém Trời Giáng Mở Rộng:
## 1) Tái kết tinh song song với pha gồng rìu 2H dài hơn (+0.4s): rìu nháy phóng to nhẹ 1 nhịp duy nhất (~1.22x),
##    năng lượng Lam Cobalt bùng quanh đầu rìu + hiện đường cảnh báo lao thẳng bám Player rồi khóa cứng hướng;
## 2) Lao vút xuyên qua sau lưng Player (tạm tắt va chạm thân với Player để không đẩy kẹt) đồng thời bổ rìu chéo xuống,
##    thả 3 Dư Ảnh Pha Lê Băng + After-Slash rìu chéo 2 tầng stylized, gây đúng 1 hit dọc đường lao;
## 3) Dừng giữ dáng cắm rìu 0.50s cuối đường lao -> rìu lóe sáng + mở Ấn cổ tự Bắc Âu 8 cánh -> gọi Chém Trời Giáng Mở Rộng
##    (JarlGroundCleave dài hơn hẳn Phase 1, xoay bám nhẹ theo góc Player trước khi khóa 0.30s);
## 4) Giữ dáng cắm rìu cho tới khi lưỡi chém trời giáng xong -> vỡ rìu & chạy đoạn thu tay mượt rồi kết thúc state.

## Mốc xương đo thật trong JarlCombat/Melee_2H_Attack (len=1.40s):
## 0.04->0.40: giơ rìu lên đỉnh cao nhất trên đầu (hand.r Y=3.14);
## 0.40->0.82: bổ trọn nhát rìu nặng từ đỉnh đầu xuống cắm sát sàn (hand.r Y=1.45);
## 0.90->1.40: thu rìu đứng thẳng hồi tư thế.
const CLIP := &"JarlCombat/Melee_2H_Attack"
const FALLBACK_CLIP := &"CombatMelee/Melee_2H_Attack"
const CLIP_T_WINDUP_START: float = 0.04
const CLIP_T_OVERHEAD_PEAK: float = 0.40
const CLIP_T_PLANTED_IMPACT: float = 0.82
const CLIP_T_PLANTED: float = 0.90
const WINDUP_RAISE_FRAC: float = 0.34
const CONJURE_DURATION: float = 0.28
const WALL_CLEARANCE: float = 1.50
const PLAYER_BODY_LAYER: int = 2

enum Phase { WINDUP, DASH_SLAM, END_HOLD, HOLD_SKY_CLEAVE, RECOVER }

var _jarl: FrostguardJarl
var _data: FrostguardJarlPhase2Data
var _anim: AnimationPlayer
var _active_clip: StringName = CLIP
var _clip_len: float = 1.40
var _dash_fx: JarlP2DashCleaveFx
var _cleave: JarlGroundCleave
var _resonance_halo: MeshInstance3D
var _resonance_mat: ShaderMaterial

var _phase: Phase = Phase.WINDUP
var _phase_elapsed: float = 0.0
var _axe_popped: bool = false
var _axe_pop_elapsed: float = 1.0
var _cur_axe_scale: float = 1.0
var _lock_glint_fired: bool = false
var _pre_dash_condense_fired: bool = false
var _dash_spark_stage: int = 0
var _condense_fx: JarlPhase2WeaponCondenseFx

var _dash_dir: Vector3 = Vector3.BACK
var _dash_distance: float = 12.0
var _dash_moved: float = 0.0
var _dash_active_duration: float = 0.25
var _dash_afterimages_spawned: int = 0
var _dash_hits: Array[HurtboxComponent] = []
var _prev_dash_pos: Vector3 = Vector3.ZERO
var _saved_collision_mask: int = 0
var _player_body_ghosted: bool = false

# Tái sử dụng truy vấn vật lý tránh cấp phát trong vòng lặp _physics_process.
var _box := BoxShape3D.new()
var _shape_query := PhysicsShapeQueryParameters3D.new()


func _ready() -> void:
	super()
	_shape_query.shape = _box
	_shape_query.collision_mask = JarlIceFx.LAYER_PLAYER_HURTBOX
	_shape_query.collide_with_areas = true
	_shape_query.collide_with_bodies = false


func get_phase_name() -> StringName:
	match _phase:
		Phase.WINDUP:
			return &"WINDUP"
		Phase.DASH_SLAM:
			return &"DASH_SLAM"
		Phase.END_HOLD:
			return &"END_HOLD"
		Phase.HOLD_SKY_CLEAVE:
			return &"HOLD_SKY_CLEAVE"
		Phase.RECOVER:
			return &"RECOVER"
		_:
			return &"IDLE"


func get_dash_afterimages_spawned() -> int:
	return _dash_afterimages_spawned


func did_axe_pop() -> bool:
	return _axe_popped


func did_pre_dash_condense_fire() -> bool:
	return _pre_dash_condense_fired


func get_active_cleave() -> JarlGroundCleave:
	return _cleave


func enter(_previous: StringName) -> void:
	_jarl = enemy as FrostguardJarl
	if _jarl == null:
		return
	_data = _jarl.phase2_data if _jarl.phase2_data != null else FrostguardJarlPhase2Data.new()
	_anim = _jarl.animation_player()
	_active_clip = CLIP if (_anim != null and _anim.has_animation(CLIP)) else FALLBACK_CLIP
	_clip_len = _anim.get_animation(_active_clip).length if (_anim != null and _anim.has_animation(_active_clip)) else 1.40

	_dash_fx = null
	_cleave = null
	_clear_resonance_halo()
	_phase = Phase.WINDUP
	_phase_elapsed = 0.0
	_axe_popped = false
	_axe_pop_elapsed = 1.0
	_cur_axe_scale = 1.0
	_lock_glint_fired = false
	_pre_dash_condense_fired = false
	_clear_condense_fx()
	_dash_moved = 0.0
	_dash_afterimages_spawned = 0
	_dash_spark_stage = 0
	_dash_hits.clear()
	_saved_collision_mask = _jarl.collision_mask
	_player_body_ghosted = false

	_jarl.velocity = Vector3.ZERO
	_jarl.face_target_instantly()
	_dash_dir = _jarl.get_facing_direction()
	_dash_distance = _compute_target_dash_distance(_dash_dir)

	if _anim != null and _anim.has_animation(_active_clip):
		_anim.play(_active_clip, 0.0, 0.0)
		_anim.seek(CLIP_T_WINDUP_START, true, true)

	if _jarl.vfx != null:
		_jarl.vfx.clear_bone_pose_overrides()
		_jarl.vfx.set_lock_hips_xz(false)
		_jarl.vfx.begin_conjure(FrostguardJarlVfx.WeaponMode.ICE_AXE, CONJURE_DURATION, _jarl.ice_fx, 16)
		_jarl.vfx.set_axe_scale_mult(1.0)

	_dash_fx = JarlP2DashCleaveFx.new()
	_dash_fx.name = &"JarlP2DashCleaveFx"
	_jarl.ice_fx.mount_arena_hazard(_jarl, _dash_fx)
	_dash_fx.begin_lane(_jarl.global_position, _dash_dir, _dash_distance, _data.dash_cleave_dash_width)


func exit() -> void:
	if not is_instance_valid(_jarl):
		return
	_restore_player_body_collision()
	_clear_resonance_halo()
	_clear_condense_fx()
	if _anim != null:
		_anim.speed_scale = 1.0
	if _jarl.vfx != null:
		_jarl.vfx.clear_bone_pose_offsets()
		_jarl.vfx.set_axe_scale_mult(1.0)
		_jarl.vfx.set_weapon_glow_boost(0.0)
		_jarl.vfx.set_weapon_crack(0.0, 0.0)
	if is_instance_valid(_dash_fx):
		_dash_fx.finish_dash_trails()


func physics_update(delta: float) -> void:
	if _jarl == null or _jarl.is_dead():
		return
	_phase_elapsed += delta
	_step_axe_scale_pop(delta)

	if is_instance_valid(_resonance_halo) and _jarl.vfx != null:
		_resonance_halo.global_position = _jarl.vfx.get_axe_head_world_pos()
		_resonance_halo.rotation.y += delta * 4.8

	if _phase == Phase.DASH_SLAM:
		_tick_dash_slam(delta)
		return

	_jarl.apply_gravity(delta)
	_jarl.velocity.x = 0.0
	_jarl.velocity.z = 0.0

	match _phase:
		Phase.WINDUP:
			_tick_windup(delta)
		Phase.END_HOLD:
			_tick_end_hold()
		Phase.HOLD_SKY_CLEAVE:
			_tick_hold_sky_cleave()
		Phase.RECOVER:
			_tick_recover()


func _tick_windup(delta: float) -> void:
	var dur := maxf(_data.dash_cleave_windup_duration, 0.35)
	var u := clampf(_phase_elapsed / dur, 0.0, 1.0)
	# Chia rõ 2 nhịp trước khi lướt:
	# 1) [0 .. WINDUP_RAISE_FRAC]: Giơ rìu lên đỉnh cao nhất trên đầu (t=0.04 -> 0.40), rìu kết tinh xong & bùng xung phồng nhẹ 1.22x tại đỉnh;
	# 2) [WINDUP_RAISE_FRAC .. 1.0]: Đứng yên GIỮ CHẶT rìu trên đỉnh t=0.40 (không bổ xuống trước!) đồng thời trải đường cảnh báo lướt bám rồi khóa hướng!
	if u < WINDUP_RAISE_FRAC:
		if _jarl.has_target():
			_jarl.turn_toward_target(delta, 7.6)
		_dash_dir = _jarl.get_facing_direction()
		_dash_distance = _compute_target_dash_distance(_dash_dir)

		var raise_u := clampf(u / WINDUP_RAISE_FRAC, 0.0, 1.0)
		var raise_ease := 1.0 - pow(1.0 - raise_u, 2.2)
		if _anim != null and _anim.current_animation == _active_clip:
			_anim.seek(lerpf(CLIP_T_WINDUP_START, CLIP_T_OVERHEAD_PEAK, raise_ease), true, true)
		_apply_dash_pose(lerpf(-4.0, -14.0, raise_ease))
		if _jarl.vfx != null:
			_jarl.vfx.set_weapon_glow_boost(lerpf(0.25, 1.45, raise_u))
		if is_instance_valid(_dash_fx):
			_dash_fx.update_lane(_jarl.global_position, _dash_dir, _dash_distance, 0.04, 0.0, 0.0)
		return

	# Chạm đúng đỉnh giơ rìu (t = 0.40): nháy phóng to nhẹ rìu 1 nhịp duy nhất (~1.22x) + bùng xung Lam Cobalt quanh đầu rìu!
	if not _axe_popped:
		_axe_popped = true
		_axe_pop_elapsed = 0.0
		if _jarl.vfx != null:
			var host: Node = _jarl.get_parent() if _jarl.get_parent() != null else _jarl
			JarlP2DashCleaveFx.spawn_axe_surge_pulse(host, _jarl.vfx.get_axe_head_world_pos(), _jarl.ice_fx)
			_jarl.vfx.pulse_phase2_halo_attack()
			ScreenShake.add_trauma(0.12)

	# Nhịp 2 — Đứng yên giữ tư thế giơ rìu cao trên đầu (t=0.40) + hiện đường cảnh báo lướt bám rồi khóa hướng!
	var hold_span := maxf(1.0 - WINDUP_RAISE_FRAC, 0.05)
	var hold_u := clampf((u - WINDUP_RAISE_FRAC) / hold_span, 0.0, 1.0)
	var condense_dur := clampf(_data.dash_cleave_condense_duration, 0.06, dur * hold_span * 0.55)
	var condense_start_hold_u := clampf(1.0 - condense_dur / (dur * hold_span), 0.42, 0.94)
	# Đảm bảo khóa cứng hướng lao trước khi vào nhịp 0.20s tụ năng lượng & bừng sáng đầu rìu (phương án 1.A).
	var track_in_hold := minf(
		clampf((_data.dash_cleave_track_ratio - WINDUP_RAISE_FRAC) / hold_span, 0.25, 0.78),
		condense_start_hold_u
	)
	var lock_u := 0.0
	if hold_u < track_in_hold:
		if _jarl.has_target():
			_jarl.turn_toward_target(delta, 7.2)
		_dash_dir = _jarl.get_facing_direction()
		_dash_distance = _compute_target_dash_distance(_dash_dir)
	else:
		lock_u = clampf((hold_u - track_in_hold) / maxf(1.0 - track_in_hold, 0.05), 0.0, 1.0)

	# Giữ nguyên khung hình đỉnh giơ rìu (CLIP_T_OVERHEAD_PEAK = 0.40) tuyệt đối không hạ tay bổ xuống sớm!
	if _anim != null and _anim.current_animation == _active_clip:
		_anim.seek(CLIP_T_OVERHEAD_PEAK, true, true)
	_apply_dash_pose(-14.0)

	# Nhịp 0.20s cuối trước khi bật lướt bổ: tụ năng lượng hút mạnh vào đầu rìu 2H rồi bừng sáng chói báo Player né!
	if not _pre_dash_condense_fired and hold_u >= condense_start_hold_u:
		_pre_dash_condense_fired = true
		_spawn_axe_condense(condense_dur)

	if _jarl.vfx != null:
		if hold_u < condense_start_hold_u:
			_jarl.vfx.set_weapon_glow_boost(lerpf(1.75, 2.75, hold_u / maxf(condense_start_hold_u, 0.05)))
		else:
			var cu := clampf((hold_u - condense_start_hold_u) / maxf(1.0 - condense_start_hold_u, 0.04), 0.0, 1.0)
			_jarl.vfx.set_weapon_glow_boost(lerpf(2.85, 6.2, pow(cu, 1.35)))

	if is_instance_valid(_dash_fx):
		var reveal_u := clampf(hold_u / maxf(track_in_hold * 0.72, 0.14), 0.12, 1.08)
		var lane_fade := clampf(hold_u / 0.16, 0.0, 1.0) * 0.94
		_dash_fx.update_lane(_jarl.global_position, _dash_dir, _dash_distance, reveal_u, lock_u, lane_fade)

	if not _lock_glint_fired and hold_u >= track_in_hold:
		_lock_glint_fired = true
		if _jarl.vfx != null:
			var host: Node = _jarl.get_parent() if _jarl.get_parent() != null else _jarl
			JarlSlashAftermath.spawn_anticipation_flare(host, _jarl.vfx.get_axe_head_world_pos(), 2.25, 0.20)

	if u >= 1.0:
		_enter_dash_slam()


func _enter_dash_slam() -> void:
	_phase = Phase.DASH_SLAM
	_phase_elapsed = 0.0
	_dash_moved = 0.0
	_dash_afterimages_spawned = 0
	_dash_spark_stage = 0
	_dash_hits.clear()
	_prev_dash_pos = _jarl.global_position

	_dash_distance = _measure_safe_dash_space(_jarl.global_position, _dash_dir, _dash_distance)
	if _dash_distance < 0.8:
		_enter_end_hold()
		return

	var base_dur := maxf(_data.dash_cleave_dash_duration, 0.10)
	_dash_active_duration = base_dur * clampf(_dash_distance / 11.5, 0.72, 1.45)

	# Tạm tắt va chạm thân với Player (layer 2) để lao vút xuyên qua sau lưng Player sạch sẽ (phương án 1.B).
	_saved_collision_mask = _jarl.collision_mask
	_jarl.collision_mask = _saved_collision_mask & ~PLAYER_BODY_LAYER
	_player_body_ghosted = true

	if is_instance_valid(_dash_fx):
		_dash_fx.begin_cleave_dash_trails(_jarl.global_position, _dash_dir, _dash_distance)
	if _data.dash_cleave_screen_shake > 0.01:
		ScreenShake.add_trauma(_data.dash_cleave_screen_shake * 0.45)

	if _jarl.vfx != null:
		_jarl.vfx.set_weapon_glow_boost(2.8)
		_jarl.vfx.spawn_crystal_afterimage(_data.afterimage_fade_duration, 1.95)
		_dash_afterimages_spawned = 1
		var bfx := _jarl.vfx.get_phase2_blink_fx()
		if is_instance_valid(bfx):
			bfx.play_dodge_step_fx(_jarl.global_position, _dash_dir, 16)


func _tick_dash_slam(delta: float) -> void:
	var dur := maxf(_dash_active_duration, 0.08)
	var u := clampf(_phase_elapsed / dur, 0.0, 1.0)
	var eased := 1.0 - pow(1.0 - u, 2.35)
	var want_dist := _dash_distance * eased
	var step_dist := maxf(want_dist - _dash_moved, 0.0)
	_dash_moved = want_dist

	_jarl.apply_gravity(delta)
	# Character._physics_process() tự gọi move_and_slide() đúng 1 lần sau physics_update().
	var speed := step_dist / maxf(delta, 0.001)
	_jarl.velocity.x = _dash_dir.x * speed
	_jarl.velocity.z = _dash_dir.z * speed

	var next_pred := _jarl.global_position + _dash_dir * step_dist
	_sweep_dash_damage(_prev_dash_pos, next_pred)
	_prev_dash_pos = _jarl.global_position

	# Lướt CÙNG LÚC bổ trọn quỹ đạo rìu nặng từ đỉnh đầu (0.40) cắm phập xuống sàn (0.82)!
	var chop_u := pow(eased, 0.88)
	if _anim != null and _anim.current_animation == _active_clip:
		_anim.seek(lerpf(CLIP_T_OVERHEAD_PEAK, CLIP_T_PLANTED_IMPACT, chop_u), true, true)
	_apply_dash_pose(lerpf(-14.0, 20.0, chop_u))

	if is_instance_valid(_dash_fx):
		_dash_fx.update_dash_progress(eased, _dash_moved)

	# Hất văng mảnh băng nặng sang 2 bên dọc đường rìu bổ xuống cày sàn.
	if _jarl.ice_fx != null:
		if _dash_spark_stage == 0 and u >= 0.30:
			_dash_spark_stage = 1
			_jarl.ice_fx.spawn_directional_shatter(_jarl.global_position + Vector3.UP * 1.15, -_dash_dir, 12, 8.2, 0.96)
		elif _dash_spark_stage == 1 and u >= 0.66:
			_dash_spark_stage = 2
			_jarl.ice_fx.spawn_directional_shatter(_jarl.global_position + Vector3.UP * 0.70, -_dash_dir, 14, 8.8, 1.0)

	var want_ghosts := clampi(_data.dash_cleave_afterimage_count, 1, JarlPhase2AfterimagePool.POOL_SIZE)
	if want_ghosts > 1 and _dash_afterimages_spawned < want_ghosts:
		var thresh := float(_dash_afterimages_spawned) / float(want_ghosts)
		if u >= thresh:
			if _jarl.vfx != null:
				_jarl.vfx.spawn_crystal_afterimage(_data.afterimage_fade_duration, 1.90)
			_dash_afterimages_spawned += 1

	if _phase_elapsed >= dur + delta * 0.5:
		_jarl.velocity.x = 0.0
		_jarl.velocity.z = 0.0
		_enter_end_hold()


func _enter_end_hold() -> void:
	_phase = Phase.END_HOLD
	_phase_elapsed = 0.0
	_restore_player_body_collision()
	if is_instance_valid(_dash_fx):
		_dash_fx.finish_dash_trails()
	if _anim != null and _anim.current_animation == _active_clip:
		_anim.seek(CLIP_T_PLANTED_IMPACT, true, true)
	_apply_dash_pose(12.0)

	# Chấn động nặng & bụi băng hất về phía trước đúng khoảnh khắc đầu rìu bổ phập xuống đất cuối đường lao.
	var host: Node = _jarl.get_parent() if _jarl.get_parent() != null else _jarl
	var axe_p := _jarl.vfx.get_axe_head_world_pos() if _jarl.vfx != null else (_jarl.global_position + _dash_dir * 1.5)
	JarlSlashAftermath.spawn_shockwave_v2(host, Vector3(axe_p.x, _jarl.global_position.y + 0.08, axe_p.z), 0.42, 4.4, 0.36, Vector3.UP)
	if _jarl.ice_fx != null:
		_jarl.ice_fx.spawn_shatter_burst(axe_p, 16, 7.6, 1.05)
		_jarl.ice_fx.spawn_directional_shatter(Vector3(axe_p.x, _jarl.global_position.y + 0.45, axe_p.z), _dash_dir, 14, 9.2, 1.0)
	if _data.dash_cleave_screen_shake > 0.01:
		ScreenShake.add_trauma(_data.dash_cleave_screen_shake * 0.44)


func _tick_end_hold() -> void:
	var hold_dur := maxf(_data.dash_cleave_end_hold, 0.08)
	var u := clampf(_phase_elapsed / hold_dur, 0.0, 1.0)
	if _anim != null and _anim.current_animation == _active_clip:
		_anim.seek(lerpf(CLIP_T_PLANTED_IMPACT, CLIP_T_PLANTED, minf(u * 2.5, 1.0)), true, true)
	_apply_dash_pose(lerpf(12.0, 4.0, minf(u * 2.5, 1.0)))
	if _jarl.vfx != null:
		_jarl.vfx.set_weapon_glow_boost(lerpf(1.1, 3.1, u))
	if u >= 1.0:
		_summon_extended_sky_cleave()


## Dừng hết 0.50s -> rìu lóe sáng + Ấn cổ tự 8 cánh -> kích Chém Trời Giáng Mở Rộng (giữ dáng cắm rìu tới khi đánh xong, phương án 2.A).
func _summon_extended_sky_cleave() -> void:
	_phase = Phase.HOLD_SKY_CLEAVE
	_phase_elapsed = 0.0

	var host: Node = _jarl.get_parent() if _jarl.get_parent() != null else _jarl
	var axe_pos := _jarl.vfx.get_axe_head_world_pos() if _jarl.vfx != null else (_jarl.global_position + _dash_dir * 1.6)
	JarlP2DashCleaveFx.spawn_sky_summon_seal(host, _jarl.global_position, axe_pos, 3.6)
	if _jarl.vfx != null:
		_jarl.vfx.set_weapon_glow_boost(3.4)
		_jarl.vfx.pulse_phase2_halo_attack()

	var aim_dir := _dash_dir
	if _jarl.has_target():
		var to_t := (_jarl.target.global_position - _jarl.global_position).slide(Vector3.UP)
		if to_t.length_squared() > 0.04:
			aim_dir = to_t.normalized()

	_cleave = JarlGroundCleave.new()
	_cleave.name = &"JarlP2ExtendedSkyCleave"
	_jarl.ice_fx.mount_arena_hazard(_jarl, _cleave)
	_cleave.warning_locked.connect(_on_cleave_warning_locked, CONNECT_ONE_SHOT)
	_cleave.cleave_started.connect(_on_cleave_started, CONNECT_ONE_SHOT)
	_cleave.finished.connect(_on_cleave_finished, CONNECT_ONE_SHOT)
	_cleave.launch_phase2_extended(_jarl, _jarl.ice_fx, _jarl.phase1_data, _data, _jarl.global_position + aim_dir * 1.8, aim_dir)


func _tick_hold_sky_cleave() -> void:
	if _anim != null and _anim.current_animation == _active_clip:
		_anim.seek(CLIP_T_PLANTED, true, true)
	if not is_instance_valid(_cleave):
		_begin_recover()


func _on_cleave_warning_locked() -> void:
	if not is_instance_valid(_jarl) or _jarl.vfx == null:
		return
	_jarl.vfx.set_weapon_glow_boost(4.8)
	_jarl.vfx.pulse_phase2_halo_attack()
	var axe_pos := _jarl.vfx.get_axe_head_world_pos()
	_spawn_resonance_halo(axe_pos)
	var host: Node = _jarl.get_parent() if _jarl.get_parent() != null else _jarl
	JarlSlashAftermath.spawn_anticipation_flare(host, axe_pos, 2.8, 0.28)
	JarlSlashAftermath.spawn_flash_light(host, axe_pos, 6.2, 11.5, 0.28)


func _on_cleave_started() -> void:
	_clear_resonance_halo()
	if is_instance_valid(_jarl) and _jarl.vfx != null:
		_jarl.vfx.set_weapon_crack(0.72, 0.0)


func _on_cleave_finished() -> void:
	_begin_recover()


func _begin_recover() -> void:
	if _jarl == null or _jarl.is_dead() or state_machine.current_state != self or _phase == Phase.RECOVER:
		return
	_clear_resonance_halo()
	_phase = Phase.RECOVER
	_phase_elapsed = 0.0
	if _jarl.vfx != null:
		var head_pos := _jarl.vfx.get_axe_head_world_pos()
		_jarl.vfx.set_weapon_glow_boost(0.0)
		_jarl.vfx.set_axe_scale_mult(1.0)
		_jarl.vfx.shatter_weapon(_jarl.ice_fx, 20, 6.0)
		_jarl.vfx.clear_bone_pose_offsets()
		if _jarl.ice_fx != null:
			_jarl.ice_fx.spawn_shatter_burst(head_pos, 14, 6.6, 1.15)
	if _anim != null and _anim.has_animation(_active_clip):
		# Đặt lại custom_speed = 1.0 vì enter() đã play() với custom_speed = 0.0 để tự seek từng pha.
		_anim.play(_active_clip, 0.0, 1.0)
		_anim.seek(minf(CLIP_T_PLANTED, _clip_len), true)
		_anim.speed_scale = maxf(_jarl.phase1_data.axe_attack_recover_speed, 0.45) if _jarl.phase1_data != null else 1.25
	else:
		_jarl.finish_phase1_move()


func _tick_recover() -> void:
	var pos_t := _anim.current_animation_position if (_anim != null and _anim.current_animation == _active_clip) else _clip_len
	if _anim == null or _anim.current_animation != _active_clip or pos_t >= _clip_len - 0.04 or _phase_elapsed >= 1.25:
		if _anim != null:
			_anim.speed_scale = 1.0
		_jarl.finish_phase1_move()


func _step_axe_scale_pop(delta: float) -> void:
	if _axe_pop_elapsed >= 1.0:
		return
	_axe_pop_elapsed = minf(_axe_pop_elapsed + delta / 0.18, 1.0)
	var target_sc := maxf(_data.dash_cleave_axe_scale, 1.0)
	var peak_sc := target_sc * 1.12
	if _axe_pop_elapsed < 0.52:
		var k := 1.0 - pow(1.0 - (_axe_pop_elapsed / 0.52), 2.4)
		_cur_axe_scale = lerpf(1.0, peak_sc, k)
	else:
		var k2 := (_axe_pop_elapsed - 0.52) / 0.48
		_cur_axe_scale = lerpf(peak_sc, target_sc, k2)
	if _jarl.vfx != null:
		_jarl.vfx.set_axe_scale_mult(_cur_axe_scale)


func _sweep_dash_damage(from_pos: Vector3, to_pos: Vector3) -> void:
	var world := _jarl.get_world_3d()
	if world == null:
		return
	var space := world.direct_space_state
	var seg := (to_pos - from_pos).slide(Vector3.UP)
	var seg_len := seg.length()
	var width := maxf(_data.dash_cleave_dash_width, 1.5)
	_box.size = Vector3(width, 2.85, maxf(seg_len + 1.55, 1.8))
	var mid := (from_pos + to_pos) * 0.5 + Vector3.UP * 1.38
	var yaw := atan2(_dash_dir.x, _dash_dir.z)
	_shape_query.transform = Transform3D(Basis(Vector3.UP, yaw), mid)
	for hit: Dictionary in space.intersect_shape(_shape_query, 6):
		var hb := hit["collider"] as HurtboxComponent
		if hb != null and hb.owner is Player and not hb in _dash_hits:
			_dash_hits.append(hb)
			# Hất lệch ngang nhẹ để gấu lao xuyên ngọt qua sau lưng Player mà không đẩy Player chạy cùng chiều lao!
			var p_node := hb.owner as Node3D
			var side_v := Vector3(-_dash_dir.z, 0.0, _dash_dir.x).normalized()
			var rel_side := (p_node.global_position - mid).dot(side_v) if p_node != null else 1.0
			var push_dir := (side_v * (1.0 if rel_side >= 0.0 else -1.0) - _dash_dir * 0.25).normalized()
			var info := DamageInfo.new(_data.dash_cleave_dash_damage, DamageInfo.Type.ICE, push_dir * (_data.dash_cleave_dash_knockback * 0.45), _jarl)
			info.direction = push_dir
			hb.receive_hit(info)
			if _jarl.ice_fx != null:
				_jarl.ice_fx.spawn_directional_shatter(mid, _dash_dir, 14, 9.2, 1.05)


func _compute_target_dash_distance(dir: Vector3) -> float:
	var base_d := maxf(_data.dash_cleave_dash_distance, 4.0)
	var max_d := maxf(_data.dash_cleave_max_distance, base_d)
	var want_d := base_d
	if _jarl.has_target():
		var to_p := (_jarl.target.global_position - _jarl.global_position).slide(Vector3.UP)
		var proj := to_p.dot(dir)
		if proj > 0.5:
			want_d = clampf(maxf(base_d, proj + 4.2), 4.0, max_d)
	return _measure_safe_dash_space(_jarl.global_position, dir, want_d)


func _measure_safe_dash_space(origin: Vector3, dir_flat: Vector3, want_dist: float) -> float:
	if want_dist <= 0.1:
		return 0.0
	var world := _jarl.get_world_3d()
	if world == null:
		return want_dist
	var space := world.direct_space_state
	var dir := Vector3(dir_flat.x, 0.0, dir_flat.z).normalized()
	if dir.is_zero_approx():
		return 0.0

	var from_p := Vector3(origin.x, origin.y + 1.25, origin.z)
	var to_p := from_p + dir * (want_dist + WALL_CLEARANCE)
	var wall_q := PhysicsRayQueryParameters3D.create(from_p, to_p, JarlIceFx.LAYER_WORLD)
	wall_q.collide_with_areas = false
	wall_q.collide_with_bodies = true
	var wall_hit := space.intersect_ray(wall_q)
	var max_clear := want_dist
	if not wall_hit.is_empty():
		var hp: Vector3 = wall_hit["position"]
		var hit_d := Vector2(hp.x - origin.x, hp.z - origin.z).length()
		max_clear = clampf(hit_d - WALL_CLEARANCE, 0.0, want_dist)

	var try_d := max_clear
	for _step: int in range(4):
		if try_d < 0.8:
			return 0.0
		var dest := origin + dir * try_d
		var fl_q := PhysicsRayQueryParameters3D.create(
			Vector3(dest.x, origin.y + 2.4, dest.z),
			Vector3(dest.x, origin.y - 2.4, dest.z),
			JarlIceFx.LAYER_WORLD
		)
		fl_q.collide_with_areas = false
		fl_q.collide_with_bodies = true
		var fl_hit := space.intersect_ray(fl_q)
		if not fl_hit.is_empty():
			var fn: Vector3 = fl_hit["normal"]
			var fp: Vector3 = fl_hit["position"]
			if fn.y >= 0.72 and absf(fp.y - origin.y) <= 1.65:
				return try_d
		try_d = maxf(try_d - 1.5, 0.0)
	return 0.0


func _restore_player_body_collision() -> void:
	if _player_body_ghosted and is_instance_valid(_jarl):
		_jarl.collision_mask = _saved_collision_mask
		_player_body_ghosted = false


func _apply_dash_pose(forward_lean_deg: float) -> void:
	if _jarl.vfx == null:
		return
	var offsets: Dictionary[StringName, Vector3] = {
		&"spine": Vector3(forward_lean_deg * 0.55, 0.0, 0.0),
		&"chest": Vector3(forward_lean_deg * 0.45, 0.0, 0.0),
		&"head": Vector3(-forward_lean_deg * 0.65, 0.0, 0.0),
	}
	_jarl.vfx.set_bone_pose_offsets(offsets)


func _spawn_resonance_halo(pos: Vector3) -> void:
	_clear_resonance_halo()
	var host: Node = _jarl.get_parent() if _jarl.get_parent() != null else _jarl
	_resonance_halo = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(2.8, 2.8)
	_resonance_halo.mesh = pm
	_resonance_mat = ShaderMaterial.new()
	_resonance_mat.shader = JarlSlashAftermath.IMPACT_SHADER
	_resonance_mat.set_shader_parameter(&"effect", 0)
	_resonance_mat.set_shader_parameter(&"progress", 0.56)
	_resonance_mat.set_shader_parameter(&"intensity", 2.6)
	_resonance_halo.material_override = _resonance_mat
	_resonance_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(_resonance_halo)
	_resonance_halo.global_position = pos


func _spawn_axe_condense(duration: float) -> void:
	_clear_condense_fx()
	if _jarl == null or _jarl.vfx == null:
		return
	var host: Node = _jarl.get_parent() if _jarl.get_parent() != null else _jarl
	var scale_k := clampf(_cur_axe_scale, 1.0, 2.0)
	_condense_fx = JarlPhase2WeaponCondenseFx.spawn(
		host,
		_jarl,
		func() -> Vector3:
			return _jarl.vfx.get_axe_head_world_pos() if (is_instance_valid(_jarl) and _jarl.vfx != null) else Vector3.ZERO,
		duration,
		2.85 * clampf(0.82 + scale_k * 0.22, 1.0, 1.35),
		3.45 * clampf(0.85 + scale_k * 0.18, 1.0, 1.30),
		16
	)
	_jarl.vfx.pulse_phase2_halo_attack()
	ScreenShake.add_trauma(0.10)


func _clear_condense_fx() -> void:
	if is_instance_valid(_condense_fx):
		_condense_fx.force_cancel()
	_condense_fx = null


func _clear_resonance_halo() -> void:
	if is_instance_valid(_resonance_halo):
		_resonance_halo.queue_free()
	_resonance_halo = null
	_resonance_mat = null
