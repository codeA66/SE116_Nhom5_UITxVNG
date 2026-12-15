class_name SpiritLesson
extends Node
## Chặng cuối Bãi Tập: gọi Thỏ Ngọc -> Thỏ hướng dẫn rồi tan -> quái xuất hiện -> thắng thì có đủ Ngọc Hồn ->
## gọi lại Thỏ để luyện nâng cấp đầu tiên -> cổng ra mở (Step nghe upgraded). Trận (encounter) tự chờ cờ của bài tutorial nhờ required_flag,
## ở đây chỉ mở bài đó đúng lúc. Đang đánh thì không gọi được Thỏ.

## Thỏ đã hướng dẫn xong và tan đi
signal introduced
## Thắng trận và Ngọc Hồn đã bay về đủ để mua món đầu tiên (màn làm nổi ô Ngọc Hồn nghe)
signal rewarded
## Đã thắng trận và đã luyện món đầu tiên
signal upgraded

@export var summon: SpiritSummon
@export var encounter: Encounter
@export var tutorial: TutorialData
@export var currency: CurrencyData
## Cờ lời hướng dẫn đã đọc hết (flag_on_finish của lời chào). Bấm thoát giữa chừng thì chưa có, gọi lại nghe tiếp
@export var intro_flag: StringName = &"tutorial.spirit_met"
## Thắng trận thì con cuối rơi thêm cho đủ chừng này (bằng giá món rẻ nhất)
@export_range(0, 1000) var reward_total: int = 50
## Chờ (s) sau khi đủ tiền rồi mới báo: số trên HUD kịp đếm xong, màn giải thích dừng game không cắt ngang
@export_range(0.0, 5.0, 0.1) var reward_settle_time: float = 0.8

var _last_spot: Vector3
var _fight_won: bool = false


func _ready() -> void:
	summon.dismissed.connect(_on_dismissed)
	encounter.started.connect(_on_fight_started)
	encounter.enemy_died.connect(_on_enemy_died)
	encounter.cleared.connect(_on_fight_cleared)
	GameState.upgrade_changed.connect(_on_upgrade_changed.unbind(2))
	if GameState.has_tutorial(tutorial.id):
		# Vào lại khu sau khi đã nghe hướng dẫn: đi thẳng tới trận
		introduced.emit.call_deferred()


func _on_dismissed() -> void:
	if not GameState.has_flag(intro_flag) or not GameState.unlock_tutorial(tutorial):
		return
	introduced.emit()


func _on_fight_started() -> void:
	summon.enabled = false


func _on_enemy_died(enemy: Enemy) -> void:
	_last_spot = enemy.global_position


func _on_fight_cleared() -> void:
	summon.enabled = true
	_fight_won = true
	# Đã luyện từ lần chơi trước rồi thoát giữa chừng: 50 Ngọc Hồn không đủ mua cấp sau, bắt mua nữa là kẹt cổng
	if _has_any_upgrade():
		upgraded.emit()
		return
	var missing: int = reward_total - GameState.get_currency(currency.id)
	var collector := get_tree().get_first_node_in_group(PickupCollector.GROUP) as PickupCollector
	if collector and missing > 0:
		collector.spawn(_last_spot, currency, missing)
	GameState.currency_changed.connect(_on_currency_changed)
	_on_currency_changed(currency.id, GameState.get_currency(currency.id))


func _on_currency_changed(id: StringName, total: int) -> void:
	if id != currency.id or total < reward_total:
		return
	GameState.currency_changed.disconnect(_on_currency_changed)
	await get_tree().create_timer(reward_settle_time, false).timeout
	# Người chơi đã tự gọi Thỏ trong lúc chờ: biết dùng rồi, không chen ngang buổi nói chuyện
	if is_inside_tree() and not summon.is_busy():
		rewarded.emit()


func _on_upgrade_changed() -> void:
	if _fight_won:
		upgraded.emit()


func _has_any_upgrade() -> bool:
	for upgrade: UpgradeData in GameState.get_upgrades():
		if GameState.get_upgrade_level(upgrade) > 0:
			return true
	return false
