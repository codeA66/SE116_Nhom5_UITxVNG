class_name TutorialExit
extends RefCounted
## Rời khu tutorial (học xong hoặc bỏ qua): tặng kiếm + cung, đặt cờ, checkpoint về Hub, ghi file rồi sang Hub.
## Khu tập không để lại gì khác: vào Hub đầy máu, đầy năng lượng, không mang tiền nhặt trong khu.
## Ghi file ngay để chết ở Hub / map Gió hay mở lại game không bao giờ đưa người chơi về khu tutorial.

const SWORD: WeaponData = preload("res://resources/combat/weapons/sword.tres")
const BOW: WeaponData = preload("res://resources/combat/weapons/bow.tres")
## Học hết thì luyện món này với Thỏ Ngọc ở cuối khu; bỏ qua thì được tặng cấp 1 để vào Hub không thiếu máu hơn
const FIRST_UPGRADE: UpgradeData = preload("res://resources/player/currency/upgrades/max_health.tres")
## Học hết thì nhặt bùa này ở cuối khu và đeo qua Thỏ Ngọc; bỏ qua thì được tặng sẵn (chưa đeo: đeo ở miếu)
const FIRST_CHARM: CharmData = preload("res://resources/player/items/charms/heart_charm.tres")
const DONE_FLAG: StringName = &"tutorial.done"
const SKIPPED_FLAG: StringName = &"tutorial.skipped"
## Trùng persistent_id chỗ nhặt kiếm (phòng 1) và cung (phòng 10) map Gió: có cờ thì chỗ nhặt tự biến mất
const WIND_PICKUP_FLAGS: Array[StringName] = [&"level_1.sword", &"level_1.bow"]
## Bài khu tutorial dạy. Bỏ qua thì mở im lặng vào Sổ Hướng Dẫn (không popup), để Hub không phải nhắc lại
## và người bỏ qua vẫn tra được cách chơi. Thêm bài mới cho khu tutorial thì thêm vào đây.
const COURSE_TUTORIALS: Array[TutorialData] = [
	preload("res://resources/tutorials/data/tut_movement.tres"),
	preload("res://resources/tutorials/data/tut_health.tres"),
	preload("res://resources/tutorials/data/tut_energy.tres"),
	preload("res://resources/tutorials/data/tut_dodge.tres"),
	preload("res://resources/tutorials/data/tut_checkpoint.tres"),
	preload("res://resources/tutorials/data/tut_soul_jade.tres"),
	preload("res://resources/tutorials/data/tut_jade_spirit.tres"),
	preload("res://resources/tutorials/data/tut_charm.tres"),
]


static func finish(skipped: bool) -> void:
	GameState.grant_weapon_permanent(SWORD, GameState.get_weapon() == null)
	GameState.grant_weapon_permanent(BOW, false)
	var flags: Array[StringName] = [DONE_FLAG]
	flags.append_array(WIND_PICKUP_FLAGS)
	if skipped:
		flags.append(SKIPPED_FLAG)
		for tut: TutorialData in COURSE_TUTORIALS:
			GameState.unlock_tutorial(tut, false)
		GameState.grant_upgrade_level(FIRST_UPGRADE, 1)
		GameState.add_charm(FIRST_CHARM)
	for flag: StringName in flags:
		GameState.set_flag_permanent(flag)
	GameState.reset_player_health()
	# Chỉ xoá tiền thừa: món nâng cấp đã luyện với Thỏ Ngọc là phần thưởng của trận cuối, được mang theo
	_drop_course_currency()
	GameState.set_checkpoint(SceneManager.START_ZONE, &"start")
	SceneManager.change_zone(SceneManager.START_ZONE, &"start")


## Chỉ hồ sơ mới mới vào khu tutorial (SceneManager.get_new_profile_zone) nên lúc vào chưa có tiền:
## trừ hết là đúng bằng lúc vào. Trừ qua spend_currency để HUD nhận currency_changed.
static func _drop_course_currency() -> void:
	for id: StringName in GameState.progress.currencies.keys():
		GameState.spend_currency(id, GameState.get_currency(id))
