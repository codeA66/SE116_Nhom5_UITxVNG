extends EnemyState
## Màn mở đầu Vân Hùng Linh Thủ:
## - Zoom camera cận cảnh lại gần Gấu
## - Chạy `Bear_Buff` gầm vang, trống gió Fujin sáng và tỏa sóng âm nhẹ (0 sát thương)
## - Trả camera về player rồi bắt đầu trận đấu!

enum Phase { ZOOM_IN, ROARING, ZOOM_OUT }

const ROAR_ANIM := &"Bear_Buff"
const ROAR_SPEED: float = 1.25
const RING_TIMES: Array[float] = [0.55, 1.05]

var _bear: WindBear
var _phase: Phase = Phase.ZOOM_IN
var _timer: float = 0.0
var _roar_duration: float = 1.9
var _rings_emitted: int = 0
var _using_cutscene: bool = false


func enter(_previous: StringName) -> void:
	_bear = enemy as WindBear
	_phase = Phase.ZOOM_IN
	_timer = 0.0
	_rings_emitted = 0
	_using_cutscene = false
	_bear.velocity.x = 0.0
	_bear.velocity.z = 0.0
	_bear.fx.hide_telegraph()
	_bear.hurtbox.invulnerable = true

	if _bear.has_target():
		var toward := (_bear.target.global_position - _bear.global_position).slide(Vector3.UP)
		if toward.length_squared() > 0.001:
			_bear.face_instantly(toward.normalized())

	var anim := _bear.animation_player()
	var raw_len := anim.get_animation(ROAR_ANIM).length if anim.has_animation(ROAR_ANIM) else 3.0
	_roar_duration = clampf(raw_len / ROAR_SPEED, 1.5, 2.5)
	_bear.play_anim(&"Idle")

	var viewer := _bear.resolve_viewer_player()
	var cut := _bear.introduction
	if viewer != null and cut != null and cut.data != null and get_viewport().get_camera_3d() != null:
		_using_cutscene = true
		cut.data.shot_offset = _bear.compute_clear_camera_offset(_bear.intro_base_offset, cut.data.look_height)
		cut.hold_indefinitely = true
		if not cut.shot_reached.is_connected(_on_shot_reached):
			cut.shot_reached.connect(_on_shot_reached, CONNECT_ONE_SHOT)
		if not cut.finished.is_connected(_on_cutscene_finished):
			cut.finished.connect(_on_cutscene_finished, CONNECT_ONE_SHOT)
		cut.play_for(viewer)
	else:
		_begin_roar()


func exit() -> void:
	if _bear == null:
		return
	_bear.hurtbox.invulnerable = false
	_bear.vfx.set_roar_vortex_active(false)
	_bear.vfx.set_fujin_charge(0.0)
	var cut := _bear.introduction
	if cut != null:
		if cut.shot_reached.is_connected(_on_shot_reached):
			cut.shot_reached.disconnect(_on_shot_reached)
		if cut.finished.is_connected(_on_cutscene_finished):
			cut.finished.disconnect(_on_cutscene_finished)
		if cut.is_processing():
			cut.cancel_playback()


func physics_update(delta: float) -> void:
	_bear.apply_gravity(delta)
	_bear.velocity.x = 0.0
	_bear.velocity.z = 0.0
	_bear.move_and_slide()

	if _phase != Phase.ROARING:
		return
	_timer += delta

	while _rings_emitted < RING_TIMES.size() and _timer >= RING_TIMES[_rings_emitted]:
		_emit_soundwave_ring(_rings_emitted)
		_rings_emitted += 1

	var glow := sin(clampf(_timer / _roar_duration, 0.0, 1.0) * PI)
	_bear.vfx.set_fujin_charge(0.35 + 1.15 * glow)

	if _timer >= _roar_duration:
		_finish_roar()


func _on_shot_reached() -> void:
	if _phase == Phase.ZOOM_IN:
		_begin_roar()


func _begin_roar() -> void:
	_phase = Phase.ROARING
	_timer = 0.0
	_rings_emitted = 0
	_bear.start_boss_music()
	_bear.play_sfx(&"intro_roar")
	_bear.play_action(ROAR_ANIM, ROAR_SPEED, 0.10)
	_bear.vfx.set_roar_vortex_active(true)


func _emit_soundwave_ring(index: int) -> void:
	ScreenShake.add_trauma(0.18 if index == 0 else 0.10)
	var col_a := Color(0.16, 0.92, 0.84, 1.0) if index % 2 == 0 else Color(0.95, 0.98, 0.96, 1.0)
	var col_b := Color(0.98, 0.90, 0.56, 1.0)
	# Vòng sóng âm nhẹ mở màn: damage = 0, knockback = 0.
	_bear.fx.spawn_shockwave_ring(
		_bear.global_position + Vector3(0.0, 0.55, 0.0),
		1.35, 9.5, 13.0, 0.65, 0.95, 0, 0.0, col_a, col_b
	)


func _finish_roar() -> void:
	_phase = Phase.ZOOM_OUT
	_bear.vfx.set_roar_vortex_active(false)
	_bear.vfx.set_fujin_charge(0.0)
	if _using_cutscene and _bear.introduction != null and _bear.introduction.is_processing():
		_bear.introduction.release_hold()
	else:
		_on_cutscene_finished()


func _on_cutscene_finished() -> void:
	if _bear == null or _bear.is_dead():
		return
	_bear.mark_introduced()
	_bear.finish_special_state()
