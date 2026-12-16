class_name PyralonP3CrimsonFeather
extends Node3D
## Đơn vị lông đỏ dành riêng cho Đòn 2 Phase 3 (Lưới Lông Đỏ Bát Giác):
## Hỗ trợ: hiện dần bằng lửa từ dưới lên -> phóng trời -> cắm tường ngoại vi (chạm gây dmg + hất vào giữa) ->
## nhổ hướng vào trong -> phát laser cảnh báo 0.5s thẳng sang tường đối diện -> phóng siêu nhanh xuyên phòng (bật đi bởi gió E).

enum Mode {
	OFF,
	SUMMON_MATERIALIZE,
	SKY_RISE,
	PERIMETER_DROP,
	PERIMETER_STUCK,
	UPROOT_HOVER,
	LASER_WARN,
	CROSS_FLY,
	WALL_STUCK,
	DEFLECTED,
	DISSOLVE,
}

const MAT_SHADER := preload("res://entities/bosses/fire/pyralon/phase_three/crimson_grid/pyralon_p3_crimson_materialize.gdshader")
const LASER_SHADER_CODE := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, shadows_disabled;
uniform float warn_t : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	float across = abs(UV.y - 0.5) * 2.0;
	float core = 1.0 - smoothstep(0.0, 0.38, across);
	float halo = 1.0 - smoothstep(0.15, 1.0, across);
	float pulse = 0.78 + 0.22 * sin(TIME * 32.0 - UV.x * 18.0);
	float flash = smoothstep(0.75, 1.0, warn_t);
	vec3 red = vec3(1.0, 0.10, 0.04);
	vec3 hot = vec3(1.0, 0.56, 0.14);
	vec3 white = vec3(1.0, 0.96, 0.82);
	vec3 col = mix(red, hot, core);
	col = mix(col, white, (core * core) * (0.62 + 0.38 * flash));
	float alpha = (halo * 0.68 + core * 0.85) * smoothstep(0.0, 0.10, warn_t) * pulse;
	ALBEDO = col * (1.85 + flash * 1.15);
	ALPHA = clamp(alpha, 0.0, 0.96);
}
"""
const WORLD_AND_PLAYER_MASK: int = 3 # Layer 1 (world) + Layer 2 (player), bỏ qua Layer 9 (tường lửa nội vi 256).

static var _laser_shader: Shader
static var _laser_mesh: ArrayMesh
static var _flight_shape: SphereShape3D

var mode: Mode = Mode.OFF
var home_edge: int = 0
var edge_idx: int = 0
var slot_idx: int = 0
var inward_dir: Vector3 = Vector3.FORWARD

var _boss: Pyralon
var _target: Node3D
var _arena_center: Vector3 = Vector3.ZERO
var _floor_y: float = 0.32
var _outer_apothem: float = 17.2
var _contact_damage: int = 100
var _perimeter_knockback: float = 14.0
var _hit_radius: float = 0.34
var _age: float = 0.0
var _phase_time: float = 0.4
var _materialize_t: float = 0.0
var _start_pos: Vector3 = Vector3.ZERO
var _goal_pos: Vector3 = Vector3.ZERO
var _cross_span: float = 34.4
var _cross_traveled: float = 0.0
var _cross_speed: float = 52.0
var _cross_hit_done: bool = false
var _contact_cd: float = 0.0
var _vel: Vector3 = Vector3.ZERO

var _visual: Node3D
var _blade: MeshInstance3D
var _laser: MeshInstance3D
var _sweep: ShapeCast3D
var _receiver: WindReceiverComponent
var _mat: ShaderMaterial
var _laser_mat: ShaderMaterial


func _ready() -> void:
	top_level = true
	_ensure_shared()
	_build_nodes()
	reset_off()


static func _ensure_shared() -> void:
	if _laser_shader == null:
		_laser_shader = Shader.new()
		_laser_shader.code = LASER_SHADER_CODE
	if _flight_shape == null:
		_flight_shape = SphereShape3D.new()
		_flight_shape.radius = 0.24
	if _laser_mesh == null:
		# Hai dải mặt phẳng cắt chữ X dài 1.0m dọc +Z (0..1) để nhìn rõ tia laser từ camera chéo.
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var hw := 0.22
		var verts_h := [Vector3(-hw, 0.0, 0.0), Vector3(hw, 0.0, 0.0), Vector3(hw, 0.0, 1.0), Vector3(-hw, 0.0, 1.0)]
		var verts_v := [Vector3(0.0, -hw, 0.0), Vector3(0.0, hw, 0.0), Vector3(0.0, hw, 1.0), Vector3(0.0, -hw, 1.0)]
		for quad: Array in [verts_h, verts_v]:
			st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(quad[0])
			st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(quad[1])
			st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(quad[2])
			st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(quad[0])
			st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(quad[2])
			st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(quad[3])
		_laser_mesh = st.commit()


func _build_nodes() -> void:
	_visual = Node3D.new()
	add_child(_visual)

	_mat = ShaderMaterial.new()
	_mat.shader = MAT_SHADER
	_mat.set_shader_parameter(&"materialize_t", 1.0)
	_mat.set_shader_parameter(&"glow_hot", 0.0)
	_mat.set_shader_parameter(&"dissolve_t", 0.0)

	_blade = MeshInstance3D.new()
	_blade.mesh = PyralonFeather.get_crimson_mesh()
	_blade.material_override = _mat
	_blade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual.add_child(_blade)

	_laser_mat = ShaderMaterial.new()
	_laser_mat.shader = _laser_shader
	_laser_mat.set_shader_parameter(&"warn_t", 0.0)

	_laser = MeshInstance3D.new()
	_laser.top_level = true
	_laser.mesh = _laser_mesh
	_laser.material_override = _laser_mat
	_laser.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_laser.extra_cull_margin = 40.0
	_laser.hide()
	add_child(_laser)

	_sweep = ShapeCast3D.new()
	_sweep.enabled = false
	_sweep.collide_with_areas = true
	_sweep.collide_with_bodies = true
	_sweep.collision_mask = WORLD_AND_PLAYER_MASK
	_sweep.max_results = 4
	_sweep.shape = _flight_shape
	add_child(_sweep)

	var wind_script := preload("res://entities/bosses/fire/pyralon/combat/pyralon_feather_wind.gd")
	_receiver = wind_script.new()
	_receiver.name = &"WindReceiver"
	_receiver.collision_layer = 128
	_receiver.collision_mask = 0
	_receiver.monitoring = false
	_receiver.monitorable = false
	_receiver.enabled = false
	var wc := CollisionShape3D.new()
	var ws := SphereShape3D.new()
	ws.radius = 0.42
	wc.shape = ws
	_receiver.add_child(wc)
	add_child(_receiver)


func reset_off() -> void:
	mode = Mode.OFF
	_materialize_t = 0.0
	_contact_cd = 0.0
	_cross_hit_done = false
	if is_instance_valid(_laser):
		_laser.hide()
	if is_instance_valid(_mat):
		_mat.set_shader_parameter(&"materialize_t", 0.0)
		_mat.set_shader_parameter(&"glow_hot", 0.0)
		_mat.set_shader_parameter(&"dissolve_t", 0.0)
	_set_wind_enabled(false)
	hide()
	set_physics_process(false)


func start_summon(boss: Pyralon, arena_center: Vector3, e_idx: int, s_idx: int, slot_pos: Vector3, in_dir: Vector3, hover_pos: Vector3, duration: float, cfg: PyralonData) -> void:
	_boss = boss
	_target = boss.target
	_arena_center = arena_center
	home_edge = e_idx
	edge_idx = e_idx
	slot_idx = s_idx
	inward_dir = in_dir.normalized()
	_floor_y = slot_pos.y
	_outer_apothem = cfg.p3_grid_outer_apothem
	_contact_damage = maxi(1, cfg.p3_grid_feather_damage)
	_perimeter_knockback = maxf(cfg.p3_grid_perimeter_knockback, 4.0)
	_hit_radius = clampf(cfg.p3_grid_feather_hit_radius, 0.14, 0.85)
	_goal_pos = slot_pos + Vector3.UP * 0.72
	_start_pos = hover_pos
	_phase_time = maxf(duration, 0.15)
	_age = 0.0
	_materialize_t = 0.0
	_contact_cd = 0.0
	_cross_hit_done = false

	global_position = hover_pos
	_visual.scale = Vector3.ONE * 1.55
	_orient_upright()
	_mat.set_shader_parameter(&"materialize_t", 0.01)
	_mat.set_shader_parameter(&"glow_hot", 0.25)
	_mat.set_shader_parameter(&"dissolve_t", 0.0)
	_laser.hide()
	_sweep.clear_exceptions()
	if boss != null:
		_sweep.add_exception(boss)
	_set_wind_enabled(false)
	show()
	reset_physics_interpolation()
	mode = Mode.SUMMON_MATERIALIZE
	set_physics_process(true)


func begin_sky_rise(duration: float) -> void:
	_start_pos = global_position
	_goal_pos = _start_pos + Vector3.UP * 22.0
	_phase_time = maxf(duration, 0.15)
	_age = 0.0
	_materialize_t = 1.0
	_mat.set_shader_parameter(&"materialize_t", 1.0)
	_mat.set_shader_parameter(&"glow_hot", 0.55)
	mode = Mode.SKY_RISE
	set_physics_process(true)


func begin_perimeter_drop(slot_pos: Vector3, drop_time: float = 0.22) -> void:
	_floor_y = slot_pos.y
	_goal_pos = slot_pos + Vector3.UP * 0.72
	_start_pos = slot_pos + Vector3.UP * 14.5
	_phase_time = maxf(drop_time, 0.10)
	_age = 0.0
	global_position = _start_pos
	_orient_vertical()
	_materialize_t = 1.0
	_mat.set_shader_parameter(&"materialize_t", 1.0)
	_mat.set_shader_parameter(&"glow_hot", 0.20)
	show()
	reset_physics_interpolation()
	mode = Mode.PERIMETER_DROP
	set_physics_process(true)


func begin_uproot_hover(duration: float) -> void:
	if mode == Mode.OFF or mode == Mode.DEFLECTED:
		return
	_start_pos = global_position
	_goal_pos = Vector3(_goal_pos.x, _floor_y + 1.15, _goal_pos.z)
	_phase_time = maxf(duration, 0.12)
	_age = 0.0
	mode = Mode.UPROOT_HOVER
	set_physics_process(true)


func begin_laser_warn(warn_time: float, span: float) -> void:
	if mode == Mode.OFF:
		return
	_cross_span = maxf(span, 4.0)
	_phase_time = maxf(warn_time, 0.10)
	_age = 0.0
	global_position.y = _floor_y + 1.15
	_orient_horizontal(inward_dir)
	_mat.set_shader_parameter(&"glow_hot", 0.92)
	_laser_mat.set_shader_parameter(&"warn_t", 0.02)
	_update_laser_pose()
	_laser.show()
	mode = Mode.LASER_WARN
	set_physics_process(true)


func snap_ready_for_wave(slot_pos: Vector3, in_dir: Vector3, e_idx: int) -> void:
	# Đảm bảo đủ lông nếu đợt trước có lông bị gió E thổi bay mất.
	edge_idx = e_idx
	inward_dir = in_dir.normalized()
	_floor_y = slot_pos.y
	global_position = Vector3(slot_pos.x, _floor_y + 1.15, slot_pos.z)
	_materialize_t = 1.0
	_mat.set_shader_parameter(&"materialize_t", 1.0)
	_mat.set_shader_parameter(&"dissolve_t", 0.0)
	_mat.set_shader_parameter(&"glow_hot", 0.35)
	_orient_horizontal(inward_dir)
	show()
	reset_physics_interpolation()
	mode = Mode.WALL_STUCK


func launch_cross(speed: float, span: float) -> void:
	_laser.hide()
	_cross_speed = maxf(speed, 12.0)
	_cross_span = maxf(span, 4.0)
	_cross_traveled = 0.0
	_cross_hit_done = false
	_age = 0.0
	_start_pos = global_position
	_orient_horizontal(inward_dir)
	_mat.set_shader_parameter(&"glow_hot", 1.0)
	_set_wind_enabled(true)
	mode = Mode.CROSS_FLY
	set_physics_process(true)


func begin_dissolve(duration: float = 0.38) -> void:
	_laser.hide()
	_set_wind_enabled(false)
	_phase_time = maxf(duration, 0.10)
	_age = 0.0
	if mode == Mode.OFF:
		return
	mode = Mode.DISSOLVE
	set_physics_process(true)


func on_blast(impulse: Vector3) -> void:
	if mode != Mode.CROSS_FLY and mode != Mode.LASER_WARN:
		return
	_laser.hide()
	_set_wind_enabled(false)
	mode = Mode.DEFLECTED
	_age = 0.0
	_vel = impulse * 0.65 + Vector3.UP * 11.5
	_orient_horizontal(_vel.normalized())
	CombatFx.spawn_hit(global_position, Vector3.UP, Color("#ffd07a"), 0.42)
	if _boss != null:
		_boss.play_sfx_at(&"feather_wind_deflect", global_position, -1.0, 1.08, 0.08)


func get_sweep_mask() -> int:
	return _sweep.collision_mask


func get_hit_radius() -> float:
	return _hit_radius


func _physics_process(delta: float) -> void:
	_age += delta
	if _contact_cd > 0.0:
		_contact_cd = maxf(0.0, _contact_cd - delta)

	match mode:
		Mode.SUMMON_MATERIALIZE:
			var u := clampf(_age / _phase_time, 0.0, 1.0)
			_materialize_t = u
			_mat.set_shader_parameter(&"materialize_t", u)
			_mat.set_shader_parameter(&"glow_hot", lerpf(0.85, 0.35, u))
			global_position.y = _start_pos.y + sin(_age * 5.2 + float(slot_idx)) * 0.12
		Mode.SKY_RISE:
			var u := clampf(_age / _phase_time, 0.0, 1.0)
			global_position = _start_pos.lerp(_goal_pos, smoothstep(0.0, 1.0, u))
		Mode.PERIMETER_DROP:
			var u := clampf(_age / _phase_time, 0.0, 1.0)
			global_position = _start_pos.lerp(_goal_pos, u * u)
			if u >= 1.0:
				global_position = _goal_pos
				_mat.set_shader_parameter(&"glow_hot", 0.18)
				CombatFx.spawn_hit(global_position - Vector3.UP * 0.6, Vector3.UP, Color("#ff3040"), 0.32)
				if _boss != null:
					_boss.play_sfx_at(&"p3_crimson_sky_slam", global_position, -2.5, 1.0, 0.04)
				mode = Mode.PERIMETER_STUCK
		Mode.PERIMETER_STUCK:
			_check_perimeter_contact()
		Mode.UPROOT_HOVER:
			var u := clampf(_age / _phase_time, 0.0, 1.0)
			var s := smoothstep(0.0, 1.0, u)
			global_position = _start_pos.lerp(_goal_pos, s)
			_orient_horizontal(Vector3.UP.lerp(inward_dir, s).normalized())
			_mat.set_shader_parameter(&"glow_hot", lerpf(0.18, 0.45, s))
			if u >= 1.0:
				global_position = _goal_pos
				_orient_horizontal(inward_dir)
				mode = Mode.WALL_STUCK
		Mode.LASER_WARN:
			var u := clampf(_age / _phase_time, 0.0, 1.0)
			_laser_mat.set_shader_parameter(&"warn_t", u)
			_update_laser_pose()
		Mode.CROSS_FLY:
			_step_cross_fly(delta)
		Mode.WALL_STUCK:
			_check_perimeter_contact()
		Mode.DEFLECTED:
			global_position += _vel * delta
			_vel.y += 6.0 * delta
			_visual.rotate_y(15.0 * delta)
			if _age >= 0.42:
				reset_off()
		Mode.DISSOLVE:
			var u := clampf(_age / _phase_time, 0.0, 1.0)
			_mat.set_shader_parameter(&"dissolve_t", u)
			if u >= 1.0:
				reset_off()


func _step_cross_fly(delta: float) -> void:
	var prev_pos := global_position
	var step := minf(_cross_speed * delta, maxf(0.01, _cross_span - _cross_traveled))
	var movement := inward_dir * step
	var next_pos := prev_pos + movement

	# Gọt vùng trúng đòn theo lõi thân cáo (_hit_radius) riêng cho Đòn 2 để tai/đuôi sượt laser vẫn an toàn,
	# tuyệt đối không sửa Player/HurtboxComponent nhằm tránh mọi rủi ro cho scene chơi chính.
	if not _cross_hit_done and is_instance_valid(_target):
		var p := _target as Player
		if p != null and absf((p.global_position.y + 0.85) - prev_pos.y) <= 1.25:
			var a := Vector2(prev_pos.x, prev_pos.z)
			var b := Vector2(next_pos.x, next_pos.z)
			var pt := Vector2(p.global_position.x, p.global_position.z)
			var closest := Geometry2D.get_closest_point_to_segment(pt, a, b)
			if pt.distance_squared_to(closest) <= _hit_radius * _hit_radius:
				var hurtbox := p.get_node_or_null(^"HurtboxComponent") as HurtboxComponent
				if hurtbox != null and _boss != null and _boss.field != null:
					_cross_hit_done = true
					_boss.field.hit_damage(hurtbox, _contact_damage, inward_dir, 1.1)

	global_position = next_pos
	_cross_traveled += step
	if _cross_traveled >= _cross_span - 0.05:
		global_position = _start_pos + inward_dir * _cross_span
		edge_idx = (edge_idx + 4) % 8
		inward_dir = -inward_dir
		_orient_horizontal(inward_dir)
		_mat.set_shader_parameter(&"glow_hot", 0.22)
		_set_wind_enabled(false)
		CombatFx.spawn_hit(global_position, inward_dir, Color("#ff2434"), 0.34)
		mode = Mode.WALL_STUCK


func _check_perimeter_contact() -> void:
	if _contact_cd > 0.0 or not is_instance_valid(_target):
		return
	var p := _target as Player
	if p == null:
		return
	var offset := p.global_position - global_position
	if absf(offset.y) > 1.8:
		return
	if offset.slide(Vector3.UP).length_squared() <= 0.78 * 0.78:
		_contact_cd = 0.45
		var hurt := p.get_node_or_null(^"HurtboxComponent") as HurtboxComponent
		var push_dir := (_arena_center - p.global_position).slide(Vector3.UP)
		if push_dir.length_squared() < 0.01:
			push_dir = inward_dir
		else:
			push_dir = push_dir.normalized()
		if hurt != null and _boss != null and _boss.field != null:
			_boss.field.hit_damage(hurt, _contact_damage, push_dir, 1.0)
		if p.wind_receiver != null:
			p.wind_receiver.push(push_dir * _perimeter_knockback)


func _update_laser_pose() -> void:
	var fwd := inward_dir.normalized()
	var up := Vector3.UP
	var right := up.cross(fwd).normalized()
	_laser.global_transform = Transform3D(Basis(right, up, fwd * _cross_span), global_position)


func _orient_upright() -> void:
	# Mũi lông hướng lên trời (+Y) lúc triệu hồi để hiệu ứng cháy hình thành từ dưới lên thật tự nhiên.
	_visual.global_basis = Basis.IDENTITY * _visual.scale.x


func _orient_vertical() -> void:
	# Mũi lông chúc xuống mặt đất (-Y).
	_visual.global_basis = Basis(Vector3.RIGHT, PI) * _visual.scale.x


func _orient_horizontal(direction: Vector3) -> void:
	if direction.is_zero_approx():
		return
	var up := Vector3.RIGHT if absf(direction.normalized().dot(Vector3.UP)) > 0.95 else Vector3.UP
	_visual.global_basis = Basis.looking_at(direction, up, true) * _visual.scale.x
	_visual.rotate_object_local(Vector3.RIGHT, PI * 0.5)


func _set_wind_enabled(active: bool) -> void:
	if _receiver == null:
		return
	_receiver.enabled = active
	_receiver.set_deferred(&"monitorable", active)
