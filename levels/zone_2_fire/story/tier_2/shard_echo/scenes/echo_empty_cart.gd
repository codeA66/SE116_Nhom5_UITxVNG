class_name EchoEmptyCart
extends ShardEcho
## Mảnh ở phòng Lửa Ma: mỏ đã hết quặng. Con voi vẫn kéo xe về như mọi ngày, ông gọi voi nhìn vào trong: xe trống không.
## Con voi không hiểu, chỉ đứng chờ.

@export var elephant: ElephantShade
@export var caller: ElephantCaller
@export var cart: Node3D
@export var wheels: Array[Node3D] = []
@export_range(0.05, 2.0, 0.01, "suffix:m") var wheel_radius: float = 0.74
## Chỗ voi dừng xe
@export var stop: Marker3D
## Chỗ ông đứng nhìn vào xe
@export var look_in: Marker3D
@export_range(0.05, 5.0, 0.05, "suffix:s") var fade_time: float = 0.7
@export_range(0.0, 60.0, 1.0, "radians_as_degrees") var look_angle: float = deg_to_rad(22.0)
@export_range(0.0, 5.0, 0.05, "suffix:s") var look_time: float = 0.9


func _play() -> void:
	var way: float = elephant.global_position.distance_to(stop.global_position)
	elephant.appear(fade_time)
	_fade_cart(1.0, 0.0, fade_time)
	caller.rise(stop.global_position)
	caller.called = 0.0
	var walk: Tween = elephant.walk_to(stop.global_position)
	var spin: float = way / wheel_radius
	for wheel: Node3D in wheels:
		create_tween().tween_property(wheel, ^"rotation:x", spin, way / elephant.walk_speed).set_trans(Tween.TRANS_SINE)
	# Ông đi ra đón ở đuôi xe trong lúc xe còn đang lăn
	await _pause(caller.rise_time)
	caller.walk_to([look_in.global_position])
	if walk.is_running():
		await walk.finished
	await caller.face(cart.global_position).finished
	caller.bow(look_angle, 0.4, look_time)
	await _pause(0.4 + look_time)
	elephant.call_out()
	caller.face(elephant.global_position)
	await _pause(look_time)
	elephant.vanish(fade_time * 2.0)
	_fade_cart(0.0, 1.0, fade_time * 2.0)
	caller.depart()
	await _pause(maxf(fade_time * 2.0, caller.leave_time) + 0.1)


func _fade_cart(from: float, to: float, time: float) -> void:
	create_tween().tween_method(_set_cart_fade, from, to, time)


func _set_cart_fade(value: float) -> void:
	for part: MeshInstance3D in cart.find_children("*", "MeshInstance3D", true, false):
		part.set_instance_shader_parameter(MemoryShade.FADE, value)
