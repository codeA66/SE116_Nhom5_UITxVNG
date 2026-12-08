class_name JarlP2DashXFx
extends Node3D
## VFX 6 tầng chuyên biệt cho đòn Phase 2 — Song Dao Lướt Chém Dấu X:
## 1) Đường cảnh báo lao thẳng trên sàn (giữ dễ đọc hướng lao);
## 2) Vòng phá âm băng vuông góc hướng lao lúc bật tốc, giữa giao cắt và phanh dừng;
## 3) Vỏ khí động lực xuyên không 2 lớp (Volumetric Cryo Slipstream Cone) bọc quanh thân gấu khi lao;
## 4) Cặp lưỡi liềm chém chữ X cong 3D bất đối xứng (mép cắt trắng-cyan sắc lẹm + khoét giọt băng stylized);
## 5) Tầng sương băng đuổi sau + các sợi tia rạch mảnh song song (hairline micro-cuts);
## 6) Vệt băng cào sàn hình V/X sát mặt đất + lóe giao điểm không gian ngay tâm chữ X.

const LANE_SHADER := preload("res://entities/bosses/ice/frostguard_jarl/fx/moves/phase2/dual_x_rift/jarl_p2_x_warning.gdshader")
const SLASH_SHADER := preload("res://entities/bosses/ice/frostguard_jarl/fx/moves/phase2/dual_x_rift/jarl_p2_dash_x_slash.gdshader")
const TRAIL_FADE_TIME: float = 0.44
const WAKE_FADE_TIME: float = 0.68

enum Mode { LANE, DASHING, FADING, DONE }

var _mode: Mode = Mode.LANE
var _origin: Vector3 = Vector3.ZERO
var _dir: Vector3 = Vector3.BACK
var _length: float = 12.0
var _actual_length: float = 12.0
var _width: float = 2.9
var _yaw: float = 0.0
var _seed: float = 0.0
var _fade_elapsed: float = 0.0
var _dash_u_last: float = 0.0
var _tail_start: float = 0.12
var _mid_fx_fired: bool = false
var _brake_fx_fired: bool = false

var _lane_mesh: MeshInstance3D
var _lane_mat: ShaderMaterial
var _trail_root: Node3D
var _trail_l1_mats: Array[ShaderMaterial] = []
var _trail_l2_mats: Array[ShaderMaterial] = []
var _wake_mesh: MeshInstance3D
var _wake_mat: ShaderMaterial
var _slipstream_root: Node3D
var _slip_mats: Array[ShaderMaterial] = []
var _slip_inner_mi: MeshInstance3D
var _slip_outer_mi: MeshInstance3D
var _dash_light: OmniLight3D


func _ready() -> void:
	set_process(false)


## Khởi tạo đường cảnh báo lao thẳng từ vị trí gấu hướng theo dir với chiều dài length và bề rộng width.
func begin_lane(origin: Vector3, dir_flat: Vector3, length: float, width: float) -> void:
	_seed = randf_range(0.0, 28.0)
	_origin = origin
	_dir = Vector3(dir_flat.x, 0.0, dir_flat.z).normalized()
	if _dir.is_zero_approx():
		_dir = Vector3.BACK
	_length = maxf(length, 2.5)
	_actual_length = _length
	_width = maxf(width, 1.4)
	_yaw = atan2(_dir.x, _dir.z)

	global_position = _origin
	rotation = Vector3(0.0, _yaw, 0.0)

	_lane_mesh = MeshInstance3D.new()
	_lane_mesh.name = &"DashLaneTelegraph"
	_lane_mesh.mesh = _build_lane_quad_mesh(_width, _length, 0.055)
	_lane_mat = ShaderMaterial.new()
	_lane_mat.shader = LANE_SHADER
	_lane_mat.set_shader_parameter(&"mode", 0)
	_lane_mat.set_shader_parameter(&"progress", 0.15)
	_lane_mat.set_shader_parameter(&"lock_progress", 0.0)
	_lane_mat.set_shader_parameter(&"fade", 0.92)
	_lane_mat.set_shader_parameter(&"intensity", 1.25)
	_lane_mat.set_shader_parameter(&"lane_length", _length)
	_lane_mat.set_shader_parameter(&"seed", _seed)
	_lane_mesh.material_override = _lane_mat
	_lane_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_lane_mesh)

	_mode = Mode.LANE


## Cập nhật hướng, chiều dài và tiến độ khóa đường cảnh báo trong pha windup.
func update_lane(origin: Vector3, dir_flat: Vector3, length: float, reveal_u: float, lock_u: float) -> void:
	if _mode != Mode.LANE:
		return
	_origin = origin
	var nd := Vector3(dir_flat.x, 0.0, dir_flat.z).normalized()
	if not nd.is_zero_approx():
		_dir = nd
		_yaw = atan2(_dir.x, _dir.z)
	var new_len := maxf(length, 2.5)
	global_position = _origin
	rotation = Vector3(0.0, _yaw, 0.0)
	if is_instance_valid(_lane_mesh):
		_lane_mesh.scale = Vector3(1.0, 1.0, new_len / _length)
	if _lane_mat != null:
		_lane_mat.set_shader_parameter(&"progress", clampf(reveal_u, 0.05, 1.08))
		_lane_mat.set_shader_parameter(&"lock_progress", clampf(lock_u, 0.0, 1.0))
		_lane_mat.set_shader_parameter(&"lane_length", new_len)


## Dựng toàn bộ tổ hợp 6 tầng hiệu ứng lướt & After-Slash chữ X cong đa lớp dọc quãng lao thực tế.
func begin_dash_trails(origin: Vector3, dir_flat: Vector3, dash_length: float) -> void:
	_origin = origin
	var nd := Vector3(dir_flat.x, 0.0, dir_flat.z).normalized()
	if not nd.is_zero_approx():
		_dir = nd
		_yaw = atan2(_dir.x, _dir.z)
	_actual_length = maxf(dash_length, 2.0)
	_mid_fx_fired = false
	_brake_fx_fired = false
	_dash_u_last = 0.0
	global_position = _origin
	rotation = Vector3(0.0, _yaw, 0.0)

	if is_instance_valid(_lane_mesh):
		_lane_mesh.scale = Vector3(1.0, 1.0, _actual_length / _length)
	if _lane_mat != null:
		_lane_mat.set_shader_parameter(&"progress", 1.08)
		_lane_mat.set_shader_parameter(&"lock_progress", 1.0)
		_lane_mat.set_shader_parameter(&"fade", 0.45)

	_trail_root = Node3D.new()
	_trail_root.name = &"DashXMultiLayerRoot"
	add_child(_trail_root)
	_trail_l1_mats.clear()
	_trail_l2_mats.clear()
	_slip_mats.clear()

	# Tầng 1: Vòng phá âm khởi phát đặt vuông góc hướng lao ngay chân xuất phát cú lướt.
	_spawn_mach_ring(Vector3(0.0, 1.62, 0.65), clampf(_width * 1.35, 3.4, 5.8), 0.34, 1.44)

	# Tầng 2: Vỏ khí động lực băng 2 lớp (Slipstream Cone) bọc quanh thân gấu lao theo mũi lướt.
	_build_slipstream_cone()

	# Tầng 3 & 4: Cặp lưỡi liềm chữ X cong 3D bất đối xứng + tầng sương đuổi & tia rạch mảnh song song.
	var blade_w := clampf(_width * 0.84, 1.95, 3.85)
	var veil_w := blade_w * 1.52
	var cross_span := clampf(_width * 0.72, 1.85, 3.45)
	for side_idx: int in range(2):
		var sign_s := -1.0 if side_idx == 0 else 1.0
		var main_roll := deg_to_rad(14.0 * sign_s)
		var crest_roll := deg_to_rad(-36.0 * sign_s)

		var mat1 := ShaderMaterial.new()
		mat1.shader = SLASH_SHADER
		mat1.set_shader_parameter(&"mode", 0)
		mat1.set_shader_parameter(&"arc_head", 0.02)
		mat1.set_shader_parameter(&"arc_tail", -0.06)
		mat1.set_shader_parameter(&"fade", 1.0)
		mat1.set_shader_parameter(&"intensity", 1.36)
		mat1.set_shader_parameter(&"seed", _seed + float(side_idx) * 6.1)
		_trail_l1_mats.append(mat1)

		# Cánh chém chính rộng nhìn cực rõ từ camera chéo 38m.
		var mi_main := MeshInstance3D.new()
		mi_main.mesh = _build_curved_scythe_ribbon_mesh(_actual_length, blade_w, cross_span, 1.56, main_roll, sign_s)
		mi_main.material_override = mat1
		mi_main.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_trail_root.add_child(mi_main)

		# Cánh phụ nghiêng chéo 3D tạo khối lưỡi sắc đa góc độ không bị phẳng dẹt.
		var mi_crest := MeshInstance3D.new()
		mi_crest.mesh = _build_curved_scythe_ribbon_mesh(_actual_length, blade_w * 0.64, cross_span * 0.94, 1.62, crest_roll, sign_s)
		mi_crest.material_override = mat1
		mi_crest.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_trail_root.add_child(mi_crest)

		# Tầng 4: Dải sương băng bán trong suốt rộng hơn + 3 sợi tia rạch mảnh song song.
		var mat2 := ShaderMaterial.new()
		mat2.shader = SLASH_SHADER
		mat2.set_shader_parameter(&"mode", 1)
		mat2.set_shader_parameter(&"arc_head", 0.02)
		mat2.set_shader_parameter(&"arc_tail", -0.14)
		mat2.set_shader_parameter(&"fade", 0.90)
		mat2.set_shader_parameter(&"intensity", 1.24)
		mat2.set_shader_parameter(&"seed", _seed + float(side_idx) * 9.7 + 2.3)
		_trail_l2_mats.append(mat2)

		var mi_veil := MeshInstance3D.new()
		mi_veil.mesh = _build_curved_scythe_ribbon_mesh(_actual_length, veil_w, cross_span * 1.10, 1.48, deg_to_rad(8.0 * sign_s), sign_s)
		mi_veil.material_override = mat2
		mi_veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_trail_root.add_child(mi_veil)

	# Tầng 5: Vệt trượt băng cào sàn hình V/X sát mặt đất dọc suốt hành lang lao.
	_wake_mat = ShaderMaterial.new()
	_wake_mat.shader = SLASH_SHADER
	_wake_mat.set_shader_parameter(&"mode", 4)
	_wake_mat.set_shader_parameter(&"arc_head", 0.02)
	_wake_mat.set_shader_parameter(&"arc_tail", -0.10)
	_wake_mat.set_shader_parameter(&"fade", 0.92)
	_wake_mat.set_shader_parameter(&"intensity", 1.22)
	_wake_mat.set_shader_parameter(&"lane_length", _actual_length)
	_wake_mat.set_shader_parameter(&"seed", _seed + 13.4)

	_wake_mesh = MeshInstance3D.new()
	_wake_mesh.name = &"DashGroundFrostWake"
	_wake_mesh.mesh = _build_lane_quad_mesh(clampf(_width * 1.55, 3.6, 8.0), _actual_length, 0.068)
	_wake_mesh.material_override = _wake_mat
	_wake_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_trail_root.add_child(_wake_mesh)

	_dash_light = OmniLight3D.new()
	_dash_light.light_color = Color(0.18, 0.84, 1.0)
	_dash_light.omni_range = 11.0
	_dash_light.light_energy = 3.2
	_dash_light.shadow_enabled = false
	_dash_light.position = Vector3(0.0, 1.60, 0.0)
	add_child(_dash_light)

	_mode = Mode.DASHING


func update_dash_progress(u: float, current_dist: float) -> void:
	if _mode != Mode.DASHING:
		return
	var uc := clampf(u, 0.0, 1.0)
	_dash_u_last = uc
	var head := clampf(uc * 1.06, 0.02, 1.08)
	var tail := clampf(head - 0.86, -0.08, 0.28)
	_tail_start = tail

	for m1: ShaderMaterial in _trail_l1_mats:
		m1.set_shader_parameter(&"arc_head", head)
		m1.set_shader_parameter(&"arc_tail", tail)
	for m2: ShaderMaterial in _trail_l2_mats:
		m2.set_shader_parameter(&"arc_head", head)
		m2.set_shader_parameter(&"arc_tail", maxf(tail - 0.16, -0.16))
	if _wake_mat != null:
		_wake_mat.set_shader_parameter(&"arc_head", head)
		_wake_mat.set_shader_parameter(&"arc_tail", -0.08)
	if _lane_mat != null:
		_lane_mat.set_shader_parameter(&"fade", lerpf(0.45, 0.08, uc))

	if is_instance_valid(_slipstream_root):
		_slipstream_root.position = Vector3(0.0, 1.55, current_dist + 1.05)
		var slip_fade := sin(clampf(uc * 1.15, 0.05, 0.98) * PI)
		for sm: ShaderMaterial in _slip_mats:
			sm.set_shader_parameter(&"fade", clampf(slip_fade * 0.96, 0.18, 0.95))
		if is_instance_valid(_slip_inner_mi):
			_slip_inner_mi.rotation.z = uc * 7.2
		if is_instance_valid(_slip_outer_mi):
			_slip_outer_mi.rotation.z = -uc * 5.4

	# Tầng 6: Đúng khoảnh khắc cắt ngang giao điểm X giữa đường lao -> bung lóe cắt chữ X + vòng phá âm giữa sân!
	if not _mid_fx_fired and uc >= 0.42:
		_mid_fx_fired = true
		var mid_z := _actual_length * 0.50
		_spawn_mach_ring(Vector3(0.0, 1.65, mid_z), clampf(_width * 1.55, 3.8, 6.6), 0.38, 1.50)
		_spawn_mid_cross_glint(Vector3(0.0, 1.72, mid_z), clampf(_width * 1.95, 4.6, 8.2), 0.36)

	if is_instance_valid(_dash_light):
		_dash_light.position = Vector3(0.0, 1.60, current_dist)


func finish_dash_trails() -> void:
	if _mode == Mode.DONE or _mode == Mode.FADING:
		return
	if not _brake_fx_fired and is_instance_valid(_trail_root):
		_brake_fx_fired = true
		_spawn_mach_ring(Vector3(0.0, 1.48, _actual_length), clampf(_width * 1.12, 2.6, 4.8), 0.34, 1.32)
	_mode = Mode.FADING
	_fade_elapsed = 0.0
	set_process(true)


func force_cancel() -> void:
	if _mode == Mode.DONE:
		return
	_mode = Mode.DONE
	set_process(false)
	queue_free()


func on_boss_died() -> void:
	force_cancel()


func _process(delta: float) -> void:
	if _mode != Mode.FADING:
		set_process(false)
		return
	_fade_elapsed += delta
	var u := clampf(_fade_elapsed / TRAIL_FADE_TIME, 0.0, 1.0)
	var ease_u := 1.0 - pow(1.0 - u, 2.1)
	var tail_now := lerpf(_tail_start, 1.14, ease_u)
	var fade_now := 1.0 - smoothstep_f(0.22, 1.0, u)

	for m1: ShaderMaterial in _trail_l1_mats:
		m1.set_shader_parameter(&"arc_head", 1.10)
		m1.set_shader_parameter(&"arc_tail", tail_now)
		m1.set_shader_parameter(&"fade", fade_now)
	for m2: ShaderMaterial in _trail_l2_mats:
		m2.set_shader_parameter(&"arc_head", 1.08)
		m2.set_shader_parameter(&"arc_tail", maxf(tail_now - 0.18, 0.0))
		m2.set_shader_parameter(&"fade", fade_now * 0.88)

	# Vỏ khí động lực tan nhanh khi gấu phanh dừng.
	var slip_fade := 1.0 - smoothstep_f(0.0, 0.34, u)
	for sm: ShaderMaterial in _slip_mats:
		sm.set_shader_parameter(&"fade", slip_fade * 0.72)
	if is_instance_valid(_slipstream_root):
		_slipstream_root.scale = Vector3.ONE * lerpf(1.0, 1.28, clampf(u * 2.4, 0.0, 1.0))

	# Vệt cào băng trên sàn lưu dấu dài hơn một chút rồi mới tan sạch.
	var wake_u := clampf(_fade_elapsed / WAKE_FADE_TIME, 0.0, 1.0)
	if _wake_mat != null:
		_wake_mat.set_shader_parameter(&"arc_head", 1.08)
		_wake_mat.set_shader_parameter(&"arc_tail", lerpf(-0.08, 1.06, wake_u * wake_u))
		_wake_mat.set_shader_parameter(&"fade", (1.0 - smoothstep_f(0.32, 1.0, wake_u)) * 0.88)

	if _lane_mat != null:
		_lane_mat.set_shader_parameter(&"fade", lerpf(0.08, 0.0, u))
	if is_instance_valid(_dash_light):
		_dash_light.light_energy = lerpf(3.2, 0.0, u)

	if wake_u >= 1.0:
		_mode = Mode.DONE
		set_process(false)
		queue_free()


func _build_slipstream_cone() -> void:
	_slipstream_root = Node3D.new()
	_slipstream_root.name = &"CryoSlipstreamCone"
	_slipstream_root.position = Vector3(0.0, 1.55, 0.85)
	_trail_root.add_child(_slipstream_root)

	var inner_mat := ShaderMaterial.new()
	inner_mat.shader = SLASH_SHADER
	inner_mat.set_shader_parameter(&"mode", 2)
	inner_mat.set_shader_parameter(&"fade", 0.92)
	inner_mat.set_shader_parameter(&"intensity", 1.38)
	inner_mat.set_shader_parameter(&"seed", _seed + 4.2)
	_slip_mats.append(inner_mat)

	_slip_inner_mi = MeshInstance3D.new()
	_slip_inner_mi.mesh = _build_cone_shell_mesh(5.8, 0.34, 2.35)
	_slip_inner_mi.material_override = inner_mat
	_slip_inner_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_slipstream_root.add_child(_slip_inner_mi)

	var outer_mat := ShaderMaterial.new()
	outer_mat.shader = SLASH_SHADER
	outer_mat.set_shader_parameter(&"mode", 2)
	outer_mat.set_shader_parameter(&"fade", 0.78)
	outer_mat.set_shader_parameter(&"intensity", 1.26)
	outer_mat.set_shader_parameter(&"seed", _seed + 11.7)
	_slip_mats.append(outer_mat)

	_slip_outer_mi = MeshInstance3D.new()
	_slip_outer_mi.mesh = _build_cone_shell_mesh(7.2, 0.55, 3.25)
	_slip_outer_mi.material_override = outer_mat
	_slip_outer_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_slipstream_root.add_child(_slip_outer_mi)


func _spawn_mach_ring(local_pos: Vector3, diameter: float, duration: float, intensity_v: float) -> void:
	if not is_instance_valid(_trail_root):
		return
	var ring := _OneShotSlashQuad.new()
	_trail_root.add_child(ring)
	ring.position = local_pos
	ring.play(3, diameter, duration, intensity_v, false)


func _spawn_mid_cross_glint(local_pos: Vector3, diameter: float, duration: float) -> void:
	if not is_instance_valid(_trail_root):
		return
	var glint := _OneShotSlashQuad.new()
	_trail_root.add_child(glint)
	glint.position = local_pos
	glint.play(5, diameter, duration, 1.48, true)


static func _build_lane_quad_mesh(width: float, length: float, y_h: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := width * 0.5
	var p0 := Vector3(-hw, y_h, 0.0)
	var p1 := Vector3(hw, y_h, 0.0)
	var p2 := Vector3(hw, y_h, length)
	var p3 := Vector3(-hw, y_h, length)
	st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(p0)
	st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(p1)
	st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(p2)
	st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(p0)
	st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(p2)
	st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(p3)
	st.generate_normals()
	return st.commit()


## Dựng dải lưỡi liềm chữ X 3D vồng cong bất đối xứng: phình rộng mạnh ở giữa giao điểm và vót nhọn 2 đầu,
## mép UV.y=1 luôn hướng ra ngoài vòng cung để viền cắt trắng sắc gọn uốn dọc đúng dáng lưỡi liềm anime!
static func _build_curved_scythe_ribbon_mesh(
	length: float,
	max_width: float,
	cross_half_span: float,
	center_y: float,
	roll_rad: float,
	cross_sign: float
) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SEGS: int = 24
	var out_dir := Vector3(cos(roll_rad) * cross_sign, sin(roll_rad), 0.0).normalized()
	for i: int in range(SEGS):
		var u0 := float(i) / float(SEGS)
		var u1 := float(i + 1) / float(SEGS)
		var p0 := _scythe_spine_pos(u0, length, cross_half_span, center_y, cross_sign)
		var p1 := _scythe_spine_pos(u1, length, cross_half_span, center_y, cross_sign)
		# Phình rộng rõ nét ở đoạn giữa (vùng chém qua Player), vót mũi nhọn sắc ở 2 đầu.
		var w0 := max_width * (0.16 + 0.84 * pow(sin(u0 * PI), 0.62))
		var w1 := max_width * (0.16 + 0.84 * pow(sin(u1 * PI), 0.62))
		# Mép cắt ngoài (UV.y = 1.0) đẩy mạnh ra ngoài cung cong; bụng trong (UV.y = 0.0) ôm sâu vào tâm cắt.
		var in0 := p0 - out_dir * (w0 * 0.62)
		var out0 := p0 + out_dir * (w0 * 0.38)
		var in1 := p1 - out_dir * (w1 * 0.62)
		var out1 := p1 + out_dir * (w1 * 0.38)
		st.set_uv(Vector2(u0, 0.0)); st.add_vertex(in0)
		st.set_uv(Vector2(u1, 0.0)); st.add_vertex(in1)
		st.set_uv(Vector2(u1, 1.0)); st.add_vertex(out1)
		st.set_uv(Vector2(u0, 0.0)); st.add_vertex(in0)
		st.set_uv(Vector2(u1, 1.0)); st.add_vertex(out1)
		st.set_uv(Vector2(u0, 1.0)); st.add_vertex(out0)
	st.generate_normals()
	return st.commit()


static func _scythe_spine_pos(u: float, length: float, cross_half_span: float, center_y: float, cross_sign: float) -> Vector3:
	var z := u * length
	# Đường cong chữ S uyển chuyển: vồng rộng ở 2 đầu và cắt chéo sắc gọn đúng tâm chữ X (u = 0.50, x = 0)!
	var s_bow := sin(u * TAU) * (cross_half_span * 0.24) * cross_sign
	var x := lerpf(cross_sign * cross_half_span * 1.15, -cross_sign * cross_half_span * 1.15, u) + s_bow
	var y := center_y + sin(u * PI) * 0.46 + cross_sign * (0.48 - u * 0.96)
	return Vector3(x, y, z)


## Dựng vỏ nón khí động lực mở rộng ngược về -Z (mũi ở Z=0 -> đuôi ở Z=-cone_len).
static func _build_cone_shell_mesh(cone_len: float, nose_r: float, tail_r: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const RING_SEGS: int = 20
	const LEN_SEGS: int = 8
	for j: int in range(LEN_SEGS):
		var v0 := float(j) / float(LEN_SEGS)
		var v1 := float(j + 1) / float(LEN_SEGS)
		var r0 := lerpf(nose_r, tail_r, pow(v0, 0.78))
		var r1 := lerpf(nose_r, tail_r, pow(v1, 0.78))
		var z0 := -v0 * cone_len
		var z1 := -v1 * cone_len
		for i: int in range(RING_SEGS):
			var u0 := float(i) / float(RING_SEGS)
			var u1 := float(i + 1) / float(RING_SEGS)
			var a0 := u0 * TAU
			var a1 := u1 * TAU
			var p00 := Vector3(cos(a0) * r0, sin(a0) * r0, z0)
			var p10 := Vector3(cos(a1) * r0, sin(a1) * r0, z0)
			var p11 := Vector3(cos(a1) * r1, sin(a1) * r1, z1)
			var p01 := Vector3(cos(a0) * r1, sin(a0) * r1, z1)
			st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_uv(Vector2(u1, v0)); st.add_vertex(p10)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_uv(Vector2(u0, v1)); st.add_vertex(p01)
	st.generate_normals()
	return st.commit()


static func smoothstep_f(e0: float, e1: float, x: float) -> float:
	var t := clampf((x - e0) / maxf(e1 - e0, 0.0001), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


# ---------- Hiệu ứng 1 nhịp dùng nội bộ (Vòng phá âm / Lóe cắt giao điểm X, tự hủy khi hết) ----------

class _OneShotSlashQuad extends Node3D:
	var _mi: MeshInstance3D
	var _mat: ShaderMaterial
	var _elapsed: float = 0.0
	var _dur: float = 0.32
	var _is_glint: bool = false

	func play(shader_mode: int, diameter: float, duration: float, intensity_v: float, tilt_camera: bool) -> void:
		_dur = maxf(duration, 0.10)
		_is_glint = tilt_camera
		_mi = MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(diameter, diameter)
		_mi.mesh = qm
		_mat = ShaderMaterial.new()
		_mat.shader = JarlP2DashXFx.SLASH_SHADER
		_mat.set_shader_parameter(&"mode", shader_mode)
		_mat.set_shader_parameter(&"progress", 0.0)
		_mat.set_shader_parameter(&"fade", 1.0)
		_mat.set_shader_parameter(&"intensity", intensity_v)
		_mat.set_shader_parameter(&"seed", randf_range(0.0, 20.0))
		_mi.material_override = _mat
		_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if tilt_camera:
			# Nghiêng về hướng camera chéo trên cao 38m (tọa độ cục bộ của node đã xoay theo hướng lao).
			_mi.rotation_degrees = Vector3(-52.0, 0.0, 0.0)
		add_child(_mi)

	func _process(delta: float) -> void:
		_elapsed += delta
		var u := clampf(_elapsed / _dur, 0.0, 1.0)
		if _mat != null:
			var ease_u := 1.0 - pow(1.0 - u, 2.2)
			_mat.set_shader_parameter(&"progress", ease_u)
			_mat.set_shader_parameter(&"fade", 1.0 - JarlP2DashXFx.smoothstep_f(0.32, 1.0, u))
		if is_instance_valid(_mi):
			var sc := lerpf(0.65, 1.28, u) if not _is_glint else lerpf(0.75, 1.18, u)
			_mi.scale = Vector3.ONE * sc
		if u >= 1.0:
			queue_free()
