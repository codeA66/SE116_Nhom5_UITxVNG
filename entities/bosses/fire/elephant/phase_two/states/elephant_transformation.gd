extends EnemyState
## Trạng thái biến hình sang Phase 2 của Voi Chiến: giữ bất tử suốt cutscene và chuyển sang combat Phase 2.

var _elephant: WarElephant


func enter(_previous: StringName) -> void:
	_elephant = enemy as WarElephant
	_elephant.hitbox.cancel()
	if _elephant.lava != null:
		_elephant.lava.clear()
	_elephant.velocity = Vector3.ZERO
	_elephant.hurtbox.invulnerable = true
	_elephant.offscreen_sleep_blockers_changed.emit()
	if _elephant.phase == null:
		state_machine.transition_to(IDLE)
		return
	if not _elephant.phase.finished.is_connected(_on_transform_finished):
		_elephant.phase.finished.connect(_on_transform_finished, CONNECT_ONE_SHOT)
	_elephant.phase.preview(_elephant.target as Player)


func exit() -> void:
	if _elephant != null:
		_elephant.hurtbox.invulnerable = false
		_elephant.offscreen_sleep_blockers_changed.emit()
		if _elephant.phase != null and _elephant.phase.finished.is_connected(_on_transform_finished):
			_elephant.phase.finished.disconnect(_on_transform_finished)


func physics_update(delta: float) -> void:
	_elephant.apply_gravity(delta)
	_elephant.move_toward_direction(Vector3.ZERO, delta)


func _on_transform_finished() -> void:
	if _elephant != null and _elephant.has_target() and state_machine.has_state(_elephant.chase_state):
		state_machine.transition_to(_elephant.chase_state)
	else:
		state_machine.transition_to(IDLE)
