class_name AshwingCycloneCamera
extends Node3D
## Đạo diễn camera đa nhịp cho chuyển pha Cyclone Surge:
## trượt cận ngực lúc tụ lực -> giật lùi + rung màn hình khi ngực nổ -> xoay trọn 360° quanh rồng ngắm cánh, chân và đuôi -> chốt dáng Hero -> trả camera Player.

signal finished

enum CamPhase {
	IDLE,
	CUTSCENE,
	HERO_HOLD,
	RETURN,
}

## Lưu tổng góc đã xoay trong lần chiếu gần nhất để kiểm tra tự động góc 360°.
var cumulative_orbit_deg: float = 0.0

var _boss: AshwingDrake
var _data: AshwingCycloneData
var _player: Player
var _player_camera: Camera3D
var _camera: Camera3D
var _shake: CameraShake
var _letterbox_layer: CanvasLayer
var _bar_top: ColorRect
var _bar_bottom: ColorRect

var _state: CamPhase = CamPhase.IDLE
var _state_time: float = 0.0
var _clip_len: float = 4.6
var _burst_shaken: bool = false
var _front: Vector3 = Vector3.BACK
var _right: Vector3 = Vector3.RIGHT
var _start_xform: Transform3D
var _start_fov: float = 40.0
var _hero_xform: Transform3D
var _hero_fov: float = 42.0
var _start_angle_offset_deg: float = 0.0
var _orbit_cam_state: Dictionary = {}
var _wall_ray: PhysicsRayQueryParameters3D
var _wall_exclude: Array[RID] = []
var _last_clip_time: float = 0.0


func setup(owner_boss: AshwingDrake, data: AshwingCycloneData) -> void:
	_boss = owner_boss
	_data = data if data != null else AshwingCycloneData.new()

	_camera = Camera3D.new()
	_camera.name = &"CycloneCutCamera"
	_camera.top_level = true
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_camera.far = 160.0
	add_child(_camera)

	_shake = CameraShake.new()
	_shake.name = &"CycloneCameraShake"
	_shake.camera = _camera
	_shake.max_offset = 0.34
	# Giữ roll = 0 để không lệch khung hình cập nhật liên tục bằng looking_at().
	_shake.max_roll_degrees = 0.0
	_camera.add_child(_shake)

	_build_letterbox()
	set_process(false)


func is_active() -> bool:
	return _state != CamPhase.IDLE


func start_for(viewer: Player, clip_length: float) -> bool:
	if _state != CamPhase.IDLE or _boss == null or viewer == null:
		return false
	var current_cam := get_viewport().get_camera_3d()
	if current_cam == null:
		return false

	_player = viewer
	_player_camera = current_cam
	_clip_len = maxf(clip_length, _data.burst_time + 0.2)
	_burst_shaken = false
	cumulative_orbit_deg = 0.0
	_orbit_cam_state.clear()
	_last_clip_time = 0.0

	var forward := _boss.model.global_basis.z.slide(Vector3.UP)
	_front = forward.normalized() if forward.length() > 0.05 else Vector3.BACK
	_right = Vector3.UP.cross(_front).normalized()
	_wall_exclude = CutsceneCameraWallGuard.collect_exclude_rids(_boss)
	if _wall_ray == null:
		_wall_ray = CutsceneCameraWallGuard.make_ray(_wall_exclude)
	else:
		_wall_ray.exclude = _wall_exclude
	_start_angle_offset_deg = CutsceneCameraWallGuard.find_clear_orbit_angle_offset(
		get_world_3d(),
		_boss.global_position,
		_front,
		_data.start_angle_deg,
		_data.start_angle_deg + 15.0,
		_data.closeup_distance,
		_data.closeup_height,
		3.45,
		_wall_exclude,
		0.75
	)

	_player.set_controls_enabled(false)
	_set_hud_visible(false)

	_start_xform = _player_camera.global_transform
	_start_fov = _player_camera.fov
	_camera.global_transform = _start_xform
	_camera.fov = _start_fov
	_camera.make_current()

	_state = CamPhase.CUTSCENE
	_state_time = 0.0
	set_process(false)
	return true


func update_at(clip_time: float) -> void:
	if _state != CamPhase.CUTSCENE or not is_instance_valid(_boss):
		return
	var t := clampf(clip_time, 0.0, _clip_len)
	var step_delta := clampf(t - _last_clip_time, 0.008, 0.05)
	_last_clip_time = t
	if t < _data.burst_time:
		var approach_u := clampf(t / maxf(_data.approach_time, 0.05), 0.0, 1.0)
		var ease_u := approach_u * approach_u * (3.0 - 2.0 * approach_u)
		var creep_u := clampf((t - _data.approach_time) / maxf(_data.burst_time - _data.approach_time, 0.05), 0.0, 1.0)
		var target_dist := lerpf(_data.closeup_distance, _data.closeup_distance - 0.55, creep_u)
		var target_xform := _compute_orbit_xform(0.0, target_dist, _data.closeup_height, Vector3(0.0, 3.45, 0.72), step_delta)
		_camera.global_transform = _start_xform.interpolate_with(target_xform, ease_u)
		_camera.fov = lerpf(_start_fov, _data.closeup_fov - 1.5 * creep_u, ease_u)
		_set_letterbox(smoothstep(0.0, 0.35, approach_u))
		return

	if not _burst_shaken:
		_burst_shaken = true
		if _data.burst_shake_trauma > 0.01:
			ScreenShake.add_trauma(_data.burst_shake_trauma)

	var orbit_span := maxf(_clip_len - _data.burst_time, 0.05)
	var orbit_u := clampf((t - _data.burst_time) / orbit_span, 0.0, 1.0)
	var s_curve := orbit_u * orbit_u * (3.0 - 2.0 * orbit_u)
	var orbit_ease := lerpf(orbit_u, s_curve, 0.52)
	cumulative_orbit_deg = _data.orbit_degrees * orbit_ease

	var pull_u := clampf((t - _data.burst_time) / maxf(_data.pullback_duration, 0.05), 0.0, 1.0)
	var pull_ease := 1.0 - pow(1.0 - pull_u, 2.8)

	# Khi vòng qua phía sau (180°), mở rộng khoảng cách và dời tâm nhìn về đuôi để thấy trọn Đuôi Tam Kích không bị cắt mép.
	var rear_weight := pow(maxf(0.0, sin(deg_to_rad(cumulative_orbit_deg * 0.5))), 2.0)
	var dist := lerpf(_data.closeup_distance - 0.55, _data.orbit_distance, pull_ease) + 3.5 * rear_weight
	var height := lerpf(_data.closeup_height, lerpf(_data.orbit_height_front, _data.orbit_height_rear, rear_weight), pull_ease)
	var look_local := Vector3(0.0, lerpf(3.45, 2.35, rear_weight), lerpf(0.65, -3.75, rear_weight))

	var fov_peak := lerpf(_data.closeup_fov, _data.burst_fov, pull_ease)
	var fov := lerpf(fov_peak, _data.hero_fov, smoothstep(0.65, 1.0, orbit_u))

	_hero_xform = _compute_orbit_xform(cumulative_orbit_deg, dist, height, look_local, step_delta)
	_hero_fov = fov
	_camera.global_transform = _hero_xform
	_camera.fov = fov
	_set_letterbox(1.0)


func begin_finish_sequence() -> void:
	if _state != CamPhase.CUTSCENE:
		return
	update_at(_clip_len)
	_state = CamPhase.HERO_HOLD
	_state_time = 0.0
	set_process(true)


func cancel() -> void:
	if _state == CamPhase.IDLE:
		return
	_state = CamPhase.IDLE
	set_process(false)
	_set_letterbox(0.0)
	if is_instance_valid(_player_camera):
		_player_camera.make_current()
	if is_instance_valid(_player):
		_player.set_controls_enabled(true)
		_set_hud_visible(true)
	_player = null
	_player_camera = null


func _process(delta: float) -> void:
	if _state == CamPhase.IDLE:
		set_process(false)
		return
	_state_time += delta
	if _state == CamPhase.HERO_HOLD:
		var dur := maxf(_data.hero_hold_time, 0.01)
		var u := clampf(_state_time / dur, 0.0, 1.0)
		_camera.global_transform = _hero_xform
		_camera.fov = lerpf(_hero_fov, _hero_fov - 1.8, smoothstep(0.0, 1.0, u))
		if u >= 1.0:
			_hero_fov = _camera.fov
			_state = CamPhase.RETURN
			_state_time = 0.0
	elif _state == CamPhase.RETURN:
		var dur := maxf(_data.return_time, 0.05)
		var u := clampf(_state_time / dur, 0.0, 1.0)
		var ease_u := u * u * (3.0 - 2.0 * u)
		_set_letterbox(1.0 - ease_u)
		if is_instance_valid(_player_camera):
			_camera.global_transform = _hero_xform.interpolate_with(_player_camera.global_transform, ease_u)
			_camera.fov = lerpf(_hero_fov, _player_camera.fov, ease_u)
		if u >= 1.0:
			_complete()


func _complete() -> void:
	cancel()
	finished.emit()


func _compute_orbit_xform(orbit_deg: float, distance: float, height: float, look_local: Vector3, delta: float = 0.016) -> Transform3D:
	var boss_pos := _boss.get_global_transform_interpolated().origin
	var theta := deg_to_rad(_data.start_angle_deg + _start_angle_offset_deg + orbit_deg)
	var dir_radial := (_front * cos(theta) + _right * sin(theta)).normalized()
	var desired_eye := boss_pos + dir_radial * distance + Vector3.UP * height
	desired_eye.y = maxf(desired_eye.y, boss_pos.y + 1.55)
	var look_point := boss_pos + _right * look_local.x + Vector3.UP * look_local.y + _front * look_local.z
	var safe_eye := CutsceneCameraWallGuard.clamp_orbit_eye_smoothed(
		get_world_3d(),
		boss_pos,
		desired_eye,
		look_point,
		_orbit_cam_state,
		delta,
		_wall_exclude,
		3.4,
		0.75,
		_wall_ray
	)
	return Transform3D(Basis.IDENTITY, safe_eye).looking_at(look_point, Vector3.UP)


func _build_letterbox() -> void:
	_letterbox_layer = CanvasLayer.new()
	_letterbox_layer.name = &"CycloneLetterbox"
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
	var ratio := (_data.letterbox_ratio if _data else 0.08) * clampf(amount, 0.0, 1.0)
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
