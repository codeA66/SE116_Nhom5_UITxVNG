class_name RewardEntry
extends Resource
## Một dòng của phần thưởng: hiệu ứng (dùng lại UpgradeEffect, tính ở cấp 1) + chữ và icon hiện trên màn nhận thưởng.

@export var title: String = ""
@export var icon: Texture2D
@export var effect: UpgradeEffect
## Icon bay tới Control đầu tiên trong group này trên HUD khi đóng màn (trống = không bay)
@export var hud_target_group: StringName


func is_valid() -> bool:
	return effect != null and effect.is_valid()
