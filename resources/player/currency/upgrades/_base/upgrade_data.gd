class_name UpgradeData
extends Resource
## Mỗi mức giá tương ứng với cấp tiếp theo, bắt đầu mua từ cấp 0.

@export var id: StringName
@export var display_name: String
@export_multiline var description: String
## Lời người bán nói về món này (hiện trong thẻ chi tiết); trống = không hiện
@export_multiline var flavor: String
## Lời khi đã đầy cấp; trống = dùng lời mặc định của màn nâng cấp
@export_multiline var maxed_flavor: String
@export var icon: Texture2D
@export var display_order: int
@export var costs: Array[int] = []
@export var effect: UpgradeEffect


func is_valid() -> bool:
	return not id.is_empty() and not costs.is_empty() and effect != null and effect.is_valid()


func get_max_level() -> int:
	return costs.size()


func cost_at(level: int) -> int:
	if not is_valid() or level < 0 or level >= costs.size():
		return -1
	return costs[level]
