class_name SpawnerCage
extends StaticBody3D
## Lồng sinh quái: khi player ở trong vùng ActiveArea, cứ spawn_interval giây sinh một con (enemy_scene),
## không quá max_alive con còn sống cùng lúc. Player ra khỏi vùng thì ngừng sinh.
## Đánh vỡ lồng (hết máu) thì ngừng sinh hẳn; hạ nốt quái còn lại thì phát cleared và lưu cờ persistent_id.
## Có signal activated + is_active() như nguồn của StoneGate. Thêm loại quái mới chỉ cần đổi enemy_scene.
## Có shield (vật cản đốt được bọc quanh) thì lồng không nhận đòn cho tới khi shield cháy tan.
## Mỗi lần sinh: hiệu ứng tia lửa (spawn_fx, lấy từ pool) bay từ lồng tới chỗ quái, spawn_delay giây sau quái mới hiện.
## Chỉ con đầu do lồng sinh rơi tiền (loot_first_only): lồng sinh vô hạn nên không thành chỗ cày Ngọc Hồn.
## Đánh vỡ lồng thì rơi tiền (BreakLoot, bảng rơi chỉnh trong scene); có persistent_id thì cả game chỉ rơi một lần.
## Hiệu năng: chỉ dùng Timer + signal (vào/ra vùng, quái chết, lồng hết máu), không có _process.

signal spawned(enemy: Enemy)
## Một con do lồng sinh vừa chết (phát trước cleared nếu là con cuối): cho vật rơi đồ (KeyDrop) biết chỗ quái gục
signal enemy_died(enemy: Enemy)
signal broken
signal cleared
signal activated

@export var enemy_scene: PackedScene
## Thời gian giữa hai lần sinh (s)
@export_range(0.1, 60.0, 0.1) var spawn_interval: float = 4.0
## Số quái do lồng sinh còn sống tối đa cùng lúc
@export_range(1, 50) var max_alive: int = 3
## Quái xuất hiện trên vòng tròn quanh lồng, bán kính này (m)
@export_range(0.5, 10.0, 0.1) var spawn_radius: float = 2.2
## Vật cản bọc quanh lồng (BurnableBarrier: rào gỗ...). Để trống = chém được ngay
@export var shield: BurnableBarrier
## Cờ lưu khi đã phá lồng và hạ hết quái. Để trống = mỗi lần vào khu lại có lồng
@export var persistent_id: StringName
## Bật: chỉ con đầu tiên lồng sinh ra rơi tiền, các con sau không rơi. Có persistent_id thì con đầu cũng chỉ rơi một
## lần trong cả game (ra vào khu trước khi phá lồng không cày lại được)
@export var loot_first_only: bool = true
## Vùng player phải đứng trong để lồng hoạt động (hộp, tâm đáy tại active_area_offset so với lồng)
## Chờ bao lâu (s) từ lần đầu player bước vào vùng mới sinh con đầu. 0 = sinh ngay
@export_range(0.0, 10.0, 0.1) var start_delay: float = 0.0
@export var active_area_size: Vector3 = Vector3(14.0, 4.0, 18.0):
	set(value):
		active_area_size = value.max(Vector3.ONE * 0.5)
		_apply_area()
@export var active_area_offset: Vector3 = Vector3.ZERO:
	set(value):
		active_area_offset = value
		_apply_area()
@export_group("Hiệu ứng sinh quái")
## Hiệu ứng mỗi lần sinh (tia lửa từ lồng bay tới chỗ quái). Để trống = quái hiện ngay, không hiệu ứng
@export var spawn_fx: PackedScene = preload("res://objects/combat/spawner_cage/spawn_fx/cage_spawn_fx.tscn")
## Quái hiện ra sau hiệu ứng bấy nhiêu giây (người chơi kịp thấy chỗ quái ra)
@export_range(0.0, 3.0, 0.05) var spawn_delay: float = 0.5
## Quái nở từ nhỏ ra cỡ thật trong thời gian này (s)
@export_range(0.0, 1.0, 0.01) var appear_time: float = 0.2
@export_group("Feedback")
@export_range(0.0, 1.0) var break_trauma: float = 0.35
@export_range(0.01, 0.5) var hit_punch_time: float = 0.12

var is_broken: bool = false
var is_cleared: bool = false

var _woken: bool = false
var _alive: int = 0
var _player: Node3D
var _spawn_index: int = 0
var _loot_given: bool = false
var _punch: Tween
var _fx_pool: ObjectPool
## Quái đã tạo nhưng chưa vào cây (đang chờ hiệu ứng): rời cây giữa chừng thì tự giải phóng, không rò bộ nhớ
var _pending: Array[Enemy] = []

@onready var _health: HealthComponent = $HealthComponent
@onready var _hurtbox: HurtboxComponent = $HurtboxComponent
@onready var _area: Area3D = $ActiveArea
@onready var _area_shape: CollisionShape3D = $ActiveArea/CollisionShape3D
@onready var _timer: Timer = $SpawnTimer
@onready var _visual: Node3D = $Visual
@onready var _body_shape: CollisionShape3D = $CollisionShape3D
@onready var _enemies_root: Node3D = $Enemies
@onready var _break_loot: LootDropComponent = $BreakLoot


func _ready() -> void:
	_apply_area()
	if not persistent_id.is_empty():
		# Vỡ lồng rồi bỏ đi trước khi dọn hết quái thì lồng hiện lại: tiền vỡ lồng vẫn chỉ rơi một lần
		_break_loot.once_id = StringName(String(persistent_id) + ".break_loot")
	if not persistent_id.is_empty() and GameState.has_flag(persistent_id):
		# Giữ node (không queue_free) để cổng dùng lồng làm nguồn vẫn đọc được is_active()
		is_broken = true
		is_cleared = true
		_visual.hide()
		_body_shape.disabled = true
		_area.monitoring = false
		_retire_hurtbox(false)
		# Đã dọn thì rào chắc chắn đã cháy: bỏ luôn (rào không tự lưu trạng thái)
		if shield:
			shield.queue_free()
			shield = null
		return
	if shield and not shield.is_burned:
		_hurtbox.monitorable = false
		shield.burned_away.connect(_on_shield_burned, CONNECT_ONE_SHOT)
	if spawn_fx:
		# Hiệu ứng sinh quái lặp lại liên tục: dùng pool, không tạo / xoá mỗi lần
		_fx_pool = ObjectPool.new()
		_fx_pool.name = "SpawnFxPool"
		_fx_pool.scene = spawn_fx
		_fx_pool.initial_size = 1
		add_child(_fx_pool)
		add_to_group(ShaderWarmup.SOURCE_GROUP)
	_timer.wait_time = spawn_interval
	_timer.timeout.connect(_try_spawn)
	_area.body_entered.connect(_on_body_entered)
	_area.body_exited.connect(_on_body_exited)
	_hurtbox.hurt.connect(_on_hurt)
	_health.died.connect(_break)


## ShaderWarmup gọi lúc vào khu: hiệu ứng sinh quái và quái (chưa nằm trong cây) để lần sinh đầu không giật
func get_shader_warmup_sources() -> Array:
	var sources: Array = []
	if spawn_fx:
		sources.append(spawn_fx)
	if enemy_scene:
		sources.append(enemy_scene)
	return sources


func _exit_tree() -> void:
	for enemy: Enemy in _pending:
		if is_instance_valid(enemy) and enemy.get_parent() == null:
			enemy.free()
	_pending.clear()


func is_active() -> bool:
	return is_cleared


func is_shielded() -> bool:
	return shield != null and not shield.is_burned


func alive_count() -> int:
	return _alive


func _apply_area() -> void:
	if not is_node_ready():
		return
	var box: BoxShape3D = _area_shape.shape as BoxShape3D
	box.size = active_area_size
	_area_shape.position = active_area_offset + Vector3(0.0, active_area_size.y * 0.5, 0.0)


func _on_body_entered(body: Node3D) -> void:
	_player = body
	if is_broken:
		return
	if not _woken and start_delay > 0.0:
		_woken = true
		await get_tree().create_timer(start_delay, false).timeout
		# Ra khỏi vùng trong lúc chờ: lần vào sau sinh ngay
		if not is_inside_tree() or is_broken or not _area.overlaps_body(body):
			return
	_woken = true
	_timer.start(spawn_interval)
	# Sinh ngay con đầu để vào phòng là thấy lồng đang hoạt động. Gọi trễ: đang trong callback vật lý
	# nên không được thêm node có vùng va chạm ngay lúc này
	_try_spawn.call_deferred()


func _on_body_exited(body: Node3D) -> void:
	if body == _player:
		_timer.stop()


func _try_spawn() -> void:
	if is_broken or enemy_scene == null or _alive >= max_alive:
		return
	var enemy: Enemy = enemy_scene.instantiate() as Enemy
	if enemy == null:
		push_warning("SpawnerCage: enemy_scene không phải Enemy")
		return
	# Rải đều quanh lồng theo góc vàng để các con không chồng lên nhau
	var angle: float = float(_spawn_index) * 2.39996
	_spawn_index += 1
	var offset: Vector3 = Vector3(cos(angle), 0.0, sin(angle)) * spawn_radius
	var at: Vector3 = global_position + offset
	# Giữ chỗ ngay để lượt sinh sau không vượt max_alive trong lúc hiệu ứng đang chạy
	_alive += 1
	if _fx_pool:
		var fx: CageSpawnFx = _fx_pool.acquire() as CageSpawnFx
		fx.finished.connect(_fx_pool.release.bind(fx), CONNECT_ONE_SHOT)
		fx.play(global_position, at)
	if spawn_delay > 0.0:
		_pending.append(enemy)
		await get_tree().create_timer(spawn_delay, false).timeout
		_pending.erase(enemy)
		# Lồng vỡ / rời cây trong lúc chờ: bỏ con này
		if not is_inside_tree() or is_broken:
			enemy.free()
			_alive -= 1
			if is_inside_tree() and is_broken and _alive <= 0:
				_finish()
			return
	if loot_first_only:
		_limit_loot(enemy)
	_enemies_root.add_child(enemy)
	enemy.global_position = at
	enemy.died.connect(_on_enemy_died, CONNECT_ONE_SHOT)
	if appear_time > 0.0:
		var model: Node3D = enemy.get_node_or_null(^"Model") as Node3D
		if model:
			var full: Vector3 = model.scale
			model.scale = full * 0.2
			model.create_tween().tween_property(model, ^"scale", full, appear_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if is_instance_valid(_player):
		enemy.target = _player
	spawned.emit(enemy)


## Gọi ngay trước khi quái vào cây (sau hiệu ứng sinh): con bị bỏ giữa chừng không giữ mất lượt rơi tiền
func _limit_loot(enemy: Enemy) -> void:
	var loot := enemy.get_node_or_null(^"LootDropComponent") as LootDropComponent
	if loot == null:
		return
	if _loot_given:
		loot.enabled = false
		return
	_loot_given = true
	if not persistent_id.is_empty():
		loot.once_id = StringName(String(persistent_id) + ".first_loot")


func _on_enemy_died(enemy: Enemy) -> void:
	_alive -= 1
	enemy_died.emit(enemy)
	if is_broken and _alive <= 0:
		_finish()


func _on_shield_burned() -> void:
	if not is_broken:
		_hurtbox.set_deferred(&"monitorable", true)


func _on_hurt(_info: DamageInfo, _damage_taken: int) -> void:
	if is_broken:
		return
	if _punch:
		_punch.kill()
	_visual.scale = Vector3.ONE * 1.12
	_punch = create_tween()
	_punch.tween_property(_visual, ^"scale", Vector3.ONE, hit_punch_time)


func _break() -> void:
	if is_broken:
		return
	is_broken = true
	_timer.stop()
	_area.set_deferred(&"monitoring", false)
	_body_shape.set_deferred(&"disabled", true)
	_retire_hurtbox(true)
	if _punch:
		_punch.kill()
	var t: Tween = create_tween()
	t.tween_property(_visual, ^"scale", Vector3(1.3, 0.05, 1.3), 0.25)
	t.tween_callback(_visual.hide)
	if break_trauma > 0.0:
		ScreenShake.add_trauma(break_trauma)
	broken.emit()
	if _alive <= 0:
		_finish()


## Lồng vỡ: tắt hẳn shape của hurtbox và gỡ khỏi nhóm mục tiêu. Chỉ tắt monitorable là chưa đủ vì đòn chém quét
## (ShapeCast3D) và truy vấn vật lý vẫn bắt trúng Area, nên chỗ lồng đã vỡ vẫn "dính" đòn / hiệu ứng trúng.
func _retire_hurtbox(deferred: bool) -> void:
	_hurtbox.remove_from_group(HurtboxComponent.GROUP)
	if deferred:
		_hurtbox.set_deferred(&"monitorable", false)
	else:
		_hurtbox.monitorable = false
	for child: Node in _hurtbox.get_children():
		if child is CollisionShape3D:
			if deferred:
				(child as CollisionShape3D).set_deferred(&"disabled", true)
			else:
				(child as CollisionShape3D).disabled = true


func _finish() -> void:
	if is_cleared:
		return
	is_cleared = true
	if not persistent_id.is_empty():
		GameState.set_flag(persistent_id)
	cleared.emit()
	activated.emit()
