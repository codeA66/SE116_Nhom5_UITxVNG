class_name JarlP2DirectXWarning
extends Node3D
## Cảnh báo dòng chảy không gian tự nhiên tại vị trí Player (TRACKING 0.20s -> LOCKED 0.30s)
## rồi BÙNG NỔ CHÉM CHỮ X KHÔNG GIAN CỰC ĐẠI LẬP TỨC (5 tầng hiệu ứng hoành tráng + HitStop + ScreenShake,
## KHÔNG còn sinh vết nứt JarlXRift lơ lửng chờ 3s phóng tường nữa):
## 1) Đôi lưỡi chém chữ X vực vũ trụ cực đại rạch chéo lệch pha 0.045s ("SHING—SHING!") + 2 cánh dựng đứng 3D;
## 2) Vết rạch chữ X vực tối khắc sâu mặt sàn + 12 gai tinh thể băng nhọn trồi dọc 4 cánh chữ X;
## 3) 3 vòng sóng chấn động gai băng không gian (2 ngang sàn + 1 nghiêng camera) & tia sao 4 cánh billboard cực đại;
## 4) Mưa mảnh pha lê băng nổ tỏa 4 hướng cánh chữ X + HitStop ngắn & ScreenShake mạnh;
## 5) Dư âm khép tan mượt bằng Voronoi erosion (0 sát thương).

const SPATIAL_SHADER := preload("res://entities/bosses/ice/frostguard_jarl/fx/moves/phase2/dual_x_rift/jarl_p2_spatial_x_warn.gdshader")
const DETONATE_PEAK_DURATION: float = 0.28
const SECOND_SLASH_DELAY: float = 0.045
const MOTE_COUNT: int = 10

enum Stage { TRACKING, LOCKED, DETONATE_PEAK, AFTERMATH, DONE }

var _boss: Enemy
var _target: Node3D
var _fx: JarlIceFx
var _p1_data: FrostguardJarlPhase1Data
var _p2_data: FrostguardJarlPhase2Data

var _stage: Stage = Stage.DONE
var _elapsed: float = 0.0
var _floor_y: float = 0.0
var _rip_radius: float = 2.85
var _locked_pos: Vector3 = Vector3.ZERO
var _initial_aim_dir: Vector3 = Vector3.BACK
var _glint_fired: bool = false
var _rip_hit_player: bool = false
var _detonated: bool = false
var _second_slash_burst_fired: bool = false
var _spikes_shattered: bool = false

# Tầng cảnh báo dòng chảy không gian tự nhiên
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

# Tầng vụ nổ Chém Chữ X Cực Đại 5 lớp
var _detonate_root: Node3D
var _slash_a_mats: Array[ShaderMaterial] = []
var _slash_b_mats: Array[ShaderMaterial] = []
var _floor_scar_mesh: MeshInstance3D
var _floor_scar_mat: ShaderMaterial
var _spikes_root: Node3D
var _spike_nodes: Array[MeshInstance3D] = []
var _spike_target_scales: Array[Vector3] = []
var _spike_mat: ShaderMaterial
var _shock_outer: MeshInstance3D
var _shock_outer_mat: ShaderMaterial
var _shock_inner: MeshInstance3D
var _shock_inner_mat: ShaderMaterial
var _shock_air: MeshInstance3D
var _shock_air_mat: ShaderMaterial
var _star_root: Node3D
var _star_h: MeshInstance3D
var _star_v: MeshInstance3D
var _star_mat: StandardMaterial3D

var _sphere := SphereShape3D.new()
var _shape_query := PhysicsShapeQueryParameters3D.new()
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	set_physics_process(false)


## Khởi chạy chuỗi cảnh báo dòng chảy không gian tại vị trí Player -> bùng nổ Chém X Cực Đại lập tức (độc lập với FSM boss).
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
	_rng.randomize()
	_floor_y = boss.global_position.y if is_instance_valid(boss) else fallback_pos.y
	_rip_radius = maxf(_p2_data.dual_xrift_rip_radius, 1.2)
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
	_detonated = false
	_second_slash_burst_fired = false
	_spikes_shattered = false
	_stage = Stage.TRACKING
	set_physics_process(true)


func get_stage_name() -> StringName:
	match _stage:
		Stage.TRACKING:
			return &"TRACKING"
		Stage.LOCKED:
			return &"LOCKED"
		Stage.DETONATE_PEAK:
			return &"DETONATE_PEAK"
		Stage.AFTERMATH:
			return &"AFTERMATH"
		_:
			return &"DONE"


func did_rip_hit_player() -> bool:
	return _rip_hit_player


func did_detonate() -> bool:
	return _detonated


## Giữ tương thích chữ ký công khai; bản nổ X trực tiếp không còn sinh JarlXRift lơ lửng nữa.
func get_spawned_rift() -> JarlXRift:
	return null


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
		Stage.DETONATE_PEAK:
			_tick_detonate_peak()
		Stage.AFTERMATH:
			_tick_aftermath()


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

	if _floor_mat != null:
		_floor_mat.set_shader_parameter(&"lock_progress", u)
		_floor_mat.set_shader_parameter(&"fade", 0.95)
		_floor_mat.set_shader_parameter(&"intensity", lerpf(1.28, 1.58, u))
	if _crease_mat != null:
		_crease_mat.set_shader_parameter(&"lock_progress", u)
		_crease_mat.set_shader_parameter(&"progress", lerpf(0.65, 1.08, u))
		_crease_mat.set_shader_parameter(&"fade", 0.98)
		_crease_mat.set_shader_parameter(&"intensity", lerpf(1.26, 1.66, u))
	for fm: ShaderMaterial in _flow_mats:
		fm.set_shader_parameter(&"lock_progress", u)
		fm.set_shader_parameter(&"fade", lerpf(0.88, 0.98, u))
		fm.set_shader_parameter(&"intensity", lerpf(1.28, 1.58, u))

	if is_instance_valid(_flow_root):
		_flow_root.rotation.y += delta * lerpf(1.45, 5.8, ease_u)
		var sc := lerpf(1.06, 0.72, ease_u)
		_flow_root.scale = Vector3(sc, lerpf(1.04, 0.84, ease_u), sc)
	if is_instance_valid(_crease_mark):
		_crease_mark.scale = Vector3.ONE * lerpf(0.96, 1.15, u)
	_update_spatial_motes(delta, u, 1.0)
	if is_instance_valid(_warn_light):
		_warn_light.light_energy = lerpf(2.7, 5.8, u)

	if not _glint_fired and u >= 0.62:
		_glint_fired = true
		var host: Node = get_parent() if get_parent() != null else self
		JarlSlashAftermath.spawn_anticipation_flare(host, _locked_pos + Vector3.UP * 1.48, 2.55, 0.18)

	if u >= 1.0:
		_detonate_x_slash()


## Khoảnh khắc bùng nổ Chém Chữ X Không Gian Cực Đại 5 tầng trực tiếp (phương án 1.A & 2.A)!
func _detonate_x_slash() -> void:
	_detonated = true
	# 1. Ẩn toàn bộ lớp cảnh báo dòng chảy không gian.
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

	# 2. Gây đúng 1 hit nổ sát thương lớn trong bán kính rip_radius (phương án 2.A).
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

	# 3. Dựng tổ hợp 5 tầng vụ nổ Chém Chữ X Cực Đại + HitStop ngắn + ScreenShake mạnh!
	_build_detonation_visuals(rip_r)
	if _p2_data.dual_xrift_detonation_hitstop > 0.005:
		HitStop.stop(_p2_data.dual_xrift_detonation_hitstop)
	if _p2_data.dual_dash_screen_shake > 0.01:
		ScreenShake.add_trauma(minf(_p2_data.dual_dash_screen_shake * 1.30, 0.96))

	# 4. Mưa mảnh pha lê băng nổ tung tâm + 4 luồng văng chéo theo 4 cánh chữ X!
	if is_instance_valid(_fx):
		_fx.spawn_shatter_burst(rip_center, 34, 11.2, 1.32)
		for arm_i: int in range(4):
			var ang := PI * 0.25 + float(arm_i) * PI * 0.5
			var arm_dir := Vector3(cos(ang), 0.0, sin(ang))
			_fx.spawn_directional_shatter(rip_center + arm_dir * (rip_r * 0.25), arm_dir, 8, 10.5, 1.05)

	if is_instance_valid(_warn_light):
		_warn_light.omni_range = rip_r * 4.5
		_warn_light.light_energy = 7.6

	_stage = Stage.DETONATE_PEAK
	_elapsed = 0.0


func _tick_detonate_peak() -> void:
	var u := clampf(_elapsed / DETONATE_PEAK_DURATION, 0.0, 1.0)
	var ease_u := 1.0 - pow(1.0 - u, 2.6)

	# Nhát chém '/' mở toạc tức thì, nhát '\' lệch pha 0.045s tạo cảm giác anime "SHING — SHING!!".
	var rev_a := clampf(_elapsed / 0.075, 0.0, 1.08)
	var rev_b := clampf((_elapsed - SECOND_SLASH_DELAY) / 0.075, 0.0, 1.08)
	for ma: ShaderMaterial in _slash_a_mats:
		ma.set_shader_parameter(&"progress", rev_a)
	for mb: ShaderMaterial in _slash_b_mats:
		mb.set_shader_parameter(&"progress", rev_b)

	if not _second_slash_burst_fired and _elapsed >= SECOND_SLASH_DELAY:
		_second_slash_burst_fired = true
		var host: Node = get_parent() if get_parent() != null else self
		JarlSlashAftermath.spawn_anticipation_flare(host, _locked_pos + Vector3.UP * clampf(_rip_radius * 0.19 + 0.35, 0.90, 2.0), _rip_radius * 1.15, 0.16)

	# Vết rạch chữ X vực tối trên mặt sàn khắc bung tức thì.
	if _floor_scar_mat != null:
		_floor_scar_mat.set_shader_parameter(&"progress", clampf(u * 3.2, 0.0, 1.0))

	# 12 gai tinh thể băng nhọn dọc 4 cánh X bật trồi với overshoot giật mạnh trong 0.09s đầu!
	var sp_u := clampf(_elapsed / 0.09, 0.0, 1.0)
	var overshoot := 1.0 + sin(sp_u * PI) * 0.26 if sp_u < 1.0 else 1.0
	var grow := (1.0 - pow(1.0 - sp_u, 3.0)) * overshoot
	for i: int in range(_spike_nodes.size()):
		var mi := _spike_nodes[i]
		if is_instance_valid(mi):
			var ts := _spike_target_scales[i]
			mi.scale = Vector3(ts.x * clampf(grow, 0.08, 1.2), ts.y * maxf(grow, 0.05), ts.z * clampf(grow, 0.08, 1.2))

	# 3 vòng sóng chấn động không gian nở bung mạnh ra ngoài.
	_update_detonation_shockwaves(ease_u, u)

	# Tia sao 4 cánh billboard cực đại lóe bừng ngay giao điểm X.
	if is_instance_valid(_star_root):
		var pop_s := sin(minf(u * 1.15, 1.0) * PI)
		var sx := lerpf(0.55, 1.38, ease_u)
		var sy := maxf(pop_s * 1.25, 0.22)
		if is_instance_valid(_star_h):
			_star_h.scale = Vector3(sx, sy, 1.0)
		if is_instance_valid(_star_v):
			_star_v.scale = Vector3(sy, sx * 0.92, 1.0)
		if _star_mat != null:
			_star_mat.albedo_color.a = clampf((1.0 - u * u) * 0.98, 0.0, 0.98)

	if is_instance_valid(_warn_light):
		_warn_light.light_energy = lerpf(9.5, 3.8, u)

	if u >= 1.0:
		if is_instance_valid(_star_root):
			_star_root.visible = false
		if is_instance_valid(_shock_outer):
			_shock_outer.visible = false
		if is_instance_valid(_shock_inner):
			_shock_inner.visible = false
		if is_instance_valid(_shock_air):
			_shock_air.visible = false
		_stage = Stage.AFTERMATH
		_elapsed = 0.0


func _tick_aftermath() -> void:
	var dur := maxf(_p2_data.dual_xrift_aftermath_duration, 0.20)
	var u := clampf(_elapsed / dur, 0.0, 1.0)
	var fade_v := 1.0 - smoothstep_f(0.42, 1.0, u)

	# Khép tan mượt đôi lưỡi chém X và rãnh X vực tối bằng Voronoi erosion (0 sát thương).
	for ma: ShaderMaterial in _slash_a_mats:
		ma.set_shader_parameter(&"dissolve", u)
		ma.set_shader_parameter(&"fade", fade_v)
	for mb: ShaderMaterial in _slash_b_mats:
		mb.set_shader_parameter(&"dissolve", u)
		mb.set_shader_parameter(&"fade", fade_v)
	if _floor_scar_mat != null:
		_floor_scar_mat.set_shader_parameter(&"dissolve", smoothstep_f(0.12, 1.0, u))
		_floor_scar_mat.set_shader_parameter(&"fade", 1.0 - smoothstep_f(0.55, 1.0, u))

	# Cụm 12 gai tinh thể băng rạn sáng rồi đồng loạt vỡ tan thành vụn pha lê ở giữa pha dư âm!
	if not _spikes_shattered:
		if _spike_mat != null:
			_spike_mat.set_shader_parameter(&"crack_intensity", clampf(u / 0.42, 0.0, 1.0))
			_spike_mat.set_shader_parameter(&"glow_boost", lerpf(0.8, 3.2, clampf(u / 0.42, 0.0, 1.0)))
		if u >= 0.44:
			_spikes_shattered = true
			if is_instance_valid(_fx):
				_fx.spawn_shatter_burst(_locked_pos + Vector3.UP * 0.9, 20, 7.8, 1.0)
			if is_instance_valid(_spikes_root):
				_spikes_root.visible = false

	if is_instance_valid(_warn_light):
		_warn_light.light_energy = lerpf(3.8, 0.0, u)

	if u >= 1.0:
		_stage = Stage.DONE
		set_physics_process(false)
		queue_free()


func _update_detonation_shockwaves(ease_u: float, linear_u: float) -> void:
	var fade_s := 1.0 - smoothstep_f(0.30, 1.0, linear_u)
	if is_instance_valid(_shock_outer) and _shock_outer_mat != null:
		_shock_outer_mat.set_shader_parameter(&"progress", ease_u)
		_shock_outer_mat.set_shader_parameter(&"fade", fade_s)
		_shock_outer.scale = Vector3.ONE * lerpf(0.55, 1.32, ease_u)
	if is_instance_valid(_shock_inner) and _shock_inner_mat != null:
		var iu := clampf(ease_u * 1.25, 0.0, 1.0)
		_shock_inner_mat.set_shader_parameter(&"progress", iu)
		_shock_inner_mat.set_shader_parameter(&"fade", 1.0 - smoothstep_f(0.20, 0.85, linear_u))
		_shock_inner.scale = Vector3.ONE * lerpf(0.40, 1.18, iu)
	if is_instance_valid(_shock_air) and _shock_air_mat != null:
		_shock_air_mat.set_shader_parameter(&"progress", ease_u)
		_shock_air_mat.set_shader_parameter(&"fade", fade_s * 0.52)
		_shock_air.scale = Vector3.ONE * lerpf(0.55, 1.24, ease_u)


func _build_detonation_visuals(rip_r: float) -> void:
	_detonate_root = Node3D.new()
	_detonate_root.name = &"ColossalXDetonationRoot"
	add_child(_detonate_root)
	_slash_a_mats.clear()
	_slash_b_mats.clear()
	_spike_nodes.clear()
	_spike_target_scales.clear()

	var seed_v := _rng.randf_range(0.0, 24.0)
	var blade_len := rip_r * 2.92
	var blade_w := clampf(rip_r * 0.84, 1.75, 4.2)
	var air_y := clampf(rip_r * 0.19 + 0.35, 0.88, 2.05)

	# --- Tầng 1: Đôi lưỡi chém chữ X vực vũ trụ cực đại khớp trục sàn (nghiêng -84° không bao giờ cắt xuyên sàn) + vách dựng đứng 3D ---
	var air_pivot := Node3D.new()
	air_pivot.position = Vector3(0.0, air_y, 0.0)
	air_pivot.rotation_degrees = Vector3(-84.0, 0.0, 0.0)
	_detonate_root.add_child(air_pivot)

	for arm_idx: int in range(2):
		var rot_z := 45.0 if arm_idx == 0 else -45.0
		var target_list := _slash_a_mats if arm_idx == 0 else _slash_b_mats
		var init_prog := 0.25 if arm_idx == 0 else 0.0

		# Lõi vực vũ trụ + mép plasma trắng-cyan dao cạo
		var core_mat := ShaderMaterial.new()
		core_mat.shader = SPATIAL_SHADER
		core_mat.set_shader_parameter(&"mode", 3)
		core_mat.set_shader_parameter(&"layer_role", 0.0)
		core_mat.set_shader_parameter(&"progress", init_prog)
		core_mat.set_shader_parameter(&"dissolve", 0.0)
		core_mat.set_shader_parameter(&"fade", 1.0)
		core_mat.set_shader_parameter(&"intensity", 1.46)
		core_mat.set_shader_parameter(&"seed", seed_v + float(arm_idx) * 7.3)
		target_list.append(core_mat)

		var qm_core := QuadMesh.new()
		qm_core.size = Vector2(blade_len, blade_w)
		var mi_core := MeshInstance3D.new()
		mi_core.mesh = qm_core
		mi_core.material_override = core_mat
		mi_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi_core.rotation_degrees = Vector3(0.0, 0.0, rot_z)
		air_pivot.add_child(mi_core)

		# Dải sương xé không gian rộng 1.48x + tia rạch mảnh song song
		var veil_mat := ShaderMaterial.new()
		veil_mat.shader = SPATIAL_SHADER
		veil_mat.set_shader_parameter(&"mode", 3)
		veil_mat.set_shader_parameter(&"layer_role", 1.0)
		veil_mat.set_shader_parameter(&"progress", init_prog)
		veil_mat.set_shader_parameter(&"dissolve", 0.0)
		veil_mat.set_shader_parameter(&"fade", 0.88)
		veil_mat.set_shader_parameter(&"intensity", 1.24)
		veil_mat.set_shader_parameter(&"seed", seed_v + float(arm_idx) * 11.1 + 3.0)
		target_list.append(veil_mat)

		var qm_veil := QuadMesh.new()
		qm_veil.size = Vector2(blade_len * 1.10, blade_w * 1.46)
		var mi_veil := MeshInstance3D.new()
		mi_veil.mesh = qm_veil
		mi_veil.material_override = veil_mat
		mi_veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi_veil.rotation_degrees = Vector3(0.0, 0.0, rot_z)
		mi_veil.position = Vector3(0.0, 0.0, -0.08)
		air_pivot.add_child(mi_veil)

		# Vách năng lượng dựng đứng 3D bám chuẩn 2 đường chéo X (mép đáy luôn cao hơn sàn Y >= 0.14m để tuyệt đối không cắt xuyên sàn).
		var vert_h := clampf(rip_r * 0.44, 1.35, 2.55)
		var qm_vert := QuadMesh.new()
		qm_vert.size = Vector2(blade_len * 0.90, vert_h)
		var mi_vert := MeshInstance3D.new()
		mi_vert.mesh = qm_vert
		mi_vert.material_override = core_mat
		mi_vert.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi_vert.position = Vector3(0.0, vert_h * 0.5 + 0.14, 0.0)
		mi_vert.rotation_degrees = Vector3(0.0, 45.0 if arm_idx == 0 else -45.0, 0.0)
		_detonate_root.add_child(mi_vert)

	# --- Tầng 2A: Vết rạch chữ X vực tối khắc sâu trên mặt sàn ---
	_floor_scar_mat = ShaderMaterial.new()
	_floor_scar_mat.shader = SPATIAL_SHADER
	_floor_scar_mat.set_shader_parameter(&"mode", 4)
	_floor_scar_mat.set_shader_parameter(&"progress", 0.35)
	_floor_scar_mat.set_shader_parameter(&"dissolve", 0.0)
	_floor_scar_mat.set_shader_parameter(&"fade", 0.96)
	_floor_scar_mat.set_shader_parameter(&"intensity", 1.34)
	_floor_scar_mat.set_shader_parameter(&"seed", seed_v + 15.6)

	_floor_scar_mesh = MeshInstance3D.new()
	_floor_scar_mesh.name = &"FloorXAbyssScar"
	var scar_pm := PlaneMesh.new()
	scar_pm.size = Vector2(rip_r * 2.75, rip_r * 2.75)
	_floor_scar_mesh.mesh = scar_pm
	_floor_scar_mesh.material_override = _floor_scar_mat
	_floor_scar_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_floor_scar_mesh.position = Vector3(0.0, 0.074, 0.0)
	_detonate_root.add_child(_floor_scar_mesh)

	# --- Tầng 2B: 12 gai tinh thể băng nhọn bung chéo dọc 4 cánh chữ X ---
	_spikes_root = Node3D.new()
	_spikes_root.name = &"XDetonationCrystalSpikes"
	_detonate_root.add_child(_spikes_root)
	_spike_mat = JarlIceFx.get_crystal_material().duplicate() as ShaderMaterial
	_spike_mat.set_shader_parameter(&"crack_intensity", 0.0)
	_spike_mat.set_shader_parameter(&"glow_boost", 0.9)
	var crys_mesh: Mesh = JarlIceFx.get_crystal_mesh()

	for arm_i: int in range(4):
		var arm_ang := PI * 0.25 + float(arm_i) * PI * 0.5
		var arm_dir := Vector3(cos(arm_ang), 0.0, sin(arm_ang))
		var side_dir := Vector3(-arm_dir.z, 0.0, arm_dir.x)
		for tier_i: int in range(3):
			var dist := rip_r * (0.42 + float(tier_i) * 0.30)
			var lateral := side_dir * (_rng.randf_range(-0.36, 0.36) * rip_r * 0.22)
			var h_val := lerpf(2.45, 1.35, float(tier_i) / 2.0) * clampf(rip_r / 3.2, 0.80, 1.55)
			var r_val := lerpf(0.44, 0.28, float(tier_i) / 2.0) * clampf(rip_r / 3.2, 0.85, 1.35)
			var tilt_deg := 22.0 + float(tier_i) * 11.0
			var axis := Vector3(arm_dir.x * sin(deg_to_rad(tilt_deg)), cos(deg_to_rad(tilt_deg)), arm_dir.z * sin(deg_to_rad(tilt_deg))).normalized()
			var up_ref := Vector3.UP if absf(axis.y) < 0.92 else Vector3.FORWARD
			var bx := up_ref.cross(axis).normalized()
			var bz := axis.cross(bx).normalized()

			var mi := MeshInstance3D.new()
			mi.mesh = crys_mesh
			mi.material_override = _spike_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.position = arm_dir * dist + lateral
			mi.basis = Basis(bx, axis, bz)
			mi.scale = Vector3(r_val * 0.1, 0.05, r_val * 0.1)
			_spikes_root.add_child(mi)
			_spike_nodes.append(mi)
			_spike_target_scales.append(Vector3(r_val, h_val, r_val))

	# --- Tầng 3: 3 vòng sóng chấn động không gian sắc nét (2 ngang sàn + 1 nổi đồng phẳng trên không) & tia sao 4 cánh billboard ---
	_shock_outer_mat = _make_shock_mat(seed_v + 2.1, 1.18)
	_shock_outer = MeshInstance3D.new()
	var pm_out := PlaneMesh.new()
	pm_out.size = Vector2(rip_r * 3.55, rip_r * 3.55)
	_shock_outer.mesh = pm_out
	_shock_outer.material_override = _shock_outer_mat
	_shock_outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shock_outer.position = Vector3(0.0, 0.11, 0.0)
	_detonate_root.add_child(_shock_outer)

	_shock_inner_mat = _make_shock_mat(seed_v + 9.4, 1.14)
	_shock_inner = MeshInstance3D.new()
	var pm_in := PlaneMesh.new()
	pm_in.size = Vector2(rip_r * 2.35, rip_r * 2.35)
	_shock_inner.mesh = pm_in
	_shock_inner.material_override = _shock_inner_mat
	_shock_inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shock_inner.position = Vector3(0.0, 0.15, 0.0)
	_detonate_root.add_child(_shock_inner)

	_shock_air_mat = _make_shock_mat(seed_v + 18.2, 1.06)
	_shock_air = MeshInstance3D.new()
	var qm_air := QuadMesh.new()
	qm_air.size = Vector2(rip_r * 3.05, rip_r * 3.05)
	_shock_air.mesh = qm_air
	_shock_air.material_override = _shock_air_mat
	_shock_air.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shock_air.position = Vector3(0.0, maxf(air_y - 0.12, 0.65), 0.0)
	_shock_air.rotation_degrees = Vector3(-84.0, 0.0, 0.0)
	_detonate_root.add_child(_shock_air)

	# Tia sao 4 cánh chữ thập cực đại billboard mảnh sắc nét (CULL_DISABLED, không che lấp lưỡi X vực tối!).
	_star_root = Node3D.new()
	_star_root.position = Vector3(0.0, air_y + 0.15, 0.0)
	_detonate_root.add_child(_star_root)
	_star_mat = StandardMaterial3D.new()
	_star_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_star_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_star_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_star_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_star_mat.billboard_keep_scale = true
	_star_mat.no_depth_test = true
	_star_mat.albedo_color = Color(0.95, 0.995, 1.0, 0.96)
	_star_mat.emission_enabled = true
	_star_mat.emission = Color(0.55, 0.92, 1.0)
	_star_mat.emission_energy_multiplier = 2.8

	var star_span := rip_r * 2.25
	_star_h = MeshInstance3D.new()
	_star_h.mesh = _build_diamond_mesh(star_span, star_span * 0.075)
	_star_h.material_override = _star_mat
	_star_h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_star_root.add_child(_star_h)

	_star_v = MeshInstance3D.new()
	_star_v.mesh = _build_diamond_mesh(star_span * 0.070, star_span * 0.78)
	_star_v.material_override = _star_mat
	_star_v.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_star_root.add_child(_star_v)


func _make_shock_mat(seed_v: float, intensity_v: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SPATIAL_SHADER
	m.set_shader_parameter(&"mode", 5)
	m.set_shader_parameter(&"progress", 0.0)
	m.set_shader_parameter(&"fade", 1.0)
	m.set_shader_parameter(&"intensity", intensity_v)
	m.set_shader_parameter(&"seed", seed_v)
	return m


func _build_spatial_warning_visuals() -> void:
	var rip_r := _rip_radius
	var seed_base := _rng.randf_range(0.0, 24.0)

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

	# Tầng 2: 6 dải dòng chảy không gian 3D xoắn tụ vào tâm vị trí Player.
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

	# Tầng 3: 2 khe rạn chiều không gian chữ X hữu cơ trên không nghiêng về camera 38m.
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
	_crease_mark.position = Vector3(0.0, clampf(rip_r * 0.18 + 0.35, 0.85, 1.95), 0.0)
	_crease_mark.rotation_degrees = Vector3(-82.0, 0.0, 0.0)
	add_child(_crease_mark)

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
		_mote_angles[i] = float(i) * (TAU / float(MOTE_COUNT)) + _rng.randf_range(-0.2, 0.2)
		_mote_phases[i] = float(i) / float(MOTE_COUNT)
		_mote_heights[i] = _rng.randf_range(0.35, 2.55)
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


static func _build_diamond_mesh(width: float, height: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := width * 0.5
	var hh := height * 0.5
	var left := Vector3(-hw, 0.0, 0.0)
	var right := Vector3(hw, 0.0, 0.0)
	var top := Vector3(0.0, hh, 0.0)
	var bot := Vector3(0.0, -hh, 0.0)
	st.add_vertex(left); st.add_vertex(right); st.add_vertex(top)
	st.add_vertex(left); st.add_vertex(bot); st.add_vertex(right)
	st.generate_normals()
	return st.commit()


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
