class_name ArenaWave
extends Resource
## Một đợt quái: con nào ra ở chỗ nào, từ mấy người chơi mới ra. Các mảng đi theo từng con.

@export var enemies: Array[PackedScene] = []
## Số thứ tự chỗ ra trong sân (WaveDirector.spots) của từng con; thiếu thì lấy lần lượt
@export var spots: PackedInt32Array = []

## Chỉ ra khi đội đông từ chừng này người; thiếu thì luôn ra
@export var min_players: PackedInt32Array = []


func appears_for(index: int, team_size: int) -> bool:
	return index >= min_players.size() or team_size >= min_players[index]


func get_spot(index: int) -> int:
	return spots[index] if index < spots.size() else index
