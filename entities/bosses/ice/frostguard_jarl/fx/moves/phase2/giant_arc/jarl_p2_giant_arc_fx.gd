class_name JarlP2GiantArcFx
extends Node3D
## Thực thể độc lập trên arena cho đòn Phase 2 — 1H Đại Đao Băng Quét Vòng Cung:
## 1) After-slash 2 tầng stylized (nhịp mở đầu nhẹ 0.2s có micro-freeze 0.05s -> bùng lớn toàn cung ~192°);
## 2) Hitbox melee quét liên tục theo cung tròn (mỗi mục tiêu trúng tối đa 1 lần trong pha chém);
## 3) Khe nứt băng vòng cung khắc trực tiếp dưới lưỡi dao + viền băng vỡ 3D;
## 4) Sóng gai băng 3 biến thể mọc tuần tự từ Trái -> Phải (gây sát thương theo mặt sóng)
##    rồi nứt vỡ & đóng khe tuần tự đúng chiều Trái -> Phải, tự dọn sạch khi xong hoặc khi boss chết.

const SLASH_SHADER := preload("res://entities/bosses/ice/frostguard_jarl/fx/moves/phase2/giant_arc/jarl_p2_stylized_slash.gdshader")
const CURVED_RIFT_SHADER := preload("res://entities/bosses/ice/frostguard_jarl/fx/moves/phase2/giant_arc/jarl_p2_curved_rift.gdshader")
const SEAL_SHADER := preload("res://entities/bosses/ice/frostguard_jarl/fx/moves/phase2/blink/jarl_phase2_blink_seal.gdshader")

const SPIKE_SNAP_TIME: float = 0.09
const SLASH_FADE_TIME: float = 0.30
const AFTERMATH_TAIL_TIME: float = 0.85

enum Stage { IDLE, OPENING, FAST_SWEEP, SPIKE_WAVE, DONE }

var _boss: Enemy
var _fx: JarlIceFx
var _data: FrostguardJarlPhase2Data
var _origin: Vector3 = Vector3.ZERO
var _base_yaw: float = 0.0
var _start_rad: float = deg_to_rad(-96.0)
var _end_rad: float = deg_to_rad(96.0)
var _inner_r: float = 2.0
var _outer_r: float = 8.0
var _rift_mid_r: float = 5.4
var _rift_width: float = 3.2
var _arc_length: float = 18.0

var _stage: Stage = Stage.IDLE
var _wave_elapsed: float = 0.0
var _slash_fade_elapsed: float = 0.0
var _slash_tail_start: float = 0.15
var _slash_fading: bool = false
var _last_reveal_u: float = 0.0
var _next_rim_u: float = 0.03
var _next_tip_spark_u: float = 0.05
var _freeze_glint_spawned: bool = false

# After-slash 2 tầng + đèn lướt theo mũi đao.
var _slash_root: Node3D
var _slash_mat_l1: ShaderMaterial
var _slash_mat_l2: ShaderMaterial
var _blade_light: OmniLight3D

# Khe băng vòng cung + mép băng vỡ 3D + cụm gai băng MultiMesh mọc/tan tuần tự Trái -> Phải.
var _rift_mesh: MeshInstance3D
var _rift_mat: ShaderMaterial
var _rim_container: Node3D
var _rim_records: Array[Dictionary] = []
var _cluster_mms: Array[MultiMeshInstance3D] = []
var _cluster_mat: ShaderMaterial
var _spike_records: Array[Dictionary] = []
var _spikes_built: bool = false
var _next_erupt_fx_u: float = 0.04
var _next_shatter_fx_u: float = 0.04
var _max_erupted_u: float = -1.0
var _min_alive_u: float = 0.0

var _slash_hits: Array[HurtboxComponent] = []
var _spike_hits: Array[HurtboxComponent] = []
var _box := BoxShape3D.new()
var _shape_query := PhysicsShapeQueryParameters3D.new()
var _ray := PhysicsRayQueryParameters3D.new()
var _rng := RandomNumberGenerator.new()


## Vòng xung cổ tự & tia sao 4 cánh lóe dọc lưỡi đại đao ở mỗi trong 3 đợt tăng kích thước.
static func spawn_blade_growth_pulse(
	parent: Node,
	world_pos: Vector3,
	blade_dir: Vector3,
	stage_idx: int,
	fx: JarlIceFx = null
) -> void:
	if not is_instance_valid(parent):
		return
	var pulse := _BladeGrowthPulseFx.new()
	parent.add_child(pulse)
	pulse.global_position = world_pos
	pulse.play(blade_dir, stage_idx)

	var star_sz := 1.45 + float(stage_idx) * 0.65
	var light_e := 3.6 + float(stage_idx) * 1.5
	JarlSlashAftermath.spawn_anticipation_flare(parent, world_pos, star_sz, 0.22)
	JarlSlashAftermath.spawn_flash_light(parent, world_pos, light_e, 7.5 + float(stage_idx) * 2.0, 0.24, Color(0.24, 0.80, 1.0))

	if is_instance_valid(fx):
		var burst_cnt := 8 + stage_idx * 6
		fx.spawn_shatter_burst(world_pos, burst_cnt, 4.2 + float(stage_idx) * 1.2, 0.68 + float(stage_idx) * 0.18)


## Hiệu ứng hút ngược năng lượng vào trong lõi kiếm ngay khi gấu phanh dừng sau pha lướt (báo hiệu chém ngay lập tức!).
static func spawn_blade_condense_fx(
	parent: Node,
	world_mid: Vector3,
	world_tip: Vector3,
	blade_dir: Vector3,
	duration: float
) -> void:
	if not is_instance_valid(parent):
		return
	var fx := _BladeCondenseFx.new()
	parent.add_child(fx)
	fx.global_position = world_mid
	fx.play(world_mid, world_tip, blade_dir, maxf(duration, 0.08))


func begin_arc(boss: Enemy, fx: JarlIceFx, data: FrostguardJarlPhase2Data, center_world: Vector3, forward_dir: Vector3) -> void:
	_boss = boss
	_fx = fx
	_data = data
	_rng.randomize()

	_origin = Vector3(center_world.x, center_world.y, center_world.z)
	var flat_fwd := Vector3(forward_dir.x, 0.0, forward_dir.z).normalized()
	if flat_fwd.is_zero_approx():
		flat_fwd = Vector3.BACK
	_base_yaw = atan2(flat_fwd.x, flat_fwd.z)

	_start_rad = deg_to_rad(_data.arc_start_angle_deg)
	_end_rad = deg_to_rad(_data.arc_end_angle_deg)
	_inner_r = maxf(_data.arc_inner_radius, 0.9)
	_outer_r = maxf(_data.arc_outer_radius, _inner_r + 2.0)
	_rift_width = clampf(_data.arc_rift_width, 1.4, _outer_r - _inner_r + 0.6)
	# Đặt tâm rãnh băng dọc phần lưỡi sắc giữa-ngoài của đại đao (ôm sát quỹ đạo quét của lưỡi).
	_rift_mid_r = lerpf(_inner_r, _outer_r, 0.62)
	_arc_length = maxf(absf(_end_rad - _start_rad) * _rift_mid_r, 4.0)

	global_position = _origin
	rotation = Vector3(0.0, _base_yaw, 0.0)

	_shape_query.shape = _box
	_shape_query.collision_mask = JarlIceFx.LAYER_PLAYER_HURTBOX
	_shape_query.collide_with_areas = true
	_shape_query.collide_with_bodies = false
	_ray.collision_mask = JarlIceFx.LAYER_WORLD
	_ray.collide_with_areas = false
	_ray.collide_with_bodies = true

	_build_slash_and_rift_visuals()
	_stage = Stage.OPENING
	set_physics_process(true)


## Pha vung mở đầu 0.20s (có nhịp micro-freeze 0.05s): hiện dải after-slash mỏng bám sát lưỡi dao đang bắt đầu quét.
func update_opening_swing(u_angle: float, is_frozen: bool, blade_tip_world: Vector3) -> void:
	if _stage == Stage.DONE:
		return
	var u := clampf(u_angle, 0.01, 0.45)
	var tail := maxf(u - 0.22, -0.02)
	if _slash_mat_l1 != null:
		_slash_mat_l1.set_shader_parameter(&"arc_head", u)
		_slash_mat_l1.set_shader_parameter(&"arc_tail", tail)
		_slash_mat_l1.set_shader_parameter(&"fade", 0.90 if is_frozen else 0.72)
		_slash_mat_l1.set_shader_parameter(&"intensity", 1.45 if is_frozen else 1.18)
		_slash_mat_l1.set_shader_parameter(&"freeze_flash", 0.85 if is_frozen else 0.12)
	if _slash_mat_l2 != null:
		_slash_mat_l2.set_shader_parameter(&"arc_head", u)
		_slash_mat_l2.set_shader_parameter(&"arc_tail", maxf(tail - 0.05, -0.04))
		_slash_mat_l2.set_shader_parameter(&"fade", 0.62 if is_frozen else 0.45)
		_slash_mat_l2.set_shader_parameter(&"intensity", 1.25 if is_frozen else 1.05)
		_slash_mat_l2.set_shader_parameter(&"freeze_flash", 0.65 if is_frozen else 0.0)
	if is_instance_valid(_blade_light):
		_blade_light.global_position = blade_tip_world + Vector3.UP * 0.35
		_blade_light.light_energy = 2.6 if is_frozen else 1.6

	if is_frozen and not _freeze_glint_spawned:
		_freeze_glint_spawned = true
		var host := get_parent() if get_parent() != null else self
		JarlSlashAftermath.spawn_anticipation_flare(host, blade_tip_world, 2.35, 0.16)


## Pha quét cực nhanh toàn vòng cung: bung after-slash 2 tầng cỡ lớn, quét hitbox liên tục & khắc khe băng cong dưới lưỡi dao.
func update_fast_sweep(prev_u: float, curr_u: float, blade_tip_world: Vector3) -> void:
	if _stage == Stage.DONE:
		return
	if _stage != Stage.FAST_SWEEP:
		_stage = Stage.FAST_SWEEP
		if _data.arc_slash_screen_shake > 0.005:
			ScreenShake.add_trauma(_data.arc_slash_screen_shake)

	var u0 := clampf(prev_u, 0.0, 1.0)
	var u1 := clampf(curr_u, u0, 1.0)
	var tail := clampf(u1 - 0.78, -0.04, 0.32)
	_slash_tail_start = tail

	if _slash_mat_l1 != null:
		_slash_mat_l1.set_shader_parameter(&"arc_head", u1 + 0.02)
		_slash_mat_l1.set_shader_parameter(&"arc_tail", tail)
		_slash_mat_l1.set_shader_parameter(&"fade", 1.0)
		_slash_mat_l1.set_shader_parameter(&"intensity", 1.55)
		_slash_mat_l1.set_shader_parameter(&"freeze_flash", 0.25 * (1.0 - u1))
	if _slash_mat_l2 != null:
		_slash_mat_l2.set_shader_parameter(&"arc_head", u1)
		_slash_mat_l2.set_shader_parameter(&"arc_tail", maxf(tail - 0.10, -0.08))
		_slash_mat_l2.set_shader_parameter(&"fade", 0.92)
		_slash_mat_l2.set_shader_parameter(&"intensity", 1.35)
		_slash_mat_l2.set_shader_parameter(&"freeze_flash", 0.12)

	if is_instance_valid(_blade_light):
		_blade_light.global_position = blade_tip_world + Vector3.UP * 0.45
		_blade_light.omni_range = 10.5
		_blade_light.light_energy = 3.2

	# Khắc khe băng cong trực tiếp theo đường chém của đại đao.
	_last_reveal_u = maxf(_last_reveal_u, u1)
	if _rift_mat != null:
		_rift_mat.set_shader_parameter(&"reveal_progress", _last_reveal_u * 1.04)

	# Rải mép băng vỡ 3D dọc 2 bờ khe cong & bung dăm băng theo mũi đại đao đang xé gió.
	while _next_rim_u <= _last_reveal_u - 0.02:
		_spawn_curved_rim_pair(_next_rim_u)
		_next_rim_u += 0.065

	while _next_tip_spark_u <= u1:
		var tip_pos := _arc_point_world(_next_tip_spark_u, _outer_r * 0.88, 1.35)
		var tan_dir := _arc_tangent_world(_next_tip_spark_u)
		if is_instance_valid(_fx):
			_fx.spawn_directional_shatter(tip_pos, tan_dir, 5, 7.6, 0.72)
		_next_tip_spark_u += 0.16

	# Quét hitbox melee trên lát cung [u0..u1] (chia bước góc nhỏ tránh lướt hụt Player ở tốc độ chém cực nhanh).
	_sweep_melee_arc_damage(u0, u1)


## Kết thúc cú vung nhanh -> cho after-slash vuốt tan mượt & khởi chạy sóng gai băng mọc/tan tuần tự từ Trái -> Phải.
func finish_sweep_and_start_spike_wave() -> void:
	if _stage == Stage.DONE or _stage == Stage.SPIKE_WAVE:
		return
	_last_reveal_u = 1.0
	if _rift_mat != null:
		_rift_mat.set_shader_parameter(&"reveal_progress", 1.08)
	while _next_rim_u <= 0.98:
		_spawn_curved_rim_pair(_next_rim_u)
		_next_rim_u += 0.065

	_stage = Stage.SPIKE_WAVE
	_wave_elapsed = 0.0
	_slash_fading = true
	_slash_fade_elapsed = 0.0
	_build_curved_spike_clusters()


func force_cancel() -> void:
	if _stage == Stage.DONE:
		return
	_stage = Stage.DONE
	queue_free()


func on_boss_died() -> void:
	force_cancel()


func _physics_process(delta: float) -> void:
	if _stage == Stage.DONE:
		return
	if _slash_fading:
		_step_slash_fade(delta)
	if _stage == Stage.SPIKE_WAVE:
		_step_spike_wave(delta)


func _step_slash_fade(delta: float) -> void:
	_slash_fade_elapsed += delta
	var u := clampf(_slash_fade_elapsed / SLASH_FADE_TIME, 0.0, 1.0)
	var ease_out := 1.0 - pow(1.0 - u, 2.0)
	var tail_now := lerpf(_slash_tail_start, 1.12, ease_out)
	var fade_now := 1.0 - smoothstep_f(0.35, 1.0, u)
	if _slash_mat_l1 != null:
		_slash_mat_l1.set_shader_parameter(&"arc_head", 1.08)
		_slash_mat_l1.set_shader_parameter(&"arc_tail", tail_now)
		_slash_mat_l1.set_shader_parameter(&"fade", fade_now)
	if _slash_mat_l2 != null:
		_slash_mat_l2.set_shader_parameter(&"arc_head", 1.06)
		_slash_mat_l2.set_shader_parameter(&"arc_tail", maxf(tail_now - 0.14, 0.0))
		_slash_mat_l2.set_shader_parameter(&"fade", fade_now * 0.9)
	if is_instance_valid(_blade_light):
		_blade_light.light_energy = lerpf(5.8, 1.8, u)
	if u >= 1.0:
		_slash_fading = false
		if is_instance_valid(_slash_root):
			_slash_root.visible = false


func _step_spike_wave(delta: float) -> void:
	_wave_elapsed += delta
	var delay := maxf(_data.arc_spike_delay, 0.02)
	var erupt_dur := maxf(_data.arc_spike_erupt_wave_duration, 0.12)
	var hold_dur := maxf(_data.arc_spike_hold_duration, 0.18)

	# Tiến độ sóng mọc (0..1.2) và sóng tan vỡ (0..1.3) đều chạy cùng chiều Trái -> Phải!
	var erupt_u := (_wave_elapsed - delay) / erupt_dur
	var shatter_u := (_wave_elapsed - (delay + hold_dur)) / erupt_dur
	if _rift_mat != null:
		_rift_mat.set_shader_parameter(&"erupt_wave", clampf(erupt_u, -0.2, 1.22))
		_rift_mat.set_shader_parameter(&"close_wave", clampf(shatter_u - 0.08, -0.2, 1.32))

	var host := get_parent() if get_parent() != null else self
	var zero_xf := Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0.0, -40.0, 0.0))
	var any_alive_or_pending := false
	var cur_erupt_max := -1.0
	var cur_alive_min := 2.0

	for rec: Dictionary in _spike_records:
		var st: int = int(rec["state"])
		if st == 3:
			continue
		var su: float = float(rec["u"])
		var t_erupt: float = delay + su * erupt_dur
		var t_shatter: float = t_erupt + hold_dur
		var mmi_idx: int = int(rec["mmi_idx"])
		var inst_idx: int = int(rec["inst_idx"])
		var mmi: MultiMeshInstance3D = _cluster_mms[mmi_idx]

		if _wave_elapsed < t_erupt:
			any_alive_or_pending = true
			continue

		if _wave_elapsed >= t_shatter:
			# Vỡ tan đúng nhịp Trái -> Phải!
			rec["state"] = 3
			if is_instance_valid(mmi) and mmi.multimesh != null:
				mmi.multimesh.set_instance_transform(inst_idx, zero_xf)
			continue

		any_alive_or_pending = true
		cur_erupt_max = maxf(cur_erupt_max, su)
		cur_alive_min = minf(cur_alive_min, su)
		var age := _wave_elapsed - t_erupt
		var y_sc := 1.0
		if age < SPIKE_SNAP_TIME:
			var k := clampf(age / SPIKE_SNAP_TIME, 0.0, 1.0)
			y_sc = lerpf(0.04, 1.12, 1.0 - pow(1.0 - k, 3.0))
		elif age < SPIKE_SNAP_TIME + 0.07:
			var k2 := clampf((age - SPIKE_SNAP_TIME) / 0.07, 0.0, 1.0)
			y_sc = lerpf(1.12, 1.0, k2)
		var base_xf: Transform3D = rec["xf"] as Transform3D
		var scaled_basis := Basis(base_xf.basis.x, base_xf.basis.y * y_sc, base_xf.basis.z)
		if is_instance_valid(mmi) and mmi.multimesh != null:
			mmi.multimesh.set_instance_transform(inst_idx, Transform3D(scaled_basis, base_xf.origin))
		rec["state"] = 1

	# Bung hiệu ứng tuyết + sóng chấn động mặt đất bám sát mặt sóng mọc Trái -> Phải.
	while _next_erupt_fx_u <= clampf(erupt_u, 0.0, 1.0):
		var wpos := _arc_point_world(_next_erupt_fx_u, _rift_mid_r, 0.10)
		JarlSlashAftermath.spawn_shockwave_v2(host, wpos, 0.36, _rift_width * 0.78, 0.30, Vector3.UP)
		_spawn_wave_plume(wpos, 12, 1.0)
		if is_instance_valid(_blade_light):
			_blade_light.global_position = wpos + Vector3.UP * 1.4
			_blade_light.light_energy = 4.6
		_next_erupt_fx_u += 0.16

	# Ẩn từng cặp mép băng vỡ & bung mảnh băng vỡ + sao kim cương bám sát mặt sóng tan Trái -> Phải.
	for rim_rec: Dictionary in _rim_records:
		if not bool(rim_rec["hidden"]) and float(rim_rec["u"]) <= shatter_u:
			rim_rec["hidden"] = true
			var rnode := rim_rec["node"] as Node3D
			if is_instance_valid(rnode):
				rnode.visible = false

	while _next_shatter_fx_u <= clampf(shatter_u, 0.0, 1.0):
		var spos := _arc_point_world(_next_shatter_fx_u, _rift_mid_r, 1.05)
		if is_instance_valid(_fx):
			_fx.spawn_shatter_burst(spos, 10, 6.2, 1.05)
		JarlSlashAftermath.spawn_shatter_flourish(host, spos - Vector3.UP * 0.35, 1.15, 0.72)
		_next_shatter_fx_u += 0.15

	# Nháy nứt sáng dần trên cụm gai khi sóng vỡ đang đi qua.
	if _cluster_mat != null:
		var crack_u := clampf(shatter_u + 0.18, 0.0, 1.0)
		_cluster_mat.set_shader_parameter(&"crack_intensity", crack_u * 0.92)
		_cluster_mat.set_shader_parameter(&"glow_boost", 0.55 + crack_u * 1.85)

	# Quét sát thương gai băng CHỈ trong dải góc đã mọc lên và chưa tan vỡ!
	if cur_erupt_max >= 0.0 and cur_alive_min <= cur_erupt_max:
		_max_erupted_u = cur_erupt_max
		_min_alive_u = cur_alive_min
		_sweep_spike_arc_damage(cur_alive_min, cur_erupt_max)

	var total_life := delay + erupt_dur + hold_dur + AFTERMATH_TAIL_TIME
	if is_instance_valid(_blade_light) and shatter_u > 0.1:
		_blade_light.light_energy = lerpf(3.4, 0.0, clampf(shatter_u / 1.15, 0.0, 1.0))

	if not any_alive_or_pending and _wave_elapsed >= total_life:
		_stage = Stage.DONE
		queue_free()


func _build_slash_and_rift_visuals() -> void:
	_slash_root = Node3D.new()
	_slash_root.name = &"GiantArcAfterSlash"
	add_child(_slash_root)

	# Tầng 1: Dải after-slash cách điệu sắc nét ngang tầm chém (1.42m) + bản phụ nghiêng nhẹ tăng khối 3D từ góc camera 38m.
	var mesh_l1 := _build_curved_ribbon_mesh(_inner_r, _outer_r, _start_rad, _end_rad, 1.36, 1.48, 48)
	_slash_mat_l1 = ShaderMaterial.new()
	_slash_mat_l1.shader = SLASH_SHADER
	_slash_mat_l1.set_shader_parameter(&"layer_mode", 0)
	_slash_mat_l1.set_shader_parameter(&"arc_head", 0.0)
	_slash_mat_l1.set_shader_parameter(&"arc_tail", -0.05)
	_slash_mat_l1.set_shader_parameter(&"fade", 0.0)
	_slash_mat_l1.set_shader_parameter(&"intensity", 1.8)
	_slash_mat_l1.set_shader_parameter(&"seed", _rng.randf_range(0.0, 24.0))

	var mi_l1 := MeshInstance3D.new()
	mi_l1.mesh = mesh_l1
	mi_l1.material_override = _slash_mat_l1
	mi_l1.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_slash_root.add_child(mi_l1)

	# Mào cắt nâng nhẹ 0.16m tạo chiều dày lưỡi khí động học khi nhìn từ trên xuống.
	var mesh_l1_crest := _build_curved_ribbon_mesh(_inner_r * 1.10, _outer_r * 0.99, _start_rad, _end_rad, 1.56, 1.48, 44)
	var mi_l1_crest := MeshInstance3D.new()
	mi_l1_crest.mesh = mesh_l1_crest
	mi_l1_crest.material_override = _slash_mat_l1
	mi_l1_crest.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_slash_root.add_child(mi_l1_crest)

	# Tầng 2: Dải trong suốt rộng & bồng hơn đuổi phía sau (đúng phong cách 2-layer transparent trailing ribbon).
	var mesh_l2 := _build_curved_ribbon_mesh(_inner_r * 0.86, _outer_r * 1.07, _start_rad, _end_rad, 1.62, 1.66, 44)
	_slash_mat_l2 = ShaderMaterial.new()
	_slash_mat_l2.shader = SLASH_SHADER
	_slash_mat_l2.set_shader_parameter(&"layer_mode", 1)
	_slash_mat_l2.set_shader_parameter(&"arc_head", 0.0)
	_slash_mat_l2.set_shader_parameter(&"arc_tail", -0.10)
	_slash_mat_l2.set_shader_parameter(&"fade", 0.0)
	_slash_mat_l2.set_shader_parameter(&"intensity", 1.5)
	_slash_mat_l2.set_shader_parameter(&"seed", _rng.randf_range(0.0, 24.0))

	var mi_l2 := MeshInstance3D.new()
	mi_l2.mesh = mesh_l2
	mi_l2.material_override = _slash_mat_l2
	mi_l2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_slash_root.add_child(mi_l2)

	# Khe nứt băng cong trên sàn (UV.x = bề ngang bán kính, UV.y = tiến độ Trái -> Phải).
	var rift_r_in := maxf(_rift_mid_r - _rift_width * 0.62, 0.85)
	var rift_r_out := _rift_mid_r + _rift_width * 0.62
	_rift_mesh = MeshInstance3D.new()
	_rift_mesh.name = &"CurvedGlacialRift"
	_rift_mesh.mesh = _build_curved_ground_rift_mesh(rift_r_in, rift_r_out, _start_rad, _end_rad, 0.048, 48)
	_rift_mat = ShaderMaterial.new()
	_rift_mat.shader = CURVED_RIFT_SHADER
	_rift_mat.set_shader_parameter(&"arc_length", _arc_length)
	_rift_mat.set_shader_parameter(&"reveal_progress", 0.0)
	_rift_mat.set_shader_parameter(&"erupt_wave", -0.2)
	_rift_mat.set_shader_parameter(&"close_wave", -0.2)
	_rift_mat.set_shader_parameter(&"fade", 1.0)
	_rift_mat.set_shader_parameter(&"seed", _rng.randf_range(0.0, 30.0))
	_rift_mesh.material_override = _rift_mat
	_rift_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_rift_mesh)

	_rim_container = Node3D.new()
	_rim_container.name = &"CurvedRiftRims"
	add_child(_rim_container)

	_blade_light = OmniLight3D.new()
	_blade_light.light_color = Color(0.22, 0.80, 1.0)
	_blade_light.omni_range = 10.0
	_blade_light.light_energy = 0.0
	_blade_light.shadow_enabled = false
	add_child(_blade_light)


func _spawn_curved_rim_pair(u: float) -> void:
	var ang := lerpf(_start_rad, _end_rad, clampf(u, 0.0, 1.0))
	var radial_dir := Vector3(sin(ang), 0.0, cos(ang))
	var half_w := _rift_width * 0.48
	for side: float in [-1.0, 1.0]:
		var r := _rift_mid_r + side * (half_w + _rng.randf_range(-0.14, 0.14))
		var local_pos := radial_dir * r
		var mi := MeshInstance3D.new()
		mi.mesh = JarlSlashMeshes.get_rim_shard_mesh()
		mi.material_override = JarlIceFx.get_crystal_material()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var h := _rng.randf_range(0.36, 0.68)
		var w := _rng.randf_range(0.32, 0.54)
		mi.position = local_pos
		mi.rotation = Vector3(_rng.randf_range(-0.22, 0.22), ang + _rng.randf_range(-0.5, 0.5), side * _rng.randf_range(-0.36, -0.14))
		mi.scale = Vector3(w, h, w)
		_rim_container.add_child(mi)
		_rim_records.append({"u": u, "node": mi, "hidden": false})


func _build_curved_spike_clusters() -> void:
	if _spikes_built:
		return
	_spikes_built = true

	var step_m := 0.72
	var steps := clampi(int(_arc_length / step_m), 14, 34)
	var half_w := _rift_width * 0.46
	var buckets: Array[Array] = [[], [], []]
	var meta_buckets: Array[Array] = [[], [], []]
	var zero_xf := Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0.0, -40.0, 0.0))

	for i: int in range(steps):
		var base_u := (float(i) + 0.5) / float(steps)
		var clusters_in_slice := _rng.randi_range(3, 4)
		for c_idx: int in range(clusters_in_slice):
			var lane_t := (float(c_idx) + _rng.randf_range(0.18, 0.82)) / float(clusters_in_slice)
			var r_off := lerpf(-half_w, half_w, lane_t)
			var u := clampf(base_u + _rng.randf_range(-0.018, 0.018), 0.01, 0.99)
			var ang := lerpf(_start_rad, _end_rad, u)
			var r := _rift_mid_r + r_off
			var local_pos := Vector3(sin(ang) * r, 0.0, cos(ang) * r)

			# Gai ở sống giữa khe cao hơn, gai 2 mép hơi nghiêng tỏa ra ngoài tạo khối tinh thể đầy đặn.
			var center_bias := 1.0 - clampf(absf(r_off) / maxf(half_w, 0.1), 0.0, 1.0) * 0.28
			var h := _rng.randf_range(_data.arc_spike_height_min, _data.arc_spike_height_max) * center_bias
			var w := _rng.randf_range(0.74, 1.18)
			var outward_tilt := signf(r_off) * _rng.randf_range(0.08, 0.28)
			var b := Basis(Vector3.UP, ang + _rng.randf_range(-0.85, 0.85))
			b = Basis(Vector3.RIGHT, outward_tilt) * Basis(Vector3.FORWARD, _rng.randf_range(-0.16, 0.16)) * b
			b = b * Basis.from_scale(Vector3(w, h, w))
			var variant := _rng.randi_range(0, 2)
			var xf := Transform3D(b, local_pos)
			buckets[variant].append(xf)
			meta_buckets[variant].append({"u": u, "xf": xf})

	_cluster_mat = JarlIceFx.get_crystal_material().duplicate() as ShaderMaterial
	# Nâng 30% ánh sắc Lam Cobalt & độ sắc tinh thể Phase 2 trên thân gai băng.
	_cluster_mat.set_shader_parameter(&"deep_color", Color(0.025, 0.12, 0.56, 1.0))
	_cluster_mat.set_shader_parameter(&"core_color", Color(0.12, 0.62, 1.0, 1.0))
	_cluster_mat.set_shader_parameter(&"sparkle_strength", 1.15)
	_cluster_mat.set_shader_parameter(&"crack_intensity", 0.0)
	_cluster_mat.set_shader_parameter(&"glow_boost", 0.65)

	var variant_meshes := JarlSlashMeshes.get_cluster_meshes()
	_cluster_mms.clear()
	_spike_records.clear()
	for v_idx: int in range(3):
		var xfs: Array = buckets[v_idx]
		var metas: Array = meta_buckets[v_idx]
		if xfs.is_empty():
			continue
		var mmi_idx := _cluster_mms.size()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = variant_meshes[v_idx]
		mm.instance_count = xfs.size()
		for k: int in range(xfs.size()):
			# Ẩn toàn bộ ban đầu để chỉ bật trồi tuần tự đúng mặt sóng từ Trái -> Phải.
			mm.set_instance_transform(k, zero_xf)
			var m: Dictionary = metas[k] as Dictionary
			_spike_records.append({
				"mmi_idx": mmi_idx,
				"inst_idx": k,
				"u": float(m["u"]),
				"xf": m["xf"] as Transform3D,
				"state": 0,
			})
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = _cluster_mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
		_cluster_mms.append(mmi)


func _sweep_melee_arc_damage(u0: float, u1: float) -> void:
	var world := get_world_3d()
	if world == null:
		return
	var space := world.direct_space_state
	# Quét trọn từ sát tâm ngực gấu (0.20m) ra hết _outer_r — loại bỏ hoàn toàn điểm mù kể cả khi Player đứng ôm sát mặt gấu (dist ~ 1.31m) hoặc gấu bị ép góc tường.
	var hit_inner_r := 0.20
	var mid_r := (hit_inner_r + _outer_r) * 0.5
	var rad_span := maxf(_outer_r - hit_inner_r, 1.4)
	var samples := maxi(int(ceil((u1 - u0) * 18.0)), 2)
	var arc_step_m := maxf(absf(_end_rad - _start_rad) * ((u1 - u0) / float(samples)) * mid_r, 1.35)
	_box.size = Vector3(arc_step_m + 0.80, 2.90, rad_span)

	for s: int in range(samples):
		var su := lerpf(u0, u1, (float(s) + 0.5) / float(samples))
		var ang := lerpf(_start_rad, _end_rad, su)
		var world_yaw := _base_yaw + ang
		var radial := Vector3(sin(world_yaw), 0.0, cos(world_yaw))
		var center := _origin + radial * mid_r + Vector3.UP * 1.38
		_shape_query.transform = Transform3D(Basis(Vector3.UP, world_yaw), center)
		for hit: Dictionary in space.intersect_shape(_shape_query, 6):
			var hb := hit["collider"] as HurtboxComponent
			if hb != null and hb.owner is Player and not hb in _slash_hits:
				_slash_hits.append(hb)
				var src: Node = _boss if is_instance_valid(_boss) else null
				var push_dir := (radial * 0.65 + _arc_tangent_world(su) * 0.35).normalized()
				var info := DamageInfo.new(_data.arc_slash_damage, DamageInfo.Type.ICE, push_dir * _data.arc_slash_knockback, src)
				info.direction = push_dir
				hb.receive_hit(info)


func _sweep_spike_arc_damage(u_min: float, u_max: float) -> void:
	var world := get_world_3d()
	if world == null:
		return
	var space := world.direct_space_state
	var samples := clampi(int(ceil((u_max - u_min) * 12.0)), 1, 14)
	var seg_len := maxf(absf(_end_rad - _start_rad) * ((u_max - u_min) / float(samples)) * _rift_mid_r, 1.1)
	_box.size = Vector3(seg_len + 0.35, _data.arc_spike_height_max, _rift_width)

	for s: int in range(samples):
		var su := lerpf(u_min, u_max, (float(s) + 0.5) / float(samples))
		var ang := lerpf(_start_rad, _end_rad, su)
		var world_yaw := _base_yaw + ang
		var radial := Vector3(sin(world_yaw), 0.0, cos(world_yaw))
		var center := _origin + radial * _rift_mid_r + Vector3.UP * (_data.arc_spike_height_max * 0.45)
		_shape_query.transform = Transform3D(Basis(Vector3.UP, world_yaw), center)
		for hit: Dictionary in space.intersect_shape(_shape_query, 6):
			var hb := hit["collider"] as HurtboxComponent
			if hb != null and hb.owner is Player and not hb in _spike_hits:
				_spike_hits.append(hb)
				var src: Node = _boss if is_instance_valid(_boss) else null
				var info := DamageInfo.new(_data.arc_spike_damage, DamageInfo.Type.ICE, radial * _data.arc_spike_knockback, src)
				info.direction = radial
				hb.receive_hit(info)


func _spawn_wave_plume(world_pos: Vector3, count: int, sc: float) -> void:
	var host := get_parent() if get_parent() != null else self
	var plume := CPUParticles3D.new()
	plume.one_shot = true
	plume.explosiveness = 0.92
	plume.amount = count
	plume.lifetime = 0.52
	var qm := QuadMesh.new()
	qm.size = Vector2(0.82, 0.82)
	plume.mesh = qm
	plume.material_override = JarlIceFx._shatter_mist_mat
	plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plume.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	plume.emission_sphere_radius = 0.95
	plume.direction = Vector3.UP
	plume.spread = 38.0
	plume.initial_velocity_min = 3.2
	plume.initial_velocity_max = 6.8
	plume.gravity = Vector3(0.0, -5.5, 0.0)
	plume.scale_amount_min = 0.55 * sc
	plume.scale_amount_max = 1.45 * sc
	host.add_child(plume)
	plume.global_position = world_pos + Vector3.UP * 0.25
	plume.emitting = true
	plume.finished.connect(plume.queue_free, CONNECT_ONE_SHOT)


func _arc_point_world(u: float, radius: float, y_off: float) -> Vector3:
	var ang := _base_yaw + lerpf(_start_rad, _end_rad, clampf(u, 0.0, 1.0))
	return _origin + Vector3(sin(ang) * radius, y_off, cos(ang) * radius)


func _arc_tangent_world(u: float) -> Vector3:
	var ang := _base_yaw + lerpf(_start_rad, _end_rad, clampf(u, 0.0, 1.0))
	var sign_dir := 1.0 if _end_rad >= _start_rad else -1.0
	return Vector3(cos(ang) * sign_dir, 0.0, -sin(ang) * sign_dir).normalized()


## Dựng mesh dải vòng cung 3D cho After-Slash (UV.x = Trái -> Phải, UV.y = mép trong -> rìa lưỡi cắt ngoài).
static func _build_curved_ribbon_mesh(
	r_in: float,
	r_out: float,
	a_start: float,
	a_end: float,
	y_in: float,
	y_out: float,
	segments: int
) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(segments):
		var u0 := float(i) / float(segments)
		var u1 := float(i + 1) / float(segments)
		var ang0 := lerpf(a_start, a_end, u0)
		var ang1 := lerpf(a_start, a_end, u1)
		# Uốn vòm rất nhẹ giữa cung để tăng cảm giác chém ngang mạnh mẽ từ góc nhìn camera chéo.
		var arch0 := sin(u0 * PI) * 0.14
		var arch1 := sin(u1 * PI) * 0.14
		var in0 := Vector3(sin(ang0) * r_in, y_in + arch0 * 0.5, cos(ang0) * r_in)
		var out0 := Vector3(sin(ang0) * r_out, y_out + arch0, cos(ang0) * r_out)
		var in1 := Vector3(sin(ang1) * r_in, y_in + arch1 * 0.5, cos(ang1) * r_in)
		var out1 := Vector3(sin(ang1) * r_out, y_out + arch1, cos(ang1) * r_out)
		_emit_quad(st, in0, in1, out1, out0, Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 1.0), Vector2(u0, 1.0))
	st.generate_normals()
	return st.commit()


## Dựng mesh dải khe băng cong sát sàn (UV.x = bề ngang khe, UV.y = Trái -> Phải).
static func _build_curved_ground_rift_mesh(
	r_in: float,
	r_out: float,
	a_start: float,
	a_end: float,
	y_height: float,
	segments: int
) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(segments):
		var u0 := float(i) / float(segments)
		var u1 := float(i + 1) / float(segments)
		var ang0 := lerpf(a_start, a_end, u0)
		var ang1 := lerpf(a_start, a_end, u1)
		var in0 := Vector3(sin(ang0) * r_in, y_height, cos(ang0) * r_in)
		var out0 := Vector3(sin(ang0) * r_out, y_height, cos(ang0) * r_out)
		var in1 := Vector3(sin(ang1) * r_in, y_height, cos(ang1) * r_in)
		var out1 := Vector3(sin(ang1) * r_out, y_height, cos(ang1) * r_out)
		_emit_quad(st, in0, out0, out1, in1, Vector2(0.0, u0), Vector2(1.0, u0), Vector2(1.0, u1), Vector2(0.0, u1))
	st.generate_normals()
	return st.commit()


static func _emit_quad(
	st: SurfaceTool,
	p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3,
	uv0: Vector2, uv1: Vector2, uv2: Vector2, uv3: Vector2
) -> void:
	st.set_uv(uv0); st.add_vertex(p0)
	st.set_uv(uv1); st.add_vertex(p1)
	st.set_uv(uv2); st.add_vertex(p2)
	st.set_uv(uv0); st.add_vertex(p0)
	st.set_uv(uv2); st.add_vertex(p2)
	st.set_uv(uv3); st.add_vertex(p3)


static func smoothstep_f(e0: float, e1: float, x: float) -> float:
	var t := clampf((x - e0) / maxf(e1 - e0, 0.0001), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


# ---------- Vòng xung cổ tự băng bung vuông góc thân lưỡi dao ở mỗi đợt tăng kích thước ----------

class _BladeGrowthPulseFx extends Node3D:
	var _mi: MeshInstance3D
	var _mat: ShaderMaterial
	var _elapsed: float = 0.0
	var _dur: float = 0.34
	var _max_r: float = 2.4

	func play(blade_dir: Vector3, stage_idx: int) -> void:
		_dur = 0.30 + float(stage_idx) * 0.05
		_max_r = 1.65 + float(stage_idx) * 0.85
		var axis := blade_dir.normalized()
		if axis.is_zero_approx():
			axis = Vector3.RIGHT
		var up_ref := Vector3.UP if absf(axis.y) < 0.92 else Vector3.FORWARD
		# Xoay mặt phẳng PlaneMesh (pháp tuyến +Y) vuông góc với trục lưỡi dao.
		var right_v := up_ref.cross(axis).normalized()
		var fwd_v := axis.cross(right_v).normalized()
		basis = Basis(right_v, axis, fwd_v)

		_mi = MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(2.0, 2.0)
		_mi.mesh = pm
		_mat = ShaderMaterial.new()
		_mat.shader = JarlP2GiantArcFx.SEAL_SHADER
		_mat.set_shader_parameter(&"mode", 2)
		_mat.set_shader_parameter(&"progress", 0.0)
		_mat.set_shader_parameter(&"fade", 1.0)
		_mat.set_shader_parameter(&"seed", randf_range(0.0, 12.0))
		_mi.material_override = _mat
		_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_mi.scale = Vector3(_max_r, 1.0, _max_r)
		add_child(_mi)

	func _process(delta: float) -> void:
		_elapsed += delta
		var u := clampf(_elapsed / _dur, 0.0, 1.0)
		if _mat != null:
			_mat.set_shader_parameter(&"progress", u)
		if u >= 1.0:
			queue_free()


# ---------- Vòng hút tụ ngược năng lượng & đàn tia sáng co rút vào sống lưỡi kiếm ngay trước cú chém ----------

class _BladeCondenseFx extends Node3D:
	var _ring_a: MeshInstance3D
	var _ring_b: MeshInstance3D
	var _ring_horiz: MeshInstance3D
	var _ring_mat: ShaderMaterial
	var _shards: Array[Dictionary] = []
	var _elapsed: float = 0.0
	var _dur: float = 0.24
	var _world_mid: Vector3 = Vector3.ZERO
	var _world_tip: Vector3 = Vector3.ZERO
	var _flare_fired: bool = false

	func play(world_mid: Vector3, world_tip: Vector3, blade_dir: Vector3, dur: float) -> void:
		_world_mid = world_mid
		_world_tip = world_tip
		_dur = maxf(dur, 0.08)
		var axis := blade_dir.normalized()
		if axis.is_zero_approx():
			axis = Vector3.RIGHT
		var up_ref := Vector3.UP if absf(axis.y) < 0.92 else Vector3.FORWARD
		var right_v := up_ref.cross(axis).normalized()
		var fwd_v := axis.cross(right_v).normalized()
		basis = Basis(right_v, axis, fwd_v)

		var pm := PlaneMesh.new()
		pm.size = Vector2(2.0, 2.0)
		_ring_mat = ShaderMaterial.new()
		_ring_mat.shader = JarlP2GiantArcFx.SEAL_SHADER
		_ring_mat.set_shader_parameter(&"mode", 2)
		_ring_mat.set_shader_parameter(&"progress", 0.92)
		_ring_mat.set_shader_parameter(&"fade", 1.0)
		_ring_mat.set_shader_parameter(&"boost", 1.45)
		_ring_mat.set_shader_parameter(&"seed", randf_range(0.0, 12.0))

		# Hai vòng băng co rút ngược vuông góc lưỡi + 1 vòng ngang song song sàn để góc camera 38m đọc rõ ngay chiều HÚT VÀO LÕI KIẾM!
		_ring_a = MeshInstance3D.new()
		_ring_a.mesh = pm
		_ring_a.material_override = _ring_mat
		_ring_a.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ring_a.scale = Vector3(4.0, 1.0, 4.0)
		add_child(_ring_a)

		_ring_b = MeshInstance3D.new()
		_ring_b.mesh = pm
		_ring_b.material_override = _ring_mat
		_ring_b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ring_b.position = Vector3(0.0, world_mid.distance_to(world_tip) * 0.52, 0.0)
		_ring_b.scale = Vector3(2.8, 1.0, 2.8)
		add_child(_ring_b)

		_ring_horiz = MeshInstance3D.new()
		_ring_horiz.mesh = pm
		_ring_horiz.material_override = _ring_mat
		_ring_horiz.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ring_horiz.rotation = Vector3(PI * 0.5, 0.0, 0.0)
		_ring_horiz.scale = Vector3(4.2, 1.0, 4.2)
		add_child(_ring_horiz)

		# 18 mảnh tia năng lượng băng lao thẳng từ xung quanh hút nhập vào thân lưỡi kiếm.
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		var span_y := world_mid.distance_to(world_tip)
		for i: int in range(18):
			var mi := MeshInstance3D.new()
			mi.mesh = JarlIceFx._splinter_shard_mesh
			mi.material_override = JarlIceFx._shatter_crystal_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var ang := TAU * float(i) / 18.0 + rng.randf_range(-0.18, 0.18)
			var start_r := rng.randf_range(2.6, 4.2)
			var y_off := rng.randf_range(-span_y * 0.55, span_y * 0.85)
			mi.position = Vector3(cos(ang) * start_r, y_off, sin(ang) * start_r)
			mi.scale = Vector3(0.28, 0.78, 0.28)
			add_child(mi)
			_shards.append({
				"mesh": mi,
				"angle": ang,
				"start_r": start_r,
				"y": y_off,
			})

		var host := get_parent() if get_parent() != null else self
		JarlSlashAftermath.spawn_flash_light(host, world_mid, 3.6, 9.0, _dur + 0.08, Color(0.18, 0.82, 1.0))

	func _process(delta: float) -> void:
		_elapsed += delta
		var u := clampf(_elapsed / _dur, 0.0, 1.0)
		var ease_in := u * u
		var r_a := lerpf(4.0, 0.22, ease_in)
		var r_b := lerpf(2.8, 0.16, ease_in)
		var r_h := lerpf(4.2, 0.24, ease_in)
		if is_instance_valid(_ring_a):
			_ring_a.scale = Vector3(r_a, 1.0, r_a)
		if is_instance_valid(_ring_b):
			_ring_b.scale = Vector3(r_b, 1.0, r_b)
		if is_instance_valid(_ring_horiz):
			_ring_horiz.scale = Vector3(r_h, 1.0, r_h)
		if _ring_mat != null:
			_ring_mat.set_shader_parameter(&"progress", lerpf(0.88, 0.15, ease_in))

		for rec: Dictionary in _shards:
			var mi := rec["mesh"] as MeshInstance3D
			if not is_instance_valid(mi):
				continue
			var ang := float(rec["angle"]) + ease_in * 1.6
			var r_now := lerpf(float(rec["start_r"]), 0.06, ease_in)
			var y_now := float(rec["y"])
			mi.position = Vector3(cos(ang) * r_now, y_now, sin(ang) * r_now)
			mi.rotation = Vector3(0.0, -ang, PI * 0.5)
			var sc := lerpf(0.36, 0.04, ease_in)
			mi.scale = Vector3(sc, sc * 2.5, sc)

		if not _flare_fired and u >= 0.72:
			_flare_fired = true
			var host := get_parent() if get_parent() != null else self
			JarlSlashAftermath.spawn_anticipation_flare(host, _world_mid, 2.65, 0.16)
			JarlSlashAftermath.spawn_anticipation_flare(host, _world_tip, 2.15, 0.14)

		if u >= 1.0:
			queue_free()
