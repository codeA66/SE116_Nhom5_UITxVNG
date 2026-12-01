class_name UpgradeEffect
extends Resource
## Mỗi effect đóng góp theo cấp hiện tại để có thể áp lại khi đổi khu hoặc nạp hồ sơ.


func is_valid() -> bool:
	return false


func collect_stat_bonuses(_level: int, _totals: Dictionary[StringName, float]) -> void:
	pass


func get_notch_bonus(_level: int) -> int:
	return 0
