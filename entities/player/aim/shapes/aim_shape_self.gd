class_name AimShapeSelf
extends AimShape
## Vùng tròn quanh chính cáo (Băng giá): không kéo hướng, chỉ cho thấy chiêu phủ tới đâu.

@export_range(0.1, 40.0, 0.1) var radius: float = 6.0


func write(material: ShaderMaterial, point: Vector2, direction: Vector2, range_radius: float) -> float:
	var extent := super(material, point, direction, range_radius)
	material.set_shader_parameter(&"disc_center", Vector2.ZERO)
	material.set_shader_parameter(&"disc_radius", radius)
	return maxf(extent, radius)
