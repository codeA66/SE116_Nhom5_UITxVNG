class_name WindRhinoVfx
extends Node3D
## Quản lý toàn bộ vật liệu và hiệu ứng gió cho Phong Tê Cổ Đại:
## - Sừng pha lê, tua-bin vai, móng phát sáng và dải cờ gió phấp phới
## - Mũi khoan lốc gió 3 lớp ở đầu sừng hướng chuẩn về phía trước (+Z)
## - Trail gió động nhiều tầng phía sau khi húc (3 dải ribbon liên tục + phản lực 2 lớp + vệt khí động)
## - Hiệu ứng tan biến xác từ từ kèm các tia sáng xanh-trắng bay thẳng lên trời.

const RIBBON_SHADER: Shader = preload("res://entities/bosses/beasts/_shared/shaders/wind_ribbon_flutter.gdshader")
const WAVE_SHADER: Shader = preload("res://entities/bosses/beasts/_shared/shaders/wind_wave.gdshader")
const DRILL_SHADER: Shader = preload("res://entities/bosses/beasts/_shared/shaders/wind_drill.gdshader")
const DISSOLVE_SHADER: Shader = preload("res://entities/bosses/beasts/_shared/shaders/wind_dissolve.gdshader")

const TRAIL_SAMPLE_INTERVAL: float = 0.022
const TRAIL_MAX_AGE: float = 0.48
const TRAIL_MAX_POINTS: int = 28


class RibbonTrack:
	var mesh_instance: MeshInstance3D
	var mesh: ImmediateMesh
	var material: ShaderMaterial
	var local_offset: Vector3
	var half_width: float
	var use_up_axis: bool
	var points: Array[Dictionary] = []


var _rig_root: Node3D
var _model_root: Node3D
var _rig_meshes: Array[MeshInstance3D] = []
var _orig_materials: Dictionary[int, Material] = {}

var _horn_mat: StandardMaterial3D
var _visor_glow_mat: StandardMaterial3D
var _rotor_mat: StandardMaterial3D
var _hoof_glow_mat: StandardMaterial3D
var _pennant_mat: ShaderMaterial
var _helix_mat: ShaderMaterial

var _drill_inner_mat: ShaderMaterial
var _drill_outer_mat: ShaderMaterial
var _jet_core_mat: ShaderMaterial
var _jet_shell_mat: ShaderMaterial
var _streak_mat: StandardMaterial3D
var _dust_mat: StandardMaterial3D
var _dissolve_edge_color: Color = Color(0.56, 0.97, 1.0, 1.0)
var _dissolve_core_color: Color = Color(0.97, 1.0, 1.0, 1.0)

var _charge_root: Node3D
var _drill_pivot: Node3D
var _drill_inner: MeshInstance3D
var _drill_outer: MeshInstance3D
var _drill_rings: Array[MeshInstance3D] = []
var _drill_ring_mats: Array[ShaderMaterial] = []
var _jet_nodes: Array[MeshInstance3D] = []

var _trail_world_root: Node3D
var _ribbons: Array[RibbonTrack] = []
var _charge_particles: CPUParticles3D
var _charge_dust_particles: CPUParticles3D
var _trail_sample_accum: float = 0.0

var _dissolve_root: Node3D
var _dissolve_streaks: CPUParticles3D
var _dissolve_motes: CPUParticles3D
var _dissolve_mats: Array[ShaderMaterial] = []
var _dissolve_active: bool = false
var _dissolve_elapsed: float = 0.0
var _dissolve_duration: float = 1.6

var _charge_active: bool = false
var _intensity: float = 0.0
var _spin_time: float = 0.0


func setup(rig_root: Node3D, model_root: Node3D) -> void:
	_rig_root = rig_root
	_model_root = model_root
	_prepare_rig_materials(rig_root)
	_build_charge_meshes(model_root)
	_build_dynamic_trail(model_root)
	_build_dissolve_fx(model_root)
	set_charge_intensity(0.0)
	set_charge_vfx_active(false)
	set_process(false)


func _exit_tree() -> void:
	if is_instance_valid(_trail_world_root):
		_trail_world_root.queue_free()


func set_charge_intensity(level: float) -> void:
	_intensity = clampf(level, 0.0, 1.5)
	if _dissolve_active:
		return
	if _horn_mat != null:
		_horn_mat.emission_energy_multiplier = lerpf(1.15, 4.2, _intensity)
	if _visor_glow_mat != null:
		_visor_glow_mat.emission_energy_multiplier = lerpf(1.85, 5.6, _intensity)
	if _rotor_mat != null:
		_rotor_mat.emission_energy_multiplier = lerpf(1.6, 5.4, _intensity)
	if _hoof_glow_mat != null:
		_hoof_glow_mat.emission_energy_multiplier = lerpf(1.3, 4.0, _intensity)
	if _pennant_mat != null:
		_pennant_mat.set_shader_parameter(&"flutter_amp", lerpf(0.06, 0.21, _intensity))
		_pennant_mat.set_shader_parameter(&"flutter_speed", lerpf(4.2, 12.5, _intensity))
		_pennant_mat.set_shader_parameter(&"emission_strength", lerpf(0.75, 2.35, _intensity))
	if _helix_mat != null:
		_helix_mat.set_shader_parameter(&"flutter_amp", lerpf(0.03, 0.12, _intensity))
		_helix_mat.set_shader_parameter(&"flutter_speed", lerpf(5.5, 15.0, _intensity))
		_helix_mat.set_shader_parameter(&"emission_strength", lerpf(0.95, 2.9, _intensity))


func set_charge_vfx_active(active: bool) -> void:
	var was_active := _charge_active
	_charge_active = active
	if _charge_root != null:
		_charge_root.visible = active
	if _charge_particles != null:
		_charge_particles.emitting = active
	if _charge_dust_particles != null:
		_charge_dust_particles.emitting = active
	if active and not was_active:
		_trail_sample_accum = TRAIL_SAMPLE_INTERVAL
		_append_trail_samples()
	_sync_process()


func set_stunned_visual(active: bool) -> void:
	if _dissolve_active:
		return
	if active:
		if _horn_mat != null:
			_horn_mat.emission_energy_multiplier = 0.28
		if _visor_glow_mat != null:
			_visor_glow_mat.emission_energy_multiplier = 0.22
		if _rotor_mat != null:
			_rotor_mat.emission_energy_multiplier = 0.25
		if _hoof_glow_mat != null:
			_hoof_glow_mat.emission_energy_multiplier = 0.25
	else:
		set_charge_intensity(_intensity)


func set_phase_palette(primary: Color, core: Color, body_glow: Color,
		pennant_base: Color, pennant_glow: Color) -> void:
	_dissolve_edge_color = primary
	_dissolve_core_color = core
	if _horn_mat != null:
		_horn_mat.albedo_color = body_glow.lerp(Color(0.08, 0.14, 0.16), 0.12)
		_horn_mat.emission = body_glow
	if _visor_glow_mat != null:
		_visor_glow_mat.albedo_color = body_glow
		_visor_glow_mat.emission = body_glow
	if _rotor_mat != null:
		_rotor_mat.albedo_color = body_glow
		_rotor_mat.emission = body_glow
	if _hoof_glow_mat != null:
		_hoof_glow_mat.albedo_color = body_glow
		_hoof_glow_mat.emission = body_glow
	if _pennant_mat != null:
		_pennant_mat.set_shader_parameter(&"base_color", pennant_base)
		_pennant_mat.set_shader_parameter(&"glow_color", pennant_glow)
	if _helix_mat != null:
		_helix_mat.set_shader_parameter(&"base_color", core.lerp(pennant_base, 0.4))
		_helix_mat.set_shader_parameter(&"glow_color", body_glow)

	if _drill_inner_mat != null:
		_drill_inner_mat.set_shader_parameter(&"color_primary", primary)
		_drill_inner_mat.set_shader_parameter(&"color_core", core)
	if _drill_outer_mat != null:
		_drill_outer_mat.set_shader_parameter(&"color_primary", primary.darkened(0.18))
		_drill_outer_mat.set_shader_parameter(&"color_core", core.lerp(primary, 0.25))
	for rmat: ShaderMaterial in _drill_ring_mats:
		rmat.set_shader_parameter(&"color_primary", primary.lightened(0.1))
		rmat.set_shader_parameter(&"color_core", core)
	if _jet_core_mat != null:
		_jet_core_mat.set_shader_parameter(&"color_primary", primary.lightened(0.22))
		_jet_core_mat.set_shader_parameter(&"color_core", core)
	if _jet_shell_mat != null:
		_jet_shell_mat.set_shader_parameter(&"color_primary", primary.darkened(0.14))
		_jet_shell_mat.set_shader_parameter(&"color_core", core.lerp(primary, 0.22))
	for track: RibbonTrack in _ribbons:
		if track.material != null:
			track.material.set_shader_parameter(&"color_primary", primary)
			track.material.set_shader_parameter(&"color_core", core)
	if _streak_mat != null:
		_streak_mat.albedo_color = Color(core.r, core.g, core.b, 0.92)
	if _charge_particles != null:
		_charge_particles.color_ramp = _make_fade_gradient(
			Color(core.r, core.g, core.b, 0.95),
			Color(primary.r, primary.g, primary.b, 0.0)
		)
	if _dust_mat != null:
		_dust_mat.albedo_color = Color(pennant_base.r, pennant_base.g, pennant_base.b, 0.58)
	if _charge_dust_particles != null:
		_charge_dust_particles.color_ramp = _make_fade_gradient(
			Color(pennant_base.r, pennant_base.g, pennant_base.b, 0.65),
			Color(primary.r, primary.g, primary.b, 0.0)
		)
	if _dissolve_streaks != null:
		_dissolve_streaks.color_ramp = _make_sky_streak_gradient_colors(primary, core)
	if _dissolve_motes != null:
		_dissolve_motes.color_ramp = _make_sky_streak_gradient_colors(primary, core)


func reset_default_palette() -> void:
	set_phase_palette(
		Color(0.14, 0.94, 0.96, 1.0),
		Color(0.96, 1.0, 1.0, 1.0),
		Color(0.16, 0.96, 0.94, 1.0),
		Color(0.84, 0.99, 0.98, 1.0),
		Color(0.18, 0.92, 0.90, 1.0)
	)


func begin_corpse_dissolve(duration: float) -> void:
	set_charge_vfx_active(false)
	_dissolve_active = true
	_dissolve_elapsed = 0.0
	_dissolve_duration = maxf(duration, 0.25)
	_dissolve_mats.clear()

	for mi: MeshInstance3D in _rig_meshes:
		if not is_instance_valid(mi):
			continue
		var n := mi.name
		if n == &"Rhino_WindPennants" or n == &"Rhino_HornHelix":
			continue
		var dmat := ShaderMaterial.new()
		dmat.shader = DISSOLVE_SHADER
		dmat.set_shader_parameter(&"dissolve_progress", 0.0)
		dmat.set_shader_parameter(&"edge_color", _dissolve_edge_color)
		dmat.set_shader_parameter(&"core_color", _dissolve_core_color)
		dmat.set_shader_parameter(&"edge_width", 0.16)
		dmat.set_shader_parameter(&"edge_emission", 3.6)
		var use_vcol := (n == &"Rhino" or n.begins_with("Mesh"))
		dmat.set_shader_parameter(&"use_vertex_color", use_vcol)
		if not use_vcol:
			dmat.set_shader_parameter(&"base_albedo", Color(0.16, 0.90, 0.92, 1.0))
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
	_intensity = 0.0
	_dissolve_active = false
	_dissolve_elapsed = 0.0
	_dissolve_mats.clear()
	set_charge_vfx_active(false)
	_clear_trails()
	if _dissolve_streaks != null:
		_dissolve_streaks.emitting = false
	if _dissolve_motes != null:
		_dissolve_motes.emitting = false
	for mi: MeshInstance3D in _rig_meshes:
		if not is_instance_valid(mi):
			continue
		var id := mi.get_instance_id()
		if _orig_materials.has(id):
			mi.material_override = _orig_materials[id]
		var n := mi.name
		if n != &"Rhino_WindPennants" and n != &"Rhino_HornHelix":
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mi.visible = true
	if _pennant_mat != null:
		_pennant_mat.set_shader_parameter(&"alpha_amount", 0.86)
	if _helix_mat != null:
		_helix_mat.set_shader_parameter(&"alpha_amount", 0.78)
	set_charge_intensity(0.0)
	reset_default_palette()
	_sync_process()


func _process(delta: float) -> void:
	_spin_time += delta
	if _charge_active:
		_update_drill_and_jets(delta)
		_trail_sample_accum += delta
		if _trail_sample_accum >= TRAIL_SAMPLE_INTERVAL:
			_trail_sample_accum = 0.0
			_append_trail_samples()

	var has_trail := _update_trails(delta)

	if _dissolve_active:
		_dissolve_elapsed += delta
		var t := clampf(_dissolve_elapsed / _dissolve_duration, 0.0, 1.0)
		for dmat: ShaderMaterial in _dissolve_mats:
			dmat.set_shader_parameter(&"dissolve_progress", t)
		var ribbon_fade := 1.0 - smoothstep(0.0, 0.55, t)
		if _pennant_mat != null:
			_pennant_mat.set_shader_parameter(&"alpha_amount", 0.86 * ribbon_fade)
		if _helix_mat != null:
			_helix_mat.set_shader_parameter(&"alpha_amount", 0.78 * ribbon_fade)
		if t >= 0.72:
			if _dissolve_streaks != null:
				_dissolve_streaks.emitting = false
			if _dissolve_motes != null:
				_dissolve_motes.emitting = false
		if t >= 1.0:
			for mi: MeshInstance3D in _rig_meshes:
				if is_instance_valid(mi):
					mi.visible = false

	if not _charge_active and not has_trail and not _dissolve_active:
		set_process(false)


func _sync_process() -> void:
	set_process(_charge_active or _has_live_trail_points() or _dissolve_active)


func _update_drill_and_jets(delta: float) -> void:
	if _drill_inner != null:
		_drill_inner.rotation.y += delta * 13.5
		var p_in := 0.94 + 0.09 * sin(_spin_time * 26.0)
		_drill_inner.scale = Vector3(p_in, 1.0, p_in)
	if _drill_outer != null:
		_drill_outer.rotation.y -= delta * 7.8
		var p_out := 0.95 + 0.08 * cos(_spin_time * 19.0)
		_drill_outer.scale = Vector3(p_out, 1.0, p_out)

	# 3 vòng áp suất Mach trượt liên tục từ mũi sừng (+Y của pivot -> +Z thế giới) về phía sau vai (-Y của pivot).
	var ring_count := _drill_rings.size()
	for i: int in ring_count:
		var phase := fmod(_spin_time * 2.55 + float(i) / float(ring_count), 1.0)
		var ring := _drill_rings[i]
		ring.position.y = lerpf(1.38, -1.62, phase)
		var radius_scale := lerpf(0.24, 1.78, phase)
		ring.scale = Vector3(radius_scale, 1.0, radius_scale)
		ring.rotation.y += delta * (9.0 if i % 2 == 0 else -7.5)
		var fade := sin(phase * PI)
		_drill_ring_mats[i].set_shader_parameter(&"fade", fade * 0.88)

	var jet_pulse := 0.88 + 0.19 * sin(_spin_time * 30.0)
	for j_idx: int in _jet_nodes.size():
		var j := _jet_nodes[j_idx]
		j.rotation.y += delta * (11.0 if j_idx % 2 == 0 else -9.5)
		j.scale = Vector3(1.0, jet_pulse, 1.0)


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
		if n == &"Rhino" or n.begins_with("Mesh"):
			var hide_mat := StandardMaterial3D.new()
			hide_mat.vertex_color_use_as_albedo = true
			hide_mat.vertex_color_is_srgb = false
			hide_mat.roughness = 0.44
			hide_mat.metallic = 0.16
			hide_mat.rim_enabled = true
			hide_mat.rim = 0.35
			hide_mat.rim_tint = 0.75
			mi.material_override = hide_mat
		elif n == &"Rhino_TempestHorn":
			_horn_mat = _make_glow_mat(Color(0.10, 0.86, 0.88), Color(0.16, 0.96, 0.94), 1.35, 0.14, 0.12)
			mi.material_override = _horn_mat
		elif n == &"Rhino_VisorGlow":
			_visor_glow_mat = _make_glow_mat(Color(0.14, 0.96, 0.94), Color(0.18, 0.99, 0.97), 2.1, 0.14, 0.08)
			mi.material_override = _visor_glow_mat
		elif n == &"Rhino_TurbineRotors":
			_rotor_mat = _make_glow_mat(Color(0.14, 0.96, 0.94), Color(0.14, 0.98, 0.94), 1.8, 0.18, 0.05)
			mi.material_override = _rotor_mat
		elif n == &"Rhino_HoofGlow":
			_hoof_glow_mat = _make_glow_mat(Color(0.14, 0.95, 0.92), Color(0.14, 0.96, 0.92), 1.45, 0.20, 0.05)
			mi.material_override = _hoof_glow_mat
		elif n == &"Rhino_WindPennants":
			_pennant_mat = ShaderMaterial.new()
			_pennant_mat.shader = RIBBON_SHADER
			_pennant_mat.set_shader_parameter(&"base_color", Color(0.84, 0.99, 0.98))
			_pennant_mat.set_shader_parameter(&"glow_color", Color(0.18, 0.92, 0.90))
			_pennant_mat.set_shader_parameter(&"alpha_amount", 0.86)
			_pennant_mat.set_shader_parameter(&"wave_origin_uv", 0.0)
			mi.material_override = _pennant_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif n == &"Rhino_HornHelix":
			_helix_mat = ShaderMaterial.new()
			_helix_mat.shader = RIBBON_SHADER
			_helix_mat.set_shader_parameter(&"base_color", Color(0.75, 1.0, 0.98))
			_helix_mat.set_shader_parameter(&"glow_color", Color(0.14, 0.96, 0.94))
			_helix_mat.set_shader_parameter(&"alpha_amount", 0.78)
			_helix_mat.set_shader_parameter(&"wave_origin_uv", 0.0)
			mi.material_override = _helix_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_orig_materials[mi.get_instance_id()] = mi.material_override


func _make_glow_mat(albedo: Color, emission: Color, energy: float, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = rough
	m.metallic = metal
	m.emission_enabled = true
	m.emission = emission
	m.emission_energy_multiplier = energy
	return m


func _build_charge_meshes(model_root: Node3D) -> void:
	_charge_root = Node3D.new()
	_charge_root.name = &"RhinoChargeVfx"
	model_root.add_child(_charge_root)

	# Pivot xoay +90° trục X để trục +Y của CylinderMesh (top_radius nhỏ) hướng thẳng về +Z (mũi sừng lao tới)!
	_drill_pivot = Node3D.new()
	_drill_pivot.name = &"WindDrillPivot"
	_drill_pivot.position = Vector3(0.0, 1.66, 2.48)
	_drill_pivot.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_charge_root.add_child(_drill_pivot)

	# Layer 1: Lõi mũi khoan xoắn ốc cao tốc sát mũi sừng
	_drill_inner_mat = ShaderMaterial.new()
	_drill_inner_mat.shader = DRILL_SHADER
	_drill_inner_mat.set_shader_parameter(&"color_primary", Color(0.14, 0.94, 0.96, 1.0))
	_drill_inner_mat.set_shader_parameter(&"color_core", Color(0.96, 1.0, 1.0, 1.0))
	_drill_inner_mat.set_shader_parameter(&"spiral_turns", 4.6)
	_drill_inner_mat.set_shader_parameter(&"scroll_speed", 11.5)
	_drill_inner_mat.set_shader_parameter(&"glow_energy", 2.35)
	_drill_inner_mat.set_shader_parameter(&"alpha_scale", 0.96)

	var inner_cone := CylinderMesh.new()
	inner_cone.top_radius = 0.05
	inner_cone.bottom_radius = 1.08
	inner_cone.height = 3.10
	inner_cone.radial_segments = 24
	inner_cone.rings = 4
	inner_cone.cap_top = false
	inner_cone.cap_bottom = false

	_drill_inner = MeshInstance3D.new()
	_drill_inner.mesh = inner_cone
	_drill_inner.material_override = _drill_inner_mat
	_drill_inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_drill_inner.position = Vector3(0.0, 0.15, 0.0)
	_drill_pivot.add_child(_drill_inner)

	# Layer 2: Vỏ lốc áp suất rộng hơn bao ôm đầu & vai, xoay ngược chiều tạo chiều sâu 3D
	_drill_outer_mat = ShaderMaterial.new()
	_drill_outer_mat.shader = DRILL_SHADER
	_drill_outer_mat.set_shader_parameter(&"color_primary", Color(0.08, 0.80, 0.94, 1.0))
	_drill_outer_mat.set_shader_parameter(&"color_core", Color(0.76, 0.99, 1.0, 1.0))
	_drill_outer_mat.set_shader_parameter(&"spiral_turns", -3.2)
	_drill_outer_mat.set_shader_parameter(&"scroll_speed", 8.2)
	_drill_outer_mat.set_shader_parameter(&"glow_energy", 1.65)
	_drill_outer_mat.set_shader_parameter(&"alpha_scale", 0.72)

	var outer_cone := CylinderMesh.new()
	outer_cone.top_radius = 0.22
	outer_cone.bottom_radius = 1.88
	outer_cone.height = 3.55
	outer_cone.radial_segments = 24
	outer_cone.rings = 4
	outer_cone.cap_top = false
	outer_cone.cap_bottom = false

	_drill_outer = MeshInstance3D.new()
	_drill_outer.mesh = outer_cone
	_drill_outer.material_override = _drill_outer_mat
	_drill_outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_drill_outer.position = Vector3(0.0, -0.22, 0.0)
	_drill_pivot.add_child(_drill_outer)

	# Layer 3: 3 vòng áp suất Mach trượt liên tục từ mũi khoan về phía vai
	var torus := TorusMesh.new()
	torus.inner_radius = 0.88
	torus.outer_radius = 1.0
	torus.rings = 20
	torus.ring_segments = 6

	_drill_rings.clear()
	_drill_ring_mats.clear()
	for i: int in 3:
		var rmat := ShaderMaterial.new()
		rmat.shader = WAVE_SHADER
		rmat.set_shader_parameter(&"color_primary", Color(0.24, 0.96, 0.98, 1.0))
		rmat.set_shader_parameter(&"color_core", Color(0.95, 1.0, 1.0, 1.0))
		rmat.set_shader_parameter(&"scroll_speed", 7.5)
		rmat.set_shader_parameter(&"glow_energy", 2.0)
		rmat.set_shader_parameter(&"fade", 0.0)

		var ring := MeshInstance3D.new()
		ring.mesh = torus
		ring.material_override = rmat
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_drill_pivot.add_child(ring)
		_drill_rings.append(ring)
		_drill_ring_mats.append(rmat)

	# 2 luồng phản lực tua-bin vai nâng cấp 2 lớp (lõi sáng + vỏ xoáy ngoài)
	_jet_core_mat = ShaderMaterial.new()
	_jet_core_mat.shader = DRILL_SHADER
	_jet_core_mat.set_shader_parameter(&"color_primary", Color(0.45, 0.98, 1.0, 1.0))
	_jet_core_mat.set_shader_parameter(&"color_core", Color(0.98, 1.0, 1.0, 1.0))
	_jet_core_mat.set_shader_parameter(&"spiral_turns", 3.5)
	_jet_core_mat.set_shader_parameter(&"scroll_speed", 13.0)
	_jet_core_mat.set_shader_parameter(&"glow_energy", 2.4)
	_jet_core_mat.set_shader_parameter(&"alpha_scale", 0.92)

	_jet_shell_mat = ShaderMaterial.new()
	_jet_shell_mat.shader = DRILL_SHADER
	_jet_shell_mat.set_shader_parameter(&"color_primary", Color(0.08, 0.84, 0.96, 1.0))
	_jet_shell_mat.set_shader_parameter(&"color_core", Color(0.75, 0.98, 1.0, 1.0))
	_jet_shell_mat.set_shader_parameter(&"spiral_turns", -2.8)
	_jet_shell_mat.set_shader_parameter(&"scroll_speed", 10.0)
	_jet_shell_mat.set_shader_parameter(&"glow_energy", 1.7)
	_jet_shell_mat.set_shader_parameter(&"alpha_scale", 0.68)

	# Rotation +90° X -> +Y (top_radius) quay về +Z (miệng ống xả), -Y (bottom_radius) thu nhỏ nhọn về -Z (đuôi lửa)
	var jet_core_mesh := CylinderMesh.new()
	jet_core_mesh.top_radius = 0.20
	jet_core_mesh.bottom_radius = 0.02
	jet_core_mesh.height = 2.6
	jet_core_mesh.radial_segments = 12
	jet_core_mesh.cap_top = false
	jet_core_mesh.cap_bottom = false

	var jet_shell_mesh := CylinderMesh.new()
	jet_shell_mesh.top_radius = 0.42
	jet_shell_mesh.bottom_radius = 0.05
	jet_shell_mesh.height = 3.4
	jet_shell_mesh.radial_segments = 14
	jet_shell_mesh.cap_top = false
	jet_shell_mesh.cap_bottom = false

	_jet_nodes.clear()
	for side_x: float in [1.06, -1.06]:
		var pivot := Node3D.new()
		pivot.position = Vector3(side_x, 2.34, -1.85)
		pivot.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		_charge_root.add_child(pivot)

		var core := MeshInstance3D.new()
		core.mesh = jet_core_mesh
		core.material_override = _jet_core_mat
		core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		core.position = Vector3(0.0, 0.25, 0.0)
		pivot.add_child(core)
		_jet_nodes.append(core)

		var shell := MeshInstance3D.new()
		shell.mesh = jet_shell_mesh
		shell.material_override = _jet_shell_mat
		shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(shell)
		_jet_nodes.append(shell)


func _build_dynamic_trail(model_root: Node3D) -> void:
	_trail_world_root = Node3D.new()
	_trail_world_root.name = &"RhinoWorldTrail"
	_trail_world_root.top_level = true
	add_child(_trail_world_root)
	_trail_world_root.global_transform = Transform3D.IDENTITY

	_ribbons.clear()
	# 3 dải lụa gió động: 2 luồng tua-bin vai + 1 dải xé khí rộng sát sàn sau đuôi
	_add_ribbon_track(Vector3(1.06, 2.28, -1.55), 0.46, true, Color(0.16, 0.92, 0.98, 1.0), Color(0.95, 1.0, 1.0, 1.0), 1.95)
	_add_ribbon_track(Vector3(-1.06, 2.28, -1.55), 0.46, true, Color(0.16, 0.92, 0.98, 1.0), Color(0.95, 1.0, 1.0, 1.0), 1.95)
	_add_ribbon_track(Vector3(0.0, 0.16, -1.65), 1.38, false, Color(0.10, 0.86, 0.92, 1.0), Color(0.86, 1.0, 0.99, 1.0), 1.55)

	# Lớp vệt gió sắc bay vút ngang thân khi đang húc (CPUParticles3D tương thích OpenGL & Vulkan)
	_charge_particles = CPUParticles3D.new()
	_charge_particles.name = &"ChargeWindStreaks"
	_charge_particles.position = Vector3(0.0, 1.05, -0.6)
	_charge_particles.local_coords = false
	_charge_particles.emitting = false
	_charge_particles.amount = 28
	_charge_particles.lifetime = 0.40
	_charge_particles.preprocess = 0.0
	_charge_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_charge_particles.emission_box_extents = Vector3(1.25, 0.85, 1.2)
	_charge_particles.direction = Vector3(0.0, 0.12, -1.0)
	_charge_particles.spread = 22.0
	_charge_particles.gravity = Vector3(0.0, 0.5, 0.0)
	_charge_particles.initial_velocity_min = 4.5
	_charge_particles.initial_velocity_max = 9.5
	_charge_particles.particle_flag_align_y = true

	var streak_mesh := BoxMesh.new()
	streak_mesh.size = Vector3(0.08, 1.05, 0.08)
	_streak_mat = StandardMaterial3D.new()
	_streak_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_streak_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_streak_mat.vertex_color_use_as_albedo = true
	_streak_mat.albedo_color = Color(0.88, 1.0, 1.0, 0.92)
	streak_mesh.material = _streak_mat
	_charge_particles.mesh = streak_mesh
	_charge_particles.color_ramp = _make_fade_gradient(Color(0.92, 1.0, 1.0, 0.95), Color(0.14, 0.90, 0.96, 0.0))
	_charge_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model_root.add_child(_charge_particles)

	# Lớp khói bụi khí động cuộn ra 2 bên chân Tê Giác
	_charge_dust_particles = CPUParticles3D.new()
	_charge_dust_particles.name = &"ChargeWindDust"
	_charge_dust_particles.position = Vector3(0.0, 0.25, -1.2)
	_charge_dust_particles.local_coords = false
	_charge_dust_particles.emitting = false
	_charge_dust_particles.amount = 22
	_charge_dust_particles.lifetime = 0.45
	_charge_dust_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_charge_dust_particles.emission_box_extents = Vector3(1.1, 0.18, 0.8)
	_charge_dust_particles.direction = Vector3(0.0, 0.35, -1.0)
	_charge_dust_particles.spread = 52.0
	_charge_dust_particles.gravity = Vector3(0.0, 1.2, 0.0)
	_charge_dust_particles.initial_velocity_min = 2.4
	_charge_dust_particles.initial_velocity_max = 5.4
	_charge_dust_particles.scale_amount_min = 0.45
	_charge_dust_particles.scale_amount_max = 0.95

	var dust_mesh := SphereMesh.new()
	dust_mesh.radius = 0.34
	dust_mesh.height = 0.42
	dust_mesh.radial_segments = 8
	dust_mesh.rings = 4
	_dust_mat = StandardMaterial3D.new()
	_dust_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_dust_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_dust_mat.vertex_color_use_as_albedo = true
	_dust_mat.albedo_color = Color(0.75, 0.98, 0.98, 0.58)
	dust_mesh.material = _dust_mat
	_charge_dust_particles.mesh = dust_mesh
	_charge_dust_particles.color_ramp = _make_fade_gradient(Color(0.84, 0.99, 1.0, 0.65), Color(0.18, 0.88, 0.92, 0.0))
	_charge_dust_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model_root.add_child(_charge_dust_particles)


func _add_ribbon_track(offset: Vector3, half_width: float, use_up_axis: bool,
		primary: Color, core: Color, energy: float) -> void:
	var track := RibbonTrack.new()
	track.local_offset = offset
	track.half_width = half_width
	track.use_up_axis = use_up_axis
	track.mesh = ImmediateMesh.new()

	var mat := ShaderMaterial.new()
	mat.shader = WAVE_SHADER
	mat.set_shader_parameter(&"color_primary", primary)
	mat.set_shader_parameter(&"color_core", core)
	mat.set_shader_parameter(&"scroll_speed", 9.5)
	mat.set_shader_parameter(&"glow_energy", energy)
	mat.set_shader_parameter(&"fade", 1.0)
	track.material = mat

	var mi := MeshInstance3D.new()
	mi.mesh = track.mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 16.0
	_trail_world_root.add_child(mi)
	track.mesh_instance = mi
	_ribbons.append(track)


func _append_trail_samples() -> void:
	if _model_root == null or not _model_root.is_inside_tree():
		return
	var xform := _model_root.global_transform
	var right_flat := xform.basis.x.slide(Vector3.UP)
	right_flat = right_flat.normalized() if right_flat.length_squared() > 0.001 else Vector3.RIGHT
	for track: RibbonTrack in _ribbons:
		var world_pos := xform * track.local_offset
		var side := (Vector3.UP * 0.72 + right_flat * 0.68).normalized() if track.use_up_axis else right_flat
		if not track.points.is_empty():
			var prev_pos: Vector3 = track.points[track.points.size() - 1]["pos"]
			if prev_pos.distance_squared_to(world_pos) < 0.04:
				continue
		track.points.append({&"pos": world_pos, &"side": side, &"age": 0.0})
		if track.points.size() > TRAIL_MAX_POINTS:
			track.points.remove_at(0)


func _update_trails(delta: float) -> bool:
	var any_alive := false
	for track: RibbonTrack in _ribbons:
		for i: int in range(track.points.size() - 1, -1, -1):
			track.points[i][&"age"] = float(track.points[i][&"age"]) + delta
			if float(track.points[i][&"age"]) >= TRAIL_MAX_AGE:
				track.points.remove_at(i)
		track.mesh.clear_surfaces()
		var count := track.points.size()
		if count < 2:
			continue
		any_alive = true
		track.mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for idx: int in count:
			var pt: Dictionary = track.points[idx]
			var pos: Vector3 = pt[&"pos"]
			var side: Vector3 = pt[&"side"]
			var age: float = float(pt[&"age"])
			# UV.y = 1.0 ở đầu gần Tê Giác (mới nhất), giảm về 0.0 ở đuôi tan mờ
			var life := clampf(1.0 - age / TRAIL_MAX_AGE, 0.0, 1.0)
			var w := track.half_width * lerpf(0.22, 1.0, life)
			track.mesh.surface_set_uv(Vector2(0.0, life))
			track.mesh.surface_add_vertex(pos - side * w)
			track.mesh.surface_set_uv(Vector2(1.0, life))
			track.mesh.surface_add_vertex(pos + side * w)
		track.mesh.surface_end()
	return any_alive


func _has_live_trail_points() -> bool:
	for track: RibbonTrack in _ribbons:
		if track.points.size() >= 2:
			return true
	return false


func _clear_trails() -> void:
	for track: RibbonTrack in _ribbons:
		track.points.clear()
		track.mesh.clear_surfaces()


func _build_dissolve_fx(model_root: Node3D) -> void:
	_dissolve_root = Node3D.new()
	_dissolve_root.name = &"CorpseDissolveFx"
	model_root.add_child(_dissolve_root)

	# Các tia sáng mảnh xanh-trắng bay thẳng lên trời khi xác Tê Giác biến mất
	_dissolve_streaks = CPUParticles3D.new()
	_dissolve_streaks.name = &"SkyLightStreaks"
	_dissolve_streaks.position = Vector3(0.0, 0.85, 0.0)
	_dissolve_streaks.local_coords = false
	_dissolve_streaks.emitting = false
	_dissolve_streaks.amount = 44
	_dissolve_streaks.lifetime = 1.35
	_dissolve_streaks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_dissolve_streaks.emission_box_extents = Vector3(1.55, 0.55, 2.35)
	_dissolve_streaks.direction = Vector3.UP
	_dissolve_streaks.spread = 5.5
	_dissolve_streaks.gravity = Vector3(0.0, 3.6, 0.0)
	_dissolve_streaks.initial_velocity_min = 5.8
	_dissolve_streaks.initial_velocity_max = 11.8
	_dissolve_streaks.scale_amount_min = 0.65
	_dissolve_streaks.scale_amount_max = 1.35

	var beam_mesh := BoxMesh.new()
	beam_mesh.size = Vector3(0.08, 1.85, 0.08)
	var beam_mat := StandardMaterial3D.new()
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.vertex_color_use_as_albedo = true
	beam_mat.albedo_color = Color(0.92, 1.0, 1.0, 1.0)
	beam_mesh.material = beam_mat
	_dissolve_streaks.mesh = beam_mesh
	_dissolve_streaks.color_ramp = _make_sky_streak_gradient()
	_dissolve_streaks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dissolve_root.add_child(_dissolve_streaks)

	# Các hạt ánh sáng xanh-trắng bay lấp lánh lên trời theo tia sáng
	_dissolve_motes = CPUParticles3D.new()
	_dissolve_motes.name = &"SkyLightMotes"
	_dissolve_motes.position = Vector3(0.0, 0.75, 0.0)
	_dissolve_motes.local_coords = false
	_dissolve_motes.emitting = false
	_dissolve_motes.amount = 34
	_dissolve_motes.lifetime = 1.55
	_dissolve_motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_dissolve_motes.emission_box_extents = Vector3(1.65, 0.65, 2.45)
	_dissolve_motes.direction = Vector3.UP
	_dissolve_motes.spread = 14.0
	_dissolve_motes.gravity = Vector3(0.0, 2.4, 0.0)
	_dissolve_motes.initial_velocity_min = 3.2
	_dissolve_motes.initial_velocity_max = 7.4
	_dissolve_motes.scale_amount_min = 0.55
	_dissolve_motes.scale_amount_max = 1.15

	var mote_mesh := SphereMesh.new()
	mote_mesh.radius = 0.11
	mote_mesh.height = 0.22
	mote_mesh.radial_segments = 6
	mote_mesh.rings = 3
	var mote_mat := StandardMaterial3D.new()
	mote_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mote_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mote_mat.vertex_color_use_as_albedo = true
	mote_mat.albedo_color = Color(0.84, 0.99, 1.0, 1.0)
	mote_mesh.material = mote_mat
	_dissolve_motes.mesh = mote_mesh
	_dissolve_motes.color_ramp = _make_sky_streak_gradient()
	_dissolve_motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dissolve_root.add_child(_dissolve_motes)


func _make_fade_gradient(start_col: Color, end_col: Color) -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	g.colors = PackedColorArray([start_col, start_col, end_col])
	return g


func _make_sky_streak_gradient() -> Gradient:
	return _make_sky_streak_gradient_colors(Color(0.55, 0.96, 1.0, 1.0), Color(0.95, 1.0, 1.0, 1.0))


func _make_sky_streak_gradient_colors(primary: Color, core: Color) -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.15, 0.62, 1.0])
	g.colors = PackedColorArray([
		Color(primary.r, primary.g, primary.b, 0.0),
		Color(core.r, core.g, core.b, 0.98),
		Color(primary.r, primary.g, primary.b, 0.82),
		Color(core.r, core.g, core.b, 0.0),
	])
	return g
