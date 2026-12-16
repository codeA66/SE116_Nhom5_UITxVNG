class_name JarlXRift
extends Node3D
## Vết nứt không gian băng hình chữ X hoạt động hoàn toàn độc lập sau khi Frostguard Jarl rạch mở bằng song dao:
## 1) Mở cổng & chờ kích hoạt (mặc định 0.2s) không bám theo boss;
## 2) Lơ lửng quay mặt theo Player và bắn tia băng liên tục suốt 5.0s (2 chế độ chỉnh trong .tres: liên thanh từng tia / loạt quạt nhiều tia);
## 3) Dừng bắn -> xoay tròn 360 độ về mặt visual cùng vòng ấn rune -> lùi nhẹ về sau khóa hướng Player lấy đà;
## 4) Lao thẳng tốc độ cao gây sát thương đường bay -> đập tường tạo vụ nổ băng lớn gây sát thương AOE & vỡ tinh thể.

enum Stage {
	IDLE,
	OPEN_DELAY,
	BARRAGE,
	SPIN_WINDUP,
	PULLBACK,
	DASH,
	WALL_AFTERMATH,
}

const ORBIT_TEETH_PER_ARM: int = 3
const WALL_SPIKE_COUNT: int = 10
const WALL_AFTERMATH_HOLD: float = 0.62
const WALL_AFTERMATH_FADE: float = 0.58
const P2_SEAL_SHADER := preload("res://entities/bosses/ice/frostguard_jarl/fx/moves/phase2/blink/jarl_phase2_blink_seal.gdshader")

var _boss: Enemy
var _target: Node3D
var _fx: JarlIceFx
var _data: FrostguardJarlPhase1Data
var _stage: Stage = Stage.IDLE
var _elapsed: float = 0.0
var _total_time: float = 0.0
var _fire_timer: float = 0.0
var _fire_pulse: float = 0.0
var _shots_fired: int = 0

var _rift_origin: Vector3 = Vector3.ZERO
var _rift_pos: Vector3 = Vector3.ZERO
var _floor_y: float = 0.0
var _facing_dir: Vector3 = Vector3.BACK
var _pullback_start: Vector3 = Vector3.ZERO
var _pullback_end: Vector3 = Vector3.ZERO
var _dash_dir: Vector3 = Vector3.BACK
var _dash_traveled: float = 0.0
var _dash_hit_player: bool = false
var _exploded_at_wall: bool = false
var _aoe_hit_player: bool = false
var _seed: float = 0.0
var _rift_scale: float = 1.95
var _is_phase2_giant: bool = false
var _suppress_barrage: bool = false
var _hover_duration_override: float = -1.0
var _dash_speed_override: float = -1.0
var _dash_hit_radius_override: float = -1.0
var _dash_damage_override: int = -1
var _explosion_radius_override: float = -1.0
var _explosion_damage_override: int = -1

var _body_root: Node3D
var _spin_pivot: Node3D
var _front_plane: MeshInstance3D
var _front_mat: ShaderMaterial
var _slash_flash_mesh: MeshInstance3D
var _slash_flash_mat: ShaderMaterial
var _rune_ring_root: Node3D
var _rune_ring_mat: ShaderMaterial
var _mini_halo_root: Node3D
var _mini_halo_mat: ShaderMaterial
var _dash_cone: MeshInstance3D
var _dash_cone_mat: ShaderMaterial
var _ground_glow: MeshInstance3D
var _ground_glow_mat: ShaderMaterial
var _core_light: OmniLight3D
var _ambient_sparkles: CPUParticles3D
var _orbit_teeth: Array[Dictionary] = []

var _wall_root: Node3D
var _wall_splash_mat: ShaderMaterial
var _wall_spikes: Array[Dictionary] = []
var _wall_spikes_shattered: bool = false

# Tái dùng truy vấn vật lý tránh cấp phát mỗi khung trong vòng lặp _physics_process.
var _ray := PhysicsRayQueryParameters3D.new()
var _sphere := SphereShape3D.new()
var _shape_query := PhysicsShapeQueryParameters3D.new()


func _ready() -> void:
	set_physics_process(false)


## Khởi tạo và mở vết nứt chữ X độc lập tại vị trí world_pos hướng theo initial_dir.
func launch(
	boss: Enemy,
	fx: JarlIceFx,
	data: FrostguardJarlPhase1Data,
	world_pos: Vector3,
	initial_dir: Vector3
) -> void:
	_boss = boss
	_target = boss.target if (is_instance_valid(boss) and is_instance_valid(boss.target)) else null
	_fx = fx
	_data = data if data != null else FrostguardJarlPhase1Data.new()
	_seed = randf_range(0.0, 40.0)
	_is_phase2_giant = false
	_suppress_barrage = false
	_hover_duration_override = -1.0
	_dash_speed_override = -1.0
	_dash_hit_radius_override = -1.0
	_dash_damage_override = -1
	_explosion_radius_override = -1.0
	_explosion_damage_override = -1
	_rift_scale = clampf(_data.xr_rift_scale, 0.65, 4.5)
	_start_common(boss, world_pos, initial_dir)


## Khởi chạy biến thể X-Rift Cực Đại Phase 2: kích thước lớn (tới 8.0x), KHÔNG bắn projectile,
## mang vòng hào quang cổ tự mini xoay khóa theo Player suốt 3.0s rồi xoay 360 độ -> lùi đà -> phóng nổ tường AOE cực lớn.
func launch_phase2_giant(
	boss: Enemy,
	fx: JarlIceFx,
	p1_data: FrostguardJarlPhase1Data,
	p2_data: FrostguardJarlPhase2Data,
	world_pos: Vector3,
	initial_dir: Vector3
) -> void:
	_boss = boss
	_target = boss.target if (is_instance_valid(boss) and is_instance_valid(boss.target)) else null
	_fx = fx
	_data = p1_data if p1_data != null else FrostguardJarlPhase1Data.new()
	var d2 := p2_data if p2_data != null else FrostguardJarlPhase2Data.new()
	_seed = randf_range(0.0, 40.0)
	_is_phase2_giant = true
	_suppress_barrage = true
	_rift_scale = clampf(d2.dual_xrift_scale, 1.2, 8.0)
	_hover_duration_override = maxf(d2.dual_xrift_hover_duration, 0.25)
	_dash_speed_override = maxf(d2.dual_xrift_dash_speed, 8.0)
	_dash_hit_radius_override = maxf(d2.dual_xrift_dash_hit_radius, 0.8)
	_dash_damage_override = maxi(d2.dual_xrift_dash_damage, 1)
	_explosion_radius_override = maxf(d2.dual_xrift_explosion_radius, 1.8)
	_explosion_damage_override = maxi(d2.dual_xrift_explosion_damage, 1)
	_start_common(boss, world_pos, initial_dir)


func _start_common(boss: Enemy, world_pos: Vector3, initial_dir: Vector3) -> void:
	var flat_dir := Vector3(initial_dir.x, 0.0, initial_dir.z)
	_facing_dir = flat_dir.normalized() if flat_dir.length_squared() > 0.001 else Vector3.BACK
	_dash_dir = _facing_dir

	_ray.collision_mask = JarlIceFx.LAYER_WORLD
	_ray.collide_with_areas = false
	_ray.collide_with_bodies = true
	_shape_query.shape = _sphere
	_shape_query.collision_mask = JarlIceFx.LAYER_PLAYER_HURTBOX
	_shape_query.collide_with_areas = true
	_shape_query.collide_with_bodies = false

	# Kẹp vị trí mở vết nứt cách tường an toàn để cả X-Rift cực đại Phase 2 không lún nửa cánh vào vách đấu trường.
	_floor_y = boss.global_position.y if is_instance_valid(boss) else 0.0
	var safe_pos := _clamp_spawn_from_wall(boss, world_pos)
	_rift_origin = safe_pos
	_rift_pos = safe_pos

	_build_rift_visuals()
	_sync_transforms(0.0)

	# Chớp xé không gian + tỏa mảnh băng lúc vừa rạch mở vết nứt.
	if is_instance_valid(_fx):
		var burst_cnt := 24 if _is_phase2_giant else 14
		_fx.spawn_shatter_burst(_rift_pos, burst_cnt, 8.6 if _is_phase2_giant else 7.2, 1.15 if _is_phase2_giant else 0.92)
		var host: Node = get_parent() if get_parent() != null else self
		JarlSlashAftermath.spawn_flash_light(host, _rift_pos, 5.8 if _is_phase2_giant else 6.2, _rift_scale * 4.5, 0.26)
		JarlSlashAftermath.spawn_shockwave_v2(host, _rift_pos, 0.45, _rift_scale * 1.85, 0.34, _facing_dir)

	_elapsed = 0.0
	_total_time = 0.0
	_fire_timer = 0.0
	_fire_pulse = 0.85
	_shots_fired = 0
	_dash_traveled = 0.0
	_dash_hit_player = false
	_exploded_at_wall = false
	_aoe_hit_player = false
	_wall_spikes_shattered = false
	_stage = Stage.OPEN_DELAY
	set_physics_process(true)


func get_stage_name() -> StringName:
	match _stage:
		Stage.OPEN_DELAY:
			return &"OPEN_DELAY"
		Stage.BARRAGE:
			return &"BARRAGE"
		Stage.SPIN_WINDUP:
			return &"SPIN_WINDUP"
		Stage.PULLBACK:
			return &"PULLBACK"
		Stage.DASH:
			return &"DASH"
		Stage.WALL_AFTERMATH:
			return &"WALL_AFTERMATH"
		_:
			return &"IDLE"


func get_fired_shots_count() -> int:
	return _shots_fired


func get_fire_mode() -> int:
	return int(_data.xr_fire_mode) if _data != null else 0


func did_hit_player_on_dash() -> bool:
	return _dash_hit_player


func did_explode_at_wall() -> bool:
	return _exploded_at_wall


func did_aoe_hit_player() -> bool:
	return _aoe_hit_player


## Boss chết giữa chừng lập tức vỡ tan & hủy vết nứt để không tiếp tục bắn hoặc nổ gây sát thương oan.
func on_boss_died() -> void:
	if _stage == Stage.WALL_AFTERMATH:
		return
	if is_instance_valid(_fx) and _stage != Stage.IDLE:
		_fx.spawn_shatter_burst(_rift_pos, 16, 7.5, 1.05)
	force_cancel()


func force_cancel() -> void:
	_stage = Stage.IDLE
	set_physics_process(false)
	queue_free()


func _physics_process(delta: float) -> void:
	if _stage == Stage.IDLE:
		set_physics_process(false)
		return
	_elapsed += delta
	_total_time += delta
	_fire_pulse = maxf(_fire_pulse - delta * 4.4, 0.0)

	match _stage:
		Stage.OPEN_DELAY:
			_step_open_delay(delta)
		Stage.BARRAGE:
			_step_barrage(delta)
		Stage.SPIN_WINDUP:
			_step_spin_windup(delta)
		Stage.PULLBACK:
			_step_pullback(delta)
		Stage.DASH:
			_step_dash(delta)
		Stage.WALL_AFTERMATH:
			_step_wall_aftermath(delta)


func _step_open_delay(delta: float) -> void:
	var delay := maxf(_data.xr_activation_delay, 0.02)
	var u := clampf(_elapsed / delay, 0.0, 1.0)
	var open_e := 1.0 - pow(1.0 - u, 3.0)
	_set_portal_params(open_e, _fire_pulse, 0.0, 1.0)
	if is_instance_valid(_slash_flash_mat):
		_slash_flash_mat.set_shader_parameter(&"fade", 1.0 - smoothstep(0.15, 1.0, u))
		_slash_flash_mesh.scale = Vector3.ONE * (_rift_scale * lerpf(0.75, 1.55, open_e))
	_track_player_facing(delta, 5.5)
	_update_orbit_teeth(delta, 1.0, 0.0)
	_sync_transforms(0.0)

	if u >= 1.0:
		if is_instance_valid(_slash_flash_mesh):
			_slash_flash_mesh.visible = false
		_set_portal_params(1.0, 0.4, 0.0, 1.0)
		_elapsed = 0.0
		# Đặt _fire_timer = 0 để bắn phát đầu tiên ngay khoảnh khắc vết nứt kích hoạt xong 0.2s.
		_fire_timer = 0.0
		_stage = Stage.BARRAGE


func _step_barrage(delta: float) -> void:
	var dur := _hover_duration_override if _hover_duration_override > 0.0 else maxf(_data.xr_barrage_duration, 0.05)
	_track_player_facing(delta, 5.4 if _is_phase2_giant else 4.8)

	# Nhấp nhô lơ lửng tự nhiên + mặt cổng thở nhẹ tạo cảm giác vết nứt đang sống & khóa mục tiêu.
	var bob_y := sin(_total_time * 3.1) * (0.20 if _is_phase2_giant else 0.16)
	_rift_pos = _rift_origin + Vector3.UP * bob_y
	var lock_u := clampf(_elapsed / dur, 0.0, 1.0)
	var breathe := 1.0 + sin(_total_time * (4.8 + lock_u * 3.2)) * 0.038 + _fire_pulse * 0.07
	if is_instance_valid(_spin_pivot):
		_spin_pivot.scale = Vector3.ONE * breathe

	if _suppress_barrage:
		# Phase 2 X-Rift Cực Đại: KHÔNG bắn projectile — tích tụ áp suất lạnh & xoay vòng hào quang cổ tự mini khóa mục tiêu!
		_set_portal_params(1.0, 0.08 + 0.14 * sin(_total_time * 6.0) * 0.5, lock_u * 0.42, 1.0)
		if is_instance_valid(_core_light):
			_core_light.light_energy = lerpf(2.6, 5.2, lock_u)
		if is_instance_valid(_mini_halo_root):
			_mini_halo_root.visible = true
			_mini_halo_root.rotation.z += delta * lerpf(1.2, 4.4, lock_u)
			if is_instance_valid(_mini_halo_mat):
				_mini_halo_mat.set_shader_parameter(&"progress", 0.52 + lock_u * 0.42)
				_mini_halo_mat.set_shader_parameter(&"fade", 0.92)
		_update_orbit_teeth(delta, 1.25 + lock_u * 1.45, lock_u * 0.45)
		_sync_transforms(0.0)
	else:
		_set_portal_params(1.0, _fire_pulse, 0.0, 1.0)
		if is_instance_valid(_core_light):
			_core_light.light_energy = 2.8 + _fire_pulse * 3.6
		_update_orbit_teeth(delta, 1.0 + _fire_pulse * 0.45, 0.0)
		_sync_transforms(0.0)

		_fire_timer -= delta
		if _fire_timer <= 0.0 and _elapsed < dur:
			_fire_ice_barrage_step()
			if _data.xr_fire_mode == FrostguardJarlPhase1Data.XRiftFireMode.BURST_VOLLEY:
				_fire_timer = maxf(_data.xr_volley_interval, 0.10)
			else:
				_fire_timer = maxf(_data.xr_stream_interval, 0.06)

	if _elapsed >= dur:
		_begin_spin_windup()


func _begin_spin_windup() -> void:
	_stage = Stage.SPIN_WINDUP
	_elapsed = 0.0
	if is_instance_valid(_rune_ring_root):
		_rune_ring_root.visible = true
		_rune_ring_root.scale = Vector3.ONE * 0.25
	if is_instance_valid(_spin_pivot):
		_spin_pivot.scale = Vector3.ONE
	var host: Node = get_parent() if get_parent() != null else self
	JarlSlashAftermath.spawn_anticipation_flare(host, _rift_pos, _rift_scale * 1.35, maxf(_data.xr_spin_duration, 0.25))


func _step_spin_windup(delta: float) -> void:
	var dur := maxf(_data.xr_spin_duration, 0.08)
	var u := clampf(_elapsed / dur, 0.0, 1.0)
	# Xoay tròn đúng 1 vòng 360 độ (TAU rad) quanh trục Z mặt cổng theo đường cong gia tốc mượt.
	var spin_e := _ease_in_out_cubic(u)
	var roll_rad := spin_e * TAU
	_track_player_facing(delta, 7.2)

	var charge := smoothstep(0.0, 1.0, u)
	_set_portal_params(1.0, 0.0, charge * 0.78, 1.0)
	if is_instance_valid(_rune_ring_root):
		var rs := lerpf(0.35, _rift_scale * 1.48, 1.0 - pow(1.0 - u, 2.4))
		_rune_ring_root.scale = Vector3.ONE * rs
		_rune_ring_root.rotation.y += delta * 6.5
		if is_instance_valid(_rune_ring_mat):
			_rune_ring_mat.set_shader_parameter(&"charge_level", charge)
			_rune_ring_mat.set_shader_parameter(&"fade", smoothstep(0.0, 0.18, u))
	if is_instance_valid(_core_light):
		_core_light.light_energy = lerpf(2.8, 6.8, charge)
	_update_orbit_teeth(delta, 1.8 + charge * 2.8, charge)
	_sync_transforms(roll_rad)

	if u >= 1.0:
		_begin_pullback()


func _begin_pullback() -> void:
	_stage = Stage.PULLBACK
	_elapsed = 0.0
	_dash_dir = _compute_player_flat_dir()
	_facing_dir = _dash_dir

	# Giữ mục tiêu cao ngang thân Player khi lao để vừa va chạm chuẩn Foxy vừa đâm thẳng vào tường sân.
	var rel_h := maxf(_rift_origin.y - _floor_y, 0.8)
	var dash_y := _floor_y + (clampf(rel_h * 0.72, 1.35, 2.35) if _is_phase2_giant else clampf(rel_h * 0.65, 1.05, 1.85))
	_pullback_start = _rift_pos
	var pull_dist := maxf(_data.xr_pullback_distance, 0.0)
	var desired_back := Vector3(_rift_pos.x, dash_y, _rift_pos.z) - _dash_dir * pull_dist

	# Kiểm tra tường phía sau để vết nứt lùi lấy đà không bao giờ bị đẩy lọt vào trong tường.
	if pull_dist > 0.05 and get_world_3d() != null:
		var space := get_world_3d().direct_space_state
		_ray.from = _rift_pos
		_ray.to = desired_back - _dash_dir * 0.65
		var hit := space.intersect_ray(_ray)
		if not hit.is_empty():
			var hit_p: Vector3 = hit["position"]
			desired_back = hit_p + _dash_dir * 0.85
			desired_back.y = dash_y
	_pullback_end = desired_back


func _step_pullback(delta: float) -> void:
	var dur := maxf(_data.xr_pullback_duration, 0.04)
	var u := clampf(_elapsed / dur, 0.0, 1.0)
	# Cho phép bám nhẹ hướng Player ở 45% đầu pha lùi rồi khóa cứng đường lao ở 55% cuối cho Player có cửa né.
	if u < 0.45:
		_track_player_facing(delta, 6.5)
		_dash_dir = _facing_dir

	var pull_e := 1.0 - pow(1.0 - u, 2.5)
	_rift_pos = _pullback_start.lerp(_pullback_end, pull_e)
	# Nén nhẹ dọc hướng bay tạo cảm giác dây cung kéo căng sắp bung phóng.
	if is_instance_valid(_spin_pivot):
		_spin_pivot.scale = Vector3(lerpf(1.0, 1.14, pull_e), lerpf(1.0, 1.12, pull_e), lerpf(1.0, 0.82, pull_e))
	if is_instance_valid(_rune_ring_root):
		_rune_ring_root.rotation.y += delta * 9.5
		if is_instance_valid(_rune_ring_mat):
			_rune_ring_mat.set_shader_parameter(&"charge_level", 1.0)
			_rune_ring_mat.set_shader_parameter(&"fade", 1.0 - smoothstep(0.68, 1.0, u))
	_set_portal_params(1.0, 0.25 * u, lerpf(0.78, 1.0, u), 1.0)
	if is_instance_valid(_core_light):
		_core_light.light_energy = lerpf(6.8, 9.2, u)
	_update_orbit_teeth(delta, 4.6, 1.0)
	_sync_transforms(0.0)

	if u >= 1.0:
		_begin_dash()


func _begin_dash() -> void:
	_stage = Stage.DASH
	_elapsed = 0.0
	_dash_traveled = 0.0
	_dash_dir = _facing_dir.normalized() if _facing_dir.length_squared() > 0.001 else Vector3.BACK
	if is_instance_valid(_rune_ring_root):
		_rune_ring_root.visible = false
	if is_instance_valid(_mini_halo_root):
		_mini_halo_root.visible = false
	if is_instance_valid(_dash_cone):
		_dash_cone.visible = true
	if is_instance_valid(_spin_pivot):
		_spin_pivot.scale = Vector3(0.92, 0.92, 1.35)
	var host: Node = get_parent() if get_parent() != null else self
	JarlSlashAftermath.spawn_shockwave_v2(host, _rift_pos, 0.4, _rift_scale * 2.2, 0.28, _dash_dir)
	JarlSlashAftermath.spawn_flash_light(host, _rift_pos, 7.5, 13.0, 0.24)
	if is_instance_valid(_fx):
		_fx.spawn_directional_shatter(_rift_pos, -_dash_dir, 14, 9.5, 0.95)


func _step_dash(delta: float) -> void:
	var speed := _dash_speed_override if _dash_speed_override > 0.0 else maxf(_data.xr_dash_speed, 4.0)
	var max_dist := maxf(_data.xr_dash_max_distance, 4.0)
	var step := speed * delta
	var next_pos := _rift_pos + _dash_dir * step

	var space := get_world_3d().direct_space_state
	_ray.from = _rift_pos
	_ray.to = next_pos + _dash_dir * 0.45
	var wall_hit := space.intersect_ray(_ray)
	var end_pos: Vector3 = wall_hit["position"] if not wall_hit.is_empty() else next_pos
	var wall_normal: Vector3 = wall_hit["normal"] if not wall_hit.is_empty() else -_dash_dir

	# Quét va chạm Player dọc đoạn lao tốc độ cao (chống tunneling) và chỉ gây sát thương đường bay đúng 1 lần.
	if not _dash_hit_player:
		var hit_r := _dash_hit_radius_override if _dash_hit_radius_override > 0.0 else maxf(_data.xr_dash_hit_radius, 0.4)
		var dash_dmg := _dash_damage_override if _dash_damage_override > 0 else _data.xr_dash_damage
		_sphere.radius = hit_r
		var seg_len := _rift_pos.distance_to(end_pos)
		var samples := clampi(int(ceilf(seg_len / maxf(hit_r * 0.9, 0.45))), 1, 8)
		for i: int in range(samples):
			var frac := float(i + 1) / float(samples)
			var sample_p := _rift_pos.lerp(end_pos, frac)
			_shape_query.transform = Transform3D(Basis.IDENTITY, sample_p)
			for hit: Dictionary in space.intersect_shape(_shape_query, 4):
				var hb := hit["collider"] as HurtboxComponent
				if hb != null and hb.owner is Player:
					_dash_hit_player = true
					var src: Node = _boss if is_instance_valid(_boss) else null
					var info := DamageInfo.new(dash_dmg, DamageInfo.Type.ICE, _dash_dir * _data.xr_dash_knockback, src)
					info.direction = _dash_dir
					hb.receive_hit(info)
					if is_instance_valid(_fx):
						_fx.spawn_shatter_burst(sample_p, 12, 8.5, 0.95)
					break
			if _dash_hit_player:
				break

	_rift_pos = end_pos
	_dash_traveled += step
	_set_portal_params(1.0, 0.35, 1.0, 1.0)
	_update_orbit_teeth(delta, 7.5, 1.0)
	_sync_transforms(_elapsed * 14.0)

	if not wall_hit.is_empty() or _dash_traveled >= max_dist:
		_trigger_wall_explosion(end_pos, wall_normal)


func _trigger_wall_explosion(impact_pos: Vector3, wall_normal: Vector3) -> void:
	_exploded_at_wall = true
	if is_instance_valid(_boss) and _boss is FrostguardJarl:
		(_boss as FrostguardJarl).play_sfx_at(&"throne_impact", impact_pos, -1.5, 0.08, 0.0, true)
	var out_n := wall_normal.normalized() if wall_normal.length_squared() > 0.001 else -_dash_dir
	var aoe_r := _explosion_radius_override if _explosion_radius_override > 0.0 else maxf(_data.xr_explosion_aoe_radius, 1.2)
	var exp_dmg := _explosion_damage_override if _explosion_damage_override > 0 else _data.xr_explosion_damage

	# 1. Gây sát thương AOE quanh tâm vụ nổ tường cho Player nếu nằm trong bán kính nổ.
	if get_world_3d() != null:
		var space := get_world_3d().direct_space_state
		_sphere.radius = aoe_r
		_shape_query.transform = Transform3D(Basis.IDENTITY, impact_pos)
		for hit: Dictionary in space.intersect_shape(_shape_query, 8):
			var hb := hit["collider"] as HurtboxComponent
			if hb != null and hb.owner is Player:
				_aoe_hit_player = true
				var p_node := hb.owner as Node3D
				var push_dir := (p_node.global_position - impact_pos).slide(Vector3.UP)
				if push_dir.length_squared() < 0.01:
					push_dir = Vector3(out_n.x, 0.0, out_n.z)
				push_dir = push_dir.normalized() if push_dir.length_squared() > 0.001 else Vector3.BACK
				var src: Node = _boss if is_instance_valid(_boss) else null
				var info := DamageInfo.new(exp_dmg, DamageInfo.Type.ICE, push_dir * _data.xr_explosion_knockback, src)
				info.direction = push_dir
				hb.receive_hit(info)
				break

	# 2. Ẩn thân cổng bay sau khi nổ để chuyển sang cụm vụ nổ băng lớn bám tường.
	if is_instance_valid(_body_root):
		_body_root.visible = false
	if is_instance_valid(_ground_glow):
		_ground_glow.visible = false
	if is_instance_valid(_ambient_sparkles):
		_ambient_sparkles.emitting = false

	# 3. Cụm VFX nổ băng cỡ lớn tại mặt tường: 2 sóng xung kích + splash mặt tường + 10 cụm gai băng bung tỏa + mảnh vỡ + rung màn hình.
	var host: Node = get_parent() if get_parent() != null else self
	var ground_p := Vector3(impact_pos.x, _floor_y + 0.08, impact_pos.z)
	JarlSlashAftermath.spawn_shockwave_v2(host, impact_pos + out_n * 0.12, 0.55, aoe_r * 1.45, 0.46, out_n)
	JarlSlashAftermath.spawn_shockwave_v2(host, ground_p, 0.50, aoe_r * 1.55, 0.48, Vector3.UP)
	JarlSlashAftermath.spawn_shockwave_v2(host, ground_p + Vector3.UP * 0.05, 0.30, aoe_r * 0.95, 0.28, Vector3.UP)
	JarlSlashAftermath.spawn_flash_light(host, impact_pos + out_n * 0.85, 9.6, aoe_r * 3.2, 0.42)
	JarlSlashAftermath.spawn_anticipation_flare(host, impact_pos + out_n * 0.45, clampf(aoe_r * 0.72, 2.4, 6.0), 0.30)
	JarlSlashAftermath.spawn_shatter_flourish(host, impact_pos + out_n * 0.45, clampf(aoe_r * 0.36, 1.4, 3.4), 0.95)

	if is_instance_valid(_fx):
		_fx.spawn_directional_shatter(impact_pos + out_n * 0.25, out_n, 34, 13.5, 1.42)
		_fx.spawn_shatter_burst(impact_pos + out_n * 0.4, 18, 9.5, 1.15)
	if _data.xr_explosion_screen_shake > 0.01:
		ScreenShake.add_trauma(_data.xr_explosion_screen_shake)

	_build_wall_explosion_assembly(impact_pos, out_n, aoe_r)
	_elapsed = 0.0
	_stage = Stage.WALL_AFTERMATH


func _step_wall_aftermath(_delta: float) -> void:
	var total_dur := WALL_AFTERMATH_HOLD + WALL_AFTERMATH_FADE
	var pop_u := clampf(_elapsed / 0.10, 0.0, 1.0)
	var pop_y := lerpf(0.08, 1.14, 1.0 - pow(1.0 - pop_u, 3.0)) if pop_u < 1.0 else lerpf(1.14, 1.0, clampf((_elapsed - 0.10) / 0.08, 0.0, 1.0))

	if is_instance_valid(_wall_splash_mat):
		_wall_splash_mat.set_shader_parameter(&"progress", clampf(_elapsed / total_dur, 0.0, 1.0))

	if not _wall_spikes_shattered:
		for rec: Dictionary in _wall_spikes:
			var mi := rec["mesh"] as MeshInstance3D
			if is_instance_valid(mi):
				var w: float = float(rec["w"])
				var h: float = float(rec["h"])
				mi.scale = Vector3(w, maxf(h * pop_y, 0.05), w)
		if _elapsed >= WALL_AFTERMATH_HOLD:
			_wall_spikes_shattered = true
			for rec: Dictionary in _wall_spikes:
				var holder := rec["holder"] as Node3D
				if is_instance_valid(holder):
					holder.queue_free()
			_wall_spikes.clear()
			if is_instance_valid(_fx) and is_instance_valid(_wall_root):
				_fx.spawn_shatter_burst(_wall_root.global_position, 22, 8.8, 1.15)

	if _elapsed >= total_dur:
		_stage = Stage.IDLE
		set_physics_process(false)
		queue_free()


func _fire_ice_barrage_step() -> void:
	if not is_instance_valid(_fx):
		return
	_fire_pulse = 1.0

	var target_pos := _get_player_aim_point()
	var aim_vec := target_pos - _rift_pos
	var flat_dist := Vector2(aim_vec.x, aim_vec.z).length()
	var base_dir: Vector3
	if flat_dist < 0.6:
		# Nếu Player đứng ngay dưới đáy vết nứt, hướng tia chếch xuống phía trước tránh look_at suy biến.
		base_dir = Vector3(_facing_dir.x, -0.55, _facing_dir.z).normalized()
	else:
		base_dir = aim_vec.normalized()
		# Khống chế góc chúi tối đa để tia lao không cắm sập thẳng xuống đất ngay dưới chân vết nứt.
		base_dir.y = clampf(base_dir.y, -0.45, 0.35)
		base_dir = base_dir.normalized()

	var muzzle := _rift_pos + _facing_dir * 0.32
	if is_instance_valid(_boss) and _boss is FrostguardJarl:
		(_boss as FrostguardJarl).play_sfx_at(&"xrift_bolt_fire", muzzle, 0.0, 0.0, 0.08, true)
	if _data.xr_fire_mode == FrostguardJarlPhase1Data.XRiftFireMode.BURST_VOLLEY:
		var count := maxi(_data.xr_volley_count, 1)
		var half_rad := deg_to_rad(clampf(_data.xr_volley_spread_deg, 0.0, 140.0)) * 0.5
		for i: int in range(count):
			var t := 0.5 if count == 1 else float(i) / float(count - 1)
			var yaw_off := lerpf(-half_rad, half_rad, t)
			var shot_dir := base_dir.rotated(Vector3.UP, yaw_off).normalized()
			_spawn_single_bolt(muzzle + shot_dir * 0.25, shot_dir)
	else:
		# Chế độ liên thanh từng tia: dao động nhỏ ±1.8 độ cho luồng tia sống động như vòi băng tự động.
		var jitter_rad := deg_to_rad(randf_range(-1.8, 1.8))
		var shot_dir := base_dir.rotated(Vector3.UP, jitter_rad).normalized()
		_spawn_single_bolt(muzzle + shot_dir * 0.22, shot_dir)

	var host: Node = get_parent() if get_parent() != null else self
	JarlSlashAftermath.spawn_anticipation_flare(host, muzzle, 1.15, 0.14)


func _spawn_single_bolt(origin: Vector3, dir: Vector3) -> void:
	var shard := JarlShieldShard.new()
	shard.name = "JarlXRiftBolt_%d" % _shots_fired
	_fx.mount_arena_hazard(_boss, shard)
	shard.launch(
		_boss,
		_fx,
		origin,
		dir,
		maxf(_data.xr_bolt_speed, 4.0),
		maxf(_data.xr_bolt_range, 4.0),
		maxf(_data.xr_bolt_radius, 0.18),
		_data.xr_bolt_damage,
		_data.xr_bolt_knockback
	)
	_shots_fired += 1


func _build_rift_visuals() -> void:
	_body_root = Node3D.new()
	_body_root.name = &"XRiftBody"
	_body_root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_body_root)

	_spin_pivot = Node3D.new()
	_spin_pivot.name = &"XRiftSpinPivot"
	_body_root.add_child(_spin_pivot)

	# Một mặt vết nứt chữ X (cull_disabled 2 mặt) giữ lõi thiên hà tối sâu sắc nét, tránh 2 lớp chồng gây bloom trắng.
	_front_mat = JarlXRiftMeshes.make_x_rift_material(0, _seed, 1.38)
	_front_plane = MeshInstance3D.new()
	_front_plane.mesh = JarlXRiftMeshes.get_quad_mesh()
	_front_plane.material_override = _front_mat
	_front_plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_front_plane.scale = Vector3.ONE * _rift_scale
	_spin_pivot.add_child(_front_plane)

	# Lóe 2 nhát rạch song dao hình chữ X đúng khoảnh khắc mở vết nứt.
	_slash_flash_mat = JarlXRiftMeshes.make_x_rift_material(2, _seed + 3.1, 1.55)
	_slash_flash_mesh = MeshInstance3D.new()
	_slash_flash_mesh.mesh = JarlXRiftMeshes.get_quad_mesh()
	_slash_flash_mesh.material_override = _slash_flash_mat
	_slash_flash_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_slash_flash_mesh.scale = Vector3.ONE * (_rift_scale * 1.15)
	_slash_flash_mesh.position = Vector3(0.0, 0.0, 0.14)
	_body_root.add_child(_slash_flash_mesh)

	# 12 mảnh răng tinh thể băng bám dọc 4 cánh chữ X rung lơ lửng giúp hình khối nổi bật ở camera trên cao.
	var rng := RandomNumberGenerator.new()
	rng.seed = int(_seed * 100.0) + 17
	var tooth_mesh := JarlXRiftMeshes.get_orbit_tooth_mesh()
	var tooth_mat := JarlXRiftMeshes.get_orbit_crystal_material()
	var arm_angles: Array[float] = [PI * 0.25, PI * 0.75, -PI * 0.75, -PI * 0.25]
	for arm_ang: float in arm_angles:
		var arm_dir := Vector2(cos(arm_ang), sin(arm_ang))
		var perp := Vector2(-arm_dir.y, arm_dir.x)
		for k: int in range(ORBIT_TEETH_PER_ARM):
			var along := lerpf(0.42, 0.96, float(k) / float(ORBIT_TEETH_PER_ARM - 1)) * _rift_scale
			var side_sign := 1.0 if (k % 2 == 0) else -1.0
			var side_off := side_sign * (0.28 + 0.08 * float(k)) * _rift_scale
			var base_xy := arm_dir * along + perp * side_off
			var mi := MeshInstance3D.new()
			mi.mesh = tooth_mesh
			mi.material_override = tooth_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var sc := rng.randf_range(0.45, 0.85) * (_rift_scale / 1.95)
			mi.scale = Vector3(sc, sc * rng.randf_range(0.95, 1.38), sc)
			mi.position = Vector3(base_xy.x, base_xy.y, rng.randf_range(-0.18, 0.18))
			mi.rotation = Vector3(rng.randf_range(-0.35, 0.35), rng.randf_range(-0.4, 0.4), arm_ang - PI * 0.5 + side_sign * 0.35)
			_spin_pivot.add_child(mi)
			_orbit_teeth.append({
				"node": mi,
				"base_pos": mi.position,
				"phase": rng.randf_range(0.0, TAU),
				"speed": rng.randf_range(2.6, 4.8),
			})

	# Vòng ấn rune & gió xoáy phát sáng mảnh sắc kích hoạt riêng trong nhịp xoay 360 độ lấy đà.
	_rune_ring_root = Node3D.new()
	_rune_ring_root.name = &"XRiftRuneRings"
	_rune_ring_root.visible = false
	_rune_ring_mat = JarlXRiftMeshes.make_x_rift_material(1, _seed + 11.4, 1.35)
	var ring_front := MeshInstance3D.new()
	ring_front.mesh = JarlXRiftMeshes.get_quad_mesh()
	ring_front.material_override = _rune_ring_mat
	ring_front.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rune_ring_root.add_child(ring_front)

	var ring_horiz := MeshInstance3D.new()
	ring_horiz.mesh = JarlXRiftMeshes.get_quad_mesh()
	ring_horiz.material_override = _rune_ring_mat
	ring_horiz.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring_horiz.rotation.x = deg_to_rad(74.0)
	ring_horiz.scale = Vector3(1.18, 1.18, 1.0)
	_rune_ring_root.add_child(ring_horiz)
	_body_root.add_child(_rune_ring_root)

	# Vòng hào quang cổ tự Bắc Âu mini dành riêng cho X-Rift Cực Đại Phase 2 xoay quanh lõi suốt pha đứng khóa 3.0s.
	if _is_phase2_giant:
		_mini_halo_root = Node3D.new()
		_mini_halo_root.name = &"XRiftMiniRuneHalo"
		_mini_halo_mat = ShaderMaterial.new()
		_mini_halo_mat.shader = P2_SEAL_SHADER
		_mini_halo_mat.set_shader_parameter(&"mode", 0)
		_mini_halo_mat.set_shader_parameter(&"progress", 0.55)
		_mini_halo_mat.set_shader_parameter(&"fade", 0.90)
		_mini_halo_mat.set_shader_parameter(&"seed", _seed + 7.2)
		var halo_mi := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(_rift_scale * 2.25, _rift_scale * 2.25)
		halo_mi.mesh = pm
		halo_mi.material_override = _mini_halo_mat
		halo_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		halo_mi.rotation.x = PI * 0.5
		halo_mi.position = Vector3(0.0, 0.0, -0.12)
		_mini_halo_root.add_child(halo_mi)
		_body_root.add_child(_mini_halo_root)

	# Đuôi luồng khí sao chổi bật lên trong pha lao tốc độ cao: miệng rộng ôm thân vết nứt, chóp nhọn vuốt dài về -Z.
	_dash_cone_mat = JarlXRiftMeshes.make_x_rift_material(3, _seed + 19.2, 1.85)
	_dash_cone = MeshInstance3D.new()
	_dash_cone.mesh = JarlXRiftMeshes.get_dash_cone_mesh()
	_dash_cone.material_override = _dash_cone_mat
	_dash_cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dash_cone.rotation.x = PI * 0.5
	_dash_cone.position = Vector3(0.0, 0.0, -3.4)
	_dash_cone.scale = Vector3(_rift_scale * 0.62, 1.0, _rift_scale * 0.62)
	_dash_cone.visible = false
	_body_root.add_child(_dash_cone)

	# Nguồn sáng lạnh tại tâm cổng và hạt sao băng rơi nhẹ quanh mép vết nứt.
	_core_light = OmniLight3D.new()
	_core_light.light_color = Color(0.26, 0.88, 1.0)
	_core_light.omni_range = _rift_scale * 4.8
	_core_light.light_energy = 3.2
	_core_light.shadow_enabled = false
	_body_root.add_child(_core_light)

	_ambient_sparkles = CPUParticles3D.new()
	_ambient_sparkles.amount = 18
	_ambient_sparkles.lifetime = 0.62
	_ambient_sparkles.local_coords = false
	var qm := QuadMesh.new()
	qm.size = Vector2(0.30, 0.30)
	_ambient_sparkles.mesh = qm
	_ambient_sparkles.material_override = JarlShieldMeshes.get_sparkle_material()
	_ambient_sparkles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ambient_sparkles.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	_ambient_sparkles.emission_ring_axis = Vector3.FORWARD
	_ambient_sparkles.emission_ring_height = 0.25
	_ambient_sparkles.emission_ring_radius = _rift_scale * 0.98
	_ambient_sparkles.emission_ring_inner_radius = _rift_scale * 0.62
	_ambient_sparkles.direction = Vector3.UP
	_ambient_sparkles.spread = 140.0
	_ambient_sparkles.initial_velocity_min = 0.4
	_ambient_sparkles.initial_velocity_max = 1.6
	_ambient_sparkles.gravity = Vector3(0.0, 0.35, 0.0)
	_ambient_sparkles.scale_amount_min = 0.45
	_ambient_sparkles.scale_amount_max = 1.25
	_body_root.add_child(_ambient_sparkles)

	# Ánh ấn băng phản chiếu dưới sàn ngay bên dưới vết nứt để người chơi đọc rõ vị trí trong không gian 3D.
	_ground_glow_mat = JarlXRiftMeshes.make_ground_glow_material(_seed)
	_ground_glow = MeshInstance3D.new()
	_ground_glow.mesh = JarlXRiftMeshes.get_ground_glow_mesh()
	_ground_glow.material_override = _ground_glow_mat
	_ground_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ground_glow.scale = Vector3(_rift_scale * 1.08, 1.0, _rift_scale * 1.08)
	add_child(_ground_glow)


func _build_wall_explosion_assembly(impact_pos: Vector3, out_n: Vector3, aoe_r: float) -> void:
	_wall_root = Node3D.new()
	_wall_root.name = &"XRiftWallExplosion"
	add_child(_wall_root)
	_wall_root.global_position = impact_pos

	# 1. Mảng băng bắn áp sát bề mặt tường (effect 2 của IMPACT_SHADER).
	_wall_splash_mat = JarlXRiftMeshes.make_wall_splash_material(_seed + 23.0)
	var splash := MeshInstance3D.new()
	splash.mesh = JarlXRiftMeshes.get_quad_mesh()
	splash.material_override = _wall_splash_mat
	splash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var up_ref := Vector3.UP if absf(out_n.dot(Vector3.UP)) < 0.92 else Vector3.RIGHT
	var wall_basis := Basis.looking_at(out_n, up_ref, true)
	splash.basis = wall_basis
	splash.position = out_n * 0.10
	splash.scale = Vector3.ONE * clampf(aoe_r * 0.78, 2.2, 7.5)
	_wall_root.add_child(splash)

	# 2. 10 cụm tinh thể băng sắc nhọn bung tỏa hình hoa tuyết từ điểm vỡ tường ra hướng đấu trường.
	var variants := JarlSlashMeshes.get_cluster_meshes()
	var spike_mat := JarlXRiftMeshes.get_orbit_crystal_material()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(_seed * 73.0) + 9
	var tangent_u := wall_basis.x
	var tangent_v := wall_basis.y
	for i: int in range(WALL_SPIKE_COUNT):
		var ang := TAU * float(i) / float(WALL_SPIKE_COUNT) + rng.randf_range(-0.18, 0.18)
		var radial := (tangent_u * cos(ang) + tangent_v * sin(ang)).normalized()
		var spike_dir := (out_n * rng.randf_range(0.55, 1.15) + radial * rng.randf_range(0.55, 1.05)).normalized()
		var holder := Node3D.new()
		holder.position = radial * rng.randf_range(0.25, aoe_r * 0.24) + out_n * 0.08
		var y_axis := spike_dir
		var x_ref := Vector3.UP if absf(y_axis.dot(Vector3.UP)) < 0.92 else Vector3.RIGHT
		var z_axis := x_ref.cross(y_axis).normalized()
		var x_axis := y_axis.cross(z_axis).normalized()
		holder.basis = Basis(x_axis, y_axis, z_axis)

		var mi := MeshInstance3D.new()
		mi.mesh = variants[i % variants.size()]
		mi.material_override = spike_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var w := rng.randf_range(0.75, 1.35) * clampf(aoe_r / 6.0, 0.65, 1.65)
		var h := rng.randf_range(1.65, 3.25) * clampf(aoe_r / 6.0, 0.65, 1.75)
		mi.scale = Vector3(w, 0.08, w)
		holder.add_child(mi)
		_wall_root.add_child(holder)
		_wall_spikes.append({
			"holder": holder,
			"mesh": mi,
			"w": w,
			"h": h,
		})


func _set_portal_params(open_p: float, pulse: float, charge: float, fade_v: float) -> void:
	if _front_mat != null:
		_front_mat.set_shader_parameter(&"open_progress", open_p)
		_front_mat.set_shader_parameter(&"fire_pulse", pulse)
		_front_mat.set_shader_parameter(&"charge_level", charge)
		_front_mat.set_shader_parameter(&"fade", fade_v)


func _update_orbit_teeth(delta: float, speed_mult: float, charge: float) -> void:
	for rec: Dictionary in _orbit_teeth:
		var mi := rec["node"] as MeshInstance3D
		if not is_instance_valid(mi):
			continue
		var phase: float = float(rec["phase"]) + _total_time * float(rec["speed"]) * speed_mult
		var base_p: Vector3 = rec["base_pos"]
		var radial_n := Vector3(base_p.x, base_p.y, 0.0).normalized()
		var amp := 0.08 + charge * 0.14
		mi.position = base_p + radial_n * (sin(phase) * amp) + Vector3(0.0, 0.0, cos(phase * 1.3) * 0.06)
		mi.rotation.y += delta * (1.2 + charge * 4.5)


func _sync_transforms(roll_rad: float) -> void:
	if is_instance_valid(_body_root):
		_body_root.global_position = _rift_pos
		var yaw := atan2(_facing_dir.x, _facing_dir.z)
		_body_root.global_basis = Basis(Vector3.UP, yaw)
	if is_instance_valid(_spin_pivot):
		_spin_pivot.rotation.z = roll_rad
	if is_instance_valid(_ground_glow):
		_ground_glow.global_position = Vector3(_rift_pos.x, _floor_y + 0.06, _rift_pos.z)


func _track_player_facing(delta: float, turn_rate: float) -> void:
	var want_dir := _compute_player_flat_dir()
	if want_dir.is_zero_approx():
		return
	var cur_yaw := atan2(_facing_dir.x, _facing_dir.z)
	var want_yaw := atan2(want_dir.x, want_dir.z)
	var diff := wrapf(want_yaw - cur_yaw, -PI, PI)
	var step := clampf(diff, -turn_rate * delta, turn_rate * delta)
	var new_yaw := cur_yaw + step
	_facing_dir = Vector3(sin(new_yaw), 0.0, cos(new_yaw))


func _resolve_active_target() -> Node3D:
	if is_instance_valid(_boss) and _boss.has_target():
		_target = _boss.target
	if is_instance_valid(_target):
		return _target
	return null


func _compute_player_flat_dir() -> Vector3:
	var tgt := _resolve_active_target()
	if tgt != null:
		var off := (tgt.global_position - _rift_pos).slide(Vector3.UP)
		if off.length_squared() > 0.0025:
			return off.normalized()
	return _facing_dir


func _get_player_aim_point() -> Vector3:
	var tgt := _resolve_active_target()
	if tgt != null:
		return tgt.global_position + Vector3.UP * 0.95
	return Vector3(_rift_pos.x, 0.95, _rift_pos.z) + _facing_dir * 10.0


func _clamp_spawn_from_wall(boss: Enemy, desired_pos: Vector3) -> Vector3:
	if not is_instance_valid(boss) or get_world_3d() == null:
		return desired_pos
	var space := get_world_3d().direct_space_state
	if _is_phase2_giant:
		# X-Rift Cực Đại xuất hiện trực tiếp tại vị trí Player: đẩy nhẹ khỏi 4 hướng tường gần nhất để không lún vào vách.
		var out_pos := desired_pos
		var margin := clampf(_rift_scale * 0.42, 1.35, 2.8)
		for check_dir: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
			_ray.from = out_pos
			_ray.to = out_pos + check_dir * margin
			var w_hit := space.intersect_ray(_ray)
			if not w_hit.is_empty():
				var hp: Vector3 = w_hit["position"]
				var dist := Vector2(hp.x - out_pos.x, hp.z - out_pos.z).length()
				if dist < margin:
					out_pos -= check_dir * (margin - dist)
		return out_pos
	var boss_chest := Vector3(boss.global_position.x, desired_pos.y, boss.global_position.z)
	_ray.from = boss_chest
	_ray.to = desired_pos + _facing_dir * 1.15
	var hit := space.intersect_ray(_ray)
	if not hit.is_empty():
		var hit_p: Vector3 = hit["position"]
		var backed := hit_p - _facing_dir * 1.25
		backed.y = desired_pos.y
		return backed
	return desired_pos


static func _ease_in_out_cubic(t: float) -> float:
	var c := clampf(t, 0.0, 1.0)
	return 4.0 * c * c * c if c < 0.5 else 1.0 - pow(-2.0 * c + 2.0, 3.0) * 0.5
