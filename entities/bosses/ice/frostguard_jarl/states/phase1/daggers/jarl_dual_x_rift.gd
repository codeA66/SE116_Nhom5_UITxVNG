class_name JarlDualXRift
extends EnemyState
## Đòn song dao rạch vết nứt không gian chữ X (BearActions/Claw_Windup):
## gấu kết tinh 2 dao găm băng ở 2 tay -> đưa bắt chéo lên cao tụ sáng -> rạch bung chữ X mở JarlXRift lơ lửng độc lập
## -> vỡ tan song dao và lập tức quay lại chiến đấu tự do trong lúc vết nứt tự bắn 5s, xoay 360 độ rồi lao nổ vào tường.

const CLIP := &"BearActions/Claw_Windup"

enum Phase { WINDUP, FOLLOW_THROUGH }

var _jarl: FrostguardJarl
var _anim: AnimationPlayer
var _phase: Phase = Phase.WINDUP
var _clip_len: float = 1.5333
var _cross_glint_spawned: bool = false


func enter(_previous: StringName) -> void:
	_jarl = enemy as FrostguardJarl
	_anim = _jarl.animation_player()
	_phase = Phase.WINDUP
	_cross_glint_spawned = false
	_jarl.velocity = Vector3.ZERO
	_jarl.face_target_instantly()

	var d := _jarl.phase1_data
	_clip_len = _anim.get_animation(CLIP).length if _anim.has_animation(CLIP) else 1.5333
	_jarl.play_action(CLIP, 1.0, 0.08)
	_anim.speed_scale = maxf(d.xr_windup_speed, 0.15)
	_jarl.vfx.begin_conjure(FrostguardJarlVfx.WeaponMode.ICE_DUAL_DAGGERS, d.conjure_duration, _jarl.ice_fx, d.shatter_shard_count)


func exit() -> void:
	if _anim != null:
		_anim.speed_scale = 1.0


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
			_jarl.turn_toward_target(delta, d.turn_speed * 0.85)
			_anim.speed_scale = maxf(d.xr_windup_speed, 0.15)
			var rel_t := clampf(d.xr_release_time, 0.2, _clip_len - 0.12)
			var charge_t := clampf((pos_t - rel_t * 0.45) / maxf(rel_t * 0.55, 0.05), 0.0, 1.0)
			_jarl.vfx.set_weapon_glow_boost(charge_t * 2.65)
			# Chớp sao băng ngay điểm 2 lưỡi dao bắt chéo trước ngực báo hiệu sắp rạch xé không gian.
			if not _cross_glint_spawned and pos_t >= rel_t * 0.82:
				_cross_glint_spawned = true
				var mid_hand := (_jarl.vfx.get_right_hand_world_pos() + _jarl.vfx.get_left_hand_world_pos()) * 0.5
				var host: Node = _jarl.get_parent() if _jarl.get_parent() != null else _jarl
				JarlSlashAftermath.spawn_anticipation_flare(host, mid_hand, 1.85, 0.22)
			if pos_t >= rel_t:
				_rip_open_x_rift()
		Phase.FOLLOW_THROUGH:
			_anim.speed_scale = maxf(d.xr_strike_speed, 0.35)
			var left_t := _clip_len - pos_t
			if left_t <= 0.18:
				_jarl.vfx.set_weapon_crack(clampf(1.0 - left_t / 0.18, 0.0, 1.0), 0.0)
			if _anim.current_animation != CLIP or pos_t >= _clip_len - 0.04:
				_jarl.vfx.shatter_weapon(_jarl.ice_fx, d.shatter_shard_count, d.shatter_spread_speed)
				_jarl.finish_phase1_move()


func _rip_open_x_rift() -> void:
	_phase = Phase.FOLLOW_THROUGH
	var d := _jarl.phase1_data
	_anim.speed_scale = maxf(d.xr_strike_speed, 0.35)
	_jarl.vfx.set_weapon_glow_boost(0.6)

	var dir := _jarl.get_facing_direction()
	var spawn_pos := _jarl.global_position + dir * maxf(d.xr_spawn_forward_offset, 1.0) + Vector3.UP * maxf(d.xr_hover_height, 0.9)
	_jarl.play_sfx_at(&"dual_x_slash", spawn_pos, 0.0, 0.0, 0.0, true)
	_jarl.ice_fx.spawn_x_rift(_jarl, d, spawn_pos, dir)
