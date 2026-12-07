extends ZoneRoot
## Hồi máu khi vào đấu trường, chạy màn xuất hiện và đưa Foxy về miếu Tier 3 khi thua.

## Thua ở đấu trường thì về checkpoint đầu tier 3 (map Gió đã tách theo tier)
const TIER_THREE_SCENE := "res://levels/zone_1_wind/level_1/tiers/tier_3.tscn"
const OFFERINGS_COMPLETED := &"level_1.tier3_offerings_completed"
const OFFERING_CHECKPOINT := &"level_1.tier3_boss_gate"
const TIER_THREE_ENTRY_CHECKPOINT := &"level_1.tier3_entry"

@onready var _fight: BossFight = $BossFight


func _ready() -> void:
	player_spawned.connect(_on_player_arrived)
	_fight.started.connect(_on_fight_started)
	super._ready()


func _on_player_arrived(player: Player) -> void:
	# Dùng luồng hồi máu chung để HUD và máu lưu trong GameState cùng cập nhật.
	player.health.heal_full()
	player.register_local_respawn(_respawn_at_tier_three_checkpoint)


func _respawn_at_tier_three_checkpoint(_player: Player) -> void:
	# Khi mở riêng arena để thử, miếu phòng hiến tế có thể chưa được mở.
	var checkpoint := OFFERING_CHECKPOINT if GameState.has_flag(OFFERINGS_COMPLETED) else TIER_THREE_ENTRY_CHECKPOINT
	SceneManager.change_zone(TIER_THREE_SCENE, checkpoint, true)


func _on_fight_started(boss: Node3D) -> void:
	var ashwing := boss as AshwingDrake
	if ashwing == null or not ashwing.target is Player:
		return
	ashwing.play_introduction(ashwing.target as Player)
	if not ashwing.intro.is_playing_intro():
		return

	ashwing.set_physics_process(false)
	ashwing.hurtbox.invulnerable = true
	await ashwing.intro.finished
	if is_instance_valid(ashwing):
		ashwing.hurtbox.invulnerable = false
		ashwing.set_physics_process(true)
