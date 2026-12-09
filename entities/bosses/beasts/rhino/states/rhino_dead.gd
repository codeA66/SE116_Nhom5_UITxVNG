extends EnemyState
## Trạng thái chết của Phong Tê Cổ Đại:
## 1) Zoom camera cận cảnh và chạy hết animation `Dead` (xác vẫn giữ collision).
## 2) Trả camera về player, báo kết thúc trận (rơi chìa/mở cổng), tiếp tục giữ collision xác đúng 3.0 giây.
## 3) Sau 3.0 giây: tắt collision, làm xác mờ tan từ từ kèm các tia sáng xanh-trắng bay lên trời rồi xóa node.

enum Phase { PLAYING_DEAD, CORPSE_SOLID, DISSOLVING }

const DEAD_ANIM := &"Dead"
const STREAK_TAIL_BUFFER: float = 0.55

var _rhino: WindRhino
var _phase: Phase = Phase.PLAYING_DEAD
var _timer: float = 0.0
var _dead_duration: float = 1.4
var _saved_body_layer: int = 0
var _saved_hurt_layer: int = 0
var _death_zoom_started: bool = false


func enter(_previous: StringName) -> void:
	_rhino = enemy as WindRhino
	_phase = Phase.PLAYING_DEAD
	_timer = 0.0
	_death_zoom_started = false
	_saved_body_layer = _rhino.collision_layer
	_saved_hurt_layer = _rhino.hurtbox.collision_layer

	_rhino.cancel_introduction()
	_rhino.stop_all_sfx()
	_rhino.fx.clear_all()
	_rhino.vfx.set_charge_vfx_active(false)
	_rhino.vfx.set_charge_intensity(0.0)
	_rhino.hitbox.cancel()
	_rhino.hurtbox.set_deferred(&"monitorable", false)
	_rhino.hurtbox.set_deferred(&"collision_layer", 0)
	_rhino.set_dormant(true)
	if _rhino.wind_receiver != null:
		_rhino.wind_receiver.enabled = false
	_rhino.external_forces_enabled = false
	_rhino.velocity = Vector3.ZERO
	# Giữ nguyên collision_layer thân để xác vẫn có va chạm trong 3 giây sau khi animation Dead chạy xong.

	var anim := _rhino.animation_player()
	_dead_duration = anim.get_animation(DEAD_ANIM).length if anim.has_animation(DEAD_ANIM) else 1.4
	_dead_duration = maxf(_dead_duration, 0.45)
	_rhino.play_action(DEAD_ANIM, 1.0, 0.08)
	_rhino.play_sfx(&"death")
	# Chạy chậm 0.5x trong lúc zoom cận cảnh và diễn animation Dead để tăng sức nặng pha hạ boss.
	HitStop.begin_cinematic(self, clampf(_rhino.true_death_time_scale, 0.15, 1.0))

	var viewer := _rhino.resolve_viewer_player()
	var cut := _rhino.death_framing
	if viewer != null and cut != null and cut.data != null and get_viewport().get_camera_3d() != null:
		_death_zoom_started = true
		cut.data.shot_offset = _rhino.compute_clear_camera_offset(_rhino.death_base_offset, cut.data.look_height)
		# Camera cutscene chạy theo thời gian thực để cú zoom mượt mà không bị chậm theo slow-motion.
		cut.unscaled_time = true
		cut.hold_indefinitely = true
		cut.play_for(viewer)


func exit() -> void:
	HitStop.end_cinematic(self)
	if _rhino == null:
		return
	_rhino.stop_sfx(&"death")
	_rhino.stop_sfx(&"dissolve")
	if _rhino.death_framing != null and _rhino.death_framing.is_processing():
		_rhino.death_framing.cancel_playback()
	# Phục hồi collision/hurtbox khi kết thúc chế độ preview trong AnimationLab (Menu O)
	if _saved_body_layer != 0:
		_rhino.set_deferred(&"collision_layer", _saved_body_layer)
	if _saved_hurt_layer != 0:
		_rhino.hurtbox.set_deferred(&"monitorable", true)
		_rhino.hurtbox.set_deferred(&"collision_layer", _saved_hurt_layer)
	_rhino.external_forces_enabled = true


func physics_update(delta: float) -> void:
	_rhino.apply_gravity(delta)
	_rhino.velocity.x = 0.0
	_rhino.velocity.z = 0.0
	_rhino.move_and_slide()
	_timer += delta

	match _phase:
		Phase.PLAYING_DEAD:
			if _timer >= _dead_duration:
				_begin_corpse_solid()

		Phase.CORPSE_SOLID:
			if _timer >= _rhino.get_corpse_solid_duration():
				_begin_dissolve()

		Phase.DISSOLVING:
			if _timer >= _rhino.get_corpse_dissolve_duration() + STREAK_TAIL_BUFFER:
				if _rhino.is_previewing_move():
					_rhino.finish_death_preview()
				else:
					_rhino.queue_free()


func _begin_corpse_solid() -> void:
	_phase = Phase.CORPSE_SOLID
	_timer = 0.0
	HitStop.end_cinematic(self)
	if _death_zoom_started and _rhino.death_framing != null and _rhino.death_framing.is_processing():
		_rhino.death_framing.release_hold()
	_rhino.notify_death_presented()


func _begin_dissolve() -> void:
	_phase = Phase.DISSOLVING
	_timer = 0.0
	# Hết 3 giây giữ xác: gỡ collision để người chơi đi qua được, đồng thời cho xác tan thành tia sáng xanh-trắng bay lên trời.
	_rhino.set_deferred(&"collision_layer", 0)
	_rhino.vfx.begin_corpse_dissolve(_rhino.get_corpse_dissolve_duration())
	_rhino.play_sfx(&"dissolve")
