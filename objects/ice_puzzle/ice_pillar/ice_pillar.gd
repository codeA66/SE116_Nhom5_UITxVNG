class_name IcePillar
extends StaticBody3D
## Cột băng giòn: chặn đường và chắn gió bão khi còn nguyên; chịu đủ số đòn thì vỡ nổ mảnh gây sát thương vùng.
## Có thể dùng làm cover tạm thời (respawn_delay = 0) hoặc mọc lại trong phòng Boss (respawn_delay > 0).

signal shattered
signal respawned

const TremorBus := preload("res://objects/ice_hazards/_base/ice_tremor_bus.gd")

@export_group("Pillar")
@export_range(1, 20) var max_hits: int = 3
@export_range(0, 1000) var shatter_damage: int = 200
@export_range(0.5, 12.0, 0.1) var shatter_radius: float = 3.5
@export_range(0.0, 20.0, 0.5) var shatter_knockback: float = 6.0
## 0 = vỡ vĩnh viễn; > 0 = tự mọc lại sau bấy nhiêu giây
@export_range(0.0, 60.0, 0.1) var respawn_delay: float = 0.0
@export var pillar_size: Vector3 = Vector3(1.2, 2.2, 1.2)
@export var custom_model: PackedScene
@export_group("Visual")
@export var base_material: Material
@export var ice_material: Material
@export var accent_material: Material
@export_group("Tremor")
@export_range(0.0, 60.0, 0.5) var tremor_radius: float = 22.0
@export_range(0.0, 50.0, 0.5) var tremor_intensity: float = 4.0
@export_range(0.0, 1.0, 0.05) var shake_trauma: float = 0.45

var _intact: bool = true
var _shatter_attack: AttackData

@onready var _body_shape: CollisionShape3D = $CollisionShape3D
@onready var _mesh: MeshInstance3D = $MeshInstance3D
@onready var _health: HealthComponent = $HealthComponent
@onready var _hurtbox: HurtboxComponent = $HurtboxComponent
@onready var _hurtbox_shape: CollisionShape3D = $HurtboxComponent/CollisionShape3D
@onready var _explosion: ExplosionComponent = $ExplosionComponent
@onready var _respawn_timer: Timer = $RespawnTimer


func _ready() -> void:
	set_process(false)
	set_physics_process(false)
	if custom_model != null:
		var old_visual: Node = _mesh.get_node_or_null(^"VisualModel")
		if old_visual != null:
			_mesh.remove_child(old_visual)
			old_visual.queue_free()
		var custom_inst: Node = custom_model.instantiate()
		custom_inst.name = &"VisualModel"
		_mesh.add_child(custom_inst)
	_sync_dimensions()
	_apply_pillar_palette()
	_health.max_health = maxi(max_hits, 1)
	_health.heal_full()
	_health.died.connect(_on_died)
	_respawn_timer.one_shot = true
	_respawn_timer.timeout.connect(respawn)


func is_intact() -> bool:
	return _intact


## Phá vỡ cột băng trực tiếp (dùng khi kỹ năng hoặc cơ chế ép vỡ ngay)
func shatter(source: Node = null) -> void:
	if not _intact:
		return
	_shatter_internal(source)


## Phục hồi cột băng nguyên vẹn (dùng cho phòng Boss hoặc khi reset phòng)
func respawn() -> void:
	if _intact:
		return
	_intact = true
	_respawn_timer.stop()
	_health.max_health = maxi(max_hits, 1)
	_health.heal_full()
	_body_shape.set_deferred(&"disabled", false)
	_hurtbox.set_deferred(&"monitorable", true)
	_hurtbox_shape.set_deferred(&"disabled", false)
	_mesh.visible = true
	respawned.emit()


func _sync_dimensions() -> void:
	var box: BoxShape3D = _body_shape.shape as BoxShape3D
	if box == null:
		box = BoxShape3D.new()
	else:
		box = box.duplicate() as BoxShape3D
	box.size = pillar_size
	_body_shape.shape = box
	_body_shape.position.y = pillar_size.y * 0.5

	var visual: Node3D = _mesh.get_node_or_null("VisualModel") as Node3D
	if visual != null:
		_mesh.mesh = null
		_mesh.position.y = 0.0
		visual.scale = Vector3(pillar_size.x / 1.2, pillar_size.y / 2.2, pillar_size.z / 1.2)
	else:
		var mesh_box: BoxMesh = _mesh.mesh as BoxMesh
		if mesh_box == null:
			mesh_box = BoxMesh.new()
		else:
			mesh_box = mesh_box.duplicate() as BoxMesh
		mesh_box.size = pillar_size
		_mesh.mesh = mesh_box
		_mesh.position.y = pillar_size.y * 0.5

	var hurt_box: BoxShape3D = _hurtbox_shape.shape as BoxShape3D
	if hurt_box == null:
		hurt_box = BoxShape3D.new()
	else:
		hurt_box = hurt_box.duplicate() as BoxShape3D
	hurt_box.size = pillar_size + Vector3(0.2, 0.0, 0.2)
	_hurtbox_shape.shape = hurt_box
	_hurtbox_shape.position.y = pillar_size.y * 0.5


func _apply_pillar_palette() -> void:
	if base_material == null and ice_material == null and accent_material == null:
		return
	var visual: Node = _mesh.get_node_or_null(^"VisualModel")
	if visual != null:
		_apply_palette_recursive(visual)
	elif _mesh.mesh != null and ice_material != null:
		_mesh.material_override = ice_material


func _apply_palette_recursive(node: Node) -> void:
	var mesh_inst: MeshInstance3D = node as MeshInstance3D
	if mesh_inst != null and mesh_inst.mesh != null:
		var surface_count: int = mesh_inst.mesh.get_surface_count()
		for i: int in range(surface_count):
			var mat: Material = _resolve_surface_material(i)
			if mat != null:
				# Dùng chung material override để mọi biến thể cột băng có cùng một palette mà không duplicate
				mesh_inst.set_surface_override_material(i, mat)
	for child: Node in node.get_children():
		_apply_palette_recursive(child)


func _resolve_surface_material(surface_index: int) -> Material:
	if surface_index == 0:
		return base_material
	if surface_index == 1:
		return ice_material
	return accent_material if accent_material != null else ice_material


func _on_died() -> void:
	_shatter_internal(null)


func _shatter_internal(source: Node) -> void:
	if not _intact:
		return
	_intact = false
	_body_shape.set_deferred(&"disabled", true)
	_hurtbox.set_deferred(&"monitorable", false)
	_hurtbox_shape.set_deferred(&"disabled", true)
	_mesh.visible = false
	_explosion.radius = shatter_radius
	if shatter_damage > 0:
		if _shatter_attack == null:
			_shatter_attack = AttackData.new()
		_shatter_attack.damage = shatter_damage
		_shatter_attack.knockback = shatter_knockback
		_shatter_attack.damage_type = DamageInfo.Type.PHYSICAL
		_explosion.attack = _shatter_attack
	else:
		_explosion.attack = null
	_explosion.explode(source if source != null else self)
	if tremor_radius > 0.0 and tremor_intensity > 0.0:
		TremorBus.emit_tremor(global_position, tremor_radius, tremor_intensity, self)
	if shake_trauma > 0.0:
		ScreenShake.add_trauma_at(shake_trauma, global_position, 10.0, 26.0)
	shattered.emit()
	if respawn_delay > 0.0:
		_respawn_timer.start(respawn_delay)
