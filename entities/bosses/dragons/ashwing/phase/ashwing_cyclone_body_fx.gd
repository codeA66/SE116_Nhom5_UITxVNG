class_name AshwingCycloneBodyFx
extends Node3D
## Quản lý toàn bộ biến đổi bề mặt, màu phát sáng và khối 3D Phase 2 bám xương Ashwing:
## - Lõi xoáy Cyclone ở ngực + sóng nổ ngực/sàn + OmniLight3D.
## - Phủ sáng cyan + viền Fresnel lan từ ngực qua toàn thân & bùng sáng mắt vàng #FFD86B.
## - Gai gió lưng, Vòng Xoáy Đuôi 3D (tail_09) và Đuôi Tam Kích Bão Cyclone Halberd (tail_10).

const BODY_SHADER := preload("res://entities/bosses/dragons/ashwing/phase/shaders/ashwing_phase2_body.gdshader")
const GLOW_SHADER := preload("res://entities/bosses/dragons/ashwing/phase/shaders/ashwing_phase2_glow.gdshader")
const CORE_SHADER := preload("res://entities/bosses/dragons/ashwing/phase/shaders/ashwing_cyclone_core.gdshader")
const BURST_SHADER := preload("res://entities/bosses/dragons/ashwing/phase/shaders/ashwing_cyclone_burst.gdshader")
const PETRIFY_SHADER := preload("res://entities/bosses/dragons/ashwing/phase/shaders/ashwing_petrify_statue.gdshader")
## Tọa độ rest pose trong GLB của Ashwing. Mũi giáo cũ là các mảnh rời ở cuối đuôi.
const LEGACY_TIP_REGION_Z: float = -9.20
const LEGACY_TIP_END_Z: float = -10.02
const POSITION_WELD_STEP: Vector3 = Vector3(0.0001, 0.0001, 0.0001)

var _actor: AshwingDrake
var _skeleton: Skeleton3D
var _data: AshwingCycloneData

var _body_mesh: MeshInstance3D
var _glow_mesh: MeshInstance3D
var _phase_one_body: Mesh
var _phase_one_glow: Mesh
var _phase_two_body: Mesh
var _phase_two_glow: Mesh
var _legacy_tip_hidden: bool = false
var _body_mat: ShaderMaterial
var _glow_mat: ShaderMaterial
var _petrify_body_mat: ShaderMaterial
var _petrify_glow_mat: ShaderMaterial

var _chest_idx: int = -1
var _tail_09_idx: int = -1
var _tail_10_idx: int = -1
var _spine_indices: PackedInt32Array
var _chest_rest_inv: Transform3D

var _chest_core: MeshInstance3D
var _core_mat: ShaderMaterial
var _chest_light: OmniLight3D

var _burst_shell: MeshInstance3D
var _burst_shell_mat: ShaderMaterial
var _floor_gust: MeshInstance3D
var _floor_gust_mat: ShaderMaterial

var _halberd_root: Node3D
var _halberd_blades_mi: MeshInstance3D
var _halberd_spear_mi: MeshInstance3D
var _halberd_blade_mat: StandardMaterial3D
var _halberd_spear_mat: ShaderMaterial
var _tail_vortex_root: Node3D
var _vortex_ring_a: MeshInstance3D
var _vortex_ring_b: MeshInstance3D
var _vortex_mat_a: ShaderMaterial
var _vortex_mat_b: ShaderMaterial
var _dorsal_crests: Array[MeshInstance3D] = []
var _dorsal_mat: ShaderMaterial
var _spin_angle: float = 0.0


func setup(actor: AshwingDrake, skeleton: Skeleton3D, data: AshwingCycloneData) -> void:
	_actor = actor
	_skeleton = skeleton
	_data = data if data != null else AshwingCycloneData.new()

	_chest_idx = _skeleton.find_bone(&"spine_03")
	_tail_09_idx = _skeleton.find_bone(&"tail_09")
	_tail_10_idx = _skeleton.find_bone(&"tail_10")
	_spine_indices = PackedInt32Array([
		_skeleton.find_bone(&"spine_03"),
		_skeleton.find_bone(&"spine_02"),
		_skeleton.find_bone(&"spine_01"),
	])
	if _chest_idx >= 0:
		_chest_rest_inv = _skeleton.get_bone_global_rest(_chest_idx).affine_inverse()

	_locate_rig_meshes()
	if _body_mesh != null:
		_phase_one_body = _body_mesh.mesh
	if _glow_mesh != null:
		_phase_one_glow = _glow_mesh.mesh
	_init_surface_materials()
	_build_chest_core()
	_build_burst_waves()
	_build_halberd()
	_build_tail_vortex()
	_build_dorsal_crests()
	hide_all()


func update_fx(rig_to_effect: Transform3D, chest_world: Vector3, opening: float, burst_age: float, crawl_progress: float, delta: float, update_tail_pose: bool) -> void:
	_spin_angle += delta
	var settled := clampf((crawl_progress - 0.15) / 0.85, 0.0, 1.0)
	var pulse := exp(-4.8 * burst_age) if burst_age >= 0.0 else 0.0
	var reveal_radius := clampf(crawl_progress, 0.0, 1.0) * _data.max_reveal_radius
	var wave_active := 1.0 - smoothstep(0.86, 1.0, crawl_progress) if (burst_age >= 0.0 and crawl_progress > 0.001) else 0.0
	var infusion := smoothstep(0.0, 0.12, crawl_progress) if burst_age >= 0.0 else 0.0

	if _body_mat != null and _body_mesh != null:
		var use_p2 := infusion > 0.001 or wave_active > 0.001
		_body_mesh.material_override = _body_mat if use_p2 else null
		if use_p2:
			_body_mat.set_shader_parameter(&"chest_world_pos", chest_world)
			_body_mat.set_shader_parameter(&"reveal_radius", reveal_radius)
			_body_mat.set_shader_parameter(&"wave_active", wave_active)
			_body_mat.set_shader_parameter(&"infusion_strength", infusion)
			_body_mat.set_shader_parameter(&"rim_color", _data.cyan_rim_color)
			_body_mat.set_shader_parameter(&"bright_color", _data.cyan_core_color)
			_body_mat.set_shader_parameter(&"rim_strength", _data.body_rim_strength)
			_body_mat.set_shader_parameter(&"body_cyan_sheen", _data.body_cyan_sheen)

	if _glow_mat != null and _glow_mesh != null:
		var use_g2 := infusion > 0.001 or wave_active > 0.001
		_glow_mesh.material_override = _glow_mat if use_g2 else null
		if use_g2:
			_glow_mat.set_shader_parameter(&"chest_world_pos", chest_world)
			_glow_mat.set_shader_parameter(&"reveal_radius", reveal_radius)
			_glow_mat.set_shader_parameter(&"wave_active", wave_active)
			_glow_mat.set_shader_parameter(&"infusion_strength", infusion)
			_glow_mat.set_shader_parameter(&"cyan_glow_color", _data.cyan_rim_color)
			_glow_mat.set_shader_parameter(&"cyan_core_color", _data.cyan_core_color)

	_chest_core.visible = opening > 0.005
	if _chest_core.visible and _chest_idx >= 0:
		_chest_core.transform = rig_to_effect * _skeleton.get_bone_global_pose(_chest_idx) * _chest_rest_inv
		_core_mat.set_shader_parameter(&"opening", opening)
		_core_mat.set_shader_parameter(&"surge", pulse * 1.25)
		_core_mat.set_shader_parameter(&"settled", settled)
		_chest_light.visible = true
		_chest_light.light_energy = _data.idle_light_energy * opening + _data.burst_light_energy * pulse
	else:
		_chest_light.visible = false

	_update_burst_waves(chest_world, burst_age)
	_update_dorsal_crests(rig_to_effect, crawl_progress)
	if update_tail_pose:
		_update_tail_evolutions(rig_to_effect, crawl_progress)


func hide_all() -> void:
	clear_petrification()
	_set_legacy_tip_hidden(false)
	if _body_mesh != null:
		_body_mesh.material_override = null
	if _glow_mesh != null:
		_glow_mesh.material_override = null
	if _chest_core != null:
		_chest_core.hide()
	if _chest_light != null:
		_chest_light.visible = false
	if _burst_shell != null:
		_burst_shell.hide()
	if _floor_gust != null:
		_floor_gust.hide()
	if _halberd_root != null:
		_halberd_root.hide()
	if _tail_vortex_root != null:
		_tail_vortex_root.hide()
	for crest: MeshInstance3D in _dorsal_crests:
		crest.hide()


func apply_petrification(base_y: float, top_y: float, progress: float) -> void:
	var p := clampf(progress, 0.0, 1.0)
	if _petrify_body_mat != null and _body_mesh != null:
		_petrify_body_mat.set_shader_parameter(&"base_y", base_y)
		_petrify_body_mat.set_shader_parameter(&"top_y", top_y)
		_petrify_body_mat.set_shader_parameter(&"petrify_progress", p)
		_petrify_body_mat.set_shader_parameter(&"rim_color", _data.cyan_rim_color)
		_petrify_body_mat.set_shader_parameter(&"bright_color", _data.cyan_core_color)
		_body_mesh.material_override = _petrify_body_mat
	if _petrify_glow_mat != null and _glow_mesh != null:
		_petrify_glow_mat.set_shader_parameter(&"base_y", base_y)
		_petrify_glow_mat.set_shader_parameter(&"top_y", top_y)
		_petrify_glow_mat.set_shader_parameter(&"petrify_progress", p)
		_petrify_glow_mat.set_shader_parameter(&"rim_color", _data.cyan_rim_color)
		_petrify_glow_mat.set_shader_parameter(&"bright_color", _data.cyan_core_color)
		_glow_mesh.material_override = _petrify_glow_mat
	if _petrify_glow_mat != null:
		if _halberd_blades_mi != null:
			_halberd_blades_mi.material_override = _petrify_glow_mat
		if _halberd_spear_mi != null:
			_halberd_spear_mi.material_override = _petrify_glow_mat

	# Tắt dần các dải gió sống, lõi xoáy ngực và vòng đuôi khi tượng đá hoàn thiện.
	var live_fade := 1.0 - smoothstep(0.05, 0.55, p)
	if _chest_core != null:
		_chest_core.visible = live_fade > 0.02
	if _chest_light != null:
		_chest_light.visible = live_fade > 0.02
		_chest_light.light_energy = _data.idle_light_energy * live_fade
	if _tail_vortex_root != null:
		_tail_vortex_root.visible = live_fade > 0.02
	if _vortex_mat_a != null:
		_vortex_mat_a.set_shader_parameter(&"alpha_mult", live_fade)
	if _vortex_mat_b != null:
		_vortex_mat_b.set_shader_parameter(&"alpha_mult", live_fade)
	if _dorsal_mat != null:
		_dorsal_mat.set_shader_parameter(&"alpha_mult", 0.94 * live_fade)
	for crest: MeshInstance3D in _dorsal_crests:
		crest.visible = live_fade > 0.02


func clear_petrification() -> void:
	if _halberd_blades_mi != null and _halberd_blade_mat != null:
		_halberd_blades_mi.material_override = _halberd_blade_mat
	if _halberd_spear_mi != null and _halberd_spear_mat != null:
		_halberd_spear_mi.material_override = _halberd_spear_mat
	if _vortex_mat_a != null:
		_vortex_mat_a.set_shader_parameter(&"alpha_mult", 1.0)
	if _vortex_mat_b != null:
		_vortex_mat_b.set_shader_parameter(&"alpha_mult", 1.0)
	if _dorsal_mat != null:
		_dorsal_mat.set_shader_parameter(&"alpha_mult", 0.94)


func is_phase_two_applied() -> bool:
	return _body_mesh != null and (_body_mesh.material_override == _body_mat or _body_mesh.material_override == _petrify_body_mat) and _halberd_root != null and _halberd_root.visible


func get_halberd_root() -> Node3D:
	return _halberd_root


func get_tail_vortex_root() -> Node3D:
	return _tail_vortex_root


func _locate_rig_meshes() -> void:
	for node: Node in _actor.model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.name.contains("Glow"):
			_glow_mesh = mi
		elif mi.name.contains("Ashwing"):
			_body_mesh = mi


func _set_legacy_tip_hidden(hidden: bool) -> void:
	if hidden == _legacy_tip_hidden:
		return
	_legacy_tip_hidden = hidden
	if hidden:
		if _phase_two_body == null and _phase_one_body != null:
			_phase_two_body = _mesh_without_legacy_tip(_phase_one_body)
		if _phase_two_glow == null and _phase_one_glow != null:
			_phase_two_glow = _mesh_without_legacy_tip(_phase_one_glow)
	if _phase_one_body != null:
		_body_mesh.mesh = _phase_two_body if hidden else _phase_one_body
	if _phase_one_glow != null:
		_glow_mesh.mesh = _phase_two_glow if hidden else _phase_one_glow


static func _mesh_without_legacy_tip(source: Mesh) -> Mesh:
	var source_mesh := source as ArrayMesh
	if source_mesh == null:
		return source

	var result := ArrayMesh.new()
	result.blend_shape_mode = source_mesh.blend_shape_mode
	for shape_index: int in source_mesh.get_blend_shape_count():
		result.add_blend_shape(source_mesh.get_blend_shape_name(shape_index))

	for surface: int in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var removed := _find_legacy_tip_vertices(positions, indices)
		arrays[Mesh.ARRAY_INDEX] = _filter_tip_indices(indices, removed)

		var lods: Dictionary = {}
		var surface_data := RenderingServer.mesh_get_surface(source.get_rid(), surface)
		var index_stride := RenderingServer.mesh_surface_get_format_index_stride(source.surface_get_format(surface), positions.size())
		for lod: Dictionary in surface_data.get("lods", []):
			var raw: PackedByteArray = lod["index_data"]
			var lod_indices: PackedInt32Array
			if index_stride == 2:
				lod_indices.resize(raw.size() >> 1)
				for i: int in lod_indices.size():
					lod_indices[i] = raw.decode_u16(i * 2)
			else:
				lod_indices = raw.to_int32_array()
			var filtered := _filter_tip_indices(lod_indices, removed)
			if not filtered.is_empty():
				lods[lod["edge_length"]] = filtered

		var skin_flags: int = source.surface_get_format(surface) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		var blend_shapes := source_mesh.surface_get_blend_shape_arrays(surface)
		result.add_surface_from_arrays(source_mesh.surface_get_primitive_type(surface), arrays, blend_shapes, lods, skin_flags)
		result.surface_set_material(surface, source.surface_get_material(surface))
	return result


static func _find_legacy_tip_vertices(positions: PackedVector3Array, indices: PackedInt32Array) -> PackedByteArray:
	# Hàn các bản sao tại rìa UV để tìm trọn từng mảnh, không cắt ngang mặt đuôi.
	var parents := PackedInt32Array()
	parents.resize(positions.size())
	parents.fill(-1)
	var welded: Dictionary[Vector3, int] = {}
	for i: int in positions.size():
		var point := positions[i]
		if point.z < LEGACY_TIP_REGION_Z:
			var key := point.snapped(POSITION_WELD_STEP)
			if not welded.has(key):
				welded[key] = i
			parents[i] = welded[key]

	for i: int in range(0, indices.size(), 3):
		var a := indices[i]
		var b := indices[i + 1]
		var c := indices[i + 2]
		if parents[a] >= 0 and parents[b] >= 0 and parents[c] >= 0:
			var root := _find_component(parents, a)
			parents[_find_component(parents, b)] = root
			parents[_find_component(parents, c)] = root

	var tip_components: Dictionary[int, bool] = {}
	for i: int in positions.size():
		if positions[i].z < LEGACY_TIP_END_Z:
			tip_components[_find_component(parents, i)] = true

	var removed := PackedByteArray()
	removed.resize(positions.size())
	for i: int in parents.size():
		if parents[i] >= 0 and tip_components.has(_find_component(parents, i)):
			removed[i] = 1
	return removed


static func _find_component(parents: PackedInt32Array, index: int) -> int:
	var root := index
	while parents[root] != root:
		root = parents[root]
	parents[index] = root
	return root


static func _filter_tip_indices(indices: PackedInt32Array, removed: PackedByteArray) -> PackedInt32Array:
	var kept := PackedInt32Array()
	for i: int in range(0, indices.size(), 3):
		var a := indices[i]
		var b := indices[i + 1]
		var c := indices[i + 2]
		if removed[a] == 0 and removed[b] == 0 and removed[c] == 0:
			kept.append(a)
			kept.append(b)
			kept.append(c)
	return kept


func _init_surface_materials() -> void:
	_body_mat = ShaderMaterial.new()
	_body_mat.shader = BODY_SHADER
	_glow_mat = ShaderMaterial.new()
	_glow_mat.shader = GLOW_SHADER
	_petrify_body_mat = ShaderMaterial.new()
	_petrify_body_mat.shader = PETRIFY_SHADER
	_petrify_body_mat.set_shader_parameter(&"is_glow_surface", 0.0)
	_petrify_glow_mat = ShaderMaterial.new()
	_petrify_glow_mat.shader = PETRIFY_SHADER
	_petrify_glow_mat.set_shader_parameter(&"is_glow_surface", 1.0)


func _build_chest_core() -> void:
	# Đĩa xoáy Cyclone cong nhẹ ôm sát mặt trước xương ức trong rest-pose của rig.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tris: Array[Vector2] = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]
	for r_i: int in 6:
		for c_i: int in 6:
			for uv_p: Vector2 in tris:
				var u := (c_i + uv_p.x) / 6.0
				var v := (r_i + uv_p.y) / 6.0
				var lx := (u * 2.0 - 1.0) * 0.86
				var ly := 3.42 + (1.0 - v * 2.0) * 0.80
				var lz := 1.63 - lx * lx * 0.22 - pow(v * 2.0 - 1.0, 2.0) * 0.14
				st.set_uv(Vector2(u, v))
				st.add_vertex(Vector3(lx, ly, lz))
	_core_mat = ShaderMaterial.new()
	_core_mat.shader = CORE_SHADER
	_chest_core = _create_fx_mesh("ChestCycloneCore", st.commit(), _core_mat)

	_chest_light = OmniLight3D.new()
	_chest_light.name = &"CycloneChestLight"
	_chest_light.position = Vector3(0.0, 3.45, 2.15)
	_chest_light.light_color = _data.cyan_rim_color
	_chest_light.omni_range = 10.5
	_chest_light.omni_attenuation = 1.4
	_chest_light.shadow_enabled = false
	_chest_light.visible = false
	_chest_core.add_child(_chest_light)


func _build_burst_waves() -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 12
	sphere.rings = 6
	_burst_shell_mat = ShaderMaterial.new()
	_burst_shell_mat.shader = BURST_SHADER
	_burst_shell_mat.set_shader_parameter(&"mode", 3.0)
	_burst_shell_mat.set_shader_parameter(&"spin_speed", 9.0)
	_burst_shell = _create_fx_mesh("ChestBurstShell", sphere, _burst_shell_mat)

	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	_floor_gust_mat = ShaderMaterial.new()
	_floor_gust_mat.shader = BURST_SHADER
	_floor_gust_mat.set_shader_parameter(&"mode", 0.0)
	_floor_gust_mat.set_shader_parameter(&"spin_speed", 7.0)
	_floor_gust = _create_fx_mesh("FloorGustRing", quad, _floor_gust_mat)


func _build_halberd() -> void:
	# Xây trực tiếp theo trục xương tail_10: +Y hướng thẳng ra chóp đuôi, ±X hai bên cánh liềm, -Z lên trên.
	_halberd_root = Node3D.new()
	_halberd_root.name = &"CycloneHalberd"
	add_child(_halberd_root)

	var st_blades := SurfaceTool.new()
	st_blades.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		_append_crescent_blade(st_blades, side)
	st_blades.generate_normals()
	_halberd_blade_mat = StandardMaterial3D.new()
	_halberd_blade_mat.albedo_color = Color(0.863, 0.910, 0.925, 1.0)
	_halberd_blade_mat.metallic = 0.25
	_halberd_blade_mat.roughness = 0.34
	_halberd_blade_mat.emission_enabled = true
	_halberd_blade_mat.emission = Color(0.24, 0.85, 0.88, 1.0)
	_halberd_blade_mat.emission_energy_multiplier = 0.42
	_halberd_blade_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_halberd_blades_mi = MeshInstance3D.new()
	_halberd_blades_mi.name = &"HalberdBlades"
	_halberd_blades_mi.mesh = st_blades.commit()
	_halberd_blades_mi.material_override = _halberd_blade_mat
	_halberd_blades_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_halberd_root.add_child(_halberd_blades_mi)

	var st_spear := SurfaceTool.new()
	st_spear.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_diamond_spear(st_spear)
	st_spear.generate_normals()
	_halberd_spear_mat = ShaderMaterial.new()
	_halberd_spear_mat.shader = BURST_SHADER
	_halberd_spear_mat.set_shader_parameter(&"mode", 2.0)
	_halberd_spear_mat.set_shader_parameter(&"alpha_mult", 1.0)
	_halberd_spear_mi = MeshInstance3D.new()
	_halberd_spear_mi.name = &"HalberdSpear"
	_halberd_spear_mi.mesh = st_spear.commit()
	_halberd_spear_mi.material_override = _halberd_spear_mat
	_halberd_spear_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_halberd_root.add_child(_halberd_spear_mi)
	_halberd_root.hide()


func _append_crescent_blade(st: SurfaceTool, side: float) -> void:
	# Khớp vòng cổ đuôi tại y = -0.08..0.22 rồi vung hai lưỡi liềm lớn vát cạnh sắc ra ±X.
	var outer: Array[Vector3] = [
		Vector3(side * 0.22, -0.05, 0.0),
		Vector3(side * 0.96, 0.16, 0.0),
		Vector3(side * 1.32, 0.72, -0.04),
		Vector3(side * 1.05, 1.48, -0.06),
		Vector3(side * 0.44, 0.98, -0.02),
	]
	var inner: Array[Vector3] = [
		Vector3(side * 0.12, 0.04, 0.0),
		Vector3(side * 0.64, 0.34, 0.0),
		Vector3(side * 0.88, 0.76, -0.02),
		Vector3(side * 0.70, 1.18, -0.04),
		Vector3(side * 0.28, 0.74, 0.0),
	]
	var ridge: Array[Vector3] = [
		Vector3(side * 0.17, 0.0, 0.0),
		Vector3(side * 0.80, 0.25, 0.0),
		Vector3(side * 1.08, 0.74, -0.03),
		Vector3(side * 0.88, 1.32, -0.05),
		Vector3(side * 0.36, 0.86, -0.01),
	]
	for k: int in ridge.size():
		var w := 0.095 - float(k) * 0.012
		var p_top: Vector3 = ridge[k] + Vector3(0.0, 0.0, -w)
		var p_bot: Vector3 = ridge[k] + Vector3(0.0, 0.0, w)
		ridge[k] = p_top
		if k < ridge.size() - 1:
			var next_w := 0.095 - float(k + 1) * 0.012
			var n_mid := Vector3(side * (0.80 if k == 0 else (1.08 if k == 1 else (0.88 if k == 2 else 0.36))),
				0.25 if k == 0 else (0.74 if k == 1 else (1.32 if k == 2 else 0.86)),
				0.0 if k == 0 else (-0.03 if k == 1 else (-0.05 if k == 2 else -0.01)))
			var n_top := n_mid + Vector3(0.0, 0.0, -next_w)
			var n_bot := n_mid + Vector3(0.0, 0.0, next_w)
			_add_quad(st, outer[k], outer[k + 1], n_top, p_top)
			_add_quad(st, p_top, n_top, inner[k + 1], inner[k])
			_add_quad(st, p_bot, n_bot, outer[k + 1], outer[k])
			_add_quad(st, inner[k], inner[k + 1], n_bot, p_bot)
	# Mũi nhọn đầu liềm (k=2..3 nối ra chóp ở k=3)
	_add_tri(st, outer[3], Vector3(side * 1.24, 1.66, -0.06), ridge[3])
	_add_tri(st, inner[3], ridge[3], Vector3(side * 1.24, 1.66, -0.06))


func _append_diamond_spear(st: SurfaceTool) -> void:
	# Mũi giáo gió pha lê 4 cạnh dọc trục +Y từ y = 0.14 đến y = 2.68.
	var base := Vector3(0.0, 0.14, 0.0)
	var mid_l := Vector3(0.37, 0.84, 0.0)
	var mid_r := Vector3(-0.37, 0.84, 0.0)
	var mid_u := Vector3(0.0, 0.84, -0.17)
	var mid_d := Vector3(0.0, 0.84, 0.17)
	var tip := Vector3(0.0, 2.68, -0.04)
	var pairs: Array[Array] = [[mid_l, mid_u], [mid_u, mid_r], [mid_r, mid_d], [mid_d, mid_l]]
	for a: Array in pairs:
		_add_tri_uv(st, base, a[0] as Vector3, a[1] as Vector3, Vector2(0, 0.1), Vector2(0.5, 0.4), Vector2(0.5, 0.4))
		_add_tri_uv(st, a[0] as Vector3, tip, a[1] as Vector3, Vector2(0.5, 0.4), Vector2(1.0, 1.0), Vector2(0.5, 0.4))


func _build_tail_vortex() -> void:
	_tail_vortex_root = Node3D.new()
	_tail_vortex_root.name = &"TailVortexRing"
	add_child(_tail_vortex_root)

	_vortex_mat_a = ShaderMaterial.new()
	_vortex_mat_a.shader = BURST_SHADER
	_vortex_mat_a.set_shader_parameter(&"mode", 1.0)
	_vortex_mat_a.set_shader_parameter(&"spin_speed", 7.2)
	_vortex_ring_a = _create_vortex_collar("VortexInner", 0.66, 0.18, _vortex_mat_a)
	_vortex_ring_a.rotation_degrees = Vector3(11.0, 0.0, -8.0)
	_tail_vortex_root.add_child(_vortex_ring_a)

	_vortex_mat_b = ShaderMaterial.new()
	_vortex_mat_b.shader = BURST_SHADER
	_vortex_mat_b.set_shader_parameter(&"mode", 1.0)
	_vortex_mat_b.set_shader_parameter(&"spin_speed", -5.6)
	_vortex_ring_b = _create_vortex_collar("VortexOuter", 0.92, 0.14, _vortex_mat_b)
	_vortex_ring_b.rotation_degrees = Vector3(-13.0, 0.0, 10.0)
	_tail_vortex_root.add_child(_vortex_ring_b)
	_tail_vortex_root.hide()


func _create_vortex_collar(node_name: String, radius: float, half_band: float, mat: ShaderMaterial) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 14
	for i: int in segs:
		var a0 := float(i) / segs * TAU
		var a1 := float(i + 1) / segs * TAU
		var p0 := Vector3(cos(a0) * radius, -half_band, sin(a0) * radius)
		var p1 := Vector3(cos(a1) * radius, -half_band, sin(a1) * radius)
		var q0 := Vector3(cos(a0) * (radius * 1.12), half_band, sin(a0) * (radius * 1.12))
		var q1 := Vector3(cos(a1) * (radius * 1.12), half_band, sin(a1) * (radius * 1.12))
		var u0 := float(i) / segs
		var u1 := float(i + 1) / segs
		st.set_uv(Vector2(u0, 0.0))
		st.add_vertex(p0)
		st.set_uv(Vector2(u1, 0.0))
		st.add_vertex(p1)
		st.set_uv(Vector2(u1, 1.0))
		st.add_vertex(q1)
		st.set_uv(Vector2(u0, 0.0))
		st.add_vertex(p0)
		st.set_uv(Vector2(u1, 1.0))
		st.add_vertex(q1)
		st.set_uv(Vector2(u0, 1.0))
		st.add_vertex(q0)
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _build_dorsal_crests() -> void:
	_dorsal_mat = ShaderMaterial.new()
	_dorsal_mat.shader = BURST_SHADER
	_dorsal_mat.set_shader_parameter(&"mode", 2.0)
	_dorsal_mat.set_shader_parameter(&"alpha_mult", 0.94)

	# Trục +Z của spine_01..03 hướng lên trên và ra sau khỏi lưng rồng.
	var scales := [1.18, 1.04, 0.86]
	for idx: int in scales.size():
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var s: float = scales[idx]
		var f0 := Vector3(0.0, 0.34 * s, 0.38)
		var b0 := Vector3(0.0, -0.32 * s, 0.36)
		var l0 := Vector3(0.11 * s, -0.04, 0.38)
		var r0 := Vector3(-0.11 * s, -0.04, 0.38)
		var apex := Vector3(0.0, -0.62 * s, 0.56 + 1.05 * s)
		_add_tri_uv(st, f0, l0, apex, Vector2(0, 0.1), Vector2(0, 0.2), Vector2(1, 1))
		_add_tri_uv(st, l0, b0, apex, Vector2(0, 0.2), Vector2(0, 0.1), Vector2(1, 1))
		_add_tri_uv(st, b0, r0, apex, Vector2(0, 0.1), Vector2(0, 0.2), Vector2(1, 1))
		_add_tri_uv(st, r0, f0, apex, Vector2(0, 0.2), Vector2(0, 0.1), Vector2(1, 1))
		st.generate_normals()
		var mi := _create_fx_mesh("DorsalCrest_%d" % idx, st.commit(), _dorsal_mat)
		_dorsal_crests.append(mi)


func _update_burst_waves(chest_world: Vector3, burst_age: float) -> void:
	if burst_age < 0.0 or burst_age > 0.92:
		_burst_shell.hide()
		_floor_gust.hide()
		return

	var shell_u := clampf(burst_age / 0.58, 0.0, 1.0)
	if shell_u < 1.0:
		var r := lerpf(0.75, 8.6, 1.0 - pow(1.0 - shell_u, 2.3))
		_burst_shell.global_position = chest_world
		_burst_shell.scale = Vector3.ONE * r
		_burst_shell_mat.set_shader_parameter(&"alpha_mult", pow(1.0 - shell_u, 1.7) * 0.82)
		_burst_shell.show()
	else:
		_burst_shell.hide()

	var floor_u := clampf(burst_age / 0.88, 0.0, 1.0)
	if floor_u < 1.0:
		var fr := lerpf(1.8, 12.8, 1.0 - pow(1.0 - floor_u, 2.0))
		_floor_gust.global_transform = Transform3D(
			Basis(Vector3(fr, 0, 0), Vector3(0, 0, -fr), Vector3(0, 1, 0)),
			_actor.global_position + Vector3(0.0, 0.22, 0.0)
		)
		_floor_gust_mat.set_shader_parameter(&"alpha_mult", pow(1.0 - floor_u, 1.55) * 0.95)
		_floor_gust.show()
	else:
		_floor_gust.hide()


func _update_dorsal_crests(rig_to_effect: Transform3D, crawl_progress: float) -> void:
	var trigger := [0.16, 0.22, 0.29]
	for idx: int in _dorsal_crests.size():
		var bone_idx: int = _spine_indices[idx]
		var crest := _dorsal_crests[idx]
		var bloom := smoothstep(trigger[idx], trigger[idx] + 0.14, crawl_progress)
		if bone_idx < 0 or bloom <= 0.005:
			crest.hide()
			continue
		var pop := bloom + 0.18 * sin(bloom * PI)
		crest.transform = rig_to_effect * _skeleton.get_bone_global_pose(bone_idx)
		crest.scale = Vector3.ONE * pop
		crest.show()


func _update_tail_evolutions(rig_to_effect: Transform3D, crawl_progress: float) -> void:
	var t_bloom := smoothstep(_data.tail_bloom_progress, minf(1.0, _data.tail_bloom_progress + 0.18), crawl_progress)
	if t_bloom <= 0.005:
		_halberd_root.hide()
		_tail_vortex_root.hide()
		return
	var pop := t_bloom + 0.14 * sin(t_bloom * PI)
	if _tail_10_idx >= 0:
		_set_legacy_tip_hidden(true)
		_halberd_root.transform = rig_to_effect * _skeleton.get_bone_global_pose(_tail_10_idx)
		_halberd_root.scale = Vector3.ONE * pop
		_halberd_root.show()
	if _tail_09_idx >= 0:
		var pose_09 := _skeleton.get_bone_global_pose(_tail_09_idx)
		_tail_vortex_root.transform = rig_to_effect * pose_09 * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.28, 0.0))
		_tail_vortex_root.scale = Vector3.ONE * pop
		_vortex_ring_a.rotation.y = _spin_angle * 4.8
		_vortex_ring_b.rotation.y = -_spin_angle * 3.6
		_tail_vortex_root.show()


func _create_fx_mesh(node_name: String, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.hide()
	return mi


func _add_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)


func _add_tri_uv(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, uva: Vector2, uvb: Vector2, uvc: Vector2) -> void:
	st.set_uv(uva)
	st.add_vertex(a)
	st.set_uv(uvb)
	st.add_vertex(b)
	st.set_uv(uvc)
	st.add_vertex(c)


func _add_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_add_tri(st, a, b, c)
	_add_tri(st, a, c, d)
