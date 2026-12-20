class_name BossRushRun
extends Resource
## Một lượt Boss Rush: danh sách trận theo thứ tự và bộ đồ cố định cho mọi người chơi (không lấy từ save).

@export var stages: Array[BossRushStage] = []

@export_group("Kit")
## Độ khó cố định của lượt (id trong DifficultyRegistry)
@export var difficulty_id: StringName = &"easy"
## Cấp nâng máu tối đa (UpgradeData "max_health"): máu gốc 3 + cấp này
@export_range(0, 10) var max_health_upgrade_level: int = 2
## Số ô khắc bùa cố định
@export_range(0, 12) var charm_notches: int = 5
## Kỹ năng mở sẵn, ở cấp cao nhất (kỹ năng tiến hoá như Lốc xoáy có qua cấp của kỹ năng gốc)
@export var abilities: Array[AbilityData] = []
## Vũ khí có sẵn (đổi ở Tab)
@export var weapons: Array[WeaponData] = []
## Vũ khí cầm lúc bắt đầu
@export var starting_weapon: WeaponData
## Mở khoá mọi bùa trong danh mục vật phẩm; trận đầu không đeo bùa nào
@export var unlock_all_charms: bool = true
## Quái và boss có rơi Ngọc Hồn không
@export var currency_drops: bool = false

@export_group("Pacing")
## Chờ sau khi hạ boss rồi mới mở cổng / hiện kết quả (s): để cảnh boss chết diễn xong
@export_range(0.0, 10.0, 0.1) var victory_delay: float = 2.5
