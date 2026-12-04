class_name RewardData
extends Resource
## Phần thưởng tiến trình tặng một lần (NPC, rương...), tách khỏi bảng nâng cấp mua bằng tiền.
## Có hiệu lực khi cờ unlock_flag bật: không cần thêm dữ liệu save, save cũ đã có cờ cũng tự nhận.
## Thêm phần thưởng mới = tạo .tres rồi gán vào RewardCatalog, không sửa code.

@export var id: StringName
## Dòng chữ lớn trên màn nhận thưởng
@export var title: String = "Nâng cấp"
@export var accent_color: Color = Color(0.94, 0.73, 0.44)
## Cờ trong GameState; bật = đã nhận
@export var unlock_flag: StringName
@export var entries: Array[RewardEntry] = []


func is_valid() -> bool:
	if id.is_empty() or unlock_flag.is_empty() or entries.is_empty():
		return false
	for entry: RewardEntry in entries:
		if entry == null or not entry.is_valid():
			return false
	return true


func collect_stat_bonuses(totals: Dictionary[StringName, float]) -> void:
	for entry: RewardEntry in entries:
		entry.effect.collect_stat_bonuses(1, totals)


func get_notch_bonus() -> int:
	var total := 0
	for entry: RewardEntry in entries:
		total += entry.effect.get_notch_bonus(1)
	return total
