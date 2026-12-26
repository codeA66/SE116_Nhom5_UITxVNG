class_name LastStandUpgrade
extends DamageUpgrade
## Chỉ mạnh khi sắp gục.

@export_range(1, 20) var health_threshold: int = 1


func applies(fox: ArenaFox) -> bool:
	return fox.health.current_health <= health_threshold
