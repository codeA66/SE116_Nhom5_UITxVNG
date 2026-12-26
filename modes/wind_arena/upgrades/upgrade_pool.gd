class_name UpgradePool
extends Resource
## Mọi nâng cấp có thể được đưa ra. Chỗ đứng trong danh sách cũng là số hiệu gửi qua mạng.

@export var upgrades: Array[ArenaUpgrade] = []


## Vài nâng cấp khác nhau mà con cáo này chưa có
func draw_offers(fox: ArenaFox, count: int) -> Array[ArenaUpgrade]:
	var has_team := fox.teammates.any(func(friend: ArenaFox) -> bool: return friend.is_present)
	var choices := upgrades.filter(func(upgrade: ArenaUpgrade) -> bool:
		return not fox.upgrades.has(upgrade) and (has_team or not upgrade.needs_team))
	choices.shuffle()
	return choices.slice(0, count)
