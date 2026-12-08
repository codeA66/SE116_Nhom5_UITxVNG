class_name JarlP2GiantSlam
extends EnemyState
## Đòn Phase 2 #6 (đòn cuối bộ Phase 2) — 2H Đại Rìu Cực Đại Chẻ Đôi Mặt Đất:
## 1) Tái kết tinh song song từ Blink tại điểm trên vòng tròn quanh Player, ĐỨNG TẠI CHỖ (phương án 3.A) xoay theo Player
##    trong lúc giơ Rìu 2H lên đỉnh đầu và phóng to 3 bậc (1.5x -> 2.3x -> 3.3x) kèm vòng xung Lam Cobalt;
## 2) Đạt Max Size -> giữ im 0.50s (MAX_HOLD) đầy áp lực rồi vào CONDENSE (0.22s): KHÓA CỨNG hướng bổ, hút tụ năng lượng
##    vào đầu lưỡi Đại Rìu bừng sáng chói;
## 3) FAST_SLAM (0.16s): giáng thẳng Đại Rìu cực đại từ trên cao chẻ toạc mặt đất tạo khe vực băng sâu dài dọc đấu trường
##    + 2 hàng vách tinh thể băng + vết chém dọc 2 tầng + Ấn hoa băng 8 cánh + HitStop & rung màn hình;
## 4) Từ 2 bờ khe vực chính phóng lần lượt 6 vệt nứt băng đuổi luân phiên Trái/Phải (cách nhau 0.50s), chạy ngoằn ngoèo
##    và chỉ bẻ hướng về Player mỗi 1.0s; nếu 1 vệt đâm xuyên Impaled -> lập tức dừng sinh & xóa toàn bộ vệt khác (phương án 2.B);
## 5) SLAM_HOLD (0.78s): giữ dáng cắm Đại Rìu -> rạn sáng nổ vỡ Đại Rìu cực đại -> RECOVER đứng thẳng người dậy mượt.

const EARTH_SPLIT_FX_SCRIPT := preload("res://entities/bosses/ice/frostguard_jarl/fx/moves/axe/giant_slam_p2/jarl_p2_earth_split_fx.gd")
const CONDENSE_FX_SCRIPT := preload("res://entities/bosses/ice/frostguard_jarl/fx/moves/phase2/aura/jarl_phase2_weapon_condense_fx.gd")

const CLIP := &"CombatMelee/Melee_2H_Slam"
const CLIP_T_RAISE_START: float = 0.0
const CLIP_T_OVERHEAD_PEAK: float = 0.68
const CLIP_T_IMPACT: float = 1.00
const CLIP_T_PLANTED_HOLD: float = 1.25
const CLIP_T_RECOVER_START: float = 1.67
const CONJURE_READY_DELAY: float = 0.30

enum Phase { IDLE, CHARGE_GROW, MAX_HOLD, CONDENSE, FAST_SLAM, SLAM_HOLD, RECOVER }

var _jarl: FrostguardJarl
var _data: FrostguardJarlPhase2Data
var _anim: AnimationPlayer
var _clip_len: float = 2.83

var _phase: Phase = Phase.IDLE
var _phase_elapsed: float = 0.0
var _grow_stage: int = 0
var _cur_axe_scale: float = 1.0
var _target_axe_scale: float = 1.0
var _scale_pop_from: float = 1.0
var _scale_pop_elapsed: float = 1.0
var _locked_forward: Vector3 = Vector3.BACK

var _condense_fx: Node3D
var _earth_split_fx: Node3D
var _ray := PhysicsRayQueryParameters3D.new()


func _ready() -> void:
	super()
	_ray.collision_mask = JarlIceFx.LAYER_WORLD
	_ray.collide_with_areas = false
	_ray.collide_with_bodies = true


func get_phase_name() -> StringName:
	match _phase:
		Phase.CHARGE_GROW:
			return &"CHARGE_GROW"
		Phase.MAX_HOLD:
			return &"MAX_HOLD"
		Phase.CONDENSE:
			return &"CONDENSE"
		Phase.FAST_SLAM:
			return &"FAST_SLAM"
		Phase.SLAM_HOLD:
			return &"SLAM_HOLD"
		Phase.RECOVER:
			return &"RECOVER"
		_:
			return &"IDLE"


func get_grow_stage() -> int:
	return _grow_stage


func get_earth_split_fx() -> Node:
	return _earth_split_fx


func enter(_previous: StringName) -> void:
	_jarl = enemy as FrostguardJarl
	if _jarl == null:
		return
	_data = _jarl.phase2_data if _jarl.phase2_data != null else FrostguardJarlPhase2Data.new()
	_anim = _jarl.animation_player()
	_clip_len = _anim.get_animation(CLIP).length if (_anim != null and _anim.has_animation(CLIP)) else 2.83

	_phase = Phase.CHARGE_GROW
	_phase_elapsed = 0.0
	_grow_stage = 0
	_cur_axe_scale = 1.0
	_target_axe_scale = 1.0
	_scale_pop_from = 1.0
	_scale_pop_elapsed = 1.0
	_clear_condense_fx()
	_earth_split_fx = null

	_jarl.velocity = Vector3.ZERO
	_jarl.face_target_instantly()
	_locked_forward = _jarl.get_facing_direction()

	if _anim != null and _anim.has_animation(CLIP):
		_anim.play(CLIP, 0.0, 0.0)
		_anim.seek(CLIP_T_RAISE_START, true, true)

	if _jarl.vfx != null:
		_jarl.vfx.clear_bone_pose_overrides()
		_jarl.vfx.set_lock_hips_xz(false)
		_jarl.vfx.begin_conjure(FrostguardJarlVfx.WeaponMode.ICE_AXE, CONJURE_READY_DELAY, _jarl.ice_fx, 18)
		_jarl.vfx.set_axe_scale_mult(1.0)
		_jarl.vfx.set_weapon_glow_boost(0.25)
		_jarl.vfx.set_weapon_crack(0.0, 0.0)
		_apply_slam_pose(-4.0)


func exit() -> void:
	_phase = Phase.IDLE
	if not is_instance_valid(_jarl):
		return
	_clear_condense_fx()
	if _anim != null:
		_anim.speed_scale = 1.0
	if _jarl.vfx != null:
		_jarl.vfx.clear_bone_pose_offsets()
		_jarl.vfx.set_axe_scale_mult(1.0)
		_jarl.vfx.set_weapon_glow_boost(0.0)
		_jarl.vfx.set_weapon_crack(0.0, 0.0)
	# Không hủy _earth_split_fx ở exit() bình thường để 6 vệt nứt chạy nốt sau khi Gấu đứng dậy;
	# khi stop_lab_move() hoặc Boss chết, ice_fx.cancel_all() sẽ tự dọn sạch _earth_split_fx.


func physics_update(delta: float) -> void:
	if _jarl == null or _jarl.is_dead():
		return
	_phase_elapsed += delta
	_step_axe_scale_pop(delta)

	# Phương án 3.A: Gấu luôn đứng tại điểm tái kết tinh trên vòng tròn, không lao áp sát.
	_jarl.apply_gravity(delta)
	_jarl.velocity.x = 0.0
	_jarl.velocity.z = 0.0

	match _phase:
		Phase.CHARGE_GROW:
			_tick_charge_grow(delta)
		Phase.MAX_HOLD:
			_tick_max_hold(delta)
		Phase.CONDENSE:
			_tick_condense()
		Phase.FAST_SLAM:
			_tick_fast_slam()
		Phase.SLAM_HOLD:
			_tick_slam_hold()
		Phase.RECOVER:
			_tick_recover()


func _tick_charge_grow(delta: float) -> void:
	if _jarl.has_target():
		_jarl.turn_toward_target(delta, _data.slam_turn_speed)
	_locked_forward = _jarl.get_facing_direction()

	var raise_u := clampf(_phase_elapsed / CONJURE_READY_DELAY, 0.0, 1.0)
	var raise_ease := 1.0 - pow(1.0 - raise_u, 2.2)
	if _anim != null and _anim.current_animation == CLIP:
		_anim.seek(lerpf(CLIP_T_RAISE_START, CLIP_T_OVERHEAD_PEAK, raise_ease), true, true)
	_apply_slam_pose(lerpf(-4.0, -12.0, raise_ease))

	var interval := maxf(_data.slam_stage_interval, 0.14)
	var stage_times: Array[float] = [
		CONJURE_READY_DELAY,
		CONJURE_READY_DELAY + interval,
		CONJURE_READY_DELAY + interval * 2.0,
	]

	while _grow_stage < 3 and _phase_elapsed >= stage_times[_grow_stage]:
		_trigger_growth_stage(_grow_stage)
		_grow_stage += 1

	if _grow_stage >= 3 and _phase_elapsed >= stage_times[2] + 0.14:
		_enter_max_hold()


func _trigger_growth_stage(stage_idx: int) -> void:
	var scales := _data.slam_stage_scales
	var want_sc := scales.x if stage_idx == 0 else (scales.y if stage_idx == 1 else scales.z)
	_scale_pop_from = _cur_axe_scale
	_target_axe_scale = maxf(want_sc, 0.5)
	_scale_pop_elapsed = 0.0

	if _jarl.vfx == null:
		return
	var glow := 1.25 if stage_idx == 0 else (2.15 if stage_idx == 1 else 3.10)
	_jarl.vfx.set_weapon_glow_boost(glow)
	_jarl.vfx.pulse_phase2_halo_attack()

	var host: Node = _jarl.get_parent() if _jarl.get_parent() != null else _jarl
	var head_pos := _jarl.vfx.get_axe_head_world_pos()
	JarlP2DashCleaveFx.spawn_axe_surge_pulse(host, head_pos, _jarl.ice_fx)
	if stage_idx >= 1:
		JarlSlashAftermath.spawn_anticipation_flare(host, head_pos, 2.2 + float(stage_idx) * 0.75, 0.22)
	if stage_idx == 2:
		JarlSlashAftermath.spawn_shockwave_v2(host, _jarl.global_position + Vector3.UP * 0.10, 0.55, 5.4, 0.36, Vector3.UP)
		ScreenShake.add_trauma(0.18)
	else:
		ScreenShake.add_trauma(0.08 + float(stage_idx) * 0.04)


func _enter_max_hold() -> void:
	_phase = Phase.MAX_HOLD
	_phase_elapsed = 0.0
	_cur_axe_scale = _target_axe_scale
	if _jarl.vfx != null:
		_jarl.vfx.set_axe_scale_mult(_cur_axe_scale)
		_jarl.vfx.set_weapon_glow_boost(2.85)


func _tick_max_hold(delta: float) -> void:
	var hold_dur := maxf(_data.slam_max_hold, 0.08)
	if _jarl.has_target() and _phase_elapsed < hold_dur * 0.72:
		_jarl.turn_toward_target(delta, _data.slam_turn_speed * 0.65)
	_locked_forward = _jarl.get_facing_direction()

	if _anim != null and _anim.current_animation == CLIP:
		_anim.seek(CLIP_T_OVERHEAD_PEAK, true, true)
	_apply_slam_pose(-13.0)

	if _phase_elapsed >= hold_dur:
		_enter_condense()


func _enter_condense() -> void:
	_phase = Phase.CONDENSE
	_phase_elapsed = 0.0
	# Khóa cứng hướng bổ từ lúc bước vào pha tụ sáng để Player có cửa sổ né ngang rõ ràng và công bằng.
	_locked_forward = _jarl.get_facing_direction()

	var cond_dur := maxf(_data.slam_condense_duration, 0.08)
	if _jarl.vfx != null:
		_jarl.vfx.pulse_phase2_halo_attack()
		var host: Node = _jarl.get_parent() if _jarl.get_parent() != null else _jarl
		var scale_k := clampf(0.75 + _cur_axe_scale * 0.22, 1.0, 1.75)
		_condense_fx = CONDENSE_FX_SCRIPT.spawn(
			host,
			_jarl,
			func() -> Vector3:
				return _jarl.vfx.get_axe_head_world_pos() if (is_instance_valid(_jarl) and _jarl.vfx != null) else Vector3.ZERO,
			cond_dur,
			3.2 * scale_k,
			3.9 * scale_k,
			20
		)
		JarlSlashAftermath.spawn_anticipation_flare(host, _jarl.vfx.get_axe_head_world_pos(), 3.1, cond_dur)
		ScreenShake.add_trauma(0.12)


func _tick_condense() -> void:
	var cond_dur := maxf(_data.slam_condense_duration, 0.08)
	var u := clampf(_phase_elapsed / cond_dur, 0.0, 1.0)
	if _anim != null and _anim.current_animation == CLIP:
		_anim.seek(CLIP_T_OVERHEAD_PEAK, true, true)
	_apply_slam_pose(lerpf(-13.0, -17.0, u))
	if _jarl.vfx != null:
		_jarl.vfx.set_weapon_glow_boost(lerpf(2.85, 6.4, pow(u, 1.35)))
	if u >= 1.0:
		_enter_fast_slam()


func _enter_fast_slam() -> void:
	_phase = Phase.FAST_SLAM
	_phase_elapsed = 0.0
	JarlSlamAftermath.spawn_vertical_slam_smear(_jarl, 0.24)
	if _jarl.vfx != null:
		_jarl.vfx.pulse_phase2_halo_attack()


func _tick_fast_slam() -> void:
	var strike_dur := maxf(_data.slam_strike_duration, 0.06)
	var u := clampf(_phase_elapsed / strike_dur, 0.0, 1.0)
	var slam_ease := pow(u, 1.35)
	if _anim != null and _anim.current_animation == CLIP:
		_anim.seek(lerpf(CLIP_T_OVERHEAD_PEAK, CLIP_T_IMPACT, slam_ease), true, true)
	_apply_slam_pose(lerpf(-17.0, 22.0, slam_ease))
	if u >= 1.0:
		_enter_slam_hold()


func _enter_slam_hold() -> void:
	_phase = Phase.SLAM_HOLD
	_phase_elapsed = 0.0
	if _anim != null and _anim.current_animation == CLIP:
		_anim.seek(CLIP_T_IMPACT, true, true)
	_apply_slam_pose(18.0)

	var impact_pos := _resolve_axe_impact_pos(_locked_forward)
	var split_fx: Node3D = EARTH_SPLIT_FX_SCRIPT.new()
	split_fx.name = &"JarlP2EarthSplitFx"
	_jarl.ice_fx.mount_arena_hazard(_jarl, split_fx)
	split_fx.call(&"launch", _jarl, _jarl.ice_fx, _data, _jarl.global_position, impact_pos, _locked_forward)
	_earth_split_fx = split_fx


func _tick_slam_hold() -> void:
	var hold_dur := maxf(_data.slam_end_hold, 0.16)
	var u := clampf(_phase_elapsed / hold_dur, 0.0, 1.0)
	var settle_u := clampf(u / 0.30, 0.0, 1.0)
	if _anim != null and _anim.current_animation == CLIP:
		_anim.seek(lerpf(CLIP_T_IMPACT, CLIP_T_PLANTED_HOLD, settle_u), true, true)
	_apply_slam_pose(lerpf(18.0, 8.0, settle_u))

	var left_t := hold_dur - _phase_elapsed
	if _jarl.vfx != null:
		if left_t <= 0.22:
			var crack_u := clampf(1.0 - maxf(left_t, 0.0) / 0.22, 0.0, 1.0)
			_jarl.vfx.set_weapon_crack(crack_u, 0.0)
			_jarl.vfx.set_weapon_glow_boost(1.6 + crack_u * 3.0)
		else:
			_jarl.vfx.set_weapon_glow_boost(lerpf(3.2, 1.4, u))

	if _phase_elapsed >= hold_dur:
		_shatter_giant_axe_and_recover()


func _shatter_giant_axe_and_recover() -> void:
	_phase = Phase.RECOVER
	_phase_elapsed = 0.0
	if _jarl.vfx != null:
		var hand_pos := _jarl.vfx.get_right_hand_world_pos()
		var head_pos := _jarl.vfx.get_axe_head_world_pos()
		var mid_pos := hand_pos.lerp(head_pos, 0.55)
		_jarl.vfx.set_weapon_glow_boost(0.0)
		_jarl.vfx.set_weapon_crack(0.0, 0.0)
		_jarl.vfx.set_axe_scale_mult(1.0)
		_jarl.vfx.shatter_weapon(_jarl.ice_fx, 30, 7.2)
		_jarl.vfx.clear_bone_pose_offsets()
		if _jarl.ice_fx != null:
			_jarl.ice_fx.spawn_shatter_burst(mid_pos, 14, 7.0, 1.15)
			_jarl.ice_fx.spawn_shatter_burst(head_pos, 22, 8.4, 1.38)
			_jarl.ice_fx.spawn_shatter_flourish(head_pos, 1.65, 0.82)

	if _anim != null and _anim.has_animation(CLIP):
		_anim.stop(false)
		_anim.play(CLIP, 0.0, 1.0)
		_anim.seek(minf(CLIP_T_RECOVER_START, _clip_len), true)
		_anim.speed_scale = maxf(_jarl.phase1_data.slam_recover_speed, 0.65) if _jarl.phase1_data != null else 1.55
	else:
		_jarl.finish_phase1_move()


func _tick_recover() -> void:
	var pos_t := _anim.current_animation_position if (_anim != null and _anim.current_animation == CLIP) else _clip_len
	if _anim == null or _anim.current_animation != CLIP or pos_t >= _clip_len - 0.04 or _phase_elapsed >= 1.25:
		if _anim != null:
			_anim.speed_scale = 1.0
		_jarl.finish_phase1_move()


func _step_axe_scale_pop(delta: float) -> void:
	if _scale_pop_elapsed >= 1.0:
		return
	_scale_pop_elapsed = minf(_scale_pop_elapsed + delta / 0.16, 1.0)
	var u := _scale_pop_elapsed
	var overshot := _target_axe_scale * 1.12
	if u < 0.55:
		var k := 1.0 - pow(1.0 - (u / 0.55), 2.5)
		_cur_axe_scale = lerpf(_scale_pop_from, overshot, k)
	else:
		var k2 := (u - 0.55) / 0.45
		_cur_axe_scale = lerpf(overshot, _target_axe_scale, k2)
	if _jarl.vfx != null:
		_jarl.vfx.set_axe_scale_mult(_cur_axe_scale)


func _resolve_axe_impact_pos(dir: Vector3) -> Vector3:
	var boss_flat := Vector3(_jarl.global_position.x, _jarl.global_position.y, _jarl.global_position.z)
	var raw := _jarl.vfx.get_axe_head_world_pos() if _jarl.vfx != null else (boss_flat + dir * 4.2)
	var target_flat := Vector3(raw.x, boss_flat.y, raw.z)
	var proj := (target_flat - boss_flat).dot(dir)
	# Khi rìu phóng to 3.3x, khóa điểm tâm ấn & vỡ nổ nằm đúng trục chẻ cách chân gấu 3.2..6.2m cho cân đối.
	var clamped_d := clampf(proj, 3.2, 6.2)
	target_flat = boss_flat + dir * clamped_d

	var world := _jarl.get_world_3d()
	if world == null:
		return target_flat
	var space := world.direct_space_state
	_ray.from = boss_flat + Vector3.UP * 1.15
	_ray.to = target_flat + Vector3.UP * 1.15
	var hit := space.intersect_ray(_ray)
	if not hit.is_empty():
		var wp: Vector3 = hit["position"]
		var wn := Vector3(hit["normal"].x, 0.0, hit["normal"].z).normalized()
		return Vector3(wp.x, boss_flat.y, wp.z) + wn * 0.65
	return target_flat


func _apply_slam_pose(forward_lean_deg: float) -> void:
	if _jarl.vfx == null:
		return
	var offsets: Dictionary[StringName, Vector3] = {
		&"spine": Vector3(forward_lean_deg * 0.52, 0.0, 0.0),
		&"chest": Vector3(forward_lean_deg * 0.48, 0.0, 0.0),
		&"head": Vector3(-forward_lean_deg * 0.62, 0.0, 0.0),
	}
	_jarl.vfx.set_bone_pose_offsets(offsets)


func _clear_condense_fx() -> void:
	if is_instance_valid(_condense_fx):
		_condense_fx.call(&"force_cancel")
	_condense_fx = null
