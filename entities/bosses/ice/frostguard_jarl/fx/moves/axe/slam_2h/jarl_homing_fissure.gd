class_name JarlHomingFissure
extends Node3D
## Thực thể 2H_slam (đại tu VFX & sửa toàn bộ lỗi vị trí / tốc độ / hitbox / snap đỉnh băng):
## 1) Bùng nổ hố đập rìu xuyên tâm ngay đúng vị trí đầu lưỡi rìu cắm sàn (kèm vùng quét đập đầu nếu cáo đứng ngay dưới rìu).
## 2) Dải khe nứt băng liền mạch uốn cong theo đường chạy dí 4s + tường 3 biến thể cụm tinh thể bật giật nhanh 0.065s (đuôi chặn đường layer 256, 0 sát thương).
## 3) Hitbox quét swept liên tục ở mũi vệt -> trúng cáo dựng Hero Impale Spire mọc đồng bộ _physics_process, snap khít lưng cáo đúng đỉnh băng + HitStop 0.04s + dừng vệt sớm.
## 4) 0.16s cuối rạn sáng đồng loạt toàn tường băng + ngọn đâm -> nổ vỡ đồng loạt, thả cáo và bàn giao dư chấn khói lạnh độc lập.

signal impaled_player(player: Player)
signal shatter_imminent
signal finished

enum Phase { CHASING, IMPALE_HOLD, DONE }

const CRACK_PREVIEW_TIME: float = 0.16
const CLUSTER_POP_TIME: float = 0.065
const PATH_SAMPLE_STEP: float = 0.45
const IMPALE_PROTRUSION: float = 0.34

var _boss: Enemy
var _fx: JarlIceFx
var _data: FrostguardJarlPhase1Data
var _tip_pos: Vector3 = Vector3.ZERO
var _heading: Vector3 = Vector3.BACK
var _phase: Phase = Phase.CHASING
var _elapsed: float = 0.0
var _spawn_accum: float = 0.0
var _hold_left: float = 0.0
var _impale_cascade_dur: float = 0.35
var _impale_cascade_cursor: int = -1
var _impale_last_burst: Vector3 = Vector3.INF
var _impale_last_flourish: Vector3 = Vector3.INF
var _impale_flourish_count: int = 0
var _shatter_signaled: bool = false
var _impaled_player: Player
var _impale_spire: _HeroImpaleSpire
var _pillars: Array[_ClusterPillar] = []
var _path_points: PackedVector3Array = PackedVector3Array()
var _path_arc_len: float = 0.0

var _cluster_mat: ShaderMaterial
var _ribbon_mesh: MeshInstance3D
var _ribbon_mat: ShaderMaterial
var _crater_crust: MeshInstance3D
var _crater_pop_elapsed: float = 0.0
var _head_node: Node3D
var _head_particles: CPUParticles3D
var _head_light: OmniLight3D

var _ray := PhysicsRayQueryParameters3D.new()
var _box := BoxShape3D.new()
var _shape_query := PhysicsShapeQueryParameters3D.new()
var _rng := RandomNumberGenerator.new()
var _crawl_sfx_timer: float = 0.0


func launch(
	boss: Enemy,
	fx: JarlIceFx,
	data: FrostguardJarlPhase1Data,
	origin: Vector3,
	initial_dir: Vector3,
	boss_origin_for_sweep: Vector3 = Vector3.INF
) -> void:
	_boss = boss
	_fx = fx
	_data = data
	_rng.randomize()
	top_level = true
	global_transform = Transform3D.IDENTITY
	_tip_pos = Vector3(origin.x, 0.0, origin.z)
	_heading = Vector3(initial_dir.x, 0.0, initial_dir.z).normalized()
	if _heading.is_zero_approx():
		_heading = Vector3.BACK

	# Nếu có mục tiêu ở ngoài vùng đập, xoay hướng mũi đầu vệt bám thẳng về phía Player ngay từ khung đầu tiên.
	if is_instance_valid(_boss) and _boss.has_target():
		var to_p := (_boss.target.global_position - _tip_pos).slide(Vector3.UP)
		if to_p.length_squared() > 0.16:
			_heading = to_p.normalized()

	_ray.collision_mask = JarlIceFx.LAYER_WORLD
	_ray.collide_with_areas = false
	_ray.collide_with_bodies = true
	_shape_query.shape = _box
	_shape_query.collision_mask = JarlIceFx.LAYER_PLAYER_HURTBOX
	_shape_query.collide_with_areas = true
	_shape_query.collide_with_bodies = false

	_init_shared_visuals()
	_spawn_slam_impact_fx()

	# Khởi tạo chuỗi đường cong của rãnh băng bắt đầu ngay dưới đầu lưỡi rìu.
	_path_points.append(_tip_pos - _heading * 0.45)
	_path_points.append(_tip_pos)
	_path_arc_len = 0.45
	_rebuild_ribbon()

	# Quét vùng đập rìu mở đầu: nếu Player đứng ngay dưới tầm lưỡi rìu bổ xuống thì đâm xuyên ngay lập tức.
	if boss_origin_for_sweep.is_finite():
		var flat_boss := Vector3(boss_origin_for_sweep.x, 0.0, boss_origin_for_sweep.z)
		var sweep_start := flat_boss.lerp(_tip_pos, 0.58)
		var sweep_end := _tip_pos + _heading * 0.65
		if _try_impale_player_swept(sweep_start, sweep_end, maxf(_data.fissure_width * 1.15, 2.0), 2.2):
			return
	elif _try_impale_player_swept(_tip_pos - _heading * 0.4, _tip_pos + _heading * 0.55, _data.fissure_width, 1.9):
		return

	_spawn_cluster_pillar(_tip_pos, _heading, _data.fissure_pillar_height, _data.fissure_pillar_radius, true)


func _exit_tree() -> void:
	_stop_crawl_sfx()
	_release_player_if_held()


func force_cancel() -> void:
	_stop_crawl_sfx()
	if _phase == Phase.DONE:
		return
	_phase = Phase.DONE
	_release_player_if_held()
	finished.emit()
	queue_free()


func on_boss_died() -> void:
	_stop_crawl_sfx()
	force_cancel()


func _init_shared_visuals() -> void:
	# Dùng một bản sao vật liệu tinh thể chung cho toàn dải băng để đồng bộ hiệu ứng rạn sáng trước khi nổ vỡ.
	_cluster_mat = JarlIceFx.get_crystal_material().duplicate() as ShaderMaterial
	_cluster_mat.set_shader_parameter(&"crack_intensity", 0.0)
	_cluster_mat.set_shader_parameter(&"crack_heat", 0.0)
	_cluster_mat.set_shader_parameter(&"glow_boost", 0.45)

	_ribbon_mesh = MeshInstance3D.new()
	_ribbon_mat = JarlIceFx.make_rift_material(false)
	_ribbon_mat.set_shader_parameter(&"warning_progress", 0.65)
	_ribbon_mat.set_shader_parameter(&"close_progress", 0.0)
	_ribbon_mat.set_shader_parameter(&"rift_length", 2.0)
	_ribbon_mat.set_shader_parameter(&"seed", _rng.randf_range(0.0, 25.0))
	_ribbon_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ribbon_mesh)

	# Đầu mũi vệt nứt có đèn lạnh & cột sương tuyết sục sôi báo rõ điểm nguy hiểm đang lao tới.
	_head_node = Node3D.new()
	_head_node.position = _tip_pos
	add_child(_head_node)

	_head_particles = CPUParticles3D.new()
	_head_particles.amount = 24
	_head_particles.lifetime = 0.32
	var qm := QuadMesh.new()
	qm.size = Vector2(0.58, 0.58)
	_head_particles.mesh = qm
	_head_particles.material_override = JarlIceFx.get_snow_material()
	_head_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_head_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_head_particles.emission_sphere_radius = maxf(_data.fissure_width * 0.38, 0.4)
	_head_particles.position = Vector3(0.0, 0.35, 0.0)
	_head_particles.direction = Vector3.UP
	_head_particles.spread = 48.0
	_head_particles.initial_velocity_min = 3.4
	_head_particles.initial_velocity_max = 7.2
	_head_particles.gravity = Vector3(0.0, -7.5, 0.0)
	_head_particles.scale_amount_min = 0.55
	_head_particles.scale_amount_max = 1.45
	_head_node.add_child(_head_particles)

	_head_light = OmniLight3D.new()
	_head_light.light_color = Color(0.24, 0.84, 1.0)
	_head_light.omni_range = 8.5
	_head_light.light_energy = 4.2
	_head_light.shadow_enabled = false
	_head_light.position = Vector3(0.0, 1.35, 0.0)
	_head_node.add_child(_head_light)


func _spawn_slam_impact_fx() -> void:
	if is_instance_valid(_boss) and _boss is FrostguardJarl:
		(_boss as FrostguardJarl).play_sfx_at(&"slam_2h_impact", _tip_pos, 0.0, 0.0, 0.0, true)
	_crawl_sfx_timer = 0.05
	# Vòng vảy băng hố đập rìu trồi bật ngay tại điểm đầu lưỡi rìu cắm sàn.
	_crater_crust = MeshInstance3D.new()
	_crater_crust.mesh = JarlSlamMeshes.get_slam_crater_crust_mesh()
	_crater_crust.material_override = _cluster_mat
	_crater_crust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_crater_crust.position = _tip_pos
	_crater_crust.rotation.y = atan2(_heading.x, _heading.z)
	_crater_crust.scale = Vector3(1.55, 0.05, 1.55)
	add_child(_crater_crust)
	_crater_pop_elapsed = 0.0

	var host: Node = get_parent() if get_parent() != null else self
	JarlSlashAftermath.spawn_shockwave_v2(host, _tip_pos + Vector3.UP * 0.10, 0.55, 4.4, 0.42, Vector3.UP)
	JarlSlashAftermath.spawn_anticipation_flare(host, _tip_pos + Vector3.UP * 0.85, 2.8, 0.24)
	JarlSlashAftermath.spawn_flash_light(host, _tip_pos + Vector3.UP * 1.4, 7.5, 12.5, 0.28)
	if is_instance_valid(_fx):
		_fx.spawn_shatter_burst(_tip_pos + Vector3.UP * 0.55, maxi(_data.shatter_shard_count, 14), _data.shatter_spread_speed * 1.35, 1.2)
	_add_screen_shake(_data.slam_screen_shake)


func _physics_process(delta: float) -> void:
	_step_crater_pop(delta)
	match _phase:
		Phase.CHASING:
			_step_chasing(delta)
		Phase.IMPALE_HOLD:
			_step_impale_hold(delta)


func _step_crater_pop(delta: float) -> void:
	if not is_instance_valid(_crater_crust) or _crater_pop_elapsed >= 0.14:
		return
	_crater_pop_elapsed += delta
	var u := clampf(_crater_pop_elapsed / 0.07, 0.0, 1.0)
	var sy := lerpf(0.05, 1.42, 1.0 - pow(1.0 - u, 3.0)) if u < 1.0 else lerpf(1.42, 1.25, clampf((_crater_pop_elapsed - 0.07) / 0.07, 0.0, 1.0))
	_crater_crust.scale.y = sy


func _step_chasing(delta: float) -> void:
	_elapsed += delta
	var dur := maxf(_data.fissure_duration, 0.2)
	var time_left := dur - _elapsed
	_update_crack_preview(time_left)
	_crawl_sfx_timer -= delta
	if _crawl_sfx_timer <= 0.0:
		_crawl_sfx_timer = 1.75
		if is_instance_valid(_boss) and _boss is FrostguardJarl:
			(_boss as FrostguardJarl).play_sfx_at(&"fissure_crawl", _tip_pos, 0.0, 0.0, 0.4, true)

	if is_instance_valid(_boss) and _boss.has_target():
		var to_p := (_boss.target.global_position - _tip_pos).slide(Vector3.UP)
		if to_p.length_squared() > 0.04:
			var want := to_p.normalized()
			var max_rad := deg_to_rad(_data.fissure_turn_rate_deg) * delta
			var cur_ang := atan2(_heading.x, _heading.z)
			var want_ang := atan2(want.x, want.z)
			var diff := wrapf(want_ang - cur_ang, -PI, PI)
			var new_ang := cur_ang + clampf(diff, -max_rad, max_rad)
			_heading = Vector3(sin(new_ang), 0.0, cos(new_ang)).normalized()

	var prev_pos := _tip_pos
	var step := _data.fissure_speed * delta
	var next := _tip_pos + _heading * step
	var space := get_world_3d().direct_space_state
	_ray.from = _tip_pos + Vector3.UP * 1.0
	_ray.to = next + Vector3.UP * 1.0
	var wall := space.intersect_ray(_ray)
	if not wall.is_empty():
		var wn: Vector3 = Vector3(wall["normal"].x, 0.0, wall["normal"].z).normalized()
		if wn.length_squared() > 0.01:
			_heading = _heading.slide(wn).normalized()
			next = _tip_pos + _heading * (step * 0.6)
	_tip_pos = next
	if is_instance_valid(_head_node):
		_head_node.position = _tip_pos

	# Nối tiếp dải rãnh băng cong uốn mượt theo từng bước di chuyển của mũi vệt.
	var last_pt: Vector3 = _path_points[_path_points.size() - 1]
	var seg_d := last_pt.distance_to(_tip_pos)
	if seg_d >= PATH_SAMPLE_STEP:
		_path_points.append(_tip_pos)
		_path_arc_len += seg_d
		_rebuild_ribbon()

	# Quét hitbox swept liên tục trên đúng đoạn prev_pos -> _tip_pos (không lọt tốc độ cao, không dính cột đuôi).
	if _try_impale_player_swept(prev_pos, _tip_pos, _data.fissure_width * 0.92, 1.85):
		return

	_spawn_accum += delta
	var interval := maxf(_data.fissure_spike_interval, 0.04)
	while _spawn_accum >= interval:
		_spawn_accum -= interval
		_spawn_cluster_pillar(_tip_pos, _heading, _data.fissure_pillar_height, _data.fissure_pillar_radius, true)

	if _elapsed >= dur:
		_shatter_all()


func _step_impale_hold(delta: float) -> void:
	_hold_left -= delta
	_update_crack_preview(_hold_left)
	# Chạy sóng nổ vỡ lần lượt từ hố rìu -> dọc tường băng cong dồn tới chân ngọn băng ghim cáo ngay trước lúc thả cáo!
	if _hold_left <= _impale_cascade_dur and _impale_cascade_dur > 0.01:
		var wave_u := clampf(1.0 - maxf(_hold_left, 0.0) / _impale_cascade_dur, 0.0, 1.0)
		_advance_impale_pre_cascade(wave_u)
	if _hold_left <= 0.0:
		_shatter_all()


func _advance_impale_pre_cascade(wave_u: float) -> void:
	var host: Node = get_parent() if get_parent() != null else self
	if _impale_cascade_cursor < 0:
		_impale_cascade_cursor = 0
		if is_instance_valid(_crater_crust):
			var cpos := _crater_crust.global_position + Vector3.UP * 0.65
			if is_instance_valid(_fx):
				@warning_ignore("integer_division")
				_fx.spawn_shatter_burst(cpos, maxi(_data.shatter_shard_count / 2, 10), _data.shatter_spread_speed * 1.15, 1.1)
			_impale_last_burst = cpos
			_crater_crust.queue_free()
			_crater_crust = null
	var target_idx := int(floorf(wave_u * float(_pillars.size())))
	while _impale_cascade_cursor < mini(target_idx, _pillars.size()):
		var p := _pillars[_impale_cascade_cursor]
		_impale_cascade_cursor += 1
		if not is_instance_valid(p):
			continue
		var ppos := p.global_position + Vector3.UP * 1.15
		if not _impale_last_burst.is_finite() or _impale_last_burst.distance_to(ppos) >= 1.75:
			if is_instance_valid(_fx):
				@warning_ignore("integer_division")
				_fx.spawn_shatter_burst(ppos, maxi(_data.shatter_shard_count / 2, 8), _data.shatter_spread_speed * 1.25, 1.1)
			_impale_last_burst = ppos
		if _impale_flourish_count < 3 and (not _impale_last_flourish.is_finite() or _impale_last_flourish.distance_to(ppos) >= 3.2):
			JarlSlashAftermath.spawn_shatter_flourish(host, ppos - Vector3.UP * 0.45, 1.2, 0.90)
			_impale_last_flourish = ppos
			_impale_flourish_count += 1
		p.queue_free()


func _update_crack_preview(time_left: float) -> void:
	if time_left > CRACK_PREVIEW_TIME:
		return
	if not _shatter_signaled:
		_shatter_signaled = true
		shatter_imminent.emit()
	var u := clampf(1.0 - time_left / CRACK_PREVIEW_TIME, 0.0, 1.0)
	if _cluster_mat != null:
		_cluster_mat.set_shader_parameter(&"crack_intensity", u)
		_cluster_mat.set_shader_parameter(&"glow_boost", 0.45 + u * 2.55)
	if _ribbon_mat != null:
		_ribbon_mat.set_shader_parameter(&"warning_progress", lerpf(0.65, 1.0, u))


func _try_impale_player_swept(from_pos: Vector3, to_pos: Vector3, width: float, height: float) -> bool:
	var seg := (to_pos - from_pos).slide(Vector3.UP)
	var seg_len := seg.length()
	var dir := seg / seg_len if seg_len > 0.001 else _heading
	var yaw := atan2(dir.x, dir.z)
	var mid := (from_pos + to_pos) * 0.5
	_box.size = Vector3(maxf(width, 0.7), maxf(height, 1.2), maxf(seg_len + 0.55, 0.9))
	_shape_query.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(mid.x, height * 0.5, mid.z))

	var space := get_world_3d().direct_space_state
	for hit: Dictionary in space.intersect_shape(_shape_query, 4):
		var hb := hit["collider"] as HurtboxComponent
		if hb == null or not (hb.owner is Player):
			continue
		var player := hb.owner as Player
		if not player.is_inside_tree() or player.health == null or player.health.is_dead() or player.is_impaled():
			continue

		var anchor := Vector3(player.global_position.x, 0.0, player.global_position.z)
		var src: Node = _boss if is_instance_valid(_boss) else null
		var info := DamageInfo.new(_data.fissure_damage, DamageInfo.Type.ICE, Vector3.ZERO, src)
		info.staggers = false
		var accepted := hb.receive_hit(info)
		if not accepted or player.health.is_dead():
			continue

		_trigger_impale(player, anchor)
		return true
	return false


func _trigger_impale(player: Player, anchor: Vector3) -> void:
	_stop_crawl_sfx()
	if is_instance_valid(_boss) and _boss is FrostguardJarl:
		(_boss as FrostguardJarl).play_sfx_at(&"ice_spikes_erupt", anchor, 0.5, 0.0, 0.0, true)
	# Mở rộng rãnh băng nối khít tới đúng chân Player để đường nứt không bị đứt khúc.
	if _path_points.is_empty() or _path_points[_path_points.size() - 1].distance_to(anchor) > 0.15:
		if not _path_points.is_empty():
			_path_arc_len += _path_points[_path_points.size() - 1].distance_to(anchor)
		_path_points.append(anchor)
		_rebuild_ribbon()

	if is_instance_valid(_head_particles):
		_head_particles.emitting = false
	if is_instance_valid(_head_node):
		_head_node.position = anchor

	var lift_h := maxf(_data.impale_lift_height, 0.6)
	var lift_t := maxf(_data.impale_lift_time, 0.04)
	var tip_world := anchor + Vector3.UP * lift_h

	# Dựng Hero Glacial Impale Spire có đỉnh chính xác (0, 1, 0), mọc đồng bộ trong _physics_process cùng PlayerImpaledState!
	_impale_spire = _HeroImpaleSpire.new()
	_impale_spire.position = anchor
	_impale_spire.setup(lift_h + IMPALE_PROTRUSION, lift_t, maxf(_data.fissure_pillar_radius * 1.15, 0.72), _cluster_mat)
	add_child(_impale_spire)

	# Truyền chính xác tip_world để lưng/ngực cáo snap khít tâm ngọn băng (sai số ~mm) với mũi tinh thể nhô nhẹ qua thân.
	player.begin_impale(anchor, lift_h, lift_t, tip_world)
	_impaled_player = player
	_phase = Phase.IMPALE_HOLD
	var delay_after_lift := maxf(_data.impale_shatter_delay, 0.05)
	_hold_left = delay_after_lift + lift_t
	_impale_cascade_dur = minf(0.46, delay_after_lift * 0.72)
	_impale_cascade_cursor = -1
	_impale_last_burst = Vector3.INF
	_impale_last_flourish = Vector3.INF
	_impale_flourish_count = 0

	var host: Node = get_parent() if get_parent() != null else self
	JarlSlashAftermath.spawn_shockwave_v2(host, anchor + Vector3.UP * 0.10, 0.45, 3.6, 0.36, Vector3.UP)
	JarlSlashAftermath.spawn_anticipation_flare(host, tip_world, 2.4, 0.24)
	JarlSlashAftermath.spawn_flash_light(host, tip_world, 6.2, 10.0, 0.26)
	if is_instance_valid(_fx):
		_fx.spawn_shatter_burst(anchor + Vector3.UP * 0.65, 12, 6.8, 1.05)
	_add_screen_shake(_data.slam_screen_shake * 0.78)
	_trigger_micro_hitstop(_data.impale_hitstop_duration)
	impaled_player.emit(player)


func _spawn_cluster_pillar(world_pos: Vector3, heading: Vector3, height: float, radius: float, with_blocker: bool) -> void:
	var variants := JarlSlashMeshes.get_cluster_meshes()
	var mesh: ArrayMesh = variants[_rng.randi_range(0, variants.size() - 1)]
	var h_var := height * _rng.randf_range(0.88, 1.16)
	var w_var := maxf(radius * _rng.randf_range(1.15, 1.55), 0.72)

	var pillar := _ClusterPillar.new()
	pillar.position = world_pos
	pillar.setup(mesh, _cluster_mat, h_var, w_var, radius, heading, with_blocker, _rng)
	add_child(pillar)
	_pillars.append(pillar)

	# Bụi tuyết nhỏ tung nhẹ từ mặt băng theo từng nhịp mọc cụm tinh thể.
	if is_instance_valid(_fx) and (_pillars.size() % 3 == 1):
		_fx.spawn_shatter_burst(world_pos + Vector3.UP * 0.35, 4, 4.2, 0.58)


func _rebuild_ribbon() -> void:
	if not is_instance_valid(_ribbon_mesh) or _path_points.size() < 2:
		return
	var half_w := maxf(_data.fissure_width * 0.64, 0.72)
	var built := JarlSlamMeshes.build_curved_fissure_ribbon(_path_points, half_w)
	# Gán trực tiếp material lên surface 0 để tránh dummy headless renderer báo material null khi thay mesh lúc đang trong cây.
	if built.get_surface_count() > 0:
		built.surface_set_material(0, _ribbon_mat)
	_ribbon_mesh.mesh = built
	_ribbon_mat.set_shader_parameter(&"rift_length", maxf(_path_arc_len, 1.5))


func _shatter_all() -> void:
	_stop_crawl_sfx()
	if is_instance_valid(_boss) and _boss is FrostguardJarl:
		(_boss as FrostguardJarl).play_sfx_at(&"weapon_shatter", _tip_pos, -1.5, 0.0, 0.06, true)
	var was_impale := (_phase == Phase.IMPALE_HOLD) or is_instance_valid(_impale_spire)
	_phase = Phase.DONE
	_release_player_if_held()

	var host: Node = get_parent() if get_parent() != null else self
	var cascade_handoff: Array[Node3D] = []

	if was_impale:
		# Hoàn tất mọi trụ còn lại trên sóng rồi nổ tung Hero Impale Spire đúng khoảnh khắc thả cáo!
		_advance_impale_pre_cascade(1.0)
		for p: _ClusterPillar in _pillars:
			if is_instance_valid(p):
				p.queue_free()
		_pillars.clear()
		if is_instance_valid(_crater_crust):
			_crater_crust.queue_free()
			_crater_crust = null
		if is_instance_valid(_impale_spire):
			var ipos := _impale_spire.global_position + Vector3.UP * (_data.impale_lift_height * 0.65)
			if is_instance_valid(_fx):
				_fx.spawn_shatter_burst(ipos, maxi(_data.shatter_shard_count, 16), _data.shatter_spread_speed * 1.38, 1.28)
			JarlSlashAftermath.spawn_shatter_flourish(host, ipos, 1.45, 1.0)
			_impale_spire.queue_free()
			_impale_spire = null
	else:
		# Nhánh hết 4s không impale: bỏ sạch collider chặn đường ngay lập tức và bàn giao hình ảnh vỡ lần lượt từ hố rìu -> đầu vệt!
		if is_instance_valid(_crater_crust):
			cascade_handoff.append(_crater_crust)
		for p: _ClusterPillar in _pillars:
			if is_instance_valid(p):
				p.strip_blocker()
				cascade_handoff.append(p)
		_pillars.clear()

	_add_screen_shake(_data.slam_screen_shake * 0.48)

	# Bàn giao dải rãnh cong, đèn & cụm băng (nếu có) sang JarlSlamAftermath chạy vỡ lần lượt + khép rãnh + khói lạnh độc lập.
	if is_instance_valid(_ribbon_mesh) and _path_points.size() >= 2:
		var aftermath := JarlSlamAftermath.new()
		aftermath.name = "JarlSlamAftermath"
		host.add_child(aftermath)
		aftermath.top_level = true
		aftermath.global_transform = Transform3D.IDENTITY
		aftermath.begin_aftermath(
			_ribbon_mesh,
			_ribbon_mat,
			_head_light,
			_path_points,
			_data.fissure_width,
			cascade_handoff,
			_fx,
			_data.shatter_shard_count,
			_data.shatter_spread_speed
		)
	else:
		for cn: Node3D in cascade_handoff:
			if is_instance_valid(cn):
				cn.queue_free()

	finished.emit()
	queue_free()


func _release_player_if_held() -> void:
	if is_instance_valid(_impaled_player):
		_impaled_player.release_impale()
		_impaled_player = null


func _stop_crawl_sfx() -> void:
	if is_instance_valid(_boss) and _boss is FrostguardJarl:
		(_boss as FrostguardJarl).stop_sfx(&"fissure_crawl")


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


# ---------- Cụm tinh thể bất đối xứng bật nhanh 0.065s có overshoot + collider đuôi layer 256 ----------

class _ClusterPillar extends Node3D:
	var _visual: MeshInstance3D
	var _blocker: StaticBody3D
	var _elapsed: float = 0.0
	var _target_h: float = 3.2
	var _pop_done: bool = false

	func strip_blocker() -> void:
		if is_instance_valid(_blocker):
			_blocker.queue_free()
			_blocker = null

	func setup(
		mesh: ArrayMesh,
		mat: ShaderMaterial,
		h: float,
		w: float,
		blocker_radius: float,
		heading: Vector3,
		with_blocker: bool,
		rng: RandomNumberGenerator
	) -> void:
		_target_h = maxf(h, 0.5)
		_visual = MeshInstance3D.new()
		_visual.mesh = mesh
		_visual.material_override = mat
		_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Nghiêng nhẹ theo hướng vệt nứt lao tới kết hợp xoay ngẫu nhiên để tường băng giàu hình khối, không lặp.
		var fwd_yaw := atan2(heading.x, heading.z)
		var b := Basis(Vector3.UP, fwd_yaw) * Basis(Vector3.RIGHT, deg_to_rad(rng.randf_range(7.0, 15.0)))
		b = b * Basis(Vector3.UP, rng.randf_range(-PI, PI))
		_visual.basis = b
		_visual.scale = Vector3(w, 0.05, w)
		add_child(_visual)

		if with_blocker:
			# Đuôi băng làm vật cản cứng (player_blocker = 256), không gây sát thương.
			_blocker = StaticBody3D.new()
			_blocker.collision_layer = JarlIceFx.LAYER_PLAYER_BLOCKER
			_blocker.collision_mask = 0
			var cs := CollisionShape3D.new()
			var cyl := CylinderShape3D.new()
			cyl.radius = maxf(blocker_radius * 0.80, 0.35)
			cyl.height = _target_h
			cs.shape = cyl
			cs.position.y = _target_h * 0.5
			_blocker.add_child(cs)
			add_child(_blocker)

	func _physics_process(delta: float) -> void:
		if _pop_done:
			set_physics_process(false)
			return
		_elapsed += delta
		var snap_t := JarlHomingFissure.CLUSTER_POP_TIME
		if _elapsed < snap_t:
			var u := clampf(_elapsed / snap_t, 0.0, 1.0)
			_visual.scale.y = lerpf(0.05, _target_h * 1.12, 1.0 - pow(1.0 - u, 3.0))
		else:
			var settle := clampf((_elapsed - snap_t) / 0.06, 0.0, 1.0)
			_visual.scale.y = lerpf(_target_h * 1.12, _target_h, settle)
			if settle >= 1.0:
				_pop_done = true
				set_physics_process(false)


# ---------- Ngọn băng Hero đâm xuyên mọc đồng bộ _physics_process cùng PlayerImpaledState ----------

class _HeroImpaleSpire extends Node3D:
	var _visual: MeshInstance3D
	var _elapsed: float = 0.0
	var _lift_time: float = 0.16
	var _total_h: float = 2.94

	func setup(total_h: float, lift_time: float, radius: float, mat: ShaderMaterial) -> void:
		_total_h = maxf(total_h, 0.8)
		_lift_time = maxf(lift_time, 0.03)
		_visual = MeshInstance3D.new()
		_visual.mesh = JarlSlamMeshes.get_hero_impale_spire_mesh()
		_visual.material_override = mat
		_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var w := clampf(radius * 1.35, 0.85, 1.35)
		_visual.scale = Vector3(w, 0.05, w)
		add_child(_visual)

	func _physics_process(delta: float) -> void:
		_elapsed += delta
		var u := clampf(_elapsed / _lift_time, 0.0, 1.0)
		var ease_out := 1.0 - pow(1.0 - u, 3.0)
		_visual.scale.y = lerpf(0.05, _total_h, ease_out)
		if u >= 1.0:
			set_physics_process(false)
