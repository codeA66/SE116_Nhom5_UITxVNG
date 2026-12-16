class_name JarlGroundCleave
extends Node3D
## Thực thể 2H_attack (chém trời trực tiếp, không còn sóng bay ngang):
## 1) Khớp ngay nhịp vung rìu xuống: hiện Dải cảnh báo chéo + Màn sáng trời dưới chân Player (bám nhẹ rồi khóa).
## 2) Đúng lúc khóa vị trí: phát tín hiệu warning_locked để rìu lóe sáng gắt, chờ đúng cleave_glow_to_strike_delay (0.3s).
## 3) Giáng Lưỡi Chém Trời khổng lồ xuống cày xé rãnh sàn (collision động 1 hit + ScreenShake + vảy băng dựng bờ),
##    xong bàn giao dư chấn tan vỡ lần lượt độc lập.

signal warning_started
signal warning_locked
signal cleave_started
signal finished

enum Phase { WARNING_TRACK, CLEAVE_SWEEP, DONE }

const CLEAVE_SHADER := preload("res://entities/bosses/ice/frostguard_jarl/fx/shaders/jarl_ice_cleave.gdshader")
const SKY_SLAM_DROP_FRAC: float = 0.16

var is_warning_active: bool = false
var warning_center: Vector3 = Vector3.ZERO

var _boss: Enemy
var _fx: JarlIceFx
var _data: FrostguardJarlPhase1Data
var _origin_pos: Vector3 = Vector3.ZERO
var _aim_dir: Vector3 = Vector3.BACK
var _phase: Phase = Phase.WARNING_TRACK
var _timer: float = 0.0
var _track_dur: float = 0.25
var _total_warn_dur: float = 0.55
var _is_phase2_extended: bool = false
var _cleave_length_val: float = 11.5
var _cleave_width_val: float = 2.6
var _cleave_sweep_dur_val: float = 0.30
var _cleave_damage_val: int = 200
var _cleave_knockback_val: float = 11.0
var _cleave_shake_val: float = 0.72
var _angle_track_max_rad: float = 0.0
var _initial_strip_yaw: float = 0.0
var _base_anchor_pos: Vector3 = Vector3.ZERO

# Visual pha 1: Cảnh báo chéo & màn sáng trời
var _warn_root: Node3D
var _strip_mesh: MeshInstance3D
var _strip_mat: ShaderMaterial
var _curtain_mesh: MeshInstance3D
var _curtain_mat: ShaderMaterial
var _warn_light: OmniLight3D
var _lock_fired: bool = false
var _lock_flash: float = 0.0
var _strip_yaw: float = 0.0
var _strip_dir: Vector3 = Vector3.BACK

# Visual pha 2: Lưỡi chém trời + rãnh xẻ + vảy băng dựng + mảnh bay
var _gouge_mesh: MeshInstance3D
var _gouge_mat: ShaderMaterial
var _blade_node: Node3D
var _blade_mat: ShaderMaterial
var _plow_mat: ShaderMaterial
var _cleave_light: OmniLight3D
var _slabs_holder: Node3D
var _slab_mat: ShaderMaterial
var _slab_items: Array[Dictionary] = []
var _next_slab_dist: float = 0.35
var _next_ring_dist: float = 2.8
var _next_shake_dist: float = 4.2
var _prev_sweep_u: float = 0.0

var _cleave_hits: Array[HurtboxComponent] = []
var _box := BoxShape3D.new()
var _shape_query := PhysicsShapeQueryParameters3D.new()
var _rng := RandomNumberGenerator.new()


func launch(boss: Enemy, fx: JarlIceFx, data: FrostguardJarlPhase1Data, origin: Vector3, dir: Vector3) -> void:
	_boss = boss
	_fx = fx
	_data = data
	_rng.randomize()
	_is_phase2_extended = false
	_cleave_length_val = maxf(_data.cleave_length, 3.0)
	_cleave_width_val = maxf(_data.cleave_width, 1.0)
	_cleave_sweep_dur_val = maxf(_data.cleave_sweep_duration, 0.06)
	_cleave_damage_val = _data.cleave_damage
	_cleave_knockback_val = _data.cleave_knockback
	_cleave_shake_val = _data.cleave_screen_shake
	_angle_track_max_rad = 0.0
	_origin_pos = Vector3(origin.x, 0.0, origin.z)
	_base_anchor_pos = Vector3(boss.global_position.x, 0.0, boss.global_position.z) if is_instance_valid(boss) else _origin_pos
	_aim_dir = Vector3(dir.x, 0.0, dir.z).normalized()
	if _aim_dir.is_zero_approx():
		_aim_dir = Vector3.BACK

	_shape_query.shape = _box
	_shape_query.collision_mask = JarlIceFx.LAYER_PLAYER_HURTBOX
	_shape_query.collide_with_areas = true
	_shape_query.collide_with_bodies = false

	_track_dur = maxf(_data.cleave_track_duration, 0.0)
	var glow_delay := maxf(_data.cleave_glow_to_strike_delay, 0.05)
	_total_warn_dur = _track_dur + glow_delay
	_begin_warning()


## Khởi chạy biến thể Chém Trời Giáng Mở Rộng Phase 2: dài hơn hẳn Phase 1 và xoay bám nhẹ theo góc Player trước khi khóa cứng.
func launch_phase2_extended(
	boss: Enemy,
	fx: JarlIceFx,
	p1_data: FrostguardJarlPhase1Data,
	p2_data: FrostguardJarlPhase2Data,
	origin: Vector3,
	dir: Vector3
) -> void:
	_boss = boss
	_fx = fx
	_data = p1_data if p1_data != null else FrostguardJarlPhase1Data.new()
	var d2 := p2_data if p2_data != null else FrostguardJarlPhase2Data.new()
	_rng.randomize()
	_is_phase2_extended = true
	_cleave_length_val = maxf(d2.dash_cleave_sky_length, 6.0)
	_cleave_width_val = maxf(d2.dash_cleave_sky_width, 1.4)
	_cleave_sweep_dur_val = maxf(d2.dash_cleave_sky_sweep_duration, 0.08)
	_cleave_damage_val = maxi(d2.dash_cleave_sky_damage, 1)
	_cleave_knockback_val = maxf(d2.dash_cleave_sky_knockback, 0.0)
	_cleave_shake_val = clampf(d2.dash_cleave_screen_shake, 0.0, 1.0)
	_angle_track_max_rad = deg_to_rad(clampf(d2.dash_cleave_sky_track_max_deg, 0.0, 80.0))
	_origin_pos = Vector3(origin.x, 0.0, origin.z)
	_base_anchor_pos = Vector3(boss.global_position.x, 0.0, boss.global_position.z) if is_instance_valid(boss) else _origin_pos
	_aim_dir = Vector3(dir.x, 0.0, dir.z).normalized()
	if _aim_dir.is_zero_approx():
		_aim_dir = Vector3.BACK

	_shape_query.shape = _box
	_shape_query.collision_mask = JarlIceFx.LAYER_PLAYER_HURTBOX
	_shape_query.collide_with_areas = true
	_shape_query.collide_with_bodies = false

	_track_dur = maxf(d2.dash_cleave_sky_track_duration, 0.0)
	var glow_delay := maxf(d2.dash_cleave_sky_lock_delay, 0.06)
	_total_warn_dur = _track_dur + glow_delay
	_begin_warning()


func get_effective_length() -> float:
	return _cleave_length_val


func get_strip_yaw() -> float:
	return _strip_yaw


func on_boss_died() -> void:
	force_cancel()


func force_cancel() -> void:
	if _phase == Phase.DONE:
		return
	_phase = Phase.DONE
	is_warning_active = false
	queue_free()


func _physics_process(delta: float) -> void:
	_step_slabs_pop(delta)
	match _phase:
		Phase.WARNING_TRACK:
			_step_warning(delta)
		Phase.CLEAVE_SWEEP:
			_step_cleave_sweep(delta)


func _begin_warning() -> void:
	_phase = Phase.WARNING_TRACK
	_timer = 0.0
	_lock_fired = false
	_lock_flash = 0.0
	is_warning_active = true
	var p := _get_target_pos()
	warning_center = Vector3(p.x, 0.0, p.z)
	if _is_phase2_extended:
		# Phase 2: lấy hướng từ boss -> Player hiện tại (cộng góc chéo nhẹ 14°) làm tâm góc xoay bám ±30°.
		var from_anchor := (warning_center - _base_anchor_pos)
		var base_dir := from_anchor.normalized() if from_anchor.length_squared() > 0.04 else _aim_dir
		_initial_strip_yaw = atan2(base_dir.x, base_dir.z) + deg_to_rad(14.0)
		_strip_yaw = _initial_strip_yaw
	else:
		_strip_yaw = atan2(_aim_dir.x, _aim_dir.z) + deg_to_rad(28.0)
		_initial_strip_yaw = _strip_yaw
	_strip_dir = Vector3(sin(_strip_yaw), 0.0, cos(_strip_yaw)).normalized()

	_warn_root = Node3D.new()
	_warn_root.position = warning_center
	_warn_root.rotation.y = _strip_yaw
	_warn_root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_warn_root)

	# 1. Dải cảnh báo chéo tương phản mạnh dưới sàn (nền xanh-đen + viền laser + mũi tên đúng chiều chém).
	_strip_mesh = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(_cleave_width_val, _cleave_length_val)
	_strip_mesh.mesh = pm
	_strip_mat = ShaderMaterial.new()
	_strip_mat.shader = CLEAVE_SHADER
	_strip_mat.set_shader_parameter(&"mode", 0)
	_strip_mat.set_shader_parameter(&"span_length", _cleave_length_val)
	_strip_mat.set_shader_parameter(&"intensity", 2.25)
	_strip_mat.set_shader_parameter(&"seed", _rng.randf_range(0.0, 20.0))
	_strip_mesh.material_override = _strip_mat
	_strip_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_strip_mesh.position = Vector3(0.0, 0.075, 0.0)
	_warn_root.add_child(_strip_mesh)

	# 2. Màn ánh sáng rọi thẳng từ trời xuống dọc trục dải cảnh báo.
	_curtain_mesh = MeshInstance3D.new()
	var cm := PlaneMesh.new()
	var curtain_h := clampf(_data.cleave_sky_height * 0.62, 7.5, 16.0)
	cm.size = Vector2(_cleave_length_val, curtain_h)
	cm.orientation = PlaneMesh.FACE_X
	_curtain_mesh.mesh = cm
	_curtain_mat = ShaderMaterial.new()
	_curtain_mat.shader = CLEAVE_SHADER
	_curtain_mat.set_shader_parameter(&"mode", 1)
	_curtain_mat.set_shader_parameter(&"span_length", _cleave_length_val)
	_curtain_mat.set_shader_parameter(&"intensity", 1.15)
	_curtain_mat.set_shader_parameter(&"seed", _rng.randf_range(0.0, 20.0))
	_curtain_mesh.material_override = _curtain_mat
	_curtain_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_curtain_mesh.position = Vector3(0.0, curtain_h * 0.5, 0.0)
	_warn_root.add_child(_curtain_mesh)

	# 3. Đèn hắt sáng & hạt tinh thể băng li ti trồi dọc dải báo động.
	var sparks := CPUParticles3D.new()
	sparks.amount = 28
	sparks.lifetime = 0.48
	var qm := QuadMesh.new()
	qm.size = Vector2(0.32, 0.32)
	sparks.mesh = qm
	sparks.material_override = JarlIceFx.get_snow_material()
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	sparks.emission_box_extents = Vector3(_cleave_width_val * 0.45, 0.15, _cleave_length_val * 0.48)
	sparks.position = Vector3(0.0, 0.15, 0.0)
	sparks.direction = Vector3.UP
	sparks.spread = 15.0
	sparks.initial_velocity_min = 2.6
	sparks.initial_velocity_max = 6.2
	sparks.gravity = Vector3.ZERO
	_warn_root.add_child(sparks)

	_warn_light = OmniLight3D.new()
	_warn_light.light_color = Color(0.24, 0.84, 1.0)
	_warn_light.omni_range = clampf(_cleave_length_val * 0.72, 8.0, 24.0)
	_warn_light.light_energy = 2.2
	_warn_light.shadow_enabled = false
	_warn_light.position = Vector3(0.0, 1.6, 0.0)
	_warn_root.add_child(_warn_light)

	warning_started.emit()


func _step_warning(delta: float) -> void:
	_timer += delta
	if _timer <= _track_dur and is_instance_valid(_boss) and _boss.has_target():
		var want := _get_target_pos()
		var flat_want := Vector3(want.x, 0.0, want.z)
		warning_center = warning_center.lerp(flat_want, clampf(delta * 7.5, 0.0, 1.0))
		# Phase 2: xoay nhẹ góc dải cảnh báo bám theo hướng chạy của Player (giới hạn trong ±_angle_track_max_rad) rồi khóa cứng trước khi giáng!
		if _angle_track_max_rad > 0.005:
			var from_anchor := flat_want - _base_anchor_pos
			if from_anchor.length_squared() > 0.25:
				var want_yaw := atan2(from_anchor.x, from_anchor.z)
				var clamped_off := clampf(wrapf(want_yaw - _initial_strip_yaw, -PI, PI), -_angle_track_max_rad, _angle_track_max_rad)
				var target_yaw := _initial_strip_yaw + clamped_off
				var yaw_diff := wrapf(target_yaw - _strip_yaw, -PI, PI)
				_strip_yaw += yaw_diff * clampf(delta * 8.5, 0.0, 1.0)
				_strip_dir = Vector3(sin(_strip_yaw), 0.0, cos(_strip_yaw)).normalized()
		if is_instance_valid(_warn_root):
			_warn_root.position = warning_center
			_warn_root.rotation.y = _strip_yaw
	elif not _lock_fired:
		# Đúng khoảnh khắc khóa vị trí: nhá sáng vệt & bật tín hiệu cho rìu sáng rực suốt pha khóa trước khi giáng xuống!
		_lock_fired = true
		_lock_flash = 1.0
		var host: Node = get_parent() if get_parent() != null else self
		var half_len := _cleave_length_val * 0.5
		JarlSlashAftermath.spawn_anticipation_flare(host, warning_center + Vector3.UP * 0.65, 2.2, 0.22)
		JarlSlashAftermath.spawn_anticipation_flare(host, warning_center - _strip_dir * half_len + Vector3.UP * 0.55, 1.65, 0.20)
		warning_locked.emit()

	_lock_flash = maxf(_lock_flash - delta * 4.2, 0.0)
	var u := clampf(_timer / maxf(_total_warn_dur, 0.08), 0.0, 1.0)
	_strip_mat.set_shader_parameter(&"progress", u)
	_strip_mat.set_shader_parameter(&"lock_flash", _lock_flash)
	_strip_mat.set_shader_parameter(&"is_locked", 1.0 if _lock_fired else 0.0)
	_curtain_mat.set_shader_parameter(&"progress", u)
	_curtain_mat.set_shader_parameter(&"lock_flash", _lock_flash)
	if is_instance_valid(_warn_light):
		_warn_light.light_energy = lerpf(2.2, 5.4, u) + _lock_flash * 4.0

	if _timer >= _total_warn_dur:
		_begin_cleave_sweep()


func _begin_cleave_sweep() -> void:
	_phase = Phase.CLEAVE_SWEEP
	_timer = 0.0
	_prev_sweep_u = 0.0
	_next_slab_dist = 0.25
	_next_ring_dist = 2.4
	_next_shake_dist = 3.8
	is_warning_active = false
	if is_instance_valid(_warn_root):
		_warn_root.visible = false
	if is_instance_valid(_boss) and _boss is FrostguardJarl:
		(_boss as FrostguardJarl).play_sfx_at(&"sky_cleave_2h", warning_center, 0.0, 0.0, 0.0, true)

	var half_len := _cleave_length_val * 0.5
	var start_pt := warning_center - _strip_dir * half_len

	# 1. Rãnh xẻ đất sâu cày dọc theo đúng quỹ đạo vệt chém (lộ dần theo bước kéo!).
	_gouge_mesh = MeshInstance3D.new()
	var gm := PlaneMesh.new()
	gm.size = Vector2(_cleave_width_val * 1.18, _cleave_length_val)
	_gouge_mesh.mesh = gm
	_gouge_mat = ShaderMaterial.new()
	_gouge_mat.shader = CLEAVE_SHADER
	_gouge_mat.set_shader_parameter(&"mode", 3)
	_gouge_mat.set_shader_parameter(&"span_length", _cleave_length_val)
	_gouge_mat.set_shader_parameter(&"carve_u", 0.02)
	_gouge_mat.set_shader_parameter(&"close_progress", 0.0)
	_gouge_mat.set_shader_parameter(&"seed", _rng.randf_range(0.0, 20.0))
	_gouge_mesh.material_override = _gouge_mat
	_gouge_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_gouge_mesh.position = warning_center + Vector3.UP * 0.055
	_gouge_mesh.rotation.y = _strip_yaw
	add_child(_gouge_mesh)

	# 2. Cụm Lưỡi Chém Trời Khổng Lồ kèm mũi cày tuyết chữ V & bụi băng bắn tung.
	_blade_node = Node3D.new()
	_blade_node.position = start_pt + Vector3.UP * 4.5
	_blade_node.rotation.y = _strip_yaw
	add_child(_blade_node)

	_blade_mat = ShaderMaterial.new()
	_blade_mat.shader = CLEAVE_SHADER
	_blade_mat.set_shader_parameter(&"mode", 2)
	_blade_mat.set_shader_parameter(&"intensity", 2.45)
	_blade_mat.set_shader_parameter(&"seed", _rng.randf_range(0.0, 20.0))

	var blade_mi := MeshInstance3D.new()
	blade_mi.mesh = JarlCleaveMeshes.build_sky_cleave_blade_mesh(
		maxf(_cleave_width_val * 1.15, 4.6),
		maxf(_cleave_width_val * 0.72, 2.8),
		_data.cleave_sky_height,
		_data.cleave_sky_slant_deg
	)
	blade_mi.material_override = _blade_mat
	blade_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_blade_node.add_child(blade_mi)

	_plow_mat = JarlIceFx.make_slash_material(2.55)
	_plow_mat.set_shader_parameter(&"mode", 0)
	_plow_mat.set_shader_parameter(&"seed", _rng.randf_range(0.0, 20.0))
	var plow_mi := MeshInstance3D.new()
	plow_mi.mesh = JarlCleaveMeshes.build_ground_plow_mesh(_cleave_width_val * 1.55, 3.2)
	plow_mi.material_override = _plow_mat
	plow_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plow_mi.position = Vector3(0.0, 0.08, 0.35)
	_blade_node.add_child(plow_mi)

	var wake_snow := CPUParticles3D.new()
	wake_snow.amount = 42
	wake_snow.lifetime = 0.48
	var qm := QuadMesh.new()
	qm.size = Vector2(0.85, 0.85)
	wake_snow.mesh = qm
	wake_snow.material_override = JarlIceFx.get_snow_material()
	wake_snow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wake_snow.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	wake_snow.emission_box_extents = Vector3(_cleave_width_val * 0.42, 0.35, 0.85)
	wake_snow.position = Vector3(0.0, 0.45, -0.3)
	wake_snow.direction = Vector3(0.0, 0.85, -0.55)
	wake_snow.spread = 72.0
	wake_snow.initial_velocity_min = 4.5
	wake_snow.initial_velocity_max = 10.5
	wake_snow.gravity = Vector3(0.0, -9.0, 0.0)
	wake_snow.scale_amount_min = 0.8
	wake_snow.scale_amount_max = 2.2
	_blade_node.add_child(wake_snow)

	_cleave_light = OmniLight3D.new()
	_cleave_light.light_color = Color(0.28, 0.86, 1.0)
	_cleave_light.omni_range = 18.0
	_cleave_light.light_energy = 8.5
	_cleave_light.shadow_enabled = false
	_cleave_light.position = start_pt + Vector3.UP * 2.2
	add_child(_cleave_light)

	# 3. Chuẩn bị hai hàng vảy băng dựng bờ (thuần hình ảnh, crack -> nổ vỡ lần lượt ở pha dư chấn).
	_slabs_holder = Node3D.new()
	add_child(_slabs_holder)
	_slab_mat = JarlIceFx.get_crystal_material().duplicate() as ShaderMaterial
	_slab_mat.set_shader_parameter(&"crack_intensity", 0.0)
	_slab_mat.set_shader_parameter(&"crack_heat", 0.0)
	_slab_mat.set_shader_parameter(&"glow_boost", 0.55)

	# 4. Cú giáng chạm đất đầu tuyến: khựng hình ngắn + ScreenShake mạnh + sóng chấn động!
	var host: Node = get_parent() if get_parent() != null else self
	JarlSlashAftermath.spawn_shockwave_v2(host, start_pt + Vector3.UP * 0.12, 0.65, _cleave_width_val * 1.55, 0.44, Vector3.UP)
	JarlSlashAftermath.spawn_anticipation_flare(host, start_pt + Vector3.UP * 1.25, 3.4, 0.24)
	JarlSlashAftermath.spawn_flash_light(host, start_pt + Vector3.UP * 2.0, 9.5, 16.0, 0.28)
	if is_instance_valid(_fx):
		_fx.spawn_shatter_burst(start_pt + Vector3.UP * 0.85, maxi(_data.shatter_shard_count, 16), _data.shatter_spread_speed * 1.5, 1.35)
	_add_screen_shake(_cleave_shake_val)
	_trigger_micro_hitstop(_data.cleave_hitstop_duration)
	cleave_started.emit()


func _step_cleave_sweep(delta: float) -> void:
	_timer += delta
	var dur := maxf(_cleave_sweep_dur_val, 0.06)
	var u := clampf(_timer / dur, 0.0, 1.0)
	var half_len := _cleave_length_val * 0.5
	var start_pt := warning_center - _strip_dir * half_len
	var end_pt := warning_center + _strip_dir * half_len

	var prev_pt := start_pt.lerp(end_pt, _prev_sweep_u)
	var cur_pt := start_pt.lerp(end_pt, u)
	var drop_y := lerpf(4.5, 0.0, clampf(u / SKY_SLAM_DROP_FRAC, 0.0, 1.0))
	_blade_node.position = cur_pt + Vector3.UP * drop_y
	_gouge_mat.set_shader_parameter(&"carve_u", clampf(u + 0.03, 0.02, 1.0))
	if is_instance_valid(_cleave_light):
		_cleave_light.position = cur_pt + Vector3.UP * 2.2
		_cleave_light.light_energy = lerpf(8.5, 5.2, u)

	# Va chạm động quét đúng theo vị trí lưới chém vừa rạch tới (1 hit duy nhất).
	var seg_len := maxf(prev_pt.distance_to(cur_pt) + 1.0, 1.1)
	_box.size = Vector3(_cleave_width_val, 3.6, seg_len)
	_shape_query.transform = Transform3D(Basis(Vector3.UP, _strip_yaw), (prev_pt + cur_pt) * 0.5 + Vector3.UP * 1.65)
	var space := get_world_3d().direct_space_state
	for hit: Dictionary in space.intersect_shape(_shape_query, 6):
		var hb := hit["collider"] as HurtboxComponent
		if hb != null and hb.owner is Player and not hb in _cleave_hits:
			_cleave_hits.append(hb)
			var src: Node = _boss if is_instance_valid(_boss) else null
			var info := DamageInfo.new(_cleave_damage_val, DamageInfo.Type.ICE, _strip_dir * _cleave_knockback_val, src)
			info.direction = _strip_dir
			hb.receive_hit(info)

	# Dựng vảy băng hai bên bờ rãnh + sóng chấn động cuốn theo + mảnh đá băng văng hai phía (thuần hình ảnh).
	var dist_cov := u * _cleave_length_val
	while _next_slab_dist <= dist_cov:
		_spawn_rim_slabs(start_pt + _strip_dir * _next_slab_dist)
		_next_slab_dist += 0.95
	var host: Node = get_parent() if get_parent() != null else self
	while _next_ring_dist <= dist_cov:
		var rpos := start_pt + _strip_dir * _next_ring_dist + Vector3.UP * 0.10
		JarlSlashAftermath.spawn_shockwave_v2(host, rpos, 0.50, _cleave_width_val * 1.18, 0.34, Vector3.UP)
		if is_instance_valid(_fx):
			_fx.spawn_shatter_burst(rpos + Vector3.UP * 0.45, 7, _data.shatter_spread_speed * 1.25, 1.0)
		_next_ring_dist += 2.85
	while _next_shake_dist <= dist_cov:
		_add_screen_shake(_cleave_shake_val * 0.38)
		_next_shake_dist += 4.6

	if is_instance_valid(_fx) and int(_timer * 42.0) != int((_timer - delta) * 42.0):
		var right_v := Vector3(_strip_dir.z, 0.0, -_strip_dir.x).normalized()
		for s: float in [-1.0, 1.0]:
			var eject_dir := (right_v * s * 0.85 - _strip_dir * 0.35 + Vector3.UP * 0.55).normalized()
			_fx.spawn_directional_shatter(cur_pt + right_v * (s * _cleave_width_val * 0.25) + Vector3.UP * 0.4, eject_dir, 4, 8.8, 1.1)

	_prev_sweep_u = u
	if u >= 1.0:
		_finish_sweep(start_pt, end_pt)


func _spawn_rim_slabs(center_pt: Vector3) -> void:
	var meshes := JarlCleaveMeshes.get_crust_slab_meshes()
	var right_vec := Vector3(_strip_dir.z, 0.0, -_strip_dir.x).normalized()
	var rim_off := _cleave_width_val * 0.50
	for side: float in [-1.0, 1.0]:
		var mi := MeshInstance3D.new()
		mi.mesh = meshes[_rng.randi_range(0, meshes.size() - 1)]
		mi.material_override = _slab_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var h := _rng.randf_range(0.95, 1.75)
		var w := _rng.randf_range(0.75, 1.20)
		mi.position = center_pt + right_vec * (side * (rim_off + _rng.randf_range(-0.18, 0.24))) + _strip_dir * _rng.randf_range(-0.25, 0.25)
		mi.rotation.y = _strip_yaw + (0.0 if side > 0.0 else PI) + _rng.randf_range(-0.25, 0.25)
		mi.rotation.x = _rng.randf_range(-0.16, 0.16)
		mi.scale = Vector3(w, 0.05, w)
		_slabs_holder.add_child(mi)
		_slab_items.append({"node": mi, "target_h": h, "age": 0.0})


func _step_slabs_pop(delta: float) -> void:
	if _slab_items.is_empty():
		return
	for i: int in range(_slab_items.size() - 1, -1, -1):
		var item: Dictionary = _slab_items[i]
		var mi := item["node"] as MeshInstance3D
		if not is_instance_valid(mi):
			_slab_items.remove_at(i)
			continue
		var age := float(item["age"]) + delta
		item["age"] = age
		var u := clampf(age / 0.075, 0.0, 1.0)
		var target_h := float(item["target_h"])
		mi.scale.y = lerpf(0.05, target_h, 1.0 - pow(1.0 - u, 3.0))
		if u >= 1.0:
			_slab_items.remove_at(i)


func _finish_sweep(start_pt: Vector3, end_pt: Vector3) -> void:
	_phase = Phase.DONE
	var host: Node = get_parent() if get_parent() != null else self
	JarlSlashAftermath.spawn_shockwave_v2(host, end_pt + Vector3.UP * 0.12, 0.65, _cleave_width_val * 1.48, 0.42, Vector3.UP)
	if is_instance_valid(_fx):
		_fx.spawn_shatter_burst(end_pt + Vector3.UP * 0.9, maxi(_data.shatter_shard_count, 14), _data.shatter_spread_speed * 1.4, 1.25)
	_add_screen_shake(_cleave_shake_val * 0.55)

	for item: Dictionary in _slab_items:
		var mi := item["node"] as MeshInstance3D
		if is_instance_valid(mi):
			mi.scale.y = float(item["target_h"])
	_slab_items.clear()

	var aftermath := JarlCleaveAftermath.new()
	aftermath.name = "JarlCleaveAftermath"
	host.add_child(aftermath)
	aftermath.top_level = true
	aftermath.global_transform = Transform3D.IDENTITY
	aftermath.begin_aftermath(
		_fx,
		_gouge_mesh, _gouge_mat,
		_slabs_holder, _slab_mat,
		_blade_node, _blade_mat, _plow_mat,
		_cleave_light,
		start_pt, _strip_dir, _cleave_length_val, _cleave_width_val,
		_data.shatter_shard_count, _data.shatter_spread_speed
	)

	finished.emit()
	queue_free()


func _add_screen_shake(amount: float) -> void:
	if amount <= 0.0 or not is_inside_tree():
		return
	var shake := get_node_or_null(^"/root/ScreenShake")
	if shake != null and shake.has_method(&"add_trauma"):
		shake.call(&"add_trauma", amount)


func _trigger_micro_hitstop(duration: float) -> void:
	if duration <= 0.0 or not is_inside_tree():
		return
	var hit_stop := get_node_or_null(^"/root/HitStop")
	if hit_stop != null and hit_stop.has_method(&"stop"):
		hit_stop.call(&"stop", duration)


func _get_target_pos() -> Vector3:
	if is_instance_valid(_boss) and _boss.has_target():
		return _boss.target.global_position
	return _origin_pos + _aim_dir * 8.0
