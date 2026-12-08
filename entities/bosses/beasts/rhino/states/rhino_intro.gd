extends EnemyState
## Trạng thái mở màn của Phong Tê Cổ Đại:
## - Zoom camera lại gần Tê Giác
## - Chạy animation `shout` kèm các vòng sóng âm gió vang ra (không gây sát thương)
## - Trả camera về player rồi lập tức vào đòn húc đầu tiên!

enum Phase { ZOOM_IN, SHOUTING, ZOOM_OUT }

const SHOUT_ANIM := &"shout"
const SHOUT_SPEED: float = 1.85
const RING_TIMES: Array[float] = [0.18, 0.62, 1.12]

var _rhino: WindRhino
var _phase: Phase = Phase.ZOOM_IN
var _timer: float = 0.0
var _shout_duration: float = 1.2
var _rings_emitted: int = 0
var _using_cutscene: bool = false


func enter(_previous: StringName) -> void:
	_rhino = enemy as WindRhino
	_rhino.start_boss_music()
	_phase = Phase.ZOOM_IN
	_timer = 0.0
	_rings_emitted = 0
	_using_cutscene = false
	_rhino.velocity.x = 0.0
	_rhino.velocity.z = 0.0
	_rhino.fx.hide_telegraph()
	_rhino.vfx.set_charge_vfx_active(false)
	_rhino.hurtbox.invulnerable = true

	if _rhino.has_target():
		var toward := (_rhino.target.global_position - _rhino.global_position).slide(Vector3.UP)
		if toward.length_squared() > 0.001:
			_rhino.face_instantly(toward.normalized())

	var anim := _rhino.animation_player()
	var raw_len := anim.get_animation(SHOUT_ANIM).length if anim.has_animation(SHOUT_ANIM) else 2.2
	_shout_duration = clampf(raw_len / SHOUT_SPEED, 1.2, 2.6)
	_rhino.play_anim(&"Idle")

	var viewer := _rhino.resolve_viewer_player()
	var cut := _rhino.introduction
	if viewer != null and cut != null and cut.data != null and get_viewport().get_camera_3d() != null:
		_using_cutscene = true
		cut.data.shot_offset = _rhino.compute_clear_camera_offset(_rhino.intro_base_offset, cut.data.look_height)
		cut.hold_indefinitely = true
		if not cut.shot_reached.is_connected(_on_shot_reached):
			cut.shot_reached.connect(_on_shot_reached, CONNECT_ONE_SHOT)
		if not cut.finished.is_connected(_on_cutscene_finished):
			cut.finished.connect(_on_cutscene_finished, CONNECT_ONE_SHOT)
		cut.play_for(viewer)
	else:
		# Chế độ headless / không có Player camera vẫn diễn đủ nhịp gầm rồi húc ngay.
		_begin_shout()


func exit() -> void:
	if _rhino == null:
		return
	_rhino.stop_sfx(&"roar")
	_rhino.hurtbox.invulnerable = false
	_rhino.vfx.set_charge_intensity(0.0)
	var cut := _rhino.introduction
	if cut != null:
		if cut.shot_reached.is_connected(_on_shot_reached):
			cut.shot_reached.disconnect(_on_shot_reached)
		if cut.finished.is_connected(_on_cutscene_finished):
			cut.finished.disconnect(_on_cutscene_finished)
		if cut.is_processing():
			cut.cancel_playback()


func physics_update(delta: float) -> void:
	_rhino.apply_gravity(delta)
	_rhino.velocity.x = 0.0
	_rhino.velocity.z = 0.0
	_rhino.move_and_slide()

	if _phase != Phase.SHOUTING:
		return
	_timer += delta

	# Phát chuỗi vòng sóng âm gió đồng tâm vang ra (damage = 0, knockback = 0)
	while _rings_emitted < RING_TIMES.size() and _timer >= RING_TIMES[_rings_emitted]:
		_emit_soundwave_ring(_rings_emitted)
		_rings_emitted += 1

	var glow := sin(clampf(_timer / _shout_duration, 0.0, 1.0) * PI)
	_rhino.vfx.set_charge_intensity(0.25 + 1.1 * glow)

	if _timer >= _shout_duration:
		_finish_shout()


func _on_shot_reached() -> void:
	if _phase == Phase.ZOOM_IN:
		_begin_shout()


func _begin_shout() -> void:
	_phase = Phase.SHOUTING
	_timer = 0.0
	_rings_emitted = 0
	_rhino.play_action(SHOUT_ANIM, SHOUT_SPEED, 0.08)
	_rhino.play_sfx(&"roar")
	_rhino.fx.spawn_wall_impact_explosion(
		_rhino.global_position + _rhino.forward_flat() * 1.4 + Vector3.UP * 1.2,
		_rhino.forward_flat(),
		Color(0.14, 0.94, 0.94, 1.0), Color(0.92, 1.0, 1.0, 1.0)
	)


func _emit_soundwave_ring(index: int) -> void:
	ScreenShake.add_trauma(0.22 if index == 0 else 0.12)
	var col_a := Color(0.14, 0.94, 0.94, 1.0) if index % 2 == 0 else Color(0.88, 1.0, 1.0, 1.0)
	var col_b := Color(0.92, 1.0, 1.0, 1.0) if index % 2 == 0 else Color(0.16, 0.92, 0.94, 1.0)
	# Vòng sóng âm tỏa cao ngang đầu/thân kết hợp vòng sát sàn, hoàn toàn không gây sát thương.
	_rhino.fx.spawn_shockwave_ring(
		_rhino.global_position + Vector3(0.0, 0.65, 0.0),
		1.15, 11.5, 16.5, 0.75, 1.15, 0, 0.0, col_a, col_b
	)


func _finish_shout() -> void:
	_phase = Phase.ZOOM_OUT
	_rhino.vfx.set_charge_intensity(0.0)
	if _using_cutscene and _rhino.introduction != null and _rhino.introduction.is_processing():
		_rhino.introduction.release_hold()
	else:
		_on_cutscene_finished()


func _on_cutscene_finished() -> void:
	if _rhino == null or _rhino.is_dead():
		return
	if _rhino.is_previewing_move():
		_rhino.complete_skill(null, true, true)
		return
	_rhino.mark_introduced()
	# Sau intro shout thì húc ngay lập tức!
	if not _rhino.begin_charge_attack():
		state_machine.transition_to(&"RhinoRestWalk")
