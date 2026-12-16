class_name JarlPhase2Transform
extends EnemyState
## Trạng thái biến hình sang Phase 2 của Frostguard Jarl:
## khóa điều khiển Player, chạy clip Simulation/Flexing (4.30s) song song camera xoay 360 độ ->
## tụ khí lạnh ở nửa đầu -> chớp nổ băng + 3 tầng sóng âm uy lực tại đỉnh gồng cơ 2.50s ->
## đổi tức thì 100% giáp thành băng pha lê lấp lánh (sừng Viking + vòng hào quang + vảy hông + khố hoàng gia mới)
## & nạp đầy thanh máu Phase 2 riêng -> giữ dáng Hero -> trả camera về chiến đấu.

const CLIP_FLEX := &"Simulation/Flexing"
const CLIP_IDLE := &"General/Idle_A"

enum Stage {
	IDLE,
	FLEX_AND_ORBIT,
	CAMERA_FINISH,
}

var _jarl: FrostguardJarl
var _data: FrostguardJarlPhase2Data
var _anim: AnimationPlayer
var _cam: JarlPhase2Camera
var _burst_fx: JarlPhase2BurstFx
var _viewer: Node3D
var _stage: Stage = Stage.IDLE
var _clip_len: float = 4.3
var _clip_elapsed: float = 0.0
var _burst_triggered: bool = false
var _eye_flare_triggered: bool = false
var _saved_invulnerable: bool = false
var _start_combat_after: bool = true


func configure_transform(viewer: Node3D, start_combat_after: bool = true) -> void:
	_viewer = viewer
	_start_combat_after = start_combat_after


func get_stage_name() -> StringName:
	match _stage:
		Stage.FLEX_AND_ORBIT:
			return &"FLEX_AND_ORBIT"
		Stage.CAMERA_FINISH:
			return &"CAMERA_FINISH"
		_:
			return &"IDLE"


func get_orbit_camera() -> JarlPhase2Camera:
	return _cam


func has_burst_triggered() -> bool:
	return _burst_triggered


func enter(_previous: StringName) -> void:
	_jarl = enemy as FrostguardJarl
	if _jarl == null:
		return
	_data = _jarl.phase2_data if _jarl.phase2_data != null else FrostguardJarlPhase2Data.new()
	_anim = _jarl.animation_player()
	_ensure_camera()

	# Dọn sạch đòn Phase 1 đang chạy, thu vũ khí băng và đưa giáp về Phase 1 trước khi bùng nổ (hỗ trợ phát preview lại nhiều lần).
	if _jarl.ice_fx != null:
		_jarl.ice_fx.cancel_all(false)
	if _jarl.hitbox != null and _jarl.hitbox.is_active():
		_jarl.hitbox.cancel()
	if _jarl.vfx != null:
		_jarl.vfx.clear_bone_pose_overrides()
		_jarl.vfx.clear_bone_pose_offsets()
		_jarl.vfx.set_weapon_mode(FrostguardJarlVfx.WeaponMode.NONE, false)
		_jarl.vfx.set_phase2_ice_armor(false)

	# Bất tử xuyên suốt cutscene biến hình.
	if _jarl.hurtbox != null:
		_saved_invulnerable = _jarl.hurtbox.invulnerable
		_jarl.hurtbox.invulnerable = true

	_jarl.velocity = Vector3.ZERO
	_jarl.extinguish_burn()
	if _viewer == null and _jarl.target != null:
		_viewer = _jarl.target
	if is_instance_valid(_viewer):
		var to_v := (_viewer.global_position - _jarl.global_position).slide(Vector3.UP)
		if to_v.length_squared() > 0.01:
			_jarl.face_instantly(to_v.normalized())

	var speed := maxf(_data.flex_anim_speed, 0.25)
	_clip_len = _anim.get_animation(CLIP_FLEX).length if (_anim != null and _anim.has_animation(CLIP_FLEX)) else 4.3
	if _anim != null and _anim.has_animation(CLIP_FLEX):
		_anim.play(CLIP_FLEX, 0.08)
		_anim.speed_scale = speed
		_anim.advance(0.0)

	var burst_t := clampf(_data.transform_burst_clip_time, 0.2, _clip_len - 0.2)
	_burst_triggered = false
	_eye_flare_triggered = false
	_clip_elapsed = 0.0
	_stage = Stage.FLEX_AND_ORBIT
	# Đưa khí quyển đấu trường về trạng thái Phase 1 ban đầu trước khi nén lực nổ biến hình (hỗ trợ phát preview lặp lại).
	_jarl.set_arena_phase2_ambience(false, 0.25)
	_jarl.set_arena_charge_dim(0.0)

	# Bắt đầu cụm tụ khí lạnh dưới chân gấu.
	_burst_fx = null
	if _jarl.ice_fx != null:
		_burst_fx = _jarl.ice_fx.spawn_phase2_burst_fx(_jarl)
		if _burst_fx != null:
			_burst_fx.begin_charge(_jarl.global_position, _data)

	_cam.start_for(_viewer, _jarl, _clip_len, burst_t, _data)
	_jarl.play_sfx(&"p2_flex_charge", 0.0, 0.0, 0.0, false)


func exit() -> void:
	if is_instance_valid(_jarl):
		_jarl.stop_sfx(&"p2_flex_charge")
	var was_cam_active := is_instance_valid(_cam) and _cam.is_active()
	_stage = Stage.IDLE
	if is_instance_valid(_cam):
		_cam.cancel()
	if was_cam_active and is_instance_valid(_jarl):
		_jarl.phase2_transform_camera_returned.emit()
	if is_instance_valid(_burst_fx) and not _burst_fx.has_burst_fired():
		_burst_fx.force_cancel()
	_burst_fx = null
	if is_instance_valid(_jarl):
		_jarl.set_arena_charge_dim(0.0)
		if _jarl.vfx != null:
			_jarl.vfx.clear_amber_eye_flare()
	if is_instance_valid(_anim):
		_anim.speed_scale = 1.0
	if is_instance_valid(_jarl) and _jarl.hurtbox != null:
		_jarl.hurtbox.invulnerable = _saved_invulnerable


func physics_update(delta: float) -> void:
	if _jarl == null or _stage == Stage.IDLE:
		return
	_jarl.apply_gravity(delta)
	_jarl.velocity.x = 0.0
	_jarl.velocity.z = 0.0
	_jarl.move_and_slide()

	if _stage != Stage.FLEX_AND_ORBIT:
		return

	var speed := maxf(_data.flex_anim_speed, 0.25)
	_clip_elapsed += delta * speed
	var clip_t := _clip_elapsed
	if _anim != null and _anim.current_animation == CLIP_FLEX:
		clip_t = maxf(_anim.current_animation_position, _clip_elapsed * 0.98)

	var burst_t := clampf(_data.transform_burst_clip_time, 0.2, _clip_len - 0.2)
	if not _burst_triggered:
		var charge_u := clampf(clip_t / maxf(burst_t, 0.1), 0.0, 1.0)
		if is_instance_valid(_burst_fx):
			_burst_fx.update_charge(charge_u)
		# Dìm sáng hậu cảnh đấu trường tăng dần ở 38% cuối trước cú nổ để độ tương phản "nén tối -> nổ sáng" cực mạnh.
		var dim_u := clampf((charge_u - 0.62) / 0.38, 0.0, 1.0)
		_jarl.set_arena_charge_dim(dim_u * dim_u * _data.charge_dim_strength)
		var lead := maxf(_data.eye_flare_lead_time, 0.0)
		if not _eye_flare_triggered and lead > 0.005 and clip_t >= burst_t - lead:
			_eye_flare_triggered = true
			if _jarl.vfx != null:
				_jarl.vfx.play_amber_eye_flare(lead + 0.16)
		if clip_t >= burst_t:
			_fire_instant_transform_burst()

	if is_instance_valid(_cam):
		_cam.update_at(clip_t, delta)

	if clip_t >= _clip_len - 0.03 or (_anim != null and _anim.current_animation != CLIP_FLEX and _clip_elapsed >= _clip_len * 0.85):
		if not _burst_triggered:
			_fire_instant_transform_burst()
		if _anim != null and _anim.has_animation(CLIP_IDLE):
			_anim.speed_scale = 1.0
			_anim.play(CLIP_IDLE, 0.14)
		_stage = Stage.CAMERA_FINISH
		if is_instance_valid(_cam):
			_cam.begin_finish_sequence()
		else:
			_on_camera_returned()


func _fire_instant_transform_burst() -> void:
	_burst_triggered = true
	_jarl.stop_sfx(&"p2_flex_charge")
	_jarl.play_sfx(&"p2_transform_burst", 0.0, 0.0, 0.0, false)
	# 1. Mở lại ánh sáng + chuyển ngay khí quyển đấu trường sang Lam Cobalt & bão tuyết xéo Phase 2!
	_jarl.set_arena_charge_dim(0.0)
	_jarl.set_arena_phase2_ambience(true, _data.arena_frost_transition_sec)
	# 2. Đổi tức thì 100% giáp băng pha lê lấp lánh + phụ kiện Phase 2 + nạp đầy thanh máu Phase 2 riêng!
	_jarl.activate_phase_two_form()
	# 3. Kích chớp nổ băng cực mạnh + mảnh giáp thép vỡ + sóng đóng băng sàn + 3 tầng sóng âm + rung màn hình & hitstop!
	if is_instance_valid(_burst_fx):
		_burst_fx.trigger_transform_burst(_jarl.global_position, _jarl.ice_fx, _data)
	elif _jarl.ice_fx != null:
		_burst_fx = _jarl.ice_fx.spawn_phase2_burst_fx(_jarl)
		if _burst_fx != null:
			_burst_fx.trigger_transform_burst(_jarl.global_position, _jarl.ice_fx, _data)
	if is_instance_valid(_cam):
		_cam.on_transform_burst()


func _ensure_camera() -> void:
	if is_instance_valid(_cam):
		return
	_cam = JarlPhase2Camera.new()
	_cam.name = &"JarlPhase2Camera"
	add_child(_cam)
	_cam.returned_to_player.connect(_on_camera_returned)


func _on_camera_returned() -> void:
	if _stage == Stage.IDLE:
		return
	_stage = Stage.IDLE
	if is_instance_valid(_jarl):
		if _jarl.hurtbox != null:
			_jarl.hurtbox.invulnerable = false
		_jarl.phase2_transform_camera_returned.emit()
		_jarl.finish_phase2_transform(_start_combat_after)
