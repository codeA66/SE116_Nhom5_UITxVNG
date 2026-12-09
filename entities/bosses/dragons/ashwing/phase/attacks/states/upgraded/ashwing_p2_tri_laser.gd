class_name AshwingP2TriLaser
extends EnemyState
## Đòn Phase 2 P2-4: lùi rìa sân -> tụ lực 2 cánh -> bắn 1 tia laser gió nảy tường 3 lần theo vị trí Player -> chạm tường lần 3 tách 3 vệt gió.

const CLIP: StringName = &"attack_3"
const PEEL_START_POS: float = 0.77
const BOLT_FIRE_POS: float = 1.05
const ANIM_END_TOL: float = 0.04
const P2_DATA := preload("res://entities/bosses/dragons/ashwing/phase/attacks/ashwing_phase2_data.gd")
const P2_TRI_FX := preload("res://entities/bosses/dragons/ashwing/phase/attacks/fx/ashwing_p2_tri_laser_fx.gd")

enum TriPhase { RETREAT, CHARGE, THRUST, RECOVER }

var _drake: AshwingDrake
var _anim: AnimationPlayer
var _tri_fx: P2_TRI_FX
var _phase: TriPhase = TriPhase.RETREAT
var _retreat_elapsed: float = 0.0
var _retreat_spot: Vector3 = Vector3.ZERO
var _laser_fired: bool = false
var _clip_len: float = 2.73


func enter(_previous: StringName) -> void:
	_drake = enemy as AshwingDrake
	_anim = _drake.animation_player()
	_tri_fx = _drake.phase2_field.tri_laser if _drake.phase2_field != null else null
	_laser_fired = false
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
	_phase = TriPhase.RETREAT
	_drake.play_anim(ANIM_WALK)


func exit() -> void:
	if _anim != null:
		_anim.speed_scale = 1.0
	if is_instance_valid(_drake):
		_drake.stop_sfx(&"wing_charge")
		_drake.restore_move_speed()
	if _tri_fx != null:
		_tri_fx.hide_wing_shroud()


func physics_update(delta: float) -> void:
	if _drake == null or _drake.is_dead():
		return
	_drake.apply_gravity(delta)
	var d := _drake.phase1_data
	var p2: P2_DATA = _drake.phase2_data

	if _phase == TriPhase.RETREAT:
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

	match _phase:
		TriPhase.CHARGE:
			_anim.speed_scale = d.wing_charge_speed
			_drake.turn_toward_target(delta, 1.55)
			var alpha := smoothstep(0.08, 0.55, pos_t)
			_update_shrouds(0.0, alpha)
			if pos_t >= PEEL_START_POS:
				_phase = TriPhase.THRUST
				_anim.speed_scale = d.wing_thrust_speed
		TriPhase.THRUST:
			_anim.speed_scale = d.wing_thrust_speed
			var peel := clampf((pos_t - PEEL_START_POS) / maxf(BOLT_FIRE_POS - PEEL_START_POS, 0.05), 0.0, 1.0)
			_update_shrouds(peel, 1.0)
			if not _laser_fired and pos_t >= BOLT_FIRE_POS:
				_laser_fired = true
				var launch_dir := _resolve_launch_dir()
				var launch_pos := _drake.global_position + launch_dir * 2.1 + Vector3.UP * 1.15
				if _tri_fx != null:
					_tri_fx.fire_bouncing_laser(launch_pos, launch_dir, p2)
			if pos_t >= 1.32:
				_phase = TriPhase.RECOVER
				_anim.speed_scale = 1.0
				if _tri_fx != null:
					_tri_fx.hide_wing_shroud()
		TriPhase.RECOVER:
			_anim.speed_scale = 1.0
			if _anim.current_animation != CLIP or pos_t >= _clip_len - ANIM_END_TOL:
				_drake.finish_phase2_move()


func _begin_charge() -> void:
	_drake.restore_move_speed()
	_drake.velocity.x = 0.0
	_drake.velocity.z = 0.0
	if is_instance_valid(_drake.target):
		var to_p := (_drake.target.global_position - _drake.global_position).slide(Vector3.UP).normalized()
		if to_p.length() > 0.05:
			_drake.face_instantly(to_p)
	_phase = TriPhase.CHARGE
	_drake.play_action(CLIP, 1.0, 0.12)
	_drake.animation_player().speed_scale = _drake.phase1_data.wing_charge_speed
	_drake.play_sfx(&"wing_charge")


func _resolve_launch_dir() -> Vector3:
	var launch_dir := _drake.get_facing_direction()
	if is_instance_valid(_drake.target):
		var to_p := (_drake.target.global_position - _drake.global_position).slide(Vector3.UP).normalized()
		if to_p.dot(launch_dir) > 0.35:
			launch_dir = to_p
	return launch_dir


func _update_shrouds(peel: float, alpha: float) -> void:
	if _tri_fx == null:
		return
	var sh_l := _drake.get_bone_world_position(&"shoulder_L")
	var hand_l := _drake.get_bone_world_position(&"hand_L")
	var tip_l := _drake.get_bone_world_position(&"strut_d_02_L")
	var sh_r := _drake.get_bone_world_position(&"shoulder_R")
	var hand_r := _drake.get_bone_world_position(&"hand_R")
	var tip_r := _drake.get_bone_world_position(&"strut_d_02_R")
	_tri_fx.update_dual_wing_shroud(sh_l, hand_l, tip_l, sh_r, hand_r, tip_r, peel, alpha)
