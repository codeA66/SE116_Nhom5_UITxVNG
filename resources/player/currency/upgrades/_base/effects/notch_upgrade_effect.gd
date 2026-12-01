class_name NotchUpgradeEffect
extends UpgradeEffect
## Tách số ô mua được khỏi chỉ số gốc để save cũ vẫn giữ cách tính ban đầu.

@export var amount_per_level: int = 1


func is_valid() -> bool:
	return amount_per_level > 0


func get_notch_bonus(level: int) -> int:
	return maxi(level, 0) * amount_per_level if is_valid() else 0
