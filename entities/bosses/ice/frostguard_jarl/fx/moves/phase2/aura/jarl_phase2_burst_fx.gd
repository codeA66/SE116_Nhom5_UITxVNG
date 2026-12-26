class_name JarlPhase2BurstFx
extends Node3D
## Cụm hiệu ứng 2 giai đoạn cho biến hình Phase 2 của Frostguard Jarl:
## 1) Tụ lực hội tụ khí lạnh & xoáy băng hút vào thân gấu trong nửa đầu clip Simulation/Flexing (0.0 -> 2.50s);
## 2) Chớp nổ băng đổi giáp tức thì tại 2.50s: quả cầu sóng âm áp suất + 3 tầng sóng âm đồng tâm tỏa uy lực +
##    12 tia khí phản lực 360° + mảnh giáp cũ/tinh thể băng văng vỡ + mưa sao lấp lánh 4 cánh + chớp sáng + hitstop & rung màn hình.

const BURST_SHADER := preload("res://entities/bosses/ice/frostguard_jarl/fx/moves/phase2/aura/jarl_phase2_burst.gdshader")
const CLEAVE_SHADER := preload("res://entities/bosses/ice/frostguard_jarl/fx/shaders/jarl_ice_cleave.gdshader")

const JET_STREAK_COUNT: int = 12
const ECHO_RING_DELAY: float = 0.10

static var _plane_mesh: PlaneMesh
static var _dome_mesh: SphereMesh
static var _jet_streak_mesh: CylinderMesh
static var _sparkle_scale_curve: Curve
static var _steel_debris_mat: StandardMaterial3D

var _active: bool = false
var _burst_fired: bool = false
var _elapsed: float = 0.0
var _burst_duration: float = 0.72
var _sonic_wave_r: float = 22.0
var _sonic_dome_r: float = 15.5
var _origin: Vector3 = Vector3.ZERO
var _echo_spawned: bool = false

# Cụm tụ lực trước 2.50s
var _charge_root: Node3D
var _charge_ring_mesh: MeshInstance3D
var _charge_ring_mat: ShaderMaterial
var _charge_light: OmniLight3D
var _charge_motes: CPUParticles3D

# Cụm chớp nổ + sóng âm sau 2.50s
var _dome_mesh_inst: MeshInstance3D
var _dome_mat: ShaderMaterial
var _wave_rings: Array[Dictionary] = []
var _jet_root: Node3D
var _jet_mat: ShaderMaterial


func _ready() -> void:
	set_process(false)
	set_physics_process(false)
	_ensure_shared_meshes()


static func _ensure_shared_meshes() -> void:
	if _plane_mesh == null:
		_plane_mesh = PlaneMesh.new()
		_plane_mesh.size = Vector2(2.0, 2.0)
	if _dome_mesh == null:
		_dome_mesh = SphereMesh.new()
		_dome_mesh.radius = 1.0
		_dome_mesh.height = 2.0
		_dome_mesh.radial_segments = 28
		_dome_mesh.rings = 16
	if _jet_streak_mesh == null:
		# Đầu dày sáng (top_radius, UV.y=0) nằm sát thân gấu, vuốt nhọn tỏa ra ngoài khi xoay -82 độ quanh X.
		_jet_streak_mesh = CylinderMesh.new()
		_jet_streak_mesh.top_radius = 0.52
		_jet_streak_mesh.bottom_radius = 0.05
		_jet_streak_mesh.height = 7.5
		_jet_streak_mesh.radial_segments = 8
		_jet_streak_mesh.rings = 1
		_jet_streak_mesh.cap_top = false
		_jet_streak_mesh.cap_bottom = false
	if _sparkle_scale_curve == null:
		_sparkle_scale_curve = Curve.new()
		_sparkle_scale_curve.add_point(Vector2(0.0, 0.25))
		_sparkle_scale_curve.add_point(Vector2(0.14, 1.15))
		_sparkle_scale_curve.add_point(Vector2(0.75, 0.85))
		_sparkle_scale_curve.add_point(Vector2(1.0, 0.0))
	if _steel_debris_mat == null:
		# Mảnh vỏ giáp thép xanh-đen Phase 1 vỡ tung khi lột xác sang 100% giáp băng.
		_steel_debris_mat = StandardMaterial3D.new()
		_steel_debris_mat.albedo_color = Color(0.08, 0.13, 0.22, 1.0)
		_steel_debris_mat.metallic = 0.78
		_steel_debris_mat.roughness = 0.28
		_steel_debris_mat.rim_enabled = true
		_steel_debris_mat.rim = 0.45
		_steel_debris_mat.rim_tint = 0.65


## Bắt đầu pha tụ khí lạnh hút vào tâm gấu trước khoảnh khắc chớp nổ 2.50s.
func begin_charge(world_pos: Vector3, data: FrostguardJarlPhase2Data) -> void:
	_clear_all_children()
	_ensure_shared_meshes()
	_origin = world_pos
	_burst_duration = maxf(data.sonic_wave_duration if data != null else 0.72, 0.25)
	_sonic_wave_r = maxf(data.sonic_wave_radius if data != null else 22.0, 4.0)
	_sonic_dome_r = maxf(data.sonic_dome_radius if data != null else 15.5, 3.0)
	_active = true
	_burst_fired = false
	_echo_spawned = false
	_elapsed = 0.0

	_charge_root = Node3D.new()
	_charge_root.name = &"Phase2ChargeVortex"
	add_child(_charge_root)
	_charge_root.global_position = _origin

	_charge_ring_mat = ShaderMaterial.new()
	_charge_ring_mat.shader = BURST_SHADER
	_charge_ring_mat.set_shader_parameter(&"mode", 2)
	_charge_ring_mat.set_shader_parameter(&"progress", 0.0)
	_charge_ring_mat.set_shader_parameter(&"intensity", 1.85)
	_charge_ring_mat.set_shader_parameter(&"fade", 1.0)
	_charge_ring_mat.set_shader_parameter(&"seed", randf_range(0.0, 20.0))

	_charge_ring_mesh = MeshInstance3D.new()
	_charge_ring_mesh.mesh = _plane_mesh
	_charge_ring_mesh.material_override = _charge_ring_mat
	_charge_ring_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_charge_ring_mesh.position = Vector3(0.0, 0.08, 0.0)
	_charge_ring_mesh.scale = Vector3(4.8, 1.0, 4.8)
	_charge_root.add_child(_charge_ring_mesh)

	_charge_light = OmniLight3D.new()
	_charge_light.light_color = Color(0.24, 0.86, 1.0)
	_charge_light.omni_range = 10.5
	_charge_light.light_energy = 1.1
	_charge_light.shadow_enabled = false
	_charge_light.position = Vector3(0.0, 2.1, 0.0)
	_charge_root.add_child(_charge_light)

	# Hạt băng & sao tụ xoáy hút ngược vào thân gấu tạo lực nén trước lúc nổ.
	_charge_motes = CPUParticles3D.new()
	_charge_motes.amount = 34
	_charge_motes.lifetime = 0.72
	var qm := QuadMesh.new()
	qm.size = Vector2(0.32, 0.32)
	_charge_motes.mesh = qm
	_charge_motes.material_override = JarlShieldMeshes.get_sparkle_material()
	_charge_motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_charge_motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	_charge_motes.emission_ring_axis = Vector3.UP
	_charge_motes.emission_ring_height = 2.6
	_charge_motes.emission_ring_radius = 4.6
	_charge_motes.emission_ring_inner_radius = 2.4
	_charge_motes.position = Vector3(0.0, 1.85, 0.0)
	_charge_motes.radial_accel_min = -18.0
	_charge_motes.radial_accel_max = -11.0
	_charge_motes.tangential_accel_min = 6.5
	_charge_motes.tangential_accel_max = 11.5
	_charge_motes.gravity = Vector3(0.0, 1.2, 0.0)
	_charge_motes.scale_amount_min = 0.45
	_charge_motes.scale_amount_max = 1.25
	_charge_motes.emitting = true
	_charge_root.add_child(_charge_motes)


## Cập nhật độ nén khí lạnh theo tiến độ tụ lực (0..1) trước mốc 2.50s.
func update_charge(charge_u: float) -> void:
	if not _active or _burst_fired:
		return
	var u := clampf(charge_u, 0.0, 1.0)
	if is_instance_valid(_charge_ring_mat):
		_charge_ring_mat.set_shader_parameter(&"progress", u)
	if is_instance_valid(_charge_ring_mesh):
		# Co giật nhẹ ở 12% cuối (implosion pinch) tạo độ nảy gắt trước khi bùng nổ!
		var pinch := smoothstep(0.86, 1.0, u)
		var r_now := lerpf(4.6, 5.6, u) * lerpf(1.0, 0.42, pinch)
		_charge_ring_mesh.scale = Vector3(r_now, 1.0, r_now)
	if is_instance_valid(_charge_light):
		_charge_light.light_energy = lerpf(1.1, 6.2, u * u)


## Kích chớp nổ băng đổi giáp tức thì & 3 tầng sóng âm tỏa rộng uy lực quanh Jarl.
func trigger_transform_burst(world_pos: Vector3, ice_fx: JarlIceFx, data: FrostguardJarlPhase2Data) -> void:
	_clear_charge()
	_ensure_shared_meshes()
	_origin = world_pos
	_burst_duration = maxf(data.sonic_wave_duration if data != null else 0.72, 0.25)
	_sonic_wave_r = maxf(data.sonic_wave_radius if data != null else 22.0, 4.0)
	_sonic_dome_r = maxf(data.sonic_dome_radius if data != null else 15.5, 3.0)
	_active = true
	_burst_fired = true
	_echo_spawned = false
	_elapsed = 0.0

	var host: Node = get_parent() if get_parent() != null else self
	var chest_pos := _origin + Vector3.UP * 2.15

	# 1. Chớp sáng trung tâm cực mạnh + hoa băng 4 cánh + rung màn hình + micro-hitstop.
	JarlSlashAftermath.spawn_flash_light(host, chest_pos, 11.5, maxf(_sonic_wave_r * 1.4, 24.0), 0.38)
	JarlSlashAftermath.spawn_anticipation_flare(host, chest_pos, 4.4, 0.24)
	JarlSlashAftermath.spawn_shatter_flourish(host, chest_pos, 2.55, 0.95)

	var shake_trauma := data.burst_screen_shake if data != null else 0.92
	if shake_trauma > 0.01:
		ScreenShake.add_trauma(shake_trauma)
	var hitstop_dur := data.burst_hitstop_duration if data != null else 0.05
	if hitstop_dur > 0.005:
		var hit_stop := get_node_or_null(^"/root/HitStop")
		if hit_stop != null and hit_stop.has_method(&"stop"):
			hit_stop.call(&"stop", hitstop_dur)

	# 2. Quả cầu áp suất sóng âm/băng bùng nở từ ngực gấu (lõi trong suốt để nhìn rõ giáp băng mới ngay lập tức).
	_dome_mat = ShaderMaterial.new()
	_dome_mat.shader = BURST_SHADER
	_dome_mat.set_shader_parameter(&"mode", 0)
	_dome_mat.set_shader_parameter(&"progress", 0.0)
	_dome_mat.set_shader_parameter(&"intensity", 1.95)
	_dome_mat.set_shader_parameter(&"fade", 1.0)
	_dome_mat.set_shader_parameter(&"seed", randf_range(0.0, 20.0))
	_dome_mesh_inst = MeshInstance3D.new()
	_dome_mesh_inst.name = &"SonicPressureDome"
	_dome_mesh_inst.mesh = _dome_mesh
	_dome_mesh_inst.material_override = _dome_mat
	_dome_mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_dome_mesh_inst)
	_dome_mesh_inst.global_position = chest_pos
	_dome_mesh_inst.scale = Vector3.ONE * 1.1

	# 3. Hai vòng sóng âm chính (sát mặt sàn 22m + ngang ngực hơi nghiêng 19m) — vòng dội thứ 3 bung sau 0.10s!
	_spawn_sonic_ring(_origin + Vector3.UP * 0.14, _sonic_wave_r, _burst_duration, Vector3.ZERO, 2.35)
	_spawn_sonic_ring(chest_pos, _sonic_wave_r * 0.86, _burst_duration * 0.88, Vector3(deg_to_rad(7.0), 0.0, deg_to_rad(-5.0)), 2.05)

	# 4. 12 tia khí phản lực tỏa 360 độ uy lực từ thân gấu.
	_spawn_radial_sonic_streaks(chest_pos)

	# 5. Mảnh vỏ thép Phase 1 vỡ tung + tinh thể băng văng 360° + mưa sao lấp lánh 4 cánh + sóng đóng băng quét kín mặt sàn!
	var shard_cnt := data.burst_shard_count if data != null else 44
	if is_instance_valid(ice_fx):
		ice_fx.spawn_shatter_burst(chest_pos, shard_cnt, 13.5, 1.38)
		@warning_ignore("integer_division")
		ice_fx.spawn_shatter_burst(_origin + Vector3.UP * 1.1, maxi(shard_cnt / 2, 12), 10.5, 1.05)
	var steel_cnt := data.steel_debris_count if data != null else 24
	if steel_cnt > 0:
		_spawn_steel_debris(host, chest_pos, steel_cnt)
	var sp_cnt := data.burst_sparkle_count if data != null else 36
	_spawn_starlight_shower(host, chest_pos, sp_cnt)
	_trigger_arena_floor_freeze_wave(_origin, _sonic_wave_r, _burst_duration)

	set_process(true)


func has_burst_fired() -> bool:
	return _burst_fired


func force_cancel() -> void:
	_active = false
	_burst_fired = false
	set_process(false)
	_clear_all_children()
	queue_free()


func _process(delta: float) -> void:
	if not _burst_fired:
		set_process(false)
		return
	_elapsed += delta

	# Sinh vòng sóng âm dội thứ 3 (acoustic echo) sau 0.10s tạo độ ngân & uy lực cực đã mắt!
	if not _echo_spawned and _elapsed >= ECHO_RING_DELAY:
		_echo_spawned = true
		_spawn_sonic_ring(_origin + Vector3.UP * 1.15, _sonic_wave_r * 0.72, _burst_duration * 0.82, Vector3(deg_to_rad(-6.0), 0.0, deg_to_rad(6.0)), 1.95)

	# Giãn nở quả cầu áp suất sóng âm
	if is_instance_valid(_dome_mesh_inst):
		var du := clampf(_elapsed / (_burst_duration * 0.88), 0.0, 1.0)
		var ease_d := 1.0 - pow(1.0 - du, 2.8)
		var s_now := lerpf(1.1, _sonic_dome_r, ease_d)
		_dome_mesh_inst.scale = Vector3(s_now, s_now * 0.88, s_now)
		_dome_mesh_inst.rotation.y += delta * 2.4
		if _dome_mat != null:
			_dome_mat.set_shader_parameter(&"progress", du)
		if du >= 1.0:
			_dome_mesh_inst.queue_free()
			_dome_mesh_inst = null

	# Cập nhật từng vòng sóng âm băng (kiểm is_instance_valid trước khi ép kiểu để không báo lỗi freed object).
	var any_ring_alive := false
	for rec: Dictionary in _wave_rings:
		var raw_mesh: Variant = rec.get("mesh", null)
		if not is_instance_valid(raw_mesh):
			continue
		var mi := raw_mesh as MeshInstance3D
		var dt := _elapsed - float(rec["start"])
		var dur := float(rec["dur"])
		var u := clampf(dt / maxf(dur, 0.1), 0.0, 1.0)
		var mat := rec["mat"] as ShaderMaterial
		if mat != null:
			mat.set_shader_parameter(&"progress", u)
		if u >= 1.0:
			mi.queue_free()
			rec["mesh"] = null
		else:
			any_ring_alive = true

	# Cập nhật 12 tia khí phản lực 360°
	if is_instance_valid(_jet_root):
		var ju := clampf(_elapsed / 0.36, 0.0, 1.0)
		var ease_j := 1.0 - pow(1.0 - ju, 2.5)
		var s_xz := lerpf(0.32, 1.85, ease_j)
		_jet_root.scale = Vector3(s_xz, lerpf(0.5, 1.15, ease_j), s_xz)
		if _jet_mat != null:
			_jet_mat.set_shader_parameter(&"fade", 1.0 - smoothstep(0.18, 1.0, ju))
		if ju >= 1.0:
			_jet_root.queue_free()
			_jet_root = null

	if not is_instance_valid(_dome_mesh_inst) and not is_instance_valid(_jet_root) and not any_ring_alive and _elapsed >= _burst_duration + ECHO_RING_DELAY + 0.15:
		_active = false
		_burst_fired = false
		set_process(false)
		queue_free()


func _spawn_sonic_ring(world_pos: Vector3, max_radius: float, duration: float, tilt_euler: Vector3, glow_intensity: float) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = BURST_SHADER
	mat.set_shader_parameter(&"mode", 1)
	mat.set_shader_parameter(&"progress", 0.0)
	mat.set_shader_parameter(&"intensity", glow_intensity)
	mat.set_shader_parameter(&"fade", 1.0)
	mat.set_shader_parameter(&"seed", randf_range(0.0, 24.0))

	var mi := MeshInstance3D.new()
	mi.name = &"SonicShockwaveRing"
	mi.mesh = _plane_mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = world_pos
	mi.rotation = tilt_euler
	mi.scale = Vector3(max_radius, 1.0, max_radius)
	_wave_rings.append({
		"mesh": mi,
		"mat": mat,
		"start": _elapsed,
		"dur": duration,
	})


func _spawn_radial_sonic_streaks(world_pos: Vector3) -> void:
	_jet_root = Node3D.new()
	_jet_root.name = &"SonicRadialStreaks"
	add_child(_jet_root)
	_jet_root.global_position = world_pos

	_jet_mat = ShaderMaterial.new()
	_jet_mat.shader = CLEAVE_SHADER
	_jet_mat.set_shader_parameter(&"mode", 1)
	_jet_mat.set_shader_parameter(&"deep_color", Color(0.05, 0.42, 0.96, 1.0))
	_jet_mat.set_shader_parameter(&"body_color", Color(0.28, 0.92, 1.0, 1.0))
	_jet_mat.set_shader_parameter(&"core_color", Color(0.96, 0.99, 1.0, 1.0))
	_jet_mat.set_shader_parameter(&"progress", 1.0)
	_jet_mat.set_shader_parameter(&"fade", 1.0)
	_jet_mat.set_shader_parameter(&"intensity", 2.35)
	_jet_mat.set_shader_parameter(&"seed", randf_range(0.0, 20.0))

	for i: int in range(JET_STREAK_COUNT):
		var ang := TAU * float(i) / float(JET_STREAK_COUNT) + randf_range(-0.10, 0.10)
		var pivot := Node3D.new()
		pivot.rotation.y = ang
		var blade := MeshInstance3D.new()
		blade.mesh = _jet_streak_mesh
		blade.material_override = _jet_mat
		blade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		blade.rotation.x = -deg_to_rad(84.0 + randf_range(-10.0, 10.0))
		blade.position = Vector3(0.0, randf_range(-0.35, 0.45), 3.8)
		pivot.add_child(blade)
		_jet_root.add_child(pivot)
	_jet_root.scale = Vector3(0.32, 0.5, 0.32)


static func _spawn_steel_debris(parent: Node, world_pos: Vector3, count: int) -> void:
	JarlIceFx._ensure_shared_assets()
	var steel := CPUParticles3D.new()
	steel.name = &"Phase2SteelDebris"
	steel.one_shot = true
	steel.explosiveness = 0.96
	steel.amount = clampi(count, 4, 60)
	steel.lifetime = 1.05
	steel.mesh = JarlIceFx._chunk_shard_mesh
	steel.material_override = _steel_debris_mat
	steel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	steel.particle_flag_rotate_y = true
	steel.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	steel.emission_sphere_radius = 1.15
	steel.direction = Vector3.UP
	steel.spread = 118.0
	steel.initial_velocity_min = 7.5
	steel.initial_velocity_max = 15.5
	steel.gravity = Vector3(0.0, -20.5, 0.0)
	steel.angle_min = -180.0
	steel.angle_max = 180.0
	steel.angular_velocity_min = -540.0
	steel.angular_velocity_max = 540.0
	steel.scale_amount_min = 0.34
	steel.scale_amount_max = 0.68
	steel.scale_amount_curve = JarlIceFx._shard_scale_curve
	parent.add_child(steel)
	steel.global_position = world_pos
	steel.emitting = true
	steel.finished.connect(steel.queue_free, CONNECT_ONE_SHOT)


func _trigger_arena_floor_freeze_wave(origin: Vector3, max_radius: float, duration: float) -> void:
	if not is_inside_tree():
		return
	for node: Node in get_tree().get_nodes_in_group(IceSanctuaryAmbience.GROUP_NAME):
		var amb := node as IceSanctuaryAmbience
		if is_instance_valid(amb):
			amb.play_floor_freeze_wave(origin, max_radius, duration)


static func _spawn_starlight_shower(parent: Node, world_pos: Vector3, count: int) -> void:
	var sp := CPUParticles3D.new()
	sp.name = &"Phase2StarlightShower"
	sp.one_shot = true
	sp.explosiveness = 0.88
	sp.amount = maxi(count, 8)
	sp.lifetime = 1.65
	var qm := QuadMesh.new()
	qm.size = Vector2(0.46, 0.46)
	sp.mesh = qm
	sp.material_override = JarlShieldMeshes.get_sparkle_material()
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sp.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sp.emission_sphere_radius = 1.65
	sp.direction = Vector3.UP
	sp.spread = 155.0
	sp.initial_velocity_min = 4.2
	sp.initial_velocity_max = 11.5
	sp.damping_min = 4.2
	sp.damping_max = 6.8
	sp.gravity = Vector3(0.0, -1.1, 0.0)
	sp.scale_amount_min = 0.55
	sp.scale_amount_max = 1.45
	sp.scale_amount_curve = _sparkle_scale_curve
	parent.add_child(sp)
	sp.global_position = world_pos
	sp.emitting = true
	sp.finished.connect(sp.queue_free, CONNECT_ONE_SHOT)


func _clear_charge() -> void:
	if is_instance_valid(_charge_root):
		_charge_root.queue_free()
	_charge_root = null
	_charge_ring_mesh = null
	_charge_ring_mat = null
	_charge_light = null
	_charge_motes = null


func _clear_all_children() -> void:
	_clear_charge()
	if is_instance_valid(_dome_mesh_inst):
		_dome_mesh_inst.queue_free()
	_dome_mesh_inst = null
	_dome_mat = null
	if is_instance_valid(_jet_root):
		_jet_root.queue_free()
	_jet_root = null
	_jet_mat = null
	for rec: Dictionary in _wave_rings:
		var raw_mesh: Variant = rec.get("mesh", null)
		if is_instance_valid(raw_mesh):
			(raw_mesh as Node).queue_free()
	_wave_rings.clear()
