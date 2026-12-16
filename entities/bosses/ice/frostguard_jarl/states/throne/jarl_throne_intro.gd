class_name JarlThroneIntro
extends EnemyState
## Trạng thái mở màn trên Ngai Băng của Frostguard Jarl:
## ngồi trên Ngai -> camera lướt sàn băng & leo cầu thang -> đứng dậy chậm mượt -> cúi gập 2 gối giơ 2 tay lấy đà
## -> duỗi chân vung tay bật vọt lên trời biến mất -> trả camera (mở điều khiển Player) -> chờ 2s -> vòng cảnh báo xanh băng lớn
## trước mặt Player -> lao đập xuống pose khuỵu gối giơ 2 tay (hất văng mạnh 0 sát thương nếu đứng gần) -> đứng dậy vào bossfight.

const CLIP_SIT_IDLE := &"JarlThrone/Throne_Sit_Idle"
const CLIP_STAND_UP := &"JarlThrone/Throne_Stand_Up"
const CLIP_LEAP_LAUNCH := &"JarlThrone/Throne_Leap_Launch"
const CLIP_SKY_FALL := &"JarlThrone/Sky_Fall_Loop"
const CLIP_IMPACT_CROUCH := &"JarlThrone/Sky_Impact_Crouch"
const CLIP_IMPACT_STAND := &"JarlThrone/Sky_Impact_StandUp"

enum Stage {
	IDLE,
	SIT_CAMERA_PAN,
	THRONE_HOLD,
	STAND_UP,
	STAND_PAUSE,
	COIL_AND_LAUNCH,
	ASCEND_OFFSCREEN,
	CAMERA_RETURNING,
	SKY_WAIT,
	LANDING_WARNING,
	SKY_DROP,
	IMPACT_CROUCH,
	IMPACT_STAND,
}

var _jarl: FrostguardJarl
var _data: FrostguardJarlIntroData
var _animator: AnimationPlayer
var _body_collision: CollisionShape3D
var _cam: JarlIntroCamera
var _landing_fx: JarlIntroLandingFx

var _stage: Stage = Stage.IDLE
var _timer: float = 0.0
var _clip_len: float = 1.0
var _viewer: Node3D
var _start_combat_after: bool = true
var _throne_seat: Vector3 = Vector3(0.0, 2.44, -25.8)
var _throne_stand: Vector3 = Vector3(0.0, 2.44, -25.05)
var _throne_facing: Vector3 = Vector3.BACK
var _landing_pos: Vector3 = Vector3.ZERO
var _takeoff_triggered: bool = false
var _saved_collision_disabled: bool = false
var _saved_invulnerable: bool = false


func configure_intro(
	viewer: Node3D,
	throne_seat: Vector3,
	throne_stand: Vector3,
	throne_facing: Vector3,
	start_combat_after: bool
) -> void:
	_viewer = viewer
	_throne_seat = throne_seat
	_throne_stand = throne_stand
	var flat := Vector3(throne_facing.x, 0.0, throne_facing.z)
	_throne_facing = flat.normalized() if flat.length_squared() > 0.001 else Vector3.BACK
	_start_combat_after = start_combat_after


func get_stage_name() -> StringName:
	match _stage:
		Stage.SIT_CAMERA_PAN:
			return &"SIT_CAMERA_PAN"
		Stage.THRONE_HOLD:
			return &"THRONE_HOLD"
		Stage.STAND_UP:
			return &"STAND_UP"
		Stage.STAND_PAUSE:
			return &"STAND_PAUSE"
		Stage.COIL_AND_LAUNCH:
			return &"COIL_AND_LAUNCH"
		Stage.ASCEND_OFFSCREEN:
			return &"ASCEND_OFFSCREEN"
		Stage.CAMERA_RETURNING:
			return &"CAMERA_RETURNING"
		Stage.SKY_WAIT:
			return &"SKY_WAIT"
		Stage.LANDING_WARNING:
			return &"LANDING_WARNING"
		Stage.SKY_DROP:
			return &"SKY_DROP"
		Stage.IMPACT_CROUCH:
			return &"IMPACT_CROUCH"
		Stage.IMPACT_STAND:
			return &"IMPACT_STAND"
		_:
			return &"IDLE"


func get_landing_pos() -> Vector3:
	return _landing_pos


func get_intro_camera() -> JarlIntroCamera:
	return _cam


func enter(_previous: StringName) -> void:
	_jarl = enemy as FrostguardJarl
	if _jarl == null:
		return
	_data = _jarl.intro_data if _jarl.intro_data != null else FrostguardJarlIntroData.new()
	_animator = _jarl.get_node_or_null("AnimationPlayer") as AnimationPlayer
	_body_collision = _jarl.get_node_or_null("CollisionShape3D") as CollisionShape3D

	_ensure_camera()
	if _jarl.vfx != null:
		_jarl.vfx.clear_bone_pose_overrides()
		_jarl.vfx.clear_bone_pose_offsets()
		_jarl.vfx.set_weapon_mode(FrostguardJarlVfx.WeaponMode.NONE, false)
	if _jarl.ice_fx != null:
		_jarl.ice_fx.cancel_all(false)
	if _jarl.hitbox != null and _jarl.hitbox.is_active():
		_jarl.hitbox.cancel()

	# Tắt va chạm thân và bật bất tử tạm thời lúc ngồi trên Ngai đá & bay trên trời để không bị collider Ngai đẩy lệch.
	if _body_collision != null:
		_saved_collision_disabled = _body_collision.disabled
		_body_collision.disabled = true
	if _jarl.hurtbox != null:
		_saved_invulnerable = _jarl.hurtbox.invulnerable
		_jarl.hurtbox.invulnerable = true

	_jarl.velocity = Vector3.ZERO
	_jarl.model.visible = true
	_jarl.global_position = _throne_seat
	_jarl.face_instantly(_throne_facing)
	_jarl.reset_physics_interpolation()

	_play_throne_clip(CLIP_SIT_IDLE, 1.0, 0.0)
	_takeoff_triggered = false
	_landing_fx = null
	_timer = 0.0
	_stage = Stage.SIT_CAMERA_PAN

	if _viewer == null and _jarl.target != null:
		_viewer = _jarl.target
	_cam.start_pan(_viewer, _jarl, _throne_seat, _throne_facing, _data)


func exit() -> void:
	var was_cam_active := is_instance_valid(_cam) and _cam.is_active()
	_stage = Stage.IDLE
	if is_instance_valid(_cam):
		_cam.cancel()
	if was_cam_active and is_instance_valid(_jarl):
		BossTitleOverlay.dismiss_active(self)
		_jarl.throne_intro_camera_returned.emit()
	if is_instance_valid(_landing_fx):
		_landing_fx.end_sky_drop_trail()
		# Chỉ dọn vòng cảnh báo nếu bị hủy ngang trước khi đáp; hố băng sau đáp tự tan vỡ xong tự giải phóng.
		if _landing_fx.is_warning_active():
			_landing_fx.force_cancel()
	_landing_fx = null
	if is_instance_valid(_animator):
		_animator.speed_scale = 1.0
	if is_instance_valid(_body_collision):
		_body_collision.disabled = _saved_collision_disabled
	if is_instance_valid(_jarl):
		_jarl.model.visible = true
		if _jarl.hurtbox != null:
			_jarl.hurtbox.invulnerable = _saved_invulnerable


func physics_update(delta: float) -> void:
	if _jarl == null or _jarl.is_dead() or _stage == Stage.IDLE:
		return

	match _stage:
		Stage.SIT_CAMERA_PAN:
			# Giữ nguyên vị trí ngồi trên Ngai cho tới khi camera lướt tới góc chính diện.
			_jarl.velocity = Vector3.ZERO
		Stage.THRONE_HOLD:
			_timer += delta
			if _timer >= _data.camera_throne_hold_before_stand:
				_begin_stand_up()
		Stage.STAND_UP:
			_step_stand_up(delta)
		Stage.STAND_PAUSE:
			_timer += delta
			if _timer >= _data.stand_to_coil_pause:
				_begin_coil_and_launch()
		Stage.COIL_AND_LAUNCH:
			_step_coil_and_launch(delta)
		Stage.ASCEND_OFFSCREEN:
			_step_ascend_offscreen(delta)
		Stage.CAMERA_RETURNING:
			_jarl.velocity = Vector3.ZERO
		Stage.SKY_WAIT:
			_step_sky_wait(delta)
		Stage.LANDING_WARNING:
			_step_landing_warning(delta)
		Stage.SKY_DROP:
			_step_sky_drop(delta)
		Stage.IMPACT_CROUCH:
			_step_impact_crouch(delta)
		Stage.IMPACT_STAND:
			_step_impact_stand(delta)


func _ensure_camera() -> void:
	if is_instance_valid(_cam):
		return
	_cam = JarlIntroCamera.new()
	_cam.name = &"JarlIntroCamera"
	add_child(_cam)
	_cam.arrived_at_throne.connect(_on_camera_arrived_at_throne)
	_cam.returned_to_player.connect(_on_camera_returned_to_player)


func _on_camera_arrived_at_throne() -> void:
	if _stage != Stage.SIT_CAMERA_PAN:
		return
	if is_instance_valid(_jarl) and _jarl.boss_title != null:
		BossTitleOverlay.present(self, _jarl.boss_title)
	_timer = 0.0
	_stage = Stage.THRONE_HOLD


func _on_camera_returned_to_player() -> void:
	if _stage != Stage.CAMERA_RETURNING:
		return
	if is_instance_valid(_jarl):
		_jarl.throne_intro_camera_returned.emit()
	_timer = 0.0
	_stage = Stage.SKY_WAIT


func _begin_stand_up() -> void:
	_stage = Stage.STAND_UP
	_timer = 0.0
	var speed := maxf(_data.stand_up_speed, 0.15)
	_clip_len = _play_throne_clip(CLIP_STAND_UP, speed, 0.12) / speed
	if is_instance_valid(_jarl):
		_jarl.play_sfx_at(&"throne_stand", _throne_seat, 0.0, 0.0, 0.0, false)
	if is_instance_valid(_cam):
		_cam.set_throne_dolly_back(0.65)


func _step_stand_up(delta: float) -> void:
	_timer += delta
	var u := clampf(_timer / maxf(_clip_len, 0.1), 0.0, 1.0)
	# Gỡ chân trên Ngai xong (u > 0.30) mới bước trượt mượt về rìa bệ Ngai (ThroneStand) để không xuyên tựa đá.
	var step_u := _smoothstep(0.30, 0.92, u)
	_jarl.global_position = _throne_seat.lerp(_throne_stand, step_u)
	if u >= 1.0:
		_jarl.global_position = _throne_stand
		_timer = 0.0
		_stage = Stage.STAND_PAUSE


func _begin_coil_and_launch() -> void:
	_stage = Stage.COIL_AND_LAUNCH
	_timer = 0.0
	_takeoff_triggered = false
	var speed := maxf(_data.leap_launch_speed, 0.2)
	_clip_len = _play_throne_clip(CLIP_LEAP_LAUNCH, speed, 0.10) / speed


func _step_coil_and_launch(delta: float) -> void:
	_timer += delta
	var speed := maxf(_data.leap_launch_speed, 0.2)
	var clip_t := _timer * speed
	if not _takeoff_triggered and clip_t >= _data.leap_takeoff_clip_time:
		_takeoff_triggered = true
		_jarl.play_sfx_at(&"throne_leap", _throne_stand, 0.0, 0.0, 0.0, false)
		var host: Node = _jarl.get_parent() if _jarl.get_parent() != null else _jarl
		JarlIntroLandingFx.spawn_throne_leap_burst(host, _throne_stand, _jarl.ice_fx)
		if _data.leap_screen_shake > 0.01:
			ScreenShake.add_trauma(_data.leap_screen_shake)
		if is_instance_valid(_cam):
			_cam.begin_sky_follow()
		_timer = 0.0
		_stage = Stage.ASCEND_OFFSCREEN


func _step_ascend_offscreen(delta: float) -> void:
	_timer += delta
	var dur := maxf(_data.leap_ascend_duration, 0.1)
	var u := clampf(_timer / dur, 0.0, 1.0)
	# Vận tốc rời mặt bệ rất bùng nổ ngay lập tức (pow 1.35) rồi bay thẳng vút mất hút lên trời.
	var height_curve := pow(u, 1.35)
	_jarl.global_position = _throne_stand + Vector3.UP * (_data.leap_ascend_height * height_curve)
	if u >= 1.0:
		_jarl.model.visible = false
		_jarl.global_position = _throne_stand + Vector3.UP * (_data.leap_ascend_height + 12.0)
		_jarl.reset_physics_interpolation()
		_timer = 0.0
		_stage = Stage.CAMERA_RETURNING
		if is_instance_valid(_cam):
			_cam.begin_return_to_player()
		else:
			_stage = Stage.SKY_WAIT


func _step_sky_wait(delta: float) -> void:
	_timer += delta
	if _timer < _data.sky_wait_duration:
		return
	_landing_pos = _compute_safe_landing_pos()
	if _jarl.ice_fx != null:
		_landing_fx = _jarl.ice_fx.spawn_intro_landing_fx(_jarl)
		if _landing_fx != null:
			_landing_fx.show_warning(_landing_pos, _data.landing_warning_radius, _data.landing_warning_duration)
	_timer = 0.0
	_stage = Stage.LANDING_WARNING


func _step_landing_warning(delta: float) -> void:
	_timer += delta
	if _timer < _data.landing_warning_duration:
		return
	_jarl.global_position = _landing_pos + Vector3.UP * _data.landing_fall_height
	_jarl.model.visible = true
	if is_instance_valid(_viewer):
		var to_viewer := (_viewer.global_position - _landing_pos).slide(Vector3.UP)
		if to_viewer.length_squared() > 0.01:
			_jarl.face_instantly(to_viewer.normalized())
	_jarl.reset_physics_interpolation()
	_play_throne_clip(CLIP_SKY_FALL, 1.0, 0.0)
	if is_instance_valid(_landing_fx):
		_landing_fx.begin_sky_drop_trail(_jarl)
	_timer = 0.0
	_stage = Stage.SKY_DROP


func _step_sky_drop(delta: float) -> void:
	_timer += delta
	var dur := maxf(_data.landing_fall_duration, 0.08)
	var u := clampf(_timer / dur, 0.0, 1.0)
	# Tăng tốc rơi thiên thạch (u^2) tạo cảm giác đập cực nặng khi chạm sàn.
	var cur_y := lerpf(_landing_pos.y + _data.landing_fall_height, _landing_pos.y, u * u)
	_jarl.global_position = Vector3(_landing_pos.x, cur_y, _landing_pos.z)
	if u >= 1.0:
		_on_crater_touchdown()


func _on_crater_touchdown() -> void:
	_jarl.global_position = _landing_pos
	_jarl.home_position = _landing_pos
	_jarl.velocity = Vector3.ZERO
	if _body_collision != null:
		_body_collision.disabled = _saved_collision_disabled
	_jarl.apply_floor_snap()
	_jarl.reset_physics_interpolation()

	_play_throne_clip(CLIP_IMPACT_CROUCH, 1.0, 0.0)
	_jarl.play_sfx_at(&"throne_impact", _landing_pos, 0.0, 0.0, 0.0, false)
	if is_instance_valid(_landing_fx):
		_landing_fx.trigger_landing_impact(
			_landing_pos,
			_data.landing_warning_radius,
			_jarl.ice_fx,
			_data.impact_screen_shake,
			_data.impact_hitstop_duration
		)
	elif _data.impact_screen_shake > 0.01:
		ScreenShake.add_trauma(_data.impact_screen_shake)

	_apply_zero_damage_knockback()
	_timer = 0.0
	_stage = Stage.IMPACT_CROUCH


func _step_impact_crouch(delta: float) -> void:
	_jarl.apply_gravity(delta)
	_jarl.velocity.x = 0.0
	_jarl.velocity.z = 0.0
	_jarl.move_and_slide()
	_timer += delta
	if _timer >= maxf(_data.impact_crouch_hold_duration, 0.25):
		_stage = Stage.IMPACT_STAND
		_timer = 0.0
		var speed := maxf(_data.impact_stand_speed, 0.2)
		_clip_len = _play_throne_clip(CLIP_IMPACT_STAND, speed, 0.10) / speed


func _step_impact_stand(delta: float) -> void:
	_jarl.apply_gravity(delta)
	_jarl.velocity.x = 0.0
	_jarl.velocity.z = 0.0
	_jarl.move_and_slide()
	_timer += delta
	if _timer >= _clip_len:
		if is_instance_valid(_animator):
			_animator.speed_scale = 1.0
		if _jarl.hurtbox != null:
			_jarl.hurtbox.invulnerable = _saved_invulnerable
		_stage = Stage.IDLE
		_jarl.finish_throne_intro(_start_combat_after)


## Tính vị trí đáp đất trước mặt Player (cách landing_offset_ahead về phía giữa sân) để cố tình không trúng khi đứng yên,
## luôn kẹp an toàn bên trong đấu trường 36x38 ngay cả khi thông số export bị chỉnh cực đoan.
func _compute_safe_landing_pos() -> Vector3:
	var half_x := maxf(_data.landing_arena_half_x, 4.0)
	var half_z := maxf(_data.landing_arena_half_z, 4.0)
	var center := Vector3(0.0, 0.0, -1.5)
	if not is_instance_valid(_viewer):
		return center

	var p_pos := Vector3(_viewer.global_position.x, 0.0, _viewer.global_position.z)
	var to_center := center - p_pos
	var dir := Vector3.FORWARD
	if to_center.length_squared() > 0.36:
		dir = to_center.normalized()
	elif _viewer is Player:
		var p_fwd := (_viewer as Player).model.global_basis.z.slide(Vector3.UP)
		if p_fwd.length_squared() > 0.01:
			dir = p_fwd.normalized()

	var offset := maxf(_data.landing_offset_ahead, 2.0)
	var candidate := _clamp_to_arena(p_pos + dir * offset, half_x, half_z)

	# Nếu kẹp tường đẩy vòng lại quá sát Player, chọn điểm đối diện về trung tâm mở để vẫn không rớt trúng Player đứng yên.
	var desired_clear := minf(maxf(_data.landing_warning_radius + 1.5, 4.0), offset)
	if candidate.distance_to(p_pos) < desired_clear:
		var alt_dir := (-dir) if to_center.length_squared() <= 0.36 else dir
		var fallback := _clamp_to_arena(center + alt_dir * minf(offset * 0.5, 6.0), half_x, half_z)
		if fallback.distance_to(p_pos) > candidate.distance_to(p_pos):
			candidate = fallback
	return candidate


static func _clamp_to_arena(pos: Vector3, half_x: float, half_z: float) -> Vector3:
	return Vector3(clampf(pos.x, -half_x, half_x), 0.0, clampf(pos.z, -half_z, half_z))


## Đẩy văng Player cực mạnh nhưng tuyệt đối 0 sát thương nếu Player chủ động chạy lại gần vòng đáp đất.
func _apply_zero_damage_knockback() -> void:
	var body := _viewer as CharacterBody3D
	if not is_instance_valid(body):
		return
	var offset := (body.global_position - _landing_pos).slide(Vector3.UP)
	var dist := offset.length()
	if dist > _data.landing_knockback_radius:
		return
	var away := offset / dist if dist > 0.05 else _throne_facing
	ForcedImpulse.push(body, away * _data.landing_knockback_speed)
	if _data.landing_knockback_upward > 0.01:
		body.velocity.y = maxf(body.velocity.y, _data.landing_knockback_upward)


func _play_throne_clip(clip_name: StringName, speed: float, blend: float) -> float:
	if _animator == null or not _animator.has_animation(clip_name):
		return 0.6
	_animator.speed_scale = speed
	_animator.play(clip_name, blend)
	if blend <= 0.001:
		_animator.advance(0.0)
	return maxf(_animator.get_animation(clip_name).length, 0.1)


static func _smoothstep(edge0: float, edge1: float, x: float) -> float:
	var t := clampf((x - edge0) / maxf(edge1 - edge0, 0.0001), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)
