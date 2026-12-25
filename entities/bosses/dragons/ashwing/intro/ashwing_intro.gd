class_name AshwingIntro
extends Node3D
## Đạo diễn màn xuất hiện cinematic của Rồng Ashwing:
## ngửa camera nhìn từ sau đầu Player lên rồng trên cao -> trượt lên & chúc xuống theo rồng hạ vào tâm -> gầm sóng âm + rung nhẹ -> trả camera.

signal finished

const MOVE_ID := &"introduction"
const MOVE_TITLE := "Mở màn · Camera"
## Độ cao thêm của fly(0) sang landing(0) để nối chuyển clip trên không không bị giật cao độ.
const FLY_TO_LANDING_HEIGHT_OFFSET: float = 6.93
const SHAKE_OFFSETS: Array[float] = [0.0, 0.18, 0.36, 0.54, 0.72, 0.90]

enum Phase {
	IDLE,
	LOOK_UP,
	DESCEND,
	PRE_ROAR_PAUSE,
	ROAR,
	POST_ROAR_PAUSE,
	RETURN,
}

var _boss: AshwingDrake
var _data: AshwingIntroData
var _animator: AnimationPlayer
var _player: Player
var _player_camera: Camera3D
var _camera: Camera3D
var _shake: CameraShake
var _letterbox_layer: CanvasLayer
var _bar_top: ColorRect
var _bar_bottom: ColorRect
var _roar_vfx: AshwingRoarWaveVfx

var _phase: Phase = Phase.IDLE
var _phase_time: float = 0.0
var _descent_len: float = 3.76
var _handoff_active: bool = false
var _handoff_offset_y: float = 0.0
var _dir_to_boss: Vector3 = Vector3.FORWARD
var _start_cam_xform: Transform3D
var _start_cam_fov: float = 38.0
var _lookup_xform: Transform3D
var _headon_xform: Transform3D
var _roar_end_xform: Transform3D
var _roar_end_fov: float = 42.0
var _roar_wave_fired: bool = false
var _shake_fired_count: int = 0
var _saved_anim_callback_mode: int = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS


func setup(owner_boss: AshwingDrake, intro_data: AshwingIntroData) -> void:
	_boss = owner_boss
	_data = intro_data if intro_data != null else AshwingIntroData.new()
	_animator = owner_boss.get_node_or_null("AnimationPlayer") as AnimationPlayer

	_camera = Camera3D.new()
	_camera.name = &"CutCamera"
	_camera.top_level = true
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_camera.far = 160.0
	add_child(_camera)

	_shake = CameraShake.new()
	_shake.name = &"CameraShake"
	_shake.camera = _camera
	_shake.max_offset = 0.32
	# Giữ roll = 0 để không đụng với hướng camera cập nhật bằng looking_at().
	_shake.max_roll_degrees = 0.0
	_camera.add_child(_shake)

	_roar_vfx = AshwingRoarWaveVfx.new()
	_roar_vfx.name = &"RoarWaveVfx"
	add_child(_roar_vfx)

	_build_letterbox()
	set_process(false)


func is_playing_intro() -> bool:
	return _phase != Phase.IDLE


func play_for(viewer: Player) -> void:
	if _boss == null or _animator == null or viewer == null or _phase != Phase.IDLE:
		return
	var current_cam: Camera3D = get_viewport().get_camera_3d()
	if current_cam == null:
		return

	_player = viewer
	_player_camera = current_cam
	_player.set_controls_enabled(false)
	_set_hud_visible(false)

	var flat := Vector3(_player.global_position.x - _boss.global_position.x, 0.0, _player.global_position.z - _boss.global_position.z)
	if flat.length() < 0.05:
		flat = _boss.get_facing_direction()
	flat = flat.normalized()
	_boss.face_instantly(flat)
	_dir_to_boss = -flat

	var viewer_pos: Vector3 = _player.global_position
	var boss_pos: Vector3 = _boss.global_position
	var lookup_eye: Vector3 = viewer_pos - _dir_to_boss * _data.lookup_cam_back + Vector3.UP * _data.lookup_cam_height
	var lookup_target: Vector3 = boss_pos + Vector3.UP * _data.lookup_target_height
	_lookup_xform = Transform3D(Basis.IDENTITY, lookup_eye).looking_at(lookup_target, Vector3.UP)

	var headon_eye: Vector3 = boss_pos - _dir_to_boss * _data.headon_cam_distance + Vector3.UP * _data.headon_cam_height
	var headon_target: Vector3 = boss_pos + Vector3.UP * _data.headon_look_height
	_headon_xform = Transform3D(Basis.IDENTITY, headon_eye).looking_at(headon_target, Vector3.UP)

	_start_cam_xform = _player_camera.global_transform
	_start_cam_fov = _player_camera.fov
	_camera.global_transform = _start_cam_xform
	_camera.fov = _start_cam_fov
	_camera.make_current()

	# Tắt physics interpolation trên model và đồng bộ AnimationPlayer về IDLE suốt intro để không bị giựt 1 frame khi đổi clip ở độ cao lớn.
	_saved_anim_callback_mode = _animator.callback_mode_process
	_animator.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
	_boss.model.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

	_boss.model.position.y = FLY_TO_LANDING_HEIGHT_OFFSET + _data.extra_sky_height
	if _animator.has_animation(&"fly"):
		var fly_len: float = maxf(_animator.get_animation(&"fly").length, 0.1)
		var cycles: float = maxf(1.0, round(_data.look_up_duration / fly_len))
		_animator.speed_scale = (cycles * fly_len) / maxf(_data.look_up_duration, 0.1)
		_animator.play(&"fly", 0.0)
		_animator.advance(0.0)
	_boss.model.reset_physics_interpolation()
	_handoff_active = false
	_handoff_offset_y = 0.0
	_roar_wave_fired = false
	_shake_fired_count = 0
	_phase = Phase.LOOK_UP
	_phase_time = 0.0
	set_process(true)


func cancel_playback() -> void:
	BossTitleOverlay.dismiss_active(self)
	if _phase == Phase.IDLE:
		return
	_phase = Phase.IDLE
	_handoff_active = false
	set_process(false)
	_set_letterbox(0.0)
	if _roar_vfx != null:
		_roar_vfx.stop()
	if _animator != null:
		_animator.speed_scale = 1.0
		_animator.callback_mode_process = _saved_anim_callback_mode as AnimationMixer.AnimationCallbackModeProcess
	if is_instance_valid(_boss):
		_boss.stop_sfx(&"dragon_roar")
		_boss.model.position.y = 0.0
		_boss.model.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
		_boss.model.reset_physics_interpolation()
	if is_instance_valid(_player_camera):
		_player_camera.make_current()
	if is_instance_valid(_player):
		_player.set_controls_enabled(true)
		_set_hud_visible(true)
	_player = null
	_player_camera = null


func _process(delta: float) -> void:
	if _phase == Phase.IDLE or not is_instance_valid(_boss):
		cancel_playback()
		return
	_phase_time += delta
	match _phase:
		Phase.LOOK_UP:
			_process_look_up()
		Phase.DESCEND:
			_process_descend()
		Phase.PRE_ROAR_PAUSE:
			_process_pre_roar_pause()
		Phase.ROAR:
			_process_roar()
		Phase.POST_ROAR_PAUSE:
			_process_post_roar_pause()
		Phase.RETURN:
			_process_return()


func _process_look_up() -> void:
	var dur: float = maxf(_data.look_up_duration, 0.1)
	var u: float = clampf(_phase_time / dur, 0.0, 1.0)
	_set_letterbox(smoothstep(0.0, 0.25, u))

	var cam_u: float = smoothstep(0.0, 0.52, u)
	_camera.global_transform = _start_cam_xform.interpolate_with(_lookup_xform, cam_u)
	_camera.fov = lerpf(_start_cam_fov, _data.lookup_fov, cam_u)

	# Lượn giữ độ cao đầu pha rồi bắt đầu hạ dần mượt trước khi nối sang landing.
	var t_g: float = clampf((u - 0.50) / 0.50, 0.0, 1.0)
	_boss.model.position.y = FLY_TO_LANDING_HEIGHT_OFFSET + _data.extra_sky_height * (1.0 - t_g * t_g)

	if u >= 1.0:
		var prev_pelvis_y: float = _boss.get_bone_world_position(&"pelvis").y
		_boss.model.position.y = 0.0
		var speed: float = maxf(_data.landing_speed_scale, 0.1)
		_animator.speed_scale = speed
		if _animator.has_animation(&"landing"):
			# fly và landing(0) trùng tư thế xương, đổi thẳng với blend=0 để không bị cộng kép độ cao trong crossfade.
			_animator.play(&"landing", 0.0)
			_animator.advance(0.0)
			_descent_len = _animator.get_animation(&"landing").length / speed
		else:
			_descent_len = maxf(_data.descent_duration, 0.1)
		var land_pelvis_y: float = _boss.get_bone_world_position(&"pelvis").y
		_handoff_offset_y = prev_pelvis_y - land_pelvis_y
		_boss.model.position.y = _handoff_offset_y
		_boss.model.reset_physics_interpolation()
		_handoff_active = absf(_handoff_offset_y) > 0.001
		_phase = Phase.DESCEND
		_phase_time = 0.0


func _process_descend() -> void:
	var dur: float = maxf(_descent_len, 0.1)
	var u: float = clampf(_phase_time / dur, 0.0, 1.0)
	if _handoff_active:
		if _phase_time < 0.14:
			_boss.model.position.y = _handoff_offset_y * (1.0 - smoothstep(0.0, 0.14, _phase_time))
		else:
			_boss.model.position.y = 0.0
			_handoff_active = false

	var ease_u: float = smoothstep(0.0, 1.0, u)
	var eye: Vector3 = _lookup_xform.origin.lerp(_headon_xform.origin, ease_u)
	var pelvis_y: float = _boss.get_bone_world_position(&"pelvis").y
	var end_y: float = _boss.global_position.y + _data.headon_look_height
	var tracked_y: float = lerpf(maxf(pelvis_y, end_y), end_y, smoothstep(0.55, 1.0, u))
	var init_target_y: float = _boss.global_position.y + _data.lookup_target_height
	var focus_y: float = lerpf(init_target_y, tracked_y, smoothstep(0.0, 0.25, u))
	var focus := Vector3(_boss.global_position.x, focus_y, _boss.global_position.z)

	_camera.global_transform = Transform3D(Basis.IDENTITY, eye).looking_at(focus, Vector3.UP)
	# Giữ góc rộng lúc rồng bay trên không, chỉ thu hẹp về góc trực diện khi rồng gần tiếp đất.
	var fov_u: float = smoothstep(0.45, 1.0, u)
	_camera.fov = lerpf(_data.lookup_fov, _data.headon_fov, fov_u)

	if u >= 1.0:
		_boss.model.position.y = 0.0
		_handoff_active = false
		_animator.speed_scale = 1.0
		if _animator.has_animation(&"idle"):
			_animator.play(&"idle", 0.15)
		if is_instance_valid(_boss) and _boss.boss_title != null:
			BossTitleOverlay.present(self, _boss.boss_title)
		_phase = Phase.PRE_ROAR_PAUSE
		_phase_time = 0.0


func _process_pre_roar_pause() -> void:
	_camera.global_transform = _headon_xform
	_camera.fov = _data.headon_fov
	if _phase_time >= _data.pre_roar_pause:
		_phase = Phase.ROAR
		_phase_time = 0.0
		_roar_wave_fired = false
		_shake_fired_count = 0
		if _animator.has_animation(&"roar"):
			_animator.play(&"roar", 0.12)
		_boss.play_sfx(&"dragon_roar")


func _process_roar() -> void:
	var dur: float = maxf(_data.roar_duration, 0.1)
	var u: float = clampf(_phase_time / dur, 0.0, 1.0)

	var dolly_in: float = smoothstep(0.18, 0.45, u) * (1.0 - smoothstep(0.65, 1.0, u))
	_roar_end_fov = lerpf(_data.headon_fov, _data.roar_fov_push, dolly_in)
	_camera.global_transform = _headon_xform
	_camera.fov = _roar_end_fov

	if not _roar_wave_fired and _phase_time >= _data.roar_wave_delay:
		_roar_wave_fired = true
		var head_pos: Vector3 = _boss.get_bone_world_position(&"head")
		_roar_vfx.play_at(head_pos, _boss.global_position)

	while _shake_fired_count < SHAKE_OFFSETS.size() and _phase_time >= _data.roar_wave_delay + SHAKE_OFFSETS[_shake_fired_count]:
		var needed: float = maxf(0.0, _data.roar_shake_trauma - ScreenShake.trauma)
		if needed > 0.01:
			ScreenShake.add_trauma(needed)
		_shake_fired_count += 1

	if u >= 1.0:
		_roar_end_xform = _camera.global_transform
		if _animator.has_animation(&"idle"):
			_animator.play(&"idle", 0.15)
		_phase = Phase.POST_ROAR_PAUSE
		_phase_time = 0.0


func _process_post_roar_pause() -> void:
	_camera.global_transform = _roar_end_xform
	_camera.fov = _roar_end_fov
	if _phase_time >= _data.post_roar_pause:
		_phase = Phase.RETURN
		_phase_time = 0.0


func _process_return() -> void:
	var dur: float = maxf(_data.return_duration, 0.1)
	var u: float = clampf(_phase_time / dur, 0.0, 1.0)
	var ease_u: float = smoothstep(0.0, 1.0, u)
	_set_letterbox(1.0 - ease_u)

	if is_instance_valid(_player_camera):
		_camera.global_transform = _roar_end_xform.interpolate_with(_player_camera.global_transform, ease_u)
		_camera.fov = lerpf(_roar_end_fov, _player_camera.fov, ease_u)

	if u >= 1.0:
		_finish_intro()


func _finish_intro() -> void:
	_phase = Phase.IDLE
	_handoff_active = false
	set_process(false)
	_set_letterbox(0.0)
	if _animator != null:
		_animator.speed_scale = 1.0
		_animator.callback_mode_process = _saved_anim_callback_mode as AnimationMixer.AnimationCallbackModeProcess
	if is_instance_valid(_boss):
		_boss.stop_sfx(&"dragon_roar")
		_boss.model.position.y = 0.0
		_boss.model.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
		_boss.model.reset_physics_interpolation()
	if is_instance_valid(_player_camera):
		_player_camera.make_current()
	if is_instance_valid(_player):
		_player.set_controls_enabled(true)
		_set_hud_visible(true)
	_player = null
	_player_camera = null
	finished.emit()


func _build_letterbox() -> void:
	_letterbox_layer = CanvasLayer.new()
	_letterbox_layer.name = &"Letterbox"
	_letterbox_layer.layer = 20
	add_child(_letterbox_layer)

	_bar_top = ColorRect.new()
	_bar_top.color = Color.BLACK
	_bar_top.anchor_right = 1.0
	_bar_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_letterbox_layer.add_child(_bar_top)

	_bar_bottom = ColorRect.new()
	_bar_bottom.color = Color.BLACK
	_bar_bottom.anchor_top = 1.0
	_bar_bottom.anchor_right = 1.0
	_bar_bottom.anchor_bottom = 1.0
	_bar_bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_letterbox_layer.add_child(_bar_bottom)
	_set_letterbox(0.0)


func _set_letterbox(amount: float) -> void:
	if _bar_top == null or _bar_bottom == null:
		return
	var ratio: float = (_data.letterbox_ratio if _data else 0.0) * clampf(amount, 0.0, 1.0)
	_bar_top.anchor_bottom = ratio
	_bar_bottom.anchor_top = 1.0 - ratio
	_bar_top.visible = ratio > 0.001
	_bar_bottom.visible = ratio > 0.001


func _set_hud_visible(shown: bool) -> void:
	if not is_instance_valid(_player):
		return
	var hud := _player.get_node_or_null("HUD") as CanvasLayer
	if hud != null:
		hud.visible = shown
