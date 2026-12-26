class_name BearDivineBeamFx
extends Node3D
## Quản lý toàn bộ VFX và tọa độ 4 vòng tròn bát quái trên lưng Gấu (gắn cứng theo xương `Chest_M`):
## - 4 quả cầu + vòng tích tụ năng lượng ngay trên mặt từng trống bát quái
## - 4 tia guide mảnh cảnh báo đường bắn
## - 4 tia beam năng lượng 2 lớp (lõi sáng + vỏ xoáy cuộn) bám chặt từ trống tới mặt đất
## - Cụm điểm hội tụ cháy rực dưới đất (khớp đúng vùng hitbox nhỏ khi quét 3 giây)
## - Vòng cảnh báo tròn riêng cho từng phát bắn đơn (không xung đột telegraph chung của WindBeastFx).

const WAVE_SHADER: Shader = preload("res://entities/bosses/beasts/_shared/shaders/wind_wave.gdshader")
const TELEGRAPH_SHADER: Shader = preload("res://entities/bosses/beasts/_shared/shaders/wind_telegraph.gdshader")

## Tâm 4 vòng tròn bát quái (Cluster #6..#9) đo trực tiếp từ Bear_FujinCores trong wind_bear.glb (rig space tại Bear_Idle).
const DRUM_RIG_CENTERS: Array[Vector3] = [
	Vector3(-2.169, 3.645, 0.135),
	Vector3(-0.926, 4.626, -0.019),
	Vector3(0.914, 4.626, -0.019),
	Vector3(2.157, 3.645, 0.135),
]

const COLOR_PRIMARY := Color(0.18, 0.96, 0.86, 1.0)
const COLOR_GOLD := Color(1.0, 0.88, 0.36, 1.0)
const COLOR_CORE := Color(1.0, 0.98, 0.90, 1.0)

var _skeleton: Skeleton3D
var _chest_bone_idx: int = -1
var _drum_chest_offsets: Array[Vector3] = []
var _fallback_offsets: Array[Vector3] = DRUM_RIG_CENTERS.duplicate()
var _model_root: Node3D

var _world_root: Node3D
var _charge_orbs: Array[MeshInstance3D] = []
var _charge_orb_mats: Array[StandardMaterial3D] = []
var _charge_rings: Array[MeshInstance3D] = []
var _charge_ring_mats: Array[StandardMaterial3D] = []
var _guides: Array[MeshInstance3D] = []
var _guide_mats: Array[StandardMaterial3D] = []
var _beam_pivots: Array[Node3D] = []
var _beam_cores: Array[MeshInstance3D] = []
var _beam_shells: Array[MeshInstance3D] = []
var _beam_shell_mats: Array[ShaderMaterial] = []
var _beam_core_mats: Array[StandardMaterial3D] = []

var _telegraph: MeshInstance3D
var _telegraph_mat: ShaderMaterial
var _converge_root: Node3D
var _converge_ring: MeshInstance3D
var _converge_ring_mat: ShaderMaterial
var _converge_column: MeshInstance3D
var _converge_col_mat: ShaderMaterial
var _converge_sparks: CPUParticles3D
var _converge_core_orb: MeshInstance3D
var _spin_time: float = 0.0


func setup(rig_root: Node3D, model_root: Node3D, animator: AnimationPlayer) -> void:
	_model_root = model_root
	_cache_chest_offsets(rig_root, animator)
	_build_nodes()
	hide_all()
	set_process(false)


func _exit_tree() -> void:
	if is_instance_valid(_world_root):
		_world_root.queue_free()


func get_drum_world_pos(index: int) -> Vector3:
	var idx := clampi(index, 0, DRUM_RIG_CENTERS.size() - 1)
	if is_instance_valid(_skeleton) and _chest_bone_idx >= 0 and idx < _drum_chest_offsets.size():
		var pose := _skeleton.get_bone_global_pose(_chest_bone_idx)
		return _skeleton.global_transform * (pose * _drum_chest_offsets[idx])
	if is_instance_valid(_model_root):
		return _model_root.global_transform * _fallback_offsets[idx]
	return global_position + _fallback_offsets[idx]


func get_drum_count() -> int:
	return DRUM_RIG_CENTERS.size()


func hide_all() -> void:
	for i: int in 4:
		if i < _charge_orbs.size():
			_charge_orbs[i].hide()
			_charge_rings[i].hide()
			_guides[i].hide()
			_beam_pivots[i].hide()
	if _telegraph != null:
		_telegraph.hide()
	if _converge_root != null:
		_converge_root.hide()
	if _converge_sparks != null:
		_converge_sparks.emitting = false
	set_process(false)


func show_charge_orb(index: int, charge_t: float, flash_boost: float = 0.0) -> void:
	var idx := clampi(index, 0, 3)
	var pos := get_drum_world_pos(idx)
	var t := clampf(charge_t, 0.0, 1.0)
	var orb := _charge_orbs[idx]
	var ring := _charge_rings[idx]
	orb.global_position = pos
	ring.global_position = pos
	var s := lerpf(0.28, 0.92, t) + flash_boost * 0.45
	orb.scale = Vector3.ONE * s
	var ring_s := lerpf(1.75, 0.65, t) + flash_boost * 0.35
	ring.scale = Vector3.ONE * ring_s
	ring.rotation = Vector3(PI * 0.5, _spin_time * 7.5 + float(idx), 0.0)

	var col := COLOR_PRIMARY.lerp(COLOR_GOLD, t).lerp(COLOR_CORE, clampf(flash_boost, 0.0, 1.0))
	_charge_orb_mats[idx].albedo_color = Color(col.r, col.g, col.b, clampf(0.42 + 0.55 * t, 0.0, 0.98))
	_charge_orb_mats[idx].emission = col
	_charge_orb_mats[idx].emission_energy_multiplier = lerpf(1.8, 5.2, t) + flash_boost * 4.0
	_charge_ring_mats[idx].albedo_color = Color(col.r, col.g, col.b, clampf(0.35 + 0.6 * t, 0.0, 0.95))
	_charge_ring_mats[idx].emission = col
	_charge_ring_mats[idx].emission_energy_multiplier = lerpf(1.4, 4.2, t) + flash_boost * 3.0
	orb.show()
	ring.show()
	set_process(true)


func hide_charge_orb(index: int) -> void:
	var idx := clampi(index, 0, 3)
	_charge_orbs[idx].hide()
	_charge_rings[idx].hide()


func show_guide(index: int, target_ground: Vector3, alpha: float, color: Color = COLOR_GOLD) -> void:
	var idx := clampi(index, 0, 3)
	var start := get_drum_world_pos(idx)
	_place_segment(_guides[idx], start, target_ground, 0.09)
	_guide_mats[idx].albedo_color = Color(color.r, color.g, color.b, clampf(alpha, 0.0, 0.92))
	_guide_mats[idx].emission = color
	_guides[idx].show()
	set_process(true)


func hide_guide(index: int) -> void:
	_guides[clampi(index, 0, 3)].hide()


func show_beam(index: int, target_ground: Vector3, thickness: float, is_converge: bool = false) -> void:
	var idx := clampi(index, 0, 3)
	var start := get_drum_world_pos(idx)
	var pivot := _beam_pivots[idx]
	var delta := target_ground - start
	var length := maxf(delta.length(), 0.2)
	var dir := delta / length
	var up_ref := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	# CylinderMesh mặc định dọc trục Y: đặt basis.y hướng theo tia từ trống xuống đất.
	var right := up_ref.cross(dir).normalized()
	var back := right.cross(dir).normalized()
	pivot.global_transform = Transform3D(Basis(right, dir, back).orthonormalized(), start + dir * (length * 0.5))

	var core_r := thickness * 0.42
	var shell_r := thickness * 1.0
	_beam_cores[idx].scale = Vector3(core_r, length, core_r)
	_beam_shells[idx].scale = Vector3(shell_r, length, shell_r)
	_beam_shells[idx].rotation.y = _spin_time * (12.0 if idx % 2 == 0 else -11.0)

	var p_col := COLOR_GOLD if is_converge else COLOR_PRIMARY
	var c_col := COLOR_CORE
	_beam_core_mats[idx].albedo_color = c_col
	_beam_core_mats[idx].emission = p_col.lerp(c_col, 0.65)
	_beam_core_mats[idx].emission_energy_multiplier = 4.6 if is_converge else 3.8
	_beam_shell_mats[idx].set_shader_parameter(&"color_primary", p_col)
	_beam_shell_mats[idx].set_shader_parameter(&"color_core", c_col)
	_beam_shell_mats[idx].set_shader_parameter(&"glow_energy", 2.9 if is_converge else 2.35)
	_beam_shell_mats[idx].set_shader_parameter(&"fade", 1.0)
	pivot.show()
	set_process(true)


func hide_beam(index: int) -> void:
	_beam_pivots[clampi(index, 0, 3)].hide()


func show_telegraph_circle(center: Vector3, radius: float, progress: float, core: Color, rim: Color) -> void:
	_telegraph_mat.set_shader_parameter(&"shape_mode", 0)
	_telegraph_mat.set_shader_parameter(&"fill_progress", clampf(progress, 0.0, 1.0))
	_telegraph_mat.set_shader_parameter(&"color_core", core)
	_telegraph_mat.set_shader_parameter(&"color_rim", rim)
	_telegraph_mat.set_shader_parameter(&"opacity", 0.90)
	_telegraph.global_position = Vector3(center.x, center.y + 0.06, center.z)
	_telegraph.scale = Vector3(radius * 2.0, 1.0, radius * 2.0)
	_telegraph.show()
	set_process(true)


func hide_telegraph() -> void:
	if _telegraph != null:
		_telegraph.hide()


func show_converge_ground_fx(center: Vector3, visual_radius: float) -> void:
	_converge_root.global_position = Vector3(center.x, center.y + 0.05, center.z)
	var pulse := 0.94 + 0.10 * sin(_spin_time * 32.0)
	_converge_ring.scale = Vector3(visual_radius * 1.15 * pulse, 0.72, visual_radius * 1.15 * pulse)
	_converge_ring.rotation.y = _spin_time * 6.5
	_converge_column.scale = Vector3(visual_radius * 0.56 * pulse, 1.95, visual_radius * 0.56 * pulse)
	_converge_column.rotation.y = -_spin_time * 9.0
	_converge_core_orb.scale = Vector3.ONE * (visual_radius * 0.50 * pulse)
	_converge_root.show()
	if not _converge_sparks.emitting:
		_converge_sparks.restart()
		_converge_sparks.emitting = true
	set_process(true)


func hide_converge_ground_fx() -> void:
	if _converge_root != null:
		_converge_root.hide()
	if _converge_sparks != null:
		_converge_sparks.emitting = false


func _process(delta: float) -> void:
	_spin_time += delta


func _cache_chest_offsets(rig_root: Node3D, animator: AnimationPlayer) -> void:
	_drum_chest_offsets.clear()
	if rig_root == null:
		return
	_skeleton = rig_root.find_child("Skeleton3D", true, false) as Skeleton3D
	if _skeleton == null:
		return
	_chest_bone_idx = _skeleton.find_bone(&"Chest_M")
	if _chest_bone_idx < 0:
		return

	# Lấy đúng pose Bear_Idle để quy đổi 4 tâm trống từ rig-space -> hệ tọa độ cục bộ của xương Chest_M.
	var prev_anim: String = String(animator.current_animation) if animator != null else ""
	if animator != null and animator.has_animation(&"Bear_Idle"):
		animator.play(&"Bear_Idle", 0.0)
		animator.seek(0.0, true, true)
		animator.advance(0.0)
	_skeleton.force_update_all_bone_transforms()

	var skel_to_rig := Transform3D.IDENTITY
	var cur: Node = _skeleton
	while cur != null and cur != rig_root:
		if cur is Node3D:
			skel_to_rig = (cur as Node3D).transform * skel_to_rig
		cur = cur.get_parent()
	var chest_to_rig := skel_to_rig * _skeleton.get_bone_global_pose(_chest_bone_idx)
	var rig_to_chest := chest_to_rig.affine_inverse()
	for center: Vector3 in DRUM_RIG_CENTERS:
		_drum_chest_offsets.append(rig_to_chest * center)

	if animator != null and not prev_anim.is_empty() and animator.has_animation(prev_anim):
		animator.play(prev_anim, 0.0)


func _place_segment(mi: MeshInstance3D, start: Vector3, end_pt: Vector3, radius: float) -> void:
	var delta := end_pt - start
	var length := maxf(delta.length(), 0.2)
	var dir := delta / length
	var up_ref := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	var right := up_ref.cross(dir).normalized()
	var back := right.cross(dir).normalized()
	mi.global_transform = Transform3D(Basis(right, dir, back).orthonormalized(), start + dir * (length * 0.5))
	mi.scale = Vector3(radius, length, radius)


func _build_nodes() -> void:
	_world_root = Node3D.new()
	_world_root.name = &"BearDivineBeamWorldFx"
	_world_root.top_level = true
	add_child(_world_root)
	_world_root.global_transform = Transform3D.IDENTITY

	var orb_mesh := SphereMesh.new()
	orb_mesh.radius = 0.52
	orb_mesh.height = 1.04
	orb_mesh.radial_segments = 12
	orb_mesh.rings = 8

	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.78
	ring_mesh.outer_radius = 1.0
	ring_mesh.rings = 20
	ring_mesh.ring_segments = 6

	var cyl_mesh := CylinderMesh.new()
	cyl_mesh.top_radius = 0.5
	cyl_mesh.bottom_radius = 0.5
	cyl_mesh.height = 1.0
	cyl_mesh.radial_segments = 16
	cyl_mesh.cap_top = false
	cyl_mesh.cap_bottom = false

	var guide_mesh := CylinderMesh.new()
	guide_mesh.top_radius = 0.5
	guide_mesh.bottom_radius = 0.5
	guide_mesh.height = 1.0
	guide_mesh.radial_segments = 8
	guide_mesh.cap_top = false
	guide_mesh.cap_bottom = false

	for i: int in 4:
		var omat := StandardMaterial3D.new()
		omat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		omat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		omat.emission_enabled = true
		omat.albedo_color = COLOR_PRIMARY
		omat.emission = COLOR_PRIMARY
		omat.emission_energy_multiplier = 2.8
		var orb := MeshInstance3D.new()
		orb.mesh = orb_mesh
		orb.material_override = omat
		orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_world_root.add_child(orb)
		_charge_orbs.append(orb)
		_charge_orb_mats.append(omat)

		var rmat := omat.duplicate() as StandardMaterial3D
		var ring := MeshInstance3D.new()
		ring.mesh = ring_mesh
		ring.material_override = rmat
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_world_root.add_child(ring)
		_charge_rings.append(ring)
		_charge_ring_mats.append(rmat)

		var gmat := StandardMaterial3D.new()
		gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		gmat.emission_enabled = true
		gmat.albedo_color = Color(COLOR_GOLD.r, COLOR_GOLD.g, COLOR_GOLD.b, 0.45)
		gmat.emission = COLOR_GOLD
		gmat.emission_energy_multiplier = 2.0
		var guide := MeshInstance3D.new()
		guide.mesh = guide_mesh
		guide.material_override = gmat
		guide.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_world_root.add_child(guide)
		_guides.append(guide)
		_guide_mats.append(gmat)

		var pivot := Node3D.new()
		pivot.name = "Beam_%d" % i
		_world_root.add_child(pivot)
		_beam_pivots.append(pivot)

		var cmat := StandardMaterial3D.new()
		cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		cmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		cmat.emission_enabled = true
		cmat.albedo_color = COLOR_CORE
		cmat.emission = COLOR_GOLD
		cmat.emission_energy_multiplier = 4.2
		var core := MeshInstance3D.new()
		core.mesh = cyl_mesh
		core.material_override = cmat
		core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(core)
		_beam_cores.append(core)
		_beam_core_mats.append(cmat)

		var smat := ShaderMaterial.new()
		smat.shader = WAVE_SHADER
		smat.set_shader_parameter(&"color_primary", COLOR_GOLD)
		smat.set_shader_parameter(&"color_core", COLOR_CORE)
		smat.set_shader_parameter(&"scroll_speed", 11.5)
		smat.set_shader_parameter(&"glow_energy", 2.6)
		smat.set_shader_parameter(&"fade", 1.0)
		var shell := MeshInstance3D.new()
		shell.mesh = cyl_mesh
		shell.material_override = smat
		shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(shell)
		_beam_shells.append(shell)
		_beam_shell_mats.append(smat)

	# Vòng cảnh báo tròn riêng cho beam.
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	_telegraph_mat = ShaderMaterial.new()
	_telegraph_mat.shader = TELEGRAPH_SHADER
	_telegraph = MeshInstance3D.new()
	_telegraph.name = &"DivineBeamTelegraph"
	_telegraph.mesh = plane
	_telegraph.material_override = _telegraph_mat
	_telegraph.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_world_root.add_child(_telegraph)

	# Cụm điểm hội tụ cháy rực dưới đất (khớp vùng hitbox nhỏ khi quét 3 giây).
	_converge_root = Node3D.new()
	_converge_root.name = &"ConvergeGroundFx"
	_world_root.add_child(_converge_root)

	_converge_ring_mat = ShaderMaterial.new()
	_converge_ring_mat.shader = WAVE_SHADER
	_converge_ring_mat.set_shader_parameter(&"color_primary", COLOR_GOLD)
	_converge_ring_mat.set_shader_parameter(&"color_core", COLOR_CORE)
	_converge_ring_mat.set_shader_parameter(&"scroll_speed", 8.5)
	_converge_ring_mat.set_shader_parameter(&"glow_energy", 2.9)
	_converge_ring_mat.set_shader_parameter(&"fade", 1.0)

	_converge_ring = MeshInstance3D.new()
	_converge_ring.mesh = ring_mesh
	_converge_ring.material_override = _converge_ring_mat
	_converge_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_converge_ring.position = Vector3(0.0, 0.12, 0.0)
	_converge_root.add_child(_converge_ring)

	_converge_col_mat = _converge_ring_mat.duplicate() as ShaderMaterial
	_converge_col_mat.set_shader_parameter(&"color_primary", COLOR_PRIMARY.lerp(COLOR_GOLD, 0.65))
	_converge_column = MeshInstance3D.new()
	_converge_column.mesh = cyl_mesh
	_converge_column.material_override = _converge_col_mat
	_converge_column.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_converge_column.position = Vector3(0.0, 0.95, 0.0)
	_converge_root.add_child(_converge_column)

	var core_mat := StandardMaterial3D.new()
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	core_mat.albedo_color = Color(1.0, 0.96, 0.72, 0.95)
	core_mat.emission_enabled = true
	core_mat.emission = COLOR_GOLD
	core_mat.emission_energy_multiplier = 4.6
	_converge_core_orb = MeshInstance3D.new()
	_converge_core_orb.mesh = orb_mesh
	_converge_core_orb.material_override = core_mat
	_converge_core_orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_converge_core_orb.position = Vector3(0.0, 0.25, 0.0)
	_converge_root.add_child(_converge_core_orb)

	_converge_sparks = CPUParticles3D.new()
	_converge_sparks.name = &"ConvergeSparks"
	_converge_sparks.position = Vector3(0.0, 0.2, 0.0)
	_converge_sparks.local_coords = false
	_converge_sparks.emitting = false
	_converge_sparks.amount = 28
	_converge_sparks.lifetime = 0.42
	_converge_sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_converge_sparks.emission_sphere_radius = 0.75
	_converge_sparks.direction = Vector3.UP
	_converge_sparks.spread = 55.0
	_converge_sparks.gravity = Vector3(0.0, -5.0, 0.0)
	_converge_sparks.initial_velocity_min = 4.5
	_converge_sparks.initial_velocity_max = 9.5
	var spark_mesh := BoxMesh.new()
	spark_mesh.size = Vector3(0.09, 0.42, 0.09)
	var spark_mat := StandardMaterial3D.new()
	spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spark_mat.vertex_color_use_as_albedo = true
	spark_mesh.material = spark_mat
	_converge_sparks.mesh = spark_mesh
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	grad.colors = PackedColorArray([COLOR_CORE, COLOR_GOLD, Color(COLOR_PRIMARY.r, COLOR_PRIMARY.g, COLOR_PRIMARY.b, 0.0)])
	_converge_sparks.color_ramp = grad
	_converge_sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_converge_root.add_child(_converge_sparks)
