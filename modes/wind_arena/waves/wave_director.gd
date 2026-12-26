class_name WaveDirector
extends Node3D
## Cho từng đợt quái ra sân bằng vòng triệu hồi và báo khi sạch đợt. Không tự quyết đợt nào ra lúc nào.
## Các máy gọi cùng thứ tự đợt với cùng số người nên cùng con quái có cùng số hiệu, không phải gửi loại quái qua mạng.

signal wave_started(index: int, team_size: int)
signal enemy_spawned(id: int, enemy: Enemy)
signal wave_cleared(index: int)

@export var wave_set: ArenaWaveSet
@export var spots: Array[Marker3D] = []
@export var summon_pool: ObjectPool
@export var enemies_root: Node3D
## Quái trong sân nhìn thấy cáo ở mọi chỗ và không bao giờ bỏ về
@export var sight_range: float = 80.0

var _index: int = -1
var _alive: int = 0
var _next_id: int = 0
## Đang chờ vòng triệu hồi, chưa vào cây
var _waiting: Array[Enemy] = []


func _exit_tree() -> void:
	for enemy: Enemy in _waiting:
		enemy.free()
	_waiting.clear()


func get_wave_count() -> int:
	return wave_set.waves.size()


func get_wave(index: int) -> ArenaWave:
	return wave_set.waves[index]


func start_wave(index: int, team_size: int) -> void:
	# Máy người vào phòng: chủ phòng đã sang đợt mới thì đợt cũ chắc chắn sạch rồi
	finish_off()
	_index = index
	var wave := wave_set.waves[index]
	_alive = 0
	for i in wave.enemies.size():
		_alive += int(wave.appears_for(i, team_size))
	wave_started.emit(index, team_size)
	for i in wave.enemies.size():
		if not wave.appears_for(i, team_size):
			continue
		var enemy := wave.enemies[i].instantiate() as Enemy
		enemy.data = _make_arena_data(enemy.data, 1.0 + wave.extra_health_per_player * maxi(team_size - 1, 0))
		_waiting.append(enemy)
		var circle := summon_pool.acquire() as SummonCircle
		circle.summoned.connect(_on_summoned.bind(_next_id), CONNECT_ONE_SHOT)
		circle.finished.connect(summon_pool.release.bind(circle), CONNECT_ONE_SHOT)
		circle.radius = wave.circle_radius
		circle.play(enemy, enemies_root, spots[wave.get_spot(i) % spots.size()].global_position)
		_next_id += 1


## Hạ hết những con còn đứng
func finish_off() -> void:
	for node: Node in enemies_root.get_children():
		var enemy := node as Enemy
		if enemy and not enemy.is_dead():
			enemy.health.take_damage(enemy.health.current_health)


## Bản sao riêng: thông số quái của game chính giữ nguyên, và hạ quái ở đây không ghi vào Sổ Quái Vật
func _make_arena_data(source: EnemyData, health_scale: float) -> EnemyData:
	var data := source.duplicate() as EnemyData
	data.bestiary_id = &""
	data.max_health = roundi(data.max_health * health_scale)
	data.detect_range = sight_range
	data.lose_range = sight_range
	data.leash_range = sight_range
	return data


func _on_summoned(enemy: Enemy, id: int) -> void:
	_waiting.erase(enemy)
	# Chọn đuổi ai là việc của ArenaAggro
	enemy.sensor.set_deferred(&"monitoring", false)
	enemy.died.connect(_on_enemy_died, CONNECT_ONE_SHOT)
	enemy_spawned.emit(id, enemy)


func _on_enemy_died(_enemy: Enemy) -> void:
	_alive -= 1
	if _alive == 0:
		wave_cleared.emit(_index)
