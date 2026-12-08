class_name JarlP2DashCleaveFx
extends Node3D
## VFX dùng riêng cho đòn Phase 2 — 2H Xung Phong Bổ Rìu & Chém Trời Giáng Mở Rộng:
## 1) Đường cảnh báo lao thẳng trên mặt sàn;
## 2) Dải After-Slash rìu chéo 2 tầng stylized (chém vát mạnh từ trên-phải xuống dưới-trái dọc hành lang lao);
## 3) Ấn cổ tự Bắc Âu 8 cánh & vòng xung Lam Cobalt bùng sáng khi rìu phồng nhẹ 1.22x và khi gọi Chém Trời Giáng.

const LANE_SLASH_SHADER := preload("res://entities/bosses/ice/frostguard_jarl/fx/moves/phase2/dual_x_rift/jarl_p2_x_warning.gdshader")
const SEAL_SHADER := preload("res://entities/bosses/ice/frostguard_jarl/fx/moves/phase2/blink/jarl_phase2_blink_seal.gdshader")
const TRAIL_FADE_TIME: float = 0.36

enum Mode { LANE, DASHING, FADING, DONE }

var _mode: Mode = Mode.LANE
var _origin: Vector3 = Vector3.ZERO
var _dir: Vector3 = Vector3.BACK
var _length: float = 12.0
var _width: float = 3.2
var _yaw: float = 0.0
var _seed: float = 0.0
var _fade_elapsed: float = 0.0
var _tail_start: float = 0.10

var _lane_mesh: MeshInstance3D
var _lane_mat: ShaderMaterial
var _trail_root: Node3D
var _trail_l1_mat: ShaderMaterial
var _trail_l2_mat: ShaderMaterial
var _dash_light: OmniLight3D


func _ready() -> void:
	set_process(false)


## Vòng xung năng lượng Lam Cobalt + tia sao lóe quanh đầu rìu khi rìu phồng nhẹ 1 nhịp ~1.22x trong pha gồng.
static func spawn_axe_surge_pulse(parent: Node, axe_world_pos: Vector3, fx: JarlIceFx = null) -> void:
	if not is_instance_valid(parent):
		return
	var ring := _OneShotSealFx.new()
	parent.add_child(ring)
	ring.global_position = axe_world_pos
	ring.play(2, 2.35, 0.34, true)
	JarlSlashAftermath.spawn_anticipation_flare(parent, axe_world_pos, 2.25, 0.24)
	JarlSlashAftermath.spawn_flash_light(parent, axe_world_pos, 5.2, 9.5, 0.24, Color(0.18, 0.78, 1.0))
	if is_instance_valid(fx):
		fx.spawn_shatter_burst(axe_world_pos, 14, 5.4, 0.85)


## Ấn cổ tự Bắc Âu 8 cánh bùng mở dưới chân gấu & quanh rìu đúng lúc kết thúc 0.50s giữ dáng gọi Chém Trời Giáng.
static func spawn_sky_summon_seal(parent: Node, ground_pos: Vector3, axe_world_pos: Vector3, radius: float = 3.4) -> void:
	if not is_instance_valid(parent):
		return
	var seal := _OneShotSealFx.new()
	parent.add_child(seal)
	seal.global_position = Vector3(ground_pos.x, ground_pos.y + 0.06, ground_pos.z)
	seal.play(0, maxf(radius, 2.0), 0.78, false)
	JarlSlashAftermath.spawn_anticipation_flare(parent, axe_world_pos, 2.65, 0.28)
	JarlSlashAftermath.spawn_flash_light(parent, axe_world_pos, 6.2, 11.5, 0.28, Color(0.22, 0.84, 1.0))


func begin_lane(origin: Vector3, dir_flat: Vector3, length: float, width: float) -> void:
	_seed = randf_range(0.0, 28.0)
	_origin = origin
	_dir = Vector3(dir_flat.x, 0.0, dir_flat.z).normalized()
	if _dir.is_zero_approx():
		_dir = Vector3.BACK
	_length = maxf(length, 2.5)
	_width = maxf(width, 1.5)
	_yaw = atan2(_dir.x, _dir.z)

	global_position = _origin
	rotation = Vector3(0.0, _yaw, 0.0)

	_lane_mesh = MeshInstance3D.new()
	_lane_mesh.name = &"AxeDashLaneTelegraph"
	_lane_mesh.mesh = _build_lane_quad_mesh(_width, _length, 0.055)
	_lane_mat = ShaderMaterial.new()
	_lane_mat.shader = LANE_SLASH_SHADER
	_lane_mat.set_shader_parameter(&"mode", 0)
	_lane_mat.set_shader_parameter(&"progress", 0.14)
	_lane_mat.set_shader_parameter(&"lock_progress", 0.0)
	_lane_mat.set_shader_parameter(&"fade", 0.92)
	_lane_mat.set_shader_parameter(&"intensity", 1.28)
	_lane_mat.set_shader_parameter(&"lane_length", _length)
	_lane_mat.set_shader_parameter(&"seed", _seed)
	_lane_mesh.material_override = _lane_mat
	_lane_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_lane_mesh)

	_mode = Mode.LANE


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


## Dựng dải After-Slash rìu bổ chéo 2 tầng stylized (một nhát bổ cực nặng vát từ trên-phải xuống dưới-trái dọc hành lang lao).
func begin_cleave_dash_trails(origin: Vector3, dir_flat: Vector3, dash_length: float) -> void:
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
		_lane_mat.set_shader_parameter(&"fade", 0.62)

	_trail_root = Node3D.new()
	_trail_root.name = &"AxeDashCleaveRibbons"
	add_child(_trail_root)

	var w_l1 := clampf(_width * 0.88, 1.8, 3.6)
	var w_l2 := w_l1 * 1.48

	_trail_l1_mat = ShaderMaterial.new()
	_trail_l1_mat.shader = LANE_SLASH_SHADER
	_trail_l1_mat.set_shader_parameter(&"mode", 2)
	_trail_l1_mat.set_shader_parameter(&"layer_role", 0.0)
	_trail_l1_mat.set_shader_parameter(&"arc_head", 0.02)
	_trail_l1_mat.set_shader_parameter(&"arc_tail", -0.06)
	_trail_l1_mat.set_shader_parameter(&"fade", 1.0)
	_trail_l1_mat.set_shader_parameter(&"intensity", 1.40)
	_trail_l1_mat.set_shader_parameter(&"seed", _seed + 3.4)

	var mi1 := MeshInstance3D.new()
	mi1.mesh = _build_diagonal_axe_ribbon_mesh(actual_len, w_l1, deg_to_rad(-24.0))
	mi1.material_override = _trail_l1_mat
	mi1.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_trail_root.add_child(mi1)

	# Dải bổ đứng hơi nghiêng tăng độ dày 3D rõ nét của lưỡi rìu bổ chéo khi nhìn từ camera chéo 38m.
	var mi1_crest := MeshInstance3D.new()
	mi1_crest.mesh = _build_diagonal_axe_ribbon_mesh(actual_len, w_l1 * 0.72, deg_to_rad(52.0))
	mi1_crest.material_override = _trail_l1_mat
	mi1_crest.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_trail_root.add_child(mi1_crest)

	_trail_l2_mat = ShaderMaterial.new()
	_trail_l2_mat.shader = LANE_SLASH_SHADER
	_trail_l2_mat.set_shader_parameter(&"mode", 2)
	_trail_l2_mat.set_shader_parameter(&"layer_role", 1.0)
	_trail_l2_mat.set_shader_parameter(&"arc_head", 0.02)
	_trail_l2_mat.set_shader_parameter(&"arc_tail", -0.14)
	_trail_l2_mat.set_shader_parameter(&"fade", 0.88)
	_trail_l2_mat.set_shader_parameter(&"intensity", 1.20)
	_trail_l2_mat.set_shader_parameter(&"seed", _seed + 8.9)

	var mi2 := MeshInstance3D.new()
	mi2.mesh = _build_diagonal_axe_ribbon_mesh(actual_len, w_l2, deg_to_rad(-18.0))
	mi2.material_override = _trail_l2_mat
	mi2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_trail_root.add_child(mi2)

	_dash_light = OmniLight3D.new()
	_dash_light.light_color = Color(0.20, 0.82, 1.0)
	_dash_light.omni_range = 10.5
	_dash_light.light_energy = 3.0
	_dash_light.shadow_enabled = false
	_dash_light.position = Vector3(0.0, 1.65, 0.0)
	add_child(_dash_light)

	_mode = Mode.DASHING


func update_dash_progress(u: float, current_dist: float) -> void:
	if _mode != Mode.DASHING:
		return
	var head := clampf(u * 1.05, 0.02, 1.06)
	var tail := clampf(head - 0.82, -0.08, 0.30)
	_tail_start = tail
	if _trail_l1_mat != null:
		_trail_l1_mat.set_shader_parameter(&"arc_head", head)
		_trail_l1_mat.set_shader_parameter(&"arc_tail", tail)
	if _trail_l2_mat != null:
		_trail_l2_mat.set_shader_parameter(&"arc_head", head)
		_trail_l2_mat.set_shader_parameter(&"arc_tail", maxf(tail - 0.14, -0.14))
	if _lane_mat != null:
		_lane_mat.set_shader_parameter(&"fade", lerpf(0.62, 0.16, clampf(u, 0.0, 1.0)))
	if is_instance_valid(_dash_light):
		_dash_light.position = Vector3(0.0, lerpf(2.8, 0.75, clampf(u, 0.0, 1.0)), current_dist)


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
	if _trail_l1_mat != null:
		_trail_l1_mat.set_shader_parameter(&"arc_head", 1.08)
		_trail_l1_mat.set_shader_parameter(&"arc_tail", tail_now)
		_trail_l1_mat.set_shader_parameter(&"fade", fade_now)
	if _trail_l2_mat != null:
		_trail_l2_mat.set_shader_parameter(&"arc_head", 1.06)
		_trail_l2_mat.set_shader_parameter(&"arc_tail", maxf(tail_now - 0.15, 0.0))
		_trail_l2_mat.set_shader_parameter(&"fade", fade_now * 0.85)
	if _lane_mat != null:
		_lane_mat.set_shader_parameter(&"fade", lerpf(0.16, 0.0, u))
	if is_instance_valid(_dash_light):
		_dash_light.light_energy = lerpf(3.0, 0.0, u)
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


## Dựng dải chém rìu 2H bổ chéo mạnh từ trên-phải (+X, Y=3.0m) cắm xuống dưới-trái (-X, Y=0.45m) dọc hành lang lao.
static func _build_diagonal_axe_ribbon_mesh(length: float, ribbon_width: float, roll_rad: float) -> ArrayMesh:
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
		var cx0 := lerpf(1.45, -1.35, u0) + sin(u0 * PI) * 0.35
		var cx1 := lerpf(1.45, -1.35, u1) + sin(u1 * PI) * 0.35
		var cy0 := lerpf(3.05, 0.48, pow(u0, 0.82)) + sin(u0 * PI) * 0.45
		var cy1 := lerpf(3.05, 0.48, pow(u1, 0.82)) + sin(u1 * PI) * 0.45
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


# ---------- Ấn cổ tự Bắc Âu 8 cánh / Vòng xung dùng một lần (tự hủy gọn sau khi hết hiệu ứng) ----------

class _OneShotSealFx extends Node3D:
	var _mi: MeshInstance3D
	var _mat: ShaderMaterial
	var _elapsed: float = 0.0
	var _dur: float = 0.65
	var _spin_mode: bool = false

	func play(seal_mode: int, radius: float, duration: float, tilt_to_camera: bool) -> void:
		_dur = maxf(duration, 0.12)
		_spin_mode = (seal_mode == 0)
		_mi = MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(radius * 2.0, radius * 2.0)
		_mi.mesh = pm
		_mat = ShaderMaterial.new()
		_mat.shader = JarlP2DashCleaveFx.SEAL_SHADER
		_mat.set_shader_parameter(&"mode", seal_mode)
		_mat.set_shader_parameter(&"progress", 0.0)
		_mat.set_shader_parameter(&"fade", 1.0)
		_mat.set_shader_parameter(&"seed", randf_range(0.0, 18.0))
		_mi.material_override = _mat
		_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if tilt_to_camera:
			_mi.rotation_degrees = Vector3(54.0, 0.0, 0.0)
		add_child(_mi)

	func _process(delta: float) -> void:
		_elapsed += delta
		var u := clampf(_elapsed / _dur, 0.0, 1.0)
		if _mat != null:
			if _spin_mode:
				_mat.set_shader_parameter(&"progress", clampf(u * 1.45, 0.0, 1.0))
				_mat.set_shader_parameter(&"fade", 1.0 - JarlP2DashCleaveFx.smoothstep_f(0.55, 1.0, u))
				if is_instance_valid(_mi):
					_mi.rotation.y += delta * 1.85
			else:
				_mat.set_shader_parameter(&"progress", u)
				_mat.set_shader_parameter(&"fade", 1.0 - JarlP2DashCleaveFx.smoothstep_f(0.60, 1.0, u))
		if u >= 1.0:
			queue_free()
