class_name AshwingPhaseTransition
extends EnemyState
## Trạng thái chuyển pha 1 -> pha 2 thực chiến của Rồng Gió Ashwing (chạy Cyclone Surge rồi vào AshwingPhase2Advance).

var _drake: AshwingDrake
var _waiting_finish: bool = false


func enter(_previous: StringName) -> void:
	_drake = enemy as AshwingDrake
	_waiting_finish = true
	_drake.cancel_phase1_attacks(true)
	if _drake.wing_gust != null:
		_drake.wing_gust.stop()
	_drake.set_airborne(false)
	_drake.model.position = Vector3.ZERO
	_drake.model.scale = Vector3.ONE
	_drake.model.visible = true
	_drake._set_overlay(null)
	_drake.velocity = Vector3.ZERO
	if _drake.hitbox != null:
		_drake.hitbox.cancel()
	if _drake.hurtbox != null:
		_drake.hurtbox.invulnerable = true
	if _drake.wind_field != null:
		_drake.wind_field.ensure_arena_bounds()
		_drake.global_position = _drake.wind_field.clamp_to_arena(_drake.global_position, 1.4)
	if is_instance_valid(_drake.target):
		var to_p := (_drake.target.global_position - _drake.global_position).slide(Vector3.UP)
		if to_p.length_squared() > 0.01:
			_drake.face_instantly(to_p.normalized())
	if _drake.cyclone_surge != null:
		if not _drake.cyclone_surge.finished.is_connected(_on_surge_finished):
			_drake.cyclone_surge.finished.connect(_on_surge_finished, CONNECT_ONE_SHOT)
		_drake.cyclone_surge.begin_combat_transition(_drake.target as Player)
	else:
		_on_surge_finished()


func exit() -> void:
	_waiting_finish = false
	if is_instance_valid(_drake):
		_drake._phase_two_transforming = false
		if _drake.hurtbox != null and not _drake.encounter_complete:
			_drake.hurtbox.invulnerable = false
		if _drake.cyclone_surge != null and _drake.cyclone_surge.finished.is_connected(_on_surge_finished):
			_drake.cyclone_surge.finished.disconnect(_on_surge_finished)


func physics_update(delta: float) -> void:
	if _drake == null:
		return
	_drake.apply_gravity(delta)
	_drake.velocity.x = 0.0
	_drake.velocity.z = 0.0
	if _waiting_finish and _drake.cyclone_surge != null and not _drake.cyclone_surge.is_previewing() and _drake.is_phase_two():
		_on_surge_finished()


func _on_surge_finished() -> void:
	if not _waiting_finish or not is_instance_valid(_drake):
		return
	_waiting_finish = false
	_drake._phase_two_transforming = false
	if _drake.hurtbox != null and not _drake.encounter_complete:
		_drake.hurtbox.invulnerable = false
	if state_machine != null:
		state_machine.transition_to(&"AshwingPhase2Advance")
