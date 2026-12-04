@tool
class_name SurvivalEncounter
extends Encounter
## Trận sinh tồn: sống sót đủ survival_time giây là thắng, giết hết quái không thắng.
## Quái đặt sẵn dưới Enemies ra lúc trận bắt đầu như Encounter thường; sau đó cứ spawn_every giây gọi thêm một con
## bằng vòng triệu hồi tại một điểm ngẫu nhiên dưới SpawnPoints (không có điểm nào thì ra ở gốc trận).
## Loại quái chọn theo giai đoạn (SurvivalStage) đang hiệu lực. Hết giờ: quái còn lại biến mất rồi dọn trận.
## Thêm loại quái / đổi nhịp chỉ cần chỉnh Inspector, không sửa file này.

## Số giây còn lại (làm tròn lên) vừa đổi: cho HUD đếm ngược bắt vào
signal time_left_changed(seconds_left: int)

## Spawn_every nhỏ hơn mức này coi như bằng mức này: tránh gọi quá nhiều lần trong một khung hình
const MIN_SPAWN_EVERY := 0.01

@export_group("Survival")
## Thời gian phải sống sót (s). 0 = thắng ngay khi trận bắt đầu
@export_range(0.0, 600.0, 0.5) var survival_time: float = 45.0
## Cứ bao nhiêu giây gọi thêm một con
@export_range(0.0, 30.0, 0.05) var spawn_every: float = 3.0
## Số quái sống tối đa cùng lúc, tính cả con đang trong vòng triệu hồi (đủ thì tạm ngừng gọi)
@export_range(0, 50) var max_alive: int = 8
## Các giai đoạn theo thời gian; giai đoạn có start_time lớn nhất mà đã tới là giai đoạn đang hiệu lực
@export var stages: Array[SurvivalStage] = []

var _elapsed: float = 0.0
var _spawn_clock: float = 0.0
var _last_second: int = -1
var _survived: bool = false
var _sorted_stages: Array[SurvivalStage] = []
var _spots: Array[Vector3] = []
var _summon_pool: ObjectPool
## Quái đang trong vòng triệu hồi (chưa vào cây): giữ để tự giải phóng nếu rời phòng giữa chừng
var _summoning: Array[Enemy] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	super()
	set_physics_process(false)
	if Engine.is_editor_hint():
		return
	var points := get_node_or_null(^"SpawnPoints")
	if not persistent_id.is_empty() and GameState.has_flag(persistent_id):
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
	started.connect(_begin_survival)


func _exit_tree() -> void:
	super()
	for enemy in _summoning:
		if is_instance_valid(enemy) and enemy.get_parent() == null:
			enemy.free()
	_summoning.clear()


func _physics_process(delta: float) -> void:
	_elapsed += delta
	_emit_time_left()
	if _elapsed >= survival_time:
		_end_survival()
		return
	_spawn_clock += delta
	var every := maxf(spawn_every, MIN_SPAWN_EVERY)
	while _spawn_clock >= every:
		_spawn_clock -= every
		if not _try_spawn():
			# Đủ quái hoặc không có quái để gọi: bỏ phần nợ, không dồn một loạt khi có chỗ trống
			_spawn_clock = 0.0
			break


## ShaderWarmup: quái các giai đoạn và vòng triệu hồi cũng nạp shader trước, tránh giật khi quái mới ra
func get_shader_warmup_sources() -> Array:
	var sources := super()
	for stage in stages:
		if stage != null:
			for scene in stage.enemies:
				if scene != null and not sources.has(scene):
					sources.append(scene)
	sources.append(WaveEncounter.SUMMON_SCENE)
	return sources


func start() -> void:
	if _running or _survived:
		return
	if has_pending_enemies():
		super()
		return
	# Không có quái đặt sẵn: Encounter thường sẽ không bắt đầu, trận sinh tồn thì vẫn chạy đồng hồ
	_running = true
	_trigger.set_deferred("monitoring", false)
	_disconnect_progress()
	started.emit()


## Số giây còn phải sống sót
func get_time_left() -> float:
	return maxf(survival_time - _elapsed, 0.0) if not _survived else 0.0


## Số quái đang sống, tính cả con đang trong vòng triệu hồi
func get_alive_count() -> int:
	return _alive


func _begin_survival() -> void:
	_elapsed = 0.0
	_spawn_clock = 0.0
	_last_second = -1
	_sorted_stages.clear()
	for stage in stages:
		if stage != null:
			_sorted_stages.append(stage)
	_sorted_stages.sort_custom(func(a: SurvivalStage, b: SurvivalStage) -> bool: return a.start_time < b.start_time)
	_emit_time_left()
	if survival_time <= 0.0:
		_end_survival()
		return
	set_physics_process(true)


func _emit_time_left() -> void:
	var second := ceili(maxf(survival_time - _elapsed, 0.0))
	if second != _last_second:
		_last_second = second
		time_left_changed.emit(second)


func _try_spawn() -> bool:
	if _alive >= max_alive:
		return false
	var scenes := _current_scenes()
	if scenes.is_empty():
		return false
	var scene: PackedScene = scenes[_rng.randi_range(0, scenes.size() - 1)]
	if scene == null:
		return false
	var enemy := scene.instantiate() as Enemy
	if enemy == null:
		return false
	var spot := global_position if _spots.is_empty() else _spots[_rng.randi_range(0, _spots.size() - 1)]
	# Đếm ngay khi bắt đầu triệu hồi: max_alive tính cả con chưa hiện
	_alive += 1
	_summoning.append(enemy)
	var circle := _summon_pool.acquire() as SummonCircle
	circle.summoned.connect(_on_summoned, CONNECT_ONE_SHOT)
	circle.finished.connect(_summon_pool.release.bind(circle), CONNECT_ONE_SHOT)
	circle.play(enemy, _enemies_root, spot)
	return true


func _current_scenes() -> Array[PackedScene]:
	var current: Array[PackedScene] = []
	for stage in _sorted_stages:
		if stage.start_time > _elapsed:
			break
		current = stage.enemies
	return current


func _on_summoned(enemy: Enemy) -> void:
	_summoning.erase(enemy)
	if _survived:
		# Vòng triệu hồi dở dang lúc hết giờ: quái không được ra nữa
		enemy.queue_free()
		return
	enemy.died.connect(_on_enemy_died, CONNECT_ONE_SHOT)
	if aggro_on_start and is_instance_valid(_player):
		enemy.target = _player


func _spawn(enemy: Enemy) -> void:
	if _survived:
		# Encounter.start() còn đang gọi lần lượt quái đặt sẵn sau khi đã thắng (survival_time 0)
		_discard(enemy)
		return
	super(enemy)


## Hết quái không thắng: trận sinh tồn chỉ thắng khi hết giờ
func _on_all_dead() -> void:
	pass


func _finish() -> void:
	if not _survived:
		return
	super()


func _end_survival() -> void:
	if _survived:
		return
	_survived = true
	set_physics_process(false)
	_elapsed = survival_time
	_emit_time_left()
	for child in _enemies_root.get_children():
		if child is Enemy:
			_discard(child as Enemy)
	_alive = 0
	_finish()


func _discard(enemy: Enemy) -> void:
	if not is_instance_valid(enemy):
		return
	if enemy.died.is_connected(_on_enemy_died):
		enemy.died.disconnect(_on_enemy_died)
	if enemy.is_inside_tree():
		enemy.queue_free()
	else:
		enemy.free()
