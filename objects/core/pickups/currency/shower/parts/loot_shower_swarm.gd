class_name LootShowerSwarm
extends Node3D
## Đàn viên tiền của một trận mưa: tính đường bay và vẽ cả đàn bằng ba MultiMesh (thân, quầng, vệt), nên 40 viên cũng chỉ
## tốn ba lượt vẽ. Chỉ lo chuyển động và hình; lúc nào phun, lúc nào hút do LootShower quyết.
## Mảng cấp phát một lần trong setup(), không tạo gì thêm mỗi frame.

signal landed(index: int)
signal arrived(index: int)

enum Flight { WAITING, FLYING, BOUNCING, RESTING, HOMING, GONE }

## Lớp va chạm "World"
const FLOOR_MASK: int = 1
const GOLDEN_ANGLE: float = 2.39996
const CULL_REACH: float = 60.0
const HIDDEN := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)

## Tia sáng loé trên thân tắt dần trong bấy nhiêu giây
@export_range(0.01, 2.0, 0.01) var glint_time: float = 0.3
@export_range(0.0, 1.0, 0.005) var trail_seconds: float = 0.11
@export_range(0.0, 10.0, 0.05) var trail_max: float = 3.6
## Bề ngang vệt so với đốm hồn: mảnh như tia sáng, dày quá thì thành dải giấy
@export_range(0.05, 2.0, 0.01) var trail_width: float = 0.7
@export_range(0.0, 10.0, 0.05) var halo_scale: float = 3.6
## Mỗi đốm lâu lâu tự bừng lên một cái (giây giữa hai lần), lệch nhau nên cả đám như đang thở
@export_range(0.1, 10.0, 0.05, "suffix:s") var twinkle_gap: float = 1.6
@export_range(0.02, 1.0, 0.01, "suffix:s") var twinkle_time: float = 0.5
## Độ cao so với sàn chênh quá mức này thì coi như rơi ra ngoài sân
@export_range(0.1, 5.0, 0.1) var floor_tolerance: float = 1.2

var _data: LootShowerData
var _count: int = 0
var _state: PackedByteArray
var _age: PackedFloat32Array
var _delay: PackedFloat32Array
var _span: PackedFloat32Array
var _apex: PackedFloat32Array
var _size: PackedFloat32Array
var _glint: PackedFloat32Array
var _bend: PackedFloat32Array
var _hover: PackedFloat32Array
var _from: PackedVector3Array
var _land: PackedVector3Array
var _at: PackedVector3Array
var _last: PackedVector3Array
var _order: PackedInt32Array
var _clock: float = 0.0
var _hue: Color

@onready var _orbs: MultiMeshInstance3D = $Orbs
@onready var _halos: MultiMeshInstance3D = $Halos
@onready var _trails: MultiMeshInstance3D = $Trails


func setup(data: LootShowerData, color: Color, count: int) -> void:
	_data = data
	# Màu của từng viên đi thẳng vào shader, Godot không tự đổi sang không gian tuyến tính
	var hue: Color = color.srgb_to_linear()
	_hue = hue
	_count = maxi(count, 1)
	_state.resize(_count)
	_age.resize(_count)
	_delay.resize(_count)
	_span.resize(_count)
	_apex.resize(_count)
	_size.resize(_count)
	_glint.resize(_count)
	_bend.resize(_count)
	_hover.resize(_count)
	_from.resize(_count)
	_land.resize(_count)
	_at.resize(_count)
	_last.resize(_count)
	_order.resize(_count)
	for part: MultiMeshInstance3D in [_orbs, _halos, _trails]:
		part.multimesh.instance_count = _count
		for index: int in _count:
			part.multimesh.set_instance_transform(index, HIDDEN)
			part.multimesh.set_instance_color(index, hue)


## Tính sẵn chỗ rơi của mọi viên. Viên nào trúng tường hay ra ngoài mép sàn thì kéo dần về phía tâm mưa
func plan(origin: Vector3, center: Vector3) -> void:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var bounds := AABB(center - Vector3.ONE * CULL_REACH, Vector3.ONE * CULL_REACH * 2.0)
	for part: MultiMeshInstance3D in [_orbs, _halos, _trails]:
		part.custom_aabb = bounds
	for index: int in _count:
		# Ngẫu nhiên hẳn, dày ở gần và thưa dần ra xa: rải đều tăm tắp thành vòng thì trông như xếp tay
		var radius: float = lerpf(_data.land_radius.x, _data.land_radius.y, pow(randf(), 0.8))
		var side: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, GOLDEN_ANGLE * float(index) + randf_range(-0.8, 0.8))
		_from[index] = origin + Vector3.UP * 0.7
		_land[index] = _find_floor(space, center, side * radius)
		_at[index] = _from[index]
		_last[index] = _from[index]
		_state[index] = Flight.WAITING
		_age[index] = 0.0
		_glint[index] = 0.0
		# Các đợt cách đều nhau, trong một đợt các viên lệch nhau chút cho tự nhiên
		var pulse: int = index % maxi(_data.pulses, 1)
		_delay[index] = _data.spray_time * float(pulse) / float(maxi(_data.pulses - 1, 1)) + randf_range(0.0, 0.05)
		_span[index] = randf_range(_data.flight_time.x, _data.flight_time.y)
		_apex[index] = randf_range(_data.apex_height.x, _data.apex_height.y)
		# Đa số nhỏ, lác đác vài đốm to
		_size[index] = lerpf(_data.piece_size.x, _data.piece_size.y, pow(randf(), 2.2))
		_hover[index] = randf_range(_data.hover_height.x, _data.hover_height.y)
		_bend[index] = randf_range(0.35, 1.0) * (1.0 if index % 2 == 0 else -1.0)


## Mọi viên đã nằm yên
func is_settled() -> bool:
	for index: int in _count:
		if _state[index] < Flight.RESTING:
			return false
	return true


## Thứ tự hút: gần người chơi trước, viên cuối luôn sau cùng
func get_pull_order(chest: Vector3) -> PackedInt32Array:
	var keys: Array[int] = []
	for index: int in _count - 1:
		keys.append(index)
	keys.sort_custom(func(a: int, b: int) -> bool: return _at[a].distance_squared_to(chest) < _at[b].distance_squared_to(chest))
	for slot: int in keys.size():
		_order[slot] = keys[slot]
	_order[_count - 1] = _count - 1
	return _order


func send_home(index: int) -> void:
	if _state[index] == Flight.GONE or _state[index] == Flight.HOMING:
		return
	_state[index] = Flight.HOMING
	_age[index] = 0.0
	_from[index] = _at[index]
	_span[index] = _data.finale_home_time if index == _count - 1 else _data.home_time
	_glint[index] = 1.0


## Cả đàn loé sáng một lần
func glint_all() -> void:
	for index: int in _count:
		_glint[index] = 1.0


func position_of(index: int) -> Vector3:
	return _at[index]


func advance(delta: float, chest: Vector3) -> void:
	_clock += delta
	var camera: Camera3D = get_viewport().get_camera_3d()
	var view: Basis = camera.global_basis if camera != null else Basis.IDENTITY
	for index: int in _count:
		_move(index, delta, chest)
		_draw(index, delta, view)


func _move(index: int, delta: float, chest: Vector3) -> void:
	_age[index] += delta
	_last[index] = _at[index]
	var t: float = 0.0
	match _state[index]:
		Flight.WAITING:
			if _age[index] >= _delay[index]:
				_enter(index, Flight.FLYING, _age[index] - _delay[index])
		Flight.FLYING:
			t = minf(_age[index] / maxf(_span[index], 0.01), 1.0)
			var goal: Vector3 = _land[index] + Vector3.UP * 0.12
			_at[index] = _from[index].lerp(goal, t) + Vector3.UP * _apex[index] * 4.0 * t * (1.0 - t)
			if t >= 1.0:
				_enter(index, Flight.BOUNCING, 0.0)
				_glint[index] = 1.0
				landed.emit(index)
		Flight.BOUNCING:
			t = minf(_age[index] / maxf(_data.bounce_time, 0.01), 1.0)
			_at[index] = _land[index] + Vector3.UP * lerpf(0.12, _hover[index], smoothstep(0.0, 1.0, t)) + Vector3.UP * _data.bounce_height * 4.0 * t * (1.0 - t)
			if t >= 1.0:
				_enter(index, Flight.RESTING, 0.0)
		Flight.RESTING:
			_at[index] = _land[index] + Vector3.UP * (_hover[index] + sin(_age[index] * (1.6 + 0.7 * absf(_bend[index])) + float(index)) * 0.14)
		Flight.HOMING:
			t = minf(_age[index] / maxf(_span[index], 0.01), 1.0)
			_at[index] = _home_path(index, t, chest)
			if t >= 1.0:
				_state[index] = Flight.GONE
				arrived.emit(index)


## Nhún ngược ra một chút rồi lao vào: điểm cuối là chỗ người chơi đang đứng nên chạy đi đâu cũng tới
func _home_path(index: int, t: float, chest: Vector3) -> Vector3:
	var start: Vector3 = _from[index]
	var way: Vector3 = chest - start
	var flat := Vector3(way.x, 0.0, way.z)
	var side: Vector3 = flat.normalized().cross(Vector3.UP) if flat.length_squared() > 0.01 else Vector3.RIGHT
	var bend: Vector3 = start - flat * 0.18 + (Vector3.UP + side * _bend[index]) * _data.home_arc
	var u: float = t * t * (1.6 - 0.6 * t)
	return start.lerp(bend, u).lerp(bend.lerp(chest, u), u)


func _enter(index: int, state: Flight, age: float) -> void:
	_state[index] = state
	_age[index] = age


func _draw(index: int, delta: float, view: Basis) -> void:
	_glint[index] = maxf(_glint[index] - delta / maxf(glint_time, 0.01), 0.0)
	var state: int = _state[index]
	if state == Flight.WAITING or state == Flight.GONE:
		_orbs.multimesh.set_instance_transform(index, HIDDEN)
		_halos.multimesh.set_instance_transform(index, HIDDEN)
		_trails.multimesh.set_instance_transform(index, HIDDEN)
		return
	var size: float = _size[index]
	if state == Flight.FLYING:
		size *= clampf(_age[index] / 0.1, 0.1, 1.0)
	elif state == Flight.HOMING:
		size *= lerpf(1.0, 0.65, _age[index] / maxf(_span[index], 0.01))
	var at: Vector3 = _at[index]
	_orbs.multimesh.set_instance_transform(index, Transform3D(Basis.from_scale(Vector3.ONE * size * (1.0 + 0.22 * _glint[index])), at))
	_orbs.multimesh.set_instance_custom_data(index, Color(_glint[index], 0.0, 0.0, 0.0))
	var bloom: float = maxf(_twinkle(index), _glint[index])
	_halos.multimesh.set_instance_color(index, Color(_hue, bloom))
	var halo: float = size * halo_scale * (1.0 + 0.3 * bloom)
	_halos.multimesh.set_instance_custom_data(index, Color(size / halo, 0.0, 0.0, 0.0))
	_halos.multimesh.set_instance_transform(index, Transform3D(Basis(view.x * halo, view.y * halo, view.z * halo), at))
	_draw_trail(index, at, size, delta, view)


## 0 hầu hết thời gian, bừng lên rồi tắt nhanh theo nhịp riêng của từng viên
func _twinkle(index: int) -> float:
	var gap: float = twinkle_gap * (0.8 + 0.4 * fposmod(float(index) * 0.618, 1.0))
	var t: float = fposmod(_clock + float(index) * 0.37, gap) / twinkle_time
	return sin(PI * t) if t < 1.0 else 0.0


func _draw_trail(index: int, at: Vector3, size: float, delta: float, view: Basis) -> void:
	var speed: Vector3 = (at - _last[index]) / maxf(delta, 0.0001)
	var length: float = minf(speed.length() * trail_seconds, trail_max)
	if length < size * 0.5 or _state[index] == Flight.RESTING:
		_trails.multimesh.set_instance_transform(index, HIDDEN)
		return
	var along: Vector3 = speed.normalized()
	var across: Vector3 = along.cross(view.z)
	if across.length_squared() < 0.0001:
		_trails.multimesh.set_instance_transform(index, HIDDEN)
		return
	across = across.normalized()
	var ribbon := Basis(along * length, across * size * trail_width, along.cross(across))
	_trails.multimesh.set_instance_transform(index, Transform3D(ribbon, at - along * length * 0.5))


func _find_floor(space: PhysicsDirectSpaceState3D, center: Vector3, offset: Vector3) -> Vector3:
	for pull: float in [1.0, 0.7, 0.4]:
		var spot: Vector3 = center + offset * pull
		var eye: Vector3 = center + Vector3.UP
		var wall := PhysicsRayQueryParameters3D.create(eye, spot + Vector3.UP, FLOOR_MASK)
		if not space.intersect_ray(wall).is_empty():
			continue
		var down := PhysicsRayQueryParameters3D.create(spot + Vector3.UP, spot + Vector3.DOWN * 3.0, FLOOR_MASK)
		var hit: Dictionary = space.intersect_ray(down)
		if not hit.is_empty() and absf((hit.position as Vector3).y - center.y) <= floor_tolerance:
			return hit.position
	return center + offset * 0.25
