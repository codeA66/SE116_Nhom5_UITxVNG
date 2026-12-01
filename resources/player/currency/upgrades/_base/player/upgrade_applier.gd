class_name UpgradeApplier
extends Node
## Gom các bonus đã mua dưới một nguồn để không đè hoặc gỡ hiệu ứng từ bùa.

const SOURCE: StringName = &"upgrade"

var _stats: StatModifiers
var _applied: Dictionary[StringName, float] = {}


func _ready() -> void:
	GameState.upgrade_changed.connect(_on_upgrade_changed)
	GameState.progress_replaced.connect(refresh)


func bind_stats(stats: StatModifiers) -> void:
	_stats = stats
	refresh()


func refresh() -> void:
	if _stats == null:
		return
	var next: Dictionary[StringName, float] = {}
	for data: UpgradeData in GameState.get_upgrades():
		data.effect.collect_stat_bonuses(GameState.get_upgrade_level(data), next)
	_stats.begin_batch()
	for stat: StringName in _applied:
		if not next.has(stat):
			_stats.remove_bonus(stat, SOURCE)
	for stat: StringName in next:
		if not _applied.has(stat) or not is_equal_approx(_applied[stat], next[stat]):
			_stats.set_bonus(stat, SOURCE, next[stat])
	_applied = next
	_stats.end_batch()


func _on_upgrade_changed(_data: UpgradeData, _level: int) -> void:
	refresh()
