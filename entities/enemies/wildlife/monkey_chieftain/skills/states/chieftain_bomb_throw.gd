extends EnemyState
## Trạng thái Vua Khỉ triệu hồi, vặn hông lấy đà và ném 1 tay khỉ bom chuối cảm tử theo vòng cung parabol.

const ARENA_FLOOR_MASK: int = 1

var _skill: BombMonkeyThrowSkillData
var _emitter: ChieftainBombEmitter
var _elapsed: float = 0.0
var _duration: float = 1.85
var _summon_at: float = 0.10
var _indicator_at: float = 0.85
var _release_at: float = 1.22
var _summoned: bool = false
var _indicator_shown: bool = false
var _released: bool = false
var _completed: bool = false
var _locked_target: Vector3 = Vector3.ZERO


func enter(_previous: StringName) -> void:
	var wild: WildEnemy = enemy as WildEnemy
	_skill = wild.pending_skill as BombMonkeyThrowSkillData if wild != null else null
	_emitter = enemy.get_node_or_null(^"BombMonkeyEmitter") as ChieftainBombEmitter
	if _skill == null or _emitter == null:
		_completed = true
		state_machine.transition_to(enemy.chase_state if enemy.has_target() else &"Idle")
		return

	_elapsed = 0.0
	_summoned = false
	_indicator_shown = false
	_released = false
	_completed = false

	var spd: float = maxf(_skill.anim_speed, 0.1)
	_summon_at = _skill.summon_time / spd
	_indicator_at = _skill.indicator_lead_time / spd
	_release_at = _skill.release_time / spd
	_duration = _skill.duration / spd

	var ap: AnimationPlayer = enemy.animation_player()
	if ap != null and ap.has_animation(_skill.animation):
		var clip: Animation = ap.get_animation(_skill.animation)
		if clip != null:
			_duration = maxf(_duration, clip.length / spd)

	_locked_target = _compute_target_point()
	enemy.set_telegraph(false)
	enemy.play_action(_skill.animation, spd, 0.08)
	if wild != null:
		wild.skill_started.emit(_skill)


func exit() -> void:
	enemy.set_telegraph(false)
	if not _completed and not _released and _emitter != null:
		_emitter.cancel_active()
	var wild: WildEnemy = enemy as WildEnemy
	if wild != null and _skill != null and wild.pending_skill == _skill:
		wild.complete_skill(_skill, _completed)
	_skill = null


func physics_update(delta: float) -> void:
	if _skill == null or _emitter == null:
		return
	_elapsed += delta
	enemy.apply_gravity(delta)
	enemy.move_toward_direction(Vector3.ZERO, delta)

	if not _released and enemy.has_target():
		var look_target: Vector3 = _compute_target_point() if not _indicator_shown else _locked_target
		var to_target: Vector3 = (look_target - enemy.global_position).slide(Vector3.UP)
		if to_target.length_squared() > 0.001:
			var speed_mult: float = 0.5 if _indicator_shown else 1.0
			enemy.face_direction(to_target.normalized(), _skill.windup_track_speed * speed_mult * delta)

	if not _summoned and _elapsed >= _summon_at:
		_summoned = true
		_emitter.summon_in_hand()
		var chieftain := enemy as MonkeyChieftain
		if chieftain != null:
			chieftain.play_sfx(&"bomb_monkey_summon", 0.0, 1.0, 0.2)

	if not _indicator_shown and _elapsed >= _indicator_at:
		_indicator_shown = true
		_locked_target = _compute_target_point()
		var remaining_warn: float = maxf(_release_at - _elapsed, 0.05) + (_skill.flight_time / maxf(_skill.anim_speed, 0.1))
		_emitter.show_target_indicator(_locked_target, _skill.explosion_radius, remaining_warn)

	if not _released and _elapsed >= _release_at:
		_released = true
		_emitter.release_at(_locked_target, _skill)
		var chieftain := enemy as MonkeyChieftain
		if chieftain != null:
			chieftain.play_sfx(&"bomb_monkey_throw", 0.0, 1.0)

	if _elapsed >= _duration:
		_completed = true
		state_machine.transition_to(enemy.chase_state if enemy.has_target() else &"Idle")


func _compute_target_point() -> Vector3:
	var base_pos: Vector3 = enemy.global_position + enemy.get_facing_direction() * 8.0
	if enemy.has_target() and is_instance_valid(enemy.target):
		base_pos = enemy.target.global_position
		if enemy.target is CharacterBody3D:
			var vel: Vector3 = (enemy.target as CharacterBody3D).velocity.slide(Vector3.UP)
			base_pos += vel * _skill.aim_lead_time

	var planar_offset: Vector3 = (base_pos - enemy.global_position).slide(Vector3.UP)
	var dist: float = planar_offset.length()
	if dist > _skill.maximum_range:
		base_pos = enemy.global_position + planar_offset.normalized() * _skill.maximum_range
	elif dist < 1.5 and dist > 0.001:
		base_pos = enemy.global_position + planar_offset.normalized() * 1.5

	return _snap_to_floor(base_pos)


func _snap_to_floor(pos: Vector3) -> Vector3:
	var space: PhysicsDirectSpaceState3D = enemy.get_world_3d().direct_space_state
	if space == null:
		return Vector3(pos.x, enemy.global_position.y, pos.z)
	var query := PhysicsRayQueryParameters3D.create(
		Vector3(pos.x, enemy.global_position.y + 4.5, pos.z),
		Vector3(pos.x, enemy.global_position.y - 6.0, pos.z),
		ARENA_FLOOR_MASK
	)
	query.exclude = [enemy.get_rid()]
	var hit: Dictionary = space.intersect_ray(query)
	if not hit.is_empty():
		return hit["position"] as Vector3
	return Vector3(pos.x, enemy.global_position.y, pos.z)
