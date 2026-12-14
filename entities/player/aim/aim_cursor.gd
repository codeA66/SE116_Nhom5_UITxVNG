class_name AimCursor
extends RefCounted
## Đổi độ lệch kéo trên màn hình (nút ngắm cảm ứng, dài tối đa 1) thành hướng / điểm trên mặt đất, theo đúng hướng
## người chơi nhìn thấy: kéo sang phải màn hình = về phía phải camera, kéo lên = về phía trước camera.


## Hướng ngang ứng với độ lệch màn hình; dài bằng độ dài offset (camera right và forward vuông góc trên mặt đất)
static func ground_direction(camera: Camera3D, offset: Vector2) -> Vector3:
	var basis := camera.global_basis
	var right := Vector3(basis.x.x, 0.0, basis.x.z).normalized()
	var forward := Vector3(-basis.z.x, 0.0, -basis.z.z)
	# Camera nhìn thẳng xuống thì trục z không còn thành phần ngang: phía trên màn hình là trục y của camera
	if forward.length_squared() < 0.0001:
		forward = Vector3(basis.y.x, 0.0, basis.y.z)
	forward = forward.normalized()
	return right * offset.x - forward * offset.y


## Điểm đích cùng độ cao với origin. Kéo trong vùng chết (chạm nhanh) thì lấy theo hướng dự phòng (hướng đang nhìn),
## cách tap_ratio * tầm
static func ground_point(camera: Camera3D, origin: Vector3, offset: Vector2, aim_range: float, fallback: Vector3,
		deadzone: float, tap_ratio: float) -> Vector3:
	if offset.length() < deadzone:
		var flat := Vector3(fallback.x, 0.0, fallback.z)
		if flat.length_squared() < 0.0001:
			flat = ground_direction(camera, Vector2.UP)
		return origin + flat.normalized() * aim_range * tap_ratio
	return origin + ground_direction(camera, offset.limit_length(1.0)) * aim_range
