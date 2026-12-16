class_name SuicideBombMonkey
extends Node3D
## Khỉ bom chuối cảm tử do Vua Khỉ triệu hồi & ném parabol bằng 1 tay.
## Cố ý KHÔNG gắn WindReceiverComponent để người chơi không thể đẩy bằng chiêu E gió, bắt buộc né vùng nổ.

const BANANA_BLAST_SCENE: PackedScene = preload("res://assets/vfx/enemies/monkey/banana_blast/banana_blast.tscn")
const MONKEY_MODEL_SCENE: PackedScene = preload("res://assets/models/enemies/blenderimport/monkey_grunt/Monkey_Grunt.glb")
const PLAYER_HURTBOX_MASK: int = 0b010

enum Phase { IDLE, HELD, FLYING }

@export_range(0.04, 0.6, 0.01) var body_scale: float = 0.095
@export var summon_flash_color: Color = Color(1.0, 0.72, 0.16)

var _phase: int = Phase.IDLE
var _age: float = 0.0
var _flight_time: float = 0.95
var _arc_height: float = 6.2
var _damage: int = 200
var _radius: float = 3.2
var _knockback: float = 14.0
var _start_pos: Vector3 = Vector3.ZERO
var _target_pos: Vector3 = Vector3.ZERO
var _owner_actor: Node
var _pool_scope: Node
var _bomb_core_mat: StandardMaterial3D
var _sphere: SphereShape3D = SphereShape3D.new()
var _query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()

@onready var _visual_root: Node3D = $VisualRoot
@onready var _bomb_core: MeshInstance3D = $VisualRoot/BombPack/BombCore
@onready var _indicator: AoeCircleIndicator = $AoeCircleIndicator


func _ready() -> void:
	top_level = true
	_query.shape = _sphere
	_query.collide_with_areas = true
	_query.collide_with_bodies = false
	_query.collision_mask = PLAYER_HURTBOX_MASK

	var rig_root: Node3D = $VisualRoot/MonkeyVisual
	rig_root.scale = Vector3.ONE * body_scale
	if rig_root.get_child_count() == 0:
		var monkey := MONKEY_MODEL_SCENE.instantiate() as Node3D
		if monkey != null:
			for gi: Node in monkey.find_children("*", "GeometryInstance3D", true, false):
				(gi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			rig_root.add_child(monkey)
			var aps := monkey.find_children("*", "AnimationPlayer", true, false)
			if not aps.is_empty():
				var ap: AnimationPlayer = aps[0] as AnimationPlayer
				if ap != null:
					for anim_name in ap.get_animation_list():
						if anim_name.containsn("Run") or anim_name.containsn("Jump") or anim_name.containsn("Idle"):
							ap.play(anim_name)
							break

	_bomb_core_mat = StandardMaterial3D.new()
	_bomb_core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_bomb_core_mat.albedo_color = Color(1.0, 0.35, 0.08, 1.0)
	if _bomb_core != null:
		_bomb_core.material_override = _bomb_core_mat
	add_to_group(ShaderWarmup.SOURCE_GROUP)
	pool_released()


func get_shader_warmup_sources() -> Array:
	return [_bomb_core_mat] if _bomb_core_mat != null else []


func begin_summon(owner_actor: Node, pool_scope: Node, at_transform: Transform3D) -> void:
	_owner_actor = owner_actor
	_pool_scope = pool_scope
	_phase = Phase.HELD
	_age = 0.0
	global_transform = at_transform
	if _visual_root != null:
		_visual_root.scale = Vector3.ONE * 0.25
		_visual_root.rotation = Vector3.ZERO
	if _indicator != null:
		_indicator.hide_indicator()
	visible = true
	set_process(true)
	CombatFx.spawn_death(at_transform.origin, summon_flash_color, 0.95)


func update_hand_hold(hand_transform: Transform3D) -> void:
	if _phase != Phase.HELD:
		return
	global_position = hand_transform.origin
	var forward: Vector3 = -hand_transform.basis.z
	if forward.slide(Vector3.UP).length_squared() > 0.001:
		look_at(global_position + forward.slide(Vector3.UP).normalized(), Vector3.UP)


func show_landing_warning(target_pos: Vector3, radius: float, duration: float) -> void:
	if _indicator == null:
		return
	_indicator.show_indicator(target_pos, radius, duration)


func update_landing_warning(target_pos: Vector3) -> void:
	if _indicator != null and _indicator.visible:
		_indicator.update_target(target_pos)


func launch_parabola(
	start_pos: Vector3,
	target_pos: Vector3,
	arc_height: float,
	flight_time: float,
	damage: int,
	radius: float,
	knockback: float
) -> void:
	_phase = Phase.FLYING
	_age = 0.0
	_start_pos = start_pos
	_target_pos = target_pos
	_arc_height = maxf(arc_height, 1.5)
	_flight_time = maxf(flight_time, 0.2)
	_damage = maxi(damage, 1)
	_radius = maxf(radius, 0.6)
	_knockback = maxf(knockback, 0.0)
	global_position = start_pos
	if _visual_root != null:
		_visual_root.scale = Vector3.ONE
	visible = true
	set_process(true)


func cancel() -> void:
	_release_to_pool()


func pool_released() -> void:
	_phase = Phase.IDLE
	_age = 0.0
	_owner_actor = null
	if _indicator != null:
		_indicator.hide_indicator()
	if _visual_root != null:
		_visual_root.scale = Vector3.ONE
		_visual_root.rotation = Vector3.ZERO
	visible = false
	set_process(false)


func _process(delta: float) -> void:
	_age += delta
	if _bomb_core_mat != null:
		var blink_hz: float = 16.0 if _phase == Phase.FLYING else 7.0
		var pulse: float = 0.5 + 0.5 * sin(_age * TAU * blink_hz * 0.5)
		_bomb_core_mat.albedo_color = Color(1.0, lerpf(0.18, 0.88, pulse), lerpf(0.04, 0.35, pulse), 1.0)

	match _phase:
		Phase.HELD:
			if _visual_root != null:
				var pop_t: float = clampf(_age / 0.18, 0.0, 1.0)
				var s: float = lerpf(0.25, 1.0, 1.0 - pow(1.0 - pop_t, 3.0))
				_visual_root.scale = Vector3.ONE * s
				_visual_root.rotation.y = sin(_age * 16.0) * 0.25
		Phase.FLYING:
			var u: float = clampf(_age / _flight_time, 0.0, 1.0)
			var pos: Vector3 = _start_pos.lerp(_target_pos, u)
			pos.y += 4.0 * _arc_height * u * (1.0 - u)
			global_position = pos
			if _visual_root != null:
				_visual_root.rotation.x += delta * 11.0
				_visual_root.rotation.z += delta * 4.5
			if u >= 1.0:
				_detonate()


func _detonate() -> void:
	var blast_pos: Vector3 = _target_pos
	var blast_pool: ObjectPool = _resolve_blast_pool()
	if blast_pool != null:
		var fx := blast_pool.acquire() as Node3D
		if fx != null:
			fx.call(&"play", blast_pos, _radius)
	CombatFx.spawn_death(blast_pos + Vector3.UP * 0.35, Color(1.0, 0.52, 0.12), _radius * 0.72)
	if is_instance_valid(_owner_actor) and _owner_actor.has_method(&"play_sfx_at"):
		_owner_actor.call(&"play_sfx_at", &"bomb_monkey_explode", blast_pos)
	ScreenShake.add_trauma_at(0.45, blast_pos, 10.0, 26.0)
	_apply_aoe_damage(blast_pos)
	_release_to_pool()


func _apply_aoe_damage(center: Vector3) -> void:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if space == null:
		return
	_sphere.radius = _radius
	_query.transform = Transform3D(Basis.IDENTITY, center + Vector3.UP * 0.65)
	_query.collision_mask = PLAYER_HURTBOX_MASK
	for hit: Dictionary in space.intersect_shape(_query, 16):
		var hurtbox := hit.get("collider") as HurtboxComponent
		if hurtbox == null:
			continue
		if is_instance_valid(_owner_actor) and hurtbox.owner == _owner_actor:
			continue
		var push_dir: Vector3 = hurtbox.global_position - center
		push_dir.y = 0.0
		push_dir = push_dir.normalized() if push_dir.length_squared() > 0.0004 else Vector3.FORWARD
		var info := DamageInfo.new(_damage, DamageInfo.Type.FIRE, push_dir * _knockback, _owner_actor)
		info.direction = push_dir
		hurtbox.receive_hit(info)


func _resolve_blast_pool() -> ObjectPool:
	var scope: Node = _pool_scope if is_instance_valid(_pool_scope) else get_tree().current_scene
	if scope == null:
		return null
	return ChieftainBombEmitter.get_or_create_pool(BANANA_BLAST_SCENE, scope, &"ChieftainBombBlastPool", 2)


func _release_to_pool() -> void:
	var pool: ObjectPool = get_parent() as ObjectPool
	if pool != null:
		pool.release(self)
	else:
		pool_released()
