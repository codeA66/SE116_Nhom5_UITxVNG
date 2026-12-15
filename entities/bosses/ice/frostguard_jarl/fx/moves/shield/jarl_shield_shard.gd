class_name JarlShieldShard
extends Node3D
## Tia lao băng pha lê nâng cấp cho loạt 10 tia quạt từ Khiên Băng:
## - Mũi lao pha lê đa diện sắc nét quay dọc trục bắt tia lấp lánh
## - Vỏ nón xé gió băng ôm mũi + vệt sao lấp lánh kéo theo trong không gian world
## - Chớp quạt khi bắn từ mặt khiên + nổ dăm băng bật hướng & vòng chấn động lạnh khi va chạm

var _boss: Enemy
var _fx: JarlIceFx
var _dir: Vector3 = Vector3.BACK
var _speed: float = 22.0
var _max_range: float = 34.0
var _traveled: float = 0.0
var _radius: float = 0.48
var _damage: int = 100
var _knockback: float = 7.0
var _hit_done: bool = false
var _lance_pivot: Node3D
var _cone_mesh: MeshInstance3D
var _trail_sparkles: CPUParticles3D
var _trail_mist: CPUParticles3D
var _ray := PhysicsRayQueryParameters3D.new()
var _sphere := SphereShape3D.new()
var _shape_query := PhysicsShapeQueryParameters3D.new()


func launch(
	boss: Enemy,
	fx: JarlIceFx,
	origin: Vector3,
	dir: Vector3,
	speed: float,
	max_range: float,
	radius: float,
	damage: int,
	knockback: float
) -> void:
	_boss = boss
	_fx = fx
	_dir = dir.normalized()
	if _dir.is_zero_approx():
		_dir = Vector3.BACK
	_speed = maxf(speed, 1.0)
	_max_range = maxf(max_range, 1.0)
	_radius = maxf(radius, 0.15)
	_damage = damage
	_knockback = knockback
	global_position = origin
	look_at(origin + _dir, Vector3.UP, true)

	# 1. Mũi lao pha lê đa diện xoay nhẹ quanh trục bay (+Z) để từng mặt vát lấp lánh rõ rệt.
	_lance_pivot = Node3D.new()
	add_child(_lance_pivot)
	var mi := MeshInstance3D.new()
	mi.mesh = JarlShieldMeshes.get_lance_mesh()
	mi.material_override = JarlShieldMeshes.get_lance_crystal_material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var scale_r := clampf(_radius / 0.48, 0.65, 1.85)
	mi.scale = Vector3(scale_r * 1.15, scale_r * 1.15, scale_r * 1.25)
	_lance_pivot.add_child(mi)

	# 2. Vỏ nón xé gió băng ôm quanh đầu mũi lao.
	_cone_mesh = MeshInstance3D.new()
	_cone_mesh.mesh = JarlShieldMeshes.get_lance_cone_mesh()
	_cone_mesh.material_override = JarlShieldMeshes.get_lance_cone_material()
	_cone_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cone_mesh.scale = Vector3(scale_r * 1.05, scale_r * 1.05, scale_r * 1.18)
	_cone_mesh.position = Vector3(0.0, 0.0, 0.16 * scale_r)
	add_child(_cone_mesh)

	# 3. Vệt sao băng lấp lánh 4 cánh kéo dài trong không gian world phía sau mũi lao.
	_trail_sparkles = CPUParticles3D.new()
	_trail_sparkles.amount = 14
	_trail_sparkles.lifetime = 0.28
	_trail_sparkles.local_coords = false
	var sqm := QuadMesh.new()
	sqm.size = Vector2(0.32, 0.32)
	_trail_sparkles.mesh = sqm
	_trail_sparkles.material_override = JarlShieldMeshes.get_sparkle_material()
	_trail_sparkles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_trail_sparkles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_trail_sparkles.emission_sphere_radius = 0.16 * scale_r
	_trail_sparkles.direction = Vector3(0.0, 0.1, -1.0)
	_trail_sparkles.spread = 28.0
	_trail_sparkles.initial_velocity_min = 0.6
	_trail_sparkles.initial_velocity_max = 1.9
	_trail_sparkles.gravity = Vector3.ZERO
	_trail_sparkles.scale_amount_min = 0.55
	_trail_sparkles.scale_amount_max = 1.25
	_trail_sparkles.position = Vector3(0.0, 0.0, -0.35)
	add_child(_trail_sparkles)

	# 4. Làn bụi tuyết mảnh mờ ôm đuôi lao (giữ nhẹ GPU).
	_trail_mist = CPUParticles3D.new()
	_trail_mist.amount = 8
	_trail_mist.lifetime = 0.24
	_trail_mist.local_coords = false
	var mqm := QuadMesh.new()
	mqm.size = Vector2(0.34, 0.34)
	_trail_mist.mesh = mqm
	_trail_mist.material_override = JarlIceFx.get_snow_material()
	_trail_mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_trail_mist.direction = Vector3(0.0, 0.08, -1.0)
	_trail_mist.spread = 22.0
	_trail_mist.initial_velocity_min = 0.4
	_trail_mist.initial_velocity_max = 1.2
	_trail_mist.gravity = Vector3.ZERO
	_trail_mist.scale_amount_min = 0.45
	_trail_mist.scale_amount_max = 1.05
	_trail_mist.position = Vector3(0.0, 0.0, -0.45)
	add_child(_trail_mist)

	_ray.collision_mask = JarlIceFx.LAYER_WORLD
	_ray.collide_with_areas = false
	_ray.collide_with_bodies = true
	_sphere.radius = _radius
	_shape_query.shape = _sphere
	_shape_query.collision_mask = JarlIceFx.LAYER_PLAYER_HURTBOX
	_shape_query.collide_with_areas = true
	_shape_query.collide_with_bodies = false


func _physics_process(delta: float) -> void:
	if _hit_done:
		return
	if is_instance_valid(_lance_pivot):
		_lance_pivot.rotation.z += delta * 9.5

	var step := _speed * delta
	var next := global_position + _dir * step
	var space := get_world_3d().direct_space_state
	_ray.from = global_position
	_ray.to = next
	var wall_hit := space.intersect_ray(_ray)
	var end_pos: Vector3 = wall_hit["position"] if not wall_hit.is_empty() else next
	var wall_normal: Vector3 = wall_hit["normal"] if not wall_hit.is_empty() else -_dir

	# Quét dọc đoạn bay tránh tunneling khi tốc độ đạn cao.
	var seg_len := global_position.distance_to(end_pos)
	var samples := clampi(int(ceilf(seg_len / maxf(_radius * 1.4, 0.35))), 1, 5)
	for s_idx: int in range(samples):
		var frac := float(s_idx + 1) / float(samples)
		var sample_pos := global_position.lerp(end_pos, frac)
		_shape_query.transform = Transform3D(Basis.IDENTITY, sample_pos)
		for hit: Dictionary in space.intersect_shape(_shape_query, 4):
			var hb := hit["collider"] as HurtboxComponent
			if hb != null and hb.owner is Player:
				var src: Node = _boss if is_instance_valid(_boss) else null
				var info := DamageInfo.new(_damage, DamageInfo.Type.ICE, _dir * _knockback, src)
				info.direction = _dir
				hb.receive_hit(info)
				_explode(sample_pos, -_dir, true)
				return

	if not wall_hit.is_empty() or _traveled + step >= _max_range:
		_explode(end_pos, wall_normal, not wall_hit.is_empty())
		return
	global_position = next
	_traveled += step


func _explode(pos: Vector3, out_normal: Vector3, with_ring: bool) -> void:
	_hit_done = true
	if is_instance_valid(_fx):
		_fx.spawn_directional_shatter(pos, out_normal, 7, 5.8, 0.72)
		if with_ring and get_parent() != null:
			JarlSlashAftermath.spawn_shockwave_v2(get_parent(), pos + out_normal * 0.08, 0.16, 1.35, 0.24, out_normal)
	queue_free()


## Chớp quạt tinh thể & vòng sóng lạnh ngay mặt khiên khi phóng loạt 10 tia lao băng.
static func spawn_muzzle_fan_burst(parent_node: Node, fx: JarlIceFx, origin: Vector3, forward_dir: Vector3) -> void:
	if not is_instance_valid(parent_node):
		return
	var flat_dir := Vector3(forward_dir.x, 0.0, forward_dir.z).normalized()
	if flat_dir.is_zero_approx():
		flat_dir = Vector3.BACK
	JarlSlashAftermath.spawn_shockwave_v2(parent_node, origin + flat_dir * 0.25, 0.38, 3.6, 0.32, flat_dir)
	JarlSlashAftermath.spawn_shockwave_v2(parent_node, Vector3(origin.x, 0.12, origin.z), 0.45, 3.8, 0.34, Vector3.UP)
	JarlSlashAftermath.spawn_anticipation_flare(parent_node, origin + flat_dir * 0.2, 2.35, 0.24)
	JarlSlashAftermath.spawn_flash_light(parent_node, origin + flat_dir * 0.35, 6.2, 9.5, 0.24)
	if is_instance_valid(fx):
		fx.spawn_directional_shatter(origin + flat_dir * 0.25, flat_dir, 10, 7.6, 0.78)
