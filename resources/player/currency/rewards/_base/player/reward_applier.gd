class_name RewardApplier
extends Node
## Áp chỉ số từ phần thưởng tiến trình đã nhận dưới một nguồn riêng, không đè nâng cấp mua hay bùa.

const SOURCE: StringName = &"reward"

var _stats: StatModifiers
var _applied: Dictionary[StringName, float] = {}


func _ready() -> void:
	GameState.reward_granted.connect(_on_reward_granted)
	GameState.progress_replaced.connect(refresh)


## Player gọi sau khi đã nối stats.changed: bonus máu áp vào đúng lúc player đã biết máu gốc
func bind_stats(stats: StatModifiers) -> void:
	_stats = stats
	refresh()


func refresh() -> void:
	if _stats == null:
		return
	var next: Dictionary[StringName, float] = {}
	GameState.collect_reward_stat_bonuses(next)
	_stats.begin_batch()
	for stat: StringName in _applied:
		if not next.has(stat):
			_stats.remove_bonus(stat, SOURCE)
	for stat: StringName in next:
		if not _applied.has(stat) or not is_equal_approx(_applied[stat], next[stat]):
			_stats.set_bonus(stat, SOURCE, next[stat])
	_applied = next
	_stats.end_batch()


func _on_reward_granted(_reward: RewardData) -> void:
	refresh()
