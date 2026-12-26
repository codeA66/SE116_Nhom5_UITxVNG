extends "res://entities/enemies/_base/states/enemy_state.gd"
## State lao húc của IceCharger: WINDUP -> CHARGE (tông quái khác / Player / cột băng / tường -> Stunned) -> RECOVER.

enum ChargePhase { WINDUP, CHARGE, RECOVER }

const STUNNED_STATE: StringName = &"Stunned"
## Bit layer 1 (world) dùng để nhận biết tường và cột băng chắn đường
const WORLD_LAYER_BIT: int = 1
## Bit layer 3 (value 4) là hurtbox/body của quái
const ENEMY_HURTBOX_MASK: int = 4
const MIN_CHARGE_SPEED: float = 0.05
const RAM_PROBE_DISTANCE: float = 0.72
const RAM_PROBE_RADIUS: float = 0.65

var _phase: ChargePhase = ChargePhase.WINDUP
var _elapsed: float = 0.0
var _direction: Vector3 = Vector3.FORWARD
var _traveled: float = 0.0
var _last_position: Vector3 = Vector3.ZERO
var _ram_sphere := SphereShape3D.new()
var _ram_query := PhysicsShapeQueryParameters3D.new()


func enter(_previous: StringName) -> void:
	_phase = ChargePhase.WINDUP
	_elapsed = 0.0
	_traveled = 0.0
	var to_target: Vector3 = enemy.direction_to_target()
	if not to_target.is_zero_approx():
		enemy.face_instantly(to_target)
	_direction = enemy.get_facing_direction()
	enemy.velocity.x = 0.0
	enemy.velocity.z = 0.0
	enemy.set_telegraph(true)
	enemy.play_action(&"ChargeWindup")
	if enemy.hitbox != null and not enemy.hitbox.hit_applied.is_connected(_on_hitbox_hit_applied):
		enemy.hitbox.hit_applied.connect(_on_hitbox_hit_applied)


func exit() -> void:
	if enemy.hitbox != null and enemy.hitbox.hit_applied.is_connected(_on_hitbox_hit_applied):
		enemy.hitbox.hit_applied.disconnect(_on_hitbox_hit_applied)
	enemy.set_telegraph(false)
	enemy.hitbox.deactivate()
	enemy.start_attack_cooldown()


func physics_update(delta: float) -> void:
	_elapsed += delta
	enemy.apply_gravity(delta)
	match _phase:
		ChargePhase.WINDUP:
			_update_windup(delta)
		ChargePhase.CHARGE:
			_update_charge(delta)
		ChargePhase.RECOVER:
			_update_recover(delta)


func _update_windup(delta: float) -> void:
	var cfg: Variant = enemy.get(&"charger_data")
	enemy.move_toward_direction(Vector3.ZERO, delta)
	var to_target: Vector3 = enemy.direction_to_target()
	if not to_target.is_zero_approx():
		enemy.face_direction(to_target, delta)
	if _elapsed >= float(cfg.get(&"windup_time")):
		_start_charge()


func _start_charge() -> void:
	_phase = ChargePhase.CHARGE
	_elapsed = 0.0
	_traveled = 0.0
	_last_position = enemy.global_position
	var to_target: Vector3 = enemy.direction_to_target()
	if not to_target.is_zero_approx():
		enemy.face_instantly(to_target)
	_direction = enemy.get_facing_direction()
	enemy.set_telegraph(false)
	if enemy.data.attack != null:
		enemy.hitbox.activate(enemy.data.attack)
	var cfg: Variant = enemy.get(&"charger_data")
	var charge_anim_spd: float = float(cfg.get(&"charge_anim_speed")) if cfg != null else 1.6
	enemy.play_action(ANIM_RUN, charge_anim_spd)
	enemy.call(&"notify_charge_started")


func _update_charge(_delta: float) -> void:
	var cfg: Variant = enemy.get(&"charger_data")
	var normal_max_y: float = float(cfg.get(&"crash_normal_max_y"))

	var rammed_enemy: Enemy = _find_rammed_enemy()
	if rammed_enemy != null:
		_apply_enemy_ram(rammed_enemy)
		enemy.call(&"notify_rammed_enemy", rammed_enemy)
		state_machine.transition_to(STUNNED_STATE)
		return

	var crash_target: Object = _find_crash_collider(normal_max_y)
	if crash_target != null:
		if crash_target.has_method(&"shatter"):
			# Húc trúng cột băng là phá vỡ ngay lập tức rồi tự choáng
			crash_target.call(&"shatter", enemy)
		enemy.call(&"notify_crashed", crash_target)
		state_machine.transition_to(STUNNED_STATE)
		return

	var moved: Vector3 = enemy.global_position - _last_position
	moved.y = 0.0
	_traveled += moved.length()
	_last_position = enemy.global_position

	var speed: float = float(cfg.get(&"charge_speed"))
	var max_dist: float = float(cfg.get(&"charge_distance"))
	var timeout: float = max_dist / maxf(speed, MIN_CHARGE_SPEED) + 0.35
	if _traveled >= max_dist or _elapsed >= timeout:
		_phase = ChargePhase.RECOVER
		_elapsed = 0.0
		enemy.hitbox.deactivate()
		enemy.play_anim(ANIM_IDLE)
		return

	enemy.velocity.x = _direction.x * speed
	enemy.velocity.z = _direction.z * speed


func _update_recover(delta: float) -> void:
	var cfg: Variant = enemy.get(&"charger_data")
	var decel: float = float(cfg.get(&"brake_decel"))
	var horizontal: Vector3 = Vector3(enemy.velocity.x, 0.0, enemy.velocity.z).move_toward(Vector3.ZERO, decel * delta)
	enemy.velocity.x = horizontal.x
	enemy.velocity.z = horizontal.z
	if horizontal.length_squared() < 0.04 and _elapsed >= 0.2:
		state_machine.transition_to(enemy.chase_state if enemy.has_target() else IDLE)


func _on_hitbox_hit_applied(hurtbox: HurtboxComponent) -> void:
	if _phase == ChargePhase.CHARGE and hurtbox != null:
		enemy.call(&"notify_hit_player", hurtbox.owner)


func _find_rammed_enemy() -> Enemy:
	for i: int in enemy.get_slide_collision_count():
		var col: KinematicCollision3D = enemy.get_slide_collision(i)
		var body_hit: Enemy = col.get_collider() as Enemy
		if body_hit != null and body_hit != enemy and body_hit.hurtbox != null and body_hit.hurtbox.is_alive():
			return body_hit

	if enemy.get_world_3d() == null:
		return null
	var space: PhysicsDirectSpaceState3D = enemy.get_world_3d().direct_space_state
	if space == null:
		return null
	_ram_sphere.radius = RAM_PROBE_RADIUS
	_ram_query.shape = _ram_sphere
	_ram_query.transform = Transform3D(Basis.IDENTITY, enemy.global_position + Vector3(0.0, 0.9, 0.0) + _direction * RAM_PROBE_DISTANCE)
	_ram_query.collision_mask = ENEMY_HURTBOX_MASK
	_ram_query.collide_with_areas = true
	_ram_query.collide_with_bodies = false
	var hits: Array[Dictionary] = space.intersect_shape(_ram_query, 8)
	for hit: Dictionary in hits:
		var hb: HurtboxComponent = hit.get("collider") as HurtboxComponent
		if hb == null or not hb.is_alive():
			continue
		var other: Enemy = hb.owner as Enemy
		if other != null and other != enemy:
			return other
	return null


func _apply_enemy_ram(other: Enemy) -> void:
	if other.hurtbox == null:
		return
	var away := other.global_position - enemy.global_position
	away.y = 0.0
	var knock_dir: Vector3 = (_direction + away.normalized() * 0.45).normalized() if away.length_squared() > 0.001 else _direction
	var dmg: int = int(enemy.get(&"ram_enemy_damage"))
	var kb: float = float(enemy.get(&"ram_enemy_knockback"))
	var info := DamageInfo.new(dmg, DamageInfo.Type.PHYSICAL, knock_dir * kb, enemy)
	info.direction = knock_dir
	var accepted: bool = other.hurtbox.receive_hit(info)
	if accepted and not other.is_dead() and not other.resists_knockback():
		if other.state_machine != null and other.state_machine.has_node("Hurt"):
			other.last_hit = info
			other.state_machine.transition_to(EnemyState.HURT)


func _find_crash_collider(normal_max_y: float) -> Object:
	for i: int in enemy.get_slide_collision_count():
		var col: KinematicCollision3D = enemy.get_slide_collision(i)
		if absf(col.get_normal().y) >= normal_max_y:
			continue
		var collider: Object = col.get_collider()
		if collider == null:
			continue
		if collider.has_method(&"shatter"):
			return collider
		if collider is CollisionObject3D and ((collider as CollisionObject3D).collision_layer & WORLD_LAYER_BIT) != 0:
			return collider
	return null
