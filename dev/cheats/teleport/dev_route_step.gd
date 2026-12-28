class_name DevRouteStep
extends Resource
## Một chỗ có thể dịch chuyển tới (checkpoint, điểm vào khu, đấu trường boss) và những gì người chơi thật có THÊM so
## với chỗ trước đó. Tiến trình tại một chỗ = cộng dồn mọi chỗ đứng trước nó trên đường đi.

@export var title: String = ""
@export_file("*.tscn") var zone_path: String = ""
@export var spawn_id: StringName
## Tắt cho nơi không có miếu (đấu trường boss): chết thì về checkpoint gần nhất trước đó, như chơi thật
@export var is_checkpoint: bool = true

@export_group("Có thêm khi tới đây")
@export var flags: Array[StringName] = []
@export var abilities: Array[AbilityData] = []
@export var ability_levels: Dictionary[AbilityData, int] = {}
## Vũ khí nhận trên đường tới đây; nhận cái nào cầm cái đó (trừ cung, luôn là vũ khí phụ)
@export var weapons: Array[WeaponData] = []
@export var charms: Array[CharmData] = []
@export var equipped_charms: Array[CharmData] = []
@export var upgrades: Dictionary[UpgradeData, int] = {}
@export var tutorials: Array[StringName] = []


## Cộng phần có thêm vào tiến trình đang dựng. Ghi thẳng dữ liệu, không qua hàm nhặt đồ của GameState: đây là dựng một
## bản save, không phải nhặt thật, nên không được hiện banner hay màn nhận thưởng
func add_to(progress: PlayerProgress) -> void:
	for flag: StringName in flags:
		progress.flags[flag] = true
	for ability: AbilityData in abilities:
		if not progress.abilities.has(ability):
			progress.abilities.append(ability)
		_add_tutorial(progress, ability.id)
	for ability: AbilityData in ability_levels:
		progress.ability_levels[ability.id] = ability_levels[ability]
	for weapon: WeaponData in weapons:
		_add_weapon(progress, weapon)
	for charm: CharmData in charms:
		if not progress.charms.has(charm.id):
			progress.charms.append(charm.id)
	for charm: CharmData in equipped_charms:
		if not progress.equipped_charms.has(charm.id):
			progress.equipped_charms.append(charm.id)
	for upgrade: UpgradeData in upgrades:
		progress.upgrade_levels[upgrade.id] = upgrades[upgrade]
	for id: StringName in tutorials:
		_add_tutorial(progress, id)
	if is_checkpoint:
		progress.checkpoint_zone = zone_path
		progress.checkpoint_spawn_id = spawn_id


func _add_weapon(progress: PlayerProgress, weapon: WeaponData) -> void:
	if not progress.weapon_collection.has(weapon):
		progress.weapon_collection.append(weapon)
	var old: WeaponData = progress.get_weapon_in_slot(weapon.slot)
	if old:
		progress.weapons[progress.weapons.find(old)] = weapon
	else:
		progress.weapons.append(weapon)
	if weapon.slot == WeaponData.Slot.SWORD:
		progress.weapon = weapon


## Cờ "tut_..." đi kèm như GameState.unlock_tutorial: thiếu cờ thì bài hướng dẫn hiện lại
func _add_tutorial(progress: PlayerProgress, id: StringName) -> void:
	if not progress.unlocked_tutorials.has(id):
		progress.unlocked_tutorials.append(id)
	progress.flags[StringName("tut_" + String(id))] = true
