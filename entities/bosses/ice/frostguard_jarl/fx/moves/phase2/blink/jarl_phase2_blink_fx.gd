class_name JarlPhase2BlinkFx
extends Node3D
## Bộ điều phối hiệu ứng đa lớp cho cơ chế Né & Tan Băng Tái Kết Tinh Phase 2 của Frostguard Jarl:
## 1) Bật bước né: bụi tuyết & dăm băng trượt sát sàn hướng ngược bước né + chớp lạnh ngắn;
## 2) Tan băng từ đầu tới chân (5 tầng chiều cao nối tiếp): tảng băng sapphire + dăm băng nhọn + sao kim cương 4 cánh + sương lạnh mỏng;
## 3) Báo hiệu & Tái kết tinh trên đường tròn quanh Player: Ấn cổ tự Bắc Âu 8 cánh Lam Cobalt + cột xoáy khí lạnh +
##    đàn mảnh băng xoáy hút tụ vào thân gấu + vòng sóng tinh thể sắc nét + mưa sao lấp lánh khóa khối.

const SEAL_SHADER := preload("res://entities/bosses/ice/frostguard_jarl/fx/moves/phase2/blink/jarl_phase2_blink_seal.gdshader")
const DISSOLVE_BAND_HEIGHTS: Array[float] = [4.15, 3.25, 2.35, 1.45, 0.55]

static var _plane_mesh: PlaneMesh
static var _vortex_mesh: CylinderMesh
static var _sparkle_curve: Curve
static var _sparkle_quad: QuadMesh
static var _mist_quad: QuadMesh

var _seal_root: Node3D
var _seal_mesh: MeshInstance3D
var _seal_mat: ShaderMaterial
var _vortex_mesh_inst: MeshInstance3D
var _vortex_mat: ShaderMaterial
var _arrival_light: OmniLight3D
var _arrival_ring_mesh: MeshInstance3D
var _arrival_ring_mat: ShaderMaterial
var _implode_shards: Array[Dictionary] = []

var _seal_active: bool = false
var _seal_elapsed: float = 0.0
var _seal_total_life: float = 1.0
var _seal_radius: float = 3.25
var _seal_target_pos: Vector3 = Vector3.ZERO
var _seal_boost: float = 0.0

var _implode_active: bool = false
var _implode_elapsed: float = 0.0
var _implode_duration: float = 0.34

var _ring_active: bool = false
var _ring_elapsed: float = 0.0
var _ring_duration: float = 0.36
var _ring_max_radius: float = 5.4


func _ready() -> void:
	set_process(false)
	set_physics_process(false)
	_ensure_shared_assets()


static func _ensure_shared_assets() -> void:
	JarlIceFx._ensure_shared_assets()
	if _plane_mesh == null:
		_plane_mesh = PlaneMesh.new()
		_plane_mesh.size = Vector2(2.0, 2.0)
	if _vortex_mesh == null:
		_vortex_mesh = CylinderMesh.new()
		_vortex_mesh.top_radius = 1.95
		_vortex_mesh.bottom_radius = 1.42
		_vortex_mesh.height = 4.55
		_vortex_mesh.radial_segments = 24
		_vortex_mesh.rings = 2
		_vortex_mesh.cap_top = false
		_vortex_mesh.cap_bottom = false
	if _sparkle_curve == null:
		_sparkle_curve = Curve.new()
		_sparkle_curve.add_point(Vector2(0.0, 0.25))
		_sparkle_curve.add_point(Vector2(0.18, 1.15))
		_sparkle_curve.add_point(Vector2(0.74, 0.85))
		_sparkle_curve.add_point(Vector2(1.0, 0.0))
	if _sparkle_quad == null:
		_sparkle_quad = QuadMesh.new()
		_sparkle_quad.size = Vector2(0.42, 0.42)
	if _mist_quad == null:
		_mist_quad = QuadMesh.new()
		_mist_quad.size = Vector2(0.58, 0.58)


## Hiệu ứng đạp chân bật bước né (tuyết trượt + dăm băng bắn ngược hướng né + chớp sáng mảnh).
func play_dodge_step_fx(world_pos: Vector3, dodge_dir: Vector3, shard_count: int = 10) -> void:
	_ensure_shared_assets()
	var host := _get_fx_host()
	var kick_dir := Vector3(-dodge_dir.x, 0.32, -dodge_dir.z).normalized()
	if kick_dir.is_zero_approx():
		kick_dir = Vector3.UP

	var splinters := CPUParticles3D.new()
	splinters.name = &"Phase2DodgeKickShards"
	splinters.one_shot = true
	splinters.explosiveness = 0.96
	splinters.amount = clampi(shard_count, 4, 24)
	splinters.lifetime = 0.56
	splinters.mesh = JarlIceFx._splinter_shard_mesh
	splinters.material_override = JarlIceFx._shatter_crystal_mat
	splinters.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	splinters.particle_flag_rotate_y = true
	splinters.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	splinters.emission_box_extents = Vector3(0.65, 0.20, 0.65)
	splinters.direction = kick_dir
	splinters.spread = 46.0
	splinters.initial_velocity_min = 4.2
	splinters.initial_velocity_max = 9.4
	splinters.gravity = Vector3(0.0, -15.5, 0.0)
	splinters.angle_min = -180.0
	splinters.angle_max = 180.0
	splinters.angular_velocity_min = -520.0
	splinters.angular_velocity_max = 520.0
	splinters.scale_amount_min = 0.22
	splinters.scale_amount_max = 0.46
	splinters.scale_amount_curve = JarlIceFx._shard_scale_curve
	host.add_child(splinters)
	splinters.global_position = world_pos + Vector3.UP * 0.28
	splinters.emitting = true
	splinters.finished.connect(splinters.queue_free, CONNECT_ONE_SHOT)

	var mist := CPUParticles3D.new()
	mist.name = &"Phase2DodgeFrostMist"
	mist.one_shot = true
	mist.explosiveness = 0.90
	mist.amount = 8
	mist.lifetime = 0.42
	mist.mesh = _mist_quad
	mist.material_override = JarlIceFx._shatter_mist_mat
	mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	mist.emission_box_extents = Vector3(0.75, 0.22, 0.75)
	mist.direction = kick_dir
	mist.spread = 55.0
	mist.initial_velocity_min = 2.6
	mist.initial_velocity_max = 6.2
	mist.gravity = Vector3(0.0, 0.85, 0.0)
	mist.scale_amount_min = 0.65
	mist.scale_amount_max = 1.45
	host.add_child(mist)
	mist.global_position = world_pos + Vector3.UP * 0.30
	mist.emitting = true
	mist.finished.connect(mist.queue_free, CONNECT_ONE_SHOT)

	JarlSlashAftermath.spawn_flash_light(host, world_pos + Vector3.UP * 1.6, 3.8, 7.5, 0.16)


## Bung mảnh băng vỡ theo đúng từng tầng chiều cao khi đường cắt Voronoi quét từ đầu tới chân.
func emit_dissolve_band(boss_pos: Vector3, band_index: int, total_shards: int, burst_scale: float = 1.0) -> void:
	_ensure_shared_assets()
	var host := _get_fx_host()
	var idx := clampi(band_index, 0, DISSOLVE_BAND_HEIGHTS.size() - 1)
	var band_y := DISSOLVE_BAND_HEIGHTS[idx]
	# Tầng vai & ngực rộng hơn phần đầu & cổ chân để mảng vỡ ôm đúng khối cơ thể gấu.
	var radius_xz := 0.82 if idx == 0 else (1.28 if idx == 1 or idx == 2 else (1.05 if idx == 3 else 0.78))
	var spawn_pos := boss_pos + Vector3.UP * band_y
	var per_band_chunks := clampi(int(round(float(total_shards) / float(DISSOLVE_BAND_HEIGHTS.size()))), 3, 18)

	# 1. Tảng băng sapphire góc cạnh văng nhẹ ngang rồi rơi nảy xuống sàn (sắc nét cả ở góc 38m).
	var chunks := CPUParticles3D.new()
	chunks.name = &"DissolveBandChunks_%d" % idx
	chunks.one_shot = true
	chunks.explosiveness = 0.96
	chunks.amount = per_band_chunks
	chunks.lifetime = 0.88
	chunks.mesh = JarlIceFx._chunk_shard_mesh
	chunks.material_override = JarlIceFx._shatter_crystal_mat
	chunks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chunks.particle_flag_rotate_y = true
	chunks.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	chunks.emission_ring_axis = Vector3.UP
	chunks.emission_ring_height = 0.48
	chunks.emission_ring_radius = radius_xz
	chunks.emission_ring_inner_radius = radius_xz * 0.25
	chunks.direction = Vector3.UP
	chunks.spread = 115.0
	chunks.initial_velocity_min = 2.8
	chunks.initial_velocity_max = 7.4
	chunks.gravity = Vector3(0.0, -14.8, 0.0)
	chunks.angle_min = -180.0
	chunks.angle_max = 180.0
	chunks.angular_velocity_min = -480.0
	chunks.angular_velocity_max = 480.0
	chunks.scale_amount_min = 0.28 * burst_scale
	chunks.scale_amount_max = 0.56 * burst_scale
	chunks.scale_amount_curve = JarlIceFx._shard_scale_curve
	host.add_child(chunks)
	chunks.global_position = spawn_pos
	chunks.emitting = true
	chunks.finished.connect(chunks.queue_free, CONNECT_ONE_SHOT)

	# 2. Dăm băng mỏng bắn tơi rộng tạo độ giòn thủy tinh vỡ.
	var splinters := CPUParticles3D.new()
	splinters.name = &"DissolveBandSplinters_%d" % idx
	splinters.one_shot = true
	splinters.explosiveness = 0.95
	splinters.amount = maxi(int(per_band_chunks * 0.85), 3)
	splinters.lifetime = 0.72
	splinters.mesh = JarlIceFx._splinter_shard_mesh
	splinters.material_override = JarlIceFx._shatter_crystal_mat
	splinters.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	splinters.particle_flag_rotate_y = true
	splinters.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	splinters.emission_ring_axis = Vector3.UP
	splinters.emission_ring_height = 0.42
	splinters.emission_ring_radius = radius_xz * 1.05
	splinters.emission_ring_inner_radius = radius_xz * 0.2
	splinters.direction = Vector3.UP
	splinters.spread = 135.0
	splinters.initial_velocity_min = 4.2
	splinters.initial_velocity_max = 9.8
	splinters.gravity = Vector3(0.0, -11.5, 0.0)
	splinters.angle_min = -180.0
	splinters.angle_max = 180.0
	splinters.angular_velocity_min = -580.0
	splinters.angular_velocity_max = 580.0
	splinters.scale_amount_min = 0.22 * burst_scale
	splinters.scale_amount_max = 0.44 * burst_scale
	splinters.scale_amount_curve = JarlIceFx._shard_scale_curve
	host.add_child(splinters)
	splinters.global_position = spawn_pos
	splinters.emitting = true
	splinters.finished.connect(splinters.queue_free, CONNECT_ONE_SHOT)

	# 3. Sao kim cương 4 cánh lơ lửng sáng trong không trung sau khi khối băng rớt xuống.
	var stars := CPUParticles3D.new()
	stars.name = &"DissolveBandStars_%d" % idx
	stars.one_shot = true
	stars.explosiveness = 0.90
	@warning_ignore("integer_division")
	stars.amount = clampi(per_band_chunks / 2 + 2, 3, 10)
	stars.lifetime = 0.92
	stars.mesh = _sparkle_quad
	stars.material_override = JarlShieldMeshes.get_sparkle_material()
	stars.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stars.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	stars.emission_sphere_radius = radius_xz
	stars.direction = Vector3.UP
	stars.spread = 140.0
	stars.initial_velocity_min = 1.2
	stars.initial_velocity_max = 3.8
	stars.damping_min = 3.2
	stars.damping_max = 5.4
	stars.gravity = Vector3(0.0, 0.45, 0.0)
	stars.scale_amount_min = 0.50 * burst_scale
	stars.scale_amount_max = 1.20 * burst_scale
	stars.scale_amount_curve = _sparkle_curve
	host.add_child(stars)
	stars.global_position = spawn_pos
	stars.emitting = true
	stars.finished.connect(stars.queue_free, CONNECT_ONE_SHOT)

	# 4. Sương băng rất mảnh ở 2 tầng giữa & chân để giữ mảnh băng luôn sắc, không bị mù trắng.
	if idx == 1 or idx == 4:
		var mist := CPUParticles3D.new()
		mist.name = &"DissolveBandMist_%d" % idx
		mist.one_shot = true
		mist.explosiveness = 0.92
		mist.amount = 5
		mist.lifetime = 0.48
		mist.mesh = _mist_quad
		mist.material_override = JarlIceFx._shatter_mist_mat
		mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		mist.emission_sphere_radius = radius_xz * 0.85
		mist.direction = Vector3.UP
		mist.spread = 135.0
		mist.initial_velocity_min = 1.4
		mist.initial_velocity_max = 3.6
		mist.gravity = Vector3(0.0, 0.75, 0.0)
		mist.scale_amount_min = 0.75
		mist.scale_amount_max = 1.55
		host.add_child(mist)
		mist.global_position = spawn_pos
		mist.emitting = true
		mist.finished.connect(mist.queue_free, CONNECT_ONE_SHOT)

	# Chớp lạnh nhẹ ở nhịp vỡ ngực (tầng 2) và kết thúc tan hoàn toàn (tầng 4).
	if idx == 2:
		JarlSlashAftermath.spawn_flash_light(host, spawn_pos, 5.2, 9.5, 0.20)
	elif idx == 4:
		JarlSlashAftermath.spawn_shatter_flourish(host, boss_pos + Vector3.UP * 1.15, 1.35 * burst_scale, 0.58)
		JarlSlashAftermath.spawn_flash_light(host, boss_pos + Vector3.UP * 1.15, 6.0, 10.5, 0.22)


## Mở Ấn cổ tự Bắc Âu 8 cánh Lam Cobalt & cột xoáy khí lạnh tại điểm xuất hiện trước khi gấu kết tinh.
func begin_reform_telegraph(target_pos: Vector3, seal_radius: float, telegraph_dur: float, reform_dur: float) -> void:
	_ensure_shared_assets()
	_clear_seal_and_implode()
	_seal_target_pos = target_pos
	_seal_radius = maxf(seal_radius, 1.4)
	_seal_elapsed = 0.0
	_seal_total_life = maxf(telegraph_dur + reform_dur + 0.30, 0.45)
	_seal_boost = 0.0
	_seal_active = true

	_seal_root = Node3D.new()
	_seal_root.name = &"Phase2BlinkArrivalSeal"
	_seal_root.top_level = true
	add_child(_seal_root)
	_seal_root.global_position = target_pos

	_seal_mat = ShaderMaterial.new()
	_seal_mat.shader = SEAL_SHADER
	_seal_mat.set_shader_parameter(&"mode", 0)
	_seal_mat.set_shader_parameter(&"progress", 0.0)
	_seal_mat.set_shader_parameter(&"fade", 1.0)
	_seal_mat.set_shader_parameter(&"boost", 0.0)
	_seal_mat.set_shader_parameter(&"seed", randf_range(0.0, 16.0))

	_seal_mesh = MeshInstance3D.new()
	_seal_mesh.name = &"NordicTeleportSeal"
	_seal_mesh.mesh = _plane_mesh
	_seal_mesh.material_override = _seal_mat
	_seal_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_seal_mesh.position = Vector3(0.0, 0.06, 0.0)
	_seal_mesh.scale = Vector3(_seal_radius * 0.25, 1.0, _seal_radius * 0.25)
	_seal_root.add_child(_seal_mesh)

	_vortex_mat = ShaderMaterial.new()
	_vortex_mat.shader = SEAL_SHADER
	_vortex_mat.set_shader_parameter(&"mode", 1)
	_vortex_mat.set_shader_parameter(&"progress", 0.0)
	_vortex_mat.set_shader_parameter(&"fade", 0.0)
	_vortex_mat.set_shader_parameter(&"boost", 0.0)
	_vortex_mat.set_shader_parameter(&"seed", randf_range(0.0, 16.0))

	_vortex_mesh_inst = MeshInstance3D.new()
	_vortex_mesh_inst.name = &"GlacialVortexColumn"
	_vortex_mesh_inst.mesh = _vortex_mesh
	_vortex_mesh_inst.material_override = _vortex_mat
	_vortex_mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_vortex_mesh_inst.position = Vector3(0.0, 2.25, 0.0)
	_vortex_mesh_inst.scale = Vector3(0.65, 0.85, 0.65)
	_seal_root.add_child(_vortex_mesh_inst)

	_arrival_light = OmniLight3D.new()
	_arrival_light.name = &"BlinkArrivalLight"
	_arrival_light.light_color = Color(0.28, 0.88, 1.0)
	_arrival_light.omni_range = 10.5
	_arrival_light.light_energy = 1.2
	_arrival_light.shadow_enabled = false
	_arrival_light.position = Vector3(0.0, 2.0, 0.0)
	_seal_root.add_child(_arrival_light)

	set_process(true)


## Triệu hồi đàn mảnh băng sapphire xoáy hút tụ vào thân gấu song song với pha tái kết tinh ngược.
func begin_reform_crystallize(target_pos: Vector3, reform_dur: float, shard_count: int = 22) -> void:
	_ensure_shared_assets()
	_clear_implode_shards()
	_seal_target_pos = target_pos
	_implode_duration = maxf(reform_dur, 0.12)
	_implode_elapsed = 0.0
	_implode_active = true
	_seal_boost = 0.85

	if not is_instance_valid(_seal_root):
		_seal_root = Node3D.new()
		_seal_root.name = &"Phase2BlinkArrivalSeal"
		_seal_root.top_level = true
		add_child(_seal_root)
		_seal_root.global_position = target_pos

	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var total := clampi(shard_count, 8, 42)
	for i: int in range(total):
		var mi := MeshInstance3D.new()
		mi.mesh = JarlIceFx._chunk_shard_mesh if (i % 2 == 0) else JarlIceFx._splinter_shard_mesh
		mi.material_override = JarlIceFx._shatter_crystal_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var start_r := rng.randf_range(2.3, 3.8)
		var end_r := rng.randf_range(0.18, 0.65)
		var ang := TAU * float(i) / float(total) + rng.randf_range(-0.22, 0.22)
		var start_y := rng.randf_range(0.25, 4.65)
		var end_y := clampf(start_y + rng.randf_range(-0.45, 0.35), 0.35, 4.35)
		var base_sc := rng.randf_range(0.26, 0.56)
		mi.scale = Vector3.ONE * base_sc
		mi.position = Vector3(cos(ang) * start_r, start_y, sin(ang) * start_r)
		mi.rotation = Vector3(rng.randf_range(0.0, TAU), rng.randf_range(0.0, TAU), rng.randf_range(0.0, TAU))
		_seal_root.add_child(mi)
		_implode_shards.append({
			"mesh": mi,
			"angle": ang,
			"spin_dir": 1.0 if (i % 2 == 0) else -1.0,
			"start_r": start_r,
			"end_r": end_r,
			"start_y": start_y,
			"end_y": end_y,
			"base_scale": base_sc,
			"delay": rng.randf_range(0.0, 0.24),
		})

	set_process(true)


## Khóa khối tái kết tinh: chớp sáng băng sắc nét + vòng sóng mảnh sát sàn + mưa sao kim cương + rung nhẹ.
func play_reform_complete_fx(target_pos: Vector3, seal_radius: float, screen_shake: float = 0.18) -> void:
	_ensure_shared_assets()
	_clear_implode_shards()
	_implode_active = false
	_seal_boost = 1.65

	var host := _get_fx_host()
	var chest_pos := target_pos + Vector3.UP * 2.15
	JarlSlashAftermath.spawn_flash_light(host, chest_pos, 4.6, 12.5, 0.22)
	JarlSlashAftermath.spawn_anticipation_flare(host, chest_pos, 2.05, 0.16)
	JarlSlashAftermath.spawn_shatter_flourish(host, chest_pos, 1.35, 0.58)

	if screen_shake > 0.005:
		ScreenShake.add_trauma(screen_shake)

	# Vòng sóng tinh thể sắc nét sát mặt sàn khi Jarl chốt khối hoàn tất.
	if is_instance_valid(_arrival_ring_mesh):
		_arrival_ring_mesh.queue_free()
	_arrival_ring_mat = ShaderMaterial.new()
	_arrival_ring_mat.shader = SEAL_SHADER
	_arrival_ring_mat.set_shader_parameter(&"mode", 2)
	_arrival_ring_mat.set_shader_parameter(&"progress", 0.0)
	_arrival_ring_mat.set_shader_parameter(&"fade", 1.0)
	_arrival_ring_mat.set_shader_parameter(&"seed", randf_range(0.0, 16.0))

	_arrival_ring_mesh = MeshInstance3D.new()
	_arrival_ring_mesh.name = &"BlinkArrivalShimmerRing"
	_arrival_ring_mesh.mesh = _plane_mesh
	_arrival_ring_mesh.material_override = _arrival_ring_mat
	_arrival_ring_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_arrival_ring_mesh.top_level = true
	add_child(_arrival_ring_mesh)
	_arrival_ring_mesh.global_position = target_pos + Vector3.UP * 0.10
	_ring_max_radius = maxf(seal_radius * 1.65, 4.4)
	_arrival_ring_mesh.scale = Vector3(_ring_max_radius, 1.0, _ring_max_radius)
	_ring_elapsed = 0.0
	_ring_duration = 0.36
	_ring_active = true

	# Mưa sao kim cương 4 cánh bừng nhẹ quanh vai & sừng khi Jarl hiện hình hoàn chỉnh.
	var stars := CPUParticles3D.new()
	stars.name = &"BlinkArrivalStars"
	stars.one_shot = true
	stars.explosiveness = 0.92
	stars.amount = 22
	stars.lifetime = 1.05
	stars.mesh = _sparkle_quad
	stars.material_override = JarlShieldMeshes.get_sparkle_material()
	stars.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stars.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	stars.emission_sphere_radius = 1.35
	stars.direction = Vector3.UP
	stars.spread = 150.0
	stars.initial_velocity_min = 2.6
	stars.initial_velocity_max = 7.2
	stars.damping_min = 3.8
	stars.damping_max = 6.2
	stars.gravity = Vector3(0.0, -0.45, 0.0)
	stars.scale_amount_min = 0.55
	stars.scale_amount_max = 1.35
	stars.scale_amount_curve = _sparkle_curve
	host.add_child(stars)
	stars.global_position = chest_pos
	stars.emitting = true
	stars.finished.connect(stars.queue_free, CONNECT_ONE_SHOT)

	# Cho ấn cổ tự & cột xoáy dịu tắt gọn trong 0.28s sau khi đã chốt khối.
	if _seal_active:
		_seal_total_life = minf(_seal_total_life, _seal_elapsed + 0.28)
	set_process(true)


func force_cancel() -> void:
	_seal_active = false
	_implode_active = false
	_ring_active = false
	_clear_seal_and_implode()
	if is_instance_valid(_arrival_ring_mesh):
		_arrival_ring_mesh.queue_free()
	_arrival_ring_mesh = null
	_arrival_ring_mat = null
	set_process(false)


func _process(delta: float) -> void:
	var any_active := false

	if _seal_active and is_instance_valid(_seal_root):
		_seal_elapsed += delta
		var u := clampf(_seal_elapsed / maxf(_seal_total_life, 0.1), 0.0, 1.0)
		var fade_out := 1.0 - smoothstep(0.72, 1.0, u)
		var unfold := 1.0 - pow(1.0 - clampf(_seal_elapsed / 0.18, 0.0, 1.0), 2.5)
		_seal_boost = maxf(_seal_boost - delta * 2.2, 0.0)

		if is_instance_valid(_seal_mesh):
			var r_now := lerpf(_seal_radius * 0.28, _seal_radius, unfold)
			_seal_mesh.scale = Vector3(r_now, 1.0, r_now)
			if _seal_mat != null:
				_seal_mat.set_shader_parameter(&"progress", clampf(_seal_elapsed / 0.22, 0.0, 1.0))
				_seal_mat.set_shader_parameter(&"fade", fade_out)
				_seal_mat.set_shader_parameter(&"boost", _seal_boost)

		if is_instance_valid(_vortex_mesh_inst):
			var v_in := clampf(_seal_elapsed / 0.16, 0.0, 1.0)
			var vx := lerpf(0.72, 1.08, v_in) * lerpf(1.0, 0.82, smoothstep(0.68, 1.0, u))
			_vortex_mesh_inst.scale = Vector3(vx, lerpf(0.65, 1.05, v_in), vx)
			_vortex_mesh_inst.rotation.y += delta * 2.6
			if _vortex_mat != null:
				_vortex_mat.set_shader_parameter(&"fade", v_in * fade_out)
				_vortex_mat.set_shader_parameter(&"boost", _seal_boost)

		if is_instance_valid(_arrival_light):
			_arrival_light.light_energy = (1.2 + unfold * 2.4 + _seal_boost * 2.2) * fade_out

		if u >= 1.0:
			_seal_active = false
			_clear_seal_and_implode()
		else:
			any_active = true

	if _implode_active and not _implode_shards.is_empty():
		_implode_elapsed += delta
		var still_flying := false
		for rec: Dictionary in _implode_shards:
			var mi := rec["mesh"] as MeshInstance3D
			if not is_instance_valid(mi):
				continue
			var delay := float(rec["delay"])
			var local_t := (_implode_elapsed - delay) / maxf(_implode_duration - delay, 0.08)
			if local_t <= 0.0:
				mi.visible = false
				still_flying = true
				continue
			var u := clampf(local_t, 0.0, 1.0)
			if u >= 1.0:
				mi.visible = false
				continue
			still_flying = true
			mi.visible = true
			var ease_in := u * u * (2.2 - 1.2 * u)
			var r_now := lerpf(float(rec["start_r"]), float(rec["end_r"]), ease_in)
			var ang := float(rec["angle"]) + float(rec["spin_dir"]) * ease_in * 3.8
			var y_now := lerpf(float(rec["start_y"]), float(rec["end_y"]), ease_in)
			mi.position = Vector3(cos(ang) * r_now, y_now, sin(ang) * r_now)
			mi.rotation += Vector3(6.5, 9.0 * float(rec["spin_dir"]), 5.2) * delta
			var sc := float(rec["base_scale"]) * sin(u * PI) * 1.15
			mi.scale = Vector3.ONE * maxf(sc, 0.02)
		if not still_flying or _implode_elapsed >= _implode_duration + 0.04:
			_implode_active = false
			_clear_implode_shards()
		else:
			any_active = true

	if _ring_active and is_instance_valid(_arrival_ring_mesh):
		_ring_elapsed += delta
		var ru := clampf(_ring_elapsed / maxf(_ring_duration, 0.08), 0.0, 1.0)
		if _arrival_ring_mat != null:
			_arrival_ring_mat.set_shader_parameter(&"progress", ru)
		if ru >= 1.0:
			_ring_active = false
			_arrival_ring_mesh.queue_free()
			_arrival_ring_mesh = null
			_arrival_ring_mat = null
		else:
			any_active = true

	if not any_active:
		set_process(false)


func _clear_implode_shards() -> void:
	for rec: Dictionary in _implode_shards:
		var mi := rec.get("mesh", null) as Node
		if is_instance_valid(mi):
			mi.queue_free()
	_implode_shards.clear()


func _clear_seal_and_implode() -> void:
	_clear_implode_shards()
	if is_instance_valid(_seal_root):
		_seal_root.queue_free()
	_seal_root = null
	_seal_mesh = null
	_seal_mat = null
	_vortex_mesh_inst = null
	_vortex_mat = null
	_arrival_light = null


func _get_fx_host() -> Node:
	if is_inside_tree():
		var cur := get_tree().current_scene
		if cur != null:
			return cur
	return get_parent() if get_parent() != null else self
