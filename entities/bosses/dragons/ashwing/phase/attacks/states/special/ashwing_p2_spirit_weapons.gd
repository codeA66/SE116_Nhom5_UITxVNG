class_name AshwingP2SpiritWeapons
extends EnemyState
## Ashwing phà sương từ ngoài lan can Bắc, chờ bốn thần khí đánh hết các đợt rồi đáp lại sân.

const CLIP_TAKEOFF: StringName = &"takeoff"
const CLIP_FLY: StringName = &"fly"
const CLIP_BREATH: StringName = &"attack_5"
const CLIP_LANDING: StringName = &"landing"
## Chênh lệch độ cao xương root tại cuối takeoff / đầu landing (6.75m) so với fly(0) (-0.175m) để nối clip không bị giựt.
const TAKEOFF_FLY_HEIGHT_OFFSET: float = 6.925
const P2_DATA := preload("res://entities/bosses/dragons/ashwing/phase/attacks/ashwing_phase2_data.gd")
const P2_SPIRIT_FX := preload("res://entities/bosses/dragons/ashwing/phase/attacks/fx/spirit/ashwing_p2_spirit_fx.gd")

enum Phase { TAKEOFF, FLY_OUT, TURN_TO_ARENA, EXHALE_MIST, HOVER_WATCH, FLY_RETURN, LANDING }

var _drake: AshwingDrake
var _anim: AnimationPlayer
var _spirit: P2_SPIRIT_FX
var _phase: Phase = Phase.TAKEOFF
var _age: float = 0.0
var _start_pos: Vector3 = Vector3.ZERO
var _north_pos: Vector3 = Vector3.ZERO
var _return_pos: Vector3 = Vector3.ZERO
var _fly_out_dir: Vector3 = Vector3.FORWARD
var _fly_return_dir: Vector3 = Vector3.BACK
var _breath_triggered: bool = false
var _takeoff_len: float = 2.40
var _breath_len: float = 3.87
var _landing_len: float = 3.20
var _fly_start_y: float = 0.0
var _land_handoff_y: float = 0.0
var _saved_floor_snap: float = 0.25


func enter(_previous: StringName) -> void:
	_drake = enemy as AshwingDrake
	_anim = _drake.animation_player()
	_spirit = _drake.phase2_field.spirit if _drake.phase2_field != null else null
	_age = 0.0
	_breath_triggered = false
	_saved_floor_snap = _drake.floor_snap_length
	_drake.floor_snap_length = 0.0
	_drake.velocity = Vector3.ZERO
	_drake.set_airborne(true)
	_drake.wind_field.ensure_arena_bounds()

	var p2: P2_DATA = _drake.phase2_data
	var c := _drake.wind_field.arena_center
	_start_pos = _drake.global_position
	_north_pos = Vector3(c.x, c.y, c.z - (_drake.wind_field.wall_radius + p2.p2_spirit_north_offset))
	_return_pos = Vector3(c.x, c.y, c.z - 5.0)
	var out_flat := (_north_pos - _start_pos).slide(Vector3.UP)
	_fly_out_dir = out_flat.normalized() if out_flat.length_squared() > 0.01 else Vector3.FORWARD
	var back_flat := (_return_pos - _north_pos).slide(Vector3.UP)
	_fly_return_dir = back_flat.normalized() if back_flat.length_squared() > 0.01 else Vector3.BACK

	_takeoff_len = _anim.get_animation(CLIP_TAKEOFF).length if _anim.has_animation(CLIP_TAKEOFF) else 2.40
	_breath_len = _anim.get_animation(CLIP_BREATH).length if _anim.has_animation(CLIP_BREATH) else 3.87
	_landing_len = _anim.get_animation(CLIP_LANDING).length if _anim.has_animation(CLIP_LANDING) else 3.20

	_phase = Phase.TAKEOFF
	_drake.play_action(CLIP_TAKEOFF, 1.0, 0.10)
	_drake.play_sfx(&"wing_gust")


func exit() -> void:
	if is_instance_valid(_spirit) and _spirit.is_busy():
		_spirit.clear()
	if _anim != null:
		_anim.speed_scale = 1.0
	if is_instance_valid(_drake):
		_drake.floor_snap_length = _saved_floor_snap
		_drake.model.position.y = 0.0
		_drake.set_airborne(false)
		if _drake.wind_field != null and not _drake.is_dead():
			var d := _drake.global_position.distance_to(_drake.wind_field.arena_center)
			if d > _drake.wind_field.wall_radius - 1.2:
				_drake.global_position = _drake.wind_field.clamp_to_arena(_drake.global_position, 1.4)


func physics_update(delta: float) -> void:
	if _drake == null or _drake.is_dead():
		return
	_drake.velocity = Vector3.ZERO
	_age += delta
	var p2: P2_DATA = _drake.phase2_data
	var pos_t := _anim.current_animation_position

	match _phase:
		Phase.TAKEOFF:
			_drake.face_direction(_fly_out_dir, delta * 2.2)
			var u_takeoff := clampf(pos_t / maxf(_takeoff_len, 0.1), 0.0, 1.0)
			# Bù mượt chênh lệch clip để kết thúc takeoff rồng nằm đúng hover_height và nối sang fly không bị hẫng.
			_drake.model.position.y = smoothstep(0.22, 1.0, u_takeoff) * (p2.p2_spirit_hover_height - TAKEOFF_FLY_HEIGHT_OFFSET)
			if _anim.current_animation != CLIP_TAKEOFF or pos_t >= _takeoff_len - 0.12:
				var prev_pelvis_y := _drake.get_bone_world_position(&"pelvis").y
				_drake.model.position.y = p2.p2_spirit_hover_height
				_anim.play(CLIP_FLY, 0.0)
				_anim.advance(0.0)
				var fly_pelvis_y := _drake.get_bone_world_position(&"pelvis").y
				_fly_start_y = _drake.model.position.y + (prev_pelvis_y - fly_pelvis_y)
				_drake.model.position.y = _fly_start_y
				_drake.model.reset_physics_interpolation()
				_phase = Phase.FLY_OUT
				_age = 0.0
				_start_pos = _drake.global_position
				var out_d := (_north_pos - _start_pos).slide(Vector3.UP)
				_fly_out_dir = out_d.normalized() if out_d.length_squared() > 0.01 else Vector3.FORWARD
		Phase.FLY_OUT:
			var dur := maxf(p2.p2_spirit_fly_duration, 0.15)
			var u := clampf(_age / dur, 0.0, 1.0)
			var ease_u := u * u * (3.0 - 2.0 * u)
			_drake.global_position = _start_pos.lerp(_north_pos, ease_u)
			_drake.model.position.y = lerpf(_fly_start_y, p2.p2_spirit_hover_height, smoothstep(0.0, 0.35, u))
			_drake.face_direction(_fly_out_dir, delta * 2.6)
			if u >= 1.0:
				_phase = Phase.TURN_TO_ARENA
				_age = 0.0
		Phase.TURN_TO_ARENA:
			_drake.global_position = _north_pos
			_drake.model.position.y = p2.p2_spirit_hover_height
			_drake.face_direction(Vector3.BACK, delta * 2.4)
			var facing := _drake.get_facing_direction().slide(Vector3.UP).normalized()
			if facing.dot(Vector3.BACK) >= 0.985 or _age >= 0.65:
				_drake.face_instantly(Vector3.BACK)
				_phase = Phase.EXHALE_MIST
				_age = 0.0
				_drake.play_action(CLIP_BREATH, 1.0, 0.10)
		Phase.EXHALE_MIST:
			_drake.face_instantly(Vector3.BACK)
			_drake.model.position.y = p2.p2_spirit_hover_height
			if not _breath_triggered and _age >= minf(1.05, _breath_len * 0.4):
				_breath_triggered = true
				_drake.play_sfx(&"p2_mist_exhale")
				if _spirit != null:
					_spirit.begin_mist_and_sequence(p2)
			if _anim.current_animation != CLIP_BREATH or pos_t >= _breath_len - 0.06:
				_phase = Phase.HOVER_WATCH
				_age = 0.0
				_drake.play_anim(CLIP_FLY)
		Phase.HOVER_WATCH:
			_drake.face_instantly(Vector3.BACK)
			_drake.model.position.y = p2.p2_spirit_hover_height + 0.25 * sin(_age * 2.8)
			if _spirit == null or not _spirit.is_busy():
				_phase = Phase.FLY_RETURN
				_age = 0.0
				_start_pos = _drake.global_position
				var ret_d := (_return_pos - _start_pos).slide(Vector3.UP)
				_fly_return_dir = ret_d.normalized() if ret_d.length_squared() > 0.01 else Vector3.BACK
				_drake.play_anim(CLIP_FLY)
		Phase.FLY_RETURN:
			var dur := maxf(p2.p2_spirit_fly_duration, 0.15)
			var u := clampf(_age / dur, 0.0, 1.0)
			var ease_u := u * u * (3.0 - 2.0 * u)
			_drake.global_position = _start_pos.lerp(_return_pos, ease_u)
			_drake.model.position.y = p2.p2_spirit_hover_height
			_drake.face_direction(_fly_return_dir, delta * 2.4)
			if u >= 1.0:
				var prev_pelvis_y := _drake.get_bone_world_position(&"pelvis").y
				_drake.model.position.y = 0.0
				_anim.speed_scale = 1.35
				_anim.play(CLIP_LANDING, 0.0)
				_anim.advance(0.0)
				var land_pelvis_y := _drake.get_bone_world_position(&"pelvis").y
				_land_handoff_y = prev_pelvis_y - land_pelvis_y
				_drake.model.position.y = _land_handoff_y
				_drake.model.reset_physics_interpolation()
				_phase = Phase.LANDING
				_age = 0.0
				_drake.play_sfx(&"wing_flap")
		Phase.LANDING:
			var u_land := smoothstep(0.0, 0.85, clampf(pos_t / maxf(_landing_len, 0.1), 0.0, 1.0))
			_drake.model.position.y = lerpf(_land_handoff_y, 0.0, u_land)
			if _anim.current_animation != CLIP_LANDING or pos_t >= _landing_len - 0.08:
				_drake.model.position.y = 0.0
				_drake.floor_snap_length = _saved_floor_snap
				_drake.set_airborne(false)
				_drake.play_anim(&"Idle")
				_drake.finish_phase2_move()
