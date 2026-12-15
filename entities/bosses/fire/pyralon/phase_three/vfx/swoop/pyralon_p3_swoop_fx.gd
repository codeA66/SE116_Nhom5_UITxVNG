class_name PyralonP3SwoopFx
extends Node3D
## Bộ VFX chuyên biệt cho Đòn 3 Phase 3 (Lao chéo Thái Dương + 4 đợt Lướt Ngang Hỏa Tốc):
## - Tia đường chéo cảnh báo trên không + vòng tròn cảnh báo dưới sàn tại player
## - Đường băng cảnh báo lướt ngang có mũi tên lửa cuộn + sao chói lúc khóa hướng
## - Pool vệt lửa cánh & dư ảnh lửa vàng-cam nhẹ, zero allocation mỗi frame, an toàn WebGL2/Compatibility.

const SWOOP_SHADER := preload("res://entities/bosses/fire/pyralon/phase_three/vfx/swoop/pyralon_p3_swoop_fx.gdshader")
const TRAIL_POOL_SIZE: int = 6
const AFTERIMAGE_POOL_SIZE: int = 8

static var _beam_mesh: ArrayMesh
static var _plane_unit: PlaneMesh
static var _wing_ghost_mesh: ArrayMesh

var _diag_beam: MeshInstance3D
var _diag_mat: ShaderMaterial
var _target_ring: MeshInstance3D
var _ring_mat: ShaderMaterial
var _dash_lane: MeshInstance3D
var _lane_mat: ShaderMaterial
var _lock_glint: MeshInstance3D
var _glint_mat: StandardMaterial3D
var _glint_timer: float = 0.0

var _trail_nodes: Array[MeshInstance3D] = []
var _trail_mats: Array[ShaderMaterial] = []
var _trail_ages: PackedFloat32Array = PackedFloat32Array()
var _trail_lifes: PackedFloat32Array = PackedFloat32Array()

var _ghost_nodes: Array[MeshInstance3D] = []
var _ghost_mats: Array[ShaderMaterial] = []
var _ghost_ages: PackedFloat32Array = PackedFloat32Array()
var _ghost_lifes: PackedFloat32Array = PackedFloat32Array()


func _ready() -> void:
	top_level = true
	_ensure_shared_meshes()
	_build_nodes()
	clear_all()


static func _ensure_shared_meshes() -> void:
	if _plane_unit == null:
		_plane_unit = PlaneMesh.new()
		_plane_unit.size = Vector2(1.0, 1.0)
	if _beam_mesh == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var hw := 0.24
		var verts_h := [Vector3(-hw, 0.0, 0.0), Vector3(hw, 0.0, 0.0), Vector3(hw, 0.0, 1.0), Vector3(-hw, 0.0, 1.0)]
		var verts_v := [Vector3(0.0, -hw, 0.0), Vector3(0.0, hw, 0.0), Vector3(0.0, hw, 1.0), Vector3(0.0, -hw, 1.0)]
		for quad: Array in [verts_h, verts_v]:
			st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(quad[0])
			st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(quad[1])
			st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(quad[2])
			st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(quad[0])
			st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(quad[2])
			st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(quad[3])
		_beam_mesh = st.commit()
	if _wing_ghost_mesh == null:
		# Hình bóng đôi cánh phượng hoàng lửa nhẹ tối đa cho dư ảnh khi lướt siêu tốc.
		var st2 := SurfaceTool.new()
		st2.begin(Mesh.PRIMITIVE_TRIANGLES)
		var wing_pts := [
			Vector3(0.0, 0.85, 0.0), Vector3(-2.3, 1.75, -0.55), Vector3(-0.35, 0.15, -0.15),
			Vector3(0.0, 0.85, 0.0), Vector3(0.35, 0.15, -0.15), Vector3(2.3, 1.75, -0.55),
			Vector3(-0.35, 0.15, -0.15), Vector3(-2.3, 1.75, -0.55), Vector3(-1.35, -0.20, -0.25),
			Vector3(0.35, 0.15, -0.15), Vector3(1.35, -0.20, -0.25), Vector3(2.3, 1.75, -0.55),
		]
		var wing_uvs := [
			Vector2(0.5, 0.0), Vector2(0.0, 0.4), Vector2(0.4, 0.8),
			Vector2(0.5, 0.0), Vector2(0.6, 0.8), Vector2(1.0, 0.4),
			Vector2(0.4, 0.8), Vector2(0.0, 0.4), Vector2(0.2, 1.0),
			Vector2(0.6, 0.8), Vector2(0.8, 1.0), Vector2(1.0, 0.4),
		]
		for i: int in wing_pts.size():
			st2.set_uv(wing_uvs[i])
			st2.add_vertex(wing_pts[i])
		_wing_ghost_mesh = st2.commit()


func _build_nodes() -> void:
	_diag_mat = _make_shader_mat(0, 5)
	_diag_beam = _make_mesh(_beam_mesh, _diag_mat)
	_diag_beam.extra_cull_margin = 40.0

	_ring_mat = _make_shader_mat(1, 4)
	_target_ring = _make_mesh(_plane_unit, _ring_mat)
	_target_ring.extra_cull_margin = 8.0

	_lane_mat = _make_shader_mat(2, 4)
	_dash_lane = _make_mesh(_plane_unit, _lane_mat)
	_dash_lane.extra_cull_margin = 20.0

	_glint_mat = StandardMaterial3D.new()
	_glint_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glint_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glint_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_glint_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_glint_mat.albedo_color = Color(1.0, 0.90, 0.42, 0.95)
	var orb := SphereMesh.new()
	orb.radius = 0.52
	orb.height = 1.04
	orb.radial_segments = 12
	orb.rings = 6
	_lock_glint = _make_mesh(orb, _glint_mat)

	_trail_ages.resize(TRAIL_POOL_SIZE)
	_trail_lifes.resize(TRAIL_POOL_SIZE)
	for i: int in TRAIL_POOL_SIZE:
		var mat := _make_shader_mat(3, 5)
		var mi := _make_mesh(_plane_unit, mat)
		mi.extra_cull_margin = 24.0
		_trail_mats.append(mat)
		_trail_nodes.append(mi)
		_trail_ages[i] = 0.0
		_trail_lifes[i] = 0.0

	_ghost_ages.resize(AFTERIMAGE_POOL_SIZE)
	_ghost_lifes.resize(AFTERIMAGE_POOL_SIZE)
	for i: int in AFTERIMAGE_POOL_SIZE:
		var mat := _make_shader_mat(3, 5)
		var mi := _make_mesh(_wing_ghost_mesh, mat)
		mi.extra_cull_margin = 8.0
		_ghost_mats.append(mat)
		_ghost_nodes.append(mi)
		_ghost_ages[i] = 0.0
		_ghost_lifes[i] = 0.0


func _make_shader_mat(mode_val: int, prio: int) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SWOOP_SHADER
	mat.render_priority = prio
	mat.set_shader_parameter(&"mode", mode_val)
	mat.set_shader_parameter(&"progress", 1.0)
	mat.set_shader_parameter(&"lock_t", 0.0)
	mat.set_shader_parameter(&"fade_t", 0.0)
	return mat


func _make_mesh(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.top_level = true
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.hide()
	add_child(mi)
	return mi


func show_aerial_telegraph(sky_pos: Vector3, floor_pos: Vector3, radius: float, progress: float, lock_t: float) -> void:
	var delta_vec := floor_pos - sky_pos
	var dist := maxf(delta_vec.length(), 0.25)
	var fwd := delta_vec / dist
	var up_ref := Vector3.RIGHT if absf(fwd.dot(Vector3.UP)) > 0.94 else Vector3.UP
	var right := up_ref.cross(fwd).normalized()
	var ortho_up := fwd.cross(right).normalized()
	_diag_beam.global_transform = Transform3D(Basis(right, ortho_up, fwd * dist), sky_pos)
	_diag_mat.set_shader_parameter(&"progress", clampf(progress, 0.0, 1.0))
	_diag_mat.set_shader_parameter(&"lock_t", clampf(lock_t, 0.0, 1.0))
	_diag_mat.set_shader_parameter(&"fade_t", 0.0)
	_diag_beam.show()

	var diam := maxf(radius, 1.0) * 2.0
	_target_ring.global_transform = Transform3D(Basis.IDENTITY.scaled(Vector3(diam, 1.0, diam)), floor_pos + Vector3.UP * 0.06)
	_ring_mat.set_shader_parameter(&"progress", clampf(progress, 0.0, 1.0))
	_ring_mat.set_shader_parameter(&"lock_t", clampf(lock_t, 0.0, 1.0))
	_ring_mat.set_shader_parameter(&"fade_t", 0.0)
	_target_ring.show()


func hide_aerial_telegraph() -> void:
	if is_instance_valid(_diag_beam):
		_diag_beam.hide()
	if is_instance_valid(_target_ring):
		_target_ring.hide()


func show_dash_lane(origin: Vector3, dir_flat: Vector3, dist: float, width: float, progress: float, lock_t: float) -> void:
	var fwd := dir_flat.slide(Vector3.UP)
	fwd = fwd.normalized() if fwd.length_squared() > 0.001 else Vector3.BACK
	var right := Vector3.UP.cross(fwd).normalized()
	var len_val := maxf(dist, 1.0)
	var center := origin + fwd * (len_val * 0.5) + Vector3.UP * 0.065
	_dash_lane.global_transform = Transform3D(Basis(right * maxf(width, 1.0), Vector3.UP, fwd * len_val), center)
	_lane_mat.set_shader_parameter(&"progress", clampf(progress, 0.05, 1.0))
	_lane_mat.set_shader_parameter(&"lock_t", clampf(lock_t, 0.0, 1.0))
	_lane_mat.set_shader_parameter(&"fade_t", 0.0)
	_dash_lane.show()


func hide_dash_lane() -> void:
	if is_instance_valid(_dash_lane):
		_dash_lane.hide()


func flash_lock_glint(world_pos: Vector3) -> void:
	_glint_timer = 0.24
	_lock_glint.global_position = world_pos
	_lock_glint.scale = Vector3.ONE * 1.45
	_glint_mat.albedo_color = Color(1.0, 0.92, 0.45, 0.96)
	_lock_glint.show()
	set_process(true)


func spawn_flight_trail(from_pos: Vector3, to_pos: Vector3, width: float, life: float = 0.48) -> void:
	var slot := _pick_oldest_slot(_trail_ages, _trail_lifes)
	var vec := to_pos - from_pos
	var dist := maxf(vec.length(), 0.25)
	var fwd := vec / dist
	var up_ref := Vector3.RIGHT if absf(fwd.dot(Vector3.UP)) > 0.94 else Vector3.UP
	var right := up_ref.cross(fwd).normalized()
	var ortho_up := fwd.cross(right).normalized()
	var mid := (from_pos + to_pos) * 0.5
	var mi := _trail_nodes[slot]
	# Đặt dọc theo đoạn lao (-fwd là từ đầu tới đuôi để fade tự nhiên).
	mi.global_transform = Transform3D(Basis(right * maxf(width, 1.0), ortho_up, -fwd * dist), mid)
	var mat := _trail_mats[slot]
	mat.set_shader_parameter(&"progress", 1.0)
	mat.set_shader_parameter(&"lock_t", 1.0)
	mat.set_shader_parameter(&"fade_t", 0.0)
	_trail_ages[slot] = 0.0
	_trail_lifes[slot] = maxf(life, 0.12)
	mi.show()
	set_process(true)


func spawn_afterimage(world_pos: Vector3, forward_dir: Vector3, life: float = 0.42) -> void:
	var slot := _pick_oldest_slot(_ghost_ages, _ghost_lifes)
	var fwd := forward_dir.slide(Vector3.UP)
	fwd = fwd.normalized() if fwd.length_squared() > 0.001 else Vector3.BACK
	var right := Vector3.UP.cross(fwd).normalized()
	var mi := _ghost_nodes[slot]
	mi.global_transform = Transform3D(Basis(right, Vector3.UP, fwd), world_pos)
	var mat := _ghost_mats[slot]
	mat.set_shader_parameter(&"progress", 1.0)
	mat.set_shader_parameter(&"lock_t", 0.6)
	mat.set_shader_parameter(&"fade_t", 0.0)
	_ghost_ages[slot] = 0.0
	_ghost_lifes[slot] = maxf(life, 0.12)
	mi.show()
	set_process(true)


func clear_all() -> void:
	hide_aerial_telegraph()
	hide_dash_lane()
	_glint_timer = 0.0
	if is_instance_valid(_lock_glint):
		_lock_glint.hide()
	for i: int in _trail_nodes.size():
		_trail_lifes[i] = 0.0
		_trail_ages[i] = 0.0
		if is_instance_valid(_trail_nodes[i]):
			_trail_nodes[i].hide()
	for i: int in _ghost_nodes.size():
		_ghost_lifes[i] = 0.0
		_ghost_ages[i] = 0.0
		if is_instance_valid(_ghost_nodes[i]):
			_ghost_nodes[i].hide()
	set_process(false)


func is_aerial_warn_visible() -> bool:
	return is_instance_valid(_diag_beam) and is_instance_valid(_target_ring) and _diag_beam.visible and _target_ring.visible


func is_dash_lane_visible() -> bool:
	return is_instance_valid(_dash_lane) and _dash_lane.visible


func active_trail_count() -> int:
	var cnt := 0
	for i: int in _trail_nodes.size():
		if _trail_lifes[i] > 0.0 and is_instance_valid(_trail_nodes[i]) and _trail_nodes[i].visible:
			cnt += 1
	return cnt


func _process(delta: float) -> void:
	var any_busy := false
	if _glint_timer > 0.0:
		_glint_timer = maxf(0.0, _glint_timer - delta)
		var u := 1.0 - (_glint_timer / 0.24)
		_lock_glint.scale = Vector3.ONE * lerpf(1.45, 0.25, u)
		_glint_mat.albedo_color.a = (1.0 - u) * 0.96
		if _glint_timer <= 0.0:
			_lock_glint.hide()
		else:
			any_busy = true

	for i: int in _trail_nodes.size():
		if _trail_lifes[i] <= 0.0:
			continue
		_trail_ages[i] += delta
		var u := clampf(_trail_ages[i] / _trail_lifes[i], 0.0, 1.0)
		_trail_mats[i].set_shader_parameter(&"fade_t", u)
		if u >= 1.0:
			_trail_lifes[i] = 0.0
			_trail_nodes[i].hide()
		else:
			any_busy = true

	for i: int in _ghost_nodes.size():
		if _ghost_lifes[i] <= 0.0:
			continue
		_ghost_ages[i] += delta
		var u := clampf(_ghost_ages[i] / _ghost_lifes[i], 0.0, 1.0)
		_ghost_mats[i].set_shader_parameter(&"fade_t", u)
		if u >= 1.0:
			_ghost_lifes[i] = 0.0
			_ghost_nodes[i].hide()
		else:
			any_busy = true

	if not any_busy:
		set_process(false)


func _pick_oldest_slot(ages: PackedFloat32Array, lifes: PackedFloat32Array) -> int:
	var best_idx := 0
	var best_progress := -1.0
	for i: int in lifes.size():
		if lifes[i] <= 0.0:
			return i
		var prog := ages[i] / maxf(lifes[i], 0.01)
		if prog > best_progress:
			best_progress = prog
			best_idx = i
	return best_idx
