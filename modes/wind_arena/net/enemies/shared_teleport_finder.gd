class_name SharedTeleportFinder
extends TeleportPointFinder
## Chỗ hiện ra đã chốt trước từ lúc bắt đầu biến mất, để tin kịp tới máy kia trước khi cần.

## INF = chưa chốt
var point: Vector3 = Vector3.INF


func copy_from(source: TeleportPointFinder) -> void:
	hover_height = source.hover_height
	leash_range = source.leash_range
	muzzle_height = source.muzzle_height
	target_height = source.target_height


func choose(around: Vector3, home: Vector3, current: Vector3, data: TeleportData) -> Vector3:
	point = super.find_point(around, home, current, data)
	return point


func find_point(_around: Vector3, _home: Vector3, current: Vector3, _data: TeleportData) -> Vector3:
	return point if point.is_finite() else current
