class_name SlashWave
extends EnemyProjectile
## Lưỡi sóng chém của chồn tuyết: bay vòng cung theo ArcProjectileSkillData, va vật / player thì nổ,
## tới điểm đã chốt thì tan. Tính vị trí theo tham số t để tốc độ không phụ thuộc frame.

## Số đoạn xấp xỉ độ dài cung (chỉ tính một lần lúc bắn)
const LENGTH_STEPS := 8
## Quãng tối thiểu (m) khi bắn không có mục tiêu
const MIN_TRAVEL := 0.05
## Thời gian bay tối thiểu (s): đích sát miệng vẫn có ít nhất một frame bay
const TICK_FLOOR := 0.02

## Điểm đích đã chốt lúc bắn (world)
var destination: Vector3
var _origin: Vector3
var _control: Vector3
var _travel_time: float = 0.0
var _t: float = 0.0


func launch(skill: ProjectileSkillData, at: Vector3, direction: Vector3, source: WildEnemy, target: Node3D) -> void:
	super(skill, at, direction, source, target)
	var arc := skill as ArcProjectileSkillData
	assert(arc != null, "SlashWave cần ArcProjectileSkillData")
	_origin = at
	if is_instance_valid(target):
		destination = target.global_position + Vector3.UP * arc.aim_height
	else:
		destination = at + direction.normalized() * maxf(arc.wave_speed * arc.flight_lifetime, MIN_TRAVEL)
	var chord: Vector3 = destination - at
	var flat: Vector3 = Vector3(chord.x, 0.0, chord.z)
	if flat.length_squared() < 0.0001:
		flat = Vector3(direction.x, 0.0, direction.z)
	var right: Vector3 = flat.normalized().cross(Vector3.UP) if flat.length_squared() > 0.0 else Vector3.ZERO
	# Đỉnh cung của Bézier bậc 2 lệch đúng nửa độ lệch điểm điều khiển: nhân 2 để arc_bulge là độ lệch thật
	_control = at + chord * 0.5 + right * (arc.arc_side * arc.arc_bulge * chord.length() * 2.0)
	_travel_time = maxf(_arc_length() / maxf(arc.wave_speed, 0.1), TICK_FLOOR)
	# Lưới an toàn của lớp cha: chỉ chạm khi bị kẹt, bình thường tan ở đích trước
	_flight_lifetime = _travel_time + 1.0
	_t = 0.0


func _physics_process(delta: float) -> void:
	if phase != Phase.FLIGHT or delta <= 0.0:
		super(delta)
		return
	_t = minf(_t + delta / _travel_time, 1.0)
	_velocity = (_point(_t) - global_position) / delta
	if _velocity.length_squared() > 0.0001:
		visual.look_at(global_position + _velocity, Vector3.UP, true)
	super(delta)
	# Lớp cha đã dời tới điểm cuối mà chưa va gì: tan tại đích
	if _t >= 1.0 and phase == Phase.FLIGHT:
		_begin_burst(Color(0.65, 0.9, 1.0))



func _point(t: float) -> Vector3:
	var u: float = 1.0 - t
	return _origin * (u * u) + _control * (2.0 * u * t) + destination * (t * t)


func _arc_length() -> float:
	var total: float = 0.0
	var previous: Vector3 = _origin
	for i: int in range(1, LENGTH_STEPS + 1):
		var p: Vector3 = _point(float(i) / LENGTH_STEPS)
		total += p.distance_to(previous)
		previous = p
	return total
