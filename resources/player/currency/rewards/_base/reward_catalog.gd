class_name RewardCatalog
extends Resource
## Danh mục mọi phần thưởng tiến trình: GameState tra theo cờ để cộng máu / ô bùa.

@export var rewards: Array[RewardData] = []


## Phần thưởng hợp lệ, bỏ trùng id (cảnh báo để sửa dữ liệu)
func get_valid() -> Array[RewardData]:
	var result: Array[RewardData] = []
	var seen: Dictionary[StringName, bool] = {}
	for reward: RewardData in rewards:
		if reward == null or not reward.is_valid():
			push_warning("Bỏ phần thưởng không hợp lệ: %s" % (reward.resource_path if reward else "<null>"))
			continue
		if seen.has(reward.id):
			push_warning("Trùng id phần thưởng: %s" % reward.id)
			continue
		seen[reward.id] = true
		result.append(reward)
	return result
