class_name JarlShieldChargeFx
extends Node3D
## Điều khiển toàn bộ hiệu ứng cho đòn Húc Khiên Xuyên Sân (Shield Charge):
## 1) Dải cảnh báo dài tới tận mép tường phía trước kèm mũi tên chevron chĩa đúng chiều lao & chớp khóa hướng.
## 2) Mũi cày gió băng chữ V + vệt tuyết & sao lấp lánh bọc trước mặt khiên lúc gấu lao tốc độ cao.
## 3) Vụ nổ băng dội ngược + sóng chấn động + rung màn hình khi húc chạm tường.

const TETHER_SHADER := preload("res://entities/bosses/ice/frostguard_jarl/fx/shaders/jarl_ice_tether.gdshader")

var _boss: FrostguardJarl
var _lane_mesh: MeshInstance3D
var _lane_mat: ShaderMaterial
var _lane_sparks: CPUParticles3D
var _lane_light: OmniLight3D

var _plow_root: Node3D
var _plow_mesh: MeshInstance3D
var _plow_mat: ShaderMaterial
var _charge_snow: CPUParticles3D
var _charge_sparkles: CPUParticles3D
var _charge_light: OmniLight3D
var _rng := RandomNumberGenerator.new()


func setup(boss: FrostguardJarl) -> void:
	_boss = boss
	_rng.randomize()
	_build_telegraph_lane()
	_build_charge_ram()
	hide_all()


func show_telegraph(origin_floor: Vector3, dir: Vector3, width: float, length: float, progress: float, locked: bool) -> void:
	if not is_instance_valid(_lane_mesh):
		return
	var flat_dir := Vector3(dir.x, 0.0, dir.z).normalized()
	if flat_dir.is_zero_approx():
		flat_dir = Vector3.BACK
	var clamped_len := maxf(length, 1.5)
	var mid := Vector3(origin_floor.x, 0.06, origin_floor.z) + flat_dir * (clamped_len * 0.5)
	var yaw := atan2(flat_dir.x, flat_dir.z)

	_lane_mesh.visible = true
	_lane_mesh.global_position = mid
	_lane_mesh.rotation = Vector3(0.0, yaw, 0.0)
	_lane_mesh.scale = Vector3(maxf(width, 1.2), 1.0, clamped_len)
	_lane_mat.set_shader_parameter(&"span_length", clamped_len)
	_lane_mat.set_shader_parameter(&"progress", clampf(progress, 0.0, 1.0))
	_lane_mat.set_shader_parameter(&"close_progress", 0.0)
	_lane_mat.set_shader_parameter(&"intensity", lerpf(1.75, 2.85, progress) + (0.65 if locked else 0.0))

	if is_instance_valid(_lane_sparks):
		_lane_sparks.global_position = mid + Vector3.UP * 0.14
		_lane_sparks.rotation = Vector3(0.0, yaw, 0.0)
		_lane_sparks.emission_box_extents = Vector3(maxf(width, 1.2) * 0.44, 0.12, clamped_len * 0.48)
		_lane_sparks.emitting = true
	if is_instance_valid(_lane_light):
		_lane_light.visible = true
		_lane_light.global_position = Vector3(origin_floor.x, 1.35, origin_floor.z) + flat_dir * minf(clamped_len * 0.35, 6.0)
		_lane_light.light_energy = lerpf(1.8, 4.6, progress)


func trigger_lock_flash(origin_floor: Vector3, dir: Vector3, length: float) -> void:
	if not is_inside_tree():
		return
	var host: Node = get_parent() if get_parent() != null else self
	var flat_dir := Vector3(dir.x, 0.0, dir.z).normalized()
	if flat_dir.is_zero_approx():
		flat_dir = Vector3.BACK
	var shield_p := origin_floor + flat_dir * 1.45 + Vector3.UP * 1.55
	JarlSlashAftermath.spawn_anticipation_flare(host, shield_p, 2.55, 0.22)
	JarlSlashAftermath.spawn_flash_light(host, shield_p, 6.5, 10.0, 0.20)
	var mid_p := origin_floor + flat_dir * minf(length * 0.5, 10.0) + Vector3.UP * 0.35
	JarlSlashAftermath.spawn_anticipation_flare(host, mid_p, 1.85, 0.18)


func hide_telegraph() -> void:
	if is_instance_valid(_lane_mesh):
		_lane_mesh.visible = false
	if is_instance_valid(_lane_sparks):
		_lane_sparks.emitting = false
	if is_instance_valid(_lane_light):
		_lane_light.visible = false


func set_charge_ram_active(active: bool, world_origin: Vector3 = Vector3.ZERO, dir: Vector3 = Vector3.BACK, width: float = 2.8) -> void:
	if not is_instance_valid(_plow_root):
		return
	_plow_root.visible = active
	if is_instance_valid(_charge_snow):
		_charge_snow.emitting = active
	if is_instance_valid(_charge_sparkles):
		_charge_sparkles.emitting = active
	if is_instance_valid(_charge_light):
		_charge_light.visible = active
	if active:
		update_charge_ram(world_origin, dir, width)


func update_charge_ram(world_origin: Vector3, dir: Vector3, width: float) -> void:
	if not is_instance_valid(_plow_root) or not _plow_root.visible:
		return
	var flat_dir := Vector3(dir.x, 0.0, dir.z).normalized()
	if flat_dir.is_zero_approx():
		flat_dir = Vector3.BACK
	var yaw := atan2(flat_dir.x, flat_dir.z)
	_plow_root.global_position = world_origin + flat_dir * 1.95 + Vector3.UP * 1.55
	_plow_root.rotation = Vector3(0.0, yaw, 0.0)
	var w_scale := clampf(width / 2.6, 0.72, 2.2)
	_plow_mesh.scale = Vector3(w_scale * 1.24, 1.18, 1.28)


func spawn_wall_crash(fx: JarlIceFx, hit_pos: Vector3, hit_normal: Vector3, shard_count: int, spread_speed: float, shake_trauma: float) -> void:
	if not is_inside_tree():
		return
	var n := Vector3(hit_normal.x, 0.0, hit_normal.z).normalized()
	if n.is_zero_approx():
		n = Vector3.BACK
	var host: Node = get_parent() if get_parent() != null else self
	var impact := Vector3(hit_pos.x, maxf(hit_pos.y, 1.25), hit_pos.z) + n * 0.20
	if is_instance_valid(fx):
		fx.spawn_directional_shatter(impact, n, maxi(shard_count + 4, 18), spread_speed * 1.45, 1.35)
	JarlSlashAftermath.spawn_wall_ice_splash(host, Vector3(hit_pos.x, 0.1, hit_pos.z), n, 3.6, fx)
	JarlSlashAftermath.spawn_shockwave_v2(host, impact, 0.45, 4.2, 0.36, n)
	JarlSlashAftermath.spawn_shockwave_v2(host, Vector3(hit_pos.x, 0.12, hit_pos.z) + n * 0.4, 0.55, 4.6, 0.38, Vector3.UP)
	JarlSlashAftermath.spawn_flash_light(host, impact, 8.0, 12.0, 0.24)
	var shake := get_node_or_null(^"/root/ScreenShake")
	if shake != null and shake.has_method(&"add_trauma") and shake_trauma > 0.0:
		shake.call(&"add_trauma", shake_trauma)


func hide_all() -> void:
	hide_telegraph()
	set_charge_ram_active(false)


func _build_telegraph_lane() -> void:
	_lane_mesh = MeshInstance3D.new()
	_lane_mesh.name = "ShieldChargeTelegraphLane"
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.0, 1.0)
	_lane_mesh.mesh = pm
	_lane_mat = ShaderMaterial.new()
	_lane_mat.shader = TETHER_SHADER
	_lane_mat.set_shader_parameter(&"mode", 2)
	_lane_mat.set_shader_parameter(&"deep_color", Color(0.02, 0.26, 0.78, 1.0))
	_lane_mat.set_shader_parameter(&"body_color", Color(0.18, 0.82, 1.0, 1.0))
	_lane_mat.set_shader_parameter(&"core_color", Color(0.95, 0.99, 1.0, 1.0))
	_lane_mat.set_shader_parameter(&"intensity", 2.15)
	_lane_mat.set_shader_parameter(&"seed", _rng.randf_range(0.0, 20.0))
	_lane_mesh.material_override = _lane_mat
	_lane_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lane_mesh.top_level = true
	# Tắt nội suy vật lý trên dải cảnh báo để góc xoay qua biên +-PI không bao giờ giật xoay vòng.
	_lane_mesh.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_lane_mesh)

	_lane_sparks = CPUParticles3D.new()
	_lane_sparks.amount = 24
	_lane_sparks.lifetime = 0.42
	var qm := QuadMesh.new()
	qm.size = Vector2(0.34, 0.34)
	_lane_sparks.mesh = qm
	_lane_sparks.material_override = JarlShieldMeshes.get_sparkle_material()
	_lane_sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lane_sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_lane_sparks.direction = Vector3.UP
	_lane_sparks.spread = 18.0
	_lane_sparks.initial_velocity_min = 1.8
	_lane_sparks.initial_velocity_max = 4.6
	_lane_sparks.gravity = Vector3.ZERO
	_lane_sparks.top_level = true
	_lane_sparks.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_lane_sparks.emitting = false
	add_child(_lane_sparks)

	_lane_light = OmniLight3D.new()
	_lane_light.light_color = Color(0.28, 0.86, 1.0)
	_lane_light.omni_range = 12.0
	_lane_light.light_energy = 2.4
	_lane_light.shadow_enabled = false
	_lane_light.top_level = true
	_lane_light.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_lane_light.visible = false
	add_child(_lane_light)


func _build_charge_ram() -> void:
	_plow_root = Node3D.new()
	_plow_root.name = "ShieldChargePlowRoot"
	_plow_root.top_level = true
	_plow_root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_plow_root)

	_plow_mesh = MeshInstance3D.new()
	_plow_mesh.mesh = JarlShieldMeshes.get_charge_plow_mesh()
	_plow_mat = ShaderMaterial.new()
	_plow_mat.shader = TETHER_SHADER
	_plow_mat.set_shader_parameter(&"mode", 1)
	_plow_mat.set_shader_parameter(&"deep_color", Color(0.03, 0.30, 0.85, 1.0))
	_plow_mat.set_shader_parameter(&"body_color", Color(0.24, 0.86, 1.0, 1.0))
	_plow_mat.set_shader_parameter(&"core_color", Color(0.96, 1.0, 1.0, 1.0))
	_plow_mat.set_shader_parameter(&"intensity", 2.25)
	_plow_mesh.material_override = _plow_mat
	_plow_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_plow_root.add_child(_plow_mesh)

	_charge_snow = CPUParticles3D.new()
	_charge_snow.amount = 34
	_charge_snow.lifetime = 0.44
	_charge_snow.local_coords = false
	var sq := QuadMesh.new()
	sq.size = Vector2(0.75, 0.75)
	_charge_snow.mesh = sq
	_charge_snow.material_override = JarlIceFx.get_snow_material()
	_charge_snow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_charge_snow.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_charge_snow.emission_box_extents = Vector3(1.1, 0.45, 0.45)
	_charge_snow.position = Vector3(0.0, -1.05, -0.35)
	_charge_snow.direction = Vector3(0.0, 0.55, -0.85)
	_charge_snow.spread = 58.0
	_charge_snow.initial_velocity_min = 3.5
	_charge_snow.initial_velocity_max = 8.2
	_charge_snow.gravity = Vector3(0.0, -6.5, 0.0)
	_charge_snow.scale_amount_min = 0.65
	_charge_snow.scale_amount_max = 1.65
	_charge_snow.emitting = false
	_plow_root.add_child(_charge_snow)

	_charge_sparkles = CPUParticles3D.new()
	_charge_sparkles.amount = 26
	_charge_sparkles.lifetime = 0.36
	_charge_sparkles.local_coords = false
	var gq := QuadMesh.new()
	gq.size = Vector2(0.42, 0.42)
	_charge_sparkles.mesh = gq
	_charge_sparkles.material_override = JarlShieldMeshes.get_sparkle_material()
	_charge_sparkles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_charge_sparkles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_charge_sparkles.emission_box_extents = Vector3(1.15, 0.95, 0.55)
	_charge_sparkles.direction = Vector3(0.0, 0.2, -1.0)
	_charge_sparkles.spread = 42.0
	_charge_sparkles.initial_velocity_min = 2.0
	_charge_sparkles.initial_velocity_max = 5.5
	_charge_sparkles.gravity = Vector3.ZERO
	_charge_sparkles.scale_amount_min = 0.55
	_charge_sparkles.scale_amount_max = 1.35
	_charge_sparkles.emitting = false
	_plow_root.add_child(_charge_sparkles)

	_charge_light = OmniLight3D.new()
	_charge_light.light_color = Color(0.32, 0.88, 1.0)
	_charge_light.omni_range = 9.5
	_charge_light.light_energy = 4.4
	_charge_light.shadow_enabled = false
	_charge_light.visible = false
	_plow_root.add_child(_charge_light)
