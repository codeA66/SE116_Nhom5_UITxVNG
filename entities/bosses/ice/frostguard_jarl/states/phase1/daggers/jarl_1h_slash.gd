class_name Jarl1HSlash
extends EnemyState
## Đòn 1H_slash: gồng chậm kết tinh dao găm 1 tay -> chém phóng arc băng ngang để lại vệt khe băng tới tường ->
## dao vỡ tan và gấu vào 2s nghỉ ngay, còn vệt sàn tự chờ 0.5s chạm tường rồi trồi đồng loạt băng nhọn.

const CLIP := &"CombatMelee/Melee_1H_Slash"

enum Phase { WINDUP, STRIKE }

var _jarl: FrostguardJarl
var _anim: AnimationPlayer
var _phase: Phase = Phase.WINDUP
var _clip_len: float = 1.56


func enter(_previous: StringName) -> void:
	_jarl = enemy as FrostguardJarl
	_anim = _jarl.animation_player()
	_phase = Phase.WINDUP
	_jarl.velocity = Vector3.ZERO
	_jarl.face_target_instantly()

	var d := _jarl.phase1_data
	_clip_len = _anim.get_animation(CLIP).length if _anim.has_animation(CLIP) else 1.56
	_jarl.play_action(CLIP, 1.0, 0.08)
	_anim.speed_scale = d.slash_windup_speed
	_jarl.vfx.begin_conjure(FrostguardJarlVfx.WeaponMode.ICE_DAGGER_1H, d.conjure_duration, _jarl.ice_fx, d.shatter_shard_count)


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
			_jarl.turn_toward_target(delta, d.turn_speed * 0.75)
			_anim.speed_scale = d.slash_windup_speed
			# Đẩy nhẹ ánh sáng tụ năng lượng dọc lưỡi dao ngay trước khoảnh khắc vung chém.
			var charge_t := clampf((pos_t - d.slash_release_time * 0.55) / maxf(d.slash_release_time * 0.45, 0.05), 0.0, 1.0)
			_jarl.vfx.set_weapon_glow_boost(charge_t * 2.2)
			if pos_t >= d.slash_release_time:
				_launch_slash()
		Phase.STRIKE:
			_anim.speed_scale = d.slash_strike_speed
			var left_t := _clip_len - pos_t
			if left_t <= 0.16:
				_jarl.vfx.set_weapon_crack(clampf(1.0 - left_t / 0.16, 0.0, 1.0), 0.0)
			if _anim.current_animation != CLIP or pos_t >= _clip_len - 0.04:
				_jarl.vfx.shatter_weapon(_jarl.ice_fx, d.shatter_shard_count, d.shatter_spread_speed)
				_jarl.finish_phase1_move()


func _launch_slash() -> void:
	_phase = Phase.STRIKE
	var d := _jarl.phase1_data
	_anim.speed_scale = d.slash_strike_speed
	_jarl.vfx.set_weapon_glow_boost(0.4)
	_jarl.play_sfx(&"slash_1h_wave", 0.0, 0.0, 0.0, true)
	_jarl.ice_fx.spawn_swing_smear(_jarl, 0.24, 3.25, 2.45)
	var dir := _jarl.get_facing_direction()
	var origin := _jarl.global_position + dir * 1.4
	var rift := JarlSlashRift.new()
	rift.name = "JarlSlashRift"
	_jarl.ice_fx.mount_arena_hazard(_jarl, rift)
	rift.launch(_jarl, _jarl.ice_fx, d, origin, dir)
