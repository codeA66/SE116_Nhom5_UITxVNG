class_name ElephantCoat
extends Node3D
## Vỏ lửa nối theo các khớp của rig, co theo độ dài đốt vòi và chân.

const LIMBS := ["leftLeg1", "rightLeg1", "leftLeg2", "rightLeg2"]
const FLAME := preload("res://assets/shaders/fire/grid_flame.gdshader")
const LAVA := preload("res://entities/bosses/fire/elephant/vfx/lava_surface.gdshader")
const TRUNK_GLINT := preload("res://assets/vfx/enemies/fire/war_elephant/trunk_charge_glint.gdshader")
const CHARGE_VFX := preload("res://assets/vfx/enemies/fire/war_elephant/elephant_trunk_charge_vfx.gd")

var _skeleton: Skeleton3D
var _segments: Array[MeshInstance3D]
var _bones: Array[Vector2i]
var _base_radii: PackedFloat32Array
var _trunk_count: int
var _flame_material: ShaderMaterial
var _molten_material: ShaderMaterial
var _trunk_glow: MeshInstance3D
var _glint_mesh: MeshInstance3D
var _glint_material: ShaderMaterial
var _charge_vfx: ElephantTrunkChargeVfx
var _trunk_charge: float = 0.0
var _trunk_flow_dir: float = 0.0
var _trunk_flash_boost: float = 0.0
var _glint_age: float = -1.0
var _glint_duration: float = 0.20
var _glint_clock: float = 0.0
var _glint_scale: float = 3.8


func setup(rig: Skeleton3D) -> void:
	_skeleton = rig
	_flame_material = ShaderMaterial.new()
	_flame_material.shader = FLAME
	_flame_material.set_shader_parameter(&"base_color", Color("f76b21"))
	_flame_material.set_shader_parameter(&"mid_color", Color("f43813"))
	_flame_material.set_shader_parameter(&"tip_color", Color("a71607"))
	_flame_material.set_shader_parameter(&"strength", 0.53)
	_molten_material = ShaderMaterial.new()
	_molten_material.shader = LAVA
	_molten_material.set_shader_parameter(&"style", 3)
	var shell := CylinderMesh.new()
	shell.height = 1.0
	shell.top_radius = 1.0
	shell.bottom_radius = 0.8
	shell.radial_segments = 9
	shell.cap_top = false
	shell.cap_bottom = false
	var trunk_bone_indices := PackedInt32Array()
	for i: int in range(1, 10):
		var b_idx := _skeleton.find_bone("proboscis%02d" % i)
		if b_idx >= 0:
			trunk_bone_indices.append(b_idx)
	for i: int in range(1, 9):
		_segment(shell, "proboscis%02d" % i, "proboscis%02d" % (i + 1), lerpf(0.49, 0.19, i / 8.0))
	_trunk_count = _segments.size()
	for limb: String in LIMBS:
		_segment(shell, limb + "_LoResUpperLeg", limb + "_LoResLowerLeg", 0.47)
		_segment(shell, limb + "_LoResLowerLeg", limb + "_LoResFoot", 0.44)
		_segment(shell, limb + "_LoResFoot", limb + "_LoResToe", 0.36)
	var orb := SphereMesh.new()
	orb.radius = 0.2
	orb.height = 0.4
	orb.radial_segments = 8
	orb.rings = 3
	var glow_material := ShaderMaterial.new()
	glow_material.shader = LAVA
	glow_material.set_shader_parameter(&"style", 2)
	glow_material.set_shader_parameter(&"crust", Color("ed6512"))
	_trunk_glow = MeshInstance3D.new()
	_trunk_glow.mesh = orb
	_trunk_glow.material_override = glow_material
	_trunk_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_trunk_glow)
	_trunk_glow.hide()

	var glint_quad := QuadMesh.new()
	glint_quad.size = Vector2.ONE
	_glint_material = ShaderMaterial.new()
	_glint_material.shader = TRUNK_GLINT
	_glint_mesh = MeshInstance3D.new()
	_glint_mesh.mesh = glint_quad
	_glint_mesh.material_override = _glint_material
	_glint_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glint_mesh.extra_cull_margin = 2.0
	add_child(_glint_mesh)
	_glint_mesh.hide()

	_charge_vfx = CHARGE_VFX.new()
	_charge_vfx.name = &"TrunkChargeVfx"
	add_child(_charge_vfx)
	_charge_vfx.setup(_skeleton, trunk_bone_indices)

	set_coating(false, false)


func set_coating(trunk: bool, legs: bool, molten_trunk: bool = false) -> void:
	for i: int in _segments.size():
		var is_trunk := i < _trunk_count
		_segments[i].visible = trunk if is_trunk else legs
		_segments[i].material_override = _molten_material if is_trunk and molten_trunk else _flame_material
	if not legs:
		set_leg_heat(0.0)
	_refresh_processing()
	if is_processing():
		_process(0.0)


func set_trunk_charge(intensity: float) -> void:
	set_trunk_charge_state(ElephantTrunkChargeVfx.ChargeStage.OFF, intensity, 0.0, 0.0)


func set_trunk_charge_state(
	stage: int,
	intensity: float,
	flow_dir: float,
	flash_boost: float = 0.0,
	heading: Vector3 = Vector3.ZERO,
	implode_progress: float = 0.0
) -> void:
	_trunk_charge = clampf(intensity, 0.0, 1.0)
	_trunk_flow_dir = flow_dir
	_trunk_flash_boost = maxf(flash_boost, 0.0)
	if _molten_material != null:
		_molten_material.set_shader_parameter(&"molten_mode", _trunk_charge * 0.56)
		_molten_material.set_shader_parameter(&"flow_speed", lerpf(1.15, 2.8, _trunk_charge))
		_molten_material.set_shader_parameter(&"lava_core", Color(1.0, 0.96, 0.56).lerp(Color(1.65, 1.32, 0.50), _trunk_charge))
		_molten_material.set_shader_parameter(&"energy_flow_dir", flow_dir)
		_molten_material.set_shader_parameter(&"charge_progress", _trunk_charge)
		_molten_material.set_shader_parameter(&"flash_boost", _trunk_flash_boost)
	if _trunk_glow != null:
		_trunk_glow.scale = Vector3.ONE * lerpf(1.0, 1.48, clampf(_trunk_charge + _trunk_flash_boost * 0.25, 0.0, 1.3))
	if _glint_material != null:
		_glint_material.set_shader_parameter(&"charge_level", _trunk_charge)
		_glint_material.set_shader_parameter(&"implode_progress", clampf(implode_progress, 0.0, 1.0))
		_glint_material.set_shader_parameter(&"quad_scale", _glint_scale)
	if _glint_mesh != null:
		_glint_mesh.visible = _trunk_charge > 0.01 or implode_progress > 0.01 or _glint_age >= 0.0
	if _charge_vfx != null:
		_charge_vfx.set_stage(stage, _trunk_charge, heading)
	_refresh_processing()
	if is_processing():
		_process(0.0)


func set_trunk_glint_scale(scale_val: float) -> void:
	_glint_scale = maxf(scale_val, 1.0)
	if _glint_material != null:
		_glint_material.set_shader_parameter(&"quad_scale", _glint_scale)


func show_slash_telegraph(
	origin: Vector3,
	heading: Vector3,
	reach: float,
	arc_degrees: float,
	progress: float,
	locked: bool,
	opacity: float
) -> void:
	if _charge_vfx != null:
		_charge_vfx.show_ground_telegraph(origin, heading, reach, arc_degrees, progress, locked, opacity)


func hide_slash_telegraph() -> void:
	if _charge_vfx != null:
		_charge_vfx.hide_ground_telegraph()


func trigger_trunk_glint(duration: float = 0.20) -> void:
	_glint_age = 0.0
	_glint_duration = maxf(duration, 0.06)
	if _glint_material != null:
		_glint_material.set_shader_parameter(&"glint_progress", 0.02)
	if _glint_mesh != null:
		_glint_mesh.show()
		_glint_mesh.global_position = trunk_tip()
	_refresh_processing()
	if is_processing():
		_process(0.0)


func reset_trunk_charge() -> void:
	_trunk_charge = 0.0
	_trunk_flow_dir = 0.0
	_trunk_flash_boost = 0.0
	_glint_age = -1.0
	if _molten_material != null:
		_molten_material.set_shader_parameter(&"molten_mode", 0.0)
		_molten_material.set_shader_parameter(&"flow_speed", 1.15)
		_molten_material.set_shader_parameter(&"lava_core", Color(1.0, 0.96, 0.56))
		_molten_material.set_shader_parameter(&"energy_flow_dir", 0.0)
		_molten_material.set_shader_parameter(&"charge_progress", 0.0)
		_molten_material.set_shader_parameter(&"flash_boost", 0.0)
	if _trunk_glow != null:
		_trunk_glow.scale = Vector3.ONE
	if _glint_material != null:
		_glint_material.set_shader_parameter(&"charge_level", 0.0)
		_glint_material.set_shader_parameter(&"implode_progress", 0.0)
		_glint_material.set_shader_parameter(&"glint_progress", 0.0)
	if _glint_mesh != null:
		_glint_mesh.hide()
	if _charge_vfx != null:
		_charge_vfx.reset_all()
	_refresh_processing()


func is_trunk_glint_visible() -> bool:
	return _glint_mesh != null and _glint_mesh.visible


func get_trunk_charge_stage() -> int:
	return _charge_vfx.get_stage() if _charge_vfx != null else 0


func get_trunk_energy_flow_dir() -> float:
	return _trunk_flow_dir


func get_trunk_flash_boost() -> float:
	return _trunk_flash_boost


func is_ground_telegraph_visible() -> bool:
	return _charge_vfx != null and _charge_vfx.is_ground_telegraph_visible()


func get_active_charge_wisp_count() -> int:
	return _charge_vfx.get_active_wisp_count() if _charge_vfx != null else 0


func is_trunk_charge_processing() -> bool:
	return _charge_vfx != null and _charge_vfx.is_processing()


func set_leg_heat(boost: float) -> void:
	if _flame_material == null:
		return
	var k := clampf(boost, 0.0, 1.0)
	_flame_material.set_shader_parameter(&"strength", lerpf(0.53, 1.25, k))
	_flame_material.set_shader_parameter(&"tip_color", Color("a71607").lerp(Color("ffd038"), k))


func set_trunk_glow(enabled: bool) -> void:
	_trunk_glow.visible = enabled
	_refresh_processing()
	if enabled:
		_process(0.0)


func trunk_tip() -> Vector3:
	return _world_bone(_bones[_trunk_count - 1].y)


func _process(delta: float) -> void:
	_glint_clock += delta
	var tip := trunk_tip()
	if _trunk_glow.visible:
		_trunk_glow.global_position = tip
	if _glint_mesh != null and _glint_mesh.visible:
		_glint_mesh.global_position = tip
		if _glint_material != null:
			_glint_material.set_shader_parameter(&"clock", _glint_clock)
		if _glint_age >= 0.0:
			_glint_age += delta
			var gp := clampf(_glint_age / _glint_duration, 0.0, 1.0)
			if _glint_material != null:
				_glint_material.set_shader_parameter(&"glint_progress", gp)
			if _glint_age >= _glint_duration:
				_glint_age = -1.0
				if _glint_material != null:
					_glint_material.set_shader_parameter(&"glint_progress", 0.0)
				if _trunk_charge <= 0.01:
					_glint_mesh.hide()
					_refresh_processing()
	for i: int in _segments.size():
		var segment := _segments[i]
		if not segment.visible:
			continue
		var pair := _bones[i]
		var from := _world_bone(pair.x)
		var to := _world_bone(pair.y)
		var axis := to - from
		if axis.length_squared() < 0.0001:
			continue
		var up := axis.normalized()
		var tangent := up.cross(Vector3.FORWARD if absf(up.z) < 0.85 else Vector3.RIGHT).normalized()
		var orientation := Basis(tangent, up, tangent.cross(up))
		var radius := _base_radii[i]
		var size := Vector3(radius, axis.length() + radius * 0.45, radius)
		segment.global_transform = Transform3D(orientation.scaled_local(size), (from + to) * 0.5)


func _segment(mesh: Mesh, from: String, to: String, radius: float) -> void:
	var pair := Vector2i(_skeleton.find_bone(from), _skeleton.find_bone(to))
	if pair.x < 0 or pair.y < 0:
		return
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	_segments.append(part)
	_bones.append(pair)
	_base_radii.append(radius)


func _refresh_processing() -> void:
	var any_segment := _segments.any(func(segment: MeshInstance3D) -> bool: return segment.visible)
	var glint_on := _glint_mesh != null and _glint_mesh.visible
	set_process(any_segment or _trunk_glow.visible or glint_on)


func _world_bone(index: int) -> Vector3:
	return _skeleton.global_transform * _skeleton.get_bone_global_pose(index).origin
