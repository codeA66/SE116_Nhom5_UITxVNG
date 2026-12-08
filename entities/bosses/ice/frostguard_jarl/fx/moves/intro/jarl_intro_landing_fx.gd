class_name JarlIntroLandingFx
extends Node3D
## Bộ hiệu ứng mở màn Ngai Băng 5 tầng cho Frostguard Jarl:
## 1) Vòng cảnh báo xanh băng cỡ lớn + vệt gió băng thiên thạch bám theo lúc lao từ trên trời;
## 2) Decal hố băng nứt xuyên tâm phát sáng (effect 6) bung bật dưới chân lúc chạm đất;
## 3) Hố băng 2 tầng (vành vảy gãy sát chân + vòng cụm tinh thể đa biến thể bật giật rồi rạn sáng nổ sóng lần lượt);
## 4) Đợt tảng băng bắn hình nón có trọng lực + sóng khói tuyết cuộn thấp sát mặt sàn lan rộng;
## 5) 2 tầng sóng xung kích, chớp sáng lạnh, micro-hitstop & rung màn hình.

const IMPACT_SHADER := preload("res://entities/bosses/ice/frostguard_jarl/fx/shaders/jarl_ice_impact.gdshader")
const CLEAVE_SHADER := preload("res://entities/bosses/ice/frostguard_jarl/fx/shaders/jarl_ice_cleave.gdshader")

const CRATER_CLUSTER_COUNT: int = 10
const CRATER_POP_DURATION: float = 0.09
const CRATER_HOLD_DURATION: float = 0.96
const CRATER_CRACK_PREVIEW: float = 0.24
const CRATER_CASCADE_DURATION: float = 0.54
const CRATER_DECAL_FADE_EXTRA: float = 0.95

enum Stage {
	IDLE,
	WARNING,
	CRATER_HOLD,
	CRATER_SHATTER,
	DECAL_LINGER,
}

static var _dust_scale_curve: Curve
static var _dust_color_ramp: Gradient
static var _dust_mat: StandardMaterial3D
static var _chunk_scale_curve: Curve
static var _drop_cone_mesh: CylinderMesh
static var _jet_cone_mesh: CylinderMesh
static var _jet_streak_mesh: CylinderMesh

var _stage: Stage = Stage.IDLE
var _elapsed: float = 0.0
var _crater_total_elapsed: float = 0.0
var _warning_duration: float = 0.95
var _warning_pos: Vector3 = Vector3.ZERO
var _warning_radius: float = 5.5
var _ice_fx: JarlIceFx

var _warning_root: Node3D
var _warning_mesh: MeshInstance3D
var _warning_mat: ShaderMaterial
var _warning_light: OmniLight3D
var _warning_mist: CPUParticles3D

var _drop_follow_target: Node3D
var _drop_trail_root: Node3D
var _drop_trail_mat: ShaderMaterial

var _crater_root: Node3D
var _decal_mesh: MeshInstance3D
var _decal_mat: ShaderMaterial
var _inner_crust: MeshInstance3D
var _inner_crust_base_scale: Vector3 = Vector3.ONE
var _crater_mat: ShaderMaterial
var _crater_clusters: Array[Dictionary] = []
var _crater_cursor: int = 0
var _flourish_count: int = 0


func _ready() -> void:
	set_process(false)
	set_physics_process(false)
	_ensure_shared_curves()


static func _ensure_shared_curves() -> void:
	if _dust_scale_curve == null:
		_dust_scale_curve = Curve.new()
		_dust_scale_curve.add_point(Vector2(0.0, 0.35))
		_dust_scale_curve.add_point(Vector2(0.18, 1.05))
		_dust_scale_curve.add_point(Vector2(0.68, 1.48))
		_dust_scale_curve.add_point(Vector2(1.0, 1.80))
	if _dust_color_ramp == null:
		_dust_color_ramp = Gradient.new()
		_dust_color_ramp.set_color(0, Color(0.92, 0.98, 1.0, 0.0))
		_dust_color_ramp.set_offset(0, 0.0)
		_dust_color_ramp.set_color(1, Color(0.84, 0.95, 1.0, 0.78))
		_dust_color_ramp.set_offset(1, 0.14)
		_dust_color_ramp.add_point(0.62, Color(0.68, 0.90, 1.0, 0.42))
		_dust_color_ramp.add_point(1.0, Color(0.55, 0.84, 1.0, 0.0))
	if _dust_mat == null:
		# Bật vertex_color_use_as_albedo + billboard_keep_scale để color_ramp & scale_curve chạy mượt trên khói tuyết.
		_dust_mat = JarlIceFx.get_snow_material().duplicate() as StandardMaterial3D
		_dust_mat.vertex_color_use_as_albedo = true
		_dust_mat.billboard_keep_scale = true
		_dust_mat.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	if _chunk_scale_curve == null:
		_chunk_scale_curve = Curve.new()
		_chunk_scale_curve.add_point(Vector2(0.0, 0.85))
		_chunk_scale_curve.add_point(Vector2(0.12, 1.0))
		_chunk_scale_curve.add_point(Vector2(0.72, 0.92))
		_chunk_scale_curve.add_point(Vector2(1.0, 0.0))
	if _drop_cone_mesh == null:
		# Đỉnh nhỏ ở đầu +Y (sau khi lật PI sẽ chúc xuống chân gấu với UV.y=0 sáng rực và mở rộng lên trời).
		_drop_cone_mesh = CylinderMesh.new()
		_drop_cone_mesh.top_radius = 0.30
		_drop_cone_mesh.bottom_radius = 1.95
		_drop_cone_mesh.height = 11.0
		_drop_cone_mesh.radial_segments = 18
		_drop_cone_mesh.rings = 1
		_drop_cone_mesh.cap_top = false
		_drop_cone_mesh.cap_bottom = false
	if _jet_cone_mesh == null:
		# Lật rotation.x = PI để UV.y=0 (mép sáng gắt nhất của mode 1) ép sát mặt đất bệ Ngai (top_radius rộng = vành đáy)
		# còn phần trên (bottom_radius nhỏ, UV.y=1) tan mờ dưới gót chân gấu, không che thân gấu đang bay lên.
		_jet_cone_mesh = CylinderMesh.new()
		_jet_cone_mesh.top_radius = 2.95
		_jet_cone_mesh.bottom_radius = 0.58
		_jet_cone_mesh.height = 2.8
		_jet_cone_mesh.radial_segments = 22
		_jet_cone_mesh.rings = 1
		_jet_cone_mesh.cap_top = false
		_jet_cone_mesh.cap_bottom = false
	if _jet_streak_mesh == null:
		# Tia khí phản lực phóng tỏa ngang sát mặt sàn: gốc dày sáng (top_radius, UV.y=0) nằm sát chân gấu,
		# mũi nhọn tan mờ (bottom_radius, UV.y=1) vút mạnh ra rìa bệ Ngai khi xoay -76 độ quanh trục X.
		_jet_streak_mesh = CylinderMesh.new()
		_jet_streak_mesh.top_radius = 0.44
		_jet_streak_mesh.bottom_radius = 0.05
		_jet_streak_mesh.height = 3.8
		_jet_streak_mesh.radial_segments = 8
		_jet_streak_mesh.rings = 1
		_jet_streak_mesh.cap_top = false
		_jet_streak_mesh.cap_bottom = false


## Hiệu ứng phản lực bật nhảy cực mạnh ngay dưới mặt đất bệ Ngai lúc Jarl dậm chân phóng vút lên trời:
## nón khí phản lực + decal rạn băng dưới chân + 2 tầng sóng xung kích tốc độ cao + bão bụi tuyết dạt ngang + mảnh băng văng.
static func spawn_throne_leap_burst(parent: Node, world_pos: Vector3, ice_fx: JarlIceFx) -> void:
	if not is_instance_valid(parent):
		return
	_ensure_shared_curves()
	var jet := _TakeoffJetBlast.new()
	jet.name = &"JarlTakeoffJetBlast"
	parent.add_child(jet)
	jet.global_position = world_pos
	jet.play(world_pos, ice_fx)


## Gắn vệt gió băng thiên thạch kéo đuôi phía trên Jarl trong pha lao thẳng xuống sàn (SKY_DROP).
func begin_sky_drop_trail(follow_target: Node3D) -> void:
	_clear_drop_trail()
	if not is_instance_valid(follow_target):
		return
	_drop_follow_target = follow_target
	_drop_trail_root = Node3D.new()
	_drop_trail_root.name = &"SkyDropTrail"
	_drop_trail_root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_drop_trail_root)
	_drop_trail_root.global_position = follow_target.global_position

	# Hình nón khí lạnh xé gió úp mũi xuống theo chiều rơi (dùng shader màn sáng dọc mode 1).
	var cone := MeshInstance3D.new()
	cone.mesh = _drop_cone_mesh
	_drop_trail_mat = ShaderMaterial.new()
	_drop_trail_mat.shader = CLEAVE_SHADER
	_drop_trail_mat.set_shader_parameter(&"mode", 1)
	_drop_trail_mat.set_shader_parameter(&"deep_color", Color(0.06, 0.40, 0.92, 1.0))
	_drop_trail_mat.set_shader_parameter(&"body_color", Color(0.28, 0.88, 1.0, 1.0))
	_drop_trail_mat.set_shader_parameter(&"core_color", Color(0.95, 0.99, 1.0, 1.0))
	_drop_trail_mat.set_shader_parameter(&"progress", 1.0)
	_drop_trail_mat.set_shader_parameter(&"fade", 1.0)
	_drop_trail_mat.set_shader_parameter(&"intensity", 2.65)
	_drop_trail_mat.set_shader_parameter(&"seed", randf_range(0.0, 18.0))
	cone.material_override = _drop_trail_mat
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cone.rotation.x = PI
	cone.position = Vector3(0.0, 6.2, 0.0)
	_drop_trail_root.add_child(cone)

	# Luồng hạt tuyết & dăm băng kéo đuôi phía sau thân gấu.
	var trail_pts := CPUParticles3D.new()
	trail_pts.amount = 28
	trail_pts.lifetime = 0.28
	var qm := QuadMesh.new()
	qm.size = Vector2(0.85, 0.85)
	trail_pts.mesh = qm
	trail_pts.material_override = _dust_mat
	trail_pts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	trail_pts.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	trail_pts.emission_sphere_radius = 1.05
	trail_pts.position = Vector3(0.0, 1.6, 0.0)
	trail_pts.direction = Vector3.UP
	trail_pts.spread = 16.0
	trail_pts.initial_velocity_min = 6.0
	trail_pts.initial_velocity_max = 13.0
	trail_pts.gravity = Vector3.ZERO
	trail_pts.scale_amount_curve = _dust_scale_curve
	trail_pts.color_ramp = _dust_color_ramp
	trail_pts.emitting = true
	_drop_trail_root.add_child(trail_pts)

	var drop_light := OmniLight3D.new()
	drop_light.light_color = Color(0.32, 0.88, 1.0)
	drop_light.omni_range = 10.0
	drop_light.light_energy = 3.2
	drop_light.shadow_enabled = false
	drop_light.position = Vector3(0.0, 1.5, 0.0)
	_drop_trail_root.add_child(drop_light)

	set_process(true)


func end_sky_drop_trail() -> void:
	_clear_drop_trail()


## Hiện vòng cảnh báo xanh băng cỡ lớn tại vị trí đáp đất (tự cập nhật tiến độ tụ đầy theo thời gian).
func show_warning(world_pos: Vector3, radius: float, duration: float) -> void:
	_clear_warning()
	_clear_crater()
	_warning_pos = Vector3(world_pos.x, world_pos.y, world_pos.z)
	_warning_radius = maxf(radius, 1.0)
	_warning_duration = maxf(duration, 0.1)
	_elapsed = 0.0
	_stage = Stage.WARNING

	_warning_root = Node3D.new()
	_warning_root.name = &"WarningRing"
	_warning_root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_warning_root)
	_warning_root.global_position = _warning_pos + Vector3.UP * 0.06

	_warning_mesh = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(2.0, 2.0)
	_warning_mesh.mesh = pm
	_warning_mat = ShaderMaterial.new()
	_warning_mat.shader = IMPACT_SHADER
	_warning_mat.set_shader_parameter(&"effect", 5)
	_warning_mat.set_shader_parameter(&"deep_color", Color(0.02, 0.28, 0.88, 1.0))
	_warning_mat.set_shader_parameter(&"body_color", Color(0.14, 0.82, 1.0, 1.0))
	_warning_mat.set_shader_parameter(&"core_color", Color(0.95, 0.99, 1.0, 1.0))
	_warning_mat.set_shader_parameter(&"progress", 0.0)
	_warning_mat.set_shader_parameter(&"opacity", 1.0)
	_warning_mat.set_shader_parameter(&"intensity", 1.72)
	_warning_mat.set_shader_parameter(&"seed", randf_range(0.0, 20.0))
	_warning_mesh.material_override = _warning_mat
	_warning_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_warning_mesh.scale = Vector3(_warning_radius, 1.0, _warning_radius)
	_warning_root.add_child(_warning_mesh)

	_warning_light = OmniLight3D.new()
	_warning_light.light_color = Color(0.24, 0.84, 1.0)
	_warning_light.omni_range = _warning_radius * 2.2
	_warning_light.light_energy = 1.2
	_warning_light.shadow_enabled = false
	_warning_light.position = Vector3(0.0, 1.75, 0.0)
	_warning_root.add_child(_warning_light)

	_warning_mist = CPUParticles3D.new()
	_warning_mist.amount = clampi(int(_warning_radius * 4.2), 16, 36)
	_warning_mist.lifetime = 0.85
	var qm := QuadMesh.new()
	qm.size = Vector2(0.95, 0.95)
	_warning_mist.mesh = qm
	_warning_mist.material_override = _dust_mat
	_warning_mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_warning_mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	_warning_mist.emission_ring_axis = Vector3.UP
	_warning_mist.emission_ring_height = 0.18
	_warning_mist.emission_ring_radius = _warning_radius * 0.86
	_warning_mist.emission_ring_inner_radius = _warning_radius * 0.42
	_warning_mist.direction = Vector3.UP
	_warning_mist.spread = 28.0
	_warning_mist.initial_velocity_min = 0.75
	_warning_mist.initial_velocity_max = 1.95
	_warning_mist.gravity = Vector3(0.0, 0.3, 0.0)
	_warning_mist.scale_amount_curve = _dust_scale_curve
	_warning_mist.color_ramp = _dust_color_ramp
	_warning_mist.position = Vector3(0.0, 0.16, 0.0)
	_warning_root.add_child(_warning_mist)
	_warning_mist.emitting = true

	set_process(true)


## Kích nổ hố đáp đất băng tuyết 5 tầng: decal nứt xuyên tâm + vòng vảy & cụm tinh thể 2 tầng +
## tảng băng văng có trọng lực + sóng khói tuyết cuộn thấp sát sàn + 2 tầng sóng xung kích + micro-hitstop.
func trigger_landing_impact(
	world_pos: Vector3,
	radius: float,
	ice_fx: JarlIceFx,
	shake_trauma: float,
	hitstop_duration: float = 0.04
) -> void:
	_clear_drop_trail()
	_clear_warning()
	_clear_crater()
	_warning_pos = Vector3(world_pos.x, world_pos.y, world_pos.z)
	_warning_radius = maxf(radius, 1.5)
	_ice_fx = ice_fx

	var host: Node = get_parent() if get_parent() != null else self
	var ground_pos := Vector3(_warning_pos.x, _warning_pos.y + 0.08, _warning_pos.z)

	# 1. Hai tầng sóng xung kích băng + tia sáng trung tâm + đèn chớp lạnh.
	JarlSlashAftermath.spawn_shockwave_v2(host, ground_pos, 0.50, _warning_radius * 1.65, 0.48, Vector3.UP)
	JarlSlashAftermath.spawn_shockwave_v2(host, ground_pos + Vector3.UP * 0.06, 0.28, _warning_radius * 1.05, 0.30, Vector3.UP)
	JarlSlashAftermath.spawn_flash_light(host, _warning_pos + Vector3.UP * 1.9, 7.6, _warning_radius * 3.1, 0.38)
	JarlSlashAftermath.spawn_shatter_flourish(host, _warning_pos + Vector3.UP * 0.90, 2.05, 0.96)
	JarlSlashAftermath.spawn_anticipation_flare(host, _warning_pos + Vector3.UP * 1.15, 3.6, 0.24)

	# 2. Sóng khói tuyết cuộn thấp sát mặt sàn lan mạnh ra ngoài + mây tuyết luẩn quẩn quanh hố.
	_spawn_one_shot_frost_dust_ring(host, _warning_pos + Vector3.UP * 0.26, _warning_radius * 0.54, 40, 1.25, 16.5)
	_spawn_one_shot_frost_dust_ring(host, _warning_pos + Vector3.UP * 0.45, _warning_radius * 0.28, 22, 1.55, 6.2)

	# 3. Đợt tảng băng lớn văng bổng hình nón có trọng lực + nổ mảnh dăm dày.
	_spawn_conical_ice_chunks(host, _warning_pos + Vector3.UP * 0.35, _warning_radius * 0.42)
	if is_instance_valid(_ice_fx):
		_ice_fx.spawn_shatter_burst(_warning_pos + Vector3.UP * 0.65, 26, 10.5, 1.42)

	if shake_trauma > 0.01:
		ScreenShake.add_trauma(shake_trauma)
	if hitstop_duration > 0.005:
		var hit_stop := get_node_or_null(^"/root/HitStop")
		if hit_stop != null and hit_stop.has_method(&"stop"):
			hit_stop.call(&"stop", hitstop_duration)

	# 4. Decal hố băng nứt xuyên tâm + vòng vảy vỡ sát chân + 10 cụm tinh thể bất đối xứng bật nhanh.
	_spawn_crater_assembly()
	_elapsed = 0.0
	_crater_total_elapsed = 0.0
	_flourish_count = 0
	_stage = Stage.CRATER_HOLD
	set_process(true)


func is_warning_active() -> bool:
	return _stage == Stage.WARNING


func force_cancel() -> void:
	_stage = Stage.IDLE
	set_process(false)
	_clear_drop_trail()
	_clear_warning()
	_clear_crater()
	queue_free()


func _process(delta: float) -> void:
	if is_instance_valid(_drop_trail_root) and is_instance_valid(_drop_follow_target):
		_drop_trail_root.global_position = _drop_follow_target.global_position
		_drop_trail_root.rotation.y += delta * 9.5

	match _stage:
		Stage.WARNING:
			_elapsed += delta
			var u := clampf(_elapsed / _warning_duration, 0.0, 1.0)
			if _warning_mat != null:
				_warning_mat.set_shader_parameter(&"progress", u)
			if is_instance_valid(_warning_light):
				_warning_light.light_energy = lerpf(1.2, 4.6, u * u)
		Stage.CRATER_HOLD:
			_elapsed += delta
			_crater_total_elapsed += delta
			_step_crater_pop(_elapsed)
			_step_crater_decal()
			# Rạn sáng mạnh dần trong 0.24s cuối ngay trước lúc toàn vòng băng nổ vỡ theo sóng.
			var time_left := CRATER_HOLD_DURATION - _elapsed
			if time_left <= CRATER_CRACK_PREVIEW and _crater_mat != null:
				var cu := clampf(1.0 - time_left / CRATER_CRACK_PREVIEW, 0.0, 1.0)
				_crater_mat.set_shader_parameter(&"crack_intensity", lerpf(0.14, 1.0, cu))
				_crater_mat.set_shader_parameter(&"glow_boost", lerpf(0.45, 2.95, cu))
			if _elapsed >= CRATER_HOLD_DURATION:
				_elapsed = 0.0
				_crater_cursor = 0
				_shatter_inner_crust()
				_stage = Stage.CRATER_SHATTER
		Stage.CRATER_SHATTER:
			_elapsed += delta
			_crater_total_elapsed += delta
			_step_crater_decal()
			var wave_u := clampf(_elapsed / CRATER_CASCADE_DURATION, 0.0, 1.0)
			var target_count := int(ceil(wave_u * float(_crater_clusters.size())))
			var host: Node = get_parent() if get_parent() != null else self
			while _crater_cursor < target_count and _crater_cursor < _crater_clusters.size():
				var rec: Dictionary = _crater_clusters[_crater_cursor]
				var node := rec["node"] as Node3D
				var wpos: Vector3 = rec["pos"]
				if is_instance_valid(node):
					node.queue_free()
				if is_instance_valid(_ice_fx):
					_ice_fx.spawn_shatter_burst(wpos + Vector3.UP * 0.95, 7, 6.4, 0.95)
				if _flourish_count < 4 and (_crater_cursor % 2 == 0):
					JarlSlashAftermath.spawn_shatter_flourish(host, wpos + Vector3.UP * 0.55, 1.15, 0.85)
					_flourish_count += 1
				_crater_cursor += 1
			if wave_u >= 1.0:
				_crater_clusters.clear()
				_elapsed = 0.0
				_stage = Stage.DECAL_LINGER
		Stage.DECAL_LINGER:
			_elapsed += delta
			_crater_total_elapsed += delta
			_step_crater_decal()
			if _elapsed >= CRATER_DECAL_FADE_EXTRA:
				_clear_crater()
				_stage = Stage.IDLE
				set_process(false)
				queue_free()
		_:
			if not is_instance_valid(_drop_trail_root):
				set_process(false)


func _spawn_crater_assembly() -> void:
	_crater_clusters.clear()
	var rng := RandomNumberGenerator.new()
	rng.randomize()

	_crater_root = Node3D.new()
	_crater_root.name = &"CraterAssembly"
	_crater_root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_crater_root)
	_crater_root.global_position = _warning_pos

	# 1. Decal hố băng nứt xuyên tâm (effect == 6) áp sát mặt sàn y=0.055.
	_decal_mesh = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(2.0, 2.0)
	_decal_mesh.mesh = pm
	_decal_mat = ShaderMaterial.new()
	_decal_mat.shader = IMPACT_SHADER
	_decal_mat.set_shader_parameter(&"effect", 6)
	_decal_mat.set_shader_parameter(&"deep_color", Color(0.015, 0.16, 0.54, 1.0))
	_decal_mat.set_shader_parameter(&"body_color", Color(0.16, 0.84, 1.0, 1.0))
	_decal_mat.set_shader_parameter(&"core_color", Color(0.95, 0.99, 1.0, 1.0))
	_decal_mat.set_shader_parameter(&"progress", 0.0)
	_decal_mat.set_shader_parameter(&"opacity", 1.0)
	_decal_mat.set_shader_parameter(&"intensity", 1.85)
	_decal_mat.set_shader_parameter(&"seed", rng.randf_range(0.0, 24.0))
	_decal_mesh.material_override = _decal_mat
	_decal_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_decal_mesh.position = Vector3(0.0, 0.055, 0.0)
	var decal_r := _warning_radius * 1.18
	_decal_mesh.scale = Vector3(decal_r * 0.35, 1.0, decal_r * 0.35)
	_crater_root.add_child(_decal_mesh)

	# 2. Vật liệu tinh thể dùng chung cho vành vảy vỡ trong + 10 cụm tinh thể ngoài (đồng bộ rạn sáng trước khi nổ).
	_crater_mat = JarlIceFx.get_crystal_material().duplicate() as ShaderMaterial
	_crater_mat.set_shader_parameter(&"conjure_min_y", 0.0)
	_crater_mat.set_shader_parameter(&"conjure_max_y", 1.0)
	_crater_mat.set_shader_parameter(&"conjure_progress", 1.0)
	_crater_mat.set_shader_parameter(&"crack_intensity", 0.14)
	_crater_mat.set_shader_parameter(&"crack_heat", 0.0)
	_crater_mat.set_shader_parameter(&"glow_boost", 0.45)

	# 3. Vành vảy băng gãy sát chân gấu (tái dùng JarlSlamMeshes.get_slam_crater_crust_mesh()).
	_inner_crust = MeshInstance3D.new()
	_inner_crust.mesh = JarlSlamMeshes.get_slam_crater_crust_mesh()
	_inner_crust.material_override = _crater_mat
	_inner_crust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var crust_xz := clampf(_warning_radius * 0.44, 1.65, 3.6)
	var crust_y := clampf(_warning_radius * 0.25, 1.05, 1.85)
	_inner_crust_base_scale = Vector3(crust_xz, crust_y, crust_xz)
	_inner_crust.scale = Vector3(crust_xz, 0.05, crust_xz)
	_inner_crust.rotation.y = rng.randf_range(-PI, PI)
	_crater_root.add_child(_inner_crust)

	# 4. Vòng ngoài 10 cụm tinh thể bất đối xứng (3 biến thể cluster từ JarlSlashMeshes) chĩa xéo ra ngoài.
	var variants := JarlSlashMeshes.get_cluster_meshes()
	var ring_r := clampf(_warning_radius * 0.72, 2.5, 6.8)
	for i: int in range(CRATER_CLUSTER_COUNT):
		var ang := TAU * float(i) / float(CRATER_CLUSTER_COUNT) + rng.randf_range(-0.16, 0.16)
		var out_dir := Vector3(cos(ang), 0.0, sin(ang))
		var local_pos := out_dir * (ring_r * rng.randf_range(0.84, 1.12))
		var cluster_mesh: ArrayMesh = variants[(i + rng.randi_range(0, 2)) % variants.size()]

		var holder := Node3D.new()
		holder.position = local_pos - Vector3.UP * 0.08
		var yaw := atan2(out_dir.x, out_dir.z)
		var tilt_rad := deg_to_rad(rng.randf_range(24.0, 42.0))
		holder.basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, tilt_rad) * Basis(Vector3.UP, rng.randf_range(-0.55, 0.55))

		var mi := MeshInstance3D.new()
		mi.mesh = cluster_mesh
		mi.material_override = _crater_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var h_target := rng.randf_range(1.65, 2.95)
		var w_target := rng.randf_range(0.88, 1.38)
		mi.scale = Vector3(w_target, 0.04, w_target)
		holder.add_child(mi)
		_crater_root.add_child(holder)

		_crater_clusters.append({
			"node": holder,
			"mesh": mi,
			"pos": _warning_pos + local_pos,
			"target_w": w_target,
			"target_h": h_target,
			"delay": rng.randf_range(0.0, 0.045),
		})


func _step_crater_pop(elapsed: float) -> void:
	# Bung nhanh decal hố nứt từ 0.35 -> 1.0 trong 0.08s đầu.
	if is_instance_valid(_decal_mesh):
		var du := clampf(elapsed / 0.08, 0.0, 1.0)
		var decal_r := _warning_radius * 1.18 * lerpf(0.35, 1.0, 1.0 - pow(1.0 - du, 3.0))
		_decal_mesh.scale = Vector3(decal_r, 1.0, decal_r)

	# Bật giật có overshoot vành vảy vỡ sát chân.
	if is_instance_valid(_inner_crust):
		var cu := clampf(elapsed / CRATER_POP_DURATION, 0.0, 1.0)
		var cy := _pop_overshoot(cu, elapsed - CRATER_POP_DURATION)
		_inner_crust.scale = Vector3(_inner_crust_base_scale.x, _inner_crust_base_scale.y * cy, _inner_crust_base_scale.z)

	# Bật giật lần lượt 10 cụm tinh thể vòng ngoài.
	for rec: Dictionary in _crater_clusters:
		var mi := rec["mesh"] as MeshInstance3D
		if not is_instance_valid(mi):
			continue
		var dt := elapsed - float(rec["delay"])
		if dt <= 0.0:
			continue
		var u := clampf(dt / CRATER_POP_DURATION, 0.0, 1.0)
		var y_mult := _pop_overshoot(u, dt - CRATER_POP_DURATION)
		var w: float = float(rec["target_w"])
		var h: float = float(rec["target_h"])
		mi.scale = Vector3(w, maxf(h * y_mult, 0.04), w)


func _step_crater_decal() -> void:
	if _decal_mat == null:
		return
	var total_dur := CRATER_HOLD_DURATION + CRATER_CASCADE_DURATION + CRATER_DECAL_FADE_EXTRA
	var p := clampf(_crater_total_elapsed / maxf(total_dur, 0.2), 0.0, 1.0)
	_decal_mat.set_shader_parameter(&"progress", p)


func _shatter_inner_crust() -> void:
	if is_instance_valid(_inner_crust):
		_inner_crust.queue_free()
		_inner_crust = null
	if is_instance_valid(_ice_fx):
		_ice_fx.spawn_shatter_burst(_warning_pos + Vector3.UP * 0.55, 14, 7.2, 1.05)


static func _pop_overshoot(u: float, post_t: float) -> float:
	if u < 1.0:
		return lerpf(0.05, 1.16, 1.0 - pow(1.0 - u, 3.0))
	var settle := clampf(post_t / 0.065, 0.0, 1.0)
	return lerpf(1.16, 1.0, settle)


## Sóng khói tuyết cuộn thấp sát mặt sân bung tỏa đều 360 độ ra ngoài.
static func _spawn_one_shot_frost_dust_ring(
	parent: Node,
	world_pos: Vector3,
	ring_radius: float,
	amount: int,
	lifetime: float,
	radial_push: float
) -> void:
	var dust := CPUParticles3D.new()
	dust.name = &"JarlLandingFrostDust"
	dust.one_shot = true
	dust.explosiveness = 0.94
	dust.amount = amount
	dust.lifetime = lifetime
	var qm := QuadMesh.new()
	qm.size = Vector2(1.45, 1.45)
	dust.mesh = qm
	dust.material_override = _dust_mat
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	dust.emission_ring_axis = Vector3.UP
	dust.emission_ring_height = 0.24
	dust.emission_ring_radius = maxf(ring_radius, 0.6)
	dust.emission_ring_inner_radius = maxf(ring_radius * 0.35, 0.2)
	dust.direction = Vector3.UP
	dust.spread = 82.0
	dust.initial_velocity_min = 1.2
	dust.initial_velocity_max = 3.2
	dust.radial_accel_min = radial_push * 0.72
	dust.radial_accel_max = radial_push * 1.18
	dust.damping_min = 3.2
	dust.damping_max = 5.4
	dust.gravity = Vector3(0.0, 0.65, 0.0)
	dust.scale_amount_curve = _dust_scale_curve
	dust.color_ramp = _dust_color_ramp
	parent.add_child(dust)
	dust.global_position = world_pos
	dust.emitting = true
	dust.finished.connect(dust.queue_free, CONNECT_ONE_SHOT)


## Đợt tảng băng góc cạnh bắn tung hình nón có trọng lực rơi xuống sàn quanh miệng hố.
static func _spawn_conical_ice_chunks(parent: Node, world_pos: Vector3, ring_radius: float) -> void:
	var chunks := CPUParticles3D.new()
	chunks.name = &"JarlLandingIceChunks"
	chunks.one_shot = true
	chunks.explosiveness = 0.96
	chunks.amount = 26
	chunks.lifetime = 0.88
	chunks.mesh = JarlIceFx.get_crystal_mesh()
	chunks.material_override = JarlIceFx.get_crystal_material()
	chunks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chunks.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	chunks.emission_ring_axis = Vector3.UP
	chunks.emission_ring_height = 0.35
	chunks.emission_ring_radius = maxf(ring_radius, 0.8)
	chunks.emission_ring_inner_radius = maxf(ring_radius * 0.25, 0.2)
	chunks.direction = Vector3.UP
	chunks.spread = 52.0
	chunks.initial_velocity_min = 9.5
	chunks.initial_velocity_max = 17.5
	chunks.radial_accel_min = 4.0
	chunks.radial_accel_max = 8.5
	chunks.gravity = Vector3(0.0, -28.0, 0.0)
	chunks.particle_flag_rotate_y = true
	chunks.angle_min = -180.0
	chunks.angle_max = 180.0
	chunks.angular_velocity_min = -420.0
	chunks.angular_velocity_max = 420.0
	chunks.scale_amount_min = 0.26
	chunks.scale_amount_max = 0.62
	chunks.scale_amount_curve = _chunk_scale_curve
	parent.add_child(chunks)
	chunks.global_position = world_pos
	chunks.emitting = true
	chunks.finished.connect(chunks.queue_free, CONNECT_ONE_SHOT)


func _clear_drop_trail() -> void:
	_drop_follow_target = null
	if is_instance_valid(_drop_trail_root):
		_drop_trail_root.queue_free()
	_drop_trail_root = null
	_drop_trail_mat = null


func _clear_warning() -> void:
	if is_instance_valid(_warning_root):
		_warning_root.queue_free()
	_warning_root = null
	_warning_mesh = null
	_warning_mat = null
	_warning_light = null
	_warning_mist = null


func _clear_crater() -> void:
	_crater_clusters.clear()
	if is_instance_valid(_crater_root):
		_crater_root.queue_free()
	_crater_root = null
	_decal_mesh = null
	_decal_mat = null
	_inner_crust = null
	_crater_mat = null


## Cụm phản lực bật nhảy dưới bệ Ngai tự vận hành và tự giải phóng (không giữ rác trên cây).
class _TakeoffJetBlast extends Node3D:
	const JET_DURATION: float = 0.42
	const STREAK_COUNT: int = 8
	const DECAL_DURATION: float = 1.35

	var _elapsed: float = 0.0
	var _jet_cone: MeshInstance3D
	var _jet_mat: ShaderMaterial
	var _streak_root: Node3D
	var _streak_mat: ShaderMaterial
	var _decal: MeshInstance3D
	var _decal_mat: ShaderMaterial
	var _crust: MeshInstance3D

	func play(world_pos: Vector3, ice_fx: JarlIceFx) -> void:
		var host: Node = get_parent() if get_parent() != null else self
		var ground_pos := world_pos + Vector3.UP * 0.07

		# 1. Hai tầng sóng xung kích tốc độ cao sát mặt đất + chớp sáng chân bệ Ngai.
		JarlSlashAftermath.spawn_shockwave_v2(host, ground_pos, 0.45, 8.6, 0.40, Vector3.UP)
		JarlSlashAftermath.spawn_shockwave_v2(host, ground_pos + Vector3.UP * 0.07, 0.25, 5.2, 0.25, Vector3.UP)
		JarlSlashAftermath.spawn_flash_light(host, world_pos + Vector3.UP * 1.1, 8.2, 15.0, 0.32)
		JarlSlashAftermath.spawn_shatter_flourish(host, world_pos + Vector3.UP * 0.45, 2.05, 0.85)
		JarlSlashAftermath.spawn_anticipation_flare(host, world_pos + Vector3.UP * 0.48, 2.7, 0.22)

		# 2. Vành nón khí phản lực thấp ép mạnh xuống sàn bệ Ngai (lật PI để mép sáng UV.y=0 nằm dưới đất).
		_jet_cone = MeshInstance3D.new()
		_jet_cone.mesh = JarlIntroLandingFx._jet_cone_mesh
		_jet_mat = ShaderMaterial.new()
		_jet_mat.shader = JarlIntroLandingFx.CLEAVE_SHADER
		_jet_mat.set_shader_parameter(&"mode", 1)
		_jet_mat.set_shader_parameter(&"deep_color", Color(0.04, 0.34, 0.92, 1.0))
		_jet_mat.set_shader_parameter(&"body_color", Color(0.20, 0.86, 1.0, 1.0))
		_jet_mat.set_shader_parameter(&"core_color", Color(0.95, 0.99, 1.0, 1.0))
		_jet_mat.set_shader_parameter(&"progress", 1.0)
		_jet_mat.set_shader_parameter(&"fade", 1.0)
		_jet_mat.set_shader_parameter(&"intensity", 2.15)
		_jet_mat.set_shader_parameter(&"seed", randf_range(0.0, 20.0))
		_jet_cone.material_override = _jet_mat
		_jet_cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_jet_cone.rotation.x = PI
		_jet_cone.position = Vector3(0.0, 0.85, 0.0)
		_jet_cone.scale = Vector3(0.55, 0.60, 0.55)
		add_child(_jet_cone)

		# 3. 8 luồng khí phản lực tỏa ngang sát sàn (góc thấp 14..22 độ) thể hiện rõ lực đẩy đập đất bung ra xung quanh.
		_streak_root = Node3D.new()
		_streak_root.position = Vector3(0.0, 0.24, 0.0)
		_streak_mat = ShaderMaterial.new()
		_streak_mat.shader = JarlIntroLandingFx.CLEAVE_SHADER
		_streak_mat.set_shader_parameter(&"mode", 1)
		_streak_mat.set_shader_parameter(&"deep_color", Color(0.05, 0.42, 0.96, 1.0))
		_streak_mat.set_shader_parameter(&"body_color", Color(0.30, 0.92, 1.0, 1.0))
		_streak_mat.set_shader_parameter(&"core_color", Color(0.96, 0.99, 1.0, 1.0))
		_streak_mat.set_shader_parameter(&"progress", 1.0)
		_streak_mat.set_shader_parameter(&"fade", 1.0)
		_streak_mat.set_shader_parameter(&"intensity", 2.55)
		_streak_mat.set_shader_parameter(&"seed", randf_range(0.0, 20.0))
		add_child(_streak_root)
		for i: int in range(STREAK_COUNT):
			var ang := TAU * float(i) / float(STREAK_COUNT) + randf_range(-0.14, 0.14)
			var pivot := Node3D.new()
			pivot.rotation.y = ang
			var blade := MeshInstance3D.new()
			blade.mesh = JarlIntroLandingFx._jet_streak_mesh
			blade.material_override = _streak_mat
			blade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			# Nghiêng -76 độ quanh X để đầu sáng (top, +Y) nằm sát chân gấu còn mũi nhọn (-Y) vút ngang ra rìa bệ Ngai (hơi hếch ~14 độ).
			var pitch := -deg_to_rad(76.0 + randf_range(-5.0, 5.0))
			blade.rotation.x = pitch
			blade.position = Vector3(0.0, 0.42, 2.05)
			pivot.add_child(blade)
			_streak_root.add_child(pivot)
		_streak_root.scale = Vector3(0.42, 0.42, 0.42)

		# 4. Decal rạn băng ngay dưới chân chỗ dậm nhảy.
		_decal = MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(2.0, 2.0)
		_decal.mesh = pm
		_decal_mat = ShaderMaterial.new()
		_decal_mat.shader = JarlIntroLandingFx.IMPACT_SHADER
		_decal_mat.set_shader_parameter(&"effect", 6)
		_decal_mat.set_shader_parameter(&"deep_color", Color(0.02, 0.18, 0.58, 1.0))
		_decal_mat.set_shader_parameter(&"body_color", Color(0.18, 0.86, 1.0, 1.0))
		_decal_mat.set_shader_parameter(&"core_color", Color(0.96, 0.99, 1.0, 1.0))
		_decal_mat.set_shader_parameter(&"progress", 0.0)
		_decal_mat.set_shader_parameter(&"opacity", 1.0)
		_decal_mat.set_shader_parameter(&"intensity", 2.15)
		_decal_mat.set_shader_parameter(&"seed", randf_range(0.0, 20.0))
		_decal.material_override = _decal_mat
		_decal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_decal.position = Vector3(0.0, 0.06, 0.0)
		_decal.scale = Vector3(1.2, 1.0, 1.2)
		add_child(_decal)

		# 5. Vành vảy băng bật nứt quanh điểm đạp chân rồi nhanh chóng vỡ tan.
		_crust = MeshInstance3D.new()
		_crust.mesh = JarlSlamMeshes.get_slam_crater_crust_mesh()
		_crust.material_override = JarlIceFx.get_crystal_material()
		_crust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_crust.scale = Vector3(2.05, 0.05, 2.05)
		add_child(_crust)

		# 6. Bão bụi tuyết phản lực dạt ngang cực mạnh sát mặt sàn + luồng khí cuộn theo đuôi chân + mảnh băng văng!
		JarlIntroLandingFx._spawn_one_shot_frost_dust_ring(host, world_pos + Vector3.UP * 0.22, 2.0, 48, 1.05, 29.0)
		JarlIntroLandingFx._spawn_conical_ice_chunks(host, world_pos + Vector3.UP * 0.28, 1.65)
		_spawn_upward_slipstream(host, world_pos + Vector3.UP * 0.45)
		if is_instance_valid(ice_fx):
			ice_fx.spawn_shatter_burst(world_pos + Vector3.UP * 0.42, 30, 12.0, 1.38)

	func _process(delta: float) -> void:
		_elapsed += delta
		# Vành nón phản lực thấp bung rộng ngang mạnh mẽ trên mặt sàn (giữ thấp dưới chân gấu) rồi rút mờ trong 0.42s.
		if is_instance_valid(_jet_cone):
			var ju := clampf(_elapsed / JET_DURATION, 0.0, 1.0)
			var ease_j := 1.0 - pow(1.0 - ju, 3.0)
			var rad_s := lerpf(0.55, 1.75, ease_j)
			var h_s := lerpf(0.60, 1.05, ease_j)
			_jet_cone.scale = Vector3(rad_s, h_s, rad_s)
			_jet_cone.position.y = 1.40 * h_s
			_jet_cone.rotation.y += delta * 12.0
			if _jet_mat != null:
				_jet_mat.set_shader_parameter(&"fade", 1.0 - smoothstep(0.26, 1.0, ju))
			if ju >= 1.0:
				_jet_cone.queue_free()
				_jet_cone = null

		# 8 luồng phản lực tỏa ngang lao vút ra rìa bệ Ngai rồi tan nhanh trong 0.34s.
		if is_instance_valid(_streak_root):
			var su := clampf(_elapsed / 0.34, 0.0, 1.0)
			var ease_s := 1.0 - pow(1.0 - su, 2.6)
			var s_xz := lerpf(0.42, 1.68, ease_s)
			var s_y := lerpf(0.45, 0.95, ease_s)
			_streak_root.scale = Vector3(s_xz, s_y, s_xz)
			if _streak_mat != null:
				_streak_mat.set_shader_parameter(&"fade", 1.0 - smoothstep(0.22, 1.0, su))
			if su >= 1.0:
				_streak_root.queue_free()
				_streak_root = null

		# Vành vảy băng bật nứt mạnh rồi vỡ tan ngay khi gấu vút khỏi khung.
		if is_instance_valid(_crust):
			var cu := clampf(_elapsed / 0.08, 0.0, 1.0)
			if _elapsed < 0.34:
				_crust.scale.y = lerpf(0.05, 1.25, 1.0 - pow(1.0 - cu, 3.0))
			else:
				var shrink := clampf((_elapsed - 0.34) / 0.14, 0.0, 1.0)
				_crust.scale = Vector3(2.05, maxf(1.25 * (1.0 - shrink), 0.02), 2.05)
				if shrink >= 1.0:
					_crust.queue_free()
					_crust = null

		# Decal rạn băng bật mở trong 0.07s và tan mờ tự nhiên trên bệ Ngai.
		if is_instance_valid(_decal):
			var du := clampf(_elapsed / 0.07, 0.0, 1.0)
			var dr := lerpf(1.2, 4.25, 1.0 - pow(1.0 - du, 3.0))
			_decal.scale = Vector3(dr, 1.0, dr)
			if _decal_mat != null:
				_decal_mat.set_shader_parameter(&"progress", clampf(_elapsed / DECAL_DURATION, 0.0, 1.0))

		if _elapsed >= DECAL_DURATION:
			queue_free()

	static func _spawn_upward_slipstream(parent: Node, world_pos: Vector3) -> void:
		var plume := CPUParticles3D.new()
		plume.name = &"JarlTakeoffSlipstream"
		plume.one_shot = true
		plume.explosiveness = 0.72
		plume.amount = 26
		plume.lifetime = 0.52
		var qm := QuadMesh.new()
		qm.size = Vector2(1.15, 1.15)
		plume.mesh = qm
		plume.material_override = JarlIntroLandingFx._dust_mat
		plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		plume.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
		plume.emission_ring_axis = Vector3.UP
		plume.emission_ring_height = 0.35
		plume.emission_ring_radius = 1.35
		plume.emission_ring_inner_radius = 0.25
		plume.direction = Vector3.UP
		plume.spread = 18.0
		plume.initial_velocity_min = 14.0
		plume.initial_velocity_max = 26.0
		plume.damping_min = 4.5
		plume.damping_max = 7.5
		plume.gravity = Vector3(0.0, -2.0, 0.0)
		plume.scale_amount_curve = JarlIntroLandingFx._dust_scale_curve
		plume.color_ramp = JarlIntroLandingFx._dust_color_ramp
		parent.add_child(plume)
		plume.global_position = world_pos
		plume.emitting = true
		plume.finished.connect(plume.queue_free, CONNECT_ONE_SHOT)
