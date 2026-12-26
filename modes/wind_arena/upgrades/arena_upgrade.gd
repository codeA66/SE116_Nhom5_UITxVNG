class_name ArenaUpgrade
extends Resource
## Một nâng cấp chọn được giữa các đợt, chỉ có tác dụng trong lượt chơi này.
## Thêm nâng cấp = thêm một file .tres vào UpgradePool; hành vi mới = thêm lớp con ở upgrades/types.
## File .tres dùng chung cho mọi con cáo: không giữ trạng thái ở đây, trạng thái nằm ở FoxUpgrades.

@export var id: StringName
@export var title: String
@export_multiline var description: String
@export var icon: Texture2D
@export var tint: Color = Color(1.0, 0.62, 0.28)
## Cần có bạn mới có ích: chơi một mình thì không đưa ra
@export var needs_team: bool = false


## Chạy ở mọi máy, để ai cũng thấy đúng máu, tốc độ, vòng sáng của con cáo này
func on_added(_fox: ArenaFox) -> void:
	pass


## Phần sát thương cộng thêm của nhát này (0.5 = +50%). Chỉ hỏi ở máy của người chém
func get_damage_bonus(_fox: ArenaFox, _info: DamageInfo) -> float:
	return 0.0


func get_knockback_scale(_fox: ArenaFox, _info: DamageInfo) -> float:
	return 1.0


## Chỉ chạy ở máy của người giữ con cáo
func on_wave_cleared(_fox: ArenaFox) -> void:
	pass
