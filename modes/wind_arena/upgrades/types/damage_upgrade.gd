class_name DamageUpgrade
extends ArenaUpgrade
## Chém mạnh thêm. Có điều kiện riêng thì kế thừa và ghi đè applies().

const ANY_STRIKE := -1

## 0.5 = +50%, 1 = gấp đôi. Nhiều nâng cấp thì cộng lại chứ không nhân lên
@export_range(0.0, 10.0, 0.05) var bonus: float = 0.0
@export_range(0.0, 10.0, 0.1) var knockback_scale: float = 1.0
## Chỉ tính cho nhát thứ mấy trong chuỗi (từ 0)
@export var strike_index: int = ANY_STRIKE


func applies(_fox: ArenaFox) -> bool:
	return true


func get_damage_bonus(fox: ArenaFox, info: DamageInfo) -> float:
	return bonus if _matches(fox, info) else 0.0


func get_knockback_scale(fox: ArenaFox, info: DamageInfo) -> float:
	return knockback_scale if _matches(fox, info) else 1.0


func _matches(fox: ArenaFox, info: DamageInfo) -> bool:
	return (strike_index == ANY_STRIKE or fox.tuning.strikes.find(info.attack) == strike_index) and applies(fox)
