class_name BossRewardGate
extends Node
## Phần thưởng nâng kỹ năng sau trận boss, giữ cổng ra cho tới khi người chơi nhặt.
## Boss chết: đợi máy quay cảnh chết (death_framing của boss, nếu có) quay xong và mưa tiền rơi hết rồi bật reward_flag để FlagReveal hiện vật thưởng.
## Cổng ra (FlagReveal theo exit_flag) mở khi nhặt vật thưởng (pickup_flag), hoặc ngay khi vật thưởng không nhặt được
## lúc đó (chưa học upgrade_skill / đã tối đa cấp): người chơi không bao giờ bị kẹt trong phòng boss.
## Vật thưởng vẫn nằm lại chờ người chơi quay về nhặt sau.
## Hiệu năng: chỉ nghe signal (defeated, finished, progress_changed), không có _process.

@export var fight: BossFight
## Cờ bật sau cảnh chết: FlagReveal chứa vật thưởng nghe cờ này
@export var reward_flag: StringName
## persistent_id của vật thưởng (có cờ này = đã nhặt)
@export var pickup_flag: StringName
## Kỹ năng vật thưởng nâng cấp. Không nâng được lúc boss chết thì cổng ra mở luôn
@export var upgrade_skill: AbilityData
## Cờ mở cổng ra: FlagReveal chứa cổng ra nghe cờ này
@export var exit_flag: StringName


func _ready() -> void:
	set_process(false)
	set_physics_process(false)
	if fight == null or reward_flag.is_empty() or pickup_flag.is_empty() or exit_flag.is_empty():
		push_warning("%s thiếu fight / reward_flag / pickup_flag / exit_flag: không có phần thưởng" % get_path())
		return
	if fight.is_defeated:
		# Đã thắng từ trước (nạp lại phòng, save cũ trước khi có phần thưởng): không còn cảnh chết để chờ
		_settle()
		return
	fight.defeated.connect(_on_defeated, CONNECT_ONE_SHOT)


func _on_defeated() -> void:
	var framing := _death_framing()
	if framing != null and framing.is_processing():
		await framing.finished
	await LootShower.when_done(get_tree())
	_settle()


func _settle() -> void:
	GameState.set_flag(reward_flag)
	if GameState.has_flag(exit_flag):
		return
	if GameState.has_flag(pickup_flag) or not _reward_claimable():
		GameState.set_flag(exit_flag)
		return
	GameState.progress_changed.connect(_on_progress_changed)


func _on_progress_changed() -> void:
	if not GameState.has_flag(pickup_flag):
		return
	GameState.progress_changed.disconnect(_on_progress_changed)
	GameState.set_flag(exit_flag)


## Cùng điều kiện với SkillUpgradePickup dạng sách: đã học kỹ năng và còn cấp kế tiếp
func _reward_claimable() -> bool:
	if upgrade_skill == null:
		return true
	var level := GameState.get_ability_level(upgrade_skill)
	return level > 0 and upgrade_skill.get_upgrade(level) != null


## Boss có cảnh chết (CameraCutscene death_framing) thì đợi nó; boss không có thì thưởng ngay
func _death_framing() -> CameraCutscene:
	if not is_instance_valid(fight.boss) or not &"death_framing" in fight.boss:
		return null
	return fight.boss.get(&"death_framing") as CameraCutscene
