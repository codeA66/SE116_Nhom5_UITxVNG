class_name AshwingWingBolt
extends EnemyState
## Đòn Attack 3: lùi ra rìa sân đấu trước để tránh kẹp sát người chơi bằng cánh dài,
## kéo cánh phải về bọc gió trắng -> quét mạnh về trước tuốt gió bắn thành tia tốc độ cao nổ lớn khi chạm tường.

const CLIP: StringName = &"attack_3"
const PEEL_START_POS: float = 0.77
const BOLT_FIRE_POS: float = 1.05
const ANIM_END_TOL: float = 0.04

enum WingPhase { RETREAT, CHARGE, THRUST, RECOVER }

var _drake: AshwingDrake
var _anim: AnimationPlayer
var _phase: WingPhase = WingPhase.RETREAT
var _retreat_elapsed: float = 0.0
var _retreat_spot: Vector3 = Vector3.ZERO
var _bolt_fired: bool = false
var _clip_len: float = 2.73


func enter(_previous: StringName) -> void:
	_drake = enemy as AshwingDrake
	_anim = _drake.animation_player()
	_bolt_fired = false
	_retreat_elapsed = 0.0
	_clip_len = _anim.get_animation(CLIP).length if _anim.has_animation(CLIP) else 2.73
	_drake.wind_field.ensure_arena_bounds()

	var d := _drake.phase1_data
	var center := _drake.wind_field.arena_center
	var boss_flat := (_drake.global_position - center).slide(Vector3.UP)
	if boss_flat.length() >= d.wing_retreat_target_radius:
		_begin_charge()
		return

	var away_dir := boss_flat.normalized() if boss_flat.length_squared() > 0.1 else (
		(_drake.global_position - _drake.target.global_position).slide(Vector3.UP).normalized()
		if is_instance_valid(_drake.target) else -_drake.get_facing_direction()
	)
	if away_dir.is_zero_approx():
		away_dir = Vector3.BACK
	var target_r := minf(d.wing_retreat_target_radius, _drake.wind_field.effective_radius - 1.2)
	_retreat_spot = center + away_dir * target_r
	_phase = WingPhase.RETREAT
	_drake.play_anim(ANIM_WALK)


func exit() -> void:
	if _anim != null:
		_anim.speed_scale = 1.0
	if is_instance_valid(_drake):
		_drake.stop_sfx(&"wing_charge")
		_drake.restore_move_speed()
		if _drake.wind_field != null:
			_drake.wind_field.bolt_fx.hide_wing_shroud()


func physics_update(delta: float) -> void:
	if _drake == null or _drake.is_dead():
		return
	_drake.apply_gravity(delta)
	var d := _drake.phase1_data

	if _phase == WingPhase.RETREAT:
		_retreat_elapsed += delta
		_drake.movement.max_speed = d.wing_retreat_speed
		var to_spot := (_retreat_spot - _drake.global_position).slide(Vector3.UP)
		if to_spot.length() <= 0.85 or _retreat_elapsed >= d.wing_retreat_timeout:
			_begin_charge()
			return
		var move_dir := to_spot.normalized()
		_drake.face_direction(move_dir, delta)
		_drake.move_toward_direction(move_dir, delta)
		_drake.play_anim(ANIM_WALK)
		return

	_drake.velocity.x = 0.0
	_drake.velocity.z = 0.0
	var pos_t := _anim.current_animation_position if _anim.current_animation == CLIP else _clip_len
	var shoulder_r := _drake.get_bone_world_position(&"shoulder_R")
	var hand_r := _drake.get_bone_world_position(&"hand_R")
	var tip_r := _drake.get_bone_world_position(&"strut_d_02_R")

	match _phase:
		WingPhase.CHARGE:
			_anim.speed_scale = d.wing_charge_speed
			_drake.turn_toward_target(delta, 1.55)
			var alpha := smoothstep(0.08, 0.55, pos_t)
			_drake.wind_field.bolt_fx.update_wing_shroud(shoulder_r, hand_r, tip_r, 0.0, alpha)
			if pos_t >= PEEL_START_POS:
				_phase = WingPhase.THRUST
				_anim.speed_scale = d.wing_thrust_speed
		WingPhase.THRUST:
			_anim.speed_scale = d.wing_thrust_speed
			var peel := clampf((pos_t - PEEL_START_POS) / maxf(BOLT_FIRE_POS - PEEL_START_POS, 0.05), 0.0, 1.0)
			_drake.wind_field.bolt_fx.update_wing_shroud(shoulder_r, hand_r, tip_r, peel, 1.0)
			if not _bolt_fired and pos_t >= BOLT_FIRE_POS:
				_bolt_fired = true
				var launch_dir := _drake.get_facing_direction()
				if is_instance_valid(_drake.target):
					var to_p := (_drake.target.global_position - _drake.global_position).slide(Vector3.UP).normalized()
					if to_p.dot(launch_dir) > 0.35:
						launch_dir = to_p
				var launch_pos := _drake.global_position + launch_dir * 2.2 + Vector3.UP * 1.25
				_drake.wind_field.bolt_fx.fire_wing_bolt(launch_pos, launch_dir)
			if pos_t >= 1.32:
				_phase = WingPhase.RECOVER
				_drake.wind_field.bolt_fx.hide_wing_shroud()
				_anim.speed_scale = 1.0
		WingPhase.RECOVER:
			_anim.speed_scale = 1.0
			if _anim.current_animation != CLIP or pos_t >= _clip_len - ANIM_END_TOL:
				_drake.finish_phase1_move()


func _begin_charge() -> void:
	_drake.restore_move_speed()
	_drake.velocity.x = 0.0
	_drake.velocity.z = 0.0
	if is_instance_valid(_drake.target):
		var to_p := (_drake.target.global_position - _drake.global_position).slide(Vector3.UP).normalized()
		if to_p.length() > 0.05:
			_drake.face_instantly(to_p)
	_phase = WingPhase.CHARGE
	_drake.play_action(CLIP, 1.0, 0.12)
	_drake.animation_player().speed_scale = _drake.phase1_data.wing_charge_speed
	_drake.play_sfx(&"wing_charge")
