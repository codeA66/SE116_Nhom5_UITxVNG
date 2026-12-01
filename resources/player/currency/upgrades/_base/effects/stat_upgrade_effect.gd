class_name StatUpgradeEffect
extends UpgradeEffect
## Cộng theo tên chỉ số để nhiều nâng cấp có thể đóng góp vào cùng một chỉ số.

@export var stat: StringName
@export var amount_per_level: int = 1


func is_valid() -> bool:
	return not stat.is_empty() and amount_per_level > 0


func collect_stat_bonuses(level: int, totals: Dictionary[StringName, float]) -> void:
	if is_valid() and level > 0:
		totals[stat] = totals.get(stat, 0.0) + float(amount_per_level) * level
