class_name JarlP2GiantArcSlash
extends EnemyState
## Đòn Phase 2 #1 — 1H Đại Kiếm Băng Quét Vòng Cung (~192°):
## 1) Tái kết tinh song song với windup đưa thanh Đại Kiếm Băng mới (100% băng lấp lánh, cán luôn cố định 1.0x vừa tay gấu) sang ngang;
##    3 đợt nháy sáng phóng to lưỡi kiếm & chắn tay vừa phải, năng lượng Lam Cobalt tuôn trào trong/ngoài lưỡi;
## 2) Đạt Max Size -> giữ im 0.50s khóa ánh nhìn lên Player;
## 3) Lướt nhanh áp sát trước mặt Player (0 sát thương lúc lướt) để lại 2–3 Dư Ảnh Pha Lê Băng cho vừa đúng tầm chém;
## 4) Hút tụ năng lượng ngược vào lõi lưỡi kiếm ngay khi phanh dừng (vòng hút + tia băng nhập lõi + lóe sao 4 cánh);
## 5) Vung chém vòng cung cực nhanh 1 mạch (KHÔNG khựng) tạo After-Slash 2 tầng stylized, gây sát thương melee suốt cung chém
##    và khắc khe băng cong mọc/tan mũi băng tuần tự Trái -> Phải;
## 6) Giữ dáng cuối animation 0.50s -> rạn nứt & nổ vỡ tan đại kiếm quy mô lớn (0 sát thương).

const CLIP := &"CombatMelee/Melee_1H_Slash"
const CLIP_T_DRAW_START: float = 1.24
const CLIP_T_READY_HOLD: float = 0.98
const CLIP_T_SWEEP_END: float = 0.44
const CONJURE_READY_DELAY: float = 0.34
const DASH_SWEET_SPOT_DEADBAND: float = 0.75
const DASH_WALL_CLEARANCE: float = 1.50

enum Phase {
	CHARGE_GROW,
	MAX_HOLD,
	DASH_CLOSE,
	BLADE_CONDENSE,
	FAST_SWEEP,
	END_HOLD,
}

var _jarl: FrostguardJarl
var _data: FrostguardJarlPhase2Data
var _anim: AnimationPlayer
var _arc_fx: JarlP2GiantArcFx

var _phase: Phase = Phase.CHARGE_GROW
var _phase_elapsed: float = 0.0
var _grow_stage: int = 0
var _cur_scale_mult: float = 1.0
var _target_scale_mult: float = 1.0
var _scale_pop_elapsed: float = 1.0
var _scale_pop_from: float = 1.0
var _energy_charge: float = 0.0
var _pulse_flash: float = 0.0

var _locked_forward: Vector3 = Vector3.BACK
var _dash_dir: Vector3 = Vector3.BACK
var _dash_distance: float = 4.0
var _dash_moved: float = 0.0
var _dash_is_backstep: bool = false
var _dash_active_duration: float = 0.24
var _dash_target_ghosts: int = 3
var _dash_afterimages_spawned: int = 0
var _cur_arc_u: float = 0.0
var _clip_t: float = CLIP_T_DRAW_START


func _ready() -> void:
	super()


func get_phase_name() -> StringName:
	match _phase:
		Phase.CHARGE_GROW:
			return &"CHARGE_GROW"
		Phase.MAX_HOLD:
			return &"MAX_HOLD"
		Phase.DASH_CLOSE:
			return &"DASH_CLOSE"
		Phase.BLADE_CONDENSE:
			return &"BLADE_CONDENSE"
		Phase.FAST_SWEEP:
			return &"FAST_SWEEP"
		Phase.END_HOLD:
			return &"END_HOLD"
		_:
			return &"IDLE"


func get_grow_stage() -> int:
	return _grow_stage


func get_dash_afterimages_spawned() -> int:
	return _dash_afterimages_spawned


func is_dash_backstep() -> bool:
	return _dash_is_backstep


func enter(_previous: StringName) -> void:
	_jarl = enemy as FrostguardJarl
	if _jarl == null:
		return
	_data = _jarl.phase2_data if _jarl.phase2_data != null else FrostguardJarlPhase2Data.new()
	_anim = _jarl.animation_player()
	_arc_fx = null

	_phase = Phase.CHARGE_GROW
	_phase_elapsed = 0.0
	_grow_stage = 0
	_cur_scale_mult = 1.0
	_target_scale_mult = 1.0
	_scale_pop_elapsed = 1.0
	_scale_pop_from = 1.0
	_energy_charge = 0.08
	_pulse_flash = 0.0
	_dash_moved = 0.0
	_dash_is_backstep = false
	_dash_active_duration = maxf(_data.arc_dash_duration, 0.08)
	_dash_target_ghosts = clampi(_data.arc_dash_afterimage_count, 1, JarlPhase2AfterimagePool.POOL_SIZE)
	_dash_afterimages_spawned = 0
	_cur_arc_u = 0.0
	_clip_t = CLIP_T_DRAW_START

	_jarl.velocity = Vector3.ZERO
	_jarl.face_target_instantly()
	_locked_forward = _jarl.get_facing_direction()

	if _anim != null and _anim.has_animation(CLIP):
		_anim.play(CLIP, 0.0, 0.0)
		_anim.seek(_clip_t, true, true)

	if _jarl.vfx != null:
		_jarl.vfx.clear_bone_pose_overrides()
		_jarl.vfx.set_lock_hips_xz(false)
		# Triệu hồi bản Đại Kiếm tách cán 1.0x (giữ nguyên thiết kế dao băng Phase 1) song song pha tái kết tinh từ Blink.
		_jarl.vfx.begin_conjure(FrostguardJarlVfx.WeaponMode.ICE_GIANT_DAGGER, CONJURE_READY_DELAY, _jarl.ice_fx, 14)
		_jarl.vfx.set_right_dagger_scale_mult(1.0)
		_jarl.vfx.set_giant_dagger_energy(0.08, 0.0, 0.0)
		_apply_swing_pose(0.0, -0.35, 0.0)
		_sync_blade_world_aim(0.0, _locked_forward)


func exit() -> void:
	if not is_instance_valid(_jarl):
		return
	if _anim != null:
		_anim.speed_scale = 1.0
	if _jarl.vfx != null:
		_jarl.vfx.clear_bone_pose_offsets()
		_jarl.vfx.clear_right_dagger_world_aim()
		_jarl.vfx.set_giant_dagger_energy(0.0, 0.0, 0.0)
		_jarl.vfx.set_right_dagger_scale_mult(1.0)


func physics_update(delta: float) -> void:
	if _jarl == null or _jarl.is_dead():
		return
	_phase_elapsed += delta
	_pulse_flash = maxf(_pulse_flash - delta * 4.2, 0.0)
	_step_scale_pop(delta)

	if _phase == Phase.DASH_CLOSE:
		_tick_dash_close(delta)
		return

	_jarl.apply_gravity(delta)
	_jarl.velocity.x = 0.0
	_jarl.velocity.z = 0.0

	match _phase:
		Phase.CHARGE_GROW:
			_tick_charge_grow(delta)
		Phase.MAX_HOLD:
			_tick_max_hold(delta)
		Phase.BLADE_CONDENSE:
			_tick_blade_condense()
		Phase.FAST_SWEEP:
			_tick_fast_sweep()
		Phase.END_HOLD:
			_tick_end_hold()


func _tick_charge_grow(delta: float) -> void:
	if _jarl.has_target():
		_jarl.turn_toward_target(delta, _data.arc_turn_speed)
	_locked_forward = _jarl.get_facing_direction()

	var draw_u := clampf(_phase_elapsed / 0.28, 0.0, 1.0)
	var draw_ease := 1.0 - pow(1.0 - draw_u, 2.2)
	_clip_t = lerpf(CLIP_T_DRAW_START, CLIP_T_READY_HOLD, draw_ease)
	if _anim != null and _anim.current_animation == CLIP:
		_anim.seek(_clip_t, true, true)
	_apply_swing_pose(0.0, lerpf(-0.35, -1.0, draw_ease), 0.0)
	_sync_blade_world_aim(0.0, _locked_forward)

	var interval := maxf(_data.arc_stage_interval, 0.16)
	var stage_times: Array[float] = [
		CONJURE_READY_DELAY,
		CONJURE_READY_DELAY + interval,
		CONJURE_READY_DELAY + interval * 2.0,
	]

	while _grow_stage < 3 and _phase_elapsed >= stage_times[_grow_stage]:
		_trigger_growth_stage(_grow_stage)
		_grow_stage += 1

	if _jarl.vfx != null:
		_jarl.vfx.set_giant_dagger_energy(_energy_charge, _pulse_flash, 0.0)

	if _grow_stage >= 3 and _phase_elapsed >= stage_times[2] + 0.12:
		_enter_max_hold()


func _trigger_growth_stage(stage_idx: int) -> void:
	var scales := _data.arc_stage_scales
	var want_sc := scales.x if stage_idx == 0 else (scales.y if stage_idx == 1 else scales.z)
	_scale_pop_from = _cur_scale_mult
	_target_scale_mult = maxf(want_sc, 0.4)
	_scale_pop_elapsed = 0.0

	_energy_charge = 0.36 if stage_idx == 0 else (0.70 if stage_idx == 1 else 1.0)
	_pulse_flash = 1.25 if stage_idx == 0 else (1.60 if stage_idx == 1 else 2.00)

	if _jarl.vfx != null:
		_jarl.vfx.set_giant_dagger_energy(_energy_charge, _pulse_flash, 0.0)
		_jarl.vfx.pulse_phase2_halo_attack()
		var host := _jarl.get_parent() if _jarl.get_parent() != null else _jarl
		var pulse_pos := _jarl.vfx.get_right_sword_world_point(0.42 + float(stage_idx) * 0.14)
		var blade_axis := _jarl.vfx.get_right_dagger_world_axis()
		JarlP2GiantArcFx.spawn_blade_growth_pulse(host, pulse_pos, blade_axis, stage_idx, _jarl.ice_fx)
		if stage_idx == 2:
			var tip_pos := _jarl.vfx.get_right_sword_world_point(0.86)
			JarlP2GiantArcFx.spawn_blade_growth_pulse(host, tip_pos, blade_axis, 2, _jarl.ice_fx)
			ScreenShake.add_trauma(0.14)


func _enter_max_hold() -> void:
	_phase = Phase.MAX_HOLD
	_phase_elapsed = 0.0
	_cur_scale_mult = _target_scale_mult
	_locked_forward = _jarl.get_facing_direction()
	if _jarl.vfx != null:
		_jarl.vfx.set_right_dagger_scale_mult(_cur_scale_mult)
		_jarl.vfx.set_giant_dagger_energy(1.0, _pulse_flash, 0.0)


func _tick_max_hold(delta: float) -> void:
	# Giữ im 0.50s tại Max Size (xoay nhẹ nửa đầu để khóa hướng cú lướt rồi giữ chắc tư thế).
	if _jarl.has_target() and _phase_elapsed < _data.arc_max_size_hold * 0.6:
		_jarl.turn_toward_target(delta, _data.arc_turn_speed * 0.55)
	_locked_forward = _jarl.get_facing_direction()

	if _anim != null and _anim.current_animation == CLIP:
		_anim.seek(CLIP_T_READY_HOLD, true, true)
	_apply_swing_pose(0.0, -1.0, 0.0)
	_sync_blade_world_aim(0.0, _locked_forward)
	if _jarl.vfx != null:
		_jarl.vfx.set_giant_dagger_energy(1.0, _pulse_flash, 0.0)

	var hold_dur := maxf(_data.arc_max_size_hold, 0.05)
	if _phase_elapsed >= hold_dur:
		_enter_dash_close()


func _enter_dash_close() -> void:
	_phase = Phase.DASH_CLOSE
	_phase_elapsed = 0.0
	_dash_moved = 0.0
	_dash_is_backstep = false
	_dash_afterimages_spawned = 0

	var stop_dist := _data.get_effective_arc_dash_stop_distance()
	var max_dash := maxf(_data.arc_dash_max_distance, 1.0)
	_dash_distance = 0.0

	if _jarl.has_target():
		var player_pos := _jarl.target.global_position
		var to_player := (player_pos - _jarl.global_position).slide(Vector3.UP)
		var dist := to_player.length()
		var to_dir := (to_player / dist) if dist > 0.08 else _locked_forward
		_jarl.face_instantly(to_dir)
		_locked_forward = to_dir

		if absf(dist - stop_dist) <= DASH_SWEET_SPOT_DEADBAND:
			# Player đang đứng đúng ngay tầm chém ngọt -> bỏ qua lướt, vào thẳng pha hút năng lượng vào lõi kiếm rồi chém luôn!
			_enter_blade_condense()
			return

		if dist > stop_dist + DASH_SWEET_SPOT_DEADBAND:
			# Player ở xa -> lướt tiến thẳng tới đúng khoảng dừng ngọt trước mặt Player (có kiểm tra tường chắn).
			_dash_is_backstep = false
			var want_fwd := minf(dist - stop_dist, max_dash)
			_dash_dir = to_dir
			_dash_distance = _measure_safe_dash_space(_jarl.global_position, _dash_dir, want_fwd)
		else:
			# Player đứng quá gần / ôm sát mặt gấu -> lướt lùi ngược ra xa (hoặc trượt chéo dọc tường nếu sau lưng sát vách) để mở đúng tầm chém ngọt!
			_dash_is_backstep = true
			var want_back := minf(stop_dist - dist, max_dash)
			var best := _pick_best_backstep_vector(_jarl.global_position, player_pos, -to_dir, stop_dist, want_back)
			_dash_dir = best["dir"] as Vector3
			_dash_distance = float(best["dist"])
	else:
		_dash_dir = _locked_forward
		_dash_distance = _measure_safe_dash_space(_jarl.global_position, _dash_dir, minf(3.6, max_dash))

	if _dash_distance < 0.45:
		# Không còn khoảng trống để lướt (vd gấu bị ép chặt góc tường) -> vào thẳng tụ năng lượng & chém (hitbox 0.20m vẫn trúng sát thân!).
		_enter_blade_condense()
		return

	# Co giãn thời lượng lướt mượt theo quãng di chuyển thực tế (lướt ngắn gọn, lướt xa qua sân vẫn nhanh & rõ ràng).
	var base_dur := maxf(_data.arc_dash_duration, 0.08)
	_dash_active_duration = base_dur * clampf(_dash_distance / 5.2, 0.78, 1.65)
	_dash_target_ghosts = clampi(_data.arc_dash_afterimage_count, 1, JarlPhase2AfterimagePool.POOL_SIZE)

	# Đạp chân bung bụi tuyết & dăm băng + thả dư ảnh pha lê đầu tiên ngay điểm xuất phát cú lướt!
	if _jarl.vfx != null:
		_jarl.vfx.spawn_crystal_afterimage(_data.afterimage_fade_duration, 1.95)
		_dash_afterimages_spawned = 1
		var bfx := _jarl.vfx.get_phase2_blink_fx()
		if is_instance_valid(bfx):
			bfx.play_dodge_step_fx(_jarl.global_position, _dash_dir, 14)


func _tick_dash_close(delta: float) -> void:
	var dur := maxf(_dash_active_duration, 0.08)
	var u := clampf(_phase_elapsed / dur, 0.0, 1.0)
	# Đường cong lướt bùng nổ nhanh ở đầu và phanh dừng cực gọn đúng tầm chém (0 sát thương lúc lướt).
	var eased := 1.0 - pow(1.0 - u, 2.6)
	var want_dist := _dash_distance * eased
	var step_dist := maxf(want_dist - _dash_moved, 0.0)
	_dash_moved = want_dist

	_jarl.apply_gravity(delta)
	# Không gọi move_and_slide() ở đây vì Character._physics_process() tự thực hiện đúng 1 lần sau state_machine.physics_update().
	var horiz_speed := step_dist / maxf(delta, 0.001)
	_jarl.velocity.x = _dash_dir.x * horiz_speed
	_jarl.velocity.z = _dash_dir.z * horiz_speed

	# Luôn giữ mặt & đại kiếm khóa thẳng về phía Player suốt pha lướt (đặc biệt khi lướt lùi / trượt chéo tránh tường!).
	if _jarl.has_target():
		_jarl.face_target_instantly()
	_locked_forward = _jarl.get_facing_direction()

	if _anim != null and _anim.current_animation == CLIP:
		_anim.seek(CLIP_T_READY_HOLD, true, true)
	var lean := sin(u * PI)
	var lean_deg := (-9.0 * lean) if _dash_is_backstep else (14.0 * lean)
	_apply_swing_pose(0.0, -1.0, lean_deg)
	_sync_blade_world_aim(0.0, _locked_forward)
	if _jarl.vfx != null:
		_jarl.vfx.set_giant_dagger_energy(1.0, 0.45 + lean * 0.45, 0.0)

	# Thả đều các tượng dư ảnh pha lê dọc đường lướt (không vượt quá kích thước pool để không ghi đè sớm tượng đầu).
	var want_ghosts := maxi(_dash_target_ghosts, 1)
	if want_ghosts > 1 and _dash_afterimages_spawned < want_ghosts:
		var next_thresh := float(_dash_afterimages_spawned) / float(want_ghosts)
		if u >= next_thresh:
			if _jarl.vfx != null:
				_jarl.vfx.spawn_crystal_afterimage(_data.afterimage_fade_duration, 1.85)
			_dash_afterimages_spawned += 1

	if _phase_elapsed >= dur + delta * 0.5:
		_jarl.velocity.x = 0.0
		_jarl.velocity.z = 0.0
		_enter_blade_condense()


## Đo quãng lướt an toàn theo một hướng (không đâm tường và có mặt sàn phẳng tại điểm dừng).
func _measure_safe_dash_space(origin: Vector3, dir_flat: Vector3, want_dist: float) -> float:
	if want_dist <= 0.05:
		return 0.0
	var world := _jarl.get_world_3d()
	if world == null:
		return want_dist
	var space := world.direct_space_state
	var dir := Vector3(dir_flat.x, 0.0, dir_flat.z).normalized()
	if dir.is_zero_approx():
		return 0.0

	var from_p := Vector3(origin.x, origin.y + 1.25, origin.z)
	var to_p := from_p + dir * (want_dist + DASH_WALL_CLEARANCE)
	var wall_q := PhysicsRayQueryParameters3D.create(from_p, to_p, JarlIceFx.LAYER_WORLD)
	wall_q.collide_with_areas = false
	wall_q.collide_with_bodies = true
	var wall_hit := space.intersect_ray(wall_q)
	var max_clear := want_dist
	if not wall_hit.is_empty():
		var hit_p: Vector3 = wall_hit["position"]
		var hit_d := Vector2(hit_p.x - origin.x, hit_p.z - origin.z).length()
		max_clear = clampf(hit_d - DASH_WALL_CLEARANCE, 0.0, want_dist)

	# Kiểm tra điểm dừng có mặt sàn đứng được (nếu hụt sàn thì lùi bước ngắn lại).
	var try_d := max_clear
	for _step: int in range(4):
		if try_d < 0.45:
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


## Chọn hướng lướt lùi tối ưu khi Player đang đứng quá gần: ưu tiên lùi thẳng sau lưng, nếu vướng tường sẽ tự trượt chéo dọc vách để vẫn mở đủ tầm chém.
func _pick_best_backstep_vector(
	origin: Vector3,
	player_pos: Vector3,
	straight_back: Vector3,
	stop_dist: float,
	want_back: float
) -> Dictionary:
	var back_dir := Vector3(straight_back.x, 0.0, straight_back.z).normalized()
	if back_dir.is_zero_approx():
		back_dir = -_locked_forward
	var straight_clear := _measure_safe_dash_space(origin, back_dir, want_back)
	if straight_clear >= want_back * 0.88:
		return {"dir": back_dir, "dist": straight_clear}

	var best_dir := back_dir
	var best_dist := straight_clear
	var best_err := absf((origin + back_dir * straight_clear).slide(Vector3.UP).distance_to(player_pos.slide(Vector3.UP)) - stop_dist)

	# Khi sau lưng sát tường, thử các góc trượt chéo lùi (±35°, ±65°, ±95°) để vẫn kéo khoảng cách ra gần stop_dist nhất.
	var max_slide := maxf(_data.arc_dash_max_distance, want_back)
	for deg_off: float in [35.0, -35.0, 65.0, -65.0, 95.0, -95.0]:
		var cand_dir := back_dir.rotated(Vector3.UP, deg_to_rad(deg_off)).normalized()
		# Giải khoảng cách trượt dọc tia cand_dir để đạt đúng bán kính stop_dist quanh Player (nếu tia đủ thoáng).
		var rel := (origin - player_pos).slide(Vector3.UP)
		var b_coef := 2.0 * rel.dot(cand_dir)
		var c_coef := rel.length_squared() - stop_dist * stop_dist
		var disc := b_coef * b_coef - 4.0 * c_coef
		var ideal_t := want_back
		if disc >= 0.0:
			var t_pos := (-b_coef + sqrt(disc)) * 0.5
			if t_pos > 0.4:
				ideal_t = minf(t_pos, max_slide)
		var safe_t := _measure_safe_dash_space(origin, cand_dir, ideal_t)
		if safe_t < 0.45:
			continue
		var end_d := (origin + cand_dir * safe_t).slide(Vector3.UP).distance_to(player_pos.slide(Vector3.UP))
		var err := absf(end_d - stop_dist)
		if err + 0.25 < best_err:
			best_err = err
			best_dir = cand_dir
			best_dist = safe_t

	return {"dir": best_dir, "dist": best_dist}


func _enter_blade_condense() -> void:
	_phase = Phase.BLADE_CONDENSE
	_phase_elapsed = 0.0
	if _jarl.has_target():
		_jarl.face_target_instantly()
	_locked_forward = _jarl.get_facing_direction()
	_apply_swing_pose(0.0, -1.0, 2.0)
	_sync_blade_world_aim(0.0, _locked_forward)

	# Bật hiệu ứng hút ngược năng lượng vào lõi lưỡi kiếm ngay sau khi phanh dừng!
	var cond_dur := maxf(_data.arc_condense_duration, 0.08)
	if _jarl.vfx != null:
		_jarl.vfx.pulse_phase2_halo_attack()
		var host := _jarl.get_parent() if _jarl.get_parent() != null else _jarl
		var mid_pos := _jarl.vfx.get_right_sword_world_point(0.48)
		var tip_pos := _jarl.vfx.get_right_sword_world_point(0.95)
		var blade_axis := _jarl.vfx.get_right_dagger_world_axis()
		JarlP2GiantArcFx.spawn_blade_condense_fx(host, mid_pos, tip_pos, blade_axis, cond_dur)


func _tick_blade_condense() -> void:
	var cond_dur := maxf(_data.arc_condense_duration, 0.08)
	var u := clampf(_phase_elapsed / cond_dur, 0.0, 1.0)
	if _anim != null and _anim.current_animation == CLIP:
		_anim.seek(CLIP_T_READY_HOLD, true, true)
	# Hơi siết nhẹ vai sâu thêm chút nữa khi hút năng lượng vào lõi kiếm tạo lực bật trước cú chém tức thì.
	_apply_swing_pose(0.0, -1.0, lerpf(4.0, -2.0, u))
	_sync_blade_world_aim(0.0, _locked_forward)
	if _jarl.vfx != null:
		_jarl.vfx.set_giant_dagger_energy(1.0, 0.55 + u * 1.15, u)

	if u >= 1.0:
		_enter_fast_sweep()


func _enter_fast_sweep() -> void:
	_phase = Phase.FAST_SWEEP
	_phase_elapsed = 0.0
	_cur_arc_u = 0.0

	_arc_fx = JarlP2GiantArcFx.new()
	_arc_fx.name = &"JarlP2GiantArcFx"
	_jarl.ice_fx.mount_arena_hazard(_jarl, _arc_fx)
	_arc_fx.begin_arc(_jarl, _jarl.ice_fx, _data, _jarl.global_position, _locked_forward)
	if _jarl.vfx != null:
		_jarl.vfx.pulse_phase2_halo_attack()


func _tick_fast_sweep() -> void:
	var sweep_dur := maxf(_data.arc_fast_sweep_duration, 0.06)
	var u := clampf(_phase_elapsed / sweep_dur, 0.0, 1.0)
	# Quét một mạch cực nhanh không khựng qua toàn vòng cung ~192°!
	var eased := 1.0 - pow(1.0 - u, 2.55)
	var prev_u := _cur_arc_u
	_cur_arc_u = eased
	_clip_t = lerpf(CLIP_T_READY_HOLD, CLIP_T_SWEEP_END, eased)

	if _anim != null and _anim.current_animation == CLIP:
		_anim.seek(_clip_t, true, true)
	_apply_swing_pose(_cur_arc_u, lerpf(-1.0, 1.0, eased), lerpf(2.0, 4.0, eased))
	_sync_blade_world_aim(_cur_arc_u, _locked_forward)

	if _jarl.vfx != null:
		_jarl.vfx.set_giant_dagger_energy(1.0, 1.15 * (1.0 - u * 0.5), 0.35 * (1.0 - u))
		var tip_pos := _jarl.vfx.get_right_sword_world_point(0.96)
		if is_instance_valid(_arc_fx):
			_arc_fx.update_fast_sweep(prev_u, _cur_arc_u, tip_pos)

	if u >= 1.0:
		_enter_end_hold()


func _enter_end_hold() -> void:
	_phase = Phase.END_HOLD
	_phase_elapsed = 0.0
	_cur_arc_u = 1.0
	if is_instance_valid(_arc_fx):
		_arc_fx.finish_sweep_and_start_spike_wave()


func _tick_end_hold() -> void:
	if _anim != null and _anim.current_animation == CLIP:
		_anim.seek(CLIP_T_SWEEP_END, true, true)
	_apply_swing_pose(1.0, 1.0, 2.0)
	_sync_blade_world_aim(1.0, _locked_forward)

	var hold_dur := maxf(_data.arc_end_hold_duration, 0.08)
	var left_t := hold_dur - _phase_elapsed
	if _jarl.vfx != null:
		var calm := clampf(_phase_elapsed / hold_dur, 0.0, 1.0)
		_jarl.vfx.set_giant_dagger_energy(lerpf(0.90, 0.38, calm), 0.0, 0.0)
		if left_t <= 0.18:
			var crack_u := clampf(1.0 - left_t / 0.18, 0.0, 1.0)
			_jarl.vfx.set_weapon_crack(crack_u, 0.0)
			_jarl.vfx.set_weapon_glow_boost(0.85 + crack_u * 1.45)

	if _phase_elapsed >= hold_dur:
		if _jarl.vfx != null:
			_jarl.vfx.shatter_giant_dagger(_jarl.ice_fx, _data.arc_shatter_shard_count, 6.8)
			_jarl.vfx.clear_bone_pose_offsets()
		_jarl.finish_phase1_move()


func _step_scale_pop(delta: float) -> void:
	if _scale_pop_elapsed >= 1.0:
		return
	_scale_pop_elapsed = minf(_scale_pop_elapsed + delta / 0.16, 1.0)
	var u := _scale_pop_elapsed
	var overshot := _target_scale_mult * 1.13
	if u < 0.55:
		var k := 1.0 - pow(1.0 - (u / 0.55), 2.5)
		_cur_scale_mult = lerpf(_scale_pop_from, overshot, k)
	else:
		var k2 := (u - 0.55) / 0.45
		_cur_scale_mult = lerpf(overshot, _target_scale_mult, k2)
	if _jarl.vfx != null:
		_jarl.vfx.set_right_dagger_scale_mult(_cur_scale_mult)


func _apply_swing_pose(arc_u: float, twist_norm: float, forward_lean_deg: float) -> void:
	if _jarl.vfx == null:
		return
	var t := clampf(twist_norm, -1.0, 1.0)
	var spine_yaw := lerpf(-12.0, 16.0, (t + 1.0) * 0.5)
	var chest_yaw := lerpf(-22.0, 28.0, (t + 1.0) * 0.5)
	var head_counter_yaw := -(spine_yaw + chest_yaw) * 0.78
	var arm_lift := lerpf(-8.0, 6.0, clampf(arc_u, 0.0, 1.0))
	var offsets: Dictionary[StringName, Vector3] = {
		&"spine": Vector3(4.0 + forward_lean_deg * 0.55, spine_yaw, 0.0),
		&"chest": Vector3(5.0 + forward_lean_deg * 0.45, chest_yaw, 0.0),
		&"head": Vector3(-3.0 - forward_lean_deg * 0.5, head_counter_yaw, 0.0),
		&"upperarm.r": Vector3(0.0, lerpf(-10.0, 14.0, clampf(arc_u, 0.0, 1.0)), arm_lift),
	}
	_jarl.vfx.set_bone_pose_offsets(offsets)


func _sync_blade_world_aim(arc_u: float, forward_dir: Vector3) -> void:
	if _jarl.vfx == null:
		return
	var flat_fwd := Vector3(forward_dir.x, 0.0, forward_dir.z).normalized()
	if flat_fwd.is_zero_approx():
		flat_fwd = Vector3.BACK
	var base_yaw := atan2(flat_fwd.x, flat_fwd.z)
	var start_rad := deg_to_rad(_data.arc_start_angle_deg)
	var end_rad := deg_to_rad(_data.arc_end_angle_deg)
	var yaw_now := base_yaw + lerpf(start_rad, end_rad, clampf(arc_u, 0.0, 1.0))
	var blade_dir := Vector3(sin(yaw_now), 0.06, cos(yaw_now)).normalized()
	_jarl.vfx.set_right_dagger_world_aim_dir(blade_dir)
