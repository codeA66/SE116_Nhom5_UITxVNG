class_name AshwingP2Death
extends EnemyState
## Trạng thái chết thật Phase 2 của Rồng Ashwing:
## Gầm animation roar -> đứng im đúng frame đỉnh gầm -> hóa đá từ dưới chân lên toàn thân -> thành tượng đá có collision với vài vệt cyclone ngẫu nhiên.

const CLIP_ROAR: StringName = &"roar"
const P2_DATA := preload("res://entities/bosses/dragons/ashwing/phase/attacks/ashwing_phase2_data.gd")

enum Stage { ROAR_TO_PEAK, PETRIFYING, HOLD_STATUE, CAMERA_RETURN, SETTLED }

var _drake: AshwingDrake
var _anim: AnimationPlayer
var _roar_vfx: AshwingRoarWaveVfx
var _cut_cam: Camera3D
var _player: Player
var _player_cam: Camera3D

var _stage: Stage = Stage.ROAR_TO_PEAK
var _timer: float = 0.0
var _freeze_time: float = 1.00
var _roar_wave_fired: bool = false
var _base_y: float = 0.0
var _top_y: float = 7.0
var _cam_active: bool = false
var _cam_start_xf: Transform3D
var _cam_zoom_xf: Transform3D
var _cam_start_fov: float = 40.0
var _cam_zoom_fov: float = 34.0


func _ready() -> void:
	super()
	_drake = enemy as AshwingDrake
	if _drake == null:
		return
	_roar_vfx = AshwingRoarWaveVfx.new()
	_roar_vfx.name = &"P2DeathRoarVfx"
	add_child(_roar_vfx)

	_cut_cam = Camera3D.new()
	_cut_cam.name = &"P2DeathCamera"
	_cut_cam.top_level = true
	_cut_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_cut_cam.far = 160.0
	add_child(_cut_cam)


func enter(_previous: StringName) -> void:
	_drake = enemy as AshwingDrake
	_anim = _drake.animation_player()
	var p2: P2_DATA = _drake.phase2_data
	_freeze_time = p2.p2_death_roar_freeze_time if p2 != null else 1.00
	if _anim != null and _anim.has_animation(CLIP_ROAR):
		_freeze_time = minf(_freeze_time, maxf(_anim.get_animation(CLIP_ROAR).length - 0.05, 0.25))

	_stage = Stage.ROAR_TO_PEAK
	_timer = 0.0
	_roar_wave_fired = false
	_drake.cancel_phase1_attacks(true)
	if _drake.wing_gust != null:
		_drake.wing_gust.stop()
	_drake.set_airborne(false)
	_drake.model.position = Vector3.ZERO
	_drake.model.scale = Vector3.ONE
	_drake.model.visible = true
	_drake._set_overlay(null)
	_drake.velocity = Vector3.ZERO
	_drake.external_forces_enabled = false
	if _drake.hitbox != null:
		_drake.hitbox.cancel()
	if _drake.hurtbox != null:
		_drake.hurtbox.invulnerable = true
		_drake.hurtbox.set_deferred(&"monitorable", false)
	if _drake.wind_field != null:
		_drake.wind_field.ensure_arena_bounds()
		_drake.global_position = _drake.wind_field.clamp_to_arena(_drake.global_position, 1.4)

	if _drake.cyclone_surge != null:
		if not _drake.is_phase_two():
			_drake.cyclone_surge.activate_instant_phase_two()
		else:
			_drake.cyclone_surge.clear_petrification()
	_drake.stop_boss_music()

	if _anim != null and _anim.has_animation(CLIP_ROAR):
		_anim.speed_scale = 1.0
		_anim.play(CLIP_ROAR, 0.12)
	_start_zoom_camera()


func exit() -> void:
	_release_camera()
	if is_instance_valid(_drake):
		_drake.stop_sfx(&"p2_petrify_statue")
	if _roar_vfx != null:
		_roar_vfx.stop()
	if _anim != null:
		_anim.speed_scale = 1.0


func physics_update(delta: float) -> void:
	if _drake == null or _stage == Stage.SETTLED:
		return
	_drake.apply_gravity(delta)
	_drake.velocity.x = 0.0
	_drake.velocity.z = 0.0

	var p2: P2_DATA = _drake.phase2_data
	_timer += delta

	match _stage:
		Stage.ROAR_TO_PEAK:
			if not _roar_wave_fired and _timer >= minf(0.48, _freeze_time * 0.55):
				_roar_wave_fired = true
				_drake.play_sfx(&"dragon_roar")
				var head_pos := _drake.get_bone_world_position(&"head")
				if _roar_vfx != null:
					_roar_vfx.play_at(head_pos, _drake.global_position)
				ScreenShake.add_trauma(0.42)
			if _cam_active:
				var cam_u := smoothstep(0.0, 1.0, clampf(_timer / maxf(_freeze_time, 0.2), 0.0, 1.0))
				_cut_cam.global_transform = _cam_start_xf.interpolate_with(_cam_zoom_xf, cam_u)
				_cut_cam.fov = lerpf(_cam_start_fov, _cam_zoom_fov, cam_u)
			if _timer >= _freeze_time:
				_freeze_on_roar_frame()
				_stage = Stage.PETRIFYING
				_timer = 0.0
		Stage.PETRIFYING:
			var dur := p2.p2_death_petrify_duration if p2 != null else 2.6
			var u := clampf(_timer / maxf(dur, 0.2), 0.0, 1.0)
			if _drake.cyclone_surge != null:
				_drake.cyclone_surge.apply_petrification(_base_y, _top_y, u)
			if _cam_active:
				_cut_cam.global_transform = _cam_zoom_xf
				_cut_cam.fov = _cam_zoom_fov
			if u >= 1.0:
				_stage = Stage.HOLD_STATUE
				_timer = 0.0
		Stage.HOLD_STATUE:
			var hold_dur := p2.p2_death_camera_hold if p2 != null else 0.85
			if _timer >= hold_dur:
				if _cam_active:
					_stage = Stage.CAMERA_RETURN
					_timer = 0.0
				else:
					_finish_statue()
		Stage.CAMERA_RETURN:
			var ret_dur := p2.p2_death_camera_return if p2 != null else 0.75
			var u := smoothstep(0.0, 1.0, clampf(_timer / maxf(ret_dur, 0.1), 0.0, 1.0))
			if is_instance_valid(_player_cam):
				_cut_cam.global_transform = _cam_zoom_xf.interpolate_with(_player_cam.global_transform, u)
				_cut_cam.fov = lerpf(_cam_zoom_fov, _player_cam.fov, u)
			if u >= 1.0:
				_finish_statue()


func _freeze_on_roar_frame() -> void:
	_drake.stop_sfx(&"dragon_roar")
	_drake.play_sfx(&"p2_petrify_statue")
	if _anim != null and _anim.has_animation(CLIP_ROAR):
		_anim.play(CLIP_ROAR, 0.0)
		_anim.seek(_freeze_time, true)
		_anim.pause()
	var foot_l := _drake.get_bone_world_position(&"foot_L").y
	var foot_r := _drake.get_bone_world_position(&"foot_R").y
	var head_y := _drake.get_bone_world_position(&"head").y
	var tail_y := _drake.get_bone_world_position(&"tail_10").y
	_base_y = minf(_drake.global_position.y, minf(foot_l, foot_r)) - 0.15
	_top_y = maxf(head_y, tail_y) + 1.45
	if _drake.body_colliders != null:
		_drake.body_colliders.enter_statue_mode()
	if _drake.cyclone_surge != null:
		_drake.cyclone_surge.apply_petrification(_base_y, _top_y, 0.0)


func _finish_statue() -> void:
	_stage = Stage.SETTLED
	_release_camera()
	if _anim != null and _anim.has_animation(CLIP_ROAR):
		_anim.seek(_freeze_time, true)
		_anim.pause()
	if _drake.cyclone_surge != null:
		_drake.cyclone_surge.apply_petrification(_base_y, _top_y, 1.0)
	_drake.mark_petrified_complete()


func _start_zoom_camera() -> void:
	if _cut_cam == null or not is_inside_tree():
		return
	var current_cam := get_viewport().get_camera_3d()
	var viewer := _drake.target as Player
	if viewer == null:
		viewer = get_tree().get_first_node_in_group(&"player") as Player
	if current_cam == null or not is_instance_valid(viewer):
		_cam_active = false
		return
	_player = viewer
	_player_cam = current_cam
	_player.set_controls_enabled(false)
	var p2: P2_DATA = _drake.phase2_data
	var dist := p2.p2_death_camera_distance if p2 != null else 13.8
	var side := p2.p2_death_camera_side if p2 != null else 6.0
	var height := p2.p2_death_camera_height if p2 != null else 5.6
	var fov_drop := p2.p2_death_camera_fov_drop if p2 != null else 2.0
	var fwd := _drake.get_facing_direction().slide(Vector3.UP)
	fwd = fwd.normalized() if fwd.length_squared() > 0.01 else Vector3.BACK
	var right := Vector3.UP.cross(fwd).normalized()
	var focus := _drake.global_position + Vector3.UP * 2.85
	var desired_offset := fwd * dist + right * side + Vector3.UP * height
	var safe_offset := CutsceneCameraWallGuard.resolve_clear_shot_offset(
		_drake.get_world_3d(),
		_drake.global_position,
		desired_offset,
		2.85,
		0.0,
		CutsceneCameraWallGuard.collect_exclude_rids(_drake),
		3.5,
		0.75
	)
	var eye := _drake.global_position + safe_offset
	_cam_start_xf = _player_cam.global_transform
	_cam_start_fov = _player_cam.fov
	_cam_zoom_xf = Transform3D(Basis.IDENTITY, eye).looking_at(focus, Vector3.UP)
	_cam_zoom_fov = clampf(_cam_start_fov - fov_drop, 34.0, 48.0)
	_cut_cam.global_transform = _cam_start_xf
	_cut_cam.fov = _cam_start_fov
	_cut_cam.make_current()
	_cam_active = true


func _release_camera() -> void:
	if not _cam_active:
		return
	_cam_active = false
	if is_instance_valid(_player_cam):
		_player_cam.make_current()
	if is_instance_valid(_player):
		_player.set_controls_enabled(true)
	_player = null
	_player_cam = null
