extends Node
## Sân thử Map Băng: ngắt tự lưu để unit test không ghi đè save thật đang chơi dở.

@export var weapons: Array[Resource] = []
@export var abilities: Array[Resource] = []


func _ready() -> void:
	set_process(false)
	if GameState.progress_changed.is_connected(SaveManager.save_game):
		GameState.progress_changed.disconnect(SaveManager.save_game)
	if GameState.progress_committed.is_connected(SaveManager.save_game):
		GameState.progress_committed.disconnect(SaveManager.save_game)
	for weapon: Resource in weapons:
		GameState.add_weapon(weapon as WeaponData)
	if not weapons.is_empty():
		GameState.set_weapon(weapons[0] as WeaponData)
	for ability: Resource in abilities:
		GameState.unlock_ability(ability as AbilityData)
