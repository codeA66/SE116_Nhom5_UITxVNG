extends Node
## Autoload "CombatFx": phát hiệu ứng chiến đấu dùng chung (trúng đòn, máu, quái chết) từ ObjectPool,
## nên bắn liên tục không instantiate() / queue_free() mỗi lần. Hiệu ứng tự nhả về pool khi xong.
## Vết máu trên sàn dùng một BloodStains số lượng cố định (vết cũ nhất bị tái dùng).

## Không chọn mặt tường hay thành bệ vì vết máu là mesh nằm ngang.
const MIN_BLOOD_FLOOR_NORMAL_Y: float = 0.6

@export_group("Hit Spark")
@export var hit_spark_scene: PackedScene = preload("res://assets/vfx/combat/hit_spark/hit_spark.tscn")
@export var hit_spark_pool_size: int = 6
## Trần số hiệu ứng chạy cùng lúc; vượt thì tái dùng cái cũ nhất. Giữ chi phí GPU (vẽ chồng cộng sáng) có giới hạn khi đánh đông quái
@export var max_active_hits: int = 6
## Điểm trúng thứ n trong cùng frame nhân cỡ với falloff^(n-1), không nhỏ hơn min_scale
@export_range(0.3, 1.0) var crowd_hit_falloff: float = 0.6
@export_range(0.1, 1.0) var crowd_hit_min_scale: float = 0.3

@export_group("Death Burst")
@export var death_burst_scene: PackedScene = preload("res://assets/vfx/combat/death_burst/death_burst.tscn")
@export var death_burst_pool_size: int = 3
@export var max_active_deaths: int = 3
@export var death_poof_sfx: AudioStream = preload("res://assets/audio/sfx/enemies/wildlife/enemy_death_poof.ogg")

@export_group("Arrow Impact")
@export var arrow_impact_scene: PackedScene = preload("res://assets/vfx/combat/arrow_impact/arrow_impact.tscn")
@export var arrow_impact_pool_size: int = 4
@export var max_active_arrow_impacts: int = 4

@export_group("Blood")
@export var blood_spray_scene: PackedScene = preload("res://assets/vfx/combat/blood/blood_spray.tscn")
@export var blood_spray_pool_size: int = 4
@export var max_active_blood: int = 4
## Số vết máu tối đa trên sàn; đầy thì vết cũ nhất bị tái dùng
@export var max_blood_stains: int = 48
## Bật: vết máu nằm lại tới khi rời khu (như Death's Door), không mờ sau vài giây
@export var blood_stains_persist: bool = true

var _hit_pool: ObjectPool
var _death_pool: ObjectPool
var _blood_pool: ObjectPool
var _arrow_impact_pool: ObjectPool
## Pool hiệu ứng trúng riêng của từng loại tên (tên gió...), mỗi scene một pool
var _arrow_impact_scene_pools: Dictionary[PackedScene, ObjectPool] = {}
var _stains: BloodStains
var _hit_frame: int = -1
var _hits_this_frame: int = 0
var _death_sfx_pool: Array[AudioStreamPlayer3D] = []
var _death_sfx_next: int = 0


func _ready() -> void:
	_hit_pool = _make_pool(hit_spark_scene, hit_spark_pool_size, &"HitSparkPool")
	_death_pool = _make_pool(death_burst_scene, death_burst_pool_size, &"DeathBurstPool")
	_blood_pool = _make_pool(blood_spray_scene, blood_spray_pool_size, &"BloodSprayPool")
	_arrow_impact_pool = _make_pool(arrow_impact_scene, arrow_impact_pool_size, &"ArrowImpactPool")
	_stains = BloodStains.new()
	_stains.name = &"BloodStains"
	_stains.max_stains = max_blood_stains
	_stains.persistent = blood_stains_persist
	add_child(_stains)
	# Vết nằm ở toạ độ khu cũ: xoá ngay lúc scene mới gắn vào (màn còn tối). zone_changed của SceneManager phát
	# sau khi màn đã sáng nên quá muộn; scene_changed còn bắt cả chỗ đổi scene không qua SceneManager
	get_tree().scene_changed.connect(_stains.clear)
	for i: int in 4:
		var player := AudioStreamPlayer3D.new()
		player.name = &"DeathSfx_%d" % i
		player.bus = &"SFX"
		player.unit_size = 24.0
		player.max_distance = 40.0
		player.attenuation_filter_cutoff_hz = 20500.0
		player.attenuation_filter_db = 0.0
		player.top_level = true
		add_child(player)
		_death_sfx_pool.append(player)
	# Tia trúng, nổ chết, máu chỉ xuất hiện khi có quái để đánh: khu không có quái (Hub) bỏ qua khi warmup.
	# Hiệu ứng tên cắm tường thì giữ vì bắn vào tường ở đâu cũng có
	var requirement := ShaderWarmupRequirement.new()
	requirement.name = &"EnemyCombatWarmup"
	requirement.targets = [_hit_pool, _death_pool, _blood_pool, _stains]
	var condition := ZoneTagWarmupCondition.new()
	condition.tag = ZoneTagWarmupCondition.ENEMY_COMBAT
	requirement.conditions = [condition]
	add_child(requirement)


## position: điểm trúng; direction: hướng tia bay; color: màu tia lửa; power > 1: đòn mạnh / kết liễu.
## cut_axis: hướng nét cắt (ngang); ZERO = lệch ngẫu nhiên so với direction. cut_scale: nhân độ dài/dày nét cắt
func spawn_hit(position: Vector3, direction: Vector3, color: Color = Color(1.0, 0.7, 0.25), effect_scale: float = 1.0, power: float = 1.0, cut_axis: Vector3 = Vector3.ZERO, cut_scale: float = 1.0) -> void:
	# Một nhát trúng nhiều quái cùng frame: mỗi điểm sau nhỏ dần để các lớp cộng sáng không chồng thành khối chói
	var frame := Engine.get_physics_frames()
	if frame != _hit_frame:
		_hit_frame = frame
		_hits_this_frame = 0
	var crowd := pow(crowd_hit_falloff, float(_hits_this_frame))
	_hits_this_frame += 1
	var fx := _acquire_capped(_hit_pool, max_active_hits) as HitSpark
	fx.play(position, direction, color, effect_scale * maxf(crowd, crowd_hit_min_scale), power, cut_axis, cut_scale)


## position: chân quái
func spawn_death(position: Vector3, color: Color = Color(1.0, 0.5, 0.2), effect_scale: float = 1.0) -> void:
	var fx := _acquire_capped(_death_pool, max_active_deaths) as DeathBurst
	fx.play(position, color, effect_scale)
	if death_poof_sfx != null and not _death_sfx_pool.is_empty():
		var player := _death_sfx_pool[_death_sfx_next]
		_death_sfx_next = (_death_sfx_next + 1) % _death_sfx_pool.size()
		player.global_position = position
		player.stream = death_poof_sfx
		player.pitch_scale = randf_range(0.92, 1.08)
		player.play()


## Phun máu hình nón theo direction; floor_y: độ cao mặt sàn (để máu rơi xuống đó và để vết)
func spawn_blood(
	position: Vector3, direction: Vector3, color: Color, floor_y: float, power: float = 1.0,
	kill: bool = false, droplet_scale: float = 1.0, floor_mask: int = 0
) -> void:
	var fx: BloodSpray = _acquire_capped(_blood_pool, max_active_blood) as BloodSpray
	fx.play(position, direction, color, floor_y, power, kill, droplet_scale, floor_mask)


## Dùng trong bước vật lý. Query được giữ lại ở phía VFX để nhiều đòn không tạo query mới.
func find_blood_floor(
	space: PhysicsDirectSpaceState3D, ray: PhysicsRayQueryParameters3D, origin: Vector3, depth: float
) -> Vector3:
	ray.from = origin
	ray.to = origin + Vector3.DOWN * depth
	var hit: Dictionary = space.intersect_ray(ray)
	if hit.is_empty():
		return Vector3.INF
	var normal: Vector3 = hit["normal"]
	if normal.y < MIN_BLOOD_FLOOR_NORMAL_Y:
		return Vector3.INF
	var position: Vector3 = hit["position"]
	return position


## Mũi tên trúng (tường hay quái): direction là hướng mũi tên bay tới
func spawn_arrow_impact(position: Vector3, direction: Vector3, effect_scale: float = 1.0) -> void:
	var fx := _acquire_capped(_arrow_impact_pool, max_active_arrow_impacts) as ArrowImpact
	fx.play(position, direction, effect_scale)


## Như spawn_arrow_impact nhưng dùng hiệu ứng riêng của loại tên (gốc scene là ArrowImpact)
func spawn_arrow_impact_scene(scene: PackedScene, position: Vector3, direction: Vector3, effect_scale: float = 1.0) -> void:
	var fx := _acquire_capped(prepare_arrow_impact_scene(scene), max_active_arrow_impacts) as ArrowImpact
	if fx == null:
		push_error("CombatFx: gốc scene hiệu ứng trúng phải là ArrowImpact: %s" % scene.resource_path)
		return
	fx.play(position, direction, effect_scale)


## Tạo (nếu chưa có) và trả về pool của scene hiệu ứng trúng; gọi sớm để không tạo node lúc đang bắn
func prepare_arrow_impact_scene(scene: PackedScene) -> ObjectPool:
	var pool: ObjectPool = _arrow_impact_scene_pools.get(scene)
	if pool == null:
		pool = _make_pool(scene, arrow_impact_pool_size, StringName("ArrowImpactPool_%s" % scene.resource_path.get_file().get_basename()))
		_arrow_impact_scene_pools[scene] = pool
	return pool


## Vết máu trên sàn tại world_position (y là mặt sàn); delay: chờ giọt rơi tới
func add_blood_stain(world_position: Vector3, size: float, color: Color, delay: float = 0.0, satellites: float = 3.0) -> void:
	_stains.add_stain(world_position, size, color, delay, satellites)


## Vũng máu lớn dưới xác
func spawn_puddle(feet_position: Vector3, size: float, color: Color) -> void:
	_stains.add_stain(feet_position, size, color, 0.0, 0.0)


func get_hit_pool() -> ObjectPool:
	return _hit_pool


func get_death_pool() -> ObjectPool:
	return _death_pool


func get_blood_pool() -> ObjectPool:
	return _blood_pool


func get_arrow_impact_pool() -> ObjectPool:
	return _arrow_impact_pool


func get_blood_stains() -> BloodStains:
	return _stains


func _acquire_capped(pool: ObjectPool, cap: int) -> Node:
	if cap > 0 and pool.get_active_count() >= cap:
		pool.release(pool.get_oldest_active())
	return pool.acquire()


func _make_pool(scene: PackedScene, size: int, pool_name: StringName) -> ObjectPool:
	var pool := ObjectPool.new()
	pool.name = pool_name
	pool.scene = scene
	pool.initial_size = size
	add_child(pool)
	return pool
