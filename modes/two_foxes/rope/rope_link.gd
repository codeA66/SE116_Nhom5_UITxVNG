class_name RopeLink
extends Node3D
## Sợi dây nối hai cáo: tính lực kéo, quyết định đu / treo / rơi, vướng cột và quét trúng đồ vật.
## Không điều khiển cáo trực tiếp: chỉ đặt rope_pull và trả lời câu hỏi của các state.

## Một đứa đang treo, đứa kia cần ghì
signal rescue_needed(rescuer: TwoFox, hanging: TwoFox)
signal snagged(post: RopePost)

const WORLD_MASK := 1
const EPSILON := 0.001
## Tìm vách quanh mình khi tia thẳng về phía bạn không trúng gì
const LEDGE_SEARCH_RAYS := 12
const LEDGE_SEARCH_RANGE := 5.0
const LEDGE_PROBE_DEPTH := 0.35
const POST_HEIGHT_TOLERANCE := 1.6

@export var fox_a: TwoFox
@export var fox_b: TwoFox
@export var settings: RopeSettings

## 0 = chùng hẳn, 1 = căng hết cỡ, > 1 = đang dãn
var tension: float = 0.0

var _targets: Array[RopeTarget] = []
var _posts: Array[RopePost] = []
var _post: RopePost
## Cột nằm bên nào của đường thẳng A-B lúc mới vướng: về lại bên đó mới gỡ
var _post_side: float = 0.0
var _last_a: Vector3
var _last_b: Vector3


func _ready() -> void:
	# Tính trước khi hai cáo di chuyển trong cùng khung
	process_physics_priority = -10
	assert(fox_a != null and fox_b != null and settings != null, "RopeLink thiếu fox_a / fox_b / settings")
	for fox: TwoFox in [fox_a, fox_b]:
		fox.link = self
		fox.hang_started.connect(_on_hang_started.bind(fox))
	# Hai cáo đi xuyên nhau: đẩy nhau trên cầu hẹp chỉ gây bực, đã có dây lo phần vướng víu
	fox_a.add_collision_exception_with(fox_b)
	fox_b.add_collision_exception_with(fox_a)
	reset()


func _physics_process(delta: float) -> void:
	_update_post()
	var free := settings.length
	var used := get_used_length()
	tension = used / maxf(free, EPSILON)
	_apply_pull(fox_a, used - free)
	_apply_pull(fox_b, used - free)
	_sweep(delta)
	_last_a = fox_a.global_position
	_last_b = fox_b.global_position


## Màn chơi đăng ký thứ dây chạm tới được khi mở phòng (không quét cả cây mỗi khung)
func add_target(target: RopeTarget) -> void:
	if target not in _targets:
		_targets.append(target)
		target.tree_exiting.connect(_targets.erase.bind(target), CONNECT_ONE_SHOT)


func add_post(post: RopePost) -> void:
	if post not in _posts:
		_posts.append(post)


## Sau khi dịch chuyển cả hai (hồi sinh): bỏ chỗ vướng và vận tốc dây cũ
func reset() -> void:
	_post = null
	_last_a = fox_a.global_position
	_last_b = fox_b.global_position


func get_partner(fox: TwoFox) -> TwoFox:
	return fox_b if fox == fox_a else fox_a


func get_snag() -> RopePost:
	return _post


## Trục đu của fox: cột đang vướng, không có thì là bạn
func get_pivot(fox: TwoFox) -> Vector3:
	return _post.global_position if _post else get_partner(fox).global_position


## Đoạn dây còn lại từ trục tới fox khi dây căng hết
func get_free_length(fox: TwoFox) -> float:
	if _post == null:
		return settings.length
	return maxf(settings.length - _flat_distance(_post.global_position, get_partner(fox).global_position), 1.0)


## Chiều dài dây đang dùng (đi vòng qua cột nếu vướng)
func get_used_length() -> float:
	if _post == null:
		return _flat_distance(fox_a.global_position, fox_b.global_position)
	return _flat_distance(fox_a.global_position, _post.global_position) + _flat_distance(_post.global_position, fox_b.global_position)


func direction_to_partner(fox: TwoFox) -> Vector3:
	return _flat(get_partner(fox).global_position - fox.global_position).normalized()


## fox vừa hụt chân: đu, treo hay cả hai cùng rơi
func fall_state_for(fox: TwoFox) -> StringName:
	var partner := get_partner(fox)
	if partner.is_off_ground() or not partner.has_ground():
		return &"Plunge"
	if partner.is_anchored():
		var outward := _flat(fox.global_position - get_pivot(fox)).normalized()
		var along := _flat(fox.velocity)
		along -= outward * along.dot(outward)
		if along.length() >= fox.tuning.swing_min_speed:
			return &"Swing"
	return &"Hang"


## Mép gần nhất về phía bạn để treo
func find_ledge(fox: TwoFox) -> RopeLedge:
	var floor_y := get_partner(fox).global_position.y
	var from := fox.global_position
	from.y = floor_y - LEDGE_PROBE_DEPTH
	var to := get_partner(fox).global_position
	to.y = from.y
	var hit := _ray(from, to)
	if hit.is_empty():
		hit = _search_wall(from)
	if hit.is_empty():
		# Không có vách nào (bạn đứng trên tấm ván mỏng): treo ngay dưới chỗ hụt chân
		return RopeLedge.new(Vector3(from.x, floor_y, from.z), -direction_to_partner(fox))
	var normal := _flat(hit.normal)
	normal = normal.normalized() if normal.length() > 0.1 else -direction_to_partner(fox)
	return RopeLedge.new(Vector3(hit.position.x, floor_y, hit.position.z), normal)


## Chỗ đứng sau khi leo lên mép. Thử lùi vào ít dần để mỏm đất hẹp vẫn đứng được
func find_climb_spot(ledge: Vector3, normal: Vector3) -> Vector3:
	var inset := settings.climb_inset
	while inset > 0.1:
		var ground := find_ground(ledge - normal * inset, ledge.y)
		if ground.is_finite():
			return ground + Vector3.UP * 0.02
		inset -= 0.25
	return ledge + Vector3.UP * 0.02


## Mặt đất ngay dưới position, gần độ cao floor_y. Không có thì trả INF
func find_ground(ground_position: Vector3, floor_y: float) -> Vector3:
	var from := Vector3(ground_position.x, floor_y + 1.4, ground_position.z)
	var to := Vector3(ground_position.x, floor_y - settings.ground_tolerance, ground_position.z)
	var hit := _ray(from, to)
	if hit.is_empty() or hit.normal.y < WindReceiverComponent.WALL_NORMAL_MAX_Y \
			or absf(hit.position.y - floor_y) > settings.ground_tolerance:
		return Vector3.INF
	return hit.position


## Nghiêng đòn về mục tiêu gần nhất trước mặt
func assist_aim(fox: TwoFox, wanted: Vector3) -> Vector3:
	var best := wanted
	var best_distance := fox.tuning.aim_assist_range
	for target: RopeTarget in _targets:
		if not target.enabled:
			continue
		var offset := _flat(target.global_position - fox.global_position)
		var distance := offset.length()
		if distance < best_distance and distance > EPSILON \
				and rad_to_deg(wanted.angle_to(offset)) <= fox.tuning.aim_assist_angle:
			best_distance = distance
			best = offset / distance
	return best


## Các điểm dây đi qua, để vẽ
func get_path_points() -> PackedVector3Array:
	var points := PackedVector3Array([fox_a.get_rope_anchor()])
	_append_ledge(points, fox_a)
	if _post:
		points.append(_post.global_position + Vector3.UP * 0.75)
	_append_ledge(points, fox_b)
	points.append(fox_b.get_rope_anchor())
	return points


func _append_ledge(points: PackedVector3Array, fox: TwoFox) -> void:
	var hang := fox.state() as Node
	if hang and hang.has_method(&"get_ledge"):
		points.append(hang.call(&"get_ledge") + Vector3.UP * 0.08)


func _apply_pull(fox: TwoFox, stretch: float) -> void:
	var partner := get_partner(fox)
	fox.rope_pull = Vector3.ZERO
	if fox.state() == null or partner.state() == null or not fox.state().takes_rope_pull():
		return
	if partner.state().has_method(&"get_drag_point"):
		var to_ledge := _flat(partner.state().call(&"get_drag_point") - fox.global_position)
		fox.rope_pull = to_ledge.limit_length(1.0) * settings.hang_drag_speed
		return
	if stretch <= 0.0:
		return
	# Bạn bám chắc thì mình chịu hết lực kéo, không thì mỗi bên một nửa
	var share := 1.0 if partner.is_anchored() else 0.5
	var direction := _flat(get_pivot(fox) - fox.global_position).normalized()
	fox.rope_pull = direction * minf(stretch * settings.stiffness * share, settings.max_pull_speed)


func _update_post() -> void:
	var a := fox_a.global_position
	var b := fox_b.global_position
	if _post:
		if not _is_reachable(_post):
			_post = null
			return
		var clearance := _signed_distance(_post.global_position, a, b) * _post_side
		if clearance > _post.radius * 0.6:
			_post = null
		return
	for post: RopePost in _posts:
		if not _is_reachable(post) or not _crosses(post, a, b):
			continue
		_post = post
		# Cột nằm bên nào ở khung trước là bên dây quệt vào
		var side := _signed_distance(post.global_position, _last_a, _last_b)
		_post_side = 1.0 if side >= 0.0 else -1.0
		snagged.emit(post)
		return


## Cột sụp theo phiến đất thì hết vướng
func _is_reachable(post: RopePost) -> bool:
	return absf(post.global_position.y - fox_a.global_position.y) < POST_HEIGHT_TOLERANCE


func _crosses(post: RopePost, a: Vector3, b: Vector3) -> bool:
	var center := _flat(post.global_position)
	var closest := Geometry3D.get_closest_point_to_segment(center, _flat(a), _flat(b))
	if closest.distance_to(center) > post.radius * 0.5:
		return false
	return not closest.is_equal_approx(_flat(a)) and not closest.is_equal_approx(_flat(b))


func _signed_distance(point: Vector3, a: Vector3, b: Vector3) -> float:
	var line := _flat(b - a)
	return line.cross(_flat(point - a)).y / maxf(line.length(), EPSILON)


func _sweep(delta: float) -> void:
	if fox_a.is_off_ground() and fox_b.is_off_ground():
		return
	var velocity_a := _get_sweep_velocity(fox_a, _last_a, delta)
	var velocity_b := _get_sweep_velocity(fox_b, _last_b, delta)
	for target: RopeTarget in _targets:
		if not target.enabled:
			continue
		if _post:
			_sweep_segment(target, fox_a.global_position, _post.global_position, velocity_a, Vector3.ZERO)
			_sweep_segment(target, _post.global_position, fox_b.global_position, Vector3.ZERO, velocity_b)
		else:
			_sweep_segment(target, fox_a.global_position, fox_b.global_position, velocity_a, velocity_b)


## Cáo của máy khác thì lấy vận tốc được gửi sang: vị trí hiện của nó có lúc được nắn, không phải đang lia dây
func _get_sweep_velocity(fox: TwoFox, last: Vector3, delta: float) -> Vector3:
	return _flat(fox.global_position - last) / delta if fox.is_local else _flat(fox.velocity)


func _sweep_segment(target: RopeTarget, a: Vector3, b: Vector3, velocity_a: Vector3, velocity_b: Vector3) -> void:
	if tension < settings.sweep_min_tension:
		return
	var from := _flat(a)
	var line := _flat(b) - from
	var center := _flat(target.global_position)
	var t := clampf((center - from).dot(line) / maxf(line.length_squared(), EPSILON), 0.0, 1.0)
	# Sát hai đầu dây là người cáo chứ không phải dây
	if t < 0.04 or t > 0.96:
		return
	var offset := center - (from + line * t)
	var depth := target.radius + settings.thickness - offset.length()
	if depth <= 0.0:
		return
	var normal := offset.normalized()
	if normal.is_zero_approx():
		normal = line.cross(Vector3.UP).normalized()
	target.touched.emit(normal, velocity_a.lerp(velocity_b, t).dot(normal), depth)


func _search_wall(from: Vector3) -> Dictionary:
	var best := {}
	var best_distance := INF
	for i in LEDGE_SEARCH_RAYS:
		var direction := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / LEDGE_SEARCH_RAYS)
		var hit := _ray(from, from + direction * LEDGE_SEARCH_RANGE)
		if not hit.is_empty() and from.distance_to(hit.position) < best_distance:
			best_distance = from.distance_to(hit.position)
			best = hit
	return best


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	if from.is_equal_approx(to):
		return {}
	var query := PhysicsRayQueryParameters3D.create(from, to, WORLD_MASK)
	return get_world_3d().direct_space_state.intersect_ray(query)


func _on_hang_started(fox: TwoFox) -> void:
	rescue_needed.emit(get_partner(fox), fox)


static func _flat(value: Vector3) -> Vector3:
	return Vector3(value.x, 0.0, value.z)


static func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
