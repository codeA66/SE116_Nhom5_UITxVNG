class_name JarlIntroCamera
extends Node3D
## Camera điện ảnh cho cảnh mở màn Ngai Băng của Frostguard Jarl:
## góc thấp dưới chân thấy toàn thân Player -> lướt dọc mặt sàn băng -> leo lên cầu thang -> chính diện Jarl ngồi Ngai
## -> ngước theo cú nhảy vút lên trời -> lướt trả camera & mở lại điều khiển Player ngay lập tức.

signal arrived_at_throne
signal returned_to_player

enum Phase {
	IDLE,
	LOW_HOLD,
	GLIDE_FLOOR,
	CLIMB_STAIRS,
	THRONE_HOLD,
	SKY_FOLLOW,
	RETURN_TO_PLAYER,
}

var _data: FrostguardJarlIntroData
var _player: Player
var _player_camera: Camera3D
var _boss: Node3D
var _camera: Camera3D
var _shake: CameraShake
var _letterbox_layer: CanvasLayer
var _bar_top: ColorRect
var _bar_bottom: ColorRect

var _phase: Phase = Phase.IDLE
var _elapsed: float = 0.0
var _active: bool = false
var _headless_fallback: bool = false

# Mốc đường bay Catmull-Rom được tính theo vị trí Player & Ngai Băng thực tế của từng phòng.
var _eye_low_start: Vector3 = Vector3.ZERO
var _eye_low_end: Vector3 = Vector3.ZERO
var _eye_floor_mid: Vector3 = Vector3.ZERO
var _eye_stairs_foot: Vector3 = Vector3.ZERO
var _eye_stairs_mid: Vector3 = Vector3.ZERO
var _eye_throne_front: Vector3 = Vector3.ZERO

var _look_low_start: Vector3 = Vector3.ZERO
var _look_low_end: Vector3 = Vector3.ZERO
var _look_floor_mid: Vector3 = Vector3.ZERO
var _look_stairs_mid: Vector3 = Vector3.ZERO
var _look_throne_base: Vector3 = Vector3.ZERO

var _throne_fwd: Vector3 = Vector3.BACK
var _throne_right: Vector3 = Vector3.RIGHT
var _throne_action_time: float = 0.0
var _dolly_back_target: float = 0.0
var _dolly_back_current: float = 0.0
var _sky_look_y: float = 0.0
var _fov_kick: float = 0.0
var _return_start_xform: Transform3D = Transform3D.IDENTITY
var _return_start_fov: float = 44.0


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_camera = Camera3D.new()
	_camera.name = &"ThroneIntroCamera"
	_camera.top_level = true
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_camera.far = 220.0
	add_child(_camera)

	_shake = CameraShake.new()
	_shake.name = &"CameraShake"
	_shake.camera = _camera
	# Biên độ & tần số đủ mạnh ở cự ly cận 9m để cú dậm bật nhảy lên trời rung rõ rệt; giữ roll=0 tránh xung đột looking_at.
	_shake.max_offset = 1.15
	_shake.max_roll_degrees = 0.0
	_shake.frequency = 28.0
	_camera.add_child(_shake)

	_build_letterbox()
	set_process(false)
	set_physics_process(false)


func is_active() -> bool:
	return _active


func get_phase_name() -> StringName:
	match _phase:
		Phase.LOW_HOLD:
			return &"LOW_HOLD"
		Phase.GLIDE_FLOOR:
			return &"GLIDE_FLOOR"
		Phase.CLIMB_STAIRS:
			return &"CLIMB_STAIRS"
		Phase.THRONE_HOLD:
			return &"THRONE_HOLD"
		Phase.SKY_FOLLOW:
			return &"SKY_FOLLOW"
		Phase.RETURN_TO_PLAYER:
			return &"RETURN_TO_PLAYER"
		_:
			return &"IDLE"


func start_pan(
	viewer: Node3D,
	boss: Node3D,
	throne_seat: Vector3,
	throne_facing: Vector3,
	intro_data: FrostguardJarlIntroData
) -> void:
	cancel()
	_data = intro_data if intro_data != null else FrostguardJarlIntroData.new()
	_boss = boss
	_player = viewer as Player
	_active = true
	_throne_action_time = 0.0
	_dolly_back_target = 0.0
	_dolly_back_current = 0.0

	var flat_fwd := Vector3(throne_facing.x, 0.0, throne_facing.z)
	_throne_fwd = flat_fwd.normalized() if flat_fwd.length_squared() > 0.001 else Vector3.BACK
	_throne_right = Vector3.UP.cross(_throne_fwd).normalized()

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
		_phase = Phase.LOW_HOLD
		_elapsed = 0.0
		set_process(true)
		return

	_headless_fallback = false
	var viewer_pos := viewer.global_position if is_instance_valid(viewer) else (throne_seat + _throne_fwd * 32.0)
	var to_throne := (throne_seat - viewer_pos).slide(Vector3.UP)
	var dir_to_throne := to_throne.normalized() if to_throne.length_squared() > 0.01 else -_throne_fwd
	# Quay mặt Cáo hướng về Ngai Băng ngay đầu cảnh để góc thấp sau lưng nhìn thấy toàn thân Cáo đang đối diện Boss.
	if _player != null and is_instance_valid(_player.model):
		_player.model.rotation.y = atan2(dir_to_throne.x, dir_to_throne.z)
	var side_axis := dir_to_throne.cross(Vector3.UP).normalized()
	var floor_y := viewer_pos.y

	# Điểm 0: Góc thấp sát mặt băng sau chân Cáo, thấy trọn vẹn thân Cáo ở tiền cảnh và sàn băng trải dài tới cầu thang.
	_eye_low_start = viewer_pos - dir_to_throne * _data.camera_low_back_offset \
		+ side_axis * _data.camera_low_side_offset + Vector3.UP * _data.camera_low_height
	_eye_low_end = _eye_low_start + dir_to_throne * 0.65 + Vector3.UP * 0.05
	_look_low_start = viewer_pos + Vector3.UP * 1.15 + dir_to_throne * 3.8
	_look_low_end = viewer_pos + Vector3.UP * 1.18 + dir_to_throne * 7.5

	# Điểm 1-2: Lướt sát sàn băng tiến thẳng tới chân cầu thang (chính trục đấu trường).
	var horiz_dist := to_throne.length()
	var stairs_foot_dist := minf(8.4, horiz_dist * 0.35)
	_eye_stairs_foot = Vector3(
		throne_seat.x + _throne_fwd.x * stairs_foot_dist,
		floor_y + _data.camera_floor_skim_height + 0.14,
		throne_seat.z + _throne_fwd.z * stairs_foot_dist
	)
	_eye_floor_mid = _eye_low_end.lerp(_eye_stairs_foot, 0.50)
	_eye_floor_mid.y = floor_y + _data.camera_floor_skim_height
	_look_floor_mid = throne_seat + _throne_fwd * 3.5 + Vector3.UP * 1.2

	# Điểm 3-4: Lướt ngược dọc cầu thang lên ngang bệ Ngai rồi dừng ở góc chính diện Jarl đang ngồi.
	_eye_throne_front = throne_seat + _throne_fwd * _data.camera_throne_front_distance \
		+ Vector3.UP * _data.camera_throne_front_height
	_eye_stairs_mid = _eye_stairs_foot.lerp(_eye_throne_front, 0.48)
	_eye_stairs_mid.y = lerpf(_eye_stairs_foot.y, _eye_throne_front.y, 0.58)
	_look_throne_base = throne_seat + Vector3.UP * _data.camera_throne_look_height
	_look_stairs_mid = _look_floor_mid.lerp(_look_throne_base, 0.65)
	_sky_look_y = _look_throne_base.y

	_camera.fov = _data.camera_fov_cinematic
	_apply_look(_eye_low_start, _look_low_start)
	_camera.make_current()
	_camera.reset_physics_interpolation()
	_set_letterbox(0.0)

	_phase = Phase.LOW_HOLD
	_elapsed = 0.0
	set_process(true)


## Nới nhẹ góc lùi khi Jarl bước ra rìa bệ Ngai để giữ trọn dáng đứng & pose gập gối giơ 2 tay trong khung hình.
func set_throne_dolly_back(extra_dist: float) -> void:
	_dolly_back_target = maxf(extra_dist, 0.0)


## Ngước camera theo hướng Jarl búng người bay vút lên trời.
func begin_sky_follow() -> void:
	if not _active:
		return
	_phase = Phase.SKY_FOLLOW
	_elapsed = 0.0
	_sky_look_y = _look_throne_base.y
	_fov_kick = _data.leap_fov_kick_deg if _data != null else 3.6


## Bắt đầu lướt camera trở về góc nhìn bình thường của Player.
func begin_return_to_player() -> void:
	if not _active:
		return
	if _headless_fallback or not is_instance_valid(_player_camera):
		_complete_return()
		return
	_return_start_xform = _camera.global_transform
	_return_start_fov = _camera.fov
	_phase = Phase.RETURN_TO_PLAYER
	_elapsed = 0.0


## Hủy ngang cutscene (khi dừng preview / đổi boss / boss chết) và trả lại camera + điều khiển Player an toàn.
func cancel() -> void:
	if not _active and _phase == Phase.IDLE:
		return
	_active = false
	_phase = Phase.IDLE
	_fov_kick = 0.0
	set_process(false)
	_set_letterbox(0.0)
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
		Phase.LOW_HOLD:
			_step_low_hold()
		Phase.GLIDE_FLOOR:
			_step_glide_floor()
		Phase.CLIMB_STAIRS:
			_step_climb_stairs()
		Phase.THRONE_HOLD:
			_step_throne_hold(delta)
		Phase.SKY_FOLLOW:
			_step_sky_follow(delta)
		Phase.RETURN_TO_PLAYER:
			_step_return()


func _step_low_hold() -> void:
	var dur := maxf(_data.camera_low_hold, 0.05)
	var u := clampf(_elapsed / dur, 0.0, 1.0)
	var s := _smootherstep(u)
	_set_letterbox(smoothstep(0.0, 0.75, u))
	if not _headless_fallback:
		_apply_look(_eye_low_start.lerp(_eye_low_end, s), _look_low_start.lerp(_look_low_end, s))
	if u >= 1.0:
		_phase = Phase.GLIDE_FLOOR
		_elapsed = 0.0


func _step_glide_floor() -> void:
	var dur := maxf(_data.camera_glide_floor_duration, 0.1)
	var u := clampf(_elapsed / dur, 0.0, 1.0)
	_set_letterbox(1.0)
	if not _headless_fallback:
		# Nội suy đường cong bậc 2 mượt sát mặt sàn băng, tốc độ vừa phải rồi chuyển tiếp êm sang leo cầu thang.
		var t := _ease_in_out_cubic_blend(u)
		var eye := _quad_bezier(_eye_low_end, _eye_floor_mid, _eye_stairs_foot, t)
		var look := _quad_bezier(_look_low_end, _look_floor_mid, _look_stairs_mid, t)
		_apply_look(eye, look)
	if u >= 1.0:
		_phase = Phase.CLIMB_STAIRS
		_elapsed = 0.0


func _step_climb_stairs() -> void:
	var dur := maxf(_data.camera_climb_stairs_duration, 0.1)
	var u := clampf(_elapsed / dur, 0.0, 1.0)
	if not _headless_fallback:
		# Lướt lên cầu thang rồi hãm tốc êm (ease-out) đúng góc chính diện Jarl ngồi trên Ngai.
		var t := 1.0 - pow(1.0 - u, 2.35)
		var eye := _quad_bezier(_eye_stairs_foot, _eye_stairs_mid, _eye_throne_front, t)
		var look := _quad_bezier(_look_stairs_mid, _look_throne_base - Vector3.UP * 0.25, _look_throne_base, t)
		_apply_look(eye, look)
	if u >= 1.0:
		_phase = Phase.THRONE_HOLD
		_elapsed = 0.0
		arrived_at_throne.emit()


func _step_throne_hold(delta: float) -> void:
	if _headless_fallback:
		return
	_throne_action_time += delta
	_dolly_back_current = lerpf(_dolly_back_current, _dolly_back_target, 1.0 - exp(-4.5 * delta))
	var sway_x := sin(_throne_action_time * 0.85) * 0.14
	var sway_y := cos(_throne_action_time * 0.62) * 0.06
	var eye := _eye_throne_front + _throne_fwd * _dolly_back_current + _throne_right * sway_x + Vector3.UP * sway_y
	var look := _look_throne_base
	if is_instance_valid(_boss):
		# Nhẹ nhàng kéo điểm nhìn theo Jarl khi bước ra khỏi ngai (không lắc giật).
		var boss_focus := _boss.get_global_transform_interpolated().origin + Vector3.UP * 1.95
		look = _look_throne_base.lerp(boss_focus, 0.42)
	_apply_look(eye, look)


func _step_sky_follow(delta: float) -> void:
	if _headless_fallback:
		return
	_throne_action_time += delta
	_dolly_back_current = lerpf(_dolly_back_current, _dolly_back_target + 0.6, 1.0 - exp(-5.0 * delta))
	var eye := _eye_throne_front + _throne_fwd * _dolly_back_current - Vector3.UP * 0.25
	var desired_y := _look_throne_base.y + 12.0
	if is_instance_valid(_boss):
		desired_y = clampf(_boss.get_global_transform_interpolated().origin.y + 2.2, _look_throne_base.y, _look_throne_base.y + 16.0)
	_sky_look_y = lerpf(_sky_look_y, desired_y, 1.0 - exp(-8.5 * delta))
	var look := Vector3(_look_throne_base.x, _sky_look_y, _look_throne_base.z)
	_apply_look(eye, look)
	if _fov_kick > 0.01:
		_fov_kick = lerpf(_fov_kick, 0.0, 1.0 - exp(-7.5 * delta))
		_camera.fov = _data.camera_fov_cinematic + _fov_kick
	else:
		_fov_kick = 0.0
		_camera.fov = _data.camera_fov_cinematic


func _step_return() -> void:
	var dur := maxf(_data.camera_return_duration, 0.1)
	var u := clampf(_elapsed / dur, 0.0, 1.0)
	var s := _smootherstep(u)
	_set_letterbox(1.0 - s)
	if is_instance_valid(_player_camera):
		_camera.global_transform = _return_start_xform.interpolate_with(_player_camera.global_transform, s)
		_camera.fov = lerpf(_return_start_fov, _player_camera.fov, s)
	if u >= 1.0:
		_complete_return()


func _complete_return() -> void:
	_active = false
	_phase = Phase.IDLE
	_fov_kick = 0.0
	set_process(false)
	_set_letterbox(0.0)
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


func _apply_look(eye: Vector3, target_pos: Vector3) -> void:
	if (target_pos - eye).length_squared() < 0.0004:
		return
	_camera.global_transform = Transform3D(Basis.IDENTITY, eye).looking_at(target_pos, Vector3.UP)


func _build_letterbox() -> void:
	_letterbox_layer = CanvasLayer.new()
	_letterbox_layer.name = &"ThroneIntroLetterbox"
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


static func _quad_bezier(p0: Vector3, p1: Vector3, p2: Vector3, t: float) -> Vector3:
	var inv := 1.0 - t
	return p0 * (inv * inv) + p1 * (2.0 * inv * t) + p2 * (t * t)


static func _smootherstep(t: float) -> float:
	var c := clampf(t, 0.0, 1.0)
	return c * c * c * (c * (c * 6.0 - 15.0) + 10.0)


static func _ease_in_out_cubic_blend(t: float) -> float:
	var c := clampf(t, 0.0, 1.0)
	# Giữ tốc độ đều vừa phải giữa sàn băng, chỉ tăng/giảm mềm hai đầu để cảm giác lướt không bị khựng.
	var smooth := c * c * (3.0 - 2.0 * c)
	return lerpf(c, smooth, 0.55)
