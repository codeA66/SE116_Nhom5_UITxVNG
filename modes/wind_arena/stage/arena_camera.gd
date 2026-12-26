class_name ArenaCamera
extends SharedCamera
## Sân gọn trong một khung hình: camera gần như đứng yên, chỉ nhích nhẹ theo các cáo.

@export var center: Vector3 = Vector3.ZERO
## 0 = đứng yên giữa sân, 1 = bám sát các cáo
@export_range(0.0, 1.0, 0.01) var follow_ratio: float = 0.3


func _middle() -> Vector3:
	var sum := Vector3.ZERO
	var count := 0
	for fox: ArenaFox in foxes:
		if fox.is_present:
			sum += fox.get_global_transform_interpolated().origin
			count += 1
	if count == 0:
		return center
	sum /= count
	sum.y = center.y
	return center.lerp(sum, follow_ratio)
