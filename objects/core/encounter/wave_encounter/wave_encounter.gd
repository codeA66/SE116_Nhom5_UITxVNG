@tool
class_name WaveEncounter
extends Encounter
## Trận đánh nhiều đợt: đợt 1 là quái đặt sẵn dưới Enemies (đứng ngủ yên như Encounter thường).
## Các đợt sau đặt dưới Waves/<tên đợt> theo thứ tự node; quái được gỡ khỏi cây lúc vào khu và chỉ xuất hiện khi
## đợt trước bị diệt hết: chờ wave_delay giây rồi triệu hồi bằng vòng triệu hồi đúng chỗ đặt trong editor.
## Diệt hết đợt cuối mới dọn trận (lưu cờ, mở barrier). Đợt rỗng bị bỏ qua.
## Thêm đợt / đổi quái chỉ cần thêm node trong scene, không sửa file này.

## Đợt mới bắt đầu (1 = đợt thứ hai, vì đợt đầu bắt đầu cùng trận)
signal wave_started(index: int)

const SUMMON_SCENE: PackedScene = preload("res://assets/vfx/enemies/shared/summon_circle/summon_circle.tscn")

## Nghỉ giữa hai đợt (s) trước khi vòng triệu hồi hiện
@export_range(0.0, 10.0, 0.05) var wave_delay: float = 1.5
## Rung màn hình khi một đợt mới bắt đầu
@export_range(0.0, 1.0) var wave_trauma: float = 0.15

## Quái các đợt sau (đã gỡ khỏi cây), theo thứ tự đợt
var _waves: Array[Array] = []
## Chỗ đặt (toạ độ thế giới) tương ứng từng quái
var _wave_spots: Array[Array] = []
var _wave_index: int = 0
var _summon_pool: ObjectPool

@onready var _waves_root: Node3D = get_node_or_null(^"Waves") as Node3D


func _ready() -> void:
	super()
	if Engine.is_editor_hint() or _waves_root == null:
		return
	if not persistent_id.is_empty() and GameState.has_flag(persistent_id):
		_waves_root.queue_free()
		_waves_root = null
		return
	var largest := 0
	for wave_node in _waves_root.get_children():
		var enemies: Array[Enemy] = []
		var spots: Array[Vector3] = []
		for child in wave_node.get_children():
			if child is Enemy:
				enemies.append(child as Enemy)
				spots.append((child as Enemy).global_position)
		# Gỡ khỏi cây: chưa tới lượt thì không xử lý, không va chạm, không bị thấy
		for enemy in enemies:
			wave_node.remove_child(enemy)
		_waves.append(enemies)
		_wave_spots.append(spots)
		largest = maxi(largest, enemies.size())
	if largest > 0:
		_summon_pool = ObjectPool.new()
		_summon_pool.name = "SummonPool"
		_summon_pool.scene = SUMMON_SCENE
		_summon_pool.initial_size = largest
		add_child(_summon_pool)


func _exit_tree() -> void:
	super()
	# Quái đợt chưa ra không có cha: tự giải phóng để không rò bộ nhớ
	for wave in _waves:
		for enemy: Enemy in wave:
			if is_instance_valid(enemy) and enemy.get_parent() == null:
				enemy.free()
	_waves.clear()


## ShaderWarmup: quái các đợt sau và vòng triệu hồi cũng phải nạp shader trước, tránh giật khi đợt mới ra
func get_shader_warmup_sources() -> Array:
	var sources := super()
	for wave in _waves:
		sources.append_array(wave)
	if not _waves.is_empty():
		sources.append(SUMMON_SCENE)
	return sources


func _on_all_dead() -> void:
	# Bỏ qua đợt rỗng; hết đợt thì dọn trận như Encounter thường
	while _wave_index < _waves.size() and _waves[_wave_index].is_empty():
		_wave_index += 1
	if _wave_index >= _waves.size():
		_finish()
		return
	var index := _wave_index
	_wave_index += 1
	# Đếm ngay quái của đợt sắp ra: trận không bị coi là xong trong lúc nghỉ / triệu hồi
	_alive = _waves[index].size()
	if wave_delay > 0.0:
		# Đếm theo khung vật lý: nhịp đợt không lệch khi máy yếu tụt FPS
		await get_tree().create_timer(wave_delay, false, true).timeout
		if not is_inside_tree():
			return
	_start_wave(index)


func _start_wave(index: int) -> void:
	wave_started.emit(index + 1)
	ScreenShake.add_trauma(wave_trauma)
	var enemies: Array = _waves[index]
	var spots: Array = _wave_spots[index]
	for i in enemies.size():
		var enemy: Enemy = enemies[i]
		var circle := _summon_pool.acquire() as SummonCircle
		circle.summoned.connect(_on_summoned, CONNECT_ONE_SHOT)
		circle.finished.connect(_summon_pool.release.bind(circle), CONNECT_ONE_SHOT)
		circle.play(enemy, _enemies_root, spots[i])
	enemies.clear()


func _on_summoned(enemy: Enemy) -> void:
	enemy.died.connect(_on_enemy_died, CONNECT_ONE_SHOT)
	if aggro_on_start and is_instance_valid(_player):
		enemy.target = _player
