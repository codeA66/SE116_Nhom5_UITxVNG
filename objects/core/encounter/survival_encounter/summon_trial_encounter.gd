@tool
class_name SummonTrialEncounter
extends Encounter
## Trận thử thách triệu hồi: KHÔNG tự bắt đầu khi player bước vào; vật khác (tượng thử thách) gọi begin().
## Từ lúc bắt đầu, cứ summon_interval giây gọi một con (chọn ngẫu nhiên trong enemy_scenes) bằng vòng triệu hồi tại một
## điểm dưới SpawnPoints, không quá max_alive con sống cùng lúc, tới khi đủ total_to_summon con. Diệt hết số đó là thắng.
## Khác SurvivalEncounter (sống đủ giờ là thắng): ở đây phải hạ đủ số quái. Dùng chung Encounter nên rào / cờ / HUD
## nghe started / cleared như trận thường. Player chết thì khu tải lại từ checkpoint: trận chưa thắng tự về ban đầu.

## Vừa triệu hồi thêm một con: (đã gọi, tổng) cho HUD đếm
signal progress_changed(summoned: int, total: int)

## Khoảng gọi nhỏ hơn mức này coi như bằng mức này: tránh gọi nhiều lần trong một khung hình
const MIN_INTERVAL := 0.01

@export_group("Summon Trial")
## Các loại quái có thể được gọi (chọn ngẫu nhiên đều)
@export var enemy_scenes: Array[PackedScene] = []
## Tổng số quái phải hạ để thắng. 0 = thắng ngay khi bắt đầu
@export_range(0, 500) var total_to_summon: int = 30
## Số quái sống tối đa cùng lúc, tính cả con đang trong vòng triệu hồi (đủ thì tạm ngừng gọi)
@export_range(1, 50) var max_alive: int = 6
## Cứ bao nhiêu giây gọi thêm một con (khi còn chỗ)
@export_range(0.0, 30.0, 0.01) var summon_interval: float = 1.2
## Lệch ngẫu nhiên quanh điểm gọi (m), để quái gọi liên tiếp ở cùng điểm không chồng lên nhau
@export_range(0.0, 5.0, 0.1) var spot_jitter: float = 0.8

var _summoned: int = 0
## Đã thắng trong lần vào khu này (trận không đặt persistent_id vẫn biết đã thắng)
var _won: bool = false
var _clock: float = 0.0
var _spots: Array[Vector3] = []
var _summon_pool: ObjectPool
## Quái đang trong vòng triệu hồi (chưa vào cây): giữ để tự giải phóng nếu rời khu giữa chừng
var _summoning: Array[Enemy] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	super()
	set_physics_process(false)
	if Engine.is_editor_hint():
		return
	var points := get_node_or_null(^"SpawnPoints")
	if _is_won():
		if points != null:
			points.queue_free()
		return
	if points != null:
		for child in points.get_children():
			if child is Node3D:
				_spots.append((child as Node3D).global_position)
	_rng.randomize()
	_summon_pool = ObjectPool.new()
	_summon_pool.name = "SummonPool"
	_summon_pool.scene = WaveEncounter.SUMMON_SCENE
	_summon_pool.initial_size = mini(max_alive, 4)
	add_child(_summon_pool)


func _exit_tree() -> void:
	super()
	for enemy in _summoning:
		if is_instance_valid(enemy) and enemy.get_parent() == null:
			enemy.free()
	_summoning.clear()


func _physics_process(delta: float) -> void:
	if _summoned >= total_to_summon:
		set_physics_process(false)
		return
	_clock += delta
	var every := maxf(summon_interval, MIN_INTERVAL)
	while _clock >= every:
		_clock -= every
		if not _try_summon():
			# Đủ quái sống: bỏ phần nợ, không dồn một loạt khi có chỗ trống
			_clock = 0.0
			break


func _get_configuration_warnings() -> PackedStringArray:
	var warnings := PackedStringArray()
	if enemy_scenes.is_empty():
		warnings.append("Chưa có loại quái nào trong enemy_scenes.")
	return warnings


func get_shader_warmup_sources() -> Array:
	var sources := super()
	for scene in enemy_scenes:
		if scene != null and not sources.has(scene):
			sources.append(scene)
	sources.append(WaveEncounter.SUMMON_SCENE)
	return sources


## Bắt đầu thử thách (tượng gọi). Đang chạy hoặc đã thắng thì bỏ qua
func begin(player: Node3D) -> void:
	if _running or _is_won():
		return
	_player = player
	_running = true
	_summoned = 0
	_alive = 0
	# Gọi con đầu ngay khi hết start_delay, không chờ thêm một nhịp
	_clock = maxf(summon_interval, MIN_INTERVAL)
	_trigger.set_deferred("monitoring", false)
	_disconnect_progress()
	started.emit()
	if total_to_summon <= 0 or not _has_scene():
		if total_to_summon > 0:
			push_warning("%s: không có loại quái nào để gọi, tính là thắng luôn" % get_path())
		_finish()
		return
	if start_delay > 0.0:
		await get_tree().create_timer(start_delay, false, true).timeout
		if not is_inside_tree() or not _running:
			return
	set_physics_process(true)


## Trận này chỉ bắt đầu bằng begin(); start() của Encounter (bước vào vùng) không dùng
func start() -> void:
	pass


func get_summoned_count() -> int:
	return _summoned


## Số quái đang sống, tính cả con đang trong vòng triệu hồi
func get_alive_count() -> int:
	return _alive


func is_won() -> bool:
	return _is_won()


func _is_won() -> bool:
	return _won or (not persistent_id.is_empty() and GameState.has_flag(persistent_id))


func _has_scene() -> bool:
	for scene in enemy_scenes:
		if scene != null:
			return true
	return false


## Bước vào vùng chỉ ghi nhận player, không bắt đầu trận
func _on_body_entered(body: Node3D) -> void:
	if not _running:
		_player = body


func _try_summon() -> bool:
	if _alive >= max_alive or _summoned >= total_to_summon:
		return false
	var scene: PackedScene = enemy_scenes[_rng.randi_range(0, enemy_scenes.size() - 1)]
	if scene == null:
		# Ô trống: bỏ lượt này, lượt sau chọn lại (đã có ít nhất một scene hợp lệ)
		return true
	var node := scene.instantiate()
	var enemy := node as Enemy
	if enemy == null:
		push_error("%s: %s không phải quái (Enemy)" % [get_path(), scene.resource_path])
		node.free()
		return true
	var spot := global_position if _spots.is_empty() else _spots[_rng.randi_range(0, _spots.size() - 1)]
	var angle := _rng.randf() * TAU
	spot += Vector3(cos(angle), 0.0, sin(angle)) * _rng.randf_range(0.0, spot_jitter)
	# Đếm ngay khi bắt đầu triệu hồi: max_alive tính cả con chưa hiện, trận không xong trong lúc chờ
	_alive += 1
	_summoned += 1
	progress_changed.emit(_summoned, total_to_summon)
	_summoning.append(enemy)
	var circle := _summon_pool.acquire() as SummonCircle
	circle.summoned.connect(_on_summoned, CONNECT_ONE_SHOT)
	circle.finished.connect(_summon_pool.release.bind(circle), CONNECT_ONE_SHOT)
	circle.play(enemy, _enemies_root, spot)
	return true


func _on_summoned(enemy: Enemy) -> void:
	_summoning.erase(enemy)
	enemy.died.connect(_on_enemy_died, CONNECT_ONE_SHOT)
	if aggro_on_start and is_instance_valid(_player):
		enemy.target = _player


## Hết quái đang sống: chỉ thắng khi đã gọi đủ tổng
func _on_all_dead() -> void:
	if _summoned >= total_to_summon:
		set_physics_process(false)
		_finish()


func _finish() -> void:
	_won = true
	super()
