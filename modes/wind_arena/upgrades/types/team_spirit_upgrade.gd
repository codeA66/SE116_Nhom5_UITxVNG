class_name TeamSpiritUpgrade
extends DamageUpgrade
## Chỉ mạnh khi có bạn còn đứng ở gần.

@export_range(0.5, 40.0, 0.5, "suffix:m") var radius: float = 5.0


func applies(fox: ArenaFox) -> bool:
	return fox.teammates.any(func(friend: ArenaFox) -> bool:
		return friend.is_standing() and friend.global_position.distance_to(fox.global_position) <= radius)
