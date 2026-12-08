class_name JarlP2DualDashXRift
extends EnemyState
## Đòn Phase 2 #2 — Song Dao Xung Phong Chém Chữ X & Vết Nứt Chữ X Cực Đại Trực Tiếp:
## 1) Tái kết tinh song song với pha triệu hồi song dao (thiết kế gốc Phase 1) đưa bắt chéo trước ngực (BearActions/Claw_Windup)
##    + hiện đường cảnh báo thẳng trên mặt sàn bám Player đầu pha rồi khóa cứng hướng lao;
## 2) Lao vút xuyên qua vị trí Player kiểu anime cross-dash (tạm tắt va chạm thân với Player để không đẩy kẹt),
##    để lại 3 Dư Ảnh Pha Lê Băng + dải After-Slash chữ X 2 tầng stylized, gây sát thương dọc đường lao (tối đa 1 hit);
## 3) Dừng giữ dáng mở rộng 2 tay chữ X cuối đường lao 0.40s -> 2 dao lóe sáng kích hoạt Cảnh Báo Dòng Chảy Không Gian tại Player
##    (track 0.20s -> khóa 0.30s -> bùng nổ Chém Chữ X Không Gian Cực Đại 5 tầng trực tiếp gây 1 hit sát thương lớn, rồi tan mượt) -> vỡ tan song dao & về nghỉ tự do.

const CLIP := &"BearActions/Claw_Windup"
const CLIP_T_WINDUP_START: float = 0.14
const CLIP_T_CROSS_PEAK: float = 0.88
const CLIP_T_OPEN_END: float = 1.12
const CLIP_T_HOLD_END: float = 1.22
const CONJURE_DURATION: float = 0.28
const WALL_CLEARANCE: float = 1.50
const PLAYER_BODY_LAYER: int = 2

enum Phase { WINDUP, DASH_SLASH, END_HOLD }

var _jarl: FrostguardJarl
var _data: FrostguardJarlPhase2Data
var _anim: AnimationPlayer
var _dash_fx: JarlP2DashXFx
var _last_direct_warning: JarlP2DirectXWarning

var _phase: Phase = Phase.WINDUP
var _phase_elapsed: float = 0.0
var _cross_glint_fired: bool = false
var _pre_dash_condense_fired: bool = false
var _direct_x_fired: bool = false
var _dash_spark_stage: int = 0
var _condense_fxs: Array[JarlPhase2WeaponCondenseFx] = []

var _dash_dir: Vector3 = Vector3.BACK
var _dash_distance: float = 12.0
var _dash_moved: float = 0.0
var _dash_active_duration: float = 0.24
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
		Phase.DASH_SLASH:
			return &"DASH_SLASH"
		Phase.END_HOLD:
			return &"END_HOLD"
		_:
			return &"IDLE"


func get_dash_afterimages_spawned() -> int:
	return _dash_afterimages_spawned


func get_last_direct_warning() -> JarlP2DirectXWarning:
	return _last_direct_warning


func did_pre_dash_condense_fire() -> bool:
	return _pre_dash_condense_fired


func enter(_previous: StringName) -> void:
	_jarl = enemy as FrostguardJarl
	if _jarl == null:
		return
	_data = _jarl.phase2_data if _jarl.phase2_data != null else FrostguardJarlPhase2Data.new()
	_anim = _jarl.animation_player()
	_dash_fx = null
	_last_direct_warning = null

	_phase = Phase.WINDUP
	_phase_elapsed = 0.0
	_cross_glint_fired = false
	_pre_dash_condense_fired = false
	_direct_x_fired = false
	_clear_condense_fxs()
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

	if _anim != null and _anim.has_animation(CLIP):
		_anim.play(CLIP, 0.0, 0.0)
		_anim.seek(CLIP_T_WINDUP_START, true, true)

	if _jarl.vfx != null:
		_jarl.vfx.clear_bone_pose_overrides()
		_jarl.vfx.set_lock_hips_xz(false)
		# Giữ nguyên thiết kế song dao băng Phase 1 (ice_dagger_makeshift.glb) cho cả 2 tay.
		_jarl.vfx.begin_conjure(FrostguardJarlVfx.WeaponMode.ICE_DUAL_DAGGERS, CONJURE_DURATION, _jarl.ice_fx, 14)

	# Mở đường cảnh báo thẳng trên sàn ngay lập tức (song song pha tái kết tinh từ Blink).
	_dash_fx = JarlP2DashXFx.new()
	_dash_fx.name = &"JarlP2DashXFx"
	_jarl.ice_fx.mount_arena_hazard(_jarl, _dash_fx)
	_dash_fx.begin_lane(_jarl.global_position, _dash_dir, _dash_distance, _data.dual_dash_width)


func exit() -> void:
	if not is_instance_valid(_jarl):
		return
	_restore_player_body_collision()
	_clear_condense_fxs()
	if _anim != null:
		_anim.speed_scale = 1.0
	if _jarl.vfx != null:
		_jarl.vfx.clear_bone_pose_offsets()
		_jarl.vfx.set_weapon_glow_boost(0.0)
		_jarl.vfx.set_weapon_crack(0.0, 0.0)
	if is_instance_valid(_dash_fx):
		_dash_fx.finish_dash_trails()


func physics_update(delta: float) -> void:
	if _jarl == null or _jarl.is_dead():
		return
	_phase_elapsed += delta

	if _phase == Phase.DASH_SLASH:
		_tick_dash_slash(delta)
		return

	_jarl.apply_gravity(delta)
	_jarl.velocity.x = 0.0
	_jarl.velocity.z = 0.0

	match _phase:
		Phase.WINDUP:
			_tick_windup(delta)
		Phase.END_HOLD:
			_tick_end_hold()


func _tick_windup(delta: float) -> void:
	var dur := maxf(_data.dual_dash_windup_duration, 0.20)
	var u := clampf(_phase_elapsed / dur, 0.0, 1.0)
	var condense_dur := clampf(_data.dual_dash_condense_duration, 0.06, dur * 0.45)
	var condense_start_u := clampf(1.0 - condense_dur / dur, 0.50, 0.94)
	# Khóa hướng lao trước khi vào nhịp 0.20s tụ năng lượng & bừng sáng cuối pha windup (phương án 1.A).
	var track_ratio := minf(clampf(_data.dual_dash_track_ratio, 0.10, 0.90), condense_start_u)

	var lock_u := 0.0
	if u < track_ratio:
		if _jarl.has_target():
			_jarl.turn_toward_target(delta, 8.5)
		_dash_dir = _jarl.get_facing_direction()
		_dash_distance = _compute_target_dash_distance(_dash_dir)
	else:
		lock_u = clampf((u - track_ratio) / maxf(1.0 - track_ratio, 0.05), 0.0, 1.0)

	var anim_u := 1.0 - pow(1.0 - u, 2.1)
	if _anim != null and _anim.current_animation == CLIP:
		_anim.seek(lerpf(CLIP_T_WINDUP_START, CLIP_T_CROSS_PEAK, anim_u), true, true)
	_apply_dash_pose(lerpf(-6.0, 6.0, anim_u), 0.0)

	# Nhịp 0.20s cuối trước khi bật lướt: tụ năng lượng hút vào cả 2 lưỡi song đao rồi bừng sáng chói báo Player né!
	if not _pre_dash_condense_fired and u >= condense_start_u:
		_pre_dash_condense_fired = true
		_spawn_dual_dagger_condense(condense_dur)

	if _jarl.vfx != null:
		if u < condense_start_u:
			_jarl.vfx.set_weapon_glow_boost(lerpf(0.25, 2.25, u / maxf(condense_start_u, 0.05)))
		else:
			var cu := clampf((u - condense_start_u) / maxf(1.0 - condense_start_u, 0.04), 0.0, 1.0)
			_jarl.vfx.set_weapon_glow_boost(lerpf(2.35, 5.85, pow(cu, 1.35)))

	if is_instance_valid(_dash_fx):
		var reveal_u := clampf(u / maxf(track_ratio * 0.85, 0.15), 0.15, 1.08)
		_dash_fx.update_lane(_jarl.global_position, _dash_dir, _dash_distance, reveal_u, lock_u)

	# Lóe sao nhẹ lúc vừa khóa hướng lao.
	if not _cross_glint_fired and u >= track_ratio:
		_cross_glint_fired = true
		if _jarl.vfx != null:
			var mid_hand := (_jarl.vfx.get_right_hand_world_pos() + _jarl.vfx.get_left_hand_world_pos()) * 0.5
			var host: Node = _jarl.get_parent() if _jarl.get_parent() != null else _jarl
			JarlSlashAftermath.spawn_anticipation_flare(host, mid_hand, 1.95, 0.20)
			_jarl.vfx.pulse_phase2_halo_attack()

	if u >= 1.0:
		_enter_dash_slash()


func _enter_dash_slash() -> void:
	_phase = Phase.DASH_SLASH
	_phase_elapsed = 0.0
	_dash_moved = 0.0
	_dash_afterimages_spawned = 0
	_dash_spark_stage = 0
	_dash_hits.clear()
	_prev_dash_pos = _jarl.global_position

	# Tính lại quãng lao thực tế theo hướng đã khóa (luôn dừng an toàn trước vách tường & không lao hụt sàn).
	_dash_distance = _measure_safe_dash_space(_jarl.global_position, _dash_dir, _dash_distance)
	if _dash_distance < 0.8:
		_enter_end_hold()
		return

	# Co giãn thời lượng lướt mượt theo quãng lao thực tế để cả lao ngắn lẫn lao 16m xuyên sân đều mạnh mẽ, dễ đọc.
	var base_dur := maxf(_data.dual_dash_duration, 0.10)
	_dash_active_duration = base_dur * clampf(_dash_distance / 11.5, 0.72, 1.45)

	# Tạm tắt va chạm thân với Player (layer 2) để gấu lao xuyên ngọt qua vị trí Player kiểu anime cross-dash mà không đẩy kẹt.
	_saved_collision_mask = _jarl.collision_mask
	_jarl.collision_mask = _saved_collision_mask & ~PLAYER_BODY_LAYER
	_player_body_ghosted = true

	if is_instance_valid(_dash_fx):
		_dash_fx.begin_dash_trails(_jarl.global_position, _dash_dir, _dash_distance)
	if _data.dual_dash_screen_shake > 0.01:
		ScreenShake.add_trauma(_data.dual_dash_screen_shake * 0.65)

	# Đạp chân bung bụi băng & thả dư ảnh pha lê đầu tiên ngay điểm xuất phát cú lao.
	if _jarl.vfx != null:
		_jarl.vfx.set_weapon_glow_boost(2.6)
		_jarl.vfx.spawn_crystal_afterimage(_data.afterimage_fade_duration, 1.95)
		_dash_afterimages_spawned = 1
		var bfx := _jarl.vfx.get_phase2_blink_fx()
		if is_instance_valid(bfx):
			bfx.play_dodge_step_fx(_jarl.global_position, _dash_dir, 16)


func _tick_dash_slash(delta: float) -> void:
	var dur := maxf(_dash_active_duration, 0.08)
	var u := clampf(_phase_elapsed / dur, 0.0, 1.0)
	# Đường cong lao vút bùng tốc mạnh ngay đầu và phanh dừng gắt ở phía sau lưng Player.
	var eased := 1.0 - pow(1.0 - u, 2.35)
	var want_dist := _dash_distance * eased
	var step_dist := maxf(want_dist - _dash_moved, 0.0)
	_dash_moved = want_dist

	_jarl.apply_gravity(delta)
	# Character._physics_process() tự gọi move_and_slide() đúng 1 lần sau physics_update().
	var speed := step_dist / maxf(delta, 0.001)
	_jarl.velocity.x = _dash_dir.x * speed
	_jarl.velocity.z = _dash_dir.z * speed

	# Quét hitbox song dao chữ X nối liền từ vị trí frame trước tới đích frame này (chống tunneling ở tốc độ cao).
	var next_pred := _jarl.global_position + _dash_dir * step_dist
	_sweep_dash_damage(_prev_dash_pos, next_pred)
	_prev_dash_pos = _jarl.global_position

	if _anim != null and _anim.current_animation == CLIP:
		_anim.seek(lerpf(CLIP_T_CROSS_PEAK, CLIP_T_OPEN_END, eased), true, true)
	_apply_dash_pose(18.0 * sin(u * PI), eased)

	if is_instance_valid(_dash_fx):
		_dash_fx.update_dash_progress(eased, _dash_moved)

	# Bắn thêm mảnh băng định hướng dọc 2 nhịp giữa đường lao cho cảm giác cắt xé không khí dày lớp hơn.
	if _jarl.ice_fx != null:
		if _dash_spark_stage == 0 and u >= 0.34:
			_dash_spark_stage = 1
			_jarl.ice_fx.spawn_directional_shatter(_jarl.global_position + Vector3.UP * 1.4, -_dash_dir, 10, 7.6, 0.90)
		elif _dash_spark_stage == 1 and u >= 0.68:
			_dash_spark_stage = 2
			_jarl.ice_fx.spawn_directional_shatter(_jarl.global_position + Vector3.UP * 1.35, -_dash_dir, 10, 8.2, 0.92)

	# Thả đều 3 tượng Dư Ảnh Pha Lê Băng dọc suốt đường lao.
	var want_ghosts := clampi(_data.dual_dash_afterimage_count, 1, JarlPhase2AfterimagePool.POOL_SIZE)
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
	if _jarl.ice_fx != null:
		_jarl.ice_fx.spawn_directional_shatter(_jarl.global_position + Vector3.UP * 0.45, _dash_dir, 12, 7.2, 0.85)
	if _jarl.vfx != null:
		_jarl.vfx.set_weapon_glow_boost(1.1)


func _tick_end_hold() -> void:
	var hold_dur := maxf(_data.dual_dash_end_hold, 0.08)
	var u := clampf(_phase_elapsed / hold_dur, 0.0, 1.0)

	if _anim != null and _anim.current_animation == CLIP:
		_anim.seek(lerpf(CLIP_T_OPEN_END, CLIP_T_HOLD_END, u), true, true)
	_apply_dash_pose(lerpf(6.0, 0.0, u), 1.0)

	if _jarl.vfx != null:
		_jarl.vfx.set_weapon_glow_boost(lerpf(0.95, 2.85, u))
		if u >= 0.65:
			_jarl.vfx.set_weapon_crack(clampf((u - 0.65) / 0.35, 0.0, 1.0), 0.0)

	# Cuối pha dừng 0.40s: 2 lưỡi song dao lóe sáng rực & kích hoạt Cảnh Báo Chữ X trực tiếp tại vị trí Player!
	if not _direct_x_fired and u >= 0.80:
		_direct_x_fired = true
		_trigger_direct_x_warning()

	if u >= 1.0:
		if not _direct_x_fired:
			_direct_x_fired = true
			_trigger_direct_x_warning()
		if _jarl.vfx != null:
			_jarl.vfx.shatter_weapon(_jarl.ice_fx, 18, 5.8)
			_jarl.vfx.clear_bone_pose_offsets()
		# Gấu lập tức tự do quay về nghỉ Phase 2 / Idle, để Cảnh Báo Chữ X & X-Rift Cực Đại chạy hoàn toàn độc lập!
		_jarl.finish_phase1_move()


func _trigger_direct_x_warning() -> void:
	if _jarl.vfx != null:
		_jarl.vfx.pulse_phase2_halo_attack()
		var host: Node = _jarl.get_parent() if _jarl.get_parent() != null else _jarl
		JarlSlashAftermath.spawn_anticipation_flare(host, _jarl.vfx.get_right_hand_world_pos(), 1.95, 0.22)
		JarlSlashAftermath.spawn_anticipation_flare(host, _jarl.vfx.get_left_hand_world_pos(), 1.95, 0.22)

	var warn := JarlP2DirectXWarning.new()
	warn.name = &"JarlP2DirectXWarning"
	_jarl.ice_fx.mount_arena_hazard(_jarl, warn)
	var fallback_p := _jarl.global_position + _dash_dir * 4.0
	var tgt: Node3D = _jarl.target if _jarl.has_target() else null
	warn.launch(_jarl, _jarl.ice_fx, _jarl.phase1_data, _data, tgt, fallback_p, _dash_dir)
	_last_direct_warning = warn


func _sweep_dash_damage(from_pos: Vector3, to_pos: Vector3) -> void:
	var world := _jarl.get_world_3d()
	if world == null:
		return
	var space := world.direct_space_state
	var seg := (to_pos - from_pos).slide(Vector3.UP)
	var seg_len := seg.length()
	var width := maxf(_data.dual_dash_width, 1.4)
	_box.size = Vector3(width, 2.75, maxf(seg_len + 1.55, 1.8))
	var mid := (from_pos + to_pos) * 0.5 + Vector3.UP * 1.35
	var yaw := atan2(_dash_dir.x, _dash_dir.z)
	_shape_query.transform = Transform3D(Basis(Vector3.UP, yaw), mid)
	for hit: Dictionary in space.intersect_shape(_shape_query, 6):
		var hb := hit["collider"] as HurtboxComponent
		if hb != null and hb.owner is Player and not hb in _dash_hits:
			_dash_hits.append(hb)
			# Hất lệch ngang nhẹ thay vì đẩy Player bay cùng chiều lao — giữ trọn cảm giác anime cross-dash lướt ngọt qua sau lưng Player!
			var p_node := hb.owner as Node3D
			var side_v := Vector3(-_dash_dir.z, 0.0, _dash_dir.x).normalized()
			var rel_side := (p_node.global_position - mid).dot(side_v) if p_node != null else 1.0
			var push_dir := (side_v * (1.0 if rel_side >= 0.0 else -1.0) - _dash_dir * 0.25).normalized()
			var info := DamageInfo.new(_data.dual_dash_damage, DamageInfo.Type.ICE, push_dir * (_data.dual_dash_knockback * 0.45), _jarl)
			info.direction = push_dir
			hb.receive_hit(info)
			if _jarl.ice_fx != null:
				_jarl.ice_fx.spawn_directional_shatter(mid, _dash_dir, 14, 9.2, 1.0)


func _compute_target_dash_distance(dir: Vector3) -> float:
	var base_d := maxf(_data.dual_dash_distance, 4.0)
	var max_d := maxf(_data.dual_dash_max_distance, base_d)
	var want_d := base_d
	if _jarl.has_target():
		var to_p := (_jarl.target.global_position - _jarl.global_position).slide(Vector3.UP)
		var proj := to_p.dot(dir)
		# Luôn lao vượt qua sau lưng Player ít nhất ~4.2m kiểu anime cross-dash (giới hạn trong max_d).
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


func _spawn_dual_dagger_condense(duration: float) -> void:
	_clear_condense_fxs()
	if _jarl == null or _jarl.vfx == null:
		return
	var host: Node = _jarl.get_parent() if _jarl.get_parent() != null else _jarl
	var fx_r := JarlPhase2WeaponCondenseFx.spawn(
		host,
		_jarl,
		func() -> Vector3:
			return _jarl.vfx.get_right_hand_world_pos() if (is_instance_valid(_jarl) and _jarl.vfx != null) else Vector3.ZERO,
		duration,
		2.25,
		2.75,
		9
	)
	var fx_l := JarlPhase2WeaponCondenseFx.spawn(
		host,
		_jarl,
		func() -> Vector3:
			return _jarl.vfx.get_left_hand_world_pos() if (is_instance_valid(_jarl) and _jarl.vfx != null) else Vector3.ZERO,
		duration,
		2.25,
		2.75,
		9
	)
	if fx_r != null:
		_condense_fxs.append(fx_r)
	if fx_l != null:
		_condense_fxs.append(fx_l)
	_jarl.vfx.pulse_phase2_halo_attack()
	ScreenShake.add_trauma(0.08)


func _clear_condense_fxs() -> void:
	for fx: JarlPhase2WeaponCondenseFx in _condense_fxs:
		if is_instance_valid(fx):
			fx.force_cancel()
	_condense_fxs.clear()


func _restore_player_body_collision() -> void:
	if _player_body_ghosted and is_instance_valid(_jarl):
		_jarl.collision_mask = _saved_collision_mask
		_player_body_ghosted = false


func _apply_dash_pose(forward_lean_deg: float, open_u: float) -> void:
	if _jarl.vfx == null:
		return
	var offsets: Dictionary[StringName, Vector3] = {
		&"spine": Vector3(forward_lean_deg * 0.55, 0.0, 0.0),
		&"chest": Vector3(forward_lean_deg * 0.45, 0.0, 0.0),
		&"head": Vector3(-forward_lean_deg * 0.65, 0.0, 0.0),
		&"upperarm.r": Vector3(0.0, lerpf(-6.0, 12.0, open_u), 0.0),
		&"upperarm.l": Vector3(0.0, lerpf(6.0, -12.0, open_u), 0.0),
	}
	_jarl.vfx.set_bone_pose_offsets(offsets)
