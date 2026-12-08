class_name WarmBrazier
extends Node3D
## Lò sưởi tạo vùng ấm (WarmZone) dùng chung với ColdZone trong Map Băng.

@export_group("Brazier")
@export_range(1.0, 10.0, 0.25) var warm_radius: float = 3.5:
	set(value):
		warm_radius = value
		if is_node_ready():
			_sync_radius()
@export_range(0.0, 5.0, 0.1) var light_energy: float = 2.0:
	set(value):
		light_energy = value
		if is_node_ready() and _light != null:
			_light.light_energy = light_energy

@onready var _warm_zone: WarmZone = $WarmZone
@onready var _warm_shape: CollisionShape3D = $WarmZone/CollisionShape3D
@onready var _light: OmniLight3D = $WarmLight


func _ready() -> void:
	set_process(false)
	set_physics_process(false)
	_warm_zone.collision_layer = 0
	_warm_zone.collision_mask = 2
	_warm_zone.set_deferred(&"monitorable", false)
	_sync_radius()
	if _light != null:
		_light.light_energy = light_energy


func get_warm_zone() -> WarmZone:
	return _warm_zone


func has_player() -> bool:
	return _warm_zone != null and _warm_zone.has_player()


func _sync_radius() -> void:
	if _warm_shape != null:
		var sphere: SphereShape3D = _warm_shape.shape as SphereShape3D
		if sphere == null:
			sphere = SphereShape3D.new()
		else:
			sphere = sphere.duplicate() as SphereShape3D
		sphere.radius = warm_radius
		_warm_shape.shape = sphere
	if _light != null:
		_light.omni_range = warm_radius + 1.5
