class_name Jarl1HStab
extends EnemyState
## Đòn 1H_stab: kết tinh dao 1 tay -> ném dao tốc độ cao xuyên Player cắm tường (giữ tay vươn trước) ->
## sau 0.5s tay và dao sáng lên kéo dao bay ngược về -> extend rút tay nhanh & giựt người bắt dao -> tan vỡ.

const CLIP := &"CombatMelee/Melee_1H_Stab"

enum Phase { WINDUP, THROW_HOLD, CATCH_RECOIL }

var _jarl: FrostguardJarl
var _anim: AnimationPlayer
var _phase: Phase = Phase.WINDUP
var _clip_len: float = 1.4
var _dagger: JarlThrownDagger
var _recoil_left: float = 0.0


func enter(_previous: StringName) -> void:
	_jarl = enemy as FrostguardJarl
	_anim = _jarl.animation_player()
	_phase = Phase.WINDUP
	_dagger = null
	_jarl.velocity = Vector3.ZERO
	_jarl.face_target_instantly()

	var d := _jarl.phase1_data
	_clip_len = _anim.get_animation(CLIP).length if _anim.has_animation(CLIP) else 1.4
	_jarl.play_action(CLIP, 1.0, 0.08)
	_anim.speed_scale = d.stab_windup_speed
	_jarl.vfx.begin_conjure(FrostguardJarlVfx.WeaponMode.ICE_DAGGER_1H, d.conjure_duration, _jarl.ice_fx, d.shatter_shard_count)


func exit() -> void:
	if _anim != null:
		_anim.speed_scale = 1.0
	if is_instance_valid(_jarl) and _jarl.vfx != null:
		_jarl.vfx.clear_bone_pose_offsets()
		_jarl.vfx.set_weapon_glow_boost(0.0)
		_jarl.vfx.set_right_dagger_in_hand_visible(true)
	if is_instance_valid(_dagger) and (_jarl == null or _jarl.is_dead() or not _jarl.is_inside_tree()):
		_dagger.force_cancel()


func physics_update(delta: float) -> void:
	if _jarl == null or _jarl.is_dead():
		return
	_jarl.apply_gravity(delta)
	_jarl.velocity.x = 0.0
	_jarl.velocity.z = 0.0
	_jarl.move_and_slide()

	var d := _jarl.phase1_data
	var pos_t := _anim.current_animation_position if _anim.current_animation == CLIP else _clip_len

	match _phase:
		Phase.WINDUP:
			_jarl.turn_toward_target(delta, d.turn_speed * 0.9)
			_anim.speed_scale = d.stab_windup_speed
			var charge_t := clampf((pos_t - d.stab_release_time * 0.5) / maxf(d.stab_release_time * 0.5, 0.05), 0.0, 1.0)
			_jarl.vfx.set_weapon_glow_boost(charge_t * 2.4)
			if pos_t >= d.stab_release_time:
				_throw_dagger()
		Phase.THROW_HOLD:
			if pos_t >= d.stab_hold_pose_time:
				_anim.seek(d.stab_hold_pose_time, true)
				_anim.speed_scale = 0.0
			else:
				_anim.speed_scale = d.stab_throw_speed_anim
		Phase.CATCH_RECOIL:
			_recoil_left -= delta
			var dur := maxf(d.stab_catch_recoil_duration, 0.05)
			var u := clampf(1.0 - _recoil_left / dur, 0.0, 1.0)
			# Extend động tác giựt tay và hơi ngả thân trên ra sau khi vừa bắt dao tốc độ cao.
			var punch := sin(u * PI)
			var offsets: Dictionary[StringName, Vector3] = {
				&"upperarm.r": Vector3(-d.stab_catch_arm_pull_deg * punch, 0.0, 0.0),
				&"lowerarm.r": Vector3(-d.stab_catch_arm_pull_deg * 0.85 * punch, 0.0, 0.0),
				&"chest": Vector3(-d.stab_catch_torso_lean_deg * punch, 0.0, 0.0),
				&"spine": Vector3(-d.stab_catch_torso_lean_deg * 0.55 * punch, 0.0, 0.0),
			}
			_jarl.vfx.set_bone_pose_offsets(offsets)
			if _recoil_left <= 0.14:
				_jarl.vfx.set_weapon_crack(clampf(1.0 - _recoil_left / 0.14, 0.0, 1.0), 0.0)
			if _recoil_left <= 0.0:
				_jarl.vfx.clear_bone_pose_offsets()
				_jarl.vfx.set_weapon_glow_boost(0.0)
				_jarl.vfx.shatter_weapon(_jarl.ice_fx, d.shatter_shard_count, d.shatter_spread_speed)
				_jarl.finish_phase1_move()


func _throw_dagger() -> void:
	_phase = Phase.THROW_HOLD
	var d := _jarl.phase1_data
	_anim.speed_scale = d.stab_throw_speed_anim
	_jarl.vfx.set_weapon_glow_boost(0.0)
	_jarl.vfx.set_right_dagger_in_hand_visible(false)

	var origin := _jarl.vfx.get_right_hand_world_pos()
	_jarl.play_sfx_at(&"dagger_throw", origin, 0.0, 0.0, 0.0, true)
	var dir := _jarl.get_facing_direction()
	if _jarl.has_target():
		var aim := (_jarl.target.global_position - origin).slide(Vector3.UP)
		if aim.length_squared() > 0.01:
			dir = aim.normalized()
	var host := _jarl.get_parent() if _jarl.get_parent() != null else _jarl
	JarlSlashAftermath.spawn_anticipation_flare(host, origin, 1.5, 0.18)
	JarlSlashAftermath.spawn_flash_light(host, origin, 3.6, 6.0, 0.20)
	_dagger = JarlThrownDagger.new()
	_dagger.name = "JarlThrownDagger"
	_jarl.ice_fx.mount_arena_hazard(_jarl, _dagger)
	_dagger.wall_impaled.connect(_on_dagger_impaled, CONNECT_ONE_SHOT)
	_dagger.returned_to_hand.connect(_on_dagger_returned, CONNECT_ONE_SHOT)
	_dagger.launch(_jarl, _jarl.vfx, _jarl.ice_fx, d, origin, dir)


func _on_dagger_impaled(_pos: Vector3) -> void:
	if is_instance_valid(_jarl) and _jarl.vfx != null:
		var hand_socket := _jarl.vfx.get_right_hand_socket()
		if hand_socket != null:
			JarlSlashAftermath.spawn_conjure_halo(hand_socket, maxf(_jarl.phase1_data.dagger_wall_hold_time, 0.25))


func _on_dagger_returned() -> void:
	if _jarl == null or _jarl.is_dead():
		return
	var d := _jarl.phase1_data
	_phase = Phase.CATCH_RECOIL
	_recoil_left = d.stab_catch_recoil_duration
	_jarl.vfx.set_right_dagger_in_hand_visible(true)
	_jarl.vfx.set_weapon_glow_boost(2.8)
	var hand_pos := _jarl.vfx.get_right_hand_world_pos()
	var host := _jarl.get_parent() if _jarl.get_parent() != null else _jarl
	JarlSlashAftermath.spawn_anticipation_flare(host, hand_pos, 2.0, 0.22)
	JarlSlashAftermath.spawn_flash_light(host, hand_pos, 4.4, 7.0, 0.24)
	_jarl.ice_fx.spawn_shockwave_ring(hand_pos, 0.25, 1.8, 0.26)
	_anim.speed_scale = 1.6
