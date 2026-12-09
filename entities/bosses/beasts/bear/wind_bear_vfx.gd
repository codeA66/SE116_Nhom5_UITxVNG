class_name WindBearVfx
extends Node3D
## Quản lý shader bộ lông mây-thông, 4 trống gió Fujin, tràng hạt ngọc, dải lụa mây Hagoromo,
## bùa giấy Ofuda, xoáy gió cẳng tay và cột xoáy bão khi Vân Hùng Linh Thủ gầm!

const FUR_SHADER: Shader = preload("res://entities/bosses/beasts/bear/shaders/wind_bear_fur.gdshader")
const RIBBON_SHADER: Shader = preload("res://entities/bosses/beasts/_shared/shaders/wind_ribbon_flutter.gdshader")
const WAVE_SHADER: Shader = preload("res://entities/bosses/beasts/_shared/shaders/wind_wave.gdshader")
const DISSOLVE_SHADER: Shader = preload("res://entities/bosses/beasts/_shared/shaders/wind_dissolve.gdshader")

var _rig_meshes: Array[MeshInstance3D] = []
var _orig_materials: Dictionary[int, Material] = {}
var _fur_mat: ShaderMaterial
var _jade_mat: StandardMaterial3D
var _gold_mat: StandardMaterial3D
var _fujin_core_mat: StandardMaterial3D
var _halo_arc_mat: ShaderMaterial
var _sash_mat: ShaderMaterial
var _ofuda_mat: ShaderMaterial
var _claw_vortex_mat: ShaderMaterial

var _roar_vortex: MeshInstance3D
var _roar_vortex_mat: ShaderMaterial
var _dissolve_root: Node3D
var _dissolve_streaks: CPUParticles3D
var _dissolve_motes: CPUParticles3D
var _dissolve_mats: Array[ShaderMaterial] = []
var _dissolve_active: bool = false
var _dissolve_elapsed: float = 0.0
var _dissolve_duration: float = 1.4
var _roar_active: bool = false
var _fujin_level: float = 0.0
var _claw_level: float = 0.0
var _stunned: bool = false


func setup(rig_root: Node3D, model_root: Node3D) -> void:
	_prepare_rig_materials(rig_root)
	_build_roar_vortex(model_root)
	_build_dissolve_fx(model_root)
	reset_visuals()
	set_process(false)


func set_fujin_charge(level: float) -> void:
	_fujin_level = clampf(level, 0.0, 1.5)
	if _stunned:
		return
	if _fur_mat != null:
		_fur_mat.set_shader_parameter(&"spirit_boost", _fujin_level)
	if _jade_mat != null:
		_jade_mat.emission_energy_multiplier = lerpf(1.1, 3.6, _fujin_level)
	if _fujin_core_mat != null:
		_fujin_core_mat.emission_energy_multiplier = lerpf(2.0, 5.2, _fujin_level)
	if _halo_arc_mat != null:
		_halo_arc_mat.set_shader_parameter(&"emission_strength", lerpf(1.2, 3.4, _fujin_level))
		_halo_arc_mat.set_shader_parameter(&"flutter_speed", lerpf(3.2, 9.5, _fujin_level))
	if _sash_mat != null:
		_sash_mat.set_shader_parameter(&"flutter_amp", lerpf(0.09, 0.24, _fujin_level))
		_sash_mat.set_shader_parameter(&"flutter_speed", lerpf(3.4, 9.5, _fujin_level))
		_sash_mat.set_shader_parameter(&"emission_strength", lerpf(0.75, 2.2, _fujin_level))
	if _ofuda_mat != null:
		_ofuda_mat.set_shader_parameter(&"flutter_amp", lerpf(0.05, 0.16, _fujin_level))
		_ofuda_mat.set_shader_parameter(&"flutter_speed", lerpf(4.0, 11.0, _fujin_level))


func set_claw_charge(level: float) -> void:
	_claw_level = clampf(level, 0.0, 1.5)
	if _stunned:
		return
	if _fur_mat != null:
		_fur_mat.set_shader_parameter(&"claw_boost", _claw_level)
	if _claw_vortex_mat != null:
		_claw_vortex_mat.set_shader_parameter(&"emission_strength", lerpf(1.2, 3.8, _claw_level))
		_claw_vortex_mat.set_shader_parameter(&"flutter_amp", lerpf(0.03, 0.12, _claw_level))
		_claw_vortex_mat.set_shader_parameter(&"flutter_speed", lerpf(5.0, 14.0, _claw_level))


func set_roar_vortex_active(active: bool) -> void:
	_roar_active = active
	if _roar_vortex != null:
		_roar_vortex.visible = active
	_sync_process()


func set_stunned_visual(active: bool) -> void:
	_stunned = active
	if active:
		# Làm tối 4 trống gió Fujin và tràng hạt ngọc để báo hiệu rõ boss đang choáng suy yếu!
		if _jade_mat != null:
			_jade_mat.emission_energy_multiplier = 0.18
		if _fujin_core_mat != null:
			_fujin_core_mat.emission_energy_multiplier = 0.22
		if _halo_arc_mat != null:
			_halo_arc_mat.set_shader_parameter(&"emission_strength", 0.20)
		if _claw_vortex_mat != null:
			_claw_vortex_mat.set_shader_parameter(&"emission_strength", 0.25)
		if _fur_mat != null:
			_fur_mat.set_shader_parameter(&"spirit_boost", 0.0)
			_fur_mat.set_shader_parameter(&"claw_boost", 0.0)
	else:
		set_fujin_charge(_fujin_level)
		set_claw_charge(_claw_level)


func begin_corpse_dissolve(duration: float) -> void:
	_dissolve_active = true
	_dissolve_elapsed = 0.0
	_dissolve_duration = maxf(duration, 0.25)
	_dissolve_mats.clear()
	set_roar_vortex_active(false)

	for mi: MeshInstance3D in _rig_meshes:
		if not is_instance_valid(mi):
			continue
		var dmat := ShaderMaterial.new()
		dmat.shader = DISSOLVE_SHADER
		dmat.set_shader_parameter(&"dissolve_progress", 0.0)
		dmat.set_shader_parameter(&"edge_color", Color(0.24, 0.94, 0.86, 1.0))
		dmat.set_shader_parameter(&"core_color", Color(0.95, 1.0, 0.98, 1.0))
		dmat.set_shader_parameter(&"edge_width", 0.16)
		dmat.set_shader_parameter(&"edge_emission", 3.4)
		dmat.set_shader_parameter(&"use_vertex_color", false)
		dmat.set_shader_parameter(&"base_albedo", Color(0.76, 0.92, 0.92, 1.0))
		mi.material_override = dmat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_dissolve_mats.append(dmat)

	if _dissolve_streaks != null:
		_dissolve_streaks.restart()
		_dissolve_streaks.emitting = true
	if _dissolve_motes != null:
		_dissolve_motes.restart()
		_dissolve_motes.emitting = true
	_sync_process()


func reset_visuals() -> void:
	_fujin_level = 0.0
	_claw_level = 0.0
	_stunned = false
	_dissolve_active = false
	_dissolve_elapsed = 0.0
	_dissolve_mats.clear()
	for mi: MeshInstance3D in _rig_meshes:
		if not is_instance_valid(mi):
			continue
		var id := mi.get_instance_id()
		if _orig_materials.has(id):
			mi.material_override = _orig_materials[id]
		if mi.name == &"Body" or mi.name == &"Mesh" or mi.name == &"Bear_ShrineGold" or mi.name == &"Bear_JadeOrbs":
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if _dissolve_streaks != null:
		_dissolve_streaks.emitting = false
	if _dissolve_motes != null:
		_dissolve_motes.emitting = false
	set_roar_vortex_active(false)
	set_fujin_charge(0.0)
	set_claw_charge(0.0)
	_sync_process()


func _process(delta: float) -> void:
	if _roar_active and _roar_vortex != null:
		_roar_vortex.rotation.y += delta * 5.2
	if _dissolve_active:
		_dissolve_elapsed += delta
		var t := clampf(_dissolve_elapsed / _dissolve_duration, 0.0, 1.0)
		var smooth_t := smoothstep(0.0, 1.0, t)
		for dmat: ShaderMaterial in _dissolve_mats:
			dmat.set_shader_parameter(&"dissolve_progress", smooth_t)
		if t >= 1.0:
			_dissolve_active = false
			if _dissolve_streaks != null:
				_dissolve_streaks.emitting = false
			if _dissolve_motes != null:
				_dissolve_motes.emitting = false
			_sync_process()


func _sync_process() -> void:
	set_process(_roar_active or _dissolve_active)


func _prepare_rig_materials(rig_root: Node3D) -> void:
	if rig_root == null:
		return
	_rig_meshes.clear()
	_orig_materials.clear()
	for node: Node in rig_root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi == null:
			continue
		_rig_meshes.append(mi)
		var n := mi.name
		if n == &"Body" or n == &"Mesh":
			_fur_mat = ShaderMaterial.new()
			_fur_mat.shader = FUR_SHADER
			mi.material_override = _fur_mat
		elif n == &"Bear_JadeOrbs":
			_jade_mat = StandardMaterial3D.new()
			_jade_mat.albedo_color = Color(0.08, 0.62, 0.50)
			_jade_mat.roughness = 0.18
			_jade_mat.metallic = 0.08
			_jade_mat.emission_enabled = true
			_jade_mat.emission = Color(0.12, 0.92, 0.74)
			_jade_mat.emission_energy_multiplier = 1.1
			mi.material_override = _jade_mat
		elif n == &"Bear_ShrineGold":
			_gold_mat = StandardMaterial3D.new()
			_gold_mat.albedo_color = Color(0.88, 0.66, 0.22)
			_gold_mat.metallic = 0.88
			_gold_mat.roughness = 0.24
			mi.material_override = _gold_mat
		elif n == &"Bear_FujinCores":
			_fujin_core_mat = StandardMaterial3D.new()
			_fujin_core_mat.albedo_color = Color(0.24, 0.98, 0.90)
			_fujin_core_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			_fujin_core_mat.emission_enabled = true
			_fujin_core_mat.emission = Color(0.16, 0.98, 0.88)
			_fujin_core_mat.emission_energy_multiplier = 2.0
			mi.material_override = _fujin_core_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif n == &"Bear_FujinHaloArc":
			_halo_arc_mat = ShaderMaterial.new()
			_halo_arc_mat.shader = RIBBON_SHADER
			_halo_arc_mat.set_shader_parameter(&"base_color", Color(0.96, 0.90, 0.58))
			_halo_arc_mat.set_shader_parameter(&"glow_color", Color(0.20, 0.92, 0.80))
			_halo_arc_mat.set_shader_parameter(&"alpha_amount", 0.72)
			_halo_arc_mat.set_shader_parameter(&"flutter_amp", 0.025)
			_halo_arc_mat.set_shader_parameter(&"wave_origin_uv", 0.5)
			mi.material_override = _halo_arc_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif n == &"Bear_CelestialSash":
			_sash_mat = ShaderMaterial.new()
			_sash_mat.shader = RIBBON_SHADER
			_sash_mat.set_shader_parameter(&"base_color", Color(0.92, 0.99, 0.98))
			_sash_mat.set_shader_parameter(&"glow_color", Color(0.24, 0.94, 0.88))
			_sash_mat.set_shader_parameter(&"alpha_amount", 0.84)
			_sash_mat.set_shader_parameter(&"flutter_amp", 0.09)
			_sash_mat.set_shader_parameter(&"wave_origin_uv", 0.5)
			mi.material_override = _sash_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif n == &"Bear_OfudaPaper":
			_ofuda_mat = ShaderMaterial.new()
			_ofuda_mat.shader = RIBBON_SHADER
			_ofuda_mat.set_shader_parameter(&"base_color", Color(0.95, 0.91, 0.80))
			_ofuda_mat.set_shader_parameter(&"glow_color", Color(0.18, 0.88, 0.80))
			_ofuda_mat.set_shader_parameter(&"emission_strength", 0.22)
			_ofuda_mat.set_shader_parameter(&"alpha_amount", 0.96)
			_ofuda_mat.set_shader_parameter(&"flutter_amp", 0.05)
			_ofuda_mat.set_shader_parameter(&"wave_origin_uv", 0.0)
			mi.material_override = _ofuda_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif n == &"Bear_ClawVortices":
			_claw_vortex_mat = ShaderMaterial.new()
			_claw_vortex_mat.shader = RIBBON_SHADER
			_claw_vortex_mat.set_shader_parameter(&"base_color", Color(0.84, 1.0, 0.98))
			_claw_vortex_mat.set_shader_parameter(&"glow_color", Color(0.16, 0.96, 0.86))
			_claw_vortex_mat.set_shader_parameter(&"alpha_amount", 0.78)
			_claw_vortex_mat.set_shader_parameter(&"flutter_amp", 0.03)
			_claw_vortex_mat.set_shader_parameter(&"wave_origin_uv", 0.0)
			mi.material_override = _claw_vortex_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_orig_materials[mi.get_instance_id()] = mi.material_override


func _build_roar_vortex(model_root: Node3D) -> void:
	_roar_vortex_mat = ShaderMaterial.new()
	_roar_vortex_mat.shader = WAVE_SHADER
	_roar_vortex_mat.set_shader_parameter(&"color_primary", Color(0.14, 0.92, 0.82, 1.0))
	_roar_vortex_mat.set_shader_parameter(&"color_core", Color(0.98, 0.90, 0.56, 1.0))
	_roar_vortex_mat.set_shader_parameter(&"scroll_speed", 4.8)
	_roar_vortex_mat.set_shader_parameter(&"glow_energy", 1.75)

	var cyl := CylinderMesh.new()
	cyl.top_radius = 3.25
	cyl.bottom_radius = 1.95
	cyl.height = 4.2
	cyl.radial_segments = 24
	cyl.cap_top = false
	cyl.cap_bottom = false

	_roar_vortex = MeshInstance3D.new()
	_roar_vortex.name = &"FujinRoarVortex"
	_roar_vortex.mesh = cyl
	_roar_vortex.material_override = _roar_vortex_mat
	_roar_vortex.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_roar_vortex.position = Vector3(0.0, 2.2, 0.0)
	_roar_vortex.hide()
	model_root.add_child(_roar_vortex)


func _build_dissolve_fx(model_root: Node3D) -> void:
	_dissolve_root = Node3D.new()
	_dissolve_root.name = &"BearCorpseDissolveFx"
	model_root.add_child(_dissolve_root)

	_dissolve_streaks = CPUParticles3D.new()
	_dissolve_streaks.name = &"SkyLightStreaks"
	_dissolve_streaks.position = Vector3(0.0, 1.0, 0.0)
	_dissolve_streaks.local_coords = false
	_dissolve_streaks.emitting = false
	_dissolve_streaks.amount = 38
	_dissolve_streaks.lifetime = 1.25
	_dissolve_streaks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_dissolve_streaks.emission_box_extents = Vector3(1.6, 0.65, 2.2)
	_dissolve_streaks.direction = Vector3.UP
	_dissolve_streaks.spread = 6.0
	_dissolve_streaks.gravity = Vector3(0.0, 3.2, 0.0)
	_dissolve_streaks.initial_velocity_min = 5.2
	_dissolve_streaks.initial_velocity_max = 10.5
	var beam_mesh := BoxMesh.new()
	beam_mesh.size = Vector3(0.08, 1.65, 0.08)
	var beam_mat := StandardMaterial3D.new()
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.vertex_color_use_as_albedo = true
	beam_mat.albedo_color = Color(0.88, 1.0, 0.98, 1.0)
	beam_mesh.material = beam_mat
	_dissolve_streaks.mesh = beam_mesh
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.16, 0.62, 1.0])
	grad.colors = PackedColorArray([
		Color(0.24, 0.94, 0.86, 0.0),
		Color(0.95, 1.0, 0.98, 0.98),
		Color(0.20, 0.92, 0.84, 0.80),
		Color(0.85, 1.0, 0.98, 0.0),
	])
	_dissolve_streaks.color_ramp = grad
	_dissolve_streaks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dissolve_root.add_child(_dissolve_streaks)

	_dissolve_motes = CPUParticles3D.new()
	_dissolve_motes.name = &"SkyLightMotes"
	_dissolve_motes.position = Vector3(0.0, 0.9, 0.0)
	_dissolve_motes.local_coords = false
	_dissolve_motes.emitting = false
	_dissolve_motes.amount = 28
	_dissolve_motes.lifetime = 1.4
	_dissolve_motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_dissolve_motes.emission_box_extents = Vector3(1.7, 0.7, 2.3)
	_dissolve_motes.direction = Vector3.UP
	_dissolve_motes.spread = 15.0
	_dissolve_motes.gravity = Vector3(0.0, 2.2, 0.0)
	_dissolve_motes.initial_velocity_min = 3.0
	_dissolve_motes.initial_velocity_max = 6.8
	var mote_mesh := SphereMesh.new()
	mote_mesh.radius = 0.11
	mote_mesh.height = 0.22
	mote_mesh.radial_segments = 6
	mote_mesh.rings = 3
	mote_mesh.material = beam_mat
	_dissolve_motes.mesh = mote_mesh
	_dissolve_motes.color_ramp = grad
	_dissolve_motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dissolve_root.add_child(_dissolve_motes)
