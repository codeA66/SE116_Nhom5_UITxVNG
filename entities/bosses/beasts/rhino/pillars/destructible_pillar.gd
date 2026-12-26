class_name DestructiblePillar
extends Node3D
## Quản lý 1 cột đấu trường có thể bị Tê Giác húc vỡ thành mảnh đá và tua ngược thời gian ghép lại nguyên dạng.
## Dùng mô phỏng mảnh đá nhẹ (không tạo RigidBody3D) và tự tắt xử lý khi mảnh đã nằm yên để giữ FPS ổn định.

enum PillarState { INTACT, SCATTERING, BROKEN, REWINDING }

const SHARD_COUNT: int = 12
const GRAVITY: float = 24.0
const PILLAR_HEIGHT: float = 4.19
const SAFE_PUSH_INNER_RADIUS: float = 1.30
const SAFE_PUSH_OUTER_RADIUS: float = 1.48
const REWIND_SHAKE_RATIO: float = 0.15


class ShardData:
	var mesh_instance: MeshInstance3D
	var home_pos: Vector3 = Vector3.ZERO
	var home_rot: Vector3 = Vector3.ZERO
	var rest_pos: Vector3 = Vector3.ZERO
	var rest_rot: Vector3 = Vector3.ZERO
	var pos: Vector3 = Vector3.ZERO
	var rot: Vector3 = Vector3.ZERO
	var vel: Vector3 = Vector3.ZERO
	var ang_vel: Vector3 = Vector3.ZERO
	var half_height: float = 0.28
	var bounced: bool = false
	var settled: bool = false
	var swirl_side: float = 1.0
	var stagger: float = 0.0
	var control_offset: Vector3 = Vector3.ZERO


var pillar_visual: Node3D
var colliders: Array[StaticBody3D] = []

var _orig_layers: Array[int] = []
var _orig_masks: Array[int] = []
var _shapes: Array[CollisionShape3D] = []
var _orig_shape_disabled: Array[bool] = []
var _orig_visual_visible: bool = true

var _state: PillarState = PillarState.INTACT
var _floor_y: float = 0.0
var _pillar_center: Vector3 = Vector3.ZERO
var _shards: Array[ShardData] = []
var _shard_root: Node3D
var _stone_mat: Material
var _rewind_overlay_mat: StandardMaterial3D
var _rewind_ring: MeshInstance3D
var _rewind_ring_mat: StandardMaterial3D
var _flash_ring: MeshInstance3D
var _flash_ring_mat: StandardMaterial3D
var _flash_time: float = 0.0
var _flash_duration: float = 0.42
var _rewind_elapsed: float = 0.0
var _rewind_duration: float = 0.85
var _rewind_glow_color: Color = Color(0.98, 0.22, 0.16, 1.0)
var _safe_push_done: bool = false
var _burst_particles: CPUParticles3D
var _rewind_particles: CPUParticles3D
var _rng := RandomNumberGenerator.new()


func setup(visual_node: Node3D, bound_colliders: Array[StaticBody3D], seed_value: int) -> void:
	pillar_visual = visual_node
	colliders = bound_colliders.duplicate()
	_orig_visual_visible = visual_node.visible if is_instance_valid(visual_node) else true
	_pillar_center = visual_node.global_position if is_instance_valid(visual_node) else global_position
	_floor_y = _pillar_center.y
	top_level = true
	global_transform = Transform3D(Basis.IDENTITY, _pillar_center)
	_rng.seed = seed_value

	_orig_layers.clear()
	_orig_masks.clear()
	_shapes.clear()
	_orig_shape_disabled.clear()
	for body: StaticBody3D in colliders:
		if not is_instance_valid(body):
			continue
		_orig_layers.append(body.collision_layer)
		_orig_masks.append(body.collision_mask)
		body.set_meta(&"rhino_destructible_pillar", self)
		for child: Node in body.find_children("*", "CollisionShape3D", true, false):
			var cs := child as CollisionShape3D
			if cs != null:
				_shapes.append(cs)
				_orig_shape_disabled.append(cs.disabled)

	_extract_stone_material()
	_build_fx_and_shards()
	set_physics_process(false)


func _exit_tree() -> void:
	for body: StaticBody3D in colliders:
		if is_instance_valid(body) and body.has_meta(&"rhino_destructible_pillar"):
			body.remove_meta(&"rhino_destructible_pillar")


func is_broken() -> bool:
	return _state == PillarState.SCATTERING or _state == PillarState.BROKEN


func is_rewinding() -> bool:
	return _state == PillarState.REWINDING


func is_intact() -> bool:
	return _state == PillarState.INTACT


func get_center() -> Vector3:
	return _pillar_center


func shatter(impact_dir: Vector3, hit_pos: Vector3, primary: Color, secondary: Color) -> bool:
	if _state != PillarState.INTACT:
		return false
	_state = PillarState.SCATTERING
	_flash_time = 0.0
	if is_instance_valid(pillar_visual):
		pillar_visual.visible = false
	_set_collisions_enabled(false)

	var flat_dir := Vector3(impact_dir.x, 0.0, impact_dir.z)
	flat_dir = flat_dir.normalized() if flat_dir.length_squared() > 0.001 else Vector3.BACK
	var side_axis := Vector3.UP.cross(flat_dir).normalized()

	for i: int in _shards.size():
		var s: ShardData = _shards[i]
		var height_ratio: float = clampf(s.home_pos.y / PILLAR_HEIGHT, 0.0, 1.0)
		var lateral: float = _rng.randf_range(-1.0, 1.0)
		var forward_speed: float = lerpf(4.2, 10.4, height_ratio) + _rng.randf_range(-1.0, 1.6)
		var side_speed: float = lateral * _rng.randf_range(2.4, 6.2)
		var up_speed: float = lerpf(1.6, 5.8, height_ratio) + _rng.randf_range(-0.6, 1.4)
		s.pos = s.home_pos
		s.rot = s.home_rot
		s.vel = flat_dir * forward_speed + side_axis * side_speed + Vector3.UP * up_speed
		s.ang_vel = Vector3(
			_rng.randf_range(-9.0, 9.0),
			_rng.randf_range(-7.0, 7.0),
			_rng.randf_range(-9.0, 9.0)
		)
		s.bounced = false
		s.settled = false
		s.mesh_instance.material_overlay = null
		s.mesh_instance.position = s.pos
		s.mesh_instance.rotation = s.rot
		s.mesh_instance.visible = true

	if _shard_root != null:
		_shard_root.visible = true
	if _burst_particles != null:
		_burst_particles.global_position = Vector3(
			lerpf(_pillar_center.x, hit_pos.x, 0.35),
			_floor_y + 1.25,
			lerpf(_pillar_center.z, hit_pos.z, 0.35)
		)
		_burst_particles.color_ramp = _make_fade_gradient(secondary, Color(primary.r, primary.g, primary.b, 0.0))
		_burst_particles.restart()
		_burst_particles.emitting = true
	if _rewind_ring != null:
		_rewind_ring.visible = false
	if _flash_ring != null:
		_flash_ring.visible = false

	set_physics_process(true)
	return true


func begin_rewind(duration: float, glow_color: Color) -> bool:
	if _state != PillarState.SCATTERING and _state != PillarState.BROKEN:
		return false
	_state = PillarState.REWINDING
	_rewind_elapsed = 0.0
	_rewind_duration = maxf(duration, 0.3)
	_rewind_glow_color = glow_color
	_safe_push_done = false

	if _rewind_overlay_mat != null:
		_rewind_overlay_mat.albedo_color = Color(glow_color.r, glow_color.g, glow_color.b, 0.28)
		_rewind_overlay_mat.emission = glow_color
		_rewind_overlay_mat.emission_energy_multiplier = 2.6

	for i: int in _shards.size():
		var s: ShardData = _shards[i]
		s.rest_pos = s.pos
		s.rest_rot = s.rot
		s.swirl_side = 1.0 if i % 2 == 0 else -1.0
		s.stagger = (float(i) / float(maxi(_shards.size() - 1, 1))) * 0.14
		var from_axis := Vector3(s.rest_pos.x, 0.0, s.rest_pos.z)
		var tang := Vector3(-from_axis.z, 0.0, from_axis.x)
		if tang.length_squared() < 0.001:
			tang = Vector3.RIGHT
		else:
			tang = tang.normalized()
		s.control_offset = tang * (s.swirl_side * _rng.randf_range(0.65, 1.35)) + Vector3.UP * _rng.randf_range(0.9, 2.2)
		s.mesh_instance.material_overlay = _rewind_overlay_mat
		s.mesh_instance.visible = true

	if _shard_root != null:
		_shard_root.visible = true
	if _rewind_ring != null and _rewind_ring_mat != null:
		_rewind_ring_mat.albedo_color = Color(glow_color.r, glow_color.g, glow_color.b, 0.85)
		_rewind_ring_mat.emission = glow_color
		_rewind_ring.position = Vector3(0.0, 0.08, 0.0)
		_rewind_ring.scale = Vector3(2.8, 1.0, 2.8)
		_rewind_ring.visible = true
	if _rewind_particles != null:
		_rewind_particles.color_ramp = _make_fade_gradient(
			Color(1.0, 0.88, 0.82, 0.92),
			Color(glow_color.r, glow_color.g, glow_color.b, 0.0)
		)
		_rewind_particles.restart()
		_rewind_particles.emitting = true

	set_physics_process(true)
	return true


func reset_immediate() -> void:
	_state = PillarState.INTACT
	_rewind_elapsed = 0.0
	_flash_time = 0.0
	_safe_push_done = false
	if is_instance_valid(pillar_visual):
		pillar_visual.visible = _orig_visual_visible
	_set_collisions_enabled(true)
	if _shard_root != null:
		_shard_root.visible = false
	for s: ShardData in _shards:
		s.settled = true
		s.bounced = false
		s.pos = s.home_pos
		s.rot = s.home_rot
		s.mesh_instance.material_overlay = null
		s.mesh_instance.visible = false
	if _burst_particles != null:
		_burst_particles.emitting = false
	if _rewind_particles != null:
		_rewind_particles.emitting = false
	if _rewind_ring != null:
		_rewind_ring.visible = false
	if _flash_ring != null:
		_flash_ring.visible = false
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	match _state:
		PillarState.SCATTERING:
			_step_scattering(delta)
		PillarState.REWINDING:
			_step_rewinding(delta)
		PillarState.INTACT:
			if _flash_time > 0.0:
				_step_flash(delta)
			else:
				set_physics_process(false)
		_:
			set_physics_process(false)


func _step_scattering(delta: float) -> void:
	var any_moving := false
	for s: ShardData in _shards:
		if s.settled:
			continue
		any_moving = true
		s.vel.y -= GRAVITY * delta
		s.pos += s.vel * delta
		s.rot += s.ang_vel * delta
		var ground_y := s.half_height
		if s.pos.y <= ground_y:
			s.pos.y = ground_y
			if not s.bounced and absf(s.vel.y) > 2.2:
				s.bounced = true
				s.vel.y = -s.vel.y * 0.28
				s.vel.x *= 0.45
				s.vel.z *= 0.45
				s.ang_vel *= 0.45
			else:
				s.vel.y = 0.0
				s.vel.x = move_toward(s.vel.x, 0.0, 22.0 * delta)
				s.vel.z = move_toward(s.vel.z, 0.0, 22.0 * delta)
				s.ang_vel = s.ang_vel.move_toward(Vector3.ZERO, 20.0 * delta)
				if absf(s.vel.x) < 0.12 and absf(s.vel.z) < 0.12 and s.ang_vel.length_squared() < 0.08:
					s.vel = Vector3.ZERO
					s.ang_vel = Vector3.ZERO
					s.settled = true
		s.mesh_instance.position = s.pos
		s.mesh_instance.rotation = s.rot
	if not any_moving:
		_state = PillarState.BROKEN
		for s: ShardData in _shards:
			s.rest_pos = s.pos
			s.rest_rot = s.rot
		set_physics_process(false)


func _step_rewinding(delta: float) -> void:
	_rewind_elapsed += delta
	var t := clampf(_rewind_elapsed / _rewind_duration, 0.0, 1.0)

	if _rewind_ring != null and _rewind_ring_mat != null:
		var ring_s := lerpf(2.8, 0.65, t)
		_rewind_ring.scale = Vector3(ring_s, 1.0, ring_s)
		_rewind_ring.position.y = lerpf(0.08, 3.6, t)
		_rewind_ring_mat.albedo_color.a = sin(t * PI) * 0.92

	if _rewind_overlay_mat != null:
		var pulse := 0.8 + 0.2 * sin(_rewind_elapsed * 24.0)
		_rewind_overlay_mat.emission_energy_multiplier = lerpf(2.2, 4.0, t) * pulse

	for s: ShardData in _shards:
		if t < REWIND_SHAKE_RATIO:
			# Nhịp đầu: mảnh vỡ rung nhẹ và nhấc khỏi mặt sàn báo hiệu tua ngược.
			var lift_u := t / REWIND_SHAKE_RATIO
			var jitter := Vector3(
				sin(_rewind_elapsed * 65.0 + s.stagger * 40.0) * 0.06,
				lift_u * 0.28,
				cos(_rewind_elapsed * 61.0 + s.stagger * 35.0) * 0.06
			)
			s.pos = s.rest_pos + jitter
			s.rot = s.rest_rot
		else:
			var span := maxf(1.0 - REWIND_SHAKE_RATIO - s.stagger, 0.25)
			var u := clampf((t - REWIND_SHAKE_RATIO) / span, 0.0, 1.0)
			# Ease-in-out cubic mượt mà, khóa chặt ở cuối hành trình.
			var ease_u := u * u * (3.0 - 2.0 * u)
			var p0 := s.rest_pos + Vector3(0.0, 0.28, 0.0)
			var p2 := s.home_pos
			var p1 := p0.lerp(p2, 0.5) + s.control_offset
			var inv := 1.0 - ease_u
			s.pos = inv * inv * p0 + 2.0 * inv * ease_u * p1 + ease_u * ease_u * p2
			s.rot = Vector3(
				lerp_angle(s.rest_rot.x, s.home_rot.x, ease_u),
				lerp_angle(s.rest_rot.y, s.home_rot.y, ease_u),
				lerp_angle(s.rest_rot.z, s.home_rot.z, ease_u)
			)
		s.mesh_instance.position = s.pos
		s.mesh_instance.rotation = s.rot

	if not _safe_push_done and t >= 0.90:
		_safe_push_done = true
		_eject_overlapping_players()

	if t >= 1.0:
		_finish_rewind()


func _finish_rewind() -> void:
	_eject_overlapping_players()
	_state = PillarState.INTACT
	if _shard_root != null:
		_shard_root.visible = false
	for s: ShardData in _shards:
		s.mesh_instance.material_overlay = null
		s.mesh_instance.visible = false
	if is_instance_valid(pillar_visual):
		pillar_visual.visible = _orig_visual_visible
	_set_collisions_enabled(true)
	if _rewind_ring != null:
		_rewind_ring.visible = false
	if _rewind_particles != null:
		_rewind_particles.emitting = false
	if _flash_ring != null and _flash_ring_mat != null:
		_flash_time = _flash_duration
		_flash_ring_mat.albedo_color = Color(_rewind_glow_color.r, _rewind_glow_color.g, _rewind_glow_color.b, 0.92)
		_flash_ring_mat.emission = _rewind_glow_color
		_flash_ring.position = Vector3(0.0, 2.0, 0.0)
		_flash_ring.scale = Vector3(0.85, 1.0, 0.85)
		_flash_ring.visible = true
	else:
		set_physics_process(false)


func _step_flash(delta: float) -> void:
	_flash_time -= delta
	if _flash_time <= 0.0:
		_flash_time = 0.0
		if _flash_ring != null:
			_flash_ring.visible = false
		set_physics_process(false)
		return
	var u := 1.0 - (_flash_time / _flash_duration)
	var sc := lerpf(0.85, 2.55, u)
	_flash_ring.scale = Vector3(sc, lerpf(1.0, 0.25, u), sc)
	_flash_ring_mat.albedo_color.a = (1.0 - u) * 0.9


## Đẩy an toàn player ra mép ngoài cột trước khi bật lại collision để không bao giờ bị kẹt trong cột.
func _eject_overlapping_players() -> void:
	if not is_inside_tree():
		return
	for node: Node in get_tree().get_nodes_in_group(&"player"):
		var player := node as CharacterBody3D
		if player == null or not is_instance_valid(player):
			continue
		if absf(player.global_position.y - _floor_y) > PILLAR_HEIGHT:
			continue
		var delta_flat := (player.global_position - _pillar_center).slide(Vector3.UP)
		var dist := delta_flat.length()
		if dist >= SAFE_PUSH_INNER_RADIUS:
			continue
		var out_dir := delta_flat.normalized() if dist > 0.01 else Vector3.RIGHT
		var needed := SAFE_PUSH_OUTER_RADIUS - dist
		var motion := out_dir * needed
		# Dịch an toàn nếu không đâm tường ngoài, nếu vướng thì thử hướng ngang còn lại.
		if not player.test_move(player.global_transform, motion):
			player.global_position += motion
		else:
			var alt := Vector3(-out_dir.z, 0.0, out_dir.x) * needed
			if not player.test_move(player.global_transform, alt):
				player.global_position += alt
			elif not player.test_move(player.global_transform, -alt):
				player.global_position -= alt
		var char_body := player as Character
		if char_body != null and char_body.wind_receiver != null:
			char_body.wind_receiver.push(out_dir * 7.5)


func _set_collisions_enabled(enabled: bool) -> void:
	for i: int in colliders.size():
		var body: StaticBody3D = colliders[i]
		if not is_instance_valid(body):
			continue
		if enabled:
			body.collision_layer = _orig_layers[i]
			body.collision_mask = _orig_masks[i]
		else:
			body.collision_layer = 0
			body.collision_mask = 0
	for i: int in _shapes.size():
		var cs: CollisionShape3D = _shapes[i]
		if not is_instance_valid(cs):
			continue
		cs.disabled = _orig_shape_disabled[i] if enabled else true


func _extract_stone_material() -> void:
	if is_instance_valid(pillar_visual):
		var mi := pillar_visual.find_child("*", true, false) as MeshInstance3D
		if mi == null:
			for node: Node in pillar_visual.find_children("*", "MeshInstance3D", true, false):
				mi = node as MeshInstance3D
				if mi != null:
					break
		if mi != null:
			if mi.material_override != null:
				_stone_mat = mi.material_override
			elif mi.mesh != null and mi.mesh.get_surface_count() > 0:
				_stone_mat = mi.mesh.surface_get_material(0)
	if _stone_mat == null:
		var fallback := StandardMaterial3D.new()
		fallback.albedo_color = Color(0.58, 0.62, 0.64, 1.0)
		fallback.roughness = 0.85
		_stone_mat = fallback


func _build_fx_and_shards() -> void:
	_shard_root = Node3D.new()
	_shard_root.name = &"Shards"
	_shard_root.visible = false
	add_child(_shard_root)

	_rewind_overlay_mat = StandardMaterial3D.new()
	_rewind_overlay_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_rewind_overlay_mat.albedo_color = Color(1.0, 0.25, 0.18, 0.28)
	_rewind_overlay_mat.emission_enabled = true
	_rewind_overlay_mat.emission = Color(1.0, 0.22, 0.16, 1.0)
	_rewind_overlay_mat.emission_energy_multiplier = 2.6
	_rewind_overlay_mat.roughness = 0.35

	var chunk_meshes: Array[Mesh] = [
		_make_shard_mesh(0.52, 0.50, 0.62, 7),
		_make_shard_mesh(0.46, 0.38, 0.72, 6),
		_make_shard_mesh(0.36, 0.42, 0.54, 5),
	]

	_shards.clear()
	var layers := 4
	@warning_ignore("integer_division")
	var per_layer := SHARD_COUNT / layers
	for layer_idx: int in layers:
		var y_center := lerpf(0.52, PILLAR_HEIGHT - 0.52, float(layer_idx) / float(maxi(layers - 1, 1)))
		for slot_idx: int in per_layer:
			var angle := (TAU * float(slot_idx) / float(per_layer)) + float(layer_idx) * 0.58
			var r := _rng.randf_range(0.14, 0.28)
			var mesh_node := MeshInstance3D.new()
			var mesh_choice := chunk_meshes[(layer_idx + slot_idx) % chunk_meshes.size()]
			mesh_node.mesh = mesh_choice
			mesh_node.material_override = _stone_mat
			mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if (slot_idx == 0) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mesh_node.visible = false
			_shard_root.add_child(mesh_node)

			var sd := ShardData.new()
			sd.mesh_instance = mesh_node
			sd.home_pos = Vector3(cos(angle) * r, y_center + _rng.randf_range(-0.14, 0.14), sin(angle) * r)
			sd.home_rot = Vector3(_rng.randf_range(-0.18, 0.18), angle, _rng.randf_range(-0.18, 0.18))
			sd.pos = sd.home_pos
			sd.rot = sd.home_rot
			sd.half_height = 0.24 if mesh_choice == chunk_meshes[2] else 0.30
			_shards.append(sd)

	# Vòng sáng quét ngược lên trục cột khi tua thời gian.
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.82
	ring_mesh.outer_radius = 1.0
	ring_mesh.rings = 18
	ring_mesh.ring_segments = 6

	_rewind_ring_mat = StandardMaterial3D.new()
	_rewind_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_rewind_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_rewind_ring_mat.emission_enabled = true
	_rewind_ring_mat.albedo_color = Color(0.98, 0.24, 0.16, 0.85)
	_rewind_ring_mat.emission = Color(0.98, 0.24, 0.16, 1.0)
	_rewind_ring_mat.emission_energy_multiplier = 2.6

	_rewind_ring = MeshInstance3D.new()
	_rewind_ring.mesh = ring_mesh
	_rewind_ring.material_override = _rewind_ring_mat
	_rewind_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rewind_ring.visible = false
	add_child(_rewind_ring)

	_flash_ring_mat = _rewind_ring_mat.duplicate() as StandardMaterial3D
	_flash_ring = MeshInstance3D.new()
	_flash_ring.mesh = ring_mesh
	_flash_ring.material_override = _flash_ring_mat
	_flash_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flash_ring.visible = false
	add_child(_flash_ring)

	# Bụi đá bung ra lúc cột vỡ.
	_burst_particles = CPUParticles3D.new()
	_burst_particles.name = &"PillarBreakDust"
	_burst_particles.one_shot = true
	_burst_particles.explosiveness = 0.9
	_burst_particles.amount = 18
	_burst_particles.lifetime = 0.55
	_burst_particles.emitting = false
	_burst_particles.local_coords = false
	_burst_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_burst_particles.emission_box_extents = Vector3(0.55, 1.25, 0.55)
	_burst_particles.direction = Vector3.UP
	_burst_particles.spread = 85.0
	_burst_particles.gravity = Vector3(0.0, -4.5, 0.0)
	_burst_particles.initial_velocity_min = 2.4
	_burst_particles.initial_velocity_max = 6.2
	_burst_particles.scale_amount_min = 0.45
	_burst_particles.scale_amount_max = 1.05
	var puff := SphereMesh.new()
	puff.radius = 0.32
	puff.height = 0.44
	puff.radial_segments = 6
	puff.rings = 3
	var puff_mat := StandardMaterial3D.new()
	puff_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	puff_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puff_mat.vertex_color_use_as_albedo = true
	puff.material = puff_mat
	_burst_particles.mesh = puff
	_burst_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_burst_particles)

	# Hạt ánh sáng cuộn ngược vào trục cột khi tua thời gian.
	_rewind_particles = CPUParticles3D.new()
	_rewind_particles.name = &"PillarRewindSparks"
	_rewind_particles.position = Vector3(0.0, 0.3, 0.0)
	_rewind_particles.amount = 18
	_rewind_particles.lifetime = 0.65
	_rewind_particles.emitting = false
	_rewind_particles.local_coords = true
	_rewind_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	_rewind_particles.emission_ring_axis = Vector3.UP
	_rewind_particles.emission_ring_radius = 1.9
	_rewind_particles.emission_ring_inner_radius = 0.9
	_rewind_particles.emission_ring_height = 1.2
	_rewind_particles.direction = Vector3.UP
	_rewind_particles.spread = 22.0
	_rewind_particles.gravity = Vector3(0.0, 4.5, 0.0)
	_rewind_particles.radial_accel_min = -10.5
	_rewind_particles.radial_accel_max = -6.0
	_rewind_particles.initial_velocity_min = 1.6
	_rewind_particles.initial_velocity_max = 3.8
	var spark_mesh := BoxMesh.new()
	spark_mesh.size = Vector3(0.09, 0.42, 0.09)
	spark_mesh.material = puff_mat
	_rewind_particles.mesh = spark_mesh
	_rewind_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_rewind_particles)


func _make_shard_mesh(top_r: float, bottom_r: float, height: float, sides: int) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top_r
	m.bottom_radius = bottom_r
	m.height = height
	m.radial_segments = sides
	m.rings = 1
	return m


func _make_fade_gradient(start_col: Color, end_col: Color) -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	g.colors = PackedColorArray([start_col, start_col, end_col])
	return g
