class_name JarlTrueDeath
extends EnemyState
## Trạng thái chết thật của Frostguard Jarl (zoom camera gần boss + slow-motion):
## Phá tan vũ khí băng & tắt hào quang Phase 2, phát animation General/Death_A,
## giữ nguyên xác nằm trên sàn (General/Death_A_Pose), trả camera về Player rồi rơi loot & mở cổng.

enum Stage { DYING, SETTLE_HOLD, SETTLED }

const DEATH_CLIP := &"General/Death_A"
const DEATH_POSE_CLIP := &"General/Death_A_Pose"
const SETTLE_PAUSE: float = 0.35
const DEATH_TIME_SCALE: float = 0.55

var _jarl: FrostguardJarl
var _death_framing: CameraCutscene
var _death_shot_offset: Vector3 = Vector3(3.6, 2.7, 5.2)
var _stage: Stage = Stage.DYING
var _timer: float = 0.0
var _clip_len: float = 1.67


func _ready() -> void:
	super()
	_jarl = enemy as FrostguardJarl
	_death_framing = _jarl.get_node_or_null(^"DeathFraming") as CameraCutscene
	if _death_framing != null and _death_framing.data != null:
		_death_shot_offset = _death_framing.data.shot_offset


func enter(_previous: StringName) -> void:
	if _jarl == null:
		_jarl = enemy as FrostguardJarl
	if _jarl == null:
		return

	_stage = Stage.DYING
	_timer = 0.0
	_jarl.velocity = Vector3.ZERO
	_jarl.external_forces_enabled = false
	_jarl.clear_hit_flash_overlay()
	_jarl.extinguish_burn()

	if _jarl.hitbox != null:
		_jarl.hitbox.cancel()
	if _jarl.hurtbox != null:
		_jarl.hurtbox.invulnerable = true
		_jarl.hurtbox.set_deferred(&"monitorable", false)
	if _jarl.ice_fx != null:
		_jarl.ice_fx.cancel_all(true)

	if _jarl.vfx != null:
		if _jarl.vfx.get_weapon_mode() != FrostguardJarlVfx.WeaponMode.NONE:
			_jarl.vfx.shatter_weapon(_jarl.ice_fx, 18, 5.5)
		_jarl.vfx.set_weapon_mode(FrostguardJarlVfx.WeaponMode.NONE, false)
		_jarl.vfx.clear_amber_eye_flare()
		_jarl.vfx.clear_phase2_blink_fx()
		_jarl.vfx.clear_bone_pose_overrides()
		_jarl.vfx.clear_bone_pose_offsets()
		_jarl.vfx.set_phase2_ambient_fx_visible(false)
		var halo := _jarl.vfx.get_phase2_halo_mesh()
		if is_instance_valid(halo):
			halo.visible = false

	var restore_sec := _jarl.phase2_data.arena_calm_restore_sec if _jarl.phase2_data != null else 1.6
	_jarl.set_arena_phase2_ambience(false, restore_sec)
	_jarl.model.show()

	var anim := _jarl.animation_player()
	_clip_len = 1.67
	if anim != null and anim.has_animation(DEATH_CLIP):
		var clip := anim.get_animation(DEATH_CLIP)
		clip.loop_mode = Animation.LOOP_NONE
		anim.speed_scale = 1.0
		anim.play(DEATH_CLIP, 0.14)
		_clip_len = maxf(clip.length, 0.8)

	_jarl.play_sfx(&"death_collapse", 0.0, 0.0, 0.0, false)
	HitStop.begin_cinematic(self, DEATH_TIME_SCALE)
	_start_death_zoom()


func exit() -> void:
	HitStop.end_cinematic(self)
	if _death_framing != null and _death_framing.is_processing():
		_death_framing.cancel_playback()
	if is_instance_valid(_jarl):
		var anim := _jarl.animation_player()
		if anim != null:
			anim.speed_scale = 1.0


func physics_update(delta: float) -> void:
	if not is_instance_valid(_jarl):
		return
	_jarl.apply_gravity(delta)
	_jarl.velocity.x = 0.0
	_jarl.velocity.z = 0.0
	if _stage == Stage.SETTLED:
		return

	_timer += delta
	if _stage == Stage.DYING:
		var anim := _jarl.animation_player()
		var anim_done := anim == null or not anim.is_playing()
		if _timer >= _clip_len or anim_done:
			_stage = Stage.SETTLE_HOLD
			_timer = 0.0
			_lock_corpse_pose(anim)
	elif _stage == Stage.SETTLE_HOLD:
		if _timer >= SETTLE_PAUSE:
			_finish_settled()


func _lock_corpse_pose(anim: AnimationPlayer) -> void:
	if anim == null:
		return
	if anim.has_animation(DEATH_POSE_CLIP):
		anim.play(DEATH_POSE_CLIP, 0.0)
		anim.seek(0.0, true)
	elif anim.has_animation(DEATH_CLIP):
		anim.seek(_clip_len, true)
	anim.pause()


func _start_death_zoom() -> void:
	if _death_framing == null or _death_framing.data == null or get_viewport().get_camera_3d() == null:
		return
	var viewer := _jarl.target as Player
	if viewer == null:
		viewer = get_tree().get_first_node_in_group(&"player") as Player
	if viewer == null:
		return
	var forward := _jarl.model.global_basis.z.slide(Vector3.UP)
	if forward.length_squared() < 0.01:
		forward = Vector3.BACK
	else:
		forward = forward.normalized()
	var right := Vector3.UP.cross(forward).normalized()
	_death_framing.data.shot_offset = right * _death_shot_offset.x + Vector3.UP * _death_shot_offset.y + forward * _death_shot_offset.z
	_death_framing.unscaled_time = true
	_death_framing.hold_indefinitely = true
	_death_framing.play_for(viewer)


func _finish_settled() -> void:
	_stage = Stage.SETTLED
	HitStop.end_cinematic(self)
	if _death_framing != null and _death_framing.is_processing():
		_death_framing.release_hold()
	_lock_corpse_pose(_jarl.animation_player())
	# Tắt va chạm thân để Player không bị vướng xác, nhưng giữ nguyên mô hình gấu nằm trên sàn.
	var body_col := _jarl.get_node_or_null(^"CollisionShape3D") as CollisionShape3D
	if body_col != null:
		body_col.set_deferred(&"disabled", true)
	_jarl.set_physics_process(false)
	_jarl.finish_true_death_rewards()
