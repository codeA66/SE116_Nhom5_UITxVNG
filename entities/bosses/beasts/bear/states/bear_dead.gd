extends EnemyState
## Trạng thái chết của Vân Hùng Linh Thủ:
## 1) Zoom camera cận cảnh và chạy animation `Bear_Death` (ngược từ đứng -> gục xuống do clip gốc ngược chiều)
## 2) Trả camera về player và báo kết thúc trận (`died` -> rơi ấn/mở cổng như gấu cũ)
## 3) Giữ xác ngắn rồi tan biến thành tia sáng gió xanh-trắng.

enum Phase { PLAYING_DEAD, CORPSE_SOLID, DISSOLVING }

const DEAD_ANIM := &"Bear_Death"
## Clip Bear_Death trong glb từ 6.375 (đứng thẳng) lăn gục xuống ~3.60 (nằm gục hẳn trên sàn).
const COLLAPSE_STOP_CLIP_TIME: float = 3.60
const COLLAPSE_SPEED: float = -1.85
const CORPSE_SOLID_TIME: float = 1.6
const CORPSE_DISSOLVE_TIME: float = 1.4
const STREAK_TAIL_BUFFER: float = 0.45

var _bear: WindBear
var _anim: AnimationPlayer
var _phase: Phase = Phase.PLAYING_DEAD
var _timer: float = 0.0
var _saved_body_layer: int = 0
var _saved_hurt_layer: int = 0
var _death_zoom_started: bool = false


func enter(_previous: StringName) -> void:
	_bear = enemy as WindBear
	_anim = _bear.animation_player()
	_phase = Phase.PLAYING_DEAD
	_timer = 0.0
	_death_zoom_started = false
	_saved_body_layer = _bear.collision_layer
	_saved_hurt_layer = _bear.hurtbox.collision_layer

	_bear.stop_boss_music()
	_bear.cancel_introduction()
	_bear.fx.clear_all()
	_bear.vfx.set_roar_vortex_active(false)
	_bear.vfx.set_fujin_charge(0.0)
	_bear.vfx.set_claw_charge(0.0)
	_bear.hitbox.cancel()
	_bear.hurtbox.set_deferred(&"monitorable", false)
	_bear.hurtbox.set_deferred(&"collision_layer", 0)
	_bear.set_dormant(true)
	if _bear.wind_receiver != null:
		_bear.wind_receiver.enabled = false
	_bear.external_forces_enabled = false
	_bear.velocity = Vector3.ZERO

	if _anim != null and _anim.has_animation(DEAD_ANIM):
		var clip_len := _anim.get_animation(DEAD_ANIM).length
		_anim.play(DEAD_ANIM, 0.08, COLLAPSE_SPEED, true)
		_anim.seek(maxf(clip_len - 0.01, 0.0), true)

	_bear.play_sfx(&"death_fall")
	HitStop.begin_cinematic(self, clampf(_bear.true_death_time_scale, 0.15, 1.0))

	var viewer := _bear.resolve_viewer_player()
	var cut := _bear.death_framing
	if viewer != null and cut != null and cut.data != null and get_viewport().get_camera_3d() != null:
		_death_zoom_started = true
		cut.data.shot_offset = _bear.compute_clear_camera_offset(_bear.death_base_offset, cut.data.look_height)
		cut.unscaled_time = true
		cut.hold_indefinitely = true
		cut.play_for(viewer)


func exit() -> void:
	HitStop.end_cinematic(self)
	if _anim != null:
		_anim.speed_scale = 1.0
	if _bear == null:
		return
	if _bear.death_framing != null and _bear.death_framing.is_processing():
		_bear.death_framing.cancel_playback()
	if _saved_body_layer != 0:
		_bear.set_deferred(&"collision_layer", _saved_body_layer)
	if _saved_hurt_layer != 0:
		_bear.hurtbox.set_deferred(&"monitorable", true)
		_bear.hurtbox.set_deferred(&"collision_layer", _saved_hurt_layer)
	_bear.external_forces_enabled = true


func physics_update(delta: float) -> void:
	_bear.apply_gravity(delta)
	_bear.velocity.x = 0.0
	_bear.velocity.z = 0.0
	_bear.move_and_slide()
	_timer += delta

	match _phase:
		Phase.PLAYING_DEAD:
			var cur_pos := _anim.current_animation_position if _anim != null and _anim.current_animation == DEAD_ANIM else 0.0
			if _anim == null or not _anim.has_animation(DEAD_ANIM):
				if _timer >= 1.2:
					_begin_corpse_solid()
			elif cur_pos <= COLLAPSE_STOP_CLIP_TIME or not _anim.is_playing() or _timer >= 2.6:
				_anim.pause()
				_begin_corpse_solid()

		Phase.CORPSE_SOLID:
			if _timer >= CORPSE_SOLID_TIME:
				_begin_dissolve()

		Phase.DISSOLVING:
			if _timer >= CORPSE_DISSOLVE_TIME + STREAK_TAIL_BUFFER:
				if _bear.is_previewing_move():
					_bear.finish_death_preview()
				else:
					_bear.queue_free()


func _begin_corpse_solid() -> void:
	_phase = Phase.CORPSE_SOLID
	_timer = 0.0
	HitStop.end_cinematic(self)
	if _death_zoom_started and _bear.death_framing != null and _bear.death_framing.is_processing():
		_bear.death_framing.release_hold()
	_bear.notify_death_presented()


func _begin_dissolve() -> void:
	_phase = Phase.DISSOLVING
	_timer = 0.0
	_bear.play_sfx(&"spirit_ascend")
	_bear.set_deferred(&"collision_layer", 0)
	_bear.vfx.begin_corpse_dissolve(CORPSE_DISSOLVE_TIME)
