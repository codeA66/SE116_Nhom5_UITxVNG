extends EnemyState
## Biến hình sang Phase 3 của Pyralon (Thái Dương Hỏa Thần):
## bật bất tử suốt cutscene, nạp lại 15 HP Phase 3 và nối thẳng vào Đòn 1 (Mưa lông vàng 6s) không ngắt nhịp.

var _bird: Pyralon
var _done: bool = false


func _ready() -> void:
	super()
	_bird = enemy as Pyralon
	_connect_phase_three()


func _connect_phase_three() -> void:
	var p3 := _get_phase_three()
	if p3 != null and not p3.finished.is_connected(_on_transform_finished):
		p3.finished.connect(_on_transform_finished)


func _get_phase_three() -> PyralonPhaseThree:
	if _bird == null:
		return null
	if _bird.phase_three != null:
		return _bird.phase_three
	return _bird.get_node_or_null(^"PhaseThree") as PyralonPhaseThree


func enter(_previous: StringName) -> void:
	_done = false
	_bird.hitbox.cancel()
	_bird.field.clear()
	_bird.velocity = Vector3.ZERO
	_bird.set_air_pose(false)
	_bird.hurtbox.invulnerable = true
	_bird.start_boss_music(2)
	_bird.global_position = _bird.field.floor_at(_bird.global_position)
	_bird.reset_physics_interpolation()

	var squash := _bird.get_node_or_null(^"SquashStretch") as SquashStretchComponent
	if squash:
		squash.reset_scale()
		squash.call_deferred(&"reset_scale")

	var viewer := _bird.target as Player
	if viewer == null:
		viewer = get_tree().get_first_node_in_group(&"player") as Player
	_connect_phase_three()
	var p3 := _get_phase_three()
	if p3 != null:
		p3.preview_transform(viewer)
	else:
		_on_transform_finished()


func exit() -> void:
	if _bird != null and _bird.phase_three != null and not _done:
		_bird.phase_three.cancel_preview()


func physics_update(delta: float) -> void:
	_bird.apply_gravity(delta)
	_bird.velocity.x = 0.0
	_bird.velocity.z = 0.0
	_bird.pose.update_bones()
	if _done:
		_finish_transform()


func _on_transform_finished() -> void:
	if state_machine.current_state != self:
		return
	_done = true
	_finish_transform()


func _finish_transform() -> void:
	if not is_inside_tree() or not is_instance_valid(_bird) or not _bird.is_inside_tree() or state_machine.current_state != self:
		return
	_bird.global_position = _bird.get_p3_arena_center()
	_bird.lock_p3_gate_facing()
	_bird.reset_physics_interpolation()
	if _bird.phase_three != null and not _bird.phase_three.is_in_phase_three:
		_bird.phase_three.set_phase_three_form(true, true)
	# Vừa nổ Super Saiyan ở cuối cutscene -> nối thẳng sang giai đoạn STORM của Đòn 1 mà không lặp lại nhịp Co X.
	_bird.mark_p3_skip_opening_coil(true)
	_bird.hurtbox.invulnerable = false
	var next_state := _bird.get_current_p3_move_state()
	state_machine.transition_to(next_state if state_machine.has_state(next_state) else &"PyralonP3FeatherStorm")
