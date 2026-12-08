class_name JarlP2BlinkDaggerChaos
extends EnemyState
## Đòn Phase 2 #4 — Vũ Điệu Đổi Chỗ Song Ảnh 5 Nhịp (thay thế Jarl1HStab ở Phase 2):
## 1) Mở đầu: ném dao 1H băng xuyên Player cắm tường & mọc cụm mũi băng -> gấu về Idle_A chờ swap_initial_wall_wait (0.65s);
## 2) Lặp liên tục 5 lần (swap_repeat_count = 5):
##    - Tia băng Lam Cobalt nối Gấu <-> Dao báo hoán đổi (0.22s, 0 sát thương);
##    - Hoán đổi tức thì (để lại Dư Ảnh Pha Lê & chớp Ấn cổ tự 8 cánh ở cả 2 đầu): Gấu tới chỗ dao quay mặt về Player,
##      Dao lơ lửng ngay tại vị trí cũ của gấu mở Ấn cổ tự phóng sau chuôi;
##    - Gấu chém nhanh 1H Arc Wave ngang (0.23s sau đổi chỗ, KHÔNG tạo rift eruption);
##    - Dao lơ lửng khóa hướng & phóng lệch pha (0.58s sau đổi chỗ -> lệch sau sóng chém 0.35s) cắm tường mọc mũi băng tạo điểm neo mới;
##    - Nghỉ ngắn (0.20s) rồi nối tia đổi chỗ kế tiếp; hết nhịp thứ 5 dao nổ vỡ tan & gấu về nghỉ Phase 2 / Idle.

const CLIP_THROW := &"CombatMelee/Melee_1H_Stab"
const CLIP_SLASH := &"CombatMelee/Melee_1H_Slash"
const CLIP_IDLE := &"General/Idle_A"
const THROW_RELEASE_TIME: float = 0.52
const SLASH_RELEASE_TIME: float = 0.58
const CONJURE_DURATION: float = 0.24
const FLIGHT_TIMEOUT: float = 2.4

enum Phase {
	INITIAL_WINDUP,
	INITIAL_WAIT_IMPALE,
	INITIAL_WALL_HOLD,
	SWAP_TELEGRAPH,
	POST_SWAP_COMBO,
	CYCLE_GAP,
}

var _jarl: FrostguardJarl
var _data: FrostguardJarlPhase2Data
var _anim: AnimationPlayer
var _dagger: JarlP2SwapDagger
var _tether_fx: JarlP2SwapTetherFx

var _phase: Phase = Phase.INITIAL_WINDUP
var _phase_elapsed: float = 0.0
var _completed_swaps: int = 0
var _slashes_fired: int = 0
var _dagger_launches_fired: int = 0
var _slash_done_this_cycle: bool = false
var _hand_dagger_shattered: bool = false
var _dagger_aim_locked_this_cycle: bool = false
var _dagger_launched_this_cycle: bool = false
var _dagger_impaled_this_cycle: bool = false
var _throw_clip_len: float = 1.40
var _slash_clip_len: float = 1.56


func get_phase_name() -> StringName:
	match _phase:
		Phase.INITIAL_WINDUP:
			return &"INITIAL_WINDUP"
		Phase.INITIAL_WAIT_IMPALE:
			return &"INITIAL_WAIT_IMPALE"
		Phase.INITIAL_WALL_HOLD:
			return &"INITIAL_WALL_HOLD"
		Phase.SWAP_TELEGRAPH:
			return &"SWAP_TELEGRAPH"
		Phase.POST_SWAP_COMBO:
			return &"POST_SWAP_COMBO"
		Phase.CYCLE_GAP:
			return &"CYCLE_GAP"
		_:
			return &"IDLE"


func get_completed_swaps() -> int:
	return _completed_swaps


func get_slashes_fired() -> int:
	return _slashes_fired


func get_dagger_launches_fired() -> int:
	return _dagger_launches_fired


func get_active_dagger() -> JarlP2SwapDagger:
	return _dagger


func enter(_previous: StringName) -> void:
	_jarl = enemy as FrostguardJarl
	if _jarl == null:
		return
	_data = _jarl.phase2_data if _jarl.phase2_data != null else FrostguardJarlPhase2Data.new()
	_anim = _jarl.animation_player()
	_throw_clip_len = _anim.get_animation(CLIP_THROW).length if (_anim != null and _anim.has_animation(CLIP_THROW)) else 1.40
	_slash_clip_len = _anim.get_animation(CLIP_SLASH).length if (_anim != null and _anim.has_animation(CLIP_SLASH)) else 1.56

	_phase = Phase.INITIAL_WINDUP
	_phase_elapsed = 0.0
	_completed_swaps = 0
	_slashes_fired = 0
	_dagger_launches_fired = 0
	_dagger = null
	_tether_fx = null

	_jarl.velocity = Vector3.ZERO
	_jarl.face_target_instantly()

	if _anim != null and _anim.has_animation(CLIP_THROW):
		_jarl.play_action(CLIP_THROW, 1.0, 0.06)
		_anim.speed_scale = maxf(_data.swap_initial_windup_speed, 0.25)

	if _jarl.vfx != null:
		_jarl.vfx.clear_bone_pose_overrides()
		_jarl.vfx.clear_bone_pose_offsets()
		_jarl.vfx.set_lock_hips_xz(false)
		_jarl.vfx.begin_conjure(FrostguardJarlVfx.WeaponMode.ICE_DAGGER_1H, CONJURE_DURATION, _jarl.ice_fx, 14)

	_tether_fx = JarlP2SwapTetherFx.new()
	_tether_fx.name = &"JarlP2SwapTetherFx"
	_jarl.ice_fx.mount_arena_hazard(_jarl, _tether_fx)
	_tether_fx.hide_tether()


func exit() -> void:
	if _anim != null:
		_anim.speed_scale = 1.0
	if is_instance_valid(_tether_fx):
		_tether_fx.force_cancel()
	_tether_fx = null
	if is_instance_valid(_dagger):
		_dagger.force_cancel()
	_dagger = null
	if is_instance_valid(_jarl) and _jarl.vfx != null:
		_jarl.vfx.clear_bone_pose_offsets()
		_jarl.vfx.set_weapon_glow_boost(0.0)
		_jarl.vfx.set_weapon_crack(0.0, 0.0)
		_jarl.vfx.set_right_dagger_in_hand_visible(true)


func physics_update(delta: float) -> void:
	if _jarl == null or _jarl.is_dead():
		return
	_phase_elapsed += delta
	_jarl.apply_gravity(delta)
	_jarl.velocity.x = 0.0
	_jarl.velocity.z = 0.0
	# Character._physics_process() tự gọi move_and_slide() đúng 1 lần sau physics_update().

	match _phase:
		Phase.INITIAL_WINDUP:
			_tick_initial_windup(delta)
		Phase.INITIAL_WAIT_IMPALE:
			_tick_initial_wait_impale(delta)
		Phase.INITIAL_WALL_HOLD:
			_tick_initial_wall_hold(delta)
		Phase.SWAP_TELEGRAPH:
			_tick_swap_telegraph(delta)
		Phase.POST_SWAP_COMBO:
			_tick_post_swap_combo(delta)
		Phase.CYCLE_GAP:
			_tick_cycle_gap(delta)


func _tick_initial_windup(delta: float) -> void:
	_jarl.turn_toward_target(delta, 8.2)
	var pos_t := _anim.current_animation_position if (_anim != null and _anim.current_animation == CLIP_THROW) else THROW_RELEASE_TIME
	var release_t := _jarl.phase1_data.stab_release_time if _jarl.phase1_data != null else THROW_RELEASE_TIME
	if _jarl.vfx != null:
		var glow_u := clampf((pos_t - release_t * 0.45) / maxf(release_t * 0.55, 0.05), 0.0, 1.0)
		_jarl.vfx.set_weapon_glow_boost(glow_u * 2.8)
	if pos_t >= release_t or _phase_elapsed >= 1.8:
		_throw_opening_dagger()


func _throw_opening_dagger() -> void:
	_phase = Phase.INITIAL_WAIT_IMPALE
	_phase_elapsed = 0.0
	if _anim != null:
		_anim.speed_scale = 1.45
	if _jarl.vfx != null:
		_jarl.vfx.set_weapon_glow_boost(0.0)
		_jarl.vfx.set_right_dagger_in_hand_visible(false)

	var origin := _jarl.vfx.get_right_hand_world_pos() if _jarl.vfx != null else (_jarl.global_position + Vector3.UP * 1.25)
	var dir := _aim_dir_from(origin)
	var host: Node = _jarl.get_parent() if _jarl.get_parent() != null else _jarl
	JarlSlashAftermath.spawn_anticipation_flare(host, origin, 1.85, 0.18)
	JarlSlashAftermath.spawn_flash_light(host, origin, 4.2, 7.2, 0.20, Color(0.22, 0.86, 1.0))

	_dagger = JarlP2SwapDagger.new()
	_dagger.name = &"JarlP2SwapDagger"
	_jarl.ice_fx.mount_arena_hazard(_jarl, _dagger)
	_dagger.impaled.connect(_on_dagger_impaled)
	_dagger.launch_initial(_jarl, _jarl.ice_fx, _data, origin, dir)


func _tick_initial_wait_impale(delta: float) -> void:
	_jarl.turn_toward_target(delta, 5.5)
	# Khi clip ném xong chuyển mượt về Idle_A trong lúc đợi dao găm tường.
	if _anim != null and _anim.current_animation == CLIP_THROW and _anim.current_animation_position >= _throw_clip_len - 0.06:
		_play_idle_pose()
	if not is_instance_valid(_dagger) or _dagger.is_impaled() or _phase_elapsed >= FLIGHT_TIMEOUT:
		_enter_initial_wall_hold()


func _enter_initial_wall_hold() -> void:
	_phase = Phase.INITIAL_WALL_HOLD
	_phase_elapsed = 0.0
	_play_idle_pose()


func _tick_initial_wall_hold(delta: float) -> void:
	_jarl.turn_toward_target(delta, 6.0)
	var wait_dur := maxf(_data.swap_initial_wall_wait, 0.10)
	if is_instance_valid(_dagger):
		var u := clampf(_phase_elapsed / wait_dur, 0.0, 1.0)
		_dagger.set_telegraph_glow(lerpf(0.8, 2.0, u))
	if _phase_elapsed >= wait_dur:
		_enter_swap_telegraph()


func _enter_swap_telegraph() -> void:
	if not is_instance_valid(_dagger):
		_finish_chaos_move()
		return
	_phase = Phase.SWAP_TELEGRAPH
	_phase_elapsed = 0.0
	_play_idle_pose()
	var pos_a := _jarl.global_position + Vector3.UP * 1.25
	var pos_b := _dagger.global_position
	if is_instance_valid(_tether_fx):
		_tether_fx.show_tether(pos_a, pos_b)
	if _jarl.vfx != null:
		_jarl.vfx.pulse_phase2_halo_attack()


func _tick_swap_telegraph(delta: float) -> void:
	_jarl.turn_toward_target(delta, 6.5)
	var dur := maxf(_data.swap_telegraph_time, 0.08)
	var u := clampf(_phase_elapsed / dur, 0.0, 1.0)
	if is_instance_valid(_tether_fx) and is_instance_valid(_dagger):
		_tether_fx.update_tether(_jarl.global_position + Vector3.UP * 1.25, _dagger.global_position, u)
	if is_instance_valid(_dagger):
		_dagger.set_telegraph_glow(lerpf(2.2, 5.4, u))
	if u >= 1.0:
		_execute_instant_swap()


## Hoán đổi tức thì: Gấu <-> Dao, để lại dư ảnh pha lê & mở Ấn cổ tự 8 cánh đồng thời ở cả 2 đầu!
func _execute_instant_swap() -> void:
	if not is_instance_valid(_dagger):
		_finish_chaos_move()
		return
	if is_instance_valid(_tether_fx):
		_tether_fx.hide_tether()

	var old_jarl_pos := _jarl.global_position
	var dagger_stand_pos := _dagger.get_safe_swap_stand_pos()
	var host: Node = _jarl.get_parent() if _jarl.get_parent() != null else _jarl

	# 1. Dư ảnh pha lê băng tại vị trí cũ của gấu + chớp Ấn cổ tự 8 cánh đồng thời ở cả 2 đầu!
	if _jarl.vfx != null:
		_jarl.vfx.spawn_crystal_afterimage(_data.afterimage_fade_duration, 2.05)
	JarlP2SwapTetherFx.spawn_swap_portal_burst(host, old_jarl_pos, _jarl.ice_fx, 2.85)
	JarlP2SwapTetherFx.spawn_swap_portal_burst(host, dagger_stand_pos, _jarl.ice_fx, 2.85)
	if _data.swap_screen_shake > 0.01:
		ScreenShake.add_trauma(_data.swap_screen_shake * 0.48)

	# 2. Dịch chuyển Gấu tới chỗ dao găm tường & xoay mặt tức thì về Player.
	_jarl.global_position = dagger_stand_pos
	_jarl.reset_physics_interpolation()
	_jarl.face_target_instantly()

	# 3. Dịch chuyển Dao về lơ lửng tại vị trí cũ của gấu, mở Ấn cổ tự phóng sau chuôi & nhắm Player.
	var tgt: Node3D = _jarl.target if _jarl.has_target() else null
	_dagger.place_hovering_at(old_jarl_pos, tgt, _jarl.get_facing_direction())

	# 4. Vào pha combo sau hoán đổi: Gấu kết tinh dao tay chém nhanh 1H Arc -> Dao lơ lửng phóng lệch pha!
	_completed_swaps += 1
	_phase = Phase.POST_SWAP_COMBO
	_phase_elapsed = 0.0
	_slash_done_this_cycle = false
	_hand_dagger_shattered = false
	_dagger_aim_locked_this_cycle = false
	_dagger_launched_this_cycle = false
	_dagger_impaled_this_cycle = false

	var slash_delay := maxf(_data.swap_slash_delay, 0.08)
	if _anim != null and _anim.has_animation(CLIP_SLASH):
		_jarl.play_action(CLIP_SLASH, 1.0, 0.03)
		_anim.seek(0.08, true)
		var release_t := _jarl.phase1_data.slash_release_time if _jarl.phase1_data != null else SLASH_RELEASE_TIME
		_anim.speed_scale = clampf((release_t - 0.08) / slash_delay, 0.9, 3.8)
	if _jarl.vfx != null:
		_jarl.vfx.begin_conjure(FrostguardJarlVfx.WeaponMode.ICE_DAGGER_1H, minf(slash_delay * 0.72, 0.18), _jarl.ice_fx, 10)
		_jarl.vfx.set_right_dagger_in_hand_visible(true)
		_jarl.vfx.pulse_phase2_halo_attack()


func _tick_post_swap_combo(delta: float) -> void:
	if not _slash_done_this_cycle:
		_jarl.turn_toward_target(delta, 10.5)
	else:
		_jarl.turn_toward_target(delta, 5.5)

	var slash_delay := maxf(_data.swap_slash_delay, 0.08)
	var dagger_delay := maxf(_data.swap_dagger_launch_delay, slash_delay + 0.14)
	var lock_time := maxf(dagger_delay - 0.16, slash_delay * 0.65)

	# 1. Nhịp chém nhanh 1H Arc Wave ngang (không rift sàn).
	if not _slash_done_this_cycle:
		if _jarl.vfx != null:
			var gu := clampf(_phase_elapsed / slash_delay, 0.0, 1.0)
			_jarl.vfx.set_weapon_glow_boost(lerpf(0.8, 3.6, gu))
		if _phase_elapsed >= slash_delay:
			_fire_swap_arc_slash()
	elif not _hand_dagger_shattered and _phase_elapsed >= slash_delay + 0.24:
		_hand_dagger_shattered = true
		if _jarl.vfx != null:
			_jarl.vfx.set_weapon_glow_boost(0.0)
			_jarl.vfx.shatter_weapon(_jarl.ice_fx, 10, 5.2)
		_play_idle_pose()

	# 2. Nhịp dao lơ lửng tại vị trí cũ khóa mục tiêu & phóng lệch pha 0.35s sau sóng chém!
	if not _dagger_aim_locked_this_cycle and _phase_elapsed >= lock_time:
		_dagger_aim_locked_this_cycle = true
		if is_instance_valid(_dagger):
			_dagger.lock_hover_aim()

	if not _dagger_launched_this_cycle and _phase_elapsed >= dagger_delay:
		_dagger_launched_this_cycle = true
		_dagger_launches_fired += 1
		if is_instance_valid(_dagger):
			_dagger.fire_hovering()

	# 3. Đợi cả sóng chém xong lẫn dao vừa phóng găm xong tường (tạo điểm neo cho vòng tiếp theo).
	var dagger_ready := _dagger_launched_this_cycle and (
		_dagger_impaled_this_cycle
		or not is_instance_valid(_dagger)
		or _dagger.is_impaled()
		or _phase_elapsed >= dagger_delay + FLIGHT_TIMEOUT
	)
	if _slash_done_this_cycle and dagger_ready:
		if not _hand_dagger_shattered and _jarl.vfx != null:
			_hand_dagger_shattered = true
			_jarl.vfx.set_weapon_glow_boost(0.0)
			_jarl.vfx.shatter_weapon(_jarl.ice_fx, 10, 5.2)
		_phase = Phase.CYCLE_GAP
		_phase_elapsed = 0.0
		_play_idle_pose()


func _fire_swap_arc_slash() -> void:
	_slash_done_this_cycle = true
	_slashes_fired += 1
	if _anim != null:
		_anim.speed_scale = 2.0
	if _jarl.vfx != null:
		_jarl.vfx.set_weapon_glow_boost(1.2)
		_jarl.ice_fx.spawn_swing_smear(_jarl, 0.22, 3.35, 2.55)
	var dir := _aim_dir_from(_jarl.global_position)
	_jarl.face_instantly(dir)
	var origin := _jarl.global_position + dir * 1.45
	JarlP2SwapTetherFx.spawn_arc_wave(_jarl, _jarl.ice_fx, _data, origin, dir)
	if _data.swap_screen_shake > 0.01:
		ScreenShake.add_trauma(_data.swap_screen_shake * 0.55)


func _tick_cycle_gap(delta: float) -> void:
	_jarl.turn_toward_target(delta, 6.2)
	var want_repeats := maxi(_data.swap_repeat_count, 1)
	var gap := maxf(_data.swap_cycle_gap, 0.06)
	if _phase_elapsed >= gap:
		if _completed_swaps < want_repeats and is_instance_valid(_dagger):
			_enter_swap_telegraph()
		else:
			_finish_chaos_move()


func _finish_chaos_move() -> void:
	if is_instance_valid(_tether_fx):
		_tether_fx.force_cancel()
	_tether_fx = null
	if is_instance_valid(_dagger):
		_dagger.shatter_and_finish()
	_dagger = null
	if _jarl.vfx != null:
		_jarl.vfx.set_weapon_glow_boost(0.0)
		_jarl.vfx.set_weapon_mode(FrostguardJarlVfx.WeaponMode.NONE, false)
	if _anim != null:
		_anim.speed_scale = 1.0
	_jarl.finish_phase1_move()


func _on_dagger_impaled(_impale_pos: Vector3, _safe_stand: Vector3) -> void:
	if _phase == Phase.POST_SWAP_COMBO and _dagger_launched_this_cycle:
		_dagger_impaled_this_cycle = true


func _play_idle_pose() -> void:
	if _anim != null and _anim.has_animation(CLIP_IDLE) and _anim.current_animation != CLIP_IDLE:
		_anim.speed_scale = 1.0
		_anim.play(CLIP_IDLE, 0.08)


func _aim_dir_from(from_pos: Vector3) -> Vector3:
	if _jarl.has_target():
		var d := (_jarl.target.global_position - from_pos).slide(Vector3.UP)
		if d.length_squared() > 0.04:
			return d.normalized()
	return _jarl.get_facing_direction()
