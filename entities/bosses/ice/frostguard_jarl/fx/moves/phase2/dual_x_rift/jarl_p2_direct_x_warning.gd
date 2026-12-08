class_name JarlP2DirectXWarning
extends Node3D
## Cảnh báo X-Rift theo kiểu dòng chảy không gian tự nhiên tại vị trí Player (bám 0.20s -> khóa 0.30s):
## 1) Vùng trũng xoáy không gian trên sàn + làn sương tinh vân-băng hữu cơ viền đúng bán kính rip_radius (phương án 2.A);
## 2) 4 dải dòng chảy không gian 3D uốn lượn xoắn hút tụ vào tâm theo 4 góc chéo ±45°;
## 3) 2 khe rạn chiều không gian chữ X hữu cơ lộ nền tinh vân vũ trụ & viền khúc xạ cyan-trắng bén lạnh;
## 4) Hạt bụi tinh vân hút xoắn vào tâm -> rạch bùng đa tầng nối mượt trực tiếp sang JarlXRift Cực Đại.

const SPATIAL_SHADER := preload("res://entities/bosses/ice/frostguard_jarl/fx/moves/phase2/dual_x_rift/jarl_p2_spatial_x_warn.gdshader")
const RIP_FLASH_DURATION: float = 0.32
const MOTE_COUNT: int = 10

enum Stage { TRACKING, LOCKED, RIP_FLASH, DONE }

var _boss: Enemy
var _target: Node3D
var _fx: JarlIceFx
var _p1_data: FrostguardJarlPhase1Data
var _p2_data: FrostguardJarlPhase2Data

var _stage: Stage = Stage.DONE
var _elapsed: float = 0.0
var _floor_y: float = 0.0
var _rip_radius: float = 2.6
var _locked_pos: Vector3 = Vector3.ZERO
var _initial_aim_dir: Vector3 = Vector3.BACK
var _glint_fired: bool = false
var _rip_hit_player: bool = false
var _spawned_rift: JarlXRift

var _floor_eddy: MeshInstance3D
var _floor_mat: ShaderMaterial
var _flow_root: Node3D
var _flow_mats: Array[ShaderMaterial] = []
var _crease_mark: MeshInstance3D
var _crease_mat: ShaderMaterial
var _motes_root: Node3D
var _mote_nodes: Array[MeshInstance3D] = []
var _mote_angles: PackedFloat32Array = PackedFloat32Array()
var _mote_phases: PackedFloat32Array = PackedFloat32Array()
var _mote_heights: PackedFloat32Array = PackedFloat32Array()
var _mote_mat: StandardMaterial3D
var _warn_light: OmniLight3D

var _rip_root: Node3D
var _rip_mats: Array[ShaderMaterial] = []

var _sphere := SphereShape3D.new()
var _shape_query := PhysicsShapeQueryParameters3D.new()


func _ready() -> void:
	set_physics_process(false)


## Khởi chạy chuỗi cảnh báo dòng chảy không gian X-Rift tại vị trí Player hiện tại (độc lập với FSM của boss).
func launch(
	boss: Enemy,
	fx: JarlIceFx,
	p1_data: FrostguardJarlPhase1Data,
	p2_data: FrostguardJarlPhase2Data,
	target_node: Node3D,
	fallback_pos: Vector3,
	fallback_dir: Vector3
) -> void:
	_boss = boss
	_fx = fx
	_p1_data = p1_data if p1_data != null else FrostguardJarlPhase1Data.new()
	_p2_data = p2_data if p2_data != null else FrostguardJarlPhase2Data.new()
	_target = target_node
	_floor_y = boss.global_position.y if is_instance_valid(boss) else fallback_pos.y
	_rip_radius = maxf(_p2_data.dual_xrift_rip_radius, 1.0)
	_locked_pos = _resolve_target_floor_pos(fallback_pos)
	var flat_dir := Vector3(fallback_dir.x, 0.0, fallback_dir.z)
	_initial_aim_dir = flat_dir.normalized() if flat_dir.length_squared() > 0.001 else Vector3.BACK

	global_position = _locked_pos
	_shape_query.shape = _sphere
	_shape_query.collision_mask = JarlIceFx.LAYER_PLAYER_HURTBOX
	_shape_query.collide_with_areas = true
	_shape_query.collide_with_bodies = false

	_build_spatial_warning_visuals()
	_elapsed = 0.0
	_glint_fired = false
	_rip_hit_player = false
	_spawned_rift = null
	_stage = Stage.TRACKING
	set_physics_process(true)


func get_stage_name() -> StringName:
	match _stage:
		Stage.TRACKING:
			return &"TRACKING"
		Stage.LOCKED:
			return &"LOCKED"
		Stage.RIP_FLASH:
			return &"RIP_FLASH"
		_:
			return &"DONE"


func did_rip_hit_player() -> bool:
	return _rip_hit_player


func get_spawned_rift() -> JarlXRift:
	return _spawned_rift


func force_cancel() -> void:
	_stage = Stage.DONE
	set_physics_process(false)
	queue_free()


func on_boss_died() -> void:
	force_cancel()


func _physics_process(delta: float) -> void:
	if _stage == Stage.DONE:
		set_physics_process(false)
		return
	_elapsed += delta

	match _stage:
		Stage.TRACKING:
			_tick_tracking(delta)
		Stage.LOCKED:
			_tick_locked(delta)
		Stage.RIP_FLASH:
			_tick_rip_flash()


func _tick_tracking(delta: float) -> void:
	var track_dur := maxf(_p2_data.dual_xrift_warn_track, 0.04)
	var u := clampf(_elapsed / track_dur, 0.0, 1.0)
	_locked_pos = _resolve_target_floor_pos(_locked_pos)
	global_position = _locked_pos

	var fade_in := smoothstep_f(0.0, 0.28, u)
	if _floor_mat != null:
		_floor_mat.set_shader_parameter(&"lock_progress", 0.0)
		_floor_mat.set_shader_parameter(&"fade", fade_in * 0.90)
		_floor_mat.set_shader_parameter(&"intensity", lerpf(1.12, 1.28, u))
	if _crease_mat != null:
		_crease_mat.set_shader_parameter(&"lock_progress", 0.0)
		_crease_mat.set_shader_parameter(&"progress", lerpf(0.15, 0.65, u))
		_crease_mat.set_shader_parameter(&"fade", fade_in * 0.88)
		_crease_mat.set_shader_parameter(&"intensity", lerpf(1.10, 1.26, u))
	for fm: ShaderMaterial in _flow_mats:
		fm.set_shader_parameter(&"lock_progress", 0.0)
		fm.set_shader_parameter(&"fade", fade_in * 0.86)
		fm.set_shader_parameter(&"intensity", lerpf(1.12, 1.28, u))
	if is_instance_valid(_flow_root):
		_flow_root.rotation.y += delta * 1.15
		_flow_root.scale = Vector3.ONE * lerpf(1.18, 1.06, u)
	_update_spatial_motes(delta, 0.0, fade_in)
	if is_instance_valid(_warn_light):
		_warn_light.light_energy = lerpf(1.4, 2.7, u)

	if u >= 1.0:
		_stage = Stage.LOCKED
		_elapsed = 0.0


func _tick_locked(delta: float) -> void:
	var lock_dur := maxf(_p2_data.dual_xrift_warn_lock, 0.06)
	var u := clampf(_elapsed / lock_dur, 0.0, 1.0)
	var ease_u := u * u

	# Khóa cứng vị trí để Player có 0.30s phản xạ Dash né ra khỏi vùng dòng chảy không gian sắp rách!
	if _floor_mat != null:
		_floor_mat.set_shader_parameter(&"lock_progress", u)
		_floor_mat.set_shader_parameter(&"fade", 0.95)
		_floor_mat.set_shader_parameter(&"intensity", lerpf(1.28, 1.54, u))
	if _crease_mat != null:
		_crease_mat.set_shader_parameter(&"lock_progress", u)
		_crease_mat.set_shader_parameter(&"progress", lerpf(0.65, 1.05, u))
		_crease_mat.set_shader_parameter(&"fade", 0.98)
		_crease_mat.set_shader_parameter(&"intensity", lerpf(1.26, 1.62, u))
	for fm: ShaderMaterial in _flow_mats:
		fm.set_shader_parameter(&"lock_progress", u)
		fm.set_shader_parameter(&"fade", lerpf(0.88, 0.98, u))
		fm.set_shader_parameter(&"intensity", lerpf(1.28, 1.56, u))

	# Dòng chảy không gian xoắn xiết cực nhanh & nén tụ vào tâm khe rạn!
	if is_instance_valid(_flow_root):
		_flow_root.rotation.y += delta * lerpf(1.45, 5.4, ease_u)
		var sc := lerpf(1.06, 0.76, ease_u)
		_flow_root.scale = Vector3(sc, lerpf(1.04, 0.86, ease_u), sc)
	if is_instance_valid(_crease_mark):
		var csc := lerpf(0.96, 1.12, u)
		_crease_mark.scale = Vector3.ONE * csc
	_update_spatial_motes(delta, u, 1.0)
	if is_instance_valid(_warn_light):
		_warn_light.light_energy = lerpf(2.7, 5.4, u)

	if not _glint_fired and u >= 0.62:
		_glint_fired = true
		var host: Node = get_parent() if get_parent() != null else self
		JarlSlashAftermath.spawn_anticipation_flare(host, _locked_pos + Vector3.UP * 1.48, 2.35, 0.18)

	if u >= 1.0:
		_erupt_direct_giant_x_rift()


func _erupt_direct_giant_x_rift() -> void:
	# 1. Ẩn toàn bộ lớp dòng chảy cảnh báo đúng khung hình không gian rách toạc.
	if is_instance_valid(_floor_eddy):
		_floor_eddy.visible = false
	if is_instance_valid(_flow_root):
		_flow_root.visible = false
	if is_instance_valid(_crease_mark):
		_crease_mark.visible = false
	if is_instance_valid(_motes_root):
		_motes_root.visible = false

	var rip_r := _rip_radius
	var rip_center := _locked_pos + Vector3.UP * 1.25

	# 2. Gây sát thương rạch chữ X trực tiếp tại điểm khóa (nếu Player không kịp né khỏi vùng dòng chảy).
	if get_world_3d() != null:
		var space := get_world_3d().direct_space_state
		_sphere.radius = rip_r
		_shape_query.transform = Transform3D(Basis.IDENTITY, rip_center)
		for hit: Dictionary in space.intersect_shape(_shape_query, 6):
			var hb := hit["collider"] as HurtboxComponent
			if hb != null and hb.owner is Player:
				_rip_hit_player = true
				var p_node := hb.owner as Node3D
				var push_dir := (p_node.global_position - _locked_pos).slide(Vector3.UP)
				if push_dir.length_squared() < 0.01:
					push_dir = _initial_aim_dir
				push_dir = push_dir.normalized() if push_dir.length_squared() > 0.001 else Vector3.BACK
				var src: Node = _boss if is_instance_valid(_boss) else null
				var info := DamageInfo.new(_p2_data.dual_xrift_rip_damage, DamageInfo.Type.ICE, push_dir * _p2_data.dual_xrift_rip_knockback, src)
				info.direction = push_dir
				hb.receive_hit(info)
				break

	# 3. Nhát rạch không gian đa tầng (khe vực tối + viền plasma chữ X) + sóng chấn động sàn + mảnh băng.
	_build_rip_slash_flash(rip_r)
	var host: Node = get_parent() if get_parent() != null else self
	JarlSlashAftermath.spawn_shockwave_v2(host, _locked_pos + Vector3.UP * 0.08, 0.42, rip_r * 1.72, 0.36, Vector3.UP)
	if is_instance_valid(_fx):
		_fx.spawn_shatter_burst(rip_center, 22, 9.0, 1.15)
	if _p2_data.dual_dash_screen_shake > 0.01:
		ScreenShake.add_trauma(_p2_data.dual_dash_screen_shake)

	# 4. Sinh Vết Nứt Chữ X Cực Đại (JarlXRift Phase 2 Giant) nối liền tự nhiên từ khe rạn vừa rách!
	if is_instance_valid(_fx) and is_instance_valid(_boss):
		var aim_dir := _initial_aim_dir
		if is_instance_valid(_target):
			var to_t := (_target.global_position - _locked_pos).slide(Vector3.UP)
			if to_t.length_squared() > 0.04:
				aim_dir = to_t.normalized()
		var rift := JarlXRift.new()
		rift.name = &"JarlP2GiantXRift"
		_fx.mount_arena_hazard(_boss, rift)
		var spawn_pos := Vector3(_locked_pos.x, _floor_y + maxf(_p2_data.dual_xrift_hover_height, 1.2), _locked_pos.z)
		rift.launch_phase2_giant(_boss, _fx, _p1_data, _p2_data, spawn_pos, aim_dir)
		_spawned_rift = rift

	_stage = Stage.RIP_FLASH
	_elapsed = 0.0


func _tick_rip_flash() -> void:
	var u := clampf(_elapsed / RIP_FLASH_DURATION, 0.0, 1.0)
	var ease_u := 1.0 - pow(1.0 - u, 2.2)
	var fade_v := 1.0 - smoothstep_f(0.24, 1.0, u)
	for m: ShaderMaterial in _rip_mats:
		m.set_shader_parameter(&"progress", ease_u)
		m.set_shader_parameter(&"fade", fade_v)
	if is_instance_valid(_rip_root):
		_rip_root.scale = Vector3.ONE * lerpf(0.84, 1.24, ease_u)
	if is_instance_valid(_warn_light):
		_warn_light.light_energy = lerpf(5.8, 0.0, u)
	if u >= 1.0:
		_stage = Stage.DONE
		set_physics_process(false)
		queue_free()


func _build_spatial_warning_visuals() -> void:
	var rip_r := _rip_radius
	var seed_base := randf_range(0.0, 24.0)

	# Tầng 1: Vùng trũng xoáy không gian trên sàn + làn sương tinh vân-băng viền chu vi rip_radius (phương án 2.A).
	_floor_mat = ShaderMaterial.new()
	_floor_mat.shader = SPATIAL_SHADER
	_floor_mat.set_shader_parameter(&"mode", 0)
	_floor_mat.set_shader_parameter(&"lock_progress", 0.0)
	_floor_mat.set_shader_parameter(&"fade", 0.0)
	_floor_mat.set_shader_parameter(&"intensity", 1.22)
	_floor_mat.set_shader_parameter(&"seed", seed_base)

	_floor_eddy = MeshInstance3D.new()
	_floor_eddy.name = &"SpatialGravityEddy"
	var pm := PlaneMesh.new()
	pm.size = Vector2(rip_r * 2.28, rip_r * 2.28)
	_floor_eddy.mesh = pm
	_floor_eddy.material_override = _floor_mat
	_floor_eddy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_floor_eddy.position = Vector3(0.0, 0.068, 0.0)
	add_child(_floor_eddy)

	# Tầng 2: 4 dải dòng chảy không gian 3D xoắn tụ từ 4 góc chéo vào tâm + 2 dải sương không gian cuộn cao.
	_flow_root = Node3D.new()
	_flow_root.name = &"SpatialFlowCurrents"
	add_child(_flow_root)
	_flow_mats.clear()

	for i: int in range(6):
		var is_high := (i % 2 == 1)
		var is_outer_wisp := (i >= 4)
		var base_ang := (float(i) * PI * 0.5 + PI * 0.25) if not is_outer_wisp else (float(i - 4) * PI + PI * 0.5)
		var r_out := rip_r * (1.42 if not is_outer_wisp else 1.56)
		var y_start := (2.55 if is_high else 0.34) if not is_outer_wisp else 1.85
		var y_end := 1.44 if not is_outer_wisp else 1.25
		var ribbon_w := clampf(rip_r * (0.28 if not is_outer_wisp else 0.40), 0.55, 1.55)
		var swirl_rad := deg_to_rad(118.0 if not is_outer_wisp else -145.0)

		var fm := ShaderMaterial.new()
		fm.shader = SPATIAL_SHADER
		fm.set_shader_parameter(&"mode", 1)
		fm.set_shader_parameter(&"lock_progress", 0.0)
		fm.set_shader_parameter(&"fade", 0.0)
		fm.set_shader_parameter(&"intensity", 1.24 if not is_outer_wisp else 1.05)
		fm.set_shader_parameter(&"seed", seed_base + float(i) * 4.3)
		_flow_mats.append(fm)

		var mi := MeshInstance3D.new()
		mi.mesh = _build_spatial_flow_ribbon_mesh(base_ang, swirl_rad, r_out, 0.24, y_start, y_end, ribbon_w, is_high)
		mi.material_override = fm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_flow_root.add_child(mi)

	# Tầng 3: 2 khe rạn chiều không gian chữ X hữu cơ trên không nghiêng về phía camera chéo 38m.
	_crease_mat = ShaderMaterial.new()
	_crease_mat.shader = SPATIAL_SHADER
	_crease_mat.set_shader_parameter(&"mode", 2)
	_crease_mat.set_shader_parameter(&"lock_progress", 0.0)
	_crease_mat.set_shader_parameter(&"progress", 0.15)
	_crease_mat.set_shader_parameter(&"fade", 0.0)
	_crease_mat.set_shader_parameter(&"intensity", 1.26)
	_crease_mat.set_shader_parameter(&"seed", seed_base + 7.7)

	_crease_mark = MeshInstance3D.new()
	_crease_mark.name = &"DimensionalFaultCreases"
	var qm := QuadMesh.new()
	qm.size = Vector2(rip_r * 1.98, rip_r * 1.98)
	_crease_mark.mesh = qm
	_crease_mark.material_override = _crease_mat
	_crease_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_crease_mark.position = Vector3(0.0, 1.48, 0.0)
	_crease_mark.rotation_degrees = Vector3(-36.0, 0.0, 0.0)
	add_child(_crease_mark)

	# Tầng 4: Hạt bụi tinh vân/tinh thể băng hút xoắn vào điểm nứt (dùng chung 1 mesh & 1 material nhẹ).
	_build_spatial_motes()

	_warn_light = OmniLight3D.new()
	_warn_light.light_color = Color(0.16, 0.78, 1.0)
	_warn_light.omni_range = rip_r * 3.4
	_warn_light.light_energy = 1.6
	_warn_light.shadow_enabled = false
	_warn_light.position = Vector3(0.0, 1.40, 0.0)
	add_child(_warn_light)


func _build_spatial_motes() -> void:
	_motes_root = Node3D.new()
	_motes_root.name = &"SpatialInwardMotes"
	add_child(_motes_root)
	_mote_nodes.clear()
	_mote_angles.resize(MOTE_COUNT)
	_mote_phases.resize(MOTE_COUNT)
	_mote_heights.resize(MOTE_COUNT)

	var shard_mesh := BoxMesh.new()
	shard_mesh.size = Vector3(0.11, 0.34, 0.11)
	_mote_mat = StandardMaterial3D.new()
	_mote_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mote_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mote_mat.albedo_color = Color(0.55, 0.94, 1.0, 0.85)
	_mote_mat.emission_enabled = true
	_mote_mat.emission = Color(0.28, 0.88, 1.0)
	_mote_mat.emission_energy_multiplier = 1.45

	for i: int in range(MOTE_COUNT):
		_mote_angles[i] = float(i) * (TAU / float(MOTE_COUNT)) + randf_range(-0.2, 0.2)
		_mote_phases[i] = float(i) / float(MOTE_COUNT)
		_mote_heights[i] = randf_range(0.35, 2.55)
		var mi := MeshInstance3D.new()
		mi.mesh = shard_mesh
		mi.material_override = _mote_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_motes_root.add_child(mi)
		_mote_nodes.append(mi)


func _update_spatial_motes(delta: float, lock_u: float, fade_v: float) -> void:
	if not is_instance_valid(_motes_root):
		return
	if _mote_mat != null:
		_mote_mat.albedo_color.a = clampf(fade_v * 0.88, 0.0, 0.92)
	var pull_spd := lerpf(1.35, 3.25, lock_u)
	var spin_spd := lerpf(2.2, 6.2, lock_u)
	for i: int in range(_mote_nodes.size()):
		var mi := _mote_nodes[i]
		if not is_instance_valid(mi):
			continue
		_mote_phases[i] = fmod(_mote_phases[i] + delta * pull_spd, 1.0)
		_mote_angles[i] += delta * spin_spd
		var p := _mote_phases[i]
		var rad := lerpf(_rip_radius * 1.32, 0.16, pow(p, 0.85))
		var h := lerpf(_mote_heights[i], 1.45, p)
		var ang := _mote_angles[i]
		mi.position = Vector3(cos(ang) * rad, h, sin(ang) * rad)
		mi.rotation = Vector3(0.45, -ang, 0.72)
		var sc := sin(p * PI) * lerpf(0.85, 1.25, lock_u)
		mi.scale = Vector3(sc, sc * (1.0 + lock_u * 0.75), sc)


func _build_rip_slash_flash(rip_r: float) -> void:
	_rip_root = Node3D.new()
	_rip_root.name = &"DirectXRipFlash"
	_rip_root.position = Vector3(0.0, 1.48, 0.0)
	_rip_root.rotation_degrees = Vector3(-34.0, 0.0, 0.0)
	add_child(_rip_root)
	_rip_mats.clear()

	var bar_len := rip_r * 2.75
	var bar_w := clampf(rip_r * 0.56, 0.95, 2.25)
	for i: int in range(2):
		var mat := ShaderMaterial.new()
		mat.shader = SPATIAL_SHADER
		mat.set_shader_parameter(&"mode", 3)
		mat.set_shader_parameter(&"progress", 0.0)
		mat.set_shader_parameter(&"fade", 1.0)
		mat.set_shader_parameter(&"intensity", 1.52)
		mat.set_shader_parameter(&"seed", float(i) * 6.7 + 1.4)
		var qm := QuadMesh.new()
		qm.size = Vector2(bar_len, bar_w)
		var mi := MeshInstance3D.new()
		mi.mesh = qm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.rotation_degrees = Vector3(0.0, 0.0, 45.0 if i == 0 else -45.0)
		_rip_root.add_child(mi)
		_rip_mats.append(mat)


## Dựng 1 dải dòng chảy không gian 3D uốn xoắn mềm từ bán kính ngoài hút về tâm khe nứt (UV.x = 0 ngoài -> 1 tâm).
static func _build_spatial_flow_ribbon_mesh(
	start_angle: float,
	swirl_rad: float,
	r_outer: float,
	r_inner: float,
	y_start: float,
	y_end: float,
	ribbon_width: float,
	tilt_vertical: bool
) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SEGS: int = 20
	for i: int in range(SEGS):
		var u0 := float(i) / float(SEGS)
		var u1 := float(i + 1) / float(SEGS)
		var p0 := _flow_curve_pos(u0, start_angle, swirl_rad, r_outer, r_inner, y_start, y_end)
		var p1 := _flow_curve_pos(u1, start_angle, swirl_rad, r_outer, r_inner, y_start, y_end)
		var tang := (p1 - p0).normalized()
		if tang.is_zero_approx():
			tang = Vector3.FORWARD
		var ref_up := Vector3.UP if not tilt_vertical else Vector3(0.38, 0.92, 0.0).normalized()
		var side := tang.cross(ref_up).normalized()
		if side.is_zero_approx():
			side = Vector3.RIGHT
		# Bề rộng dải uốn lượn tự nhiên: phình ở đoạn vào rồi thuôn nhọn khi hút vào điểm nứt.
		var w0 := ribbon_width * (0.28 + 0.72 * sin(clampf(u0 * 0.92 + 0.08, 0.0, 1.0) * PI)) * 0.5
		var w1 := ribbon_width * (0.28 + 0.72 * sin(clampf(u1 * 0.92 + 0.08, 0.0, 1.0) * PI)) * 0.5
		var a0 := p0 - side * w0
		var b0 := p0 + side * w0
		var a1 := p1 - side * w1
		var b1 := p1 + side * w1
		st.set_uv(Vector2(u0, 0.0)); st.add_vertex(a0)
		st.set_uv(Vector2(u1, 0.0)); st.add_vertex(a1)
		st.set_uv(Vector2(u1, 1.0)); st.add_vertex(b1)
		st.set_uv(Vector2(u0, 0.0)); st.add_vertex(a0)
		st.set_uv(Vector2(u1, 1.0)); st.add_vertex(b1)
		st.set_uv(Vector2(u0, 1.0)); st.add_vertex(b0)
	st.generate_normals()
	return st.commit()


static func _flow_curve_pos(
	u: float,
	start_angle: float,
	swirl_rad: float,
	r_outer: float,
	r_inner: float,
	y_start: float,
	y_end: float
) -> Vector3:
	var ang := start_angle + swirl_rad * pow(u, 0.82)
	var rad := lerpf(r_outer, r_inner, pow(u, 0.92))
	var y := lerpf(y_start, y_end, smoothstep_f(0.0, 1.0, u)) + sin(u * PI) * 0.34
	return Vector3(cos(ang) * rad, y, sin(ang) * rad)


func _resolve_target_floor_pos(fallback: Vector3) -> Vector3:
	if is_instance_valid(_target):
		return Vector3(_target.global_position.x, _floor_y, _target.global_position.z)
	return Vector3(fallback.x, _floor_y, fallback.z)


static func smoothstep_f(e0: float, e1: float, x: float) -> float:
	var t := clampf((x - e0) / maxf(e1 - e0, 0.0001), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)
