class_name JarlSlashRift
extends Node3D
## Thực thể độc lập của 1H_slash (bản nâng cấp VFX đa tầng):
## 1) Lưỡi liềm băng 2 tầng FBM bay ngang (1 hit) + khắc vệt lỗ không gian băng Parallax Voronoi + mép băng vỡ 2 bờ.
## 2) Chạm tường -> ép bẹt wall_press + Wall Ice Splash áp pháp tuyến tường + tích lực 0.5s sôi sương lạnh.
## 3) Đồng loạt bật 3 biến thể cụm tinh thể bất đối xứng (1 hit, overshoot giật mạnh) -> rạn nứt sáng -> nổ mảnh + sao + dải lạnh.
## 4) Dư chấn 0.65s CHỈ HÌNH ẢNH (0 sát thương): vệt khe khép mượt bằng Voronoi erosion + sương lạnh tan dần rồi tự giải phóng.

signal wall_hit
signal finished

enum Phase { FLYING, RIFT_WAIT, ERUPTING, AFTERMATH, DONE }

const WALL_PRESS_TIME: float = 0.14
const ERUPT_SNAP_TIME: float = 0.09
const CRACK_PREVIEW_TIME: float = 0.15
const AFTERMATH_DURATION: float = 0.65
const RIM_SHARD_STEP: float = 1.45

var _boss: Enemy
var _fx: JarlIceFx
var _data: FrostguardJarlPhase1Data
var _dir: Vector3 = Vector3.BACK
var _origin: Vector3 = Vector3.ZERO
var _traveled: float = 0.0
var _next_rim_z: float = 0.9
var _phase: Phase = Phase.FLYING
var _timer: float = 0.0
var _wall_press_elapsed: float = -1.0
var _wall_normal: Vector3 = Vector3.FORWARD

var _arc_node: Node3D
var _arc_mat_main: ShaderMaterial
var _arc_mat_glow: ShaderMaterial
var _arc_particles: CPUParticles3D
var _rift_mesh: MeshInstance3D
var _rift_mat: ShaderMaterial
var _rim_container: Node3D
var _charge_mist: CPUParticles3D
var _light: OmniLight3D

## Giữ _spikes_mm trỏ tới cụm chính để công cụ kiểm tra/test vẫn nhận diện trực tiếp.
var _spikes_mm: MultiMeshInstance3D
var _cluster_mms: Array[MultiMeshInstance3D] = []
var _cluster_records: Array[Dictionary] = []
var _cluster_mat: ShaderMaterial

var _arc_hits: Array[HurtboxComponent] = []
var _eruption_hits: Array[HurtboxComponent] = []
var _ray := PhysicsRayQueryParameters3D.new()
var _box := BoxShape3D.new()
var _shape_query := PhysicsShapeQueryParameters3D.new()
var _rng := RandomNumberGenerator.new()


func launch(boss: Enemy, fx: JarlIceFx, data: FrostguardJarlPhase1Data, origin: Vector3, dir: Vector3) -> void:
	_boss = boss
	_fx = fx
	_data = data
	_rng.randomize()
	_origin = Vector3(origin.x, 0.0, origin.z)
	_dir = Vector3(dir.x, 0.0, dir.z).normalized()
	if _dir.is_zero_approx():
		_dir = Vector3.BACK
	global_position = _origin
	rotation.y = atan2(_dir.x, _dir.z)

	_build_visuals()
	_ray.collision_mask = JarlIceFx.LAYER_WORLD
	_ray.collide_with_areas = false
	_ray.collide_with_bodies = true
	_shape_query.shape = _box
	_shape_query.collision_mask = JarlIceFx.LAYER_PLAYER_HURTBOX
	_shape_query.collide_with_areas = true
	_shape_query.collide_with_bodies = false


func force_cancel() -> void:
	if _phase == Phase.DONE:
		return
	_phase = Phase.DONE
	queue_free()


func _build_visuals() -> void:
	_arc_node = Node3D.new()
	_arc_node.position = Vector3(0.0, 0.92, 0.0)
	add_child(_arc_node)

	var arc_mesh := JarlSlashMeshes.build_horizontal_crescent_mesh(_data.slash_width * 1.12, 2.35, 0.36)
	_arc_mat_main = JarlIceFx.make_slash_material(2.05)
	_arc_mat_main.set_shader_parameter(&"mode", 0)
	_arc_mat_main.set_shader_parameter(&"seed", _rng.randf_range(0.0, 20.0))

	var main_arc := MeshInstance3D.new()
	main_arc.mesh = arc_mesh
	main_arc.material_override = _arc_mat_main
	main_arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_arc_node.add_child(main_arc)

	# Lớp hào quang lạnh bao ngoài hơi rộng & thấp hơn để lưỡi sóng có chiều sâu khí động học.
	_arc_mat_glow = JarlIceFx.make_slash_material(1.15)
	_arc_mat_glow.set_shader_parameter(&"mode", 0)
	_arc_mat_glow.set_shader_parameter(&"deep_color", Color(0.015, 0.14, 0.46, 1.0))
	_arc_mat_glow.set_shader_parameter(&"body_color", Color(0.08, 0.56, 0.98, 1.0))
	_arc_mat_glow.set_shader_parameter(&"seed", _rng.randf_range(0.0, 20.0))

	var glow_arc := MeshInstance3D.new()
	glow_arc.mesh = arc_mesh
	glow_arc.material_override = _arc_mat_glow
	glow_arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow_arc.scale = Vector3(1.14, 1.25, 1.22)
	glow_arc.position = Vector3(0.0, -0.08, -0.14)
	_arc_node.add_child(glow_arc)

	# Bụi tuyết mịn & mảnh tinh thể văng ra 2 bên sừng lưỡi sóng khi bay.
	_arc_particles = CPUParticles3D.new()
	_arc_particles.amount = 26
	_arc_particles.lifetime = 0.34
	var qm := QuadMesh.new()
	qm.size = Vector2(0.42, 0.42)
	_arc_particles.mesh = qm
	_arc_particles.material_override = JarlIceFx.get_snow_material()
	_arc_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_arc_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_arc_particles.emission_box_extents = Vector3(_data.slash_width * 0.48, 0.28, 0.35)
	_arc_particles.direction = Vector3(0.0, 0.35, -1.0)
	_arc_particles.spread = 48.0
	_arc_particles.initial_velocity_min = 1.6
	_arc_particles.initial_velocity_max = 4.2
	_arc_particles.gravity = Vector3(0.0, -1.2, 0.0)
	_arc_particles.scale_amount_min = 0.5
	_arc_particles.scale_amount_max = 1.35
	_arc_node.add_child(_arc_particles)

	var shard_wake := CPUParticles3D.new()
	shard_wake.amount = 14
	shard_wake.lifetime = 0.28
	shard_wake.mesh = JarlIceFx.get_crystal_mesh()
	shard_wake.material_override = JarlIceFx.get_crystal_material()
	shard_wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shard_wake.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	shard_wake.emission_box_extents = Vector3(_data.slash_width * 0.45, 0.22, 0.25)
	shard_wake.direction = Vector3(0.0, 0.5, -1.0)
	shard_wake.spread = 65.0
	shard_wake.initial_velocity_min = 2.0
	shard_wake.initial_velocity_max = 5.2
	shard_wake.gravity = Vector3(0.0, -9.5, 0.0)
	shard_wake.scale_amount_min = 0.08
	shard_wake.scale_amount_max = 0.20
	_arc_node.add_child(shard_wake)

	# Mặt phẳng vệt lỗ không gian băng Parallax + Voronoi (rộng hơn slash_width nhẹ để có viền sương tối ôm nền).
	_rift_mesh = MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(_data.slash_width * 1.24, 1.0)
	_rift_mesh.mesh = plane
	_rift_mat = JarlIceFx.make_rift_material(false)
	_rift_mat.set_shader_parameter(&"rift_length", 1.0)
	_rift_mat.set_shader_parameter(&"warning_progress", 0.0)
	_rift_mat.set_shader_parameter(&"close_progress", 0.0)
	_rift_mat.set_shader_parameter(&"seed", _rng.randf_range(0.0, 30.0))
	_rift_mesh.material_override = _rift_mat
	_rift_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rift_mesh.position = Vector3(0.0, 0.045, 0.5)
	add_child(_rift_mesh)

	_rim_container = Node3D.new()
	add_child(_rim_container)

	# Đèn điểm xanh lạnh chạy theo lưỡi sóng, sau đó chiếu sáng vực băng và bùng sáng khi bật gai.
	_light = OmniLight3D.new()
	_light.light_color = Color(0.24, 0.80, 1.0)
	_light.omni_range = 7.5
	_light.light_energy = 3.2
	_light.shadow_enabled = false
	_light.position = Vector3(0.0, 1.15, 0.0)
	add_child(_light)


func _physics_process(delta: float) -> void:
	_step_wall_press_visual(delta)
	match _phase:
		Phase.FLYING:
			_step_flying(delta)
		Phase.RIFT_WAIT:
			_step_rift_wait(delta)
		Phase.ERUPTING:
			_step_erupting(delta)
		Phase.AFTERMATH:
			_step_aftermath(delta)


func _step_wall_press_visual(delta: float) -> void:
	if _wall_press_elapsed < 0.0 or not is_instance_valid(_arc_node):
		return
	_wall_press_elapsed += delta
	var u := clampf(_wall_press_elapsed / WALL_PRESS_TIME, 0.0, 1.0)
	_arc_mat_main.set_shader_parameter(&"wall_press", u)
	_arc_mat_main.set_shader_parameter(&"dissolve", u * 0.65)
	_arc_mat_glow.set_shader_parameter(&"wall_press", u)
	_arc_mat_glow.set_shader_parameter(&"dissolve", u * 0.72)
	_arc_node.scale = Vector3(lerpf(1.0, 1.18, u), 1.0, lerpf(1.0, 0.32, u))
	if u >= 1.0:
		_arc_node.visible = false
		_wall_press_elapsed = -1.0


func _step_flying(delta: float) -> void:
	var step: float = _data.slash_speed * delta
	var cur_world := _origin + _dir * _traveled
	var next_world := _origin + _dir * (_traveled + step)
	var space := get_world_3d().direct_space_state
	_ray.from = cur_world + Vector3.UP * 1.1
	_ray.to = next_world + Vector3.UP * 1.1
	var wall := space.intersect_ray(_ray)
	var hit_wall := not wall.is_empty()
	if hit_wall:
		var wall_p: Vector3 = wall["position"]
		_wall_normal = wall["normal"]
		step = Vector2(wall_p.x - cur_world.x, wall_p.z - cur_world.z).length()

	# Quét hitbox vòng cung ngang theo bước để không lướt hụt ở tốc độ cao.
	_box.size = Vector3(_data.slash_width, _data.slash_height, maxf(step + 0.9, 1.0))
	var mid_world := cur_world + _dir * (step * 0.5) + Vector3.UP * (_data.slash_height * 0.5)
	_shape_query.transform = Transform3D(Basis(Vector3.UP, rotation.y), mid_world)
	for hit: Dictionary in space.intersect_shape(_shape_query, 6):
		var hb := hit["collider"] as HurtboxComponent
		if hb != null and hb.owner is Player and not hb in _arc_hits:
			_arc_hits.append(hb)
			var src: Node = _boss if is_instance_valid(_boss) else null
			var info := DamageInfo.new(_data.slash_damage, DamageInfo.Type.ICE, _dir * _data.slash_knockback, src)
			info.direction = _dir
			hb.receive_hit(info)

	_traveled += step
	_arc_node.position.z = _traveled
	_light.position = Vector3(0.0, 1.15, _traveled)

	var safe_len := maxf(_traveled, 0.6)
	_rift_mesh.scale.z = safe_len
	_rift_mesh.position.z = safe_len * 0.5
	_rift_mat.set_shader_parameter(&"rift_length", safe_len)

	# Rải mép băng vỡ 3D dọc hai bờ vệt nứt ngay khi lưỡi sóng cắt ngang sàn.
	while _next_rim_z <= _traveled - 0.35:
		_spawn_rim_pair(_next_rim_z)
		_next_rim_z += RIM_SHARD_STEP

	if hit_wall or _traveled >= _data.slash_max_distance:
		if not hit_wall:
			_wall_normal = -_dir
		_on_wall_impact(_origin + _dir * _traveled)


func _spawn_rim_pair(z_local: float) -> void:
	var half_w := _data.slash_width * 0.48
	for side: float in [-1.0, 1.0]:
		var mi := MeshInstance3D.new()
		mi.mesh = JarlSlashMeshes.get_rim_shard_mesh()
		mi.material_override = JarlIceFx.get_crystal_material()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var h := _rng.randf_range(0.32, 0.62)
		var w := _rng.randf_range(0.30, 0.50)
		mi.position = Vector3(side * (half_w + _rng.randf_range(-0.14, 0.14)), 0.0, z_local + _rng.randf_range(-0.25, 0.25))
		mi.rotation = Vector3(_rng.randf_range(-0.24, 0.24), _rng.randf_range(-PI, PI), side * _rng.randf_range(-0.42, -0.18))
		mi.scale = Vector3(w, h, w)
		_rim_container.add_child(mi)


func _on_wall_impact(impact_world: Vector3) -> void:
	_phase = Phase.RIFT_WAIT
	_timer = 0.0
	_wall_press_elapsed = 0.0
	if is_instance_valid(_arc_particles):
		_arc_particles.emitting = false
	_light.position = Vector3(0.0, 1.0, _traveled * 0.5)
	_light.omni_range = clampf(_traveled * 0.65, 6.0, 16.0)
	_light.light_energy = 1.6

	# Mảng băng tuyết tạt tường áp pháp tuyến + 2 vòng xung kích tia băng + mảnh băng dội tường.
	var host := get_parent() if get_parent() != null else self
	JarlSlashAftermath.spawn_wall_ice_splash(host, impact_world, _wall_normal, _data.slash_width, _fx)

	# Sương lạnh mảnh bốc lên nhẹ dọc hai bờ khe trong 0.5s tích lực (giữ mặt khe Voronoi phía dưới sắc nét).
	_charge_mist = CPUParticles3D.new()
	_charge_mist.amount = clampi(int(_traveled * 1.8), 12, 34)
	_charge_mist.lifetime = 0.48
	var qm := QuadMesh.new()
	qm.size = Vector2(0.58, 0.58)
	_charge_mist.mesh = qm
	var soft_mist := JarlIceFx.get_snow_material().duplicate() as StandardMaterial3D
	soft_mist.albedo_color = Color(0.62, 0.90, 1.0, 0.40)
	_charge_mist.material_override = soft_mist
	_charge_mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_charge_mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_charge_mist.emission_box_extents = Vector3(_data.slash_width * 0.46, 0.14, maxf(_traveled * 0.48, 0.5))
	_charge_mist.position = Vector3(0.0, 0.18, _traveled * 0.5)
	_charge_mist.direction = Vector3.UP
	_charge_mist.spread = 32.0
	_charge_mist.initial_velocity_min = 1.6
	_charge_mist.initial_velocity_max = 3.8
	_charge_mist.gravity = Vector3(0.0, 0.6, 0.0)
	_charge_mist.scale_amount_min = 0.45
	_charge_mist.scale_amount_max = 1.05
	add_child(_charge_mist)
	wall_hit.emit()


func _step_rift_wait(delta: float) -> void:
	_timer += delta
	var wait_t := maxf(_data.rift_eruption_delay, 0.02)
	var u := clampf(_timer / wait_t, 0.0, 1.0)
	_rift_mat.set_shader_parameter(&"warning_progress", u)
	_light.light_energy = lerpf(1.4, 4.4, u * u)
	if _timer >= wait_t:
		_begin_eruption()


func _begin_eruption() -> void:
	_phase = Phase.ERUPTING
	_timer = 0.0
	if is_instance_valid(_boss) and _boss is FrostguardJarl:
		(_boss as FrostguardJarl).play_sfx_at(&"ice_spikes_erupt", _origin + _dir * (_traveled * 0.5), 0.0, 0.0, 0.0, true)
	if is_instance_valid(_charge_mist):
		_charge_mist.emitting = false
	_rift_mat.set_shader_parameter(&"warning_progress", 1.0)
	_light.light_energy = 5.6

	var length := maxf(_traveled, 1.5)
	# Tăng mật độ cụm gai để băng mọc dày gần bao phủ kín khe cắt cho đẹp và đầy khối.
	var spacing := maxf(_data.rift_spike_spacing * 0.72, 0.38)
	var count_rows := maxi(int(length / spacing), 3)
	var half_w := _data.slash_width * 0.48

	# Phân phối ngẫu nhiên vào 3 biến thể cụm tinh thể bất đối xứng phủ kín bề ngang & chiều dài khe.
	var buckets: Array[Array] = [[], [], []]
	for i: int in range(count_rows):
		var base_z := (float(i) + 0.5) * (length / float(count_rows))
		var cluster_n := _rng.randi_range(4, 5)
		for c_idx: int in range(cluster_n):
			# Chia đều băng ngang kết hợp jitter ngẫu nhiên để không bị hở lỗ trống lớn giữa khe.
			var lane_u := (float(c_idx) + _rng.randf_range(0.18, 0.82)) / float(cluster_n)
			var lx := lerpf(-half_w, half_w, lane_u)
			var lz := clampf(base_z + _rng.randf_range(-spacing * 0.45, spacing * 0.45), 0.22, length - 0.16)
			# Gai ở giữa khe cao hơn, gai sát hai mép thấp hơn và nghiêng tỏa ra ngoài cho silhouette giàu khối.
			var center_bias := 1.0 - clampf(absf(lx) / maxf(half_w, 0.1), 0.0, 1.0) * 0.30
			var h := _rng.randf_range(_data.rift_spike_height_min, _data.rift_spike_height_max) * center_bias
			var w := _rng.randf_range(0.68, 1.12)
			var outward_lean := signf(lx) * _rng.randf_range(0.08, 0.28)
			var b := Basis(Vector3.UP, _rng.randf_range(-PI, PI))
			b = Basis(Vector3.RIGHT, _rng.randf_range(-0.18, 0.18)) * Basis(Vector3.FORWARD, outward_lean) * b
			b = b * Basis.from_scale(Vector3(w, h, w))
			var variant := _rng.randi_range(0, 2)
			buckets[variant].append(Transform3D(b, Vector3(lx, 0.0, lz)))

	# Tạo bản sao vật liệu riêng cho đợt gai này để chạy hiệu ứng rạn nứt sáng trước lúc vỡ không ảnh hưởng node khác.
	_cluster_mat = JarlIceFx.get_crystal_material().duplicate() as ShaderMaterial
	_cluster_mat.set_shader_parameter(&"crack_intensity", 0.0)
	_cluster_mat.set_shader_parameter(&"crack_heat", 0.0)
	_cluster_mat.set_shader_parameter(&"glow_boost", 0.9)

	var variant_meshes := JarlSlashMeshes.get_cluster_meshes()
	_cluster_mms.clear()
	_cluster_records.clear()
	_spikes_mm = null
	for v_idx: int in range(3):
		var list: Array = buckets[v_idx]
		if list.is_empty():
			continue
		var mmi_idx := _cluster_mms.size()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = variant_meshes[v_idx]
		mm.instance_count = list.size()
		for k: int in range(list.size()):
			var xf: Transform3D = list[k] as Transform3D
			mm.set_instance_transform(k, xf)
			_cluster_records.append({"mmi_idx": mmi_idx, "inst_idx": k, "z": xf.origin.z})
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = _cluster_mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.scale.y = 0.04
		add_child(mmi)
		_cluster_mms.append(mmi)
		if _spikes_mm == null:
			_spikes_mm = mmi

	# Chuỗi sóng xung kích tia băng mặt đất + luồng tuyết bắn thẳng lên dọc khe lúc trồi gai.
	var host := get_parent() if get_parent() != null else self
	var ring_samples := clampi(int(length / 5.5), 2, 5)
	for s: int in range(ring_samples):
		var u := (float(s) + 0.5) / float(ring_samples)
		var wpos := _origin + _dir * (length * u) + Vector3.UP * 0.08
		JarlSlashAftermath.spawn_shockwave_v2(host, wpos, 0.38, _data.slash_width * 0.76, 0.34, Vector3.UP)
	_spawn_eruption_plume(length)


func _spawn_eruption_plume(length: float) -> void:
	var plume := CPUParticles3D.new()
	plume.one_shot = true
	plume.explosiveness = 0.92
	plume.amount = clampi(int(length * 2.4), 18, 46)
	plume.lifetime = 0.55
	var qm := QuadMesh.new()
	qm.size = Vector2(0.75, 0.75)
	plume.mesh = qm
	plume.material_override = JarlIceFx.get_snow_material()
	plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plume.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	plume.emission_box_extents = Vector3(_data.slash_width * 0.44, 0.15, length * 0.48)
	plume.position = Vector3(0.0, 0.25, length * 0.5)
	plume.direction = Vector3.UP
	plume.spread = 35.0
	plume.initial_velocity_min = 3.6
	plume.initial_velocity_max = 7.4
	plume.gravity = Vector3(0.0, -5.2, 0.0)
	plume.scale_amount_min = 0.65
	plume.scale_amount_max = 1.65
	add_child(plume)
	plume.emitting = true


func _step_erupting(delta: float) -> void:
	_timer += delta
	var dur := maxf(_data.rift_spike_duration, 0.12)
	# Bật trồi dứt khoát có overshoot 1.09 rồi ổn định về 1.0 trong 0.09s đầu.
	var snap_u := clampf(_timer / ERUPT_SNAP_TIME, 0.0, 1.0)
	var y_scale := 1.0
	if snap_u < 1.0:
		y_scale = lerpf(0.04, 1.09, 1.0 - pow(1.0 - snap_u, 3.0))
	else:
		var settle_u := clampf((_timer - ERUPT_SNAP_TIME) / 0.08, 0.0, 1.0)
		y_scale = lerpf(1.09, 1.0, settle_u)
	for mmi: MultiMeshInstance3D in _cluster_mms:
		if is_instance_valid(mmi):
			mmi.scale.y = y_scale

	# Chớp mạnh lúc mới trồi -> dịu xuống -> rạn nứt sáng chói 0.15s cuối trước lúc nổ vỡ.
	var time_left := dur - _timer
	if _cluster_mat != null:
		var crack_u := clampf(1.0 - time_left / CRACK_PREVIEW_TIME, 0.0, 1.0)
		_cluster_mat.set_shader_parameter(&"crack_intensity", crack_u)
		_cluster_mat.set_shader_parameter(&"glow_boost", lerpf(0.9, 0.25, snap_u) + crack_u * 2.1)
	_light.light_energy = lerpf(5.6, 2.2, clampf(_timer / 0.22, 0.0, 1.0))

	_sweep_eruption_damage()
	if _timer >= dur:
		_begin_aftermath()


func _sweep_eruption_damage() -> void:
	var length: float = maxf(_traveled, 1.0)
	_box.size = Vector3(_data.slash_width, _data.rift_spike_height_max, length)
	var center := _origin + _dir * (length * 0.5) + Vector3.UP * (_data.rift_spike_height_max * 0.5)
	_shape_query.transform = Transform3D(Basis(Vector3.UP, rotation.y), center)
	var space := get_world_3d().direct_space_state
	for hit: Dictionary in space.intersect_shape(_shape_query, 6):
		var hb := hit["collider"] as HurtboxComponent
		if hb != null and hb.owner is Player and not hb in _eruption_hits:
			_eruption_hits.append(hb)
			var src: Node = _boss if is_instance_valid(_boss) else null
			var away := (hb.global_position - center).slide(Vector3.UP).normalized()
			if away.is_zero_approx():
				away = Vector3(-_dir.z, 0.0, _dir.x)
			var info := DamageInfo.new(_data.rift_spike_damage, DamageInfo.Type.ICE, away * _data.rift_spike_knockback, src)
			info.direction = away
			hb.receive_hit(info)


## Bàn giao toàn bộ cụm băng & rãnh khe sang dư chấn tan vỡ lần lượt (từ gần boss -> tường, 0 sát thương) rồi giải phóng ngay.
func _begin_aftermath() -> void:
	_phase = Phase.DONE
	for mmi: MultiMeshInstance3D in _cluster_mms:
		if is_instance_valid(mmi):
			mmi.scale.y = 1.0
	var host := get_parent() if get_parent() != null else self
	JarlSlashAftermath.spawn_cascade_rift_aftermath(
		host,
		global_transform,
		_origin,
		_dir,
		_traveled,
		_data.slash_width,
		_cluster_mms,
		_cluster_records,
		_cluster_mat,
		_rim_container,
		_rift_mesh,
		_rift_mat,
		_light,
		_fx,
		_data.shatter_shard_count,
		_data.shatter_spread_speed
	)
	_cluster_mms.clear()
	_cluster_records.clear()
	finished.emit()
	queue_free()


func _step_aftermath(_delta: float) -> void:
	pass
