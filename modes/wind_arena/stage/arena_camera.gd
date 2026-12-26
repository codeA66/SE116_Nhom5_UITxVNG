class_name ArenaCamera
extends SharedCamera
## Nhìn về giữa đội, nhích theo các cáo. Sân rộng hơn khung hình một chút nên cáo của máy này luôn được ưu tiên:
## cả đội ở góc đối diện thì camera vẫn không bỏ người chơi ra ngoài khung.

@export var center: Vector3 = Vector3.ZERO
## 0 = đứng yên giữa sân, 1 = bám sát các cáo
@export_range(0.0, 1.0, 0.01) var follow_ratio: float = 0.3
## Cáo của máy này cách giữa khung hình xa nhất bấy nhiêu mét: x = ngang, y = dọc sân
@export var keep_in_view: Vector2 = Vector2(9.0, 6.0)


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
	return _keep_own_foxes(center.lerp(sum, follow_ratio))


## Hai người chung một máy mà đứng quá xa nhau thì không giữ được cả hai: nhìn vào giữa hai con
func _keep_own_foxes(point: Vector3) -> Vector3:
	var low := Vector3.INF
	var high := -Vector3.INF
	for fox: ArenaFox in foxes:
		if fox.is_present and fox.is_local:
			var at := fox.get_global_transform_interpolated().origin
			low = low.min(at)
			high = high.max(at)
	if low.x > high.x:
		return point
	point.x = _keep_axis(point.x, low.x, high.x, keep_in_view.x)
	point.z = _keep_axis(point.z, low.z, high.z, keep_in_view.y)
	return point


func _keep_axis(value: float, low: float, high: float, margin: float) -> float:
	if high - low > margin * 2.0:
		return (low + high) * 0.5
	return clampf(value, high - margin, low + margin)
