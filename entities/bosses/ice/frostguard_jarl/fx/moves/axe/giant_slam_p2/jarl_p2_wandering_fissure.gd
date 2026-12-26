class_name JarlP2WanderingFissure
extends Node3D
## Vệt nứt băng truy đuổi Phase 2 (1 trong 6 vệt phóng luân phiên 2 bên Trái / Phải từ khe chẻ đôi mặt đất):
## - Chạy theo quỹ đạo uốn lượn ngoằn ngoèo ngẫu nhiên và CHỈ bẻ hướng nhắm lại Player mỗi `slam_fissure_reaim_interval` (1.0s);
## - Tạo dải rãnh băng cong liền mạch + cụm tinh thể băng mọc theo đuôi (chặn đường layer 256, 0 sát thương đuôi);
## - Đâm trúng Player tại đầu mũi -> nhấc lên Hero Glacial Impale Spire (`PlayerImpaledState`) & báo ngay cho coordinator
##   để DỪNG toàn bộ các vệt nứt khác lập tức (`halt_and_vanish()`), rồi giữ ngắn -> vỡ tan thả Player an toàn.

signal impaled_player(fissure: Node, player: Player)
signal reaimed(fissure: Node)
signal finished(fissure: Node)

enum Phase { CHASING, IMPALE_HOLD, HALTED_VANISH, DONE }

const PATH_SAMPLE_STEP: float = 0.50
const SPIKE_SPAWN_INTERVAL: float = 0.12
const CRACK_PREVIEW_TIME: float = 0.18
const IMPALE_PROTRUSION: float = 0.34
const PILLAR_HEIGHT: float = 1.95
const PILLAR_RADIUS: float = 0.72
const HALT_VANISH_TIME: float = 0.16

var _boss: Enemy
var _fx: JarlIceFx
var _data: FrostguardJarlPhase2Data

var _phase: Phase = Phase.DONE
var _elapsed: float = 0.0
var _reaim_timer: float = 0.0
var _reaim_count: int = 0
var _spawn_accum: float = 0.0
var _hold_left: float = 0.0
var _vanish_elapsed: float = 0.0
var _floor_y: float = 0.0

var _tip_pos: Vector3 = Vector3.ZERO
var _base_angle: float = 0.0
var _heading: Vector3 = Vector3.BACK
var _wander_freq: float = 3.6
var _wander_phase: float = 0.0
var _wander_amp_rad: float = 0.52

var _impaled_player: Player
var _impale_spire: _P2ImpaleSpire
var _pillars: Array[_P2FissurePillar] = []
var _path_points: PackedVector3Array = PackedVector3Array()
var _path_arc_len: float = 0.0

var _cluster_mat: ShaderMaterial
var _ribbon_mesh: MeshInstance3D
var _ribbon_mat: ShaderMaterial
var _head_light: OmniLight3D

var _ray := PhysicsRayQueryParameters3D.new()
var _box := BoxShape3D.new()
var _shape_query := PhysicsShapeQueryParameters3D.new()
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	set_physics_process(false)


func launch(
	boss: Enemy,
	fx: JarlIceFx,
	data: FrostguardJarlPhase2Data,
	origin: Vector3,
	initial_dir: Vector3
) -> void:
	_boss = boss
	_fx = fx
	_data = data if data != null else FrostguardJarlPhase2Data.new()
	_rng.randomize()

	top_level = true
	global_transform = Transform3D.IDENTITY
	_floor_y = origin.y
	_tip_pos = Vector3(origin.x, _floor_y, origin.z)
	var flat_dir := Vector3(initial_dir.x, 0.0, initial_dir.z)
	_heading = flat_dir.normalized() if flat_dir.length_squared() > 0.001 else Vector3.BACK
	_base_angle = atan2(_heading.x, _heading.z)

	# Ngẫu nhiên tần số, pha và biên độ ngoằn ngoèo cho từng vệt trong 6 vệt để tạo mạng nứt sống động.
	_wander_freq = _rng.randf_range(3.2, 4.8)
	_wander_phase = _rng.randf_range(0.0, TAU)
	_wander_amp_rad = deg_to_rad(_rng.randf_range(28.0, 42.0))

	_ray.collision_mask = JarlIceFx.LAYER_WORLD
	_ray.collide_with_areas = false
	_ray.collide_with_bodies = true
	_shape_query.shape = _box
	_shape_query.collision_mask = JarlIceFx.LAYER_PLAYER_HURTBOX
	_shape_query.collide_with_areas = true
	_shape_query.collide_with_bodies = false

	_elapsed = 0.0
	_reaim_timer = maxf(_data.slam_fissure_reaim_interval, 0.25)
	_reaim_count = 0
	_spawn_accum = 0.0
	_hold_left = 0.0
	_vanish_elapsed = 0.0
	_impaled_player = null
	_impale_spire = null
	_pillars.clear()
	_path_points.clear()

	_init_visuals()
	_path_points.append(_tip_pos - _heading * 0.40)
	_path_points.append(_tip_pos)
	_path_arc_len = 0.40
	_rebuild_ribbon()
	_spawn_pillar(_tip_pos, _heading)

	_phase = Phase.CHASING
	set_physics_process(true)


func get_tip_position() -> Vector3:
	return _tip_pos


func get_heading() -> Vector3:
	return _heading


func get_reaim_count() -> int:
	return _reaim_count


func is_impaling() -> bool:
	return _phase == Phase.IMPALE_HOLD


func is_halted() -> bool:
	return _phase == Phase.HALTED_VANISH or _phase == Phase.DONE


func is_actively_chasing() -> bool:
	return _phase == Phase.CHASING


## Phương án 2.B: Ngay khi vệt nứt khác đã đâm xuyên Player -> vệt này DỪNG ngay, ngừng mọc băng, tháo collider & biến mất!
func halt_and_vanish() -> void:
	if _phase != Phase.CHASING:
		return
	_phase = Phase.HALTED_VANISH
	_vanish_elapsed = 0.0
	for p: _P2FissurePillar in _pillars:
		if is_instance_valid(p):
			p.strip_blocker()
	if _cluster_mat != null:
		_cluster_mat.set_shader_parameter(&"crack_intensity", 0.95)
		_cluster_mat.set_shader_parameter(&"glow_boost", 2.8)


func force_cancel() -> void:
	if _phase == Phase.DONE:
		return
	_phase = Phase.DONE
	set_physics_process(false)
	_release_player_if_held()
	finished.emit(self)
	queue_free()


func _exit_tree() -> void:
	_release_player_if_held()


func _physics_process(delta: float) -> void:
	match _phase:
		Phase.CHASING:
			_tick_chasing(delta)
		Phase.IMPALE_HOLD:
			_tick_impale_hold(delta)
		Phase.HALTED_VANISH:
			_tick_halted_vanish(delta)


func _tick_chasing(delta: float) -> void:
	_elapsed += delta
	var dur := maxf(_data.slam_fissure_duration, 0.35)
	var time_left := dur - _elapsed

	# CHỈ bẻ hướng gốc nhắm lại Player theo từng mốc rời rạc `slam_fissure_reaim_interval` (mặc định 1.0s)!
	_reaim_timer -= delta
	if _reaim_timer <= 0.0:
		_reaim_timer += maxf(_data.slam_fissure_reaim_interval, 0.25)
		_perform_discrete_reaim()

	# Quỹ đạo ngoằn ngoèo hữu cơ quanh hướng gốc hiện tại.
	var wobble := sin(_elapsed * _wander_freq + _wander_phase) * _wander_amp_rad
	var steer_ang := _base_angle + wobble
	_heading = Vector3(sin(steer_ang), 0.0, cos(steer_ang)).normalized()

	var prev_pos := _tip_pos
	var step := maxf(_data.slam_fissure_speed, 2.0) * delta
	var next := _tip_pos + _heading * step
	var world := get_world_3d()
	if world != null:
		var space := world.direct_space_state
		_ray.from = _tip_pos + Vector3.UP * 1.0
		_ray.to = next + Vector3.UP * 1.0
		var wall := space.intersect_ray(_ray)
		if not wall.is_empty():
			var wn := Vector3(wall["normal"].x, 0.0, wall["normal"].z).normalized()
			if wn.length_squared() > 0.01:
				_heading = _heading.slide(wn).normalized()
				_base_angle = atan2(_heading.x, _heading.z)
				next = _tip_pos + _heading * (step * 0.55)
	_tip_pos = Vector3(next.x, _floor_y, next.z)
	if is_instance_valid(_head_light):
		_head_light.position = _tip_pos + Vector3.UP * 1.25

	var last_pt: Vector3 = _path_points[_path_points.size() - 1]
	var seg_d := last_pt.distance_to(_tip_pos)
	if seg_d >= PATH_SAMPLE_STEP:
		_path_points.append(_tip_pos)
		_path_arc_len += seg_d
		_rebuild_ribbon()

	if _try_impale_player_swept(prev_pos, _tip_pos):
		return

	_spawn_accum += delta
	while _spawn_accum >= SPIKE_SPAWN_INTERVAL:
		_spawn_accum -= SPIKE_SPAWN_INTERVAL
		_spawn_pillar(_tip_pos, _heading)

	if time_left <= CRACK_PREVIEW_TIME:
		var cu := clampf(1.0 - time_left / CRACK_PREVIEW_TIME, 0.0, 1.0)
		if _cluster_mat != null:
			_cluster_mat.set_shader_parameter(&"crack_intensity", cu)
			_cluster_mat.set_shader_parameter(&"glow_boost", 0.5 + cu * 2.4)

	if _elapsed >= dur:
		_shatter_and_finish(false)


func _perform_discrete_reaim() -> void:
	_reaim_count += 1
	if is_instance_valid(_boss) and _boss.has_target():
		var to_p := (_boss.target.global_position - _tip_pos).slide(Vector3.UP)
		if to_p.length_squared() > 0.09:
			var aim_ang := atan2(to_p.x, to_p.z) + deg_to_rad(_rng.randf_range(-8.0, 8.0))
			_base_angle = aim_ang
			# Đổi pha nhẹ để cú bẻ hướng tạo khúc cua sắc gắt dễ nhìn.
			_wander_phase = _rng.randf_range(0.0, TAU)
	if is_instance_valid(_head_light):
		_head_light.light_energy = 5.4
	reaimed.emit(self)


func _tick_impale_hold(delta: float) -> void:
	_hold_left -= delta
	if _hold_left <= CRACK_PREVIEW_TIME:
		var cu := clampf(1.0 - maxf(_hold_left, 0.0) / CRACK_PREVIEW_TIME, 0.0, 1.0)
		if _cluster_mat != null:
			_cluster_mat.set_shader_parameter(&"crack_intensity", cu)
			_cluster_mat.set_shader_parameter(&"glow_boost", 0.5 + cu * 2.6)
	if _hold_left <= 0.0:
		_shatter_and_finish(true)


func _tick_halted_vanish(delta: float) -> void:
	_vanish_elapsed += delta
	var u := clampf(_vanish_elapsed / HALT_VANISH_TIME, 0.0, 1.0)
	if _ribbon_mat != null:
		_ribbon_mat.set_shader_parameter(&"close_progress", u)
	if is_instance_valid(_head_light):
		_head_light.light_energy = lerpf(3.2, 0.0, u)
	for p: _P2FissurePillar in _pillars:
		if is_instance_valid(p):
			p.scale = p.scale.lerp(Vector3(0.02, 0.02, 0.02), clampf(delta * 18.0, 0.0, 1.0))
	if u >= 1.0:
		_vanish_immediately()


func _vanish_immediately() -> void:
	if _phase == Phase.DONE:
		return
	_phase = Phase.DONE
	set_physics_process(false)
	if is_instance_valid(_fx):
		_fx.spawn_shatter_burst(_tip_pos + Vector3.UP * 0.55, 6, 4.8, 0.72)
	for p: _P2FissurePillar in _pillars:
		if is_instance_valid(p):
			p.queue_free()
	_pillars.clear()
	finished.emit(self)
	queue_free()


func _try_impale_player_swept(from_pos: Vector3, to_pos: Vector3) -> bool:
	if get_world_3d() == null:
		return false
	var seg := (to_pos - from_pos).slide(Vector3.UP)
	var seg_len := seg.length()
	var dir := seg / seg_len if seg_len > 0.001 else _heading
	var yaw := atan2(dir.x, dir.z)
	var mid := (from_pos + to_pos) * 0.5
	var w := maxf(_data.slam_fissure_width * 0.92, 0.85)
	_box.size = Vector3(w, 1.9, maxf(seg_len + 0.60, 0.95))
	_shape_query.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(mid.x, _floor_y + 0.95, mid.z))

	var space := get_world_3d().direct_space_state
	for hit: Dictionary in space.intersect_shape(_shape_query, 4):
		var hb := hit["collider"] as HurtboxComponent
		if hb == null or not (hb.owner is Player):
			continue
		var player := hb.owner as Player
		if not player.is_inside_tree() or player.health == null or player.health.is_dead() or player.is_impaled():
			continue

		var anchor := Vector3(player.global_position.x, _floor_y, player.global_position.z)
		var src: Node = _boss if is_instance_valid(_boss) else null
		var info := DamageInfo.new(_data.slam_fissure_damage, DamageInfo.Type.ICE, Vector3.ZERO, src)
		info.staggers = false
		var accepted := hb.receive_hit(info)
		if not accepted or player.health.is_dead():
			continue

		_trigger_impale(player, anchor)
		return true
	return false


func _trigger_impale(player: Player, anchor: Vector3) -> void:
	if _path_points.is_empty() or _path_points[_path_points.size() - 1].distance_to(anchor) > 0.15:
		if not _path_points.is_empty():
			_path_arc_len += _path_points[_path_points.size() - 1].distance_to(anchor)
		_path_points.append(anchor)
		_rebuild_ribbon()

	var lift_h := maxf(_data.slam_impale_lift_height, 0.8)
	var lift_t := maxf(_data.slam_impale_lift_time, 0.05)
	var tip_world := anchor + Vector3.UP * lift_h

	_impale_spire = _P2ImpaleSpire.new()
	_impale_spire.position = anchor
	_impale_spire.setup(lift_h + IMPALE_PROTRUSION, lift_t, 0.78, _cluster_mat)
	add_child(_impale_spire)

	player.begin_impale(anchor, lift_h, lift_t, tip_world)
	_impaled_player = player
	_phase = Phase.IMPALE_HOLD
	_hold_left = maxf(_data.slam_impale_shatter_delay, 0.15) + lift_t

	var host: Node = get_parent() if get_parent() != null else self
	JarlSlashAftermath.spawn_shockwave_v2(host, anchor + Vector3.UP * 0.10, 0.45, 3.8, 0.36, Vector3.UP)
	JarlSlashAftermath.spawn_anticipation_flare(host, tip_world, 2.5, 0.24)
	if is_instance_valid(_fx):
		_fx.spawn_shatter_burst(anchor + Vector3.UP * 0.65, 14, 7.2, 1.05)
	ScreenShake.add_trauma(0.45)
	HitStop.stop(0.035)
	impaled_player.emit(self, player)


func _shatter_and_finish(was_impale: bool) -> void:
	if _phase == Phase.DONE:
		return
	_phase = Phase.DONE
	set_physics_process(false)
	_release_player_if_held()

	if was_impale and is_instance_valid(_impale_spire):
		var ipos := _impale_spire.global_position + Vector3.UP * (_data.slam_impale_lift_height * 0.6)
		if is_instance_valid(_fx):
			_fx.spawn_shatter_burst(ipos, 18, 8.8, 1.2)
		_impale_spire.queue_free()
		_impale_spire = null

	@warning_ignore("integer_division")
	var burst_step := maxi(_pillars.size() / 3, 1)
	for idx: int in range(_pillars.size()):
		var p := _pillars[idx]
		if not is_instance_valid(p):
			continue
		if (idx % burst_step == 0) and is_instance_valid(_fx):
			_fx.spawn_shatter_burst(p.global_position + Vector3.UP * 0.85, 6, 6.2, 0.82)
		p.queue_free()
	_pillars.clear()

	if is_instance_valid(_ribbon_mesh) and _path_points.size() >= 2:
		var host: Node = get_parent() if get_parent() != null else self
		var aftermath := JarlSlamAftermath.new()
		aftermath.name = &"JarlP2FissureAftermath"
		host.add_child(aftermath)
		aftermath.top_level = true
		aftermath.global_transform = Transform3D.IDENTITY
		aftermath.begin_aftermath(_ribbon_mesh, _ribbon_mat, _head_light, _path_points, _data.slam_fissure_width, [], _fx, 8, 5.0)

	finished.emit(self)
	queue_free()


func _release_player_if_held() -> void:
	if is_instance_valid(_impaled_player):
		_impaled_player.release_impale()
	_impaled_player = null


func _init_visuals() -> void:
	_cluster_mat = JarlIceFx.get_crystal_material().duplicate() as ShaderMaterial
	_cluster_mat.set_shader_parameter(&"deep_color", Color(0.015, 0.08, 0.44, 1.0))
	_cluster_mat.set_shader_parameter(&"core_color", Color(0.08, 0.56, 1.0, 1.0))
	_cluster_mat.set_shader_parameter(&"crack_intensity", 0.0)
	_cluster_mat.set_shader_parameter(&"glow_boost", 0.55)

	_ribbon_mesh = MeshInstance3D.new()
	_ribbon_mat = JarlIceFx.make_rift_material(false)
	_ribbon_mat.set_shader_parameter(&"warning_progress", 0.72)
	_ribbon_mat.set_shader_parameter(&"close_progress", 0.0)
	_ribbon_mat.set_shader_parameter(&"rift_length", 2.0)
	_ribbon_mat.set_shader_parameter(&"seed", _rng.randf_range(0.0, 25.0))
	_ribbon_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ribbon_mesh)

	_head_light = OmniLight3D.new()
	_head_light.light_color = Color(0.18, 0.80, 1.0)
	_head_light.omni_range = 6.5
	_head_light.light_energy = 3.2
	_head_light.shadow_enabled = false
	_head_light.position = _tip_pos + Vector3.UP * 1.25
	add_child(_head_light)


func _spawn_pillar(world_pos: Vector3, heading: Vector3) -> void:
	var variants := JarlSlashMeshes.get_cluster_meshes()
	var mesh: ArrayMesh = variants[_rng.randi_range(0, variants.size() - 1)]
	var h_var := PILLAR_HEIGHT * _rng.randf_range(0.82, 1.18)
	var w_var := PILLAR_RADIUS * _rng.randf_range(1.12, 1.48)
	var pillar := _P2FissurePillar.new()
	pillar.position = world_pos
	pillar.setup(mesh, _cluster_mat, h_var, w_var, PILLAR_RADIUS, heading, _rng)
	add_child(pillar)
	_pillars.append(pillar)


func _rebuild_ribbon() -> void:
	if not is_instance_valid(_ribbon_mesh) or _path_points.size() < 2:
		return
	var half_w := maxf(_data.slam_fissure_width * 0.62, 0.68)
	var built := JarlSlamMeshes.build_curved_fissure_ribbon(_path_points, half_w)
	if built.get_surface_count() > 0:
		built.surface_set_material(0, _ribbon_mat)
	_ribbon_mesh.mesh = built
	_ribbon_mat.set_shader_parameter(&"rift_length", maxf(_path_arc_len, 1.5))


class _P2FissurePillar extends Node3D:
	var _visual: MeshInstance3D
	var _blocker: StaticBody3D
	var _target_scale := Vector3.ONE
	var _elapsed: float = 0.0

	func setup(mesh: ArrayMesh, mat: Material, height: float, width: float, col_r: float, heading: Vector3, rng: RandomNumberGenerator) -> void:
		_visual = MeshInstance3D.new()
		_visual.mesh = mesh
		_visual.material_override = mat
		_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_target_scale = Vector3(width, height, width)
		_visual.scale = Vector3(width * 0.65, 0.06, width * 0.65)
		_visual.rotation.y = atan2(heading.x, heading.z) + rng.randf_range(-0.35, 0.35)
		add_child(_visual)

		_blocker = StaticBody3D.new()
		_blocker.collision_layer = JarlIceFx.LAYER_PLAYER_BLOCKER
		_blocker.collision_mask = 0
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = maxf(col_r * 0.82, 0.42)
		cyl.height = maxf(height * 0.9, 1.2)
		cs.shape = cyl
		cs.position = Vector3(0.0, cyl.height * 0.5, 0.0)
		_blocker.add_child(cs)
		add_child(_blocker)

	func strip_blocker() -> void:
		if is_instance_valid(_blocker):
			_blocker.queue_free()
			_blocker = null

	func _process(delta: float) -> void:
		if _elapsed >= 0.075:
			set_process(false)
			return
		_elapsed += delta
		var u := clampf(_elapsed / 0.075, 0.0, 1.0)
		var pop := 1.0 - pow(1.0 - u, 3.0)
		if is_instance_valid(_visual):
			_visual.scale = Vector3(_target_scale.x * lerpf(0.65, 1.0, pop), _target_scale.y * pop, _target_scale.z * lerpf(0.65, 1.0, pop))


class _P2ImpaleSpire extends Node3D:
	var _mesh_inst: MeshInstance3D
	var _target_h: float = 2.8
	var _radius: float = 0.78
	var _lift_t: float = 0.14
	var _elapsed: float = 0.0

	func setup(target_h: float, lift_t: float, radius: float, mat: Material) -> void:
		_target_h = maxf(target_h, 0.6)
		_lift_t = maxf(lift_t, 0.04)
		_radius = maxf(radius, 0.4)
		_mesh_inst = MeshInstance3D.new()
		_mesh_inst.mesh = JarlSlamMeshes.get_hero_impale_spire_mesh()
		_mesh_inst.material_override = mat
		_mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_mesh_inst.scale = Vector3(_radius * 0.72, 0.05, _radius * 0.72)
		add_child(_mesh_inst)

	func _physics_process(delta: float) -> void:
		if _elapsed >= _lift_t:
			set_physics_process(false)
			return
		_elapsed += delta
		var u := clampf(_elapsed / _lift_t, 0.0, 1.0)
		var ease_out := 1.0 - pow(1.0 - u, 3.0)
		if is_instance_valid(_mesh_inst):
			_mesh_inst.scale = Vector3(_radius * lerpf(0.72, 1.0, ease_out), maxf(_target_h * ease_out, 0.05), _radius * lerpf(0.72, 1.0, ease_out))
