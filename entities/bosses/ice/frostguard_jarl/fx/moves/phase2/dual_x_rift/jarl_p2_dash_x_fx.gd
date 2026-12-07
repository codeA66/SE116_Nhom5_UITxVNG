class_name JarlP2DashXFx
extends Node3D
## VFX đường cảnh báo thẳng & cặp vệt chém song dao chữ X 2 tầng stylized bám suốt hành lang lao xung phong Phase 2.
## Hoạt động độc lập trên arena để vệt chém chữ X tiếp tục vuốt tan mượt sau khi gấu dừng giữ dáng hoặc đổi state.

const WARN_SHADER := preload("res://entities/bosses/ice/frostguard_jarl/fx/moves/phase2/dual_x_rift/jarl_p2_x_warning.gdshader")
const TRAIL_FADE_TIME: float = 0.34

enum Mode { LANE, DASHING, FADING, DONE }

var _mode: Mode = Mode.LANE
var _origin: Vector3 = Vector3.ZERO
var _dir: Vector3 = Vector3.BACK
var _length: float = 12.0
var _width: float = 2.9
var _yaw: float = 0.0
var _seed: float = 0.0
var _fade_elapsed: float = 0.0
var _tail_start: float = 0.12

var _lane_mesh: MeshInstance3D
var _lane_mat: ShaderMaterial
var _trail_root: Node3D
var _trail_l1_mats: Array[ShaderMaterial] = []
var _trail_l2_mats: Array[ShaderMaterial] = []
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
	_width = maxf(width, 1.4)
	_yaw = atan2(_dir.x, _dir.z)

	global_position = _origin
	rotation = Vector3(0.0, _yaw, 0.0)

	_lane_mesh = MeshInstance3D.new()
	_lane_mesh.name = &"DashLaneTelegraph"
	_lane_mesh.mesh = _build_lane_quad_mesh(_width, _length, 0.055)
	_lane_mat = ShaderMaterial.new()
	_lane_mat.shader = WARN_SHADER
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


## Chuyển từ đường cảnh báo sang dựng cặp dải After-Slash chữ X 2 tầng stylized dọc theo toàn bộ quãng lao thực tế.
func begin_dash_trails(origin: Vector3, dir_flat: Vector3, dash_length: float) -> void:
	_origin = origin
	var nd := Vector3(dir_flat.x, 0.0, dir_flat.z).normalized()
	if not nd.is_zero_approx():
		_dir = nd
		_yaw = atan2(_dir.x, _dir.z)
	var actual_len := maxf(dash_length, 2.0)
	global_position = _origin
	rotation = Vector3(0.0, _yaw, 0.0)

	if is_instance_valid(_lane_mesh):
		_lane_mesh.scale = Vector3(1.0, 1.0, actual_len / _length)
	if _lane_mat != null:
		_lane_mat.set_shader_parameter(&"progress", 1.08)
		_lane_mat.set_shader_parameter(&"lock_progress", 1.0)
		_lane_mat.set_shader_parameter(&"fade", 0.65)

	_trail_root = Node3D.new()
	_trail_root.name = &"DashXSlashRibbons"
	add_child(_trail_root)
	_trail_l1_mats.clear()
	_trail_l2_mats.clear()

	# Cặp dải cắt chữ X nghiêng đối xứng (+18° và -18° hướng mặt lên camera 38m) bắt chéo rộng suốt hành lang lao!
	var ribbon_w_l1 := clampf(_width * 0.72, 1.35, 2.85)
	var ribbon_w_l2 := ribbon_w_l1 * 1.48
	for side_idx: int in range(2):
		var sign_s := -1.0 if side_idx == 0 else 1.0
		var roll_rad := deg_to_rad(18.0 * sign_s)
		var x_shift := sign_s * 0.18

		var mat1 := ShaderMaterial.new()
		mat1.shader = WARN_SHADER
		mat1.set_shader_parameter(&"mode", 2)
		mat1.set_shader_parameter(&"layer_role", 0.0)
		mat1.set_shader_parameter(&"arc_head", 0.02)
		mat1.set_shader_parameter(&"arc_tail", -0.06)
		mat1.set_shader_parameter(&"fade", 1.0)
		mat1.set_shader_parameter(&"intensity", 1.36)
		mat1.set_shader_parameter(&"seed", _seed + float(side_idx) * 5.7)

		var mi1 := MeshInstance3D.new()
		mi1.mesh = _build_x_ribbon_mesh(actual_len, ribbon_w_l1, 1.55, roll_rad, x_shift, sign_s)
		mi1.material_override = mat1
		mi1.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_trail_root.add_child(mi1)
		_trail_l1_mats.append(mat1)

		var mat2 := ShaderMaterial.new()
		mat2.shader = WARN_SHADER
		mat2.set_shader_parameter(&"mode", 2)
		mat2.set_shader_parameter(&"layer_role", 1.0)
		mat2.set_shader_parameter(&"arc_head", 0.02)
		mat2.set_shader_parameter(&"arc_tail", -0.14)
		mat2.set_shader_parameter(&"fade", 0.88)
		mat2.set_shader_parameter(&"intensity", 1.18)
		mat2.set_shader_parameter(&"seed", _seed + float(side_idx) * 9.3 + 2.1)

		var mi2 := MeshInstance3D.new()
		mi2.mesh = _build_x_ribbon_mesh(actual_len, ribbon_w_l2, 1.65, roll_rad, x_shift * 1.15, sign_s)
		mi2.material_override = mat2
		mi2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_trail_root.add_child(mi2)
		_trail_l2_mats.append(mat2)

	_dash_light = OmniLight3D.new()
	_dash_light.light_color = Color(0.20, 0.82, 1.0)
	_dash_light.omni_range = 9.5
	_dash_light.light_energy = 2.8
	_dash_light.shadow_enabled = false
	_dash_light.position = Vector3(0.0, 1.55, 0.0)
	add_child(_dash_light)

	_mode = Mode.DASHING


func update_dash_progress(u: float, current_dist: float) -> void:
	if _mode != Mode.DASHING:
		return
	var head := clampf(u * 1.05, 0.02, 1.06)
	var tail := clampf(head - 0.82, -0.08, 0.30)
	_tail_start = tail
	for m1: ShaderMaterial in _trail_l1_mats:
		m1.set_shader_parameter(&"arc_head", head)
		m1.set_shader_parameter(&"arc_tail", tail)
	for m2: ShaderMaterial in _trail_l2_mats:
		m2.set_shader_parameter(&"arc_head", head)
		m2.set_shader_parameter(&"arc_tail", maxf(tail - 0.14, -0.14))
	if _lane_mat != null:
		_lane_mat.set_shader_parameter(&"fade", lerpf(0.65, 0.18, clampf(u, 0.0, 1.0)))
	if is_instance_valid(_dash_light):
		_dash_light.position = Vector3(0.0, 1.55, current_dist)


func finish_dash_trails() -> void:
	if _mode == Mode.DONE or _mode == Mode.FADING:
		return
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
	var ease_u := 1.0 - pow(1.0 - u, 2.0)
	var tail_now := lerpf(_tail_start, 1.12, ease_u)
	var fade_now := 1.0 - smoothstep_f(0.25, 1.0, u)
	for m1: ShaderMaterial in _trail_l1_mats:
		m1.set_shader_parameter(&"arc_head", 1.08)
		m1.set_shader_parameter(&"arc_tail", tail_now)
		m1.set_shader_parameter(&"fade", fade_now)
	for m2: ShaderMaterial in _trail_l2_mats:
		m2.set_shader_parameter(&"arc_head", 1.06)
		m2.set_shader_parameter(&"arc_tail", maxf(tail_now - 0.15, 0.0))
		m2.set_shader_parameter(&"fade", fade_now * 0.85)
	if _lane_mat != null:
		_lane_mat.set_shader_parameter(&"fade", lerpf(0.18, 0.0, u))
	if is_instance_valid(_dash_light):
		_dash_light.light_energy = lerpf(2.8, 0.0, u)
	if u >= 1.0:
		_mode = Mode.DONE
		set_process(false)
		queue_free()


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


## Dựng dải chém 3D uốn vắt chéo nhau thành chữ X dọc chiều dài hành lang lao (+Z).
static func _build_x_ribbon_mesh(
	length: float,
	ribbon_width: float,
	center_y: float,
	roll_rad: float,
	x_offset: float,
	cross_sign: float
) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SEGS: int = 18
	var hw := ribbon_width * 0.5
	var side_vec := Vector3(cos(roll_rad), sin(roll_rad), 0.0) * hw
	for i: int in range(SEGS):
		var u0 := float(i) / float(SEGS)
		var u1 := float(i + 1) / float(SEGS)
		var z0 := u0 * length
		var z1 := u1 * length
		# Hai dải bắt chéo rộng ngang qua tâm đoạn lao (tạo hình chữ X rõ nét cả nhìn ngang lẫn nhìn từ camera trên cao 38m).
		var cx0 := lerpf(cross_sign * 1.65, -cross_sign * 1.65, u0) + x_offset
		var cx1 := lerpf(cross_sign * 1.65, -cross_sign * 1.65, u1) + x_offset
		var cy0 := center_y + sin(u0 * PI) * 0.28 + cross_sign * (0.42 - u0 * 0.84)
		var cy1 := center_y + sin(u1 * PI) * 0.28 + cross_sign * (0.42 - u1 * 0.84)
		var c0 := Vector3(cx0, cy0, z0)
		var c1 := Vector3(cx1, cy1, z1)
		var a0 := c0 - side_vec
		var b0 := c0 + side_vec
		var a1 := c1 - side_vec
		var b1 := c1 + side_vec
		st.set_uv(Vector2(u0, 0.0)); st.add_vertex(a0)
		st.set_uv(Vector2(u1, 0.0)); st.add_vertex(a1)
		st.set_uv(Vector2(u1, 1.0)); st.add_vertex(b1)
		st.set_uv(Vector2(u0, 0.0)); st.add_vertex(a0)
		st.set_uv(Vector2(u1, 1.0)); st.add_vertex(b1)
		st.set_uv(Vector2(u0, 1.0)); st.add_vertex(b0)
	st.generate_normals()
	return st.commit()


static func smoothstep_f(e0: float, e1: float, x: float) -> float:
	var t := clampf((x - e0) / maxf(e1 - e0, 0.0001), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)
