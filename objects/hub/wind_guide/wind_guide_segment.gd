extends Path3D
## Các đoạn nối tiếp dùng chung một đàn lá nên không có hạt mới sinh ở mối nối.

@export_group("Đường bay")
@export_range(0.1, 10.0) var duration: float = 1.0
@export_range(0.0, 2.0) var end_spread: float = 1.0

var _length: float


func _ready() -> void:
	_length = curve.get_baked_length()


func place(particle: MeshInstance3D, t: float, phase: float, spread: float, streak: bool, size: float) -> void:
	var distance: float = t * _length
	var center: Vector3 = curve.sample_baked(distance, true)
	var radius: float = lerpf(spread, end_spread, t)
	var offset: Vector3 = Vector3(sin(phase), 0.42 * cos(phase * 1.7), cos(phase)) * radius
	var orientation: Basis
	if streak:
		var tangent: Vector3 = curve.sample_baked(minf(distance + 0.1, _length), true) - curve.sample_baked(maxf(distance - 0.1, 0.0), true)
		orientation = Basis.looking_at(tangent.normalized(), Vector3.UP)
		var thickness: float = 0.105
		orientation = orientation.scaled_local(Vector3(thickness, thickness, minf(3.4, _length * 0.17)))
	else:
		orientation = Basis.from_euler(Vector3(phase, phase * 1.3, phase * 0.6))
	particle.transform = transform * Transform3D(orientation.scaled(Vector3.ONE * size), center + offset)
