class_name ArenaAggro
extends Node
## Chọn con cáo cho từng con quái đuổi: gần nhất, trừ con đang gục hoặc không có trong sân. Chỉ chạy ở máy chủ phòng.
## Quái của game chính chỉ biết Player, nên việc này làm từ ngoài, không sửa quái.

@export var director: WaveDirector
@export var foxes: Array[ArenaFox] = []
@export_range(0.1, 5.0, 0.05, "suffix:s") var interval: float = 0.4
## Con kia phải gần hơn hẳn bấy nhiêu mới đổi mục tiêu, để quái không lưỡng lự
@export_range(0.0, 20.0, 0.1, "suffix:m") var switch_margin: float = 2.5

var _enemies: Array[Enemy] = []
var _timer: Timer


func start() -> void:
	_timer = Timer.new()
	_timer.wait_time = interval
	_timer.process_callback = Timer.TIMER_PROCESS_PHYSICS
	_timer.timeout.connect(refresh)
	add_child(_timer)
	_timer.start()
	director.enemy_spawned.connect(_on_enemy_spawned)
	for fox: ArenaFox in foxes:
		fox.downed.connect(refresh)
		fox.revived.connect(refresh)


func refresh() -> void:
	for enemy: Enemy in _enemies:
		# Đang ra đòn thì ra cho xong, không bẻ hướng giữa chừng
		if enemy.state_machine.current_state and enemy.state_machine.current_state.name != enemy.attack_state:
			enemy.target = _pick(enemy)


func _on_enemy_spawned(_id: int, enemy: Enemy) -> void:
	_enemies.append(enemy)
	enemy.died.connect(_enemies.erase, CONNECT_ONE_SHOT)
	enemy.target = _pick(enemy)


func _pick(enemy: Enemy) -> ArenaFox:
	var current := enemy.target as ArenaFox
	var best: ArenaFox = null
	var best_distance := INF
	for fox: ArenaFox in foxes:
		if not fox.is_standing():
			continue
		var distance := fox.global_position.distance_to(enemy.global_position)
		if fox == current:
			distance -= switch_margin
		if distance < best_distance:
			best_distance = distance
			best = fox
	return best
