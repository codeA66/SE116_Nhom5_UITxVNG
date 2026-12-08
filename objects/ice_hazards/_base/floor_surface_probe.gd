class_name FloorSurfaceProbe
extends RefCounted
## Tiện ích dò bề mặt sàn thật (layer 1): tránh đặt hiệu ứng lơ lửng ngoài vực, bám nghiêng theo mặt dốc
## và kiểm tra hai vị trí có thuộc cùng một phòng hay bị tường/vực ngăn cách.

const WORLD_FLOOR_MASK: int = 1
const MIN_FLOOR_NORMAL_Y: float = 0.65
const MAX_PILLAR_SKIPS: int = 4


static func align_basis_to_normal(normal: Vector3) -> Basis:
	var up: Vector3 = normal.normalized()
	if up.is_equal_approx(Vector3.UP):
		return Basis.IDENTITY
	var right: Vector3 = up.cross(Vector3.BACK)
	if right.length_squared() < 0.001:
		right = up.cross(Vector3.RIGHT)
	right = right.normalized()
	var forward: Vector3 = right.cross(up).normalized()
	return Basis(right, up, forward)


## Dò sàn tại world_pos với bán kính hiệu ứng radius; trả {valid, position, normal, basis, radius}.
static func probe_surface(space: PhysicsDirectSpaceState3D, world_pos: Vector3, radius: float, max_drop: float = 5.0) -> Dictionary:
	if space == null:
		return {"valid": false}
	var center_hit: Dictionary = _ray_floor(space, world_pos, 3.0, max_drop)
	if center_hit.is_empty():
		return {"valid": false}

	var center_pos: Vector3 = center_hit["position"] as Vector3
	var center_nrm: Vector3 = center_hit["normal"] as Vector3
	var probe_r: float = maxf(radius * 0.78, 0.25)
	var max_dy: float = maxf(1.2, probe_r * 0.9)

	var offsets: Array[Vector3] = [
		Vector3(probe_r, 0.0, 0.0),
		Vector3(-probe_r, 0.0, 0.0),
		Vector3(0.0, 0.0, probe_r),
		Vector3(0.0, 0.0, -probe_r),
	]
	var supported: Array[bool] = [false, false, false, false]
	var nudge: Vector3 = Vector3.ZERO
	for i: int in 4:
		var eh: Dictionary = _ray_floor(space, center_pos + offsets[i], 1.5, max_dy + 0.5)
		if not eh.is_empty() and absf((eh["position"] as Vector3).y - center_pos.y) <= max_dy:
			supported[i] = true
		else:
			nudge -= offsets[i].normalized() * (probe_r * 0.45)

	# Nếu rìa thò ra khỏi mép sàn, dịch tâm vào trong một bước rồi kiểm tra lại
	if not nudge.is_zero_approx():
		var shifted_hit: Dictionary = _ray_floor(space, center_pos + nudge, 2.0, max_dy + 1.0)
		if not shifted_hit.is_empty():
			var shifted_pos: Vector3 = shifted_hit["position"] as Vector3
			if absf(shifted_pos.y - center_pos.y) <= max_dy:
				center_pos = shifted_pos
				center_nrm = shifted_hit["normal"] as Vector3
				for i: int in 4:
					var eh2: Dictionary = _ray_floor(space, center_pos + offsets[i], 1.5, max_dy + 0.5)
					supported[i] = not eh2.is_empty() and absf((eh2["position"] as Vector3).y - center_pos.y) <= max_dy

	var fitted_radius: float = radius
	if not (supported[0] and supported[1]) or not (supported[2] and supported[3]):
		var axis_x_ok: bool = supported[0] or supported[1]
		var axis_z_ok: bool = supported[2] or supported[3]
		if not axis_x_ok and not axis_z_ok:
			return {"valid": false}
		fitted_radius = minf(radius, maxf(probe_r * 0.65, 0.35))

	if fitted_radius < 0.35:
		return {"valid": false}

	return {
		"valid": true,
		"position": center_pos,
		"normal": center_nrm,
		"basis": align_basis_to_normal(center_nrm),
		"radius": fitted_radius,
	}


## Chỉ tính là cùng phòng nếu cùng cao độ sàn, không bị tường ngăn và không cách nhau qua vực trống.
static func is_same_room(space: PhysicsDirectSpaceState3D, origin: Vector3, target: Vector3, max_height_diff: float = 1.1) -> bool:
	if absf(target.y - origin.y) > max_height_diff:
		return false
	if space == null:
		return true

	var from_pt := Vector3(origin.x, origin.y + 1.1, origin.z)
	var to_pt := Vector3(target.x, target.y + 1.1, target.z)
	var horiz := Vector2(target.x - origin.x, target.z - origin.z)
	if horiz.length_squared() < 0.04:
		return true

	var exclude: Array[RID] = []
	for _attempt: int in MAX_PILLAR_SKIPS:
		var query := PhysicsRayQueryParameters3D.create(from_pt, to_pt, WORLD_FLOOR_MASK, exclude)
		var hit: Dictionary = space.intersect_ray(query)
		if hit.is_empty():
			break
		var collider: Object = hit.get("collider")
		if collider is IcePillar:
			exclude.append((collider as CollisionObject3D).get_rid())
			continue
		var normal: Vector3 = hit["normal"] as Vector3
		if absf(normal.y) < MIN_FLOOR_NORMAL_Y:
			return false
		break

	if horiz.length() > 5.0:
		var mid := (origin + target) * 0.5
		if _ray_floor(space, mid, 2.5, 2.5).is_empty():
			return false
	return true


static func _ray_floor(space: PhysicsDirectSpaceState3D, pos: Vector3, up_offset: float, down_dist: float) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(
		pos + Vector3(0.0, up_offset, 0.0),
		pos + Vector3(0.0, -down_dist, 0.0),
		WORLD_FLOOR_MASK
	)
	var hit: Dictionary = space.intersect_ray(query)
	if hit.is_empty():
		return {}
	var normal: Vector3 = hit["normal"] as Vector3
	if normal.y < MIN_FLOOR_NORMAL_Y:
		return {}
	return hit
