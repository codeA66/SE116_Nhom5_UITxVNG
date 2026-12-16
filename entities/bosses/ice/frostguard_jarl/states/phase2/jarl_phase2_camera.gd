class_name JarlPhase2Camera
extends Node3D
## Camera điện ảnh xoay tròn 360° cho cutscene biến hình Phase 2 của Frostguard Jarl:
## lướt từ camera Player vào cận cảnh gấu gồng Simulation/Flexing -> bắt đầu xoay vòng tụ lực ->
## giật lùi + rung mạnh + nảy FOV ngay khoảnh khắc chớp nổ 2.50s -> xoay trọn 360° ngắm giáp băng, sừng, vòng hào quang & khố mới ->
## giữ dáng Hero ngắn -> lướt êm trả camera & mở điều khiển Player.

signal returned_to_player

enum CamPhase {
	IDLE,
	ORBIT_CUTSCENE,
	POST_ORBIT,
	HERO_HOLD,
	RETURN_TO_PLAYER,
}

## Tổng góc xoay thực tế đã đạt trong lần chiếu gần nhất (dùng để kiểm chứng tròn 360°).
var cumulative_orbit_deg: float = 0.0

var _data: FrostguardJarlPhase2Data
var _player: Player
var _player_camera: Camera3D
var _boss: Node3D
var _camera: Camera3D
var _shake: CameraShake
var _letterbox_layer: CanvasLayer
var _vignette_rect: ColorRect
var _vignette_mat: ShaderMaterial
var _flash_rect: ColorRect
var _bar_top: ColorRect
var _bar_bottom: ColorRect

static var _vignette_shader: Shader

var _phase: CamPhase = CamPhase.IDLE
var _elapsed: float = 0.0
var _active: bool = false
var _headless_fallback: bool = false
var _clip_len: float = 4.3
var _burst_time: float = 2.5
var _burst_triggered: bool = false
var _fov_kick: float = 0.0
var _flash_alpha: float = 0.0
var _pre_arc_deg: float = 40.0
var _post_orbit_start_angle_deg: float = 270.0
var _post_orbit_duration: float = 0.62

var _front: Vector3 = Vector3.BACK
var _right: Vector3 = Vector3.RIGHT
var _start_xform: Transform3D = Transform3D.IDENTITY
var _start_fov: float = 45.0
var _hero_xform: Transform3D = Transform3D.IDENTITY
var _hero_fov: float = 48.0
var _ray := PhysicsRayQueryParameters3D.new()
var _orbit_cam_state: Dictionary = {}
var _wall_exclude: Array[RID] = []


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_camera = Camera3D.new()
	_camera.name = &"Phase2OrbitCamera"
	_camera.top_level = true
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_camera.far = 220.0
	add_child(_camera)

	_shake = CameraShake.new()
	_shake.name = &"Phase2CameraShake"
	_shake.camera = _camera
	# Rung mạnh rõ rệt ở cự ly 6..9m đúng cú chớp nổ đổi giáp; giữ roll = 0 tránh lệch với looking_at().
	_shake.max_offset = 1.05
	_shake.max_roll_degrees = 0.0
	_shake.frequency = 26.0
	_camera.add_child(_shake)

	_ray.collision_mask = JarlIceFx.LAYER_WORLD
	_ray.collide_with_areas = false
	_ray.collide_with_bodies = true

	_build_letterbox()
	set_process(false)
	set_physics_process(false)


func is_active() -> bool:
	return _active


func get_phase_name() -> StringName:
	match _phase:
		CamPhase.ORBIT_CUTSCENE:
			return &"ORBIT_CUTSCENE"
		CamPhase.POST_ORBIT:
			return &"POST_ORBIT"
		CamPhase.HERO_HOLD:
			return &"HERO_HOLD"
		CamPhase.RETURN_TO_PLAYER:
			return &"RETURN_TO_PLAYER"
		_:
			return &"IDLE"


func start_for(
	viewer: Node3D,
	boss: Node3D,
	clip_length: float,
	burst_time: float,
	phase2_data: FrostguardJarlPhase2Data
) -> void:
	cancel()
	_data = phase2_data if phase2_data != null else FrostguardJarlPhase2Data.new()
	_boss = boss
	_player = viewer as Player
	_clip_len = maxf(clip_length, 0.8)
	_burst_time = clampf(burst_time, 0.15, _clip_len - 0.15)
	_burst_triggered = false
	_fov_kick = 0.0
	_flash_alpha = 0.0
	_set_vignette(0.0)
	_set_flash(0.0)
	cumulative_orbit_deg = 0.0
	# Giữ camera đúng mặt trước-3/4 ngay khoảnh khắc chớp nổ 2.50s, rồi xoay trọn 360° ngắm giáp băng mới!
	_pre_arc_deg = clampf(_data.orbit_degrees * 0.11, 10.0, 40.0)
	var speed_scale := maxf(_data.flex_anim_speed, 0.25)
	_post_orbit_duration = clampf(0.62 / speed_scale, 0.20, 0.95)
	_active = true
	_elapsed = 0.0
	_orbit_cam_state.clear()
	_wall_exclude = CutsceneCameraWallGuard.collect_exclude_rids(_boss)
	_ray = CutsceneCameraWallGuard.make_ray(_wall_exclude)

	var fwd := Vector3.BACK
	if is_instance_valid(_boss):
		var model_node := _boss.get_node_or_null("Model") as Node3D
		if model_node != null:
			var raw := model_node.global_basis.z.slide(Vector3.UP)
			if raw.length_squared() > 0.001:
				fwd = raw.normalized()
	var half_pre := _pre_arc_deg * 0.5
	if is_instance_valid(_boss):
		var yaw_fix := CutsceneCameraWallGuard.find_clear_orbit_angle_offset(
			get_world_3d(),
			_boss.global_position,
			fwd,
			-half_pre,
			half_pre,
			_data.closeup_distance,
			_data.closeup_height,
			_data.look_height,
			_wall_exclude,
			0.70
		)
		if absf(yaw_fix) > 0.1:
			fwd = fwd.rotated(Vector3.UP, deg_to_rad(yaw_fix)).normalized()
	_front = fwd
	_right = Vector3.UP.cross(_front).normalized()

	var current_cam := get_viewport().get_camera_3d() if get_viewport() != null else null
	if _player != null:
		_player.set_controls_enabled(false)
		_set_hud_visible(false)
		var rig := _player.get_node_or_null("CameraRig") as CameraRig
		if rig != null:
			var rig_cam := rig.get_node_or_null("Camera3D") as Camera3D
			if rig_cam != null:
				current_cam = rig_cam
	_player_camera = current_cam

	if _player_camera == null:
		_headless_fallback = true
		_phase = CamPhase.ORBIT_CUTSCENE
		return

	_headless_fallback = false
	_start_xform = _player_camera.global_transform
	_start_fov = _player_camera.fov
	_camera.global_transform = _start_xform
	_camera.fov = _start_fov
	_camera.make_current()
	_camera.reset_physics_interpolation()
	_set_letterbox(0.0)
	_phase = CamPhase.ORBIT_CUTSCENE
	set_process(false)


## Kích cú nảy FOV, chớp sáng toàn màn hình cực ngắn & kéo lùi ống kính ngay khoảnh khắc chớp nổ băng 2.50s.
func on_transform_burst() -> void:
	_burst_triggered = true
	_fov_kick = _data.burst_fov_kick_deg if _data != null else 7.5
	_set_vignette(0.0)
	_flash_alpha = _data.burst_flash_alpha if _data != null else 0.56
	_set_flash(_flash_alpha)


## Cập nhật góc xoay tròn 360° đồng bộ theo thời gian phát clip Simulation/Flexing:
## Nửa đầu (0 -> 2.50s) lia chậm qua mặt trước (-20° -> +20°) để thấy trọn cú gồng & chớp nổ giáp băng trước ngực;
## Nửa sau (2.50 -> hết clip + POST_ORBIT) xoay mượt trọn vòng 360° ngắm sừng, vòng hào quang sau lưng & khố hoàng gia mới.
func update_at(clip_time: float, delta: float) -> void:
	if not _active or _phase != CamPhase.ORBIT_CUTSCENE or not is_instance_valid(_boss):
		return
	var t := clampf(clip_time, 0.0, _clip_len)
	var approach := clampf(_data.approach_duration, 0.10, maxf(_burst_time - 0.05, 0.15))
	var half_pre := _pre_arc_deg * 0.5
	var total_orbit := maxf(_data.orbit_degrees, 30.0)
	var post_total := maxf(total_orbit - _pre_arc_deg, 20.0)
	# Khi kết thúc clip Simulation/Flexing đạt 76% vòng sau nổ (qua trọn góc sau lưng 180°), 24% còn lại hoàn tất êm trong POST_ORBIT.
	var post_clip_share := 0.76
	var cur_angle_deg := -half_pre

	if t <= approach:
		cumulative_orbit_deg = 0.0
		cur_angle_deg = -half_pre
	elif t <= _burst_time:
		var pre_u := clampf((t - approach) / maxf(_burst_time - approach, 0.1), 0.0, 1.0)
		var pre_ease := lerpf(pre_u, _smootherstep(pre_u), 0.35)
		cumulative_orbit_deg = _pre_arc_deg * pre_ease
		cur_angle_deg = -half_pre + cumulative_orbit_deg
	else:
		var post_u := clampf((t - _burst_time) / maxf(_clip_len - _burst_time, 0.2), 0.0, 1.0)
		var post_ease := lerpf(post_u, post_u * post_u * (3.0 - 2.0 * post_u), 0.28)
		var post_swept := post_total * post_clip_share * post_ease
		cumulative_orbit_deg = _pre_arc_deg + post_swept
		cur_angle_deg = half_pre + post_swept
	_post_orbit_start_angle_deg = cur_angle_deg

	if _headless_fallback:
		return

	if _fov_kick > 0.01:
		_fov_kick = lerpf(_fov_kick, 0.0, 1.0 - exp(-6.8 * maxf(delta, 0.001)))
	else:
		_fov_kick = 0.0
	if _flash_alpha > 0.005:
		_flash_alpha = maxf(_flash_alpha - delta * 4.4, 0.0)
		_set_flash(_flash_alpha)
	elif is_instance_valid(_flash_rect) and _flash_rect.visible:
		_set_flash(0.0)

	var approach_u := clampf(t / approach, 0.0, 1.0)
	_set_letterbox(smoothstep(0.0, 0.55, approach_u))
	# Ép viền tối lạnh (vignette) trong nhịp nén lực trước mốc nổ 2.50s để tăng tương phản "nén tối -> nổ sáng".
	if not _burst_triggered:
		var vig_start := maxf(_burst_time - 0.85, approach * 0.5)
		var vig_u := clampf((t - vig_start) / maxf(_burst_time - vig_start, 0.15), 0.0, 1.0)
		_set_vignette(_smootherstep(vig_u))

	# Ép cận nhẹ trước chớp nổ 2.50s, giật lùi mở rộng ngay sau chớp nổ & nới thêm khi lia vòng sau lưng (180°).
	var post_burst_u := clampf((t - _burst_time) / 0.42, 0.0, 1.0)
	var post_ease_dist := 1.0 - pow(1.0 - post_burst_u, 2.8)
	var pre_creep := clampf((t - approach) / maxf(_burst_time - approach, 0.1), 0.0, 1.0)
	var norm_angle := wrapf(cur_angle_deg, 0.0, 360.0)
	var rear_weight := pow(maxf(0.0, sin(deg_to_rad(norm_angle * 0.5))), 2.0)

	var base_dist := lerpf(_data.closeup_distance, _data.closeup_distance - 0.55, pre_creep)
	var target_dist := lerpf(base_dist, _data.orbit_distance, post_ease_dist) + _data.orbit_rear_extra_distance * rear_weight
	var orbit_h := lerpf(_data.orbit_height_front, _data.orbit_height_rear, rear_weight)
	var target_h := lerpf(_data.closeup_height, orbit_h, post_ease_dist)
	var target_fov := lerpf(_data.closeup_fov - 1.5 * pre_creep, _data.orbit_fov, post_ease_dist) + _fov_kick

	var desired_xform := _compute_safe_orbit_xform(cur_angle_deg, target_dist, target_h, delta)
	if t < approach:
		var e := _smootherstep(approach_u)
		_camera.global_transform = _start_xform.interpolate_with(desired_xform, e)
		_camera.fov = lerpf(_start_fov, target_fov, e)
	else:
		_camera.global_transform = desired_xform
		_camera.fov = target_fov
	_hero_xform = _camera.global_transform
	_hero_fov = _data.orbit_fov


## Kết thúc clip Flexing -> hoàn tất nốt cung cuối vòng 360° -> giữ dáng Hero ngắn -> lướt trả camera Player.
func begin_finish_sequence() -> void:
	if not _active or _phase != CamPhase.ORBIT_CUTSCENE:
		return
	update_at(_clip_len, 0.016)
	_phase = CamPhase.POST_ORBIT
	_elapsed = 0.0
	set_process(true)


func cancel() -> void:
	if not _active and _phase == CamPhase.IDLE:
		return
	_active = false
	_phase = CamPhase.IDLE
	_fov_kick = 0.0
	_flash_alpha = 0.0
	set_process(false)
	_set_letterbox(0.0)
	_set_vignette(0.0)
	_set_flash(0.0)
	if is_instance_valid(_player_camera):
		_player_camera.make_current()
	if is_instance_valid(_player):
		_player.set_controls_enabled(true)
		_set_hud_visible(true)
	_player = null
	_player_camera = null
	_boss = null


func _process(delta: float) -> void:
	if not _active:
		set_process(false)
		return
	_elapsed += delta
	match _phase:
		CamPhase.POST_ORBIT:
			var dur_p := maxf(_post_orbit_duration, 0.12)
			var u_p := clampf(_elapsed / dur_p, 0.0, 1.0)
			var ease_p := 1.0 - pow(1.0 - u_p, 2.2)
			var half_pre := _pre_arc_deg * 0.5
			var target_end_angle := _data.orbit_degrees
			var cur_angle := lerpf(_post_orbit_start_angle_deg, target_end_angle, ease_p)
			cumulative_orbit_deg = maxf(cumulative_orbit_deg, cur_angle + half_pre)
			if not _headless_fallback and is_instance_valid(_boss):
				var norm_angle := wrapf(cur_angle, 0.0, 360.0)
				var rear_weight := pow(maxf(0.0, sin(deg_to_rad(norm_angle * 0.5))), 2.0)
				var cur_dist := _data.orbit_distance + _data.orbit_rear_extra_distance * rear_weight
				var cur_h := lerpf(_data.orbit_height_front, _data.orbit_height_rear, rear_weight)
				_hero_xform = _compute_safe_orbit_xform(cur_angle, cur_dist, cur_h, delta)
				_camera.global_transform = _hero_xform
				_camera.fov = lerpf(_camera.fov, _data.orbit_fov, 1.0 - exp(-6.0 * delta))
			if u_p >= 1.0:
				cumulative_orbit_deg = maxf(cumulative_orbit_deg, _data.orbit_degrees)
				_phase = CamPhase.HERO_HOLD
				_elapsed = 0.0
		CamPhase.HERO_HOLD:
			var hold := maxf(_data.hero_hold_duration, 0.05)
			if not _headless_fallback and is_instance_valid(_boss):
				var u_h := clampf(_elapsed / hold, 0.0, 1.0)
				# Khẽ đẩy gần tinh tế trong lúc giữ dáng Hero ở góc chính diện cho khung hình sống động.
				var hero_dist := lerpf(_data.orbit_distance, _data.orbit_distance - 0.45, _smootherstep(u_h))
				_hero_xform = _compute_safe_orbit_xform(_data.orbit_degrees, hero_dist, _data.orbit_height_front, delta)
				_camera.global_transform = _hero_xform
				_camera.fov = lerpf(_camera.fov, _data.orbit_fov - 1.5, 1.0 - exp(-5.0 * delta))
			if _elapsed >= hold:
				_hero_xform = _camera.global_transform
				_hero_fov = _camera.fov
				_phase = CamPhase.RETURN_TO_PLAYER
				_elapsed = 0.0
		CamPhase.RETURN_TO_PLAYER:
			var ret_dur := maxf(_data.return_duration, 0.08)
			var u := clampf(_elapsed / ret_dur, 0.0, 1.0)
			var s := _smootherstep(u)
			_set_letterbox(1.0 - s)
			if not _headless_fallback and is_instance_valid(_player_camera):
				_camera.global_transform = _hero_xform.interpolate_with(_player_camera.global_transform, s)
				_camera.fov = lerpf(_hero_fov, _player_camera.fov, s)
			if u >= 1.0:
				_complete_return()


func _complete_return() -> void:
	_active = false
	_phase = CamPhase.IDLE
	_fov_kick = 0.0
	_flash_alpha = 0.0
	set_process(false)
	_set_letterbox(0.0)
	_set_vignette(0.0)
	_set_flash(0.0)
	if is_instance_valid(_player_camera):
		_player_camera.make_current()
		_player_camera.reset_physics_interpolation()
	if is_instance_valid(_player):
		_player.set_controls_enabled(true)
		_set_hud_visible(true)
	_player = null
	_player_camera = null
	_boss = null
	returned_to_player.emit()


func _compute_safe_orbit_xform(angle_deg: float, distance: float, height: float, delta: float = 0.016) -> Transform3D:
	var boss_origin := _boss.global_position
	var look_pos := boss_origin + Vector3.UP * _data.look_height
	var rad := deg_to_rad(angle_deg)
	var orbit_dir := (_front * cos(rad) + _right * sin(rad)).normalized()
	var desired_eye := boss_origin + orbit_dir * maxf(distance, 2.8) + Vector3.UP * height
	var safe_eye := CutsceneCameraWallGuard.clamp_orbit_eye_smoothed(
		get_world_3d(),
		boss_origin,
		desired_eye,
		look_pos,
		_orbit_cam_state,
		delta,
		_wall_exclude,
		2.8,
		0.70,
		_ray
	)
	return Transform3D(Basis.IDENTITY, safe_eye).looking_at(look_pos, Vector3.UP)


func _build_letterbox() -> void:
	_letterbox_layer = CanvasLayer.new()
	_letterbox_layer.name = &"Phase2TransformLetterbox"
	_letterbox_layer.layer = 20
	add_child(_letterbox_layer)

	# Lớp vignette tối lạnh nén lực & lớp chớp sáng toàn màn hình nằm dưới 2 thanh đen điện ảnh.
	if _vignette_shader == null:
		_vignette_shader = Shader.new()
		_vignette_shader.code = """
shader_type canvas_item;
uniform float strength : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	vec2 d = UV * 2.0 - 1.0;
	float r = length(d * vec2(1.0, 1.12));
	float edge = smoothstep(0.45, 1.32, r);
	vec3 col = mix(vec3(0.01, 0.05, 0.14), vec3(0.04, 0.24, 0.52), edge * 0.42);
	COLOR = vec4(col, clamp(edge * strength * 0.88, 0.0, 0.88));
}
"""
	_vignette_mat = ShaderMaterial.new()
	_vignette_mat.shader = _vignette_shader
	_vignette_mat.set_shader_parameter(&"strength", 0.0)
	_vignette_rect = ColorRect.new()
	_vignette_rect.name = &"ChargeVignette"
	_vignette_rect.anchor_right = 1.0
	_vignette_rect.anchor_bottom = 1.0
	_vignette_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette_rect.material = _vignette_mat
	_vignette_rect.visible = false
	_letterbox_layer.add_child(_vignette_rect)

	_flash_rect = ColorRect.new()
	_flash_rect.name = &"BurstImpactFlash"
	_flash_rect.color = Color(0.84, 0.96, 1.0, 0.0)
	_flash_rect.anchor_right = 1.0
	_flash_rect.anchor_bottom = 1.0
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_rect.visible = false
	_letterbox_layer.add_child(_flash_rect)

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


func _set_vignette(amount: float) -> void:
	if _vignette_rect == null or _vignette_mat == null:
		return
	var s := (_data.charge_vignette_strength if _data != null else 0.55) * clampf(amount, 0.0, 1.0)
	_vignette_mat.set_shader_parameter(&"strength", s)
	_vignette_rect.visible = s > 0.005


func _set_flash(alpha: float) -> void:
	if _flash_rect == null:
		return
	var a := clampf(alpha, 0.0, 1.0)
	_flash_rect.color = Color(0.84, 0.96, 1.0, a)
	_flash_rect.visible = a > 0.005


func _set_letterbox(amount: float) -> void:
	if _bar_top == null or _bar_bottom == null:
		return
	var ratio := (_data.letterbox_ratio if _data != null else 0.0) * clampf(amount, 0.0, 1.0)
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


static func _smootherstep(t: float) -> float:
	var c := clampf(t, 0.0, 1.0)
	return c * c * c * (c * (c * 6.0 - 15.0) + 10.0)
