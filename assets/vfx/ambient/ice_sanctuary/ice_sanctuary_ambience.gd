class_name IceSanctuaryAmbience
extends Node3D
## Kích hoạt vật liệu cực quang, mặt băng lấp lánh, cổ tự phát sáng, hạt tuyết và chuyển khí quyển Phase 2 (Lam Cobalt + bão tuyết xéo) cho Điện Băng Hùng Vương.

const GROUP_NAME := &"ice_boss_arena_ambience"

@export_group("Kiến trúc")
@export var stage: Node3D
@export var shrine: Node3D
@export var weather: Node3D

@export_group("Ánh sáng đấu trường")
@export var world_environment: WorldEnvironment
@export var main_light: DirectionalLight3D
@export var fill_light: DirectionalLight3D

@export_group("Vật liệu dùng chung")
@export var sky_material: ShaderMaterial
@export var ice_floor_material: ShaderMaterial
@export var crack_material: Material
@export var rune_material: ShaderMaterial
@export var crystal_material: ShaderMaterial

@export_group("Tuyết bay & Bão tuyết Phase 2")
@export_range(16, 200, 1) var snow_particle_count: int = 64
@export_range(0, 240, 4) var blizzard_particle_count: int = 120
@export_range(0, 48, 2) var low_mist_count: int = 22

var _sky: ShaderMaterial
var _rune: ShaderMaterial
var _crack: Material
var _crystal: ShaderMaterial
var _ice_floor: ShaderMaterial
var _stairs_barrier_mesh: MeshInstance3D
var _vertex_color_cache: Dictionary[Material, StandardMaterial3D] = {}

var _target_tier: float = 0.0
var _current_tier: float = 0.0
var _blend_rate: float = 0.5
var _charge_dim: float = 0.0

var _freeze_wave_active: bool = false
var _freeze_wave_elapsed: float = 0.0
var _freeze_wave_duration: float = 0.72
var _freeze_wave_max_radius: float = 22.0

# Lưu thông số đèn & môi trường gốc lúc vào phòng để trả về Phase 1 chuẩn xác 100%.
var _base_main_energy: float = 0.82
var _base_main_color: Color = Color(0.82, 0.93, 1.0)
var _base_fill_energy: float = 0.28
var _base_fill_color: Color = Color(0.28, 0.82, 0.78)
var _base_ambient_energy: float = 0.46
var _base_ambient_color: Color = Color(0.5, 0.68, 0.84)
var _base_fog_density: float = 0.0012
var _base_fog_color: Color = Color(0.04, 0.12, 0.22)
var _base_glow_intensity: float = 0.14
var _env_copy: Environment

@onready var _snow_motes: GPUParticles3D = get_node_or_null("ArcticSnowMotes") as GPUParticles3D
@onready var _blizzard_gusts: GPUParticles3D = get_node_or_null("BlizzardGusts") as GPUParticles3D
@onready var _low_mist: CPUParticles3D = get_node_or_null("LowFrostMist") as CPUParticles3D


func _ready() -> void:
	add_to_group(GROUP_NAME)
	set_process(false)
	_cache_lighting_defaults()
	_duplicate_shared_materials()
	_apply_branch_materials(stage)
	_apply_branch_materials(shrine)
	_apply_branch_materials(weather)
	_configure_weather_particles()
	_apply_visual_state()


## Chuyển khí quyển đấu trường giữa Phase 1 (tier = 0) và Phase 2 Lam Cobalt + bão tuyết xéo (tier >= 1).
func set_frost_tier(tier: int, transition_sec: float = 1.0, custom_blizzard_count: int = -1) -> void:
	var next_tier := 1.0 if tier > 0 else 0.0
	_target_tier = next_tier
	_blend_rate = 1.0 / maxf(transition_sec, 0.05)

	var blizzard_on := tier > 0
	var count := custom_blizzard_count if custom_blizzard_count >= 0 else blizzard_particle_count
	if is_instance_valid(_blizzard_gusts):
		if blizzard_on and count > 0:
			_blizzard_gusts.amount = clampi(count, 4, 240)
			_blizzard_gusts.visible = true
			_blizzard_gusts.emitting = true
		else:
			_blizzard_gusts.emitting = false
	if is_instance_valid(_low_mist):
		if blizzard_on and low_mist_count > 0:
			_low_mist.amount = clampi(low_mist_count, 4, 48)
			_low_mist.visible = true
			_low_mist.emitting = true
		else:
			_low_mist.emitting = false

	if transition_sec <= 0.05:
		_current_tier = _target_tier
		_apply_visual_state()
		_update_process_needed()
		return
	_update_process_needed()


## Dìm sáng hậu cảnh & đèn đấu trường trong nhịp tụ lực nén trước cú nổ Phase 2 (0 = bình thường, 0.75 = tối mạnh).
func set_charge_dim(amount: float) -> void:
	_charge_dim = clampf(amount, 0.0, 0.85)
	_apply_visual_state()


## Quét làn sóng đóng băng mặt sàn lan rộng từ chân Boss đồng bộ với vòng sóng âm 22m lúc nổ biến hình.
func play_floor_freeze_wave(origin: Vector3, max_radius: float, duration: float) -> void:
	if _ice_floor == null:
		return
	_freeze_wave_active = true
	_freeze_wave_elapsed = 0.0
	_freeze_wave_max_radius = maxf(max_radius, 4.0)
	_freeze_wave_duration = maxf(duration, 0.2)
	_ice_floor.set_shader_parameter(&"freeze_origin", origin)
	_ice_floor.set_shader_parameter(&"freeze_wave_radius", 0.5)
	_ice_floor.set_shader_parameter(&"freeze_wave_strength", 1.25)
	_update_process_needed()


## Khôi phục mượt đấu trường về trạng thái Phase 1 êm dịu (gọi khi Boss chết, đổi boss hoặc reset Phase 1).
func reset_to_calm(transition_sec: float = 1.6) -> void:
	_charge_dim = 0.0
	_freeze_wave_active = false
	if _ice_floor != null:
		_ice_floor.set_shader_parameter(&"freeze_wave_strength", 0.0)
		_ice_floor.set_shader_parameter(&"freeze_wave_radius", 0.0)
	set_frost_tier(0, transition_sec)


func get_frost_tier_blend() -> float:
	return _current_tier


func is_blizzard_active() -> bool:
	return is_instance_valid(_blizzard_gusts) and _blizzard_gusts.emitting


func _process(delta: float) -> void:
	var dirty := false
	if not is_equal_approx(_current_tier, _target_tier):
		_current_tier = move_toward(_current_tier, _target_tier, _blend_rate * delta)
		dirty = true
	if _freeze_wave_active:
		_freeze_wave_elapsed += delta
		var u := clampf(_freeze_wave_elapsed / _freeze_wave_duration, 0.0, 1.0)
		var ease_r := 1.0 - pow(1.0 - u, 2.5)
		var cur_r := lerpf(0.6, _freeze_wave_max_radius, ease_r)
		var fade_w := 1.0 - _smoothstep(0.32, 1.0, u)
		if _ice_floor != null:
			_ice_floor.set_shader_parameter(&"freeze_wave_radius", cur_r)
			_ice_floor.set_shader_parameter(&"freeze_wave_strength", fade_w * 1.35)
		if u >= 1.0:
			_freeze_wave_active = false
			if _ice_floor != null:
				_ice_floor.set_shader_parameter(&"freeze_wave_strength", 0.0)
	if dirty:
		_apply_visual_state()
	_update_process_needed()


func _update_process_needed() -> void:
	var need := (not is_equal_approx(_current_tier, _target_tier)) or _freeze_wave_active
	set_process(need)


func _cache_lighting_defaults() -> void:
	if is_instance_valid(main_light):
		_base_main_energy = main_light.light_energy
		_base_main_color = main_light.light_color
	if is_instance_valid(fill_light):
		_base_fill_energy = fill_light.light_energy
		_base_fill_color = fill_light.light_color
	if is_instance_valid(world_environment) and world_environment.environment != null:
		# Dùng bản sao riêng để không sửa đổi trực tiếp tài nguyên chia sẻ giữa các scene.
		_env_copy = world_environment.environment.duplicate() as Environment
		world_environment.environment = _env_copy
		_base_ambient_energy = _env_copy.ambient_light_energy
		_base_ambient_color = _env_copy.ambient_light_color
		_base_fog_density = _env_copy.fog_density
		_base_fog_color = _env_copy.fog_light_color
		_base_glow_intensity = _env_copy.glow_intensity


func _configure_weather_particles() -> void:
	if _snow_motes != null:
		_snow_motes.amount = snow_particle_count
		_snow_motes.emitting = true
	if is_instance_valid(_blizzard_gusts):
		var streak_mat := _create_blizzard_streak_material()
		var qm := QuadMesh.new()
		qm.size = Vector2(0.08, 0.54)
		qm.material = streak_mat
		_blizzard_gusts.draw_pass_1 = qm
		_blizzard_gusts.amount = clampi(blizzard_particle_count, 4, 240)
		_blizzard_gusts.emitting = false
		_blizzard_gusts.visible = false
	if is_instance_valid(_low_mist):
		var mist_mat := _create_soft_mist_material()
		var mq := QuadMesh.new()
		mq.size = Vector2(5.2, 2.6)
		_low_mist.mesh = mq
		_low_mist.material_override = mist_mat
		_low_mist.amount = clampi(low_mist_count, 4, 48)
		_low_mist.emitting = false
		_low_mist.visible = false


func _apply_visual_state() -> void:
	var b := _current_tier
	var dim := _charge_dim

	if _sky != null:
		_sky.set_shader_parameter(&"aurora_intensity", lerpf(0.28, 0.74, b))
		_sky.set_shader_parameter(&"aurora_speed", lerpf(0.55, 1.45, b))
		_sky.set_shader_parameter(&"frost_darken", lerpf(0.0, 0.36, b))
		_sky.set_shader_parameter(&"cobalt_shift", b)
		_sky.set_shader_parameter(&"charge_dim", dim)
	if _ice_floor != null:
		_ice_floor.set_shader_parameter(&"phase2_frost_blend", b)
		_ice_floor.set_shader_parameter(&"charge_dim", dim)
	if _rune != null:
		_rune.set_shader_parameter(&"emission_strength", lerpf(0.62, 1.85, b) * (1.0 - dim * 0.35))
		_rune.set_shader_parameter(&"pulse_speed", lerpf(1.35, 2.35, b))
		_rune.set_shader_parameter(&"pulse_amount", lerpf(0.14, 0.28, b))
		_rune.set_shader_parameter(&"core_color", Color(0.12, 0.72, 0.96, 1.0).lerp(Color(0.14, 0.62, 1.0, 1.0), b))
	if _crystal != null:
		_crystal.set_shader_parameter(&"emission_strength", lerpf(0.75, 1.32, b) * (1.0 - dim * 0.3))

	var dim_light := 1.0 - dim * 0.55
	if is_instance_valid(main_light):
		main_light.light_energy = _base_main_energy * lerpf(1.0, 0.78, b) * dim_light
		main_light.light_color = _base_main_color.lerp(Color(0.66, 0.86, 1.0), b * 0.55)
	if is_instance_valid(fill_light):
		fill_light.light_energy = _base_fill_energy * lerpf(1.0, 1.48, b) * dim_light
		fill_light.light_color = _base_fill_color.lerp(Color(0.12, 0.54, 1.0), b * 0.85)
	if _env_copy != null:
		_env_copy.ambient_light_energy = _base_ambient_energy * lerpf(1.0, 0.76, b) * dim_light
		_env_copy.ambient_light_color = _base_ambient_color.lerp(Color(0.32, 0.58, 0.96), b * 0.65)
		_env_copy.fog_density = lerpf(_base_fog_density, _base_fog_density * 2.15, b)
		_env_copy.fog_light_color = _base_fog_color.lerp(Color(0.03, 0.14, 0.36), b)
		_env_copy.glow_intensity = lerpf(_base_glow_intensity, _base_glow_intensity + 0.06, b)


static func _create_blizzard_streak_material() -> StandardMaterial3D:
	var img := Image.create(16, 32, false, Image.FORMAT_RGBA8)
	for py: int in range(32):
		for px: int in range(16):
			var nx := (float(px) + 0.5) / 8.0 - 1.0
			var ny := (float(py) + 0.5) / 16.0 - 1.0
			var d := sqrt(nx * nx + ny * ny)
			var a := clampf(1.0 - _smoothstep(0.15, 1.0, d), 0.0, 1.0)
			img.set_pixel(px, py, Color(1.0, 1.0, 1.0, a * a))
	var tex := ImageTexture.create_from_image(img)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_texture = tex
	mat.albedo_color = Color(0.76, 0.93, 1.0, 0.58)
	return mat


static func _create_soft_mist_material() -> StandardMaterial3D:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for py: int in range(32):
		for px: int in range(32):
			var dx := (float(px) + 0.5) / 16.0 - 1.0
			var dy := (float(py) + 0.5) / 16.0 - 1.0
			var d := sqrt(dx * dx + dy * dy)
			var a := clampf(1.0 - _smoothstep(0.18, 1.0, d), 0.0, 1.0)
			img.set_pixel(px, py, Color(1.0, 1.0, 1.0, a * a * a))
	var tex := ImageTexture.create_from_image(img)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.albedo_texture = tex
	mat.albedo_color = Color(0.32, 0.72, 1.0, 0.16)
	return mat


static func _smoothstep(edge0: float, edge1: float, x: float) -> float:
	var t := clampf((x - edge0) / maxf(edge1 - edge0, 0.0001), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


func _duplicate_shared_materials() -> void:
	if sky_material != null:
		_sky = sky_material.duplicate() as ShaderMaterial
	if ice_floor_material != null:
		_ice_floor = ice_floor_material.duplicate() as ShaderMaterial
	if crack_material != null:
		_crack = crack_material.duplicate()
	if rune_material != null:
		_rune = rune_material.duplicate() as ShaderMaterial
	if crystal_material != null:
		_crystal = crystal_material.duplicate() as ShaderMaterial


func _apply_branch_materials(root: Node) -> void:
	if root == null:
		return
	if root is MeshInstance3D:
		_configure_mesh(root as MeshInstance3D)
	for child: Node in root.get_children():
		_apply_branch_materials(child)


## Cho phép cutscene mở màn hoặc Phase 3 bật/tắt nhanh lớp tường băng chắn cầu thang lên ngai.
func set_stairs_barrier_visible(shown: bool) -> void:
	if is_instance_valid(_stairs_barrier_mesh):
		_stairs_barrier_mesh.visible = shown


func _configure_mesh(mesh_node: MeshInstance3D) -> void:
	var n: String = mesh_node.name
	if n == "ArcticSkyVault" and _sky != null:
		mesh_node.material_override = _sky
		mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Nới culling của vòm trời lớn để camera góc thấp không làm biến mất bầu trời.
		mesh_node.extra_cull_margin = 60.0
		return
	if n == "Arena_GlacierIceFloor" and _ice_floor != null:
		mesh_node.material_override = _ice_floor
		# Mặt sàn băng lớn chỉ nhận bóng, tắt đúc bóng xuống vực để giảm tải shadow map trên GPU.
		mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return
	if (n == "Shrine_PermafrostCrystals" or n == "Arena_IceCombatBarrier" or n == "Arena_StairsIceBarrier") and _crystal != null:
		mesh_node.material_override = _crystal
		if n == "Arena_StairsIceBarrier":
			_stairs_barrier_mesh = mesh_node
		return
	if n == "Arena_IceCracks" and _crack != null:
		mesh_node.material_override = _crack
		mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return
	if (n == "Arena_RuneInlays" or n == "Shrine_GlowRunes") and _rune != null:
		mesh_node.material_override = _rune
		mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return
	# Tắt đúc bóng cho đụn tuyết thấp và vách vực nằm dưới sàn để tiết kiệm shadow draw trên bản export.
	if n == "Arena_GlacierCliffs" or n == "Arena_Snowdrifts" or n == "Shrine_SnowCaps":
		mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Godot glTF mặc định tắt vertex_color_use_as_albedo nên cần bật lại trên bản sao dùng chung.
	if mesh_node.mesh == null:
		return
	for surf: int in range(mesh_node.mesh.get_surface_count()):
		var mat: Material = mesh_node.get_active_material(surf)
		if mat is StandardMaterial3D:
			var std: StandardMaterial3D = _get_vertex_colored_copy(mat as StandardMaterial3D)
			mesh_node.set_surface_override_material(surf, std)


func _get_vertex_colored_copy(src: StandardMaterial3D) -> StandardMaterial3D:
	if _vertex_color_cache.has(src):
		return _vertex_color_cache[src]
	var copy: StandardMaterial3D = src.duplicate() as StandardMaterial3D
	copy.vertex_color_use_as_albedo = true
	copy.vertex_color_is_srgb = true
	_vertex_color_cache[src] = copy
	return copy
