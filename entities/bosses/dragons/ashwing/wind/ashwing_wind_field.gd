class_name AshwingWindField
extends Node3D
## Quản lý chung vùng đấu trường, truy vấn sát thương gió và toàn bộ 5 hiệu ứng đòn Phase 1 của Rồng Ashwing.

const LAYER_WORLD: int = 1
const LAYER_PLAYER_HURTBOX: int = 2
const ARENA_PROBE_RANGE: float = 60.0

var boss: AshwingDrake
var data: AshwingPhase1Data
var arena_center: Vector3 = Vector3.ZERO
var wall_radius: float = 14.95
var effective_radius: float = 13.8

var portal: AshwingWindPortal
var tornadoes: AshwingWindTornadoes
var beam: AshwingWindBeam
var bolt_fx: AshwingWindBoltFx

var _shape_query := PhysicsShapeQueryParameters3D.new()
var _sphere_shape := SphereShape3D.new()
var _ray_query := PhysicsRayQueryParameters3D.new()
var _probed: bool = false


func setup(owner_boss: AshwingDrake, phase1_data: AshwingPhase1Data) -> void:
	boss = owner_boss
	data = phase1_data if phase1_data != null else AshwingPhase1Data.new()
	top_level = true
	# Khóa gốc trường gió về tọa độ thế giới (0, 0, 0) để các ImmediateMesh con ghi tọa độ thế giới không bị lệch theo điểm spawn boss.
	global_transform = Transform3D.IDENTITY

	_shape_query.shape = _sphere_shape
	_shape_query.collision_mask = LAYER_PLAYER_HURTBOX
	_shape_query.collide_with_areas = true
	_shape_query.collide_with_bodies = false
	_ray_query.collision_mask = LAYER_WORLD
	_ray_query.collide_with_areas = false
	_ray_query.collide_with_bodies = true

	portal = AshwingWindPortal.new()
	portal.name = &"WindPortalFx"
	add_child(portal)
	portal.setup(self)

	tornadoes = AshwingWindTornadoes.new()
	tornadoes.name = &"WindTornadoesFx"
	add_child(tornadoes)
	tornadoes.setup(self)

	beam = AshwingWindBeam.new()
	beam.name = &"WindBeamFx"
	add_child(beam)
	beam.setup(self)

	bolt_fx = AshwingWindBoltFx.new()
	bolt_fx.name = &"WindBoltFx"
	add_child(bolt_fx)
	bolt_fx.setup(self)


func ensure_arena_bounds() -> void:
	if not is_instance_valid(boss) or not is_inside_tree():
		return
	if _probed:
		var flat_dist := (boss.global_position - arena_center).slide(Vector3.UP).length()
		if flat_dist <= wall_radius + 4.0:
			return

	_probed = true
	var space := get_world_3d().direct_space_state
	var probe_y := boss.global_position.y + 0.50
	var probe_origin := Vector3(boss.global_position.x, probe_y, boss.global_position.z)

	# Bước 1: dò tâm sơ bộ bằng 2 cặp tia vuông góc (thử thêm cặp xoay 45° nếu tia chính bị cấn cột rìa).
	arena_center = boss.global_position
	var cx_oz := _probe_center_pass(space, probe_origin)
	arena_center.x = cx_oz.x
	arena_center.z = cx_oz.y

	# Bước 2: từ tâm sơ bộ (nằm gọn trong sân), dò lại +/-X và +/-Z để khóa chính xác tâm tròn thực.
	var pass2_origin := Vector3(arena_center.x, probe_y, arena_center.z)
	var x_pos := _ray_wall_dist(space, pass2_origin, Vector3.RIGHT)
	var x_neg := _ray_wall_dist(space, pass2_origin, Vector3.LEFT)
	var z_pos := _ray_wall_dist(space, pass2_origin, Vector3.BACK)
	var z_neg := _ray_wall_dist(space, pass2_origin, Vector3.FORWARD)
	if x_pos > 0.0 and x_neg > 0.0:
		arena_center.x = pass2_origin.x + (x_pos - x_neg) * 0.5
	if z_pos > 0.0 and z_neg > 0.0:
		arena_center.z = pass2_origin.z + (z_pos - z_neg) * 0.5

	# Bước 3: bắn 16 tia quanh chính tâm đấu trường, lấy phân vị 75% để khớp đúng vành tường đá (~14.96m) thay vì trụ nhô vào.
	var center_probe := Vector3(arena_center.x, probe_y, arena_center.z)
	var samples: Array[float] = []
	for i: int in 16:
		var ang := float(i) * (TAU / 16.0)
		var d := _ray_wall_dist(space, center_probe, Vector3(cos(ang), 0.0, sin(ang)))
		if d > 3.0:
			samples.append(d)

	if not samples.is_empty():
		samples.sort()
		var idx := clampi(int(float(samples.size()) * 0.75), 0, samples.size() - 1)
		wall_radius = samples[idx]
		effective_radius = clampf(wall_radius - 0.85, 6.0, data.arena_radius)
	else:
		wall_radius = data.arena_radius + 0.85
		effective_radius = data.arena_radius


func _probe_center_pass(space: PhysicsDirectSpaceState3D, origin: Vector3) -> Vector2:
	var cx := origin.x
	var cz := origin.z
	var xp := _ray_wall_dist(space, origin, Vector3.RIGHT)
	var xn := _ray_wall_dist(space, origin, Vector3.LEFT)
	var zp := _ray_wall_dist(space, origin, Vector3.BACK)
	var zn := _ray_wall_dist(space, origin, Vector3.FORWARD)
	var ok_x := xp > 0.0 and xn > 0.0
	var ok_z := zp > 0.0 and zn > 0.0
	if ok_x:
		cx = origin.x + (xp - xn) * 0.5
	if ok_z:
		cz = origin.z + (zp - zn) * 0.5
	if ok_x and ok_z:
		return Vector2(cx, cz)

	# Thử cặp trục xoay 45° phòng khi rồng đứng sát mép làm một tia trục chính trượt cột.
	var d_a := Vector3(0.70710678, 0.0, 0.70710678)
	var d_b := Vector3(0.70710678, 0.0, -0.70710678)
	var ap := _ray_wall_dist(space, origin, d_a)
	var an := _ray_wall_dist(space, origin, -d_a)
	var bp := _ray_wall_dist(space, origin, d_b)
	var bn := _ray_wall_dist(space, origin, -d_b)
	if ap > 0.0 and an > 0.0 and bp > 0.0 and bn > 0.0:
		var mid := origin + d_a * ((ap - an) * 0.5) + d_b * ((bp - bn) * 0.5)
		return Vector2(mid.x, mid.z)
	return Vector2(cx, cz)


func reset_arena_probe() -> void:
	_probed = false


func clear_all() -> void:
	if portal != null:
		portal.clear()
	if tornadoes != null:
		tornadoes.clear()
	if beam != null:
		beam.clear()
	if bolt_fx != null:
		bolt_fx.clear()


func clamp_to_arena(world_pos: Vector3, margin: float = 0.8) -> Vector3:
	ensure_arena_bounds()
	var max_r := maxf(effective_radius - margin, 1.5)
	var flat := Vector2(world_pos.x - arena_center.x, world_pos.z - arena_center.z)
	if flat.length_squared() > max_r * max_r:
		flat = flat.normalized() * max_r
	return Vector3(arena_center.x + flat.x, arena_center.y, arena_center.z + flat.y)


func raycast_world(from_pos: Vector3, to_pos: Vector3) -> Dictionary:
	if not is_inside_tree():
		return {}
	_ray_query.from = from_pos
	_ray_query.to = to_pos
	return get_world_3d().direct_space_state.intersect_ray(_ray_query)


func damage_sphere(center: Vector3, radius: float, amount: int, knockback_speed: float, push_origin: Vector3, hit_filter: Dictionary = {}) -> int:
	if not is_inside_tree():
		return 0
	_sphere_shape.radius = maxf(radius, 0.05)
	_shape_query.transform = Transform3D(Basis.IDENTITY, center)
	var hits := 0
	for res: Dictionary in get_world_3d().direct_space_state.intersect_shape(_shape_query, 16):
		var hb := res.collider as HurtboxComponent
		if hb == null or hb.owner == boss:
			continue
		var iid := hb.get_instance_id()
		if hit_filter.has(iid) and float(hit_filter[iid]) > 0.0:
			continue
		if deal_wind_damage(hb, amount, push_origin, knockback_speed, center):
			hit_filter[iid] = 1.0
			hits += 1
	return hits


func deal_wind_damage(hb: HurtboxComponent, amount: int, push_origin: Vector3, knockback_speed: float, contact_pos: Vector3) -> bool:
	if hb == null or not hb.is_alive():
		return false
	var dir := (hb.global_position - push_origin).slide(Vector3.UP)
	dir = dir.normalized() if dir.length_squared() > 0.0001 else boss.get_facing_direction()
	var info := DamageInfo.new(amount, DamageInfo.Type.WIND, dir * knockback_speed, boss)
	info.direction = dir
	info.set_contact(contact_pos, dir)
	return hb.receive_hit(info)


func steer_player_wind(pull_target: Vector3, max_radius: float, pull_speed: float, delta: float) -> void:
	if pull_speed <= 0.01 or not is_instance_valid(boss) or not is_instance_valid(boss.target):
		return
	var target_char := boss.target as Character
	if target_char == null or target_char.wind_receiver == null:
		return
	var offset := pull_target - target_char.global_position
	offset.y = 0.0
	var dist := offset.length()
	if dist <= 0.25 or dist > max_radius:
		return
	var falloff := 1.0 - (dist / max_radius) * 0.45
	target_char.wind_receiver.steer_push(offset.normalized() * (pull_speed * falloff), 22.0, delta)


func align_along_direction(dir: Vector3, center: Vector3, scale_vec: Vector3 = Vector3.ONE) -> Transform3D:
	var y_axis := dir.normalized() if dir.length_squared() > 0.0001 else Vector3.FORWARD
	var ref := Vector3.UP if absf(y_axis.dot(Vector3.UP)) < 0.94 else Vector3.RIGHT
	var x_axis := ref.cross(y_axis).normalized()
	var z_axis := x_axis.cross(y_axis).normalized()
	return Transform3D(Basis(x_axis * scale_vec.x, y_axis * scale_vec.y, z_axis * scale_vec.z), center)


func circle_exit_dist(origin: Vector3, dir_xz: Vector3, radius: float) -> float:
	var oc := Vector2(origin.x - arena_center.x, origin.z - arena_center.z)
	var d2 := Vector2(dir_xz.x, dir_xz.z)
	var b := oc.dot(d2)
	var c := oc.dot(oc) - radius * radius
	var disc := b * b - c
	if disc < 0.0:
		return -1.0
	return -b + sqrt(disc)


## Kéo điểm phóng vào trong vòng tường nếu miệng/cánh rồng bị thò sát vào tường khi đứng ở rìa.
func clamp_origin_inside_arena(origin: Vector3, margin: float = 0.85) -> Vector3:
	ensure_arena_bounds()
	var max_r := maxf(wall_radius - margin, 2.0)
	var flat := Vector2(origin.x - arena_center.x, origin.z - arena_center.z)
	if flat.length_squared() > max_r * max_r:
		flat = flat.normalized() * max_r
	return Vector3(arena_center.x + flat.x, origin.y, arena_center.z + flat.y)


## Dò chính xác mặt tường phía trước theo hướng bắn, không bị giới hạn tầm giữa sân và lọc bỏ mặt sàn/tường sau lưng.
func probe_forward_wall(origin: Vector3, dir_xz: Vector3, max_dist: float = 48.0, min_dist: float = 1.0) -> Dictionary:
	ensure_arena_bounds()
	var dir := dir_xz.slide(Vector3.UP).normalized()
	if dir.is_zero_approx():
		dir = boss.get_facing_direction() if is_instance_valid(boss) else Vector3.FORWARD

	var safe_origin := clamp_origin_inside_arena(origin, 0.85)
	var wall_y := arena_center.y + 0.50
	var search_max := maxf(max_dist, 48.0)
	var circle_d := circle_exit_dist(safe_origin, dir, wall_radius)
	var fallback_d := circle_d if circle_d > 0.0 else search_max
	var hit_pos := Vector3(safe_origin.x + dir.x * fallback_d, wall_y, safe_origin.z + dir.z * fallback_d)
	var raw_normal := Vector3.ZERO

	var cursor := minf(min_dist, maxf(search_max - 0.5, 0.0))
	for _step: int in 6:
		if cursor >= search_max:
			break
		var ray_a := Vector3(safe_origin.x + dir.x * cursor, wall_y, safe_origin.z + dir.z * cursor)
		var ray_b := Vector3(safe_origin.x + dir.x * search_max, wall_y, safe_origin.z + dir.z * search_max)
		var hit := raycast_world(ray_a, ray_b)
		if hit.is_empty():
			break
		var p: Vector3 = hit.position
		var d_hit := Vector2(p.x - safe_origin.x, p.z - safe_origin.z).length()
		var n: Vector3 = hit.normal
		var n_xz := n.slide(Vector3.UP)
		var n_flat := n_xz.normalized() if n_xz.length_squared() > 0.0001 else Vector3.ZERO
		# Bỏ qua mặt sàn hoặc bề mặt tường sau lưng hướng cùng chiều bắn.
		if absf(n.y) > 0.65 or (not n_flat.is_zero_approx() and n_flat.dot(dir) > 0.15):
			cursor = d_hit + 0.25
			continue
		hit_pos = Vector3(p.x, wall_y, p.z)
		raw_normal = n_flat
		break

	var hit_dist := maxf(Vector2(hit_pos.x - origin.x, hit_pos.z - origin.z).length(), 1.5)
	var to_center := (arena_center - hit_pos).slide(Vector3.UP)
	var fallback_inward := to_center.normalized() if to_center.length_squared() > 0.0001 else -dir
	var inward := raw_normal if (not raw_normal.is_zero_approx() and raw_normal.dot(fallback_inward) >= 0.35) else fallback_inward
	if inward.is_zero_approx():
		inward = -dir
	return { &"dist": hit_dist, &"pos": hit_pos, &"inward": inward }


func _ray_wall_dist(space: PhysicsDirectSpaceState3D, origin: Vector3, dir: Vector3) -> float:
	_ray_query.from = origin
	_ray_query.to = origin + dir * ARENA_PROBE_RANGE
	var hit := space.intersect_ray(_ray_query)
	if hit.is_empty():
		return -1.0
	var n: Vector3 = hit.normal
	if absf(n.y) > 0.65:
		return -1.0
	var p: Vector3 = hit.position
	return Vector2(p.x - origin.x, p.z - origin.z).length()
