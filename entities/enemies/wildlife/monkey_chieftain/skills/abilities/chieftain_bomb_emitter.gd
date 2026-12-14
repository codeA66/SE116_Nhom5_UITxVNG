class_name ChieftainBombEmitter
extends Node3D
## Quản lý pool, gắn tay phải khi lấy đà và phóng theo quỹ đạo parabol khỉ bom chuối cảm tử 1 tay của Vua Khỉ.

const BOMB_MONKEY_SCENE: PackedScene = preload("res://objects/combat/projectiles/chieftain_bomb_monkey/suicide_bomb_monkey.tscn")
const RIGHT_PALM_BONE := &"CATRigRArmPalm001"
const HAND_HOLD_OFFSET := Vector3(0.0, 0.22, 0.0)

var _actor: Enemy
var _skeleton: Skeleton3D
var _palm_bone: int = -1
var _held_monkey: SuicideBombMonkey
var _pool: ObjectPool


func _ready() -> void:
	_actor = get_parent() as Enemy
	set_process(false)


func _exit_tree() -> void:
	cancel_active()


func summon_in_hand() -> SuicideBombMonkey:
	cancel_active()
	var pool: ObjectPool = _ensure_pool()
	if pool == null:
		return null
	var monkey := pool.acquire() as SuicideBombMonkey
	if monkey == null:
		return null
	_held_monkey = monkey
	var hand_xf: Transform3D = _get_right_hand_transform()
	monkey.begin_summon(_actor, _resolve_pool_scope(), hand_xf)
	set_process(true)
	return monkey


func show_target_indicator(target_pos: Vector3, radius: float, duration: float) -> void:
	if _held_monkey != null and is_instance_valid(_held_monkey):
		_held_monkey.show_landing_warning(target_pos, radius, duration)


func update_target_indicator(target_pos: Vector3) -> void:
	if _held_monkey != null and is_instance_valid(_held_monkey):
		_held_monkey.update_landing_warning(target_pos)


func release_at(target_pos: Vector3, skill: BombMonkeyThrowSkillData) -> SuicideBombMonkey:
	if skill == null:
		return null
	var monkey: SuicideBombMonkey = _held_monkey
	if monkey == null or not is_instance_valid(monkey):
		monkey = summon_in_hand()
	if monkey == null:
		return null
	_held_monkey = null
	set_process(false)
	var release_pos: Vector3 = _get_right_hand_transform().origin
	var scale_mult: float = 1.0
	if _actor is WildEnemy:
		scale_mult = (_actor as WildEnemy).battle_attack_scale()
	var final_damage: int = maxi(1, int(round(float(skill.damage) * scale_mult)))
	monkey.launch_parabola(
		release_pos,
		target_pos,
		skill.arc_height,
		skill.flight_time,
		final_damage,
		skill.explosion_radius,
		skill.knockback_impulse
	)
	return monkey


func cancel_active() -> void:
	set_process(false)
	if _held_monkey != null and is_instance_valid(_held_monkey):
		_held_monkey.cancel()
	_held_monkey = null


func _process(_delta: float) -> void:
	if _held_monkey == null or not is_instance_valid(_held_monkey):
		_held_monkey = null
		set_process(false)
		return
	_held_monkey.update_hand_hold(_get_right_hand_transform())


func _ensure_pool() -> ObjectPool:
	if _pool != null and is_instance_valid(_pool):
		return _pool
	var scope: Node = _resolve_pool_scope()
	if scope == null:
		return null
	_pool = get_or_create_pool(BOMB_MONKEY_SCENE, scope, &"ChieftainBombMonkeyPool", 2)
	return _pool


static func get_or_create_pool(scene: PackedScene, scope: Node, pool_name: StringName, init_size: int = 2) -> ObjectPool:
	if scope == null or scene == null:
		return null
	var existing := scope.get_node_or_null(NodePath(pool_name)) as ObjectPool
	if existing != null:
		return existing
	var pool := ObjectPool.new()
	pool.name = pool_name
	pool.scene = scene
	pool.initial_size = init_size
	scope.add_child(pool)
	return pool


func _resolve_pool_scope() -> Node:
	if _actor != null:
		return _actor.get_attack_pool_scope()
	return get_tree().current_scene


func _get_right_hand_transform() -> Transform3D:
	_resolve_hand_bone()
	if _skeleton != null and is_instance_valid(_skeleton) and _palm_bone >= 0:
		var bone_xf: Transform3D = _skeleton.global_transform * _skeleton.get_bone_global_pose(_palm_bone)
		bone_xf.origin += HAND_HOLD_OFFSET
		return bone_xf
	if _actor != null:
		var model_xf: Transform3D = _actor.model.global_transform if _actor.model != null else _actor.global_transform
		var fallback_pos: Vector3 = _actor.global_position + model_xf.basis.x * 1.1 + Vector3.UP * 2.2
		return Transform3D(model_xf.basis, fallback_pos)
	return global_transform


func _resolve_hand_bone() -> void:
	if _skeleton != null and is_instance_valid(_skeleton) and _palm_bone >= 0:
		return
	if _actor == null:
		return
	var root: Node3D = _actor.model if _actor.model != null else _actor
	var skels := root.find_children("*", "Skeleton3D", true, false)
	if skels.is_empty():
		return
	_skeleton = skels[0] as Skeleton3D
	if _skeleton != null:
		_palm_bone = _skeleton.find_bone(RIGHT_PALM_BONE)
