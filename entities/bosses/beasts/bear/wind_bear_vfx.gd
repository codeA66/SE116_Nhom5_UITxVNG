class_name WindBearVfx
extends Node3D
## Quản lý shader bộ lông mây-thông, 4 trống gió Fujin, tràng hạt ngọc, dải lụa mây Hagoromo,
## bùa giấy Ofuda, xoáy gió cẳng tay và cột xoáy bão khi Vân Hùng Linh Thủ gầm!

const FUR_SHADER: Shader = preload("res://entities/bosses/beasts/bear/shaders/wind_bear_fur.gdshader")
const RIBBON_SHADER: Shader = preload("res://entities/bosses/beasts/_shared/shaders/wind_ribbon_flutter.gdshader")
const WAVE_SHADER: Shader = preload("res://entities/bosses/beasts/_shared/shaders/wind_wave.gdshader")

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
var _roar_active: bool = false
var _fujin_level: float = 0.0
var _claw_level: float = 0.0
var _stunned: bool = false


func setup(rig_root: Node3D, model_root: Node3D) -> void:
	_prepare_rig_materials(rig_root)
	_build_roar_vortex(model_root)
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
	set_process(_roar_active)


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


func reset_visuals() -> void:
	_fujin_level = 0.0
	_claw_level = 0.0
	_stunned = false
	set_roar_vortex_active(false)
	set_fujin_charge(0.0)
	set_claw_charge(0.0)


func _process(delta: float) -> void:
	if _roar_active and _roar_vortex != null:
		_roar_vortex.rotation.y += delta * 5.2


func _prepare_rig_materials(rig_root: Node3D) -> void:
	if rig_root == null:
		return
	for node: Node in rig_root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi == null:
			continue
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
