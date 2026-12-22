class_name BearGaleWave
extends Node3D
## Projectile lưỡi gió móng vuốt của Vân Hùng Linh Thủ.
## Gắn WindReceiverComponent (layer 8 `wind_receiver`) để chiêu Gió E của người chơi tự bắt và phản ngược:
## - Đổi sang phe player (chỉ quét enemy hurtbox layer 3)
## - Bay thẳng theo hướng chiêu E thổi tới (KHÔNG tự track vào gấu)
## - Đổi màu sang cam rực và nếu trúng gấu/quái thì gây đúng 1 đòn sát thương chuẩn (100).

signal finished(wave: BearGaleWave)

const WAVE_SHADER: Shader = preload("res://entities/bosses/beasts/_shared/shaders/wind_wave.gdshader")
const LAYER_WORLD: int = 1
const LAYER_PLAYER_HURTBOX: int = 2
const LAYER_ENEMY_HURTBOX: int = 4
const LAYER_WIND_RECEIVER: int = 128

const REFLECT_PRIMARY := Color(1.0, 0.44, 0.06, 1.0)
const REFLECT_CORE := Color(1.0, 0.92, 0.56, 1.0)

var _owner_boss: Enemy
var _mesh_node: MeshInstance3D
var _material: ShaderMaterial
var _wind_receiver: WindReceiverComponent
var _wind_shape: CollisionShape3D

var _dir: Vector3 = Vector3.BACK
var _speed: float = 16.5
var _max_dist: float = 14.5
var _traveled: float = 0.0
var _width: float = 4.0
var _height: float = 1.25
var _tilt_rad: float = 0.0
var _damage: int = 100
var _reflect_damage: int = 100
var _knockback: float = 8.0
var _reflected: bool = false
var _spent: bool = false
var _hit_ids: Array[int] = []

var _shape_query := PhysicsShapeQueryParameters3D.new()
var _box_shape := BoxShape3D.new()
var _ray_query := PhysicsRayQueryParameters3D.new()


func setup_and_launch(
	owner_boss: Enemy,
	crescent_mesh: ArrayMesh,
	origin: Vector3,
	direction: Vector3,
	speed: float,
	max_dist: float,
	width: float,
	height: float,
	damage: int,
	knockback: float,
	primary: Color,
	secondary: Color,
	tilt_rad: float = 0.0,
	reflect_damage: int = 100
) -> void:
	_owner_boss = owner_boss
	_dir = Vector3(direction.x, 0.0, direction.z)
	_dir = _dir.normalized() if _dir.length_squared() > 0.0001 else Vector3.BACK
	_speed = maxf(speed, 1.0)
	_max_dist = maxf(max_dist, 2.0)
	_traveled = 0.0
	_width = maxf(width, 1.0)
	_height = maxf(height, 0.6)
	_tilt_rad = tilt_rad
	_damage = maxi(damage, 1)
	_reflect_damage = maxi(reflect_damage, 1)
	_knockback = knockback
	_reflected = false
	_spent = false
	_hit_ids.clear()

	top_level = true
	global_position = origin
	rotation = Vector3(0.0, atan2(_dir.x, _dir.z), _tilt_rad)

	_material = ShaderMaterial.new()
	_material.shader = WAVE_SHADER
	_material.set_shader_parameter(&"color_primary", primary)
	_material.set_shader_parameter(&"color_core", secondary)
	_material.set_shader_parameter(&"scroll_speed", 5.2)
	_material.set_shader_parameter(&"fade", 1.0)
	_material.set_shader_parameter(&"glow_energy", 2.15)

	_mesh_node = MeshInstance3D.new()
	_mesh_node.name = &"CrescentMesh"
	_mesh_node.mesh = crescent_mesh
	_mesh_node.material_override = _material
	_mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh_node.scale = Vector3(_width, _height, _width * 0.74)
	add_child(_mesh_node)

	# Gắn WindReceiverComponent ở layer 8 để chiêu Gió E (WindBlastArea) bắt trúng tự nhiên.
	_wind_receiver = WindReceiverComponent.new()
	_wind_receiver.name = &"WindReceiverComponent"
	_wind_receiver.collision_layer = LAYER_WIND_RECEIVER
	_wind_receiver.collision_mask = 0
	_wind_receiver.monitoring = false
	_wind_receiver.monitorable = true
	_wind_receiver.wind_multiplier = 1.0

	_wind_shape = CollisionShape3D.new()
	var rx_box := BoxShape3D.new()
	rx_box.size = Vector3(_width * 0.96, maxf(_height + 0.6, 1.8), 1.8)
	_wind_shape.shape = rx_box
	_wind_receiver.add_child(_wind_shape)
	add_child(_wind_receiver)
	_wind_receiver.pushed.connect(_on_wind_pushed)

	_shape_query.collision_mask = LAYER_PLAYER_HURTBOX
	_shape_query.collide_with_areas = true
	_shape_query.collide_with_bodies = false
	_ray_query.collision_mask = LAYER_WORLD
	_ray_query.collide_with_areas = false
	_ray_query.collide_with_bodies = true


func is_reflected() -> bool:
	return _reflected


func get_direction() -> Vector3:
	return _dir


func get_primary_color() -> Color:
	if _material == null:
		return Color.WHITE
	return _material.get_shader_parameter(&"color_primary") as Color


func get_speed() -> float:
	return _speed


func get_reflect_damage() -> int:
	return _reflect_damage


func cancel_and_free() -> void:
	if _spent:
		return
	_spent = true
	set_physics_process(false)
	if _wind_receiver != null:
		_wind_receiver.monitorable = false
	finished.emit(self)
	queue_free()


func _physics_process(delta: float) -> void:
	if _spent or not is_inside_tree():
		return
	var space := get_world_3d().direct_space_state
	var step := _speed * delta
	var next_pos := global_position + _dir * step

	# Dò tường để sóng dừng gọn khi đập tường đấu trường.
	_ray_query.from = Vector3(global_position.x, global_position.y + 0.35, global_position.z)
	_ray_query.to = Vector3(next_pos.x, next_pos.y + 0.35, next_pos.z)
	var wall := space.intersect_ray(_ray_query)
	if not wall.is_empty():
		var hit_col := REFLECT_PRIMARY if _reflected else Color(0.55, 0.98, 0.96, 1.0)
		CombatFx.spawn_hit(wall["position"], Vector3.UP, hit_col, 0.75)
		cancel_and_free()
		return

	global_position = next_pos
	_traveled += step
	var t := clampf(_traveled / _max_dist, 0.0, 1.0)
	_material.set_shader_parameter(&"fade", 1.0 - smoothstep(0.76, 1.0, t))

	_box_shape.size = Vector3(_width * 0.86, _height, maxf(1.0, step * 1.45))
	_shape_query.shape = _box_shape
	_shape_query.collision_mask = LAYER_ENEMY_HURTBOX if _reflected else LAYER_PLAYER_HURTBOX
	_shape_query.transform = Transform3D(Basis(Vector3.UP, atan2(_dir.x, _dir.z)), global_position)

	for entry: Dictionary in space.intersect_shape(_shape_query, 8):
		var hurtbox := entry.get("collider") as HurtboxComponent
		if hurtbox == null:
			continue
		var hid := hurtbox.get_instance_id()
		if hid in _hit_ids:
			continue
		_hit_ids.append(hid)
		if _reflected:
			var info := DamageInfo.new(_reflect_damage, DamageInfo.Type.WIND, _dir * (_knockback * 0.5), null)
			info.direction = _dir
			if hurtbox.receive_hit(info):
				CombatFx.spawn_hit(global_position, Vector3.UP, REFLECT_PRIMARY, 1.25)
				ScreenShake.add_trauma(0.24)
				cancel_and_free()
				return
		else:
			var info := DamageInfo.new(_damage, DamageInfo.Type.WIND, _dir * _knockback, _owner_boss)
			info.direction = _dir
			hurtbox.receive_hit(info)

	if _traveled >= _max_dist:
		cancel_and_free()


## Phản đòn bởi chiêu Gió E: bay thẳng đúng hướng gió E thổi tới (KHÔNG tự track vào gấu), đổi màu cam và đổi phe sang player.
func _on_wind_pushed(impulse: Vector3) -> void:
	if _spent or _reflected:
		return
	_reflected = true
	_hit_ids.clear()
	_traveled = 0.0
	_max_dist = maxf(_max_dist * 1.25, 24.0)
	_speed *= 1.25

	var blast_dir := Vector3(impulse.x, 0.0, impulse.z)
	if blast_dir.length_squared() > 0.001:
		_dir = blast_dir.normalized()
	else:
		_dir = -_dir
	rotation = Vector3(0.0, atan2(_dir.x, _dir.z), -_tilt_rad)

	_shape_query.collision_mask = LAYER_ENEMY_HURTBOX
	if _wind_receiver != null:
		_wind_receiver.set_deferred(&"monitorable", false)

	_material.set_shader_parameter(&"color_primary", REFLECT_PRIMARY)
	_material.set_shader_parameter(&"color_core", REFLECT_CORE)
	_material.set_shader_parameter(&"glow_energy", 2.65)
	_material.set_shader_parameter(&"fade", 1.0)

	CombatFx.spawn_hit(global_position, Vector3.UP, REFLECT_PRIMARY, 1.05)
	ScreenShake.add_trauma(0.18)
	if is_instance_valid(_owner_boss) and _owner_boss.has_method(&"play_sfx_at"):
		_owner_boss.call(&"play_sfx_at", &"reflect_wave", global_position)
