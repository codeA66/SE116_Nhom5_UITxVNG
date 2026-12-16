class_name JarlShieldBlock
extends EnemyState
## Thế Khiên Băng (Melee_Block / Melee_Blocking / Melee_Block_Hit / Shield Charge):
## - Kích hoạt chắn ngay khi tay trái nâng khiên ngang ngực (hết khoảng hở ~1s).
## - Bị đánh thường/cung/Kiếm Gió/Cung Gió -> Melee_Block_Hit + khiên sáng lấp lánh chờ delay -> bắn 10 tia lao băng.
## - Không bị đánh sau block_idle_attack_interval -> chủ động tung đòn Húc Khiên Xuyên Sân (bám hướng nhẹ -> khóa cứng ->
##   lao thẳng tới tận tường không dừng -> chạm tường bật lùi nhẹ vẫn giữ khiên rồi quay về Player giữ khiên tiếp).
## - Lửa (FlameBreath / FireRain / Kiếm Lửa / Cung Lửa) phá khiên cả khi đang giữ khiên, đang gồng hay đang lao Húc Khiên!

const CLIP_RAISE := &"CombatMelee/Melee_Block"
const CLIP_HOLD := &"CombatMelee/Melee_Blocking"
const CLIP_HIT := &"CombatMelee/Melee_Block_Hit"
const CLIP_ATTACK := &"CombatMelee/Melee_Block_Attack"
const CLIP_RUN := &"MovementBasic/Running_A"
const CLIP_HURT := &"General/Hit_A"

const SHIELD_ARM_BONES: Array[StringName] = [&"upperarm.l", &"lowerarm.l", &"hand.l", &"handslot.l"]

enum Phase {
	RAISE,
	BLOCKING,
	BLOCK_ATTACK,
	CHARGE_WINDUP,
	CHARGE_DASH,
	CHARGE_WALL_BOUNCE,
	STAGGER_OPEN,
	SECOND_BREAK_STUN,
}

var _jarl: FrostguardJarl
var _anim: AnimationPlayer
var _charge_fx: JarlShieldChargeFx
var _phase: Phase = Phase.RAISE
var _shield_left: float = 12.0
var _idle_attack_left: float = 3.0
var _counter_cd_left: float = 0.0
var _pending_volley_left: float = -1.0
var _pending_volley_total: float = 0.45
var _phase_left: float = 0.0
var _reblock_used: bool = false
var _hit_react_left: float = 0.0

# Biến cho pha Melee_Block_Attack (khi tắt block_idle_uses_charge hoặc gọi trực tiếp).
var _attack_elapsed: float = 0.0
var _attack_total: float = 1.033
var _attack_fired: bool = false

# Biến cho đòn Húc Khiên Xuyên Sân (Shield Charge) — cấp phát sẵn, không cấp phát trong vòng lặp nóng.
var _charge_timer: float = 0.0
var _charge_dir: Vector3 = Vector3.BACK
var _charge_lane_length: float = 24.0
var _charge_locked: bool = false
var _charge_traveled: float = 0.0
var _bounce_vel: Vector3 = Vector3.ZERO
var _bounce_total: float = 0.24
var _charge_hits: Array[HurtboxComponent] = []
var _cached_block_arm_pose: Dictionary[StringName, Quaternion] = {}
var _wall_ray := PhysicsRayQueryParameters3D.new()
var _hit_box := BoxShape3D.new()
var _hit_query := PhysicsShapeQueryParameters3D.new()


func enter(_previous: StringName) -> void:
	_jarl = enemy as FrostguardJarl
	_anim = _jarl.animation_player()
	var d := _jarl.phase1_data
	if _anim.has_animation(CLIP_HOLD):
		_anim.get_animation(CLIP_HOLD).loop_mode = Animation.LOOP_LINEAR
	if _anim.has_animation(CLIP_RUN):
		_anim.get_animation(CLIP_RUN).loop_mode = Animation.LOOP_LINEAR

	_ensure_charge_fx()
	_configure_physics_queries()

	_phase = Phase.RAISE
	_shield_left = d.block_duration
	_idle_attack_left = d.block_idle_attack_interval
	_counter_cd_left = 0.0
	_pending_volley_left = -1.0
	_reblock_used = false
	_hit_react_left = 0.0
	_attack_fired = false
	_charge_hits.clear()
	_bounce_vel = Vector3.ZERO
	_jarl.velocity = Vector3.ZERO
	_jarl.face_target_instantly()
	_jarl.vfx.clear_bone_pose_overrides()
	_jarl.vfx.clear_bone_pose_offsets()
	_jarl.vfx.set_shield_visual_multiplier(d.shield_visual_scale)
	_jarl.vfx.begin_conjure(FrostguardJarlVfx.WeaponMode.ICE_SHIELD, d.conjure_duration, _jarl.ice_fx, d.shatter_shard_count)
	_jarl.play_action(CLIP_RAISE, 1.0, 0.08)
	_anim.speed_scale = d.block_windup_speed
	# Melee_Block hoàn tất động tác nâng khiên ngang ngực ở mốc ~0.32s (70% sau chỉ đứng giữ tư thế).
	# Kích hoạt BLOCKING ngay tại mốc này để khiên chắn lập tức sau khi giơ lên, không bị hở ~1s.
	var clip_len := _anim.get_animation(CLIP_RAISE).length if _anim.has_animation(CLIP_RAISE) else 1.06
	var active_clip_t := clampf(d.block_guard_active_clip_time, 0.05, clip_len)
	_phase_left = active_clip_t / maxf(d.block_windup_speed, 0.1)


func exit() -> void:
	_abort_charge_visuals()
	if is_instance_valid(_jarl):
		_jarl.stop_sfx(&"shield_charge")
	if _anim != null:
		_anim.speed_scale = 1.0
	if is_instance_valid(_jarl) and _jarl.vfx != null:
		_jarl.vfx.clear_bone_pose_overrides()
		_jarl.vfx.clear_bone_pose_offsets()
		_jarl.vfx.set_weapon_glow_boost(0.0)
		_jarl.vfx.set_weapon_crack(0.0)
		_jarl.vfx.set_weapon_mode(FrostguardJarlVfx.WeaponMode.NONE, false)


func is_actively_blocking() -> bool:
	return state_machine.current_state == self and _is_shield_protected_phase()


func physics_update(delta: float) -> void:
	if _jarl == null or _jarl.is_dead():
		return
	var d := _jarl.phase1_data
	_counter_cd_left = maxf(_counter_cd_left - delta, 0.0)

	match _phase:
		Phase.RAISE:
			_apply_stationary_motion(delta)
			_jarl.turn_toward_target(delta, 18.0)
			_phase_left -= delta
			if _phase_left <= 0.0:
				_enter_blocking()
		Phase.BLOCKING:
			_apply_stationary_motion(delta)
			_step_blocking(delta, d)
		Phase.BLOCK_ATTACK:
			_apply_stationary_motion(delta)
			_step_block_attack(delta, d)
		Phase.CHARGE_WINDUP:
			_apply_stationary_motion(delta)
			_step_charge_windup(delta, d)
		Phase.CHARGE_DASH:
			_step_charge_dash(delta, d)
		Phase.CHARGE_WALL_BOUNCE:
			_step_charge_wall_bounce(delta, d)
		Phase.STAGGER_OPEN:
			_apply_stationary_motion(delta)
			_phase_left -= delta
			if _phase_left <= 0.0:
				_enter_reblock(d)
		Phase.SECOND_BREAK_STUN:
			_apply_stationary_motion(delta)
			_phase_left -= delta
			if _phase_left <= 0.0:
				_jarl.finish_phase1_move()


## Đánh thường / Kiếm Gió -> bật lùi Player + Melee_Block_Hit + sáng chờ delay -> bắn 10 tia.
func on_blocked_physical(info: DamageInfo) -> void:
	if not _is_shield_protected_phase():
		return
	var d := _jarl.phase1_data
	if info.source is CharacterBody3D:
		var shooter := info.source as CharacterBody3D
		var away := (shooter.global_position - _jarl.global_position).slide(Vector3.UP)
		if away.is_zero_approx():
			away = _jarl.get_facing_direction()
		ForcedImpulse.push(shooter, away.normalized() * d.block_melee_knockback)
	if _phase == Phase.BLOCKING:
		_jarl.play_sfx_at(&"shield_block_hit", _jarl.vfx.get_shield_world_pos(), 0.0, 0.0, 0.08, true)
		_jarl.play_action(CLIP_HIT, 1.0, 0.04)
		_hit_react_left = _anim.get_animation(CLIP_HIT).length if _anim.has_animation(CLIP_HIT) else 0.55
		_queue_counter_volley(d)
	else:
		# Đang gồng hoặc đang lao Húc Khiên: vẫn chặn hoàn toàn 0 sát thương & nhá sóng chặn, không ngắt cú lao.
		_jarl.play_sfx_at(&"shield_block_hit", _jarl.vfx.get_shield_world_pos(), 0.0, 0.0, 0.08, true)
		_jarl.ice_fx.spawn_shockwave_ring(_jarl.vfx.get_shield_world_pos(), 0.25, 1.4, 0.22)


## Bắn cung thường / Cung Gió -> hất tên văng lên + Melee_Block_Hit + sáng chờ delay -> bắn 10 tia.
func on_arrow_blocked(hit_pos: Vector3) -> void:
	if not _is_shield_protected_phase():
		return
	var d := _jarl.phase1_data
	_jarl.play_sfx_at(&"shield_block_hit", hit_pos, 0.0, 0.0, 0.08, true)
	_jarl.ice_fx.spawn_shockwave_ring(hit_pos, 0.2, 1.2, 0.25)
	if _phase == Phase.BLOCKING:
		_jarl.play_action(CLIP_HIT, 1.0, 0.04)
		_hit_react_left = _anim.get_animation(CLIP_HIT).length if _anim.has_animation(CLIP_HIT) else 0.55
		_queue_counter_volley(d)


## Đòn Gió (Thổi gió, Lốc, Hố hút) hoặc Băng -> tan biến tại khiên, 0 sát thương, không bắn 10 tia.
func on_element_nullified(pos: Vector3) -> void:
	if not _is_shield_protected_phase():
		return
	_jarl.play_sfx_at(&"shield_block_hit", pos, -2.5, 0.12, 0.08, true)
	_jarl.ice_fx.spawn_wind_ice_dissipate(pos)


## Đòn Lửa hoặc Kiếm Lửa / Cung Lửa -> phá khiên (kể cả khi đang gồng hay đang lao Húc Khiên!).
## Phá lần 1: ngắt ngay mọi cú lao/bắn, hở thân 2s (vẫn cầm khiên tay trái) -> dựng lại 10s.
## Phá lần 2: vỡ khiên + choáng 1.2s.
func on_fire_break() -> void:
	if not _is_shield_protected_phase():
		return
	var d := _jarl.phase1_data
	_jarl.stop_sfx(&"shield_charge")
	_jarl.play_sfx_at(&"shield_fire_break", _jarl.vfx.get_shield_world_pos(), 0.0, 0.0, 0.0, false)
	_pending_volley_left = -1.0
	_attack_fired = false
	_abort_charge_visuals()
	_jarl.velocity.x = 0.0
	_jarl.velocity.z = 0.0
	_anim.speed_scale = 1.0
	_jarl.vfx.clear_bone_pose_overrides()
	_jarl.vfx.set_weapon_glow_boost(0.0)
	_jarl.ice_fx.spawn_fire_break_steam(_jarl.vfx.get_shield_world_pos())

	if not _reblock_used:
		_reblock_used = true
		_phase = Phase.STAGGER_OPEN
		_phase_left = d.block_fire_stagger_duration
		_jarl.vfx.set_weapon_crack(0.85, 1.0)
		_jarl.play_action(CLIP_HURT, 0.22, 0.08)
		# Giữ khiên ở tay trái nhưng hất bật vai-tay trái văng rộng sang hông (+X) để lộ thân trước suốt thời gian hở.
		var open_pose: Dictionary[StringName, Vector3] = {
			&"upperarm.l": Vector3(0.0, 42.0, 58.0),
			&"lowerarm.l": Vector3(0.0, 0.0, -18.0),
			&"chest": Vector3(-16.0, 18.0, 0.0),
		}
		_jarl.vfx.set_bone_pose_offsets(open_pose)
		return

	_phase = Phase.SECOND_BREAK_STUN
	_phase_left = d.block_second_break_stun_duration
	_jarl.vfx.clear_bone_pose_offsets()
	_jarl.vfx.shatter_weapon(_jarl.ice_fx, d.shatter_shard_count + 6, d.shatter_spread_speed * 1.2)
	_jarl.play_action(CLIP_HURT, 0.85, 0.06)


## Hàm public cho phép Lab hoặc bài kiểm tra chủ động kích hoạt đòn Melee_Block_Attack hoặc Shield Charge.
func trigger_shield_charge() -> void:
	if _jarl != null and _phase == Phase.BLOCKING:
		_begin_charge_windup(_jarl.phase1_data)


func trigger_block_attack() -> void:
	if _jarl != null and _phase == Phase.BLOCKING:
		_begin_block_attack(_jarl.phase1_data)


# ---------- Nội bộ: Giữ khiên & Phản công 10 tia ----------

func _is_shield_protected_phase() -> bool:
	return (
		_phase == Phase.BLOCKING
		or _phase == Phase.BLOCK_ATTACK
		or _phase == Phase.CHARGE_WINDUP
		or _phase == Phase.CHARGE_DASH
		or _phase == Phase.CHARGE_WALL_BOUNCE
	)


func _apply_stationary_motion(delta: float) -> void:
	_jarl.apply_gravity(delta)
	_jarl.velocity.x = 0.0
	_jarl.velocity.z = 0.0
	_jarl.move_and_slide()


func _enter_blocking() -> void:
	_phase = Phase.BLOCKING
	_hit_react_left = 0.0
	_jarl.extinguish_burn()
	_jarl.vfx.clear_bone_pose_overrides()
	_jarl.vfx.clear_bone_pose_offsets()
	_jarl.vfx.set_weapon_crack(0.0)
	_jarl.vfx.set_weapon_glow_boost(0.0)
	_anim.speed_scale = 1.0
	_jarl.play_action(CLIP_HOLD, 1.0, 0.10)


func _step_blocking(delta: float, d: FrostguardJarlPhase1Data) -> void:
	# Lock hướng xoay liên tục về Player để khiên luôn che trước mặt dù Player dash vòng.
	_jarl.turn_toward_target(delta, 18.0)
	_shield_left -= delta
	_idle_attack_left -= delta

	if _hit_react_left > 0.0:
		_hit_react_left -= delta
		if _hit_react_left <= 0.0:
			_jarl.play_action(CLIP_HOLD, 1.0, 0.08)

	if _pending_volley_left >= 0.0:
		_pending_volley_left -= delta
		var prog := 1.0 - clampf(_pending_volley_left / maxf(_pending_volley_total, 0.04), 0.0, 1.0)
		_jarl.vfx.set_weapon_glow_boost(lerpf(1.2, 2.8, prog * prog))
		if _pending_volley_left <= 0.0:
			_pending_volley_left = -1.0
			_jarl.vfx.set_weapon_glow_boost(0.0)
			_fire_10_shards(d)

	if _idle_attack_left <= 0.0 and _pending_volley_left < 0.0:
		_idle_attack_left = d.block_idle_attack_interval
		if d.block_idle_uses_charge:
			_begin_charge_windup(d)
			return
		_begin_block_attack(d)
		return

	if _shield_left <= 0.0 and _pending_volley_left < 0.0:
		_jarl.vfx.shatter_weapon(_jarl.ice_fx, d.shatter_shard_count, d.shatter_spread_speed)
		_jarl.finish_phase1_move()


func _begin_block_attack(d: FrostguardJarlPhase1Data) -> void:
	_phase = Phase.BLOCK_ATTACK
	_attack_elapsed = 0.0
	_attack_fired = false
	_attack_total = _anim.get_animation(CLIP_ATTACK).length if _anim.has_animation(CLIP_ATTACK) else 1.033
	_counter_cd_left = d.block_counter_cooldown
	_anim.speed_scale = 1.0
	_jarl.play_action(CLIP_ATTACK, 1.0, 0.06)


func _step_block_attack(delta: float, d: FrostguardJarlPhase1Data) -> void:
	_jarl.turn_toward_target(delta, 14.0)
	_shield_left -= delta
	_attack_elapsed += delta
	var release_t := clampf(d.block_attack_release_time, 0.08, maxf(_attack_total - 0.02, 0.12))
	if not _attack_fired:
		var u := clampf(_attack_elapsed / release_t, 0.0, 1.0)
		_jarl.vfx.set_weapon_glow_boost(lerpf(0.8, 4.2, u * u))
		if _attack_elapsed >= release_t:
			_attack_fired = true
			_jarl.vfx.set_weapon_glow_boost(0.0)
			_fire_10_shards(d)
	if _attack_elapsed >= _attack_total:
		_enter_blocking()


func _enter_reblock(d: FrostguardJarlPhase1Data) -> void:
	_shield_left = d.block_reblock_duration
	_idle_attack_left = d.block_idle_attack_interval
	_enter_blocking()


func _queue_counter_volley(d: FrostguardJarlPhase1Data) -> void:
	if _counter_cd_left > 0.0 or _pending_volley_left >= 0.0:
		return
	_counter_cd_left = d.block_counter_cooldown
	_idle_attack_left = d.block_idle_attack_interval
	_pending_volley_total = maxf(d.block_counter_volley_delay, 0.04)
	_pending_volley_left = _pending_volley_total
	_jarl.vfx.set_weapon_glow_boost(1.2)


func _fire_10_shards(d: FrostguardJarlPhase1Data) -> void:
	var origin := _jarl.global_position + _jarl.get_facing_direction() * 1.45 + Vector3.UP * 1.35
	_jarl.play_sfx_at(&"shield_counter_fan", origin, 0.0, 0.0, 0.0, true)
	_jarl.ice_fx.spawn_shard_fan(
		_jarl, origin, _jarl.get_facing_direction(),
		d.block_shard_count, d.block_shard_fan_angle_deg,
		d.block_shard_speed, d.block_shard_range,
		d.block_shard_radius, d.block_shard_damage, d.block_shard_knockback
	)


# ---------- Nội bộ: Đòn Húc Khiên Xuyên Sân (Shield Charge) ----------

func _begin_charge_windup(d: FrostguardJarlPhase1Data) -> void:
	_phase = Phase.CHARGE_WINDUP
	_charge_timer = 0.0
	_charge_locked = false
	_charge_traveled = 0.0
	_charge_hits.clear()
	_charge_dir = _aim_direction()
	_jarl.face_instantly(_charge_dir)
	_anim.speed_scale = 1.0
	if _anim.current_animation != CLIP_HOLD:
		_jarl.play_action(CLIP_HOLD, 1.0, 0.08)

	# Chụp sẵn tư thế xương tay khiên gốc (chưa cộng brace_pose) để khóa mượt khi chuyển sang chạy Running_A.
	_jarl.vfx.clear_bone_pose_offsets()
	_cached_block_arm_pose = _jarl.vfx.capture_bone_pose_rotations(SHIELD_ARM_BONES)

	# Đưa khiên hơi nhô ra trước & cúi nhẹ vai chuẩn bị tông thẳng.
	var brace_pose: Dictionary[StringName, Vector3] = {
		&"chest": Vector3(12.0, -10.0, 0.0),
		&"upperarm.l": Vector3(6.0, -10.0, -4.0),
	}
	_jarl.vfx.set_bone_pose_offsets(brace_pose)
	_charge_lane_length = _raycast_wall_distance(_jarl.global_position, _charge_dir, d.shield_charge_max_distance)
	_charge_fx.show_telegraph(_jarl.global_position, _charge_dir, d.shield_charge_width, _charge_lane_length, 0.0, false)
	_jarl.vfx.set_weapon_glow_boost(1.2)


func _step_charge_windup(delta: float, d: FrostguardJarlPhase1Data) -> void:
	_charge_timer += delta
	var warn_dur := maxf(d.shield_charge_warning_duration, 0.12)
	var u := clampf(_charge_timer / warn_dur, 0.0, 1.0)

	# Bám nhẹ hướng Player trong phần đầu rồi khóa cứng để Player đọc đường mũi tên và né ngang công bằng.
	if _charge_timer <= d.shield_charge_track_duration and _jarl.has_target():
		var want := _aim_direction()
		var cur_yaw := atan2(_charge_dir.x, _charge_dir.z)
		var want_yaw := atan2(want.x, want.z)
		var diff := wrapf(want_yaw - cur_yaw, -PI, PI)
		var step_yaw := clampf(diff, -d.shield_charge_track_turn_speed * delta, d.shield_charge_track_turn_speed * delta)
		var new_yaw := cur_yaw + step_yaw
		_charge_dir = Vector3(sin(new_yaw), 0.0, cos(new_yaw)).normalized()
		_jarl.face_instantly(_charge_dir)
		_charge_lane_length = _raycast_wall_distance(_jarl.global_position, _charge_dir, d.shield_charge_max_distance)
	elif not _charge_locked:
		_charge_locked = true
		_charge_lane_length = _raycast_wall_distance(_jarl.global_position, _charge_dir, d.shield_charge_max_distance)
		_charge_fx.trigger_lock_flash(_jarl.global_position, _charge_dir, _charge_lane_length)

	_charge_fx.show_telegraph(_jarl.global_position, _charge_dir, d.shield_charge_width, _charge_lane_length, u, _charge_locked)
	_jarl.vfx.set_weapon_glow_boost(lerpf(1.2, 4.0, u * u))

	if _charge_timer >= warn_dur:
		_begin_charge_dash(d)


func _begin_charge_dash(d: FrostguardJarlPhase1Data) -> void:
	_phase = Phase.CHARGE_DASH
	_charge_timer = 0.0
	_charge_traveled = 0.0
	_charge_hits.clear()
	_charge_fx.hide_telegraph()

	# Dùng pose tay khiên sạch đã chụp trước khi gồng để chuyển vào Running_A mượt, không giật vai/tay.
	_jarl.vfx.clear_bone_pose_offsets()
	var locked_arm := _cached_block_arm_pose if not _cached_block_arm_pose.is_empty() else _jarl.vfx.capture_bone_pose_rotations(SHIELD_ARM_BONES)
	_jarl.vfx.set_bone_pose_overrides(locked_arm)
	var dash_lean: Dictionary[StringName, Vector3] = {
		&"chest": Vector3(14.0, -8.0, 0.0),
	}
	_jarl.vfx.set_bone_pose_offsets(dash_lean)

	_jarl.face_instantly(_charge_dir)
	_jarl.play_action(CLIP_RUN, 1.0, 0.12)
	_anim.speed_scale = 1.75
	_jarl.play_sfx(&"shield_charge", 0.0, 0.0, 0.0, false)
	_jarl.vfx.set_weapon_glow_boost(2.6)
	_charge_fx.set_charge_ram_active(true, _jarl.global_position, _charge_dir, d.shield_charge_width)
	var host: Node = _jarl.get_parent() if _jarl.get_parent() != null else self
	JarlSlashAftermath.spawn_shockwave_v2(host, _jarl.global_position + Vector3.UP * 0.12, 0.45, 3.6, 0.30, Vector3.UP)


func _step_charge_dash(delta: float, d: FrostguardJarlPhase1Data) -> void:
	_charge_timer += delta
	_jarl.apply_gravity(delta)
	var speed := maxf(d.shield_charge_speed, 4.0)
	_jarl.velocity.x = _charge_dir.x * speed
	_jarl.velocity.z = _charge_dir.z * speed

	var prev_pos := _jarl.global_position
	var space := _jarl.get_world_3d().direct_space_state
	# Tia kiểm tra tường trước mặt chống xuyên tường ngay cả khi tốc độ rất cao (vd 55 m/s).
	var look_ahead := speed * delta + 1.05
	_wall_ray.from = prev_pos + Vector3.UP * 1.25
	_wall_ray.to = prev_pos + Vector3.UP * 1.25 + _charge_dir * look_ahead
	var pre_wall := space.intersect_ray(_wall_ray)

	_jarl.move_and_slide()
	var cur_pos := _jarl.global_position
	var step_dist := (cur_pos - prev_pos).slide(Vector3.UP).length()
	_charge_traveled += step_dist
	_charge_fx.update_charge_ram(cur_pos, _charge_dir, d.shield_charge_width)

	# Quét va chạm Player dọc đường lao — trúng Player gây sát thương + hất văng nhưng gấu VẪN lao tiếp tới tường!
	_sweep_charge_player_hit(space, prev_pos, cur_pos, d)

	# Kiểm tra chạm tường (qua slide collision hoặc raycast trước mặt).
	var wall_col := _find_front_wall_collision()
	if wall_col != null:
		_begin_charge_wall_bounce(wall_col.get_position(), wall_col.get_normal(), d)
		return
	if not pre_wall.is_empty():
		var wn: Vector3 = pre_wall["normal"]
		if absf(wn.y) <= 0.45 and Vector3(wn.x, 0.0, wn.z).normalized().dot(_charge_dir) < -0.40:
			var wp: Vector3 = pre_wall["position"]
			if Vector2(wp.x - cur_pos.x, wp.z - cur_pos.z).length() <= 1.25:
				_begin_charge_wall_bounce(wp, wn, d)
				return

	# Giới hạn an toàn phòng trường hợp test ở sân không có tường bao.
	if _charge_traveled >= maxf(d.shield_charge_max_distance, 8.0) or _charge_timer >= 4.0:
		_begin_charge_wall_bounce(cur_pos + _charge_dir * 0.9, -_charge_dir, d)


func _begin_charge_wall_bounce(hit_pos: Vector3, hit_normal: Vector3, d: FrostguardJarlPhase1Data) -> void:
	_phase = Phase.CHARGE_WALL_BOUNCE
	_bounce_total = maxf(d.shield_charge_wall_bounce_duration, 0.08)
	_phase_left = _bounce_total
	_charge_fx.hide_all()
	_jarl.vfx.clear_bone_pose_overrides()
	_jarl.vfx.clear_bone_pose_offsets()
	_jarl.vfx.set_weapon_glow_boost(0.8)

	var flat_n := Vector3(hit_normal.x, 0.0, hit_normal.z)
	var bounce_dir := flat_n.normalized() if flat_n.length_squared() > 0.001 else -_charge_dir
	_bounce_vel = bounce_dir * maxf(d.shield_charge_wall_bounce_speed, 1.0)
	_jarl.velocity.x = _bounce_vel.x
	_jarl.velocity.z = _bounce_vel.z

	_anim.speed_scale = 1.0
	_jarl.stop_sfx(&"shield_charge")
	_jarl.play_sfx_at(&"slam_2h_impact", hit_pos, -2.0, 0.12, 0.0, true)
	_jarl.play_action(CLIP_HIT, 1.0, 0.04)
	_charge_fx.spawn_wall_crash(_jarl.ice_fx, hit_pos, bounce_dir, d.shatter_shard_count, d.shatter_spread_speed, d.shield_charge_screen_shake)


func _step_charge_wall_bounce(delta: float, d: FrostguardJarlPhase1Data) -> void:
	_jarl.apply_gravity(delta)
	_phase_left -= delta
	var frac := clampf(_phase_left / maxf(_bounce_total, 0.05), 0.0, 1.0)
	_jarl.velocity.x = _bounce_vel.x * frac
	_jarl.velocity.z = _bounce_vel.z * frac
	_jarl.move_and_slide()
	# Bắt đầu xoay mượt về phía Player ngay trong nhịp bật nhẹ để vào lại thế thủ tức thì.
	_jarl.turn_toward_target(delta, 14.0)

	if _phase_left <= 0.0:
		_jarl.velocity.x = 0.0
		_jarl.velocity.z = 0.0
		_jarl.face_target_instantly()
		_idle_attack_left = d.block_idle_attack_interval
		_enter_blocking()


func _sweep_charge_player_hit(space: PhysicsDirectSpaceState3D, prev_pos: Vector3, cur_pos: Vector3, d: FrostguardJarlPhase1Data) -> void:
	var seg_len := maxf((cur_pos - prev_pos).slide(Vector3.UP).length() + 1.6, 2.2)
	_hit_box.size = Vector3(maxf(d.shield_charge_width, 1.2), 2.6, seg_len)
	var yaw := atan2(_charge_dir.x, _charge_dir.z)
	var mid := (prev_pos + cur_pos) * 0.5 + _charge_dir * 0.55 + Vector3.UP * 1.3
	_hit_query.transform = Transform3D(Basis(Vector3.UP, yaw), mid)
	for hit: Dictionary in space.intersect_shape(_hit_query, 6):
		var hb := hit["collider"] as HurtboxComponent
		if hb == null or not (hb.owner is Player) or hb in _charge_hits:
			continue
		_charge_hits.append(hb)
		var p := hb.owner as Player
		var side_vec := Vector3(_charge_dir.z, 0.0, -_charge_dir.x)
		var rel := (p.global_position - cur_pos).slide(Vector3.UP)
		var side_sign := 1.0 if rel.dot(side_vec) >= 0.0 else -1.0
		var knock_dir := (_charge_dir * 0.70 + side_vec * side_sign * 0.72).normalized()
		var info := DamageInfo.new(d.shield_charge_damage, DamageInfo.Type.ICE, knock_dir * d.shield_charge_knockback, _jarl)
		info.direction = knock_dir
		hb.receive_hit(info)
		if p is CharacterBody3D:
			ForcedImpulse.push(p, knock_dir * d.shield_charge_knockback)
		_jarl.ice_fx.spawn_shockwave_ring(p.global_position + Vector3.UP * 1.0, 0.25, 2.2, 0.26)


func _find_front_wall_collision() -> KinematicCollision3D:
	for i: int in _jarl.get_slide_collision_count():
		var col := _jarl.get_slide_collision(i)
		if col.get_collider() is Player:
			continue
		var n := col.get_normal()
		if absf(n.y) > 0.45:
			continue
		var flat_n := Vector3(n.x, 0.0, n.z)
		if flat_n.length_squared() < 0.0001:
			continue
		if flat_n.normalized().dot(_charge_dir) < -0.45:
			return col
	return null


func _raycast_wall_distance(origin: Vector3, dir: Vector3, max_dist: float) -> float:
	if _jarl == null or not _jarl.is_inside_tree():
		return max_dist
	var space := _jarl.get_world_3d().direct_space_state
	_wall_ray.from = origin + Vector3.UP * 1.25
	_wall_ray.to = origin + Vector3.UP * 1.25 + dir * maxf(max_dist, 4.0)
	var hit := space.intersect_ray(_wall_ray)
	if hit.is_empty():
		return max_dist
	var wp: Vector3 = hit["position"]
	return maxf(Vector2(wp.x - origin.x, wp.z - origin.z).length(), 1.5)


func _aim_direction() -> Vector3:
	if _jarl != null and _jarl.has_target():
		var d := (_jarl.target.global_position - _jarl.global_position).slide(Vector3.UP)
		# Giữ hướng hiện tại nếu Player áp quá sát tâm gấu để tránh lật hướng 180 độ đột ngột lúc lock Húc Khiên.
		if d.length_squared() > 0.36:
			return d.normalized()
	return _jarl.get_facing_direction() if _jarl != null else Vector3.BACK


func _ensure_charge_fx() -> void:
	if is_instance_valid(_charge_fx):
		return
	_charge_fx = JarlShieldChargeFx.new()
	_charge_fx.name = "JarlShieldChargeFx"
	_jarl.add_child(_charge_fx)
	_charge_fx.setup(_jarl)


func _abort_charge_visuals() -> void:
	if is_instance_valid(_charge_fx):
		_charge_fx.hide_all()


func _configure_physics_queries() -> void:
	_wall_ray.collision_mask = JarlIceFx.LAYER_WORLD
	_wall_ray.collide_with_areas = false
	_wall_ray.collide_with_bodies = true
	_hit_query.shape = _hit_box
	_hit_query.collision_mask = JarlIceFx.LAYER_PLAYER_HURTBOX
	_hit_query.collide_with_areas = true
	_hit_query.collide_with_bodies = false
