class_name SoulSteps
extends RefCounted
## Chuỗi động tác nối nhau của một linh hồn, dựng trên một tween: tween bị thay thì cả chuỗi dừng gọn. Mỗi nghề (SoulTrade)
## chỉ ghép các bước ở đây lại. Chuỗi lặp thì phải kết thúc đúng chỗ đứng ban đầu, người thẳng lại.
## Toạ độ nhận vào là toạ độ thế giới; hướng quay tính lúc chạy tới nên lặp bao nhiêu vòng cũng không quay ngược.

const HEAD_TURN: float = 0.22
const MIN_TIME: float = 0.05

var tween: Tween
var soul: LatecomerSoul

var _at: Vector3
var _yaw_from: float = 0.0


func _init(owner: LatecomerSoul, steps: Tween) -> void:
	soul = owner
	tween = steps
	_at = owner.position


func wait(time: float) -> SoulSteps:
	tween.tween_interval(maxf(time, MIN_TIME))
	return self


func run(action: Callable) -> SoulSteps:
	tween.tween_callback(action)
	return self


## Đang dở tay việc gì cũng đứng thẳng lại, chân chạm sàn (ground = độ cao trong toạ độ của cha)
func settle(ground: float, time: float) -> SoulSteps:
	_at.y = ground
	tween.tween_property(soul, ^"position:y", ground, maxf(time, MIN_TIME))
	tween.parallel().tween_property(soul, ^"rotation:x", 0.0, maxf(time, MIN_TIME))
	tween.parallel().tween_property(soul, ^"rotation:z", 0.0, maxf(time, MIN_TIME))
	return self


func turn_to(point: Vector3, time: float = 0.3) -> SoulSteps:
	tween.tween_callback(_mark_yaw)
	tween.tween_method(_turn.bind(_yaw_toward(point)), 0.0, 1.0, maxf(time, MIN_TIME)).set_trans(Tween.TRANS_SINE)
	return self


## Lướt tới point, mặt nhìn theo hướng đi, gấu áo kéo lê. Dừng hẳn thì gọi halt()
func go(point: Vector3, speed: float) -> SoulSteps:
	var stop: Vector3 = _local(point)
	stop.y = _at.y
	var length: float = _at.distance_to(stop)
	if length < 0.01:
		return self
	var time: float = maxf(length / maxf(speed, 0.1), MIN_TIME)
	var yaw: float = _yaw_toward(point)
	tween.tween_callback(_mark_yaw)
	tween.tween_property(soul, ^"position", stop, time)
	tween.parallel().tween_method(_turn.bind(yaw), 0.0, 1.0, minf(HEAD_TURN, time))
	tween.parallel().tween_property(soul, ^"drift", 1.0, minf(HEAD_TURN, time))
	_at = stop
	return self


func halt(time: float = 0.2) -> SoulSteps:
	return then(soul, ^"drift", 0.0, time)


## Cúi tới (dương) hay ngả ra sau (âm); 0 = đứng thẳng
func lean(angle: float, time: float) -> SoulSteps:
	return then(soul, ^"rotation:x", angle, time)


## Nghiêng sang bên; 0 = đứng thẳng
func tilt(angle: float, time: float) -> SoulSteps:
	return then(soul, ^"rotation:z", angle, time)


func hop(height: float, time: float) -> SoulSteps:
	tween.tween_property(soul, ^"position:y", _at.y + height, time * 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(soul, ^"position:y", _at.y, time * 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	return self


## Hạ thấp người xuống depth mét so với lúc đứng; 0 = đứng dậy
func sink(depth: float, time: float) -> SoulSteps:
	return then(soul, ^"position:y", _at.y - depth, time)


func then(node: Node, path: NodePath, value: Variant, time: float) -> SoulSteps:
	tween.tween_property(node, path, value, maxf(time, MIN_TIME)).set_trans(Tween.TRANS_SINE)
	return self


## Cùng lúc với bước ngay trước
func also(node: Node, path: NodePath, value: Variant, time: float) -> SoulSteps:
	tween.parallel().tween_property(node, path, value, maxf(time, MIN_TIME)).set_trans(Tween.TRANS_SINE)
	return self


func _local(point: Vector3) -> Vector3:
	return soul.get_parent_node_3d().to_local(point)


func _yaw_toward(point: Vector3) -> float:
	var way: Vector3 = _local(point) - _at
	return atan2(way.x, way.z)


func _mark_yaw() -> void:
	_yaw_from = soul.rotation.y


func _turn(weight: float, yaw: float) -> void:
	soul.rotation.y = lerp_angle(_yaw_from, yaw, weight)
