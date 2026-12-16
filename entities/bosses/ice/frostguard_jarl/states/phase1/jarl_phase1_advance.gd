class_name JarlPhase1Advance
extends EnemyState
## Pha nghỉ Phase 1 của Frostguard Jarl: chạy áp sát Player ~2.0s rồi chọn đòn ngẫu nhiên thuộc nhóm vũ khí khác lần trước.

var _jarl: FrostguardJarl
var _timer: float = 2.0
var _saved_max_speed: float = 0.0
var _step_timer: float = 0.0


func enter(_previous: StringName) -> void:
	_jarl = enemy as FrostguardJarl
	var d := _jarl.phase1_data if _jarl != null else null
	_timer = d.advance_duration if d != null else 2.0
	_step_timer = 0.18
	if _jarl != null and _jarl.movement != null:
		_saved_max_speed = _jarl.movement.max_speed
	if _jarl != null and _jarl.vfx != null:
		_jarl.vfx.clear_bone_pose_offsets()
		if _jarl.vfx.get_weapon_mode() != FrostguardJarlVfx.WeaponMode.NONE:
			_jarl.vfx.set_weapon_mode(FrostguardJarlVfx.WeaponMode.NONE, false)


func exit() -> void:
	if is_instance_valid(_jarl) and _jarl.movement != null and _saved_max_speed > 0.0:
		_jarl.movement.max_speed = _saved_max_speed


func physics_update(delta: float) -> void:
	if _jarl == null or _jarl.is_dead():
		return
	if _jarl.is_previewing_move():
		_jarl.apply_gravity(delta)
		_jarl.velocity.x = 0.0
		_jarl.velocity.z = 0.0
		_jarl.move_and_slide()
		return

	_jarl.reacquire_target()
	if not _jarl.has_target():
		state_machine.transition_to(IDLE)
		return

	_jarl.apply_gravity(delta)
	var d := _jarl.phase1_data
	if _jarl.movement != null and d != null:
		_jarl.movement.max_speed = d.advance_run_speed

	var offset := (_jarl.target.global_position - _jarl.global_position).slide(Vector3.UP)
	var dist := offset.length()
	var dir := offset / dist if dist > 0.05 else _jarl.get_facing_direction()
	_jarl.turn_toward_target(delta, d.turn_speed if d != null else 4.6)

	var stop_dist := d.advance_stop_distance if d != null else 3.2
	if dist > stop_dist:
		_jarl.move_toward_direction(dir, delta)
		_jarl.play_anim(&"Run")
		_step_timer -= delta
		if _step_timer <= 0.0:
			_step_timer = 0.42
			_jarl.play_sfx(&"footstep_heavy", 0.0, 0.0, 0.25, true)
	else:
		_jarl.move_toward_direction(Vector3.ZERO, delta)
		_jarl.play_anim(&"Idle")
		_step_timer = 0.14

	_timer -= delta
	if _timer <= 0.0:
		var next_state := _jarl.choose_next_phase1_state()
		if not next_state.is_empty():
			state_machine.transition_to(next_state)
