extends Node
## Autoload "GameState": giữ tiến trình người chơi suốt game, kể cả khi chuyển scene.
## Mọi thay đổi tiến trình đi qua đây và có hiệu lực ngay trong lượt chơi (cổng mở, trận đã thắng...).
## Checkpoint lưu tất cả: chạm checkpoint thì chốt bản chụp tiến trình và SaveManager ghi file (progress_committed);
## chết thì mọi thứ về đúng bản chụp đó (quái sống lại, chìa / đồ vừa nhặt mất, cổng vừa mở đóng lại).
## Chuyển khu qua cổng không chốt, không khôi phục.

## Tiến trình trong lượt chơi vừa đổi (HUD, cổng, trận nghe để phản ứng). Không ghi file
signal progress_changed
## Chạm checkpoint: tiến trình được chốt, SaveManager ghi file
signal progress_committed
signal ability_unlocked(ability: AbilityData)
signal weapon_changed(weapon: WeaponData)
signal checkpoint_changed(zone_path: String, spawn_id: StringName)
## Toàn bộ tiến trình bị thay (đọc save, chơi lại từ đầu)
signal progress_replaced
## Ghép / tháo / chuyển nguyên tố giữa các vũ khí
signal fusion_changed
## Tiền loại id vừa đổi (HUD, âm thanh nghe). Chết / nạp save thì nghe progress_replaced
signal currency_changed(id: StringName, total: int)
## Số lượng vật phẩm trong túi đổi (nhặt, NPC lấy đi khi nâng cấp)
signal items_changed
## Kỹ năng vừa được NPC nâng lên cấp level
signal ability_level_changed(ability: AbilityData, level: int)
signal upgrade_changed(upgrade: UpgradeData, level: int)
## Đeo / tháo / có thêm bùa, đổi số ô khắc
signal charms_changed
## Vừa vào / ra khu đổi bùa (màn Tab bật / tắt việc đeo bùa)
signal charm_station_changed(inside: bool)
## Người chơi vừa nhặt / nhận một vật (banner "Nhận được" trên HUD nghe). Chỉ vật nhặt thật gọi announce_item(),
## không phát khi nạp save hay lệnh dev, để không hiện hàng loạt
signal item_received(display_name: String, icon: Texture2D)
## Mở khóa bài hướng dẫn mới (Popup và Sổ Hướng Dẫn nghe)
signal tutorial_unlocked(tutorial: TutorialData)
## Danh sách bài hướng dẫn vừa đổi
signal tutorials_changed
## Kiến thức (hướng dẫn, Sổ Quái Vật) cần ghi file ngay, không chờ checkpoint. SaveManager ghi bản chụp checkpoint
## (get_committed_progress), không ghi tiến trình đang chơi dở
signal knowledge_committed
## Phần thưởng tiến trình vừa có hiệu lực (cờ của nó vừa bật). Không phát khi nạp save
signal reward_granted(reward: RewardData)
## Banner HUD có dòng tiêu đề riêng (trang sổ mới...). Banner "Nhận được" vẫn đi qua item_received
signal notice_announced(header: String, display_name: String, icon: Texture2D)
## Số lần hạ hoặc trang đã xem của Sổ Quái Vật vừa đổi
signal bestiary_changed
## Vừa hạ một loài lần đầu: sổ có trang mới
signal bestiary_entry_discovered(entry: BestiaryEntryData)

const UPGRADE_CURRENCY: StringName = &"soul_jade"

# Dữ liệu thuộc autoload để được nhả cùng phiên chơi, không thuộc hằng của script.
var _new_game: NewGameData = load("res://resources/player/new_game.tres")
var _fusions: FusionTable = load("res://resources/combat/fusion/fusion_table.tres")
var _items: ItemCatalog = load("res://resources/player/items/catalog.tres")
var _tutorials: TutorialCatalog = load("res://resources/tutorials/catalog.tres")
var _bestiary: BestiaryCatalog = load("res://resources/bestiary/catalog.tres")
var _reward_catalog: RewardCatalog = load("res://resources/player/currency/rewards/reward_catalog.tres")

var NEW_GAME: NewGameData:
	get:
		return _new_game
var FUSIONS: FusionTable:
	get:
		return _fusions
var ITEMS: ItemCatalog:
	get:
		return _items
var TUTORIALS: TutorialCatalog:
	get:
		return _tutorials
var BESTIARY: BestiaryCatalog:
	get:
		return _bestiary
var progress: PlayerProgress = PlayerProgress.new()

var _player_health: int = -1
var _player_energy: int = -1
## Bản chụp tiến trình ở lần chạm checkpoint gần nhất (hoặc lúc đọc save / bắt đầu game): chết thì quay về đây
var _committed: PlayerProgress
## Số khu đổi bùa player đang đứng trong (không lưu: rời khu / tải lại scene là về 0)
var _charm_stations: int = 0
var _upgrades: Array[UpgradeData] = []
var _upgrade_purchase_in_progress: bool = false
var _rewards: Array[RewardData] = []
## Tra phần thưởng theo cờ khi set_flag (không quét cả danh mục mỗi lần bật cờ)
var _rewards_by_flag: Dictionary[StringName, RewardData] = {}
var _difficulties: DifficultyRegistry = load("res://resources/settings/difficulty/difficulty_registry.tres")
## Gắn luật của độ khó hồ sơ đang chơi (tự lưu của Siêu dễ...)
var _difficulty_runner: DifficultyRunner


func _ready() -> void:
	_upgrades = UpgradeCatalog.load_all()
	_load_rewards()
	_grant_starting_abilities()
	_committed = progress.snapshot()
	_difficulty_runner = DifficultyRunner.new()
	_difficulty_runner.name = "DifficultyRunner"
	add_child(_difficulty_runner)
	_difficulty_runner.apply(get_difficulty())


func get_weapon() -> WeaponData:
	return progress.weapon


func set_weapon(weapon: WeaponData) -> void:
	var fusion_before := _fusion_state()
	# Giữ API cũ: cấp vũ khí rồi chọn, không làm mất vũ khí ở ô còn lại.
	if weapon:
		_store_weapon(weapon)
	if progress.weapon == weapon:
		return
	progress.weapon = weapon
	weapon_changed.emit(weapon)
	_emit_fusion_if_changed(fusion_before)
	progress_changed.emit()


## Nhận vũ khí mà không cầm. Ô của nhóm đó trống thì vào ô; đã có vũ khí thì chỉ thêm vào danh sách đã có (đổi ở Tab)
func add_weapon(weapon: WeaponData) -> void:
	if weapon == null or get_owned_weapons(weapon.slot).has(weapon):
		return
	_add_weapon_into(progress, weapon)
	progress_changed.emit()


func get_weapon_in_slot(slot: WeaponData.Slot) -> WeaponData:
	return progress.get_weapon_in_slot(slot)


## Mọi vũ khí đã có của một nhóm (đang trang bị + đã nhặt), theo thứ tự nhặt
func get_owned_weapons(slot: WeaponData.Slot) -> Array[WeaponData]:
	var result: Array[WeaponData] = []
	for list: Array[WeaponData] in [progress.weapon_collection, progress.weapons]:
		for weapon in list:
			if weapon and weapon.slot == slot and not result.has(weapon):
				result.append(weapon)
	return result


## Trang bị một vũ khí đã có vào nhóm của nó (đổi ở đâu cũng được). Đang cầm nhóm đó thì tay đổi theo;
## cầm nhóm khác thì giữ nguyên tay. false = chưa có vũ khí này
func equip_owned_weapon(weapon: WeaponData) -> bool:
	if weapon == null or not get_owned_weapons(weapon.slot).has(weapon):
		return false
	if get_weapon_in_slot(weapon.slot) == weapon:
		return true
	var fusion_before := _fusion_state()
	_store_weapon(weapon)
	if progress.weapon and progress.weapon.slot == weapon.slot:
		progress.weapon = weapon
		weapon_changed.emit(weapon)
	_emit_fusion_if_changed(fusion_before)
	progress_changed.emit()
	return true


func select_weapon(slot: WeaponData.Slot) -> bool:
	var owned := get_weapon_in_slot(slot)
	if owned == null:
		return false
	set_weapon(owned)
	return true


## Vũ khí được tặng (vào khu...): không mất khi chết vì ghi luôn vào bản chụp checkpoint. equip = cầm luôn, chết
## cũng hồi sinh với vũ khí này trên tay. Vẫn chỉ ghi file khi chạm checkpoint. false = đã có từ trước
func grant_weapon_permanent(weapon: WeaponData, equip: bool) -> bool:
	if weapon == null or get_owned_weapons(weapon.slot).has(weapon):
		return false
	if equip:
		_store_weapon_into(_committed, weapon)
	else:
		_add_weapon_into(_committed, weapon)
	if equip and (_committed.weapon == null or _committed.weapon.slot == weapon.slot):
		_committed.weapon = weapon
	if equip:
		set_weapon(weapon)
	else:
		add_weapon(weapon)
	return true


## Đặt vũ khí vào ô của nhóm nó. Vũ khí cũ trong ô vẫn nằm trong danh sách đã nhặt (không mất khi đổi)
func _store_weapon(weapon: WeaponData) -> void:
	_store_weapon_into(progress, weapon)


func _store_weapon_into(target: PlayerProgress, weapon: WeaponData) -> void:
	if not target.weapon_collection.has(weapon):
		target.weapon_collection.append(weapon)
	for index in target.weapons.size():
		if target.weapons[index].slot == weapon.slot:
			var old := target.weapons[index]
			if old and not target.weapon_collection.has(old):
				target.weapon_collection.append(old)
			target.weapons[index] = weapon
			return
	target.weapons.append(weapon)


## Ô trống thì vào ô; ô đã có thì chỉ vào danh sách đã có. Không thay ô ở đây: tay vẫn cầm vũ khí cũ nên dấu
## "Đang trang bị" trong Tab sẽ lệch với vũ khí thật trên tay (lệnh dev "Mở hết" từng gây lỗi này với Kiếm Lửa)
func _add_weapon_into(target: PlayerProgress, weapon: WeaponData) -> void:
	if target.get_weapon_in_slot(weapon.slot) == null:
		_store_weapon_into(target, weapon)
	elif not target.weapon_collection.has(weapon):
		target.weapon_collection.append(weapon)


## Nguyên tố từng ô + chiêu ghép đang dùng. Đổi vũ khí có thể đổi nguyên tố (Kiếm <-> Kiếm Lửa mang sẵn Lửa):
## chụp trước / sau để báo fusion_changed cho HUD, VFX. Chỉ gọi lúc đổi vũ khí, không gọi mỗi frame
func _fusion_state() -> Array:
	var state: Array = [get_active_fusion()]
	for slot: int in WeaponData.Slot.values():
		state.append(get_fused_element(slot as WeaponData.Slot))
	return state


func _emit_fusion_if_changed(before: Array) -> void:
	if _fusion_state() != before:
		fusion_changed.emit()


func has_ability(id: StringName) -> bool:
	return progress.get_ability(id) != null


func get_ability(id: StringName) -> AbilityData:
	return progress.get_ability(id)


## Mọi kỹ năng đã mở khoá (không sao chép: chỉ đọc, đừng sửa mảng trả về)
func get_abilities() -> Array[AbilityData]:
	return progress.abilities


func unlock_ability(ability: AbilityData) -> void:
	if ability == null or has_ability(ability.id):
		return
	progress.abilities.append(ability)
	ability_unlocked.emit(ability)
	progress_changed.emit()
	unlock_tutorial(ability.id, false)


## Nguyên tố người chơi đang có (kỹ năng gốc đã mở khóa)
func get_owned_elements() -> Array[ElementData]:
	var owned: Array[ElementData] = []
	for element in _fusions.elements:
		if element.ability and has_ability(element.ability.id):
			owned.append(element)
	return owned


## Dùng được nguyên tố: đã có kỹ năng gốc, hoặc có vũ khí mang sẵn nguyên tố đó (built_in_fusion)
func has_element_access(element_id: StringName) -> bool:
	var element := _fusions.get_element(element_id)
	if element and element.ability and has_ability(element.ability.id):
		return true
	for list: Array[WeaponData] in [progress.weapons, progress.weapon_collection]:
		for weapon in list:
			if weapon and weapon.built_in_fusion and weapon.built_in_fusion.element \
					and weapon.built_in_fusion.element.id == element_id:
				return true
	return false


## Nguyên tố của ô vũ khí slot: nguyên tố có sẵn của vũ khí đang trang bị, không có thì nguyên tố đang ghép; null nếu không có
func get_fused_element(slot: WeaponData.Slot) -> ElementData:
	var weapon := get_weapon_in_slot(slot)
	if weapon and weapon.built_in_fusion:
		return weapon.built_in_fusion.element
	return _fusions.get_element(progress.fusions.get(slot, &""))


## Chiêu ghép của vũ khí đang cầm; null nếu vũ khí chưa ghép hoặc tổ hợp chưa có chiêu
func get_active_fusion() -> FusionData:
	var weapon := get_weapon()
	if weapon == null:
		return null
	if weapon.built_in_fusion:
		return weapon.built_in_fusion
	var element := get_fused_element(weapon.slot)
	return _fusions.get_fusion(weapon.slot, element.id) if element else null


## Kỹ năng đang bị khóa vì nguyên tố của nó đang ghép vào vũ khí
func is_ability_fused(ability_id: StringName) -> bool:
	var element := _fusions.get_element_by_ability(ability_id)
	return element != null and progress.fusions.values().has(element.id)


## Ghép nguyên tố vào ô vũ khí. Nguyên tố đang ở vũ khí khác thì chuyển sang (mỗi nguyên tố chỉ ở một chỗ),
## vũ khí đích đang có nguyên tố khác thì nguyên tố cũ được tháo ra (mỗi vũ khí một nguyên tố).
## Từ chối khi bảng không có tổ hợp này (Lửa không ghép vào kiếm: đã có Kiếm Lửa) hoặc vũ khí mang sẵn nguyên tố
func fuse(element_id: StringName, slot: WeaponData.Slot) -> bool:
	var element := _fusions.get_element(element_id)
	var weapon := get_weapon_in_slot(slot)
	if element == null or not get_owned_elements().has(element) or weapon == null:
		return false
	if weapon.built_in_fusion or _fusions.get_fusion(slot, element_id) == null:
		return false
	if progress.fusions.get(slot, &"") == element_id:
		return true
	for other: int in progress.fusions.keys():
		if progress.fusions[other] == element_id:
			progress.fusions.erase(other)
	progress.fusions[slot] = element_id
	fusion_changed.emit()
	progress_changed.emit()
	return true


func unfuse(slot: WeaponData.Slot) -> void:
	if not progress.fusions.has(slot):
		return
	progress.fusions.erase(slot)
	fusion_changed.emit()
	progress_changed.emit()


## Số tiền đang có của loại id (CurrencyData.id); loại chưa từng có = 0
func get_currency(id: StringName) -> int:
	return progress.currencies.get(id, 0)


## Đủ tiền để trả amount không (hỏi trước khi hiện nút / mở cổng); không đổi tiền
func can_afford(id: StringName, amount: int) -> bool:
	return amount >= 0 and get_currency(id) >= amount


## Cộng tiền. Không phát progress_changed: nhặt tiền liên tục không cần cổng / trận kiểm tra lại.
## Cộng luôn vào bản chụp checkpoint để chết không mất. spend_currency thì không trừ ở đó: chết làm cửa / phí đã trả
## quay về chưa trả nên tiền phí cũng được hoàn. Nguồn chỉ rơi một lần (rương, boss) phải hỏi claim_once
func add_currency(id: StringName, amount: int) -> void:
	if not _is_valid_currency_call(id, amount) or amount == 0:
		return
	progress.currencies[id] = get_currency(id) + amount
	_committed.currencies[id] = _committed.currencies.get(id, 0) + amount
	currency_changed.emit(id, progress.currencies[id])


## Trừ tiền nếu đủ (người gác cổng, cửa hàng). Thiếu thì không trừ, không phát signal, trả về false
func spend_currency(id: StringName, amount: int) -> bool:
	if not _debit_currency(progress, id, amount):
		return false
	if amount > 0:
		currency_changed.emit(id, progress.currencies[id])
	return true


func is_reward_granted(reward: RewardData) -> bool:
	return reward != null and has_flag(reward.unlock_flag)


## Tổng chỉ số cộng thêm từ mọi phần thưởng đã nhận (RewardApplier áp lên player)
func collect_reward_stat_bonuses(totals: Dictionary[StringName, float]) -> void:
	for reward: RewardData in _rewards:
		if is_reward_granted(reward):
			reward.collect_stat_bonuses(totals)


func get_upgrades() -> Array[UpgradeData]:
	return _upgrades.duplicate()


func get_upgrade_level(upgrade: UpgradeData) -> int:
	if upgrade == null or upgrade.id.is_empty():
		return 0
	return clampi(progress.upgrade_levels.get(upgrade.id, 0), 0, upgrade.get_max_level())


func get_next_cost(upgrade: UpgradeData) -> int:
	return upgrade.cost_at(get_upgrade_level(upgrade)) if upgrade else -1


func can_buy_upgrade(upgrade: UpgradeData) -> bool:
	return not _upgrade_purchase_in_progress and can_afford(UPGRADE_CURRENCY, get_next_cost(upgrade))


func buy_upgrade(upgrade: UpgradeData) -> bool:
	if not can_buy_upgrade(upgrade):
		return false
	var cost: int = get_next_cost(upgrade)
	var next_level: int = get_upgrade_level(upgrade) + 1
	var candidate: PlayerProgress = progress.snapshot()
	if not _debit_currency(candidate, UPGRADE_CURRENCY, cost):
		return false
	candidate.upgrade_levels[upgrade.id] = next_level
	var apply_purchase: Callable = _finish_upgrade_purchase.bind(candidate, upgrade, next_level, cost)
	# Signal đồng bộ có thể gọi mua lại. Chặn tới khi cả giao dịch đã báo xong.
	_upgrade_purchase_in_progress = true
	var purchased: bool
	if SaveManager.is_saving_blocked():
		# Phiên DEV vẫn cho thử mua, mọi thay đổi chỉ nằm trong bộ nhớ.
		apply_purchase.call()
		purchased = true
	else:
		purchased = SaveManager.save_upgrade_transaction(candidate, apply_purchase)
	_upgrade_purchase_in_progress = false
	return purchased


## Tặng nâng cấp, không tốn Ngọc Hồn (bỏ qua Bãi Tập...). Không mất khi chết vì ghi luôn vào bản chụp checkpoint,
## vẫn chỉ ghi file khi chạm checkpoint. Đã ở cấp đó hoặc cao hơn thì không đổi
func grant_upgrade_level(upgrade: UpgradeData, level: int) -> void:
	if upgrade == null or upgrade.id.is_empty():
		return
	var target: int = clampi(level, 0, upgrade.get_max_level())
	var current: int = get_upgrade_level(upgrade)
	if current >= target:
		return
	progress.upgrade_levels[upgrade.id] = target
	_committed.upgrade_levels[upgrade.id] = target
	upgrade_changed.emit(upgrade, target)
	if upgrade.effect.get_notch_bonus(target) != upgrade.effect.get_notch_bonus(current):
		charms_changed.emit()
	progress_changed.emit()


## Số đang có của một vật phẩm (theo số lượng, hoặc theo cờ với chìa khóa)
func get_item_count(item: ItemData) -> int:
	return item.count_in(progress) if item else 0


## Cộng vật phẩm đếm theo số lượng (nhặt được, phần thưởng). Vật phẩm theo cờ thì dùng set_flag
func add_item(item: ItemData, amount: int = 1) -> void:
	if item == null or amount <= 0 or not item.owned_flag.is_empty():
		return
	progress.items[item.id] = progress.items.get(item.id, 0) + amount
	items_changed.emit()
	progress_changed.emit()


## Cấp hiện tại của kỹ năng; 0 nếu chưa có kỹ năng
func get_ability_level(ability: AbilityData) -> int:
	if ability == null or not has_ability(ability.id):
		return 0
	return clampi(progress.ability_levels.get(ability.id, 1), 1, ability.get_max_level())


## Đủ điều kiện nâng lên cấp tiếp theo (đã có kỹ năng, chưa tối đa, đủ vật phẩm). Không đổi gì
func can_upgrade_ability(ability: AbilityData) -> bool:
	var level := get_ability_level(ability)
	var step := ability.get_upgrade(level) if level > 0 else null
	return step != null and step.is_affordable(progress)


## NPC nâng cấp kỹ năng: lấy đi vật phẩm yêu cầu rồi tăng một cấp. Thiếu thì không đổi gì, trả về false
## Đặt kỹ năng lên ít nhất level mà không tốn vật phẩm (bộ đồ cấp sẵn của khu, test). Chưa có kỹ năng hoặc đã ở
## cấp cao hơn thì không đổi: không bao giờ hạ cấp người chơi đã nâng
func grant_ability_level(ability: AbilityData, level: int) -> void:
	if ability == null or not has_ability(ability.id):
		return
	var target := clampi(level, 1, ability.get_max_level())
	if get_ability_level(ability) >= target:
		return
	progress.ability_levels[ability.id] = target
	ability_level_changed.emit(ability, target)
	progress_changed.emit()


func upgrade_ability(ability: AbilityData) -> bool:
	if not can_upgrade_ability(ability):
		return false
	var level := get_ability_level(ability)
	for cost: ItemCost in ability.get_upgrade(level).requirements:
		progress.items[cost.item.id] = progress.items.get(cost.item.id, 0) - cost.count
		if progress.items[cost.item.id] <= 0:
			progress.items.erase(cost.item.id)
	progress.ability_levels[ability.id] = level + 1
	items_changed.emit()
	ability_level_changed.emit(ability, level + 1)
	progress_changed.emit()
	return true


func owns_charm(id: StringName) -> bool:
	return progress.charms.has(id)


## Báo cho HUD hiện banner "Nhận được"
func announce_item(display_name: String, icon: Texture2D) -> void:
	item_received.emit(display_name, icon)


## Banner cùng kiểu "Nhận được" nhưng dòng tiêu đề khác
func announce_notice(header: String, display_name: String, icon: Texture2D) -> void:
	notice_announced.emit(header, display_name, icon)


func add_charm(charm: CharmData) -> void:
	if charm == null or owns_charm(charm.id):
		return
	progress.charms.append(charm.id)
	charms_changed.emit()
	progress_changed.emit()


func is_charm_equipped(id: StringName) -> bool:
	return progress.equipped_charms.has(id)


func get_charm_notches() -> int:
	var total: int = progress.charm_notches if progress.charm_notches >= 0 else _new_game.charm_notches
	for upgrade: UpgradeData in _upgrades:
		total += upgrade.effect.get_notch_bonus(get_upgrade_level(upgrade))
	for reward: RewardData in _rewards:
		if is_reward_granted(reward):
			total += reward.get_notch_bonus()
	return total


## Số ô khắc đang bị bùa đeo chiếm
func get_used_notches() -> int:
	var used := 0
	for id: StringName in progress.equipped_charms:
		var charm := _items.get_charm(id)
		used += charm.notch_cost if charm else 0
	return used


## Chỉ đổi bùa được khi đứng trong khu đổi bùa
func can_change_charms() -> bool:
	return _charm_stations > 0


## Đeo bùa: cần đang ở khu đổi bùa, đã có bùa và còn đủ ô khắc
func equip_charm(id: StringName) -> bool:
	var charm := _items.get_charm(id)
	if charm == null or not can_change_charms() or not owns_charm(id) or is_charm_equipped(id):
		return false
	if get_used_notches() + charm.notch_cost > get_charm_notches():
		return false
	progress.equipped_charms.append(id)
	charms_changed.emit()
	progress_changed.emit()
	return true


func unequip_charm(id: StringName) -> bool:
	if not can_change_charms() or not is_charm_equipped(id):
		return false
	progress.equipped_charms.erase(id)
	charms_changed.emit()
	progress_changed.emit()
	return true


## Checkpoint gọi khi player bước vào / ra vùng chạm (chỗ đổi bùa)
func enter_charm_station() -> void:
	_charm_stations += 1
	if _charm_stations == 1:
		charm_station_changed.emit(true)


func exit_charm_station() -> void:
	if _charm_stations <= 0:
		return
	_charm_stations -= 1
	if _charm_stations == 0:
		charm_station_changed.emit(false)


## Kiểm tra bài hướng dẫn đã mở khóa chưa
func has_tutorial(id: StringName) -> bool:
	return progress.unlocked_tutorials.has(id)


## Lấy danh sách các TutorialData đã mở khóa theo đúng thứ tự
func get_unlocked_tutorials() -> Array[TutorialData]:
	var result: Array[TutorialData] = []
	for id: StringName in progress.unlocked_tutorials:
		var tut := _tutorials.get_tutorial(id)
		if tut:
			result.append(tut)
	return result


## Mở khóa hướng dẫn: nếu chưa có thì thêm vào danh sách, set cờ và phát signal (popup = false để lưu âm thầm)
func unlock_tutorial(tutorial_or_id: Variant, popup: bool = true) -> bool:
	var tutorial: TutorialData = null
	var id: StringName = &""
	if tutorial_or_id is TutorialData:
		tutorial = tutorial_or_id as TutorialData
		id = tutorial.id
	elif tutorial_or_id is StringName or tutorial_or_id is String:
		id = StringName(tutorial_or_id)
		tutorial = _tutorials.get_tutorial(id)
	
	if id.is_empty() or has_tutorial(id):
		return false
	
	progress.unlocked_tutorials.append(id)
	if not _committed.unlocked_tutorials.has(id):
		_committed.unlocked_tutorials.append(id)
	set_flag_permanent(StringName("tut_" + String(id)))
	tutorials_changed.emit()
	progress_changed.emit()
	knowledge_committed.emit()
	if tutorial and popup:
		tutorial_unlocked.emit(tutorial)
	return true


## Quái có trang sổ vừa chết thật (Enemy gọi). Không đi theo checkpoint: chết vẫn giữ, lưu cùng lần lưu kế tiếp
func record_kill(id: StringName) -> void:
	if id.is_empty():
		return
	var count: int = progress.bestiary_kills.get(id, 0) + 1
	progress.bestiary_kills[id] = count
	bestiary_changed.emit()
	if count > 1:
		return
	var entry := _bestiary.get_entry(id)
	if entry == null:
		push_warning("GameState: EnemyData.bestiary_id '%s' không có trong Sổ Quái Vật" % id)
		return
	bestiary_entry_discovered.emit(entry)
	announce_notice(_bestiary.discovery_header, entry.display_name, entry.portrait)


func get_kill_count(id: StringName) -> int:
	return progress.bestiary_kills.get(id, 0)


func is_bestiary_seen(id: StringName) -> bool:
	return progress.bestiary_seen.has(id)


## Người chơi đã mở xem trang này: tắt chấm "mới"
func mark_bestiary_seen(id: StringName) -> void:
	if id.is_empty() or progress.bestiary_seen.has(id):
		return
	progress.bestiary_seen.append(id)
	bestiary_changed.emit()


func has_flag(id: StringName) -> bool:
	return progress.flags.has(id)


func set_flag(id: StringName) -> void:
	if id.is_empty() or has_flag(id):
		return
	progress.flags[id] = true
	var reward: RewardData = _rewards_by_flag.get(id)
	if reward:
		reward_granted.emit(reward)
		if reward.get_notch_bonus() != 0:
			charms_changed.emit()
	progress_changed.emit()


## Cờ không mất khi chết (ví dụ "đã thua boss này"): ghi luôn vào bản chụp checkpoint. Vẫn chỉ ghi file khi chạm checkpoint
func set_flag_permanent(id: StringName) -> void:
	if id.is_empty():
		return
	_committed.flags[id] = true
	set_flag(id)


## Phần thưởng chỉ nhận một lần, kể cả khi chết làm rương / boss quay về chưa mở / chưa thắng.
## true = lần đầu (đã ghi nhận); id trống = không giới hạn, luôn true
func claim_once(id: StringName) -> bool:
	if id.is_empty():
		return true
	if is_claimed(id):
		return false
	set_flag_permanent(_claim_flag(id))
	return true


## Đã nhận phần thưởng một lần này chưa (chỉ hỏi, không ghi)
func is_claimed(id: StringName) -> bool:
	return not id.is_empty() and has_flag(_claim_flag(id))


func _claim_flag(id: StringName) -> StringName:
	return StringName("claimed." + String(id))


## Giữ cho code cũ: giờ mọi cờ đều chỉ được ghi file khi chạm checkpoint, nên giống hệt set_flag
func set_flag_on_checkpoint(id: StringName) -> void:
	set_flag(id)


## Không còn cờ chờ riêng (mọi thứ chờ checkpoint). Giữ hàm rỗng để test cũ (test_boat_integration) còn biên dịch
func discard_pending_flags() -> void:
	pass


## Chết: mọi thứ về bản chụp ở lần chạm checkpoint gần nhất. SceneManager gọi lúc màn đã tối, trước khi tải lại khu
func restore_checkpoint() -> void:
	var old_tutorials := progress.unlocked_tutorials.duplicate()
	# Sổ Quái Vật là kiến thức như hướng dẫn: chết không mất (số lần hạ chỉ tăng nên giữ nguyên bản đang có)
	var old_kills := progress.bestiary_kills
	var old_seen := progress.bestiary_seen
	progress = _committed.snapshot()
	progress.bestiary_kills = old_kills
	progress.bestiary_seen = old_seen
	for tut_id: StringName in old_tutorials:
		if not progress.unlocked_tutorials.has(tut_id):
			progress.unlocked_tutorials.append(tut_id)
			progress.flags[StringName("tut_" + String(tut_id))] = true
	reset_player_health()
	progress_replaced.emit()
	tutorials_changed.emit()
	bestiary_changed.emit()
	# Số lần hạ quái giữ qua cái chết: ghi luôn để tắt game trước checkpoint kế tiếp không mất
	knowledge_committed.emit()


## Thay toàn bộ tiến trình. Không phát progress_changed để không ghi đè file save ngay khi vừa đọc
func replace_progress(new_progress: PlayerProgress) -> void:
	progress = new_progress
	# Tương thích tiến trình cũ chỉ có một weapon.
	if progress.weapon:
		_store_weapon(progress.weapon)
	# Cung đã thành vũ khí phụ (phím aim): save cũ đang cầm cung thì về kiếm, chưa có kiếm thì tay không
	if progress.weapon is BowData:
		progress.weapon = progress.get_weapon_in_slot(WeaponData.Slot.SWORD)
	_grant_starting_abilities()
	# Vừa đọc save / bắt đầu mới: đây là mốc để chết thì quay về
	_committed = progress.snapshot()
	# Hồ sơ khác có thể khác độ khó: gắn lại luật trước khi báo, để thay đổi đầu tiên đã theo luật mới
	if _difficulty_runner:
		_difficulty_runner.apply(get_difficulty())
	reset_player_health()
	progress_replaced.emit()
	tutorials_changed.emit()
	bestiary_changed.emit()


func has_checkpoint() -> bool:
	return progress.has_checkpoint()


## Chạm checkpoint (kể cả chạm lại đúng checkpoint cũ): chốt toàn bộ tiến trình hiện tại và ghi file
func set_checkpoint(zone_path: String, spawn_id: StringName) -> void:
	var moved := progress.checkpoint_zone != zone_path or progress.checkpoint_spawn_id != spawn_id
	progress.checkpoint_zone = zone_path
	progress.checkpoint_spawn_id = spawn_id
	snapshot_progress()
	if moved:
		checkpoint_changed.emit(zone_path, spawn_id)
		progress_changed.emit()
	progress_committed.emit()


## Chốt tiến trình hiện tại làm mốc hồi sinh (chết thì quay về đây), không ghi file, không đổi checkpoint.
## Luật độ khó gọi mỗi frame có thay đổi; ghi file đi riêng qua commit_progress
func snapshot_progress() -> void:
	_committed = progress.snapshot()


## Bản chụp checkpoint kèm Sổ Quái Vật mới nhất, để ghi file giữa hai checkpoint mà không lộ chìa / đồ / cổng chưa chốt
func get_committed_progress() -> PlayerProgress:
	_committed.bestiary_kills = progress.bestiary_kills.duplicate()
	_committed.bestiary_seen = progress.bestiary_seen.duplicate()
	return _committed


## Chốt tiến trình và ghi file như chạm checkpoint nhưng giữ nguyên vị trí checkpoint (tự lưu của độ khó)
func commit_progress() -> void:
	snapshot_progress()
	progress_committed.emit()


## Độ khó của hồ sơ đang chơi
func get_difficulty() -> DifficultyData:
	return find_difficulty(progress.difficulty_id)


## Id không có (save cũ, sửa tay) thì trả độ khó mặc định
func find_difficulty(difficulty_id: StringName) -> DifficultyData:
	return _difficulties.find(difficulty_id)


## Menu chọn độ khó dựng nút từ danh sách này
func get_difficulty_registry() -> DifficultyRegistry:
	return _difficulties


func get_checkpoint_zone() -> String:
	return progress.checkpoint_zone


func get_checkpoint_spawn_id() -> StringName:
	return progress.checkpoint_spawn_id


## Máu player giữ qua các lần chuyển khu (player là object mới mỗi khu). Không ghi ra file save:
## mở lại game hay hồi sinh đều đầy máu. -1 = đầy
func get_player_health() -> int:
	return _player_health


func set_player_health(value: int) -> void:
	_player_health = value


func reset_player_health() -> void:
	_player_health = -1
	_player_energy = -1


## Năng lượng giữ qua các lần chuyển khu như máu; không ghi ra file save. -1 = đầy
func get_player_energy() -> int:
	return _player_energy


func set_player_energy(value: int) -> void:
	_player_energy = value


func _finish_upgrade_purchase(candidate: PlayerProgress, upgrade: UpgradeData, level: int, cost: int) -> void:
	progress.upgrade_levels[upgrade.id] = level
	if cost > 0:
		progress.currencies[UPGRADE_CURRENCY] = candidate.currencies[UPGRADE_CURRENCY]
	# Chốt tiền và cấp cùng nhau để hồi sinh giữ trọn giao dịch.
	_committed = candidate
	upgrade_changed.emit(upgrade, level)
	if cost > 0:
		currency_changed.emit(UPGRADE_CURRENCY, get_currency(UPGRADE_CURRENCY))
	if upgrade.effect.get_notch_bonus(level) != upgrade.effect.get_notch_bonus(level - 1):
		charms_changed.emit()
	progress_changed.emit()


func _debit_currency(target: PlayerProgress, id: StringName, amount: int) -> bool:
	if not _is_valid_currency_call(id, amount):
		return false
	var balance: int = target.currencies.get(id, 0)
	if amount > balance:
		return false
	if amount > 0:
		target.currencies[id] = balance - amount
	return true


func _load_rewards() -> void:
	_rewards = _reward_catalog.get_valid() if _reward_catalog else ([] as Array[RewardData])
	for reward: RewardData in _rewards:
		_rewards_by_flag[reward.unlock_flag] = reward


## Kỹ năng khởi đầu luôn có, kể cả save cũ tạo trước khi thêm chúng. Không phát signal: không phải vừa nhặt
func _grant_starting_abilities() -> void:
	for ability in _new_game.starting_abilities:
		if ability and not has_ability(ability.id):
			progress.abilities.append(ability)


## Lời gọi tiền hợp lệ: id không rỗng, số không âm. Sai thì cảnh báo (lỗi code gọi), không đổi tiền
func _is_valid_currency_call(id: StringName, amount: int) -> bool:
	if id.is_empty():
		push_warning("GameState: gọi tiền với id rỗng")
		return false
	if amount < 0:
		push_warning("GameState: số tiền âm (%d) cho '%s', dùng spend_currency để trừ" % [amount, id])
		return false
	return true
