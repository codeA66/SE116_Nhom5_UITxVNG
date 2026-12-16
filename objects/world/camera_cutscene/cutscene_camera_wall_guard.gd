class_name CutsceneCameraWallGuard
extends RefCounted
## Bộ giải chống tường che khuất cho camera cắt cảnh (tĩnh & xoay vòng).
## Kiểm tra 2 lớp (tia ngang tầm thân bắt collider tường thấp 2m + tia 3D nhìn thẳng + râu bên)
## để camera không xuyên ra sau tường đấu trường và tự nâng nhẹ khi bị ép sát mép.

const WORLD_LAYER_MASK: int = 1
const DEFAULT_WALL_MARGIN: float = 0.65
const DEFAULT_MIN_DISTANCE: float = 2.6
## Độ cao tia ngang quét biên tường: qua khỏi bệ thấp ~0.68m nhưng luôn trúng tường bao 2.0m.
const TORSO_PROBE_HEIGHT: float = 1.10
const SIDE_WHISKER_RADIUS: float = 0.45
const CRANE_EXTRA_HEIGHT_MAX: float = 3.2
## Giữ khoảng cách ngang tối thiểu để looking_at(..., Vector3.UP) không bị lật trục.
const MIN_HORIZONTAL_RADIUS: float = 0.55
const CANDIDATE_YAW_DEGREES: Array[float] = [0.0, 35.0, -35.0, 70.0, -70.0, 105.0, -105.0, 140.0, -140.0, 180.0]


## Thu thập RID cần bỏ qua khỏi raycast (thân boss) để không tự bắn trúng mình.
static func collect_exclude_rids(target: Node) -> Array[RID]:
	var rids: Array[RID] = []
	if target is CollisionObject3D:
		rids.append((target as CollisionObject3D).get_rid())
	return rids


## Tạo sẵn PhysicsRayQueryParameters3D để caller dùng lại nhiều frame, tránh cấp phát mới mỗi frame.
static func make_ray(exclude_rids: Array[RID] = []) -> PhysicsRayQueryParameters3D:
	var q := PhysicsRayQueryParameters3D.new()
	q.collision_mask = WORLD_LAYER_MASK
	q.collide_with_areas = false
	q.collide_with_bodies = true
	q.hit_from_inside = true
	q.exclude = exclude_rids
	return q


## Kiểm tra vị trí camera lệch `offset` có thông thoáng hoàn toàn hay bị tường che.
static func is_offset_clear(
	world: World3D,
	focus_origin: Vector3,
	offset: Vector3,
	look_height: float,
	exclude_rids: Array[RID] = [],
	wall_margin: float = DEFAULT_WALL_MARGIN,
	ray: PhysicsRayQueryParameters3D = null
) -> bool:
	if world == null:
		return true
	var space := world.direct_space_state
	if space == null:
		return true
	var q := ray if ray != null else make_ray(exclude_rids)
	if ray != null and not exclude_rids.is_empty():
		q.exclude = exclude_rids

	var flat := Vector3(offset.x, 0.0, offset.z)
	var flat_len := flat.length()
	var torso_from := focus_origin + Vector3.UP * TORSO_PROBE_HEIGHT
	var torso_to := torso_from
	if flat_len > 0.05:
		var dir_xz := flat / flat_len
		torso_to = torso_from + dir_xz * flat_len
		q.from = torso_from
		q.to = torso_from + dir_xz * (flat_len + wall_margin)
		if not space.intersect_ray(q).is_empty():
			return false

	var look_point := focus_origin + Vector3.UP * look_height
	var eye := focus_origin + offset
	var delta_3d := eye - look_point
	var len_3d := delta_3d.length()
	if len_3d > 0.05:
		q.from = look_point
		q.to = look_point + (delta_3d / len_3d) * (len_3d + wall_margin)
		if not space.intersect_ray(q).is_empty():
			return false

	if flat_len > 0.05:
		var dir_xz := flat / flat_len
		var right := Vector3.UP.cross(dir_xz).normalized()
		if right.length_squared() > 0.01:
			# Kiểm tra thêm 2 râu ngang ở độ cao thân và độ cao mắt để bắt tường chạy sượt mép khung hình.
			q.from = torso_to
			q.to = torso_to + right * SIDE_WHISKER_RADIUS
			if not space.intersect_ray(q).is_empty():
				return false
			q.to = torso_to - right * SIDE_WHISKER_RADIUS
			if not space.intersect_ray(q).is_empty():
				return false

			q.from = eye
			q.to = eye + right * SIDE_WHISKER_RADIUS
			if not space.intersect_ray(q).is_empty():
				return false
			q.to = eye - right * SIDE_WHISKER_RADIUS
			if not space.intersect_ray(q).is_empty():
				return false

	return true


## Chọn góc đặt camera thoáng gần góc gốc nhất cho cảnh tĩnh / trôi nhẹ (Intro, Death, Phase tĩnh).
static func resolve_clear_shot_offset(
	world: World3D,
	focus_origin: Vector3,
	desired_offset: Vector3,
	look_height: float,
	hold_orbit_degrees: float = 0.0,
	exclude_rids: Array[RID] = [],
	min_distance: float = DEFAULT_MIN_DISTANCE,
	wall_margin: float = DEFAULT_WALL_MARGIN
) -> Vector3:
	if world == null or world.direct_space_state == null:
		return desired_offset
	var q := make_ray(exclude_rids)
	var candidates: Array[Vector3] = []

	# Ưu tiên góc gốc trước; nếu góc gốc lệch ngang đáng kể thì thử thêm góc đối xứng gương qua trục Z.
	candidates.append(desired_offset)
	if absf(desired_offset.x) > 0.25 and absf(desired_offset.z) > 0.25:
		var mirror_offset := Vector3(-desired_offset.x, desired_offset.y, desired_offset.z)
		var base_flat := Vector2(desired_offset.x, desired_offset.z).normalized()
		var mirror_flat := Vector2(mirror_offset.x, mirror_offset.z).normalized()
		if rad_to_deg(acos(clampf(base_flat.dot(mirror_flat), -1.0, 1.0))) > 10.0:
			candidates.append(mirror_offset)

	for yaw: float in CANDIDATE_YAW_DEGREES:
		if is_zero_approx(yaw):
			continue
		candidates.append(desired_offset.rotated(Vector3.UP, deg_to_rad(yaw)))

	var check_end := absf(hold_orbit_degrees) > 0.5
	var end_rot := deg_to_rad(hold_orbit_degrees)
	var best_offset := desired_offset
	var best_clearance := -1.0
	var look_point := focus_origin + Vector3.UP * look_height

	for cand: Vector3 in candidates:
		var start_ok := is_offset_clear(world, focus_origin, cand, look_height, exclude_rids, wall_margin, q)
		var end_cand := cand.rotated(Vector3.UP, end_rot) if check_end else cand
		var end_ok := is_offset_clear(world, focus_origin, end_cand, look_height, exclude_rids, wall_margin, q) if check_end else true
		if start_ok and end_ok:
			return cand

		var clear_start := _measure_offset_clearance(world.direct_space_state, focus_origin, cand, look_height, wall_margin, q)
		var clear_end := _measure_offset_clearance(world.direct_space_state, focus_origin, end_cand, look_height, wall_margin, q) if check_end else clear_start
		var pair_clearance := minf(clear_start, clear_end)
		if pair_clearance > best_clearance:
			best_clearance = pair_clearance
			best_offset = cand

	var clamped_eye := clamp_eye_to_walls(
		world,
		focus_origin,
		focus_origin + best_offset,
		look_point,
		exclude_rids,
		min_distance,
		wall_margin,
		q
	)
	return clamped_eye - focus_origin


## Tìm góc xoay bù đầu cảnh cho các cutscene xoay vòng 360° để điểm bắt đầu không nằm sau tường.
static func find_clear_orbit_angle_offset(
	world: World3D,
	focus_origin: Vector3,
	base_forward: Vector3,
	start_deg: float,
	end_deg: float,
	distance: float,
	cam_height: float,
	look_height: float,
	exclude_rids: Array[RID] = [],
	wall_margin: float = DEFAULT_WALL_MARGIN
) -> float:
	if world == null or world.direct_space_state == null:
		return 0.0
	var f := base_forward.slide(Vector3.UP)
	var fwd := f.normalized() if f.length_squared() > 0.001 else Vector3.BACK
	var q := make_ray(exclude_rids)
	var best_yaw := 0.0
	var best_clearance := -1.0
	var check_end := absf(end_deg - start_deg) > 0.5

	for yaw: float in CANDIDATE_YAW_DEGREES:
		var start_offset := fwd.rotated(Vector3.UP, deg_to_rad(start_deg + yaw)) * distance + Vector3.UP * cam_height
		var start_ok := is_offset_clear(world, focus_origin, start_offset, look_height, exclude_rids, wall_margin, q)
		var end_offset := fwd.rotated(Vector3.UP, deg_to_rad(end_deg + yaw)) * distance + Vector3.UP * cam_height
		var end_ok := is_offset_clear(world, focus_origin, end_offset, look_height, exclude_rids, wall_margin, q) if check_end else true
		if start_ok and end_ok:
			return yaw

		var clear_start := _measure_offset_clearance(world.direct_space_state, focus_origin, start_offset, look_height, wall_margin, q)
		var clear_end := _measure_offset_clearance(world.direct_space_state, focus_origin, end_offset, look_height, wall_margin, q) if check_end else clear_start
		var pair_clearance := minf(clear_start, clear_end)
		if pair_clearance > best_clearance:
			best_clearance = pair_clearance
			best_yaw = yaw

	return best_yaw


## Ép vị trí mắt camera vào mặt trong tường theo cả 2 lớp tia, tự nâng cao nhẹ khi bị ép gần boss.
static func clamp_eye_to_walls(
	world: World3D,
	focus_origin: Vector3,
	desired_eye: Vector3,
	look_point: Vector3,
	exclude_rids: Array[RID] = [],
	min_body_clearance: float = DEFAULT_MIN_DISTANCE,
	wall_margin: float = DEFAULT_WALL_MARGIN,
	ray: PhysicsRayQueryParameters3D = null
) -> Vector3:
	if world == null:
		return desired_eye
	var space := world.direct_space_state
	if space == null:
		return desired_eye
	var q := ray if ray != null else make_ray(exclude_rids)
	if ray != null and not exclude_rids.is_empty():
		q.exclude = exclude_rids

	# Lớp 1: tia ngang tầm thân (focus_origin.y + TORSO_PROBE_HEIGHT) để luôn bắt được tường thấp 2.0m.
	var torso_from := focus_origin + Vector3.UP * TORSO_PROBE_HEIGHT
	var flat := Vector3(desired_eye.x - focus_origin.x, 0.0, desired_eye.z - focus_origin.z)
	var desired_xz := flat.length()
	var dir_xz := (flat / desired_xz) if desired_xz > 0.01 else Vector3.BACK
	var safe_xz := desired_xz
	var safe_pos_xz := Vector3(desired_eye.x, 0.0, desired_eye.z)
	var hit_wall := false

	if desired_xz > 0.05:
		q.from = torso_from
		q.to = torso_from + dir_xz * (desired_xz + wall_margin)
		var torso_hit := space.intersect_ray(q)
		if not torso_hit.is_empty():
			hit_wall = true
			var hit_p: Vector3 = torso_hit["position"]
			var hit_xz := Vector2(hit_p.x - focus_origin.x, hit_p.z - focus_origin.z).length()
			safe_xz = maxf(hit_xz - wall_margin, MIN_HORIZONTAL_RADIUS)
			if hit_xz <= wall_margin + 0.15:
				# Boss chạm sát tường: đẩy nhẹ điểm đặt camera theo pháp tuyến tường vào phía trong sân.
				var hit_n := (torso_hit["normal"] as Vector3).slide(Vector3.UP)
				var inward_n := hit_n.normalized() if hit_n.length_squared() > 0.01 else -dir_xz
				var pushed_from_wall := Vector3(hit_p.x, 0.0, hit_p.z) + inward_n * maxf(wall_margin, MIN_HORIZONTAL_RADIUS)
				safe_pos_xz = pushed_from_wall
				var shifted_flat := Vector2(safe_pos_xz.x - focus_origin.x, safe_pos_xz.z - focus_origin.z)
				if shifted_flat.length() < MIN_HORIZONTAL_RADIUS:
					var look_dir := Vector2(look_point.x - focus_origin.x, look_point.z - focus_origin.z)
					var escape_xz := Vector3(inward_n.x, 0.0, inward_n.z).normalized()
					safe_pos_xz = Vector3(focus_origin.x, 0.0, focus_origin.z) + escape_xz * MIN_HORIZONTAL_RADIUS
					if Vector2(safe_pos_xz.x - focus_origin.x, safe_pos_xz.z - focus_origin.z).length() < MIN_HORIZONTAL_RADIUS:
						safe_pos_xz = Vector3(focus_origin.x, 0.0, focus_origin.z) - dir_xz * MIN_HORIZONTAL_RADIUS
					elif look_dir.length() > 0.01:
						safe_xz = Vector2(safe_pos_xz.x - focus_origin.x, safe_pos_xz.z - focus_origin.z).length()
				safe_xz = Vector2(safe_pos_xz.x - focus_origin.x, safe_pos_xz.z - focus_origin.z).length()
			else:
				safe_pos_xz = Vector3(focus_origin.x, 0.0, focus_origin.z) + dir_xz * safe_xz

	# Tự nâng góc nhìn (cần cẩu nhẹ) khi bị ép sát thân boss để ống kính không chui vào mesh boss.
	var eye_y := desired_eye.y
	if hit_wall and safe_xz < desired_xz:
		if safe_xz < min_body_clearance:
			var squeeze := clampf((min_body_clearance - safe_xz) / maxf(min_body_clearance - MIN_HORIZONTAL_RADIUS, 0.25), 0.0, 1.0)
			eye_y = maxf(desired_eye.y, look_point.y + 1.15) + squeeze * CRANE_EXTRA_HEIGHT_MAX
		else:
			var mild := clampf(1.0 - safe_xz / maxf(desired_xz, 0.01), 0.0, 1.0)
			eye_y = desired_eye.y + mild * 1.10

	var eye := Vector3(safe_pos_xz.x, eye_y, safe_pos_xz.z)

	# Lớp 2: tia 3D thật từ điểm nhìn an toàn (nằm trong tường) tới camera để bắt tường cao, vòm cổng hoặc trần đá.
	var los_origin := _safe_ray_origin(space, focus_origin, look_point, q)
	var los := eye - los_origin
	var los_len := los.length()
	if los_len > 0.05:
		var los_dir := los / los_len
		q.from = los_origin
		q.to = los_origin + los_dir * (los_len + wall_margin)
		var los_hit := space.intersect_ray(q)
		if not los_hit.is_empty():
			var hit_p3: Vector3 = los_hit["position"]
			var hit_dist := los_origin.distance_to(hit_p3)
			var safe_d := maxf(hit_dist - wall_margin, 0.85)
			if safe_d < los_len:
				eye = los_origin + los_dir * safe_d

	# Lớp 3: râu bên tránh góc nhìn chạm sượt tường ở cự ly gần.
	var cur_flat := Vector3(eye.x - look_point.x, 0.0, eye.z - look_point.z)
	if cur_flat.length_squared() > 0.01:
		var cur_dir := cur_flat.normalized()
		var right := Vector3.UP.cross(cur_dir).normalized()
		if right.length_squared() > 0.01:
			for sign_x: float in [1.0, -1.0]:
				q.from = eye
				q.to = eye + right * (SIDE_WHISKER_RADIUS * sign_x)
				var side_hit := space.intersect_ray(q)
				if not side_hit.is_empty():
					var side_p: Vector3 = side_hit["position"]
					var side_dist := eye.distance_to(side_p)
					var hit_n2 := (side_hit["normal"] as Vector3).slide(Vector3.UP)
					var push_dir := hit_n2.normalized() if hit_n2.length_squared() > 0.01 else (-right * sign_x)
					eye += push_dir * maxf(SIDE_WHISKER_RADIUS - side_dist, 0.0)

	# Chặn lỗi looking_at suy biến khi mắt camera thẳng đứng trùng tâm look_point.
	var final_xz := Vector2(eye.x - look_point.x, eye.z - look_point.z)
	if final_xz.length() < 0.25:
		var fallback_dir := -dir_xz if hit_wall else dir_xz
		if fallback_dir.length_squared() < 0.01:
			fallback_dir = Vector3.BACK
		eye += fallback_dir * 0.35

	return eye


## Kẹp tường có làm mượt chiều bung ra cho camera xoay vòng (co vào tức thì để 0 frame xuyên tường, nhả ra êm).
static func clamp_orbit_eye_smoothed(
	world: World3D,
	focus_origin: Vector3,
	desired_eye: Vector3,
	look_point: Vector3,
	state: Dictionary,
	delta: float,
	exclude_rids: Array[RID] = [],
	min_body_clearance: float = DEFAULT_MIN_DISTANCE,
	wall_margin: float = DEFAULT_WALL_MARGIN,
	ray: PhysicsRayQueryParameters3D = null
) -> Vector3:
	var clamped_eye := clamp_eye_to_walls(
		world,
		focus_origin,
		desired_eye,
		look_point,
		exclude_rids,
		min_body_clearance,
		wall_margin,
		ray
	)
	var clamped_flat := Vector3(clamped_eye.x - focus_origin.x, 0.0, clamped_eye.z - focus_origin.z)
	var raw_xz_dist := clamped_flat.length()
	var raw_lift := maxf(clamped_eye.y - desired_eye.y, 0.0)

	if not bool(state.get("init", false)):
		state["init"] = true
		state["dist"] = raw_xz_dist
		state["lift"] = raw_lift
		return clamped_eye

	var prev_dist := float(state.get("dist", raw_xz_dist))
	var prev_lift := float(state.get("lift", raw_lift))
	var dt := maxf(delta, 0.001)

	var cur_dist := raw_xz_dist
	if raw_xz_dist > prev_dist:
		# Nhả khoảng cách ra từ từ sau khi qua tường; khi đụng tường thì co tức thì (không dùng nhánh này).
		cur_dist = lerpf(prev_dist, raw_xz_dist, 1.0 - exp(-5.5 * dt))
		cur_dist = minf(cur_dist, raw_xz_dist)

	var lift_rate := 10.0 if raw_lift >= prev_lift else 4.5
	var cur_lift := lerpf(prev_lift, raw_lift, 1.0 - exp(-lift_rate * dt))

	state["dist"] = cur_dist
	state["lift"] = cur_lift

	var dir_xz := (clamped_flat / raw_xz_dist) if raw_xz_dist > 0.01 else Vector3.BACK
	var smoothed_eye := Vector3(focus_origin.x + dir_xz.x * cur_dist, desired_eye.y + cur_lift, focus_origin.z + dir_xz.z * cur_dist)

	# Chốt an toàn lần cuối theo tia 3D phòng trần hoặc vòm chắn ở vị trí sau nội suy.
	if world != null and world.direct_space_state != null:
		var space := world.direct_space_state
		var q := ray if ray != null else make_ray(exclude_rids)
		if ray != null and not exclude_rids.is_empty():
			q.exclude = exclude_rids
		var los_origin := _safe_ray_origin(space, focus_origin, look_point, q)
		var los := smoothed_eye - los_origin
		var los_len := los.length()
		if los_len > 0.05:
			var los_dir := los / los_len
			q.from = los_origin
			q.to = los_origin + los_dir * (los_len + wall_margin)
			var hit := space.intersect_ray(q)
			if not hit.is_empty():
				var safe_d := maxf(los_origin.distance_to(hit["position"]) - wall_margin, 0.85)
				if safe_d < los_len:
					smoothed_eye = los_origin + los_dir * safe_d

	return smoothed_eye


static func _safe_ray_origin(
	space: PhysicsDirectSpaceState3D,
	focus_origin: Vector3,
	look_point: Vector3,
	q: PhysicsRayQueryParameters3D
) -> Vector3:
	var anchor := Vector3(focus_origin.x, look_point.y, focus_origin.z)
	var delta := look_point - anchor
	var dist := delta.length()
	if dist <= 0.05:
		return anchor
	q.from = anchor
	q.to = look_point
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return look_point
	var hit_p: Vector3 = hit["position"]
	var safe_d := maxf(anchor.distance_to(hit_p) - 0.35, 0.0)
	return anchor + (delta / dist) * safe_d


static func _measure_offset_clearance(
	space: PhysicsDirectSpaceState3D,
	focus_origin: Vector3,
	offset: Vector3,
	look_height: float,
	wall_margin: float,
	q: PhysicsRayQueryParameters3D
) -> float:
	var best := offset.length() + wall_margin
	var flat := Vector3(offset.x, 0.0, offset.z)
	var flat_len := flat.length()
	if flat_len > 0.05:
		var torso_from := focus_origin + Vector3.UP * TORSO_PROBE_HEIGHT
		q.from = torso_from
		q.to = torso_from + (flat / flat_len) * (flat_len + wall_margin)
		var hit_xz := space.intersect_ray(q)
		if not hit_xz.is_empty():
			best = minf(best, torso_from.distance_to(hit_xz["position"]))

	var look_point := focus_origin + Vector3.UP * look_height
	var eye := focus_origin + offset
	var delta_3d := eye - look_point
	var len_3d := delta_3d.length()
	if len_3d > 0.05:
		q.from = look_point
		q.to = look_point + (delta_3d / len_3d) * (len_3d + wall_margin)
		var hit_3d := space.intersect_ray(q)
		if not hit_3d.is_empty():
			best = minf(best, look_point.distance_to(hit_3d["position"]))
	return best
