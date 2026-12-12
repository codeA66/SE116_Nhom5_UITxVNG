class_name AimShapePoint
extends AimShape
## Chọn điểm rơi (chiêu cuối charm, Mưa hỏa tiễn): vòng tròn ở điểm kéo, có thể kèm dải chạy tiếp từ điểm đó ra xa
## cáo (đường lửa của Mưa hỏa tiễn chạy thẳng từ cáo qua điểm đầu).

@export_range(0.05, 20.0, 0.05) var target_radius: float = 0.7
## Dải chạy tiếp từ điểm đích (m); 0 = chỉ có vòng tròn
@export_range(0.0, 60.0, 0.05) var trail_length: float = 0.0
@export_range(0.05, 20.0, 0.05) var trail_width: float = 2.0


func uses_point() -> bool:
	return true


func write(material: ShaderMaterial, point: Vector2, direction: Vector2, range_radius: float) -> float:
	var extent := super(material, point, direction, range_radius)
	material.set_shader_parameter(&"disc_center", point)
	material.set_shader_parameter(&"disc_radius", target_radius)
	extent = maxf(extent, point.length() + target_radius)
	if trail_length > 0.0:
		# Đường chạy ra xa cáo; điểm sát chân thì theo hướng đang nhìn
		var away := point.normalized() if point.length() > 0.05 else direction
		material.set_shader_parameter(&"band_origin", point)
		material.set_shader_parameter(&"band_dir", away)
		material.set_shader_parameter(&"band_start", 0.0)
		material.set_shader_parameter(&"band_length", trail_length)
		material.set_shader_parameter(&"band_w0", trail_width)
		material.set_shader_parameter(&"band_w1", trail_width)
		material.set_shader_parameter(&"arrow", 1.0)
		extent = maxf(extent, point.length() + trail_length + trail_width)
	return extent
