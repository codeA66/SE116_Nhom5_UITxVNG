class_name ArenaWave
extends Resource
## Một đợt quái: con nào ra ở chỗ nào, từ mấy người chơi mới ra. Các mảng đi theo từng con.

@export var enemies: Array[PackedScene] = []
## Số thứ tự chỗ ra trong sân (WaveDirector.spots) của từng con; thiếu thì lấy lần lượt
@export var spots: PackedInt32Array = []

## Chỉ ra khi đội đông từ chừng này người; thiếu thì luôn ra
@export var min_players: PackedInt32Array = []
## Chữ hiện lúc ra đợt, trống = "Đợt mấy"
@export var title: String
## Thêm mỗi người chơi từ người thứ hai thì máu quái tăng chừng này (0.8 = +80%)
@export_range(0.0, 5.0, 0.05) var extra_health_per_player: float = 0.0
## Vòng triệu hồi rộng bao nhiêu: quái to thì vòng to
@export_range(0.5, 10.0, 0.1, "suffix:m") var circle_radius: float = 1.2
## Sạch đợt này thì cả đội được tặng
@export var gifts: Array[ArenaUpgrade] = []


func appears_for(index: int, team_size: int) -> bool:
	return index >= min_players.size() or team_size >= min_players[index]


func get_spot(index: int) -> int:
	return spots[index] if index < spots.size() else index
