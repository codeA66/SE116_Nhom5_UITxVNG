extends ZoneRoot
## Hồi máu khi vào đấu trường và chạy màn xuất hiện của Ashwing trước trận.

@onready var _fight: BossFight = $BossFight


func _ready() -> void:
	player_spawned.connect(_on_player_arrived)
	_fight.started.connect(_on_fight_started)
	super._ready()


func _on_player_arrived(player: Player) -> void:
	# Dùng luồng hồi máu chung để HUD và máu lưu trong GameState cùng cập nhật.
	player.health.heal_full()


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
