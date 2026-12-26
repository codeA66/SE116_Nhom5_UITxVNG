class_name StatUpgrade
extends ArenaUpgrade
## Đổi thông số của con cáo một lần lúc nhận.

@export_group("Move")
@export_range(0.1, 5.0, 0.05) var move_speed_scale: float = 1.0
@export_range(0.0, 5.0, 0.05) var roll_cooldown_scale: float = 1.0
@export_group("Sword")
@export_range(0.1, 5.0, 0.05) var reach_scale: float = 1.0
@export_group("Health")
@export_range(0, 20) var extra_health: int = 0
@export_range(0, 20) var heal_each_wave: int = 0
@export_group("Rescue")
@export_range(0.1, 20.0, 0.1) var revive_speed_scale: float = 1.0
@export_range(0, 20) var revive_health_bonus: int = 0


func on_added(fox: ArenaFox) -> void:
	fox.movement.max_speed *= move_speed_scale
	fox.tuning.roll_cooldown *= roll_cooldown_scale
	if not is_equal_approx(reach_scale, 1.0):
		fox.hitbox.set_reach(fox.hitbox.get_reach() * reach_scale)
	if extra_health > 0:
		fox.health.set_max_health(fox.health.max_health + extra_health, true)
	fox.upgrades.revive_speed *= revive_speed_scale
	fox.upgrades.revive_health_bonus += revive_health_bonus


func on_wave_cleared(fox: ArenaFox) -> void:
	if heal_each_wave > 0 and not fox.health.is_dead():
		fox.health.set_current_health(fox.health.current_health + heal_each_wave)
