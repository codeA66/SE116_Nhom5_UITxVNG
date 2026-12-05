class_name WeaponData
extends Resource
## Dữ liệu một vũ khí. Thêm vũ khí mới = thêm file .tres, không sửa code.

enum Slot { SWORD, BOW }

@export var slot: Slot = Slot.SWORD

@export var display_name: String = ""
## Biểu tượng gọn cho HUD và các ô nhỏ dùng chung.
@export var icon: Texture2D
## Tranh vũ khí trong inventory. Vũ khí cũ dùng lại icon nếu chưa có tranh.
@export var menu_art: Texture2D
## Mô tả ngắn trên màn Tab
@export_multiline var description: String = ""
## Model gắn vào tay khi cầm và hiển thị khi nằm trên đất
@export var model_scene: PackedScene
## Tỉ lệ model khi nằm trên đất (vật phẩm nhặt): model gốc mỗi vũ khí to nhỏ khác nhau, chỉnh để cân đối với nhân vật
@export var model_scale: float = 1.0
## Tầm đánh (m): từ tâm nhân vật tới mép xa của hitbox; mọi đòn trong combo dùng chung
@export var attack_range: float = 1.65
## Chuỗi đòn combo, chạy lần lượt từ đầu
@export var combo: Array[AttackData] = []

## Số ô năng lượng mỗi đòn (cung tiêu, kiếm không tiêu mà nạp khi trúng)
@export_range(0, 20) var energy_cost: int = 0
## Vũ khí mang sẵn nguyên tố (Kiếm Lửa...): cầm là có buff, không cần ghép, và không ghép thêm nguyên tố khác được
@export var built_in_fusion: FusionData

@export_group("Projectile")
## Để trống cho cận chiến; có scene thì Attack phóng đạn ở active_start.
@export var projectile_scene: PackedScene
@export_range(1.0, 100.0) var projectile_speed: float = 18.0
@export_range(0.1, 10.0) var projectile_lifetime: float = 1.5


func is_ranged() -> bool:
	return projectile_scene != null


func get_menu_art() -> Texture2D:
	return menu_art if menu_art else icon


## Chỉ số hiện trên màn Tab: mỗi dòng {label, value}. Loại vũ khí mới ghi đè để thêm chỉ số riêng, không sửa màn Tab
func get_stats(damage_bonus: int = 0) -> Array[Dictionary]:
	var stats: Array[Dictionary] = []
	var damage := 0
	for attack in combo:
		if attack:
			damage = maxi(damage, attack.damage)
	stats.append({"label": "Sát thương", "value": str(_damage_with_bonus(damage, damage_bonus))})
	if combo.size() > 1:
		stats.append({"label": "Chuỗi đòn", "value": tr("%d nhát") % combo.size()})
	stats.append({"label": "Tầm đánh", "value": "%s m" % String.num(attack_range, 1)})
	if energy_cost > 0:
		stats.append({"label": "Năng lượng", "value": tr("%d ô / đòn") % energy_cost})
	return stats


func _damage_with_bonus(damage: int, bonus: int) -> int:
	# DamageInfo chỉ cộng bonus khi bản thân đòn gây sát thương.
	return damage + maxi(bonus, 0) if damage > 0 else damage
