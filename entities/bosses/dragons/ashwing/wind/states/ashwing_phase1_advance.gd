class_name AshwingPhase1Advance
extends EnemyState
## Vòng lặp AI Phase 1 của Rồng Ashwing: 2s đi bộ cực chậm hướng về Player -> 1s đứng im -> chọn ngẫu nhiên 1 trong 5 đòn (không lặp đòn vừa dùng).

var _drake: AshwingDrake
var _walk_left: float = 2.0
var _idle_left: float = 1.0


func enter(_previous: StringName) -> void:
	_drake = enemy as AshwingDrake
	var d := _drake.phase1_data
	_walk_left = d.slow_walk_duration if d != null else 2.0
	_idle_left = d.idle_pause_duration if d != null else 1.0
	if _drake.wind_field != null:
		_drake.wind_field.ensure_arena_bounds()


func exit() -> void:
	if is_instance_valid(_drake):
		_drake.restore_move_speed()


func physics_update(delta: float) -> void:
	if _drake == null or _drake.is_dead():
		return
	if _drake.is_phase_two():
		state_machine.transition_to(&"AshwingPhase2Advance")
		return
	if _drake.is_previewing_move():
		_drake.velocity.x = 0.0
		_drake.velocity.z = 0.0
		_drake.apply_gravity(delta)
		return
	if _drake.intro != null and _drake.intro.is_playing_intro():
		_drake.velocity = Vector3.ZERO
		return
	if _drake.cyclone_surge != null and _drake.cyclone_surge.is_previewing():
		_drake.velocity.x = 0.0
		_drake.velocity.z = 0.0
		_drake.apply_gravity(delta)
		return

	_drake.reacquire_target()
	if not _drake.has_target():
		state_machine.transition_to(IDLE)
		return
	_drake.apply_gravity(delta)

	var d := _drake.phase1_data
	if _walk_left > 0.0:
		_walk_left -= delta
		_drake.movement.max_speed = d.slow_walk_speed
		var offset := (_drake.target.global_position - _drake.global_position).slide(Vector3.UP)
		var dist := offset.length()
		var dir := offset / dist if dist > 0.05 else _drake.get_facing_direction()
		_drake.turn_toward_target(delta, 0.55)
		if dist > _drake.wildlife.approach_stop_distance:
			_drake.move_toward_direction(dir, delta)
			_drake.play_anim(ANIM_WALK)
		else:
			_drake.move_toward_direction(Vector3.ZERO, delta)
			_drake.play_anim(ANIM_IDLE)
		return

	_drake.restore_move_speed()
	_drake.move_toward_direction(Vector3.ZERO, delta)
	_drake.play_anim(ANIM_IDLE)
	if _idle_left > 0.0:
		_idle_left -= delta
		if _idle_left > 0.0:
			return

	var next_state := _drake.choose_phase1_move()
	if not next_state.is_empty():
		state_machine.transition_to(next_state)
