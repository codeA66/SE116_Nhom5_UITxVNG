extends Node
## Ngọc Hồn không mất khi chết. Chạy: F6 hoặc headless. Save nằm trong thư mục riêng của test.
##
## ===== USE CASE =====
## UC1 Nhặt Ngọc Hồn rồi chết trước khi chạm checkpoint: vẫn giữ.
## UC2 Trả phí rồi chết: cửa đóng lại nên phí được hoàn, không mất oan.
## UC3 Mua nâng cấp rồi chết: cấp và số tiền còn lại giữ nguyên, không hoàn.
## UC4 Rương / boss rơi Ngọc Hồn đúng một lần dù chết rồi mở / đánh lại; quái thường vẫn rơi tiếp.
## UC5 Chết xong thoát game: đọc save vẫn còn Ngọc Hồn.
##
## ===== TEST CASE =====
## TC1 (UC1) 10 đã lưu, nhặt 7, chết -> 17. Chết lần nữa -> vẫn 17.
## TC2 (UC2) 20 đã lưu, nhặt 5, trả 15, chết -> 25, cờ đã trả mất.
## TC3 (UC2) 0 đã lưu, nhặt 30, trả hết 30, chết -> 30 (không âm, không nhân đôi).
## TC4 (UC3) 100 đã lưu, nhặt 10, mua 50, nhặt 3, chết -> 63, cấp 1.
## TC5 (UC1) Chạm checkpoint sau khi trả phí thì khoản phí thành thật: chết -> không hoàn.
## TC6 (UC4) Rương có id: mở, chết, mở lại -> chỉ cộng một lần. Hai rương khác id -> cộng cả hai.
## TC7 (UC4) Quái có once_id rơi một lần; quái không có once_id rơi mỗi lần chết.
## TC8 (UC5) Chết -> file save đã có đủ tiền, không cần chạm checkpoint.
## TC9 (UC1) Tiến trình khác tiền (cờ thường) vẫn quay về checkpoint như cũ.

const STORAGE: String = "user://test_soul_jade_death/"
const ID: StringName = &"soul_jade"
const ZONE: String = "res://levels/temple_center/hub/hub.tscn"
const MAX_HEALTH: UpgradeData = preload("res://resources/player/currency/upgrades/max_health.tres")
const ChestReward = preload("res://levels/zone_3_ice/_connectors/fillers/chest_currency_reward.gd")

var _checks: int = 0
var _fails: int = 0
var _jade: CurrencyData


## Rương giả: chỉ cần persistent_id và signal opened như AbilityChest
class FakeChest extends Node3D:
	@warning_ignore("unused_signal")
	signal opened
	var persistent_id: StringName


func _enter_tree() -> void:
	SaveManager.use_storage_dir(STORAGE.path_join("%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]))
	SaveManager.select_slot(1)


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	# Không có pickup_scene thì PickupCollector cộng thẳng: đo luật tiền, không phụ thuộc viên bay
	_jade = CurrencyData.new()
	_jade.id = ID
	var collector := PickupCollector.new()
	add_child(collector)
	_tc1_pickup()
	_tc2_fee()
	_tc3_spend_all()
	_tc4_upgrade()
	_tc5_committed_fee()
	_tc6_chest()
	_tc7_loot()
	_tc8_file()
	_tc9_flags()
	print("RESULT checks=%d fails=%d" % [_checks, _fails])
	get_tree().quit(0 if _fails == 0 else 1)


func _tc1_pickup() -> void:
	_start(10)
	GameState.add_currency(ID, 7)
	_die()
	_equal(_jades(), 17, "TC1: giữ Ngọc Hồn vừa nhặt")
	_die()
	_equal(_jades(), 17, "TC1: chết lần hai vẫn giữ, không cộng thêm")


func _tc2_fee() -> void:
	_start(20)
	GameState.add_currency(ID, 5)
	GameState.spend_currency(ID, 15)
	GameState.set_flag(&"test.toll_paid")
	_die()
	_equal(_jades(), 25, "TC2: hoàn phí bị huỷ")
	_check(not GameState.has_flag(&"test.toll_paid"), "TC2: cửa đóng lại")


func _tc3_spend_all() -> void:
	_start(0)
	GameState.add_currency(ID, 30)
	GameState.spend_currency(ID, 30)
	_die()
	_equal(_jades(), 30, "TC3: tiêu hết rồi chết")


func _tc4_upgrade() -> void:
	_start(100)
	GameState.add_currency(ID, 10)
	_check(GameState.buy_upgrade(MAX_HEALTH), "TC4: mua được")
	GameState.add_currency(ID, 3)
	_die()
	_equal(_jades(), 63, "TC4: không hoàn tiền nâng cấp")
	_equal(GameState.get_upgrade_level(MAX_HEALTH), 1, "TC4: giữ cấp")


func _tc5_committed_fee() -> void:
	_start(20)
	GameState.spend_currency(ID, 15)
	GameState.set_checkpoint(ZONE, &"b")
	_die()
	_equal(_jades(), 5, "TC5: phí đã lưu thì không hoàn")


func _tc6_chest() -> void:
	_start(0)
	_open_chest(&"test.chest_a")
	_equal(_jades(), 30, "TC6: mở lần đầu")
	_die()
	_open_chest(&"test.chest_a")
	_equal(_jades(), 30, "TC6: mở lại sau khi chết không cộng")
	_open_chest(&"test.chest_b")
	_equal(_jades(), 60, "TC6: rương khác vẫn cộng")


func _tc7_loot() -> void:
	_start(0)
	_kill_with_loot(&"test.boss")
	_die()
	_kill_with_loot(&"test.boss")
	_equal(_jades(), 4, "TC7: boss rơi một lần")
	_kill_with_loot(&"")
	_die()
	_kill_with_loot(&"")
	_equal(_jades(), 12, "TC7: quái thường rơi mỗi lần")


func _tc8_file() -> void:
	_start(10)
	GameState.add_currency(ID, 9)
	_die()
	# Đọc thẳng file: replace_progress cũng ghi file nên không dùng để kiểm được
	var saved: PlayerProgress = SaveManager.peek_slot(1)
	_check(saved != null, "TC8: đọc được save")
	_equal(saved.currencies.get(ID, 0) if saved else -1, 19, "TC8: save còn Ngọc Hồn")


func _tc9_flags() -> void:
	_start(0)
	GameState.set_flag(&"test.door")
	_die()
	_check(not GameState.has_flag(&"test.door"), "TC9: cờ thường vẫn quay về checkpoint")


func _start(amount: int) -> void:
	GameState.replace_progress(PlayerProgress.new())
	GameState.add_currency(ID, amount)
	GameState.set_checkpoint(ZONE, &"a")


func _die() -> void:
	GameState.restore_checkpoint()


func _jades() -> int:
	return GameState.get_currency(ID)


func _open_chest(id: StringName) -> void:
	var chest := FakeChest.new()
	chest.persistent_id = id
	var reward: Node = ChestReward.new()
	reward.set(&"currency", _jade)
	reward.set(&"amount", 30)
	chest.add_child(reward)
	add_child(chest)
	chest.opened.emit()
	chest.free()


func _kill_with_loot(once_id: StringName) -> void:
	var entry := DropEntry.new()
	entry.currency = _jade
	entry.amount = 4
	var table := DropTable.new()
	table.entries = [entry] as Array[DropEntry]
	var body := Node3D.new()
	var health := HealthComponent.new()
	var loot := LootDropComponent.new()
	loot.health = health
	loot.body = body
	loot.drop_table = table
	loot.set(&"once_id", once_id)
	body.add_child(health)
	body.add_child(loot)
	add_child(body)
	health.died.emit()
	body.free()


func _equal(actual: int, expected: int, label: String) -> void:
	_check(actual == expected, "%s (%d, cần %d)" % [label, actual, expected])


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
	print("%s %s" % ["PASS" if ok else "FAIL", label])
