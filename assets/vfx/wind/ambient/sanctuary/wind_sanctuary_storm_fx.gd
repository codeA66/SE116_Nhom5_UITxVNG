class_name WindSanctuaryStormFx
extends Node3D
## Điều phối các hiệu ứng leo thang vừa phải cho Phase 2 trước bão lớn (Tier 1):
## - Phát sáng & vươn dài 3 nhánh xoáy của WindSeal ở tâm sân đấu ra ngoài (4.5m -> 12.2m)
## - Mảnh vụn đá/bụi bay dày hơn bằng GPU MultiMesh (1 draw call)
## - Chớp sấm nhẹ phía xa trên vòm mây theo chu kỳ ngẫu nhiên 5.5 - 10.5s.

const SEAL_GLOW_SHADER := preload("res://assets/vfx/wind/ambient/sanctuary/shaders/sanctuary_seal_glow.gdshader")
const DEBRIS_SHADER := preload("res://assets/vfx/wind/ambient/sanctuary/shaders/sanctuary_debris.gdshader")
const MAX_DEBRIS: int = 48
const TIER1_DEBRIS_COUNT: int = 22
const DEBRIS_SEED: int = 409
const SEAL_U_MAX: float = 2.22
const SEAL_STEPS: int = 110

signal lightning_flashed

var _ambience: Node3D
var _storm_mat: ShaderMaterial
var _wind_seal: MeshInstance3D
var _cloud_break: DirectionalLight3D
var _cloud_fill: DirectionalLight3D
var _base_break_energy: float = 1.25
var _base_fill_energy: float = 0.40

var _seal_ext_mi: MeshInstance3D
var _seal_ext_mat: ShaderMaterial
var _seal_core_mat: StandardMaterial3D
var _debris_mmi: MultiMeshInstance3D
var _debris_mat: ShaderMaterial

var _tier_blend: float = 0.0
var _pulse_time: float = 0.0
var _lightning_interval_min: float = 2.0
var _lightning_interval_max: float = 4.2
var _lightning_cooldown: float = 1.5
var _lightning_age: float = -1.0
var _lightning_center := Vector2(0.5, 0.35)
var _current_flash: float = 0.0
var _rng := RandomNumberGenerator.new()


func setup(ambience: Node3D, storm_mat: ShaderMaterial) -> void:
	_ambience = ambience
	_storm_mat = storm_mat
	_rng.randomize()
	_resolve_scene_nodes()
	_build_seal_extension()
	_build_debris_multimesh()
	apply_tier_blend(0.0)


func apply_tier_blend(blend: float) -> void:
	_tier_blend = clampf(blend, 0.0, 1.0)
	if _seal_ext_mi != null:
		if _tier_blend <= 0.01:
			_seal_ext_mi.hide()
		else:
			_seal_ext_mi.show()
			# Làm sáng xoắn gốc trước rồi cho các đầu xoắn vươn dài mượt theo quỹ đạo Archimedes.
			var grow := smoothstep(0.12, 1.0, _tier_blend)
			var ease_g := 1.0 - pow(1.0 - grow, 1.65)
			_seal_ext_mat.set_shader_parameter(&"reveal_progress", ease_g)
			_seal_ext_mat.set_shader_parameter(&"glow_intensity", _tier_blend * 1.25)

	if is_instance_valid(_wind_seal):
		if _tier_blend <= 0.01:
			_wind_seal.material_overlay = null
		else:
			_wind_seal.material_overlay = _seal_core_mat
			_seal_core_mat.albedo_color = Color(0.45, 0.96, 1.0, clampf(_tier_blend * 0.35, 0.0, 0.38))

	if _debris_mmi != null and _debris_mmi.multimesh != null:
		var count := roundi(float(TIER1_DEBRIS_COUNT) * _tier_blend)
		_debris_mmi.multimesh.visible_instance_count = count
		_debris_mmi.visible = count > 0
		_debris_mat.set_shader_parameter(&"opacity", clampf(_tier_blend * 0.88, 0.0, 0.88))

	if _tier_blend <= 0.05:
		_clear_lightning()


func step_fx(delta: float, wind_dir: Vector3) -> void:
	if _tier_blend <= 0.01:
		return
	_pulse_time += delta
	if _debris_mat != null:
		var dir := wind_dir.normalized() if wind_dir.length_squared() > 0.0001 else Vector3.RIGHT
		_debris_mat.set_shader_parameter(&"wind_direction", dir)
	if is_instance_valid(_wind_seal) and _wind_seal.material_overlay != null:
		var pulse := 0.86 + 0.14 * sin(_pulse_time * 3.4)
		_seal_core_mat.albedo_color.a = clampf(_tier_blend * 0.35 * pulse, 0.0, 0.38)
	_step_lightning(delta)


func set_lightning_intervals(min_sec: float, max_sec: float) -> void:
	_lightning_interval_min = maxf(min_sec, 0.6)
	_lightning_interval_max = maxf(max_sec, _lightning_interval_min + 0.1)
	_lightning_cooldown = minf(_lightning_cooldown, _lightning_interval_max * 0.6)


func force_lightning_flash() -> void:
	_lightning_age = 0.0
	_lightning_center = Vector2(_rng.randf_range(0.18, 0.82), _rng.randf_range(0.18, 0.52))
	_update_lightning_visuals(0.78)
	lightning_flashed.emit()


func _resolve_scene_nodes() -> void:
	var root_node := _ambience.get_parent() if is_instance_valid(_ambience) else null
	if root_node == null:
		return
	var stage := root_node.get_node_or_null("Architecture/Stage")
	if stage != null:
		_wind_seal = stage.get_node_or_null("WindSeal") as MeshInstance3D
		if _wind_seal == null:
			_wind_seal = stage.find_child("WindSeal", true, false) as MeshInstance3D
	_cloud_break = root_node.get_node_or_null("Lighting/CloudBreak") as DirectionalLight3D
	_cloud_fill = root_node.get_node_or_null("Lighting/CloudFill") as DirectionalLight3D
	if _cloud_break != null:
		_base_break_energy = _cloud_break.light_energy
	if _cloud_fill != null:
		_base_fill_energy = _cloud_fill.light_energy


func _build_seal_extension() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dr := 5.800
	var da := -1.5 * PI
	for arm: int in 3:
		var theta_0 := deg_to_rad(float(arm) * 120.0)
		for i: int in SEAL_STEPS:
			var u0 := (float(i) / float(SEAL_STEPS)) * SEAL_U_MAX
			var u1 := (float(i + 1) / float(SEAL_STEPS)) * SEAL_U_MAX
			var r0 := 0.400 + dr * u0
			var r1 := 0.400 + dr * u1
			var a0 := theta_0 + da * u0
			var a1 := theta_0 + da * u1
			var c0 := Vector3(cos(a0) * r0, 0.0, sin(a0) * r0)
			var c1 := Vector3(cos(a1) * r1, 0.0, sin(a1) * r1)
			var t0 := Vector3(dr * cos(a0) - r0 * sin(a0) * da, 0.0, dr * sin(a0) + r0 * cos(a0) * da)
			var t1 := Vector3(dr * cos(a1) - r1 * sin(a1) * da, 0.0, dr * sin(a1) + r1 * cos(a1) * da)
			var n0 := Vector3(-t0.z, 0.0, t0.x).normalized()
			var n1 := Vector3(-t1.z, 0.0, t1.x).normalized()
			_add_centerline_quad(st, c0, n0, u0, c1, n1, u1)

	_seal_ext_mat = ShaderMaterial.new()
	_seal_ext_mat.shader = SEAL_GLOW_SHADER
	_seal_ext_mat.set_shader_parameter(&"u_max", SEAL_U_MAX)
	_seal_ext_mat.set_shader_parameter(&"reveal_progress", 0.0)
	_seal_ext_mat.set_shader_parameter(&"glow_intensity", 0.0)
	_seal_ext_mat.set_shader_parameter(&"energy_speed", 0.85)
	_seal_ext_mat.set_shader_parameter(&"energy_intensity", 1.15)
	_seal_ext_mi = MeshInstance3D.new()
	_seal_ext_mi.name = &"WindSealExtension"
	_seal_ext_mi.mesh = st.commit()
	_seal_ext_mi.material_override = _seal_ext_mat
	_seal_ext_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_seal_ext_mi.custom_aabb = AABB(Vector3(-15.0, -0.5, -15.0), Vector3(30.0, 1.0, 30.0))
	_seal_ext_mi.position = Vector3(0.0, 0.072, 0.0)
	_seal_ext_mi.hide()
	add_child(_seal_ext_mi)

	_seal_core_mat = StandardMaterial3D.new()
	_seal_core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_seal_core_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_seal_core_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_seal_core_mat.albedo_color = Color(0.45, 0.96, 1.0, 0.0)


func _add_centerline_quad(st: SurfaceTool, c0: Vector3, n0: Vector3, u0: float, c1: Vector3, n1: Vector3, u1: float) -> void:
	st.set_normal(n0)
	st.set_uv(Vector2(u0, 0.0))
	st.add_vertex(c0)
	st.set_normal(n1)
	st.set_uv(Vector2(u1, 0.0))
	st.add_vertex(c1)
	st.set_normal(n1)
	st.set_uv(Vector2(u1, 1.0))
	st.add_vertex(c1)

	st.set_normal(n0)
	st.set_uv(Vector2(u0, 0.0))
	st.add_vertex(c0)
	st.set_normal(n1)
	st.set_uv(Vector2(u1, 1.0))
	st.add_vertex(c1)
	st.set_normal(n0)
	st.set_uv(Vector2(u0, 1.0))
	st.add_vertex(c0)


func _build_debris_multimesh() -> void:
	_debris_mat = ShaderMaterial.new()
	_debris_mat.shader = DEBRIS_SHADER
	_debris_mat.set_shader_parameter(&"travel_speed", 13.5)
	_debris_mat.set_shader_parameter(&"coverage_radius", 16.5)
	_debris_mat.set_shader_parameter(&"height_min", 0.35)
	_debris_mat.set_shader_parameter(&"height_max", 3.8)
	_debris_mat.set_shader_parameter(&"debris_size", 0.16)
	_debris_mat.set_shader_parameter(&"opacity", 0.0)

	_debris_mmi = MultiMeshInstance3D.new()
	_debris_mmi.name = &"StormDebris"
	_debris_mmi.multimesh = WindVfxGeometry.build_multimesh(WindVfxGeometry.quad(), MAX_DEBRIS, DEBRIS_SEED)
	_debris_mmi.multimesh.visible_instance_count = 0
	_debris_mmi.material_override = _debris_mat
	_debris_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_debris_mmi.custom_aabb = AABB(Vector3(-18.5, -1.5, -18.5), Vector3(37.0, 9.0, 37.0))
	_debris_mmi.hide()
	add_child(_debris_mmi)


func _step_lightning(delta: float) -> void:
	if _tier_blend < 0.35:
		_clear_lightning()
		return
	if _lightning_age >= 0.0:
		_lightning_age += delta
		var flash := 0.0
		if _lightning_age < 0.09:
			flash = 0.78 * pow(maxf(1.0 - _lightning_age / 0.09, 0.0), 0.75)
		elif _lightning_age < 0.14:
			flash = 0.14
		elif _lightning_age < 0.26:
			flash = 0.58 * pow(maxf(1.0 - (_lightning_age - 0.14) / 0.12, 0.0), 1.1)
		elif _lightning_age < 0.38:
			flash = 0.22 * maxf(1.0 - (_lightning_age - 0.26) / 0.12, 0.0)
		else:
			_lightning_age = -1.0
			_lightning_cooldown = _rng.randf_range(_lightning_interval_min, _lightning_interval_max)
			_update_lightning_visuals(0.0)
			return
		_update_lightning_visuals(flash * _tier_blend)
	else:
		_lightning_cooldown -= delta
		if _lightning_cooldown <= 0.0:
			force_lightning_flash()


func _update_lightning_visuals(flash_amount: float) -> void:
	_current_flash = flash_amount
	if _storm_mat != null:
		_storm_mat.set_shader_parameter(&"lightning_flash", flash_amount)
		_storm_mat.set_shader_parameter(&"lightning_center", _lightning_center)
	if is_instance_valid(_cloud_break):
		_cloud_break.light_energy = _base_break_energy + flash_amount * 0.48
	if is_instance_valid(_cloud_fill):
		_cloud_fill.light_energy = _base_fill_energy + flash_amount * 0.38


func _clear_lightning() -> void:
	if _lightning_age >= 0.0 or _current_flash > 0.001:
		_lightning_age = -1.0
		_update_lightning_visuals(0.0)
