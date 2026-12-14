extends EnemyState
## Trạng thái chết riêng của Vua Khỉ: ngã úp mặt xuống sàn, giữ xác có va chạm rắn 3 giây rồi tan biến.

const CORPSE_BODY_NAME := &"ProneCorpseBody"
const DUST_COLOR := Color(0.55, 0.45, 0.32)
const DISSOLVE_COLOR := Color(0.52, 0.96, 0.44)

enum Phase { FALLING, PRONE, DISSOLVE }

@export var death_clip: StringName = &"Extra/Monkey_Chieftain_Death_FaceDown"
@export_range(0.1, 3.0, 0.05) var impact_delay: float = 1.03
@export_range(0.5, 6.0, 0.1) var prone_hold_time: float = 3.0
@export_range(0.2, 2.0, 0.05) var dissolve_time: float = 0.75
@export var corpse_box_size: Vector3 = Vector3(2.2, 0.95, 2.8)

var _phase: int = Phase.FALLING
var _elapsed: float = 0.0
var _phase_elapsed: float = 0.0
var _clip_length: float = 1.35
var _base_model_scale: Vector3 = Vector3.ONE
var _grounded_locked: bool = false
var _saved_collision_mask: int = 0
var _body_collider: CollisionShape3D
var _corpse_body: StaticBody3D
var _corpse_shape: CollisionShape3D
var _skeleton: Skeleton3D
var _pelvis_bone: int = -1
var _chest_bone: int = -1


func enter(_previous: StringName) -> void:
	_phase = Phase.FALLING
	_elapsed = 0.0
	_phase_elapsed = 0.0
	_grounded_locked = false
	if enemy.model != null:
		_base_model_scale = enemy.model.scale

	enemy.forget_target()
	enemy.set_telegraph(false)
	enemy.hitbox.deactivate()
	enemy.hurtbox.set_deferred(&"monitorable", false)
	enemy.hurtbox.set_deferred(&"collision_layer", 0)
	enemy.sensor.set_deferred(&"monitoring", false)
	if enemy.wind_receiver != null:
		enemy.wind_receiver.enabled = false
	enemy.external_forces_enabled = false
	enemy.velocity.x = 0.0
	enemy.velocity.z = 0.0
	_saved_collision_mask = enemy.collision_mask
	_body_collider = enemy.get_node_or_null(^"CollisionShape3D") as CollisionShape3D
	enemy.set_deferred(&"collision_layer", 0)
	enemy.set_offscreen_asleep(false)
	enemy.set_physics_process(true)
	if enemy.is_on_floor():
		_lock_body_in_place()

	var bomb_emitter := enemy.get_node_or_null(^"BombMonkeyEmitter")
	if bomb_emitter != null and bomb_emitter.has_method(&"cancel_active"):
		bomb_emitter.call(&"cancel_active")

	var cracks := enemy.get_node_or_null(^"BossDamageCracks")
	if cracks != null and cracks.has_method(&"set_suppressed"):
		cracks.call(&"set_suppressed", true)

	_cache_skeleton_bones()
	var ap: AnimationPlayer = enemy.animation_player()
	if ap != null and ap.has_animation(death_clip):
		var clip: Animation = ap.get_animation(death_clip)
		if clip != null:
			_clip_length = maxf(clip.length, impact_delay + 0.1)
		enemy.play_action(death_clip, 1.0, 0.08)
	else:
		enemy.play_action(ANIM_DEATH)


func exit() -> void:
	_set_corpse_collider_enabled(false)
	if enemy != null:
		if is_instance_valid(_body_collider):
			_body_collider.disabled = false
		enemy.collision_mask = _saved_collision_mask
		if enemy.model != null:
			enemy.model.scale = _base_model_scale


func physics_update(delta: float) -> void:
	_elapsed += delta
	_phase_elapsed += delta
	if _grounded_locked:
		enemy.velocity = Vector3.ZERO
	else:
		enemy.velocity.x = 0.0
		enemy.velocity.z = 0.0
		enemy.apply_gravity(delta)
		if enemy.is_on_floor() or _phase != Phase.FALLING:
			_lock_body_in_place()

	match _phase:
		Phase.FALLING:
			if _elapsed >= impact_delay:
				_enter_prone()
		Phase.PRONE:
			if _phase_elapsed >= prone_hold_time:
				_enter_dissolve()
		Phase.DISSOLVE:
			var t: float = clampf(_phase_elapsed / maxf(dissolve_time, 0.05), 0.0, 1.0)
			if enemy.model != null:
				var shrink: float = lerpf(1.0, 0.06, t * t)
				enemy.model.scale = Vector3(
					_base_model_scale.x * lerpf(1.0, 0.72, t),
					_base_model_scale.y * shrink,
					_base_model_scale.z * lerpf(1.0, 0.72, t)
				)
			if t >= 1.0:
				enemy.queue_free()


func _enter_prone() -> void:
	_phase = Phase.PRONE
	_phase_elapsed = 0.0
	_lock_body_in_place()
	var corpse_xform: Transform3D = _compute_corpse_transform()
	_enable_corpse_collider(corpse_xform)
	CombatFx.spawn_death(corpse_xform.origin, DUST_COLOR, 1.45)
	ScreenShake.add_trauma_at(0.30, corpse_xform.origin, 12.0, 28.0)


func _enter_dissolve() -> void:
	_phase = Phase.DISSOLVE
	_phase_elapsed = 0.0
	_set_corpse_collider_enabled(false)
	var center: Vector3 = _corpse_body.global_position if is_instance_valid(_corpse_body) else enemy.global_position + Vector3.UP * 0.45
	CombatFx.spawn_death(center, DISSOLVE_COLOR, 1.85)


func _cache_skeleton_bones() -> void:
	if _skeleton != null and is_instance_valid(_skeleton):
		return
	var root: Node3D = enemy.model if enemy.model != null else enemy
	var skels := root.find_children("*", "Skeleton3D", true, false)
	if skels.is_empty():
		return
	_skeleton = skels[0] as Skeleton3D
	if _skeleton != null:
		_pelvis_bone = _skeleton.find_bone(&"CATRigHub003")
		_chest_bone = _skeleton.find_bone(&"CATRigHub004")


func _compute_corpse_transform() -> Transform3D:
	var floor_y: float = enemy.global_position.y
	if _skeleton != null and is_instance_valid(_skeleton) and _pelvis_bone >= 0 and _chest_bone >= 0:
		var skel_xf: Transform3D = _skeleton.global_transform
		var pelvis_pos: Vector3 = (skel_xf * _skeleton.get_bone_global_pose(_pelvis_bone)).origin
		var chest_pos: Vector3 = (skel_xf * _skeleton.get_bone_global_pose(_chest_bone)).origin
		var mid: Vector3 = (pelvis_pos + chest_pos) * 0.5
		mid.y = floor_y + corpse_box_size.y * 0.5
		var fwd: Vector3 = (chest_pos - pelvis_pos).slide(Vector3.UP)
		if fwd.length_squared() > 0.0004:
			var dir: Vector3 = fwd.normalized()
			var right: Vector3 = Vector3.UP.cross(dir).normalized()
			var basis_corpse := Basis(right, Vector3.UP, dir)
			return Transform3D(basis_corpse, mid)
	var fallback_basis: Basis = enemy.model.global_basis if enemy.model != null else enemy.global_basis
	var fallback_pos: Vector3 = enemy.global_position + Vector3(0.0, corpse_box_size.y * 0.5, 0.0)
	return Transform3D(fallback_basis, fallback_pos)


func _lock_body_in_place() -> void:
	_grounded_locked = true
	enemy.velocity = Vector3.ZERO
	enemy.collision_layer = 0
	enemy.collision_mask = 0
	if is_instance_valid(_body_collider):
		_body_collider.set_deferred(&"disabled", true)


func _enable_corpse_collider(world_xf: Transform3D) -> void:
	if _corpse_body == null or not is_instance_valid(_corpse_body):
		_corpse_body = StaticBody3D.new()
		_corpse_body.name = CORPSE_BODY_NAME
		_corpse_body.top_level = true
		_corpse_body.collision_layer = 1
		_corpse_body.collision_mask = 0
		_corpse_shape = CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = corpse_box_size
		_corpse_shape.shape = box
		_corpse_body.add_child(_corpse_shape)
		enemy.add_child(_corpse_body)
		enemy.add_collision_exception_with(_corpse_body)
	if _corpse_shape != null:
		_corpse_shape.disabled = false
	_corpse_body.collision_layer = 1
	_corpse_body.global_transform = world_xf


func _set_corpse_collider_enabled(enabled: bool) -> void:
	if _corpse_body == null or not is_instance_valid(_corpse_body):
		return
	_corpse_body.collision_layer = 1 if enabled else 0
	if _corpse_shape != null:
		_corpse_shape.disabled = not enabled
