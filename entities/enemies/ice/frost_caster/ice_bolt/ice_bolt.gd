class_name IceBolt
extends Area3D
## Đạn băng phóng thẳng từ FrostCaster, tái sử dụng qua ObjectPool.
## Khi trúng Player, trúng tường hoặc hết tầm bay đều phát impacted(pos) để sinh mảng IceSurface tạm rồi về pool.

signal impacted(hit_position: Vector3, bolt_data: Resource)
signal finished(bolt: Area3D)

## Bit layer 1 (world) + layer 2 (player)
const DEFAULT_COLLISION_MASK: int = 3

var _data: Variant
var _caster: Node3D
var _direction: Vector3 = Vector3.BACK
var _traveled: float = 0.0
var _spent: bool = true

@onready var _shape: CollisionShape3D = $CollisionShape3D


func _ready() -> void:
	top_level = true
	collision_layer = 0
	collision_mask = DEFAULT_COLLISION_MASK
	monitorable = false
	area_entered.connect(_on_area_entered)
	body_entered.connect(_on_body_entered)
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	if _spent or _data == null:
		set_physics_process(false)
		return
	var step: float = float(_data.get(&"speed")) * delta
	global_position += _direction * step
	_traveled += step
	if _traveled >= float(_data.get(&"max_range")):
		_impact(global_position)


func launch(bolt_data: Resource, origin: Vector3, direction: Vector3, caster: Node3D) -> void:
	_data = bolt_data
	_caster = caster
	_spent = false
	_traveled = 0.0
	var flat: Vector3 = Vector3(direction.x, 0.0, direction.z)
	_direction = flat.normalized() if flat.length_squared() > 0.0001 else Vector3.BACK
	var sphere: SphereShape3D = _shape.shape as SphereShape3D
	if sphere != null:
		sphere.radius = float(_data.get(&"hit_radius"))
	global_position = origin
	reset_physics_interpolation()
	set_deferred(&"monitoring", true)
	set_physics_process(true)


func dissipate() -> void:
	if _spent:
		return
	_spent = true
	set_physics_process(false)
	set_deferred(&"monitoring", false)
	finished.emit(self)


func pool_acquired() -> void:
	set_deferred(&"monitoring", true)


func pool_released() -> void:
	_spent = true
	set_physics_process(false)
	set_deferred(&"monitoring", false)


func _impact(hit_pos: Vector3) -> void:
	if _spent:
		return
	_spent = true
	set_physics_process(false)
	set_deferred(&"monitoring", false)
	impacted.emit(hit_pos, _data)
	finished.emit(self)


func _on_area_entered(area: Area3D) -> void:
	if _spent or _data == null:
		return
	var hurtbox: HurtboxComponent = area as HurtboxComponent
	if hurtbox == null or hurtbox.owner == _caster:
		return
	if not (hurtbox.owner is Player):
		return
	var info := DamageInfo.new(
		int(_data.get(&"damage")),
		DamageInfo.Type.PHYSICAL,
		_direction * float(_data.get(&"knockback")),
		_caster
	)
	info.direction = _direction
	hurtbox.receive_hit(info)
	_impact(global_position)


func _on_body_entered(body: Node3D) -> void:
	if _spent or body == _caster:
		return
	if body is Player:
		var hurtbox: HurtboxComponent = body.get_node_or_null(^"HurtboxComponent") as HurtboxComponent
		if hurtbox != null:
			var info := DamageInfo.new(
				int(_data.get(&"damage")),
				DamageInfo.Type.PHYSICAL,
				_direction * float(_data.get(&"knockback")),
				_caster
			)
			info.direction = _direction
			hurtbox.receive_hit(info)
	_impact(global_position)
