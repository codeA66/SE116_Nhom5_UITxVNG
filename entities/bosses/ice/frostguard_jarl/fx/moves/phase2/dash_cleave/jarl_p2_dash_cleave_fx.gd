class_name JarlP2DashCleaveFx
extends Node3D
## VFX 5 tầng hạng nặng chuyên biệt cho đòn Phase 2 — 2H Lướt Bổ Rìu & Chém Trời Giáng Mở Rộng:
## 1) Đường cảnh báo làn bổ rìu nặng (chỉ bung mở sau khi gấu giơ rìu lên đỉnh xong);
## 2) Vòng xung kích băng gai nặng lúc bật lướt & vụ nổ miệng hố băng 2 tầng khi đầu rìu bổ phập xuống đất;
## 3) Quạt Chém Bổ Rìu 3D cong khổng lồ (Swept Overhead-to-Ground Cleave Fan) + tầng sương áp suất đuổi sau;
## 4) Đôi cánh sóng gió cày băng hình chữ V sát sàn hất tung 2 bên (Twin Ground Plow Wings);
## 5) Rãnh cào băng vực tối + mạng rạn Voronoi trên mặt đất dẫn thẳng sang Ấn cổ tự 8 cánh & Chém Trời Giáng.

const CLEAVE_DASH_SHADER := preload("res://entities/bosses/ice/frostguard_jarl/fx/moves/phase2/dash_cleave/jarl_p2_dash_cleave.gdshader")
const SEAL_SHADER := preload("res://entities/bosses/ice/frostguard_jarl/fx/moves/phase2/blink/jarl_phase2_blink_seal.gdshader")
const TRAIL_FADE_TIME: float = 0.46
const SCAR_FADE_TIME: float = 0.78

enum Mode { LANE, DASHING, FADING, DONE }

var _mode: Mode = Mode.LANE
var _origin: Vector3 = Vector3.ZERO
var _dir: Vector3 = Vector3.BACK
var _length: float = 12.0
var _actual_length: float = 12.0
var _width: float = 3.2
var _yaw: float = 0.0
var _seed: float = 0.0
var _fade_elapsed: float = 0.0
var _tail_start: float = 0.08
var _impact_fired: bool = false

var _lane_mesh: MeshInstance3D
var _lane_mat: ShaderMaterial
var _trail_root: Node3D
var _fan_core_mat: ShaderMaterial
var _fan_veil_mat: ShaderMaterial
var _plow_mats: Array[ShaderMaterial] = []
var _scar_mesh: MeshInstance3D
var _scar_mat: ShaderMaterial
var _dash_light: OmniLight3D


func _ready() -> void:
	set_process(false)


## Vòng xung năng lượng Lam Cobalt + tia sao lóe quanh đầu rìu khi rìu giơ lên đỉnh và phồng nhẹ ~1.22x.
static func spawn_axe_surge_pulse(parent: Node, axe_world_pos: Vector3, fx: JarlIceFx = null) -> void:
	if not is_instance_valid(parent):
		return
	var ring := _OneShotSealFx.new()
	parent.add_child(ring)
	ring.global_position = axe_world_pos
	ring.play(2, 2.55, 0.36, true)
	JarlSlashAftermath.spawn_anticipation_flare(parent, axe_world_pos, 2.40, 0.25)
	JarlSlashAftermath.spawn_flash_light(parent, axe_world_pos, 5.6, 10.0, 0.25, Color(0.18, 0.78, 1.0))
	if is_instance_valid(fx):
		fx.spawn_shatter_burst(axe_world_pos, 14, 5.6, 0.88)


## Ấn cổ tự Bắc Âu 8 cánh bùng mở dưới chân gấu & quanh rìu đúng lúc kết thúc 0.50s giữ dáng gọi Chém Trời Giáng.
static func spawn_sky_summon_seal(parent: Node, ground_pos: Vector3, axe_world_pos: Vector3, radius: float = 3.6) -> void:
	if not is_instance_valid(parent):
		return
	var seal := _OneShotSealFx.new()
	parent.add_child(seal)
	seal.global_position = Vector3(ground_pos.x, ground_pos.y + 0.06, ground_pos.z)
	seal.play(0, maxf(radius, 2.0), 0.78, false)
	JarlSlashAftermath.spawn_anticipation_flare(parent, axe_world_pos, 2.75, 0.28)
	JarlSlashAftermath.spawn_flash_light(parent, axe_world_pos, 6.4, 11.8, 0.28, Color(0.22, 0.84, 1.0))


func begin_lane(origin: Vector3, dir_flat: Vector3, length: float, width: float) -> void:
	_seed = randf_range(0.0, 28.0)
	_origin = origin
	_dir = Vector3(dir_flat.x, 0.0, dir_flat.z).normalized()
	if _dir.is_zero_approx():
		_dir = Vector3.BACK
	_length = maxf(length, 2.5)
	_actual_length = _length
	_width = maxf(width, 1.5)
	_yaw = atan2(_dir.x, _dir.z)

	global_position = _origin
	rotation = Vector3(0.0, _yaw, 0.0)

	_lane_mesh = MeshInstance3D.new()
	_lane_mesh.name = &"AxeDashLaneTelegraph"
	_lane_mesh.mesh = _build_lane_quad_mesh(_width, _length, 0.055)
	_lane_mat = ShaderMaterial.new()
	_lane_mat.shader = CLEAVE_DASH_SHADER
	_lane_mat.set_shader_parameter(&"mode", 0)
	_lane_mat.set_shader_parameter(&"progress", 0.04)
	_lane_mat.set_shader_parameter(&"lock_progress", 0.0)
	_lane_mat.set_shader_parameter(&"fade", 0.0)
	_lane_mat.set_shader_parameter(&"intensity", 1.32)
	_lane_mat.set_shader_parameter(&"lane_length", _length)
	_lane_mat.set_shader_parameter(&"seed", _seed)
	_lane_mesh.material_override = _lane_mat
	_lane_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_lane_mesh)

	_mode = Mode.LANE


func update_lane(origin: Vector3, dir_flat: Vector3, length: float, reveal_u: float, lock_u: float, lane_fade: float = 0.92) -> void:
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
		_lane_mat.set_shader_parameter(&"progress", clampf(reveal_u, 0.02, 1.08))
		_lane_mat.set_shader_parameter(&"lock_progress", clampf(lock_u, 0.0, 1.0))
		_lane_mat.set_shader_parameter(&"fade", clampf(lane_fade, 0.0, 0.96))
		_lane_mat.set_shader_parameter(&"lane_length", new_len)


## Dựng tổ hợp 5 tầng VFX bổ rìu 2H hạng nặng (khác hẳn dáng chữ X nhanh nhẹ của Song Dao).
func begin_cleave_dash_trails(origin: Vector3, dir_flat: Vector3, dash_length: float) -> void:
	_origin = origin
	var nd := Vector3(dir_flat.x, 0.0, dir_flat.z).normalized()
	if not nd.is_zero_approx():
		_dir = nd
		_yaw = atan2(_dir.x, _dir.z)
	_actual_length = maxf(dash_length, 2.0)
	_impact_fired = false
	global_position = _origin
	rotation = Vector3(0.0, _yaw, 0.0)

	if is_instance_valid(_lane_mesh):
		_lane_mesh.scale = Vector3(1.0, 1.0, _actual_length / _length)
	if _lane_mat != null:
		_lane_mat.set_shader_parameter(&"progress", 1.08)
		_lane_mat.set_shader_parameter(&"lock_progress", 1.0)
		_lane_mat.set_shader_parameter(&"fade", 0.38)

	_trail_root = Node3D.new()
	_trail_root.name = &"AxeDashHeavyCleaveRoot"
	add_child(_trail_root)
	_plow_mats.clear()

	# Tầng 1: Vòng xung kích gai băng nặng dựng vuông góc hướng lao ngay chân xuất phát + vòng thấp sát sàn.
	_spawn_heavy_shock(Vector3(0.0, 1.65, 0.60), clampf(_width * 1.42, 3.6, 6.0), 0.34, 1.44, false)
	_spawn_heavy_shock(Vector3(0.0, 0.10, 0.45), clampf(_width * 1.65, 4.2, 6.8), 0.38, 1.28, true)

	# Tầng 2: Quạt Chém Bổ Rìu 3D cong khổng lồ (vồng cao trên đầu Y=4.1m bổ ập chéo xuống mặt đất Y=0.25m!).
	var fan_w := clampf(_width * 1.12, 2.8, 5.2)
	_fan_core_mat = ShaderMaterial.new()
	_fan_core_mat.shader = CLEAVE_DASH_SHADER
	_fan_core_mat.set_shader_parameter(&"mode", 1)
	_fan_core_mat.set_shader_parameter(&"arc_head", 0.02)
	_fan_core_mat.set_shader_parameter(&"arc_tail", -0.06)
	_fan_core_mat.set_shader_parameter(&"fade", 1.0)
	_fan_core_mat.set_shader_parameter(&"intensity", 1.42)
	_fan_core_mat.set_shader_parameter(&"seed", _seed + 3.4)

	# Bản quạt chém bổ chéo rộng nhìn cực uy lực từ góc camera 38m.
	var mi_fan_main := MeshInstance3D.new()
	mi_fan_main.mesh = _build_heavy_cleave_fan_mesh(_actual_length, fan_w, deg_to_rad(-28.0), 1.0)
	mi_fan_main.material_override = _fan_core_mat
	mi_fan_main.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_trail_root.add_child(mi_fan_main)

	# Bản quạt dựng gần thẳng đứng tạo chiều cao & độ dày lưỡi bổ 3D cuồng bạo.
	var mi_fan_wall := MeshInstance3D.new()
	mi_fan_wall.mesh = _build_heavy_cleave_fan_mesh(_actual_length, fan_w * 0.88, deg_to_rad(64.0), 1.05)
	mi_fan_wall.material_override = _fan_core_mat
	mi_fan_wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_trail_root.add_child(mi_fan_wall)

	# Tầng 3: Tầng sương áp suất Cobalt-Indigo rộng 1.55x đuổi sau quạt bổ + tia gió đứng.
	_fan_veil_mat = ShaderMaterial.new()
	_fan_veil_mat.shader = CLEAVE_DASH_SHADER
	_fan_veil_mat.set_shader_parameter(&"mode", 2)
	_fan_veil_mat.set_shader_parameter(&"arc_head", 0.02)
	_fan_veil_mat.set_shader_parameter(&"arc_tail", -0.14)
	_fan_veil_mat.set_shader_parameter(&"fade", 0.90)
	_fan_veil_mat.set_shader_parameter(&"intensity", 1.24)
	_fan_veil_mat.set_shader_parameter(&"seed", _seed + 8.9)

	var mi_veil := MeshInstance3D.new()
	mi_veil.mesh = _build_heavy_cleave_fan_mesh(_actual_length, fan_w * 1.52, deg_to_rad(-20.0), 0.96)
	mi_veil.material_override = _fan_veil_mat
	mi_veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_trail_root.add_child(mi_veil)

	# Tầng 4: Đôi cánh sóng gió cày băng hình chữ V sát sàn hất tung tuyết-băng sang 2 bên trái/phải!
	var wing_spread := clampf(_width * 0.95, 2.3, 4.6)
	var wing_height := clampf(_width * 0.46, 1.15, 2.15)
	for side_idx: int in range(2):
		var s := -1.0 if side_idx == 0 else 1.0
		var pm := ShaderMaterial.new()
		pm.shader = CLEAVE_DASH_SHADER
		pm.set_shader_parameter(&"mode", 3)
		pm.set_shader_parameter(&"arc_head", 0.02)
		pm.set_shader_parameter(&"arc_tail", -0.12)
		pm.set_shader_parameter(&"fade", 0.92)
		pm.set_shader_parameter(&"intensity", 1.28)
		pm.set_shader_parameter(&"seed", _seed + 14.5 + float(side_idx) * 5.3)
		_plow_mats.append(pm)

		var mi_wing := MeshInstance3D.new()
		mi_wing.mesh = _build_ground_plow_wing_mesh(_actual_length, wing_spread, wing_height, s)
		mi_wing.material_override = pm
		mi_wing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_trail_root.add_child(mi_wing)

	# Tầng 5: Rãnh cào băng vực tối + mạng rạn Voronoi hữu cơ chạy dọc dưới đường bổ rìu.
	_scar_mat = ShaderMaterial.new()
	_scar_mat.shader = CLEAVE_DASH_SHADER
	_scar_mat.set_shader_parameter(&"mode", 4)
	_scar_mat.set_shader_parameter(&"arc_head", 0.02)
	_scar_mat.set_shader_parameter(&"arc_tail", -0.08)
	_scar_mat.set_shader_parameter(&"fade", 0.94)
	_scar_mat.set_shader_parameter(&"intensity", 1.26)
	_scar_mat.set_shader_parameter(&"lane_length", _actual_length)
	_scar_mat.set_shader_parameter(&"seed", _seed + 21.1)

	_scar_mesh = MeshInstance3D.new()
	_scar_mesh.name = &"AxeGroundGougeScar"
	_scar_mesh.mesh = _build_lane_quad_mesh(clampf(_width * 1.48, 3.8, 7.6), _actual_length, 0.068)
	_scar_mesh.material_override = _scar_mat
	_scar_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_trail_root.add_child(_scar_mesh)

	_dash_light = OmniLight3D.new()
	_dash_light.light_color = Color(0.20, 0.84, 1.0)
	_dash_light.omni_range = 11.5
	_dash_light.light_energy = 3.4
	_dash_light.shadow_enabled = false
	_dash_light.position = Vector3(0.0, 2.8, 0.0)
	add_child(_dash_light)

	_mode = Mode.DASHING


func update_dash_progress(u: float, current_dist: float) -> void:
	if _mode != Mode.DASHING:
		return
	var uc := clampf(u, 0.0, 1.0)
	var head := clampf(uc * 1.06, 0.02, 1.08)
	var tail := clampf(head - 0.86, -0.08, 0.28)
	_tail_start = tail
	if _fan_core_mat != null:
		_fan_core_mat.set_shader_parameter(&"arc_head", head)
		_fan_core_mat.set_shader_parameter(&"arc_tail", tail)
	if _fan_veil_mat != null:
		_fan_veil_mat.set_shader_parameter(&"arc_head", head)
		_fan_veil_mat.set_shader_parameter(&"arc_tail", maxf(tail - 0.16, -0.16))
	for pm: ShaderMaterial in _plow_mats:
		pm.set_shader_parameter(&"arc_head", head)
		pm.set_shader_parameter(&"arc_tail", maxf(tail - 0.12, -0.12))
	if _scar_mat != null:
		_scar_mat.set_shader_parameter(&"arc_head", head)
		_scar_mat.set_shader_parameter(&"arc_tail", -0.08)
	if _lane_mat != null:
		_lane_mat.set_shader_parameter(&"fade", lerpf(0.38, 0.06, uc))
	if is_instance_valid(_dash_light):
		_dash_light.position = Vector3(0.0, lerpf(3.4, 0.65, uc), current_dist)


## Kích hoạt vụ nổ miệng hố băng 2 tầng đúng khoảnh khắc rìu bổ phập xuống điểm cuối đường lao.
func trigger_slam_impact_burst() -> void:
	if _impact_fired or not is_instance_valid(_trail_root):
		return
	_impact_fired = true
	var impact_z := _actual_length + 0.85
	_spawn_heavy_shock(Vector3(0.0, 0.12, impact_z), clampf(_width * 2.15, 5.2, 9.0), 0.44, 1.50, true)
	_spawn_heavy_shock(Vector3(0.0, 1.15, impact_z), clampf(_width * 1.48, 3.6, 6.4), 0.36, 1.38, false)


func finish_dash_trails() -> void:
	if _mode == Mode.DONE or _mode == Mode.FADING:
		return
	trigger_slam_impact_burst()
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

	if _fan_core_mat != null:
		_fan_core_mat.set_shader_parameter(&"arc_head", 1.10)
		_fan_core_mat.set_shader_parameter(&"arc_tail", tail_now)
		_fan_core_mat.set_shader_parameter(&"fade", fade_now)
	if _fan_veil_mat != null:
		_fan_veil_mat.set_shader_parameter(&"arc_head", 1.08)
		_fan_veil_mat.set_shader_parameter(&"arc_tail", maxf(tail_now - 0.18, 0.0))
		_fan_veil_mat.set_shader_parameter(&"fade", fade_now * 0.88)
	for pm: ShaderMaterial in _plow_mats:
		pm.set_shader_parameter(&"arc_head", 1.08)
		pm.set_shader_parameter(&"arc_tail", maxf(tail_now - 0.14, 0.0))
		pm.set_shader_parameter(&"fade", fade_now * 0.90)

	# Rãnh cào băng trên sàn lưu dấu lâu hơn một chút cho cảm giác trọng lượng rìu cực nặng.
	var scar_u := clampf(_fade_elapsed / SCAR_FADE_TIME, 0.0, 1.0)
	if _scar_mat != null:
		_scar_mat.set_shader_parameter(&"arc_head", 1.08)
		_scar_mat.set_shader_parameter(&"arc_tail", lerpf(-0.08, 1.06, scar_u * scar_u))
		_scar_mat.set_shader_parameter(&"fade", (1.0 - smoothstep_f(0.36, 1.0, scar_u)) * 0.92)

	if _lane_mat != null:
		_lane_mat.set_shader_parameter(&"fade", lerpf(0.06, 0.0, u))
	if is_instance_valid(_dash_light):
		_dash_light.light_energy = lerpf(3.4, 0.0, u)

	if scar_u >= 1.0:
		_mode = Mode.DONE
		set_process(false)
		queue_free()


func _spawn_heavy_shock(local_pos: Vector3, diameter: float, duration: float, intensity_v: float, flat_on_floor: bool) -> void:
	if not is_instance_valid(_trail_root):
		return
	var ring := _OneShotHeavyShock.new()
	_trail_root.add_child(ring)
	ring.position = local_pos
	ring.play(diameter, duration, intensity_v, flat_on_floor)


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


## Dựng quạt chém bổ rìu 2H cong vồng lớn từ trên đầu (Y ≈ 4.1m) bổ ập chéo xuống sàn (Y ≈ 0.28m):
## UV.y = 1.0 luôn là rìa lưỡi bổ ngoài sắc trắng-cyan, UV.y = 0.0 là bụng trong tối tạo dáng quạt chém nặng cực rõ!
static func _build_heavy_cleave_fan_mesh(length: float, max_width: float, roll_rad: float, height_mult: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SEGS: int = 24
	var out_vec := Vector3(cos(roll_rad), sin(roll_rad), 0.0).normalized()
	for i: int in range(SEGS):
		var u0 := float(i) / float(SEGS)
		var u1 := float(i + 1) / float(SEGS)
		var p0 := _cleave_fan_spine(u0, length, height_mult)
		var p1 := _cleave_fan_spine(u1, length, height_mult)
		# Bản quạt bổ phình rộng mạnh ở nửa giữa->cuối đúng nhịp rìu bổ xuống chạm đất!
		var w0 := max_width * (0.20 + 0.80 * pow(sin(clampf(u0 * 0.94 + 0.04, 0.0, 1.0) * PI), 0.56))
		var w1 := max_width * (0.20 + 0.80 * pow(sin(clampf(u1 * 0.94 + 0.04, 0.0, 1.0) * PI), 0.56))
		var in0 := p0 - out_vec * (w0 * 0.62)
		var out0 := p0 + out_vec * (w0 * 0.38)
		var in1 := p1 - out_vec * (w1 * 0.62)
		var out1 := p1 + out_vec * (w1 * 0.38)
		st.set_uv(Vector2(u0, 0.0)); st.add_vertex(in0)
		st.set_uv(Vector2(u1, 0.0)); st.add_vertex(in1)
		st.set_uv(Vector2(u1, 1.0)); st.add_vertex(out1)
		st.set_uv(Vector2(u0, 0.0)); st.add_vertex(in0)
		st.set_uv(Vector2(u1, 1.0)); st.add_vertex(out1)
		st.set_uv(Vector2(u0, 1.0)); st.add_vertex(out0)
	st.generate_normals()
	return st.commit()


static func _cleave_fan_spine(u: float, length: float, height_mult: float) -> Vector3:
	var z := u * length
	# Quỹ đạo bổ chéo mạnh từ trên-phải (+X, Y=4.0m) vồng cung chém xuống cắm vào tâm-trái (-X, Y=0.32m).
	var cx := lerpf(1.55, -0.85, u) + sin(u * PI) * 0.65
	var cy := (lerpf(3.95, 0.32, pow(u, 1.12)) + sin(u * PI) * 0.68) * height_mult
	return Vector3(cx, maxf(cy, 0.22), z)


## Dựng 1 cánh sóng gió cày băng hình chữ V sát sàn (bên trái hoặc phải), uốn cong cuộn lên ở mép ngoài như sóng băng tạt ngang!
static func _build_ground_plow_wing_mesh(length: float, max_spread: float, max_height: float, side_sign: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SEGS: int = 22
	for i: int in range(SEGS):
		var u0 := float(i) / float(SEGS)
		var u1 := float(i + 1) / float(SEGS)
		var z0 := u0 * length
		var z1 := u1 * length
		# Mở rộng dần về cuối đường lao (như lực rìu càng bổ xuống sát đất càng hất sóng băng tung mạnh 2 bên!).
		var flare0 := 0.28 + 0.72 * pow(sin(clampf(u0 * 0.90 + 0.06, 0.0, 1.0) * PI), 0.55) * (0.65 + 0.55 * u0)
		var flare1 := 0.28 + 0.72 * pow(sin(clampf(u1 * 0.90 + 0.06, 0.0, 1.0) * PI), 0.55) * (0.65 + 0.55 * u1)
		var base0 := Vector3(side_sign * (0.48 + u0 * 0.22), 0.09, z0)
		var base1 := Vector3(side_sign * (0.48 + u1 * 0.22), 0.09, z1)
		var tip0 := Vector3(side_sign * (0.68 + max_spread * flare0), 0.22 + max_height * flare0, maxf(z0 - 0.85 * flare0, 0.0))
		var tip1 := Vector3(side_sign * (0.68 + max_spread * flare1), 0.22 + max_height * flare1, maxf(z1 - 0.85 * flare1, 0.0))
		st.set_uv(Vector2(u0, 0.0)); st.add_vertex(base0)
		st.set_uv(Vector2(u1, 0.0)); st.add_vertex(base1)
		st.set_uv(Vector2(u1, 1.0)); st.add_vertex(tip1)
		st.set_uv(Vector2(u0, 0.0)); st.add_vertex(base0)
		st.set_uv(Vector2(u1, 1.0)); st.add_vertex(tip1)
		st.set_uv(Vector2(u0, 1.0)); st.add_vertex(tip0)
	st.generate_normals()
	return st.commit()


static func smoothstep_f(e0: float, e1: float, x: float) -> float:
	var t := clampf((x - e0) / maxf(e1 - e0, 0.0001), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


# ---------- Vòng xung kích gai băng nặng 1 nhịp (khởi phát & miệng hố cắm rìu, tự hủy gọn) ----------

class _OneShotHeavyShock extends Node3D:
	var _mi: MeshInstance3D
	var _mat: ShaderMaterial
	var _elapsed: float = 0.0
	var _dur: float = 0.36

	func play(diameter: float, duration: float, intensity_v: float, flat_on_floor: bool) -> void:
		_dur = maxf(duration, 0.12)
		_mi = MeshInstance3D.new()
		if flat_on_floor:
			var pm := PlaneMesh.new()
			pm.size = Vector2(diameter, diameter)
			_mi.mesh = pm
		else:
			var qm := QuadMesh.new()
			qm.size = Vector2(diameter, diameter)
			_mi.mesh = qm
		_mat = ShaderMaterial.new()
		_mat.shader = JarlP2DashCleaveFx.CLEAVE_DASH_SHADER
		_mat.set_shader_parameter(&"mode", 5)
		_mat.set_shader_parameter(&"progress", 0.0)
		_mat.set_shader_parameter(&"fade", 1.0)
		_mat.set_shader_parameter(&"intensity", intensity_v)
		_mat.set_shader_parameter(&"seed", randf_range(0.0, 22.0))
		_mi.material_override = _mat
		_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_mi)

	func _process(delta: float) -> void:
		_elapsed += delta
		var u := clampf(_elapsed / _dur, 0.0, 1.0)
		var ease_u := 1.0 - pow(1.0 - u, 2.2)
		if _mat != null:
			_mat.set_shader_parameter(&"progress", ease_u)
			_mat.set_shader_parameter(&"fade", 1.0 - JarlP2DashCleaveFx.smoothstep_f(0.32, 1.0, u))
		if is_instance_valid(_mi):
			_mi.scale = Vector3.ONE * lerpf(0.68, 1.24, ease_u)
		if u >= 1.0:
			queue_free()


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
