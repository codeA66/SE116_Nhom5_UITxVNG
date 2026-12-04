extends Node3D

const GRAVITY := 13.0
const MAX_AGE := 2.0

var _velocity: Vector3
var _source: WeakRef
var _attack: AttackData
var _age := 0.0

@onready var _sweep: ShapeCast3D = $Sweep


func launch(at: Vector3, aim: Vector3, source: Enemy, attack: AttackData) -> void:
	global_position = at
	reset_physics_interpolation()
	_sweep.add_exception(source)
	_source = weakref(source)
	_attack = attack
	var offset := aim - at
	var distance := Vector2(offset.x, offset.z).length()
	var flight_time := clampf(distance / 11.0, 0.32, 0.85)
	_velocity = offset / flight_time + Vector3.UP * (0.5 * GRAVITY * flight_time)
	set_physics_process(true)


func _ready() -> void:
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	var motion := _velocity * delta + Vector3.DOWN * (0.5 * GRAVITY * delta * delta)
	_velocity.y -= GRAVITY * delta
	_sweep.target_position = motion
	_sweep.force_shapecast_update()
	if _sweep.is_colliding():
		var collider := _sweep.get_collider(0) as Node
		var hurtbox := collider as HurtboxComponent
		if hurtbox == null and collider is Player:
			hurtbox = collider.get_node_or_null(^"HurtboxComponent") as HurtboxComponent
		if hurtbox != null:
			var hit := DamageInfo.new(_attack.damage, _attack.damage_type, _velocity.normalized() * _attack.knockback, _source.get_ref())
			hit.attack = _attack
			hit.set_contact(_sweep.get_collision_point(0), _velocity)
			hurtbox.receive_hit(hit)
		queue_free()
		return
	global_position += motion
	_age += delta
	if _age >= MAX_AGE:
		queue_free()

