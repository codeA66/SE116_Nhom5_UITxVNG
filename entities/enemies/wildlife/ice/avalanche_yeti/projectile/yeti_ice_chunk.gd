class_name YetiIceChunk
extends EnemyProjectile
## Cục băng của yeti: bay như đạn thường, vỡ (trúng cáo, chạm sàn, tường hay hết giờ) thì để lại vũng băng trơn.
## Vũng lấy từ một pool chung cho cả màn (đăng ký trên node chứa pool đạn) nên nhiều yeti không tạo trùng.

const POOL_REGISTRY := &"ice_puddle_pools"

@export var puddle_scene: PackedScene
@export var puddle_prewarm: int = 2

var _puddles: ObjectPool


func _begin_burst(color: Color) -> void:
	super(color)
	_spawn_puddle()


func _spawn_puddle() -> void:
	if puddle_scene == null:
		return
	if _puddles == null:
		_puddles = _find_pool()
	var puddle: IcePuddle = _puddles.acquire() as IcePuddle
	# finished(puddle) truyền sẵn đối tượng cho release
	if not puddle.finished.is_connected(_puddles.release):
		puddle.finished.connect(_puddles.release)
	puddle.start(global_position)


## Pool vũng nằm cạnh pool đạn (cùng vòng đời với màn chơi, không chết theo yeti)
func _find_pool() -> ObjectPool:
	var scope: Node = get_parent().get_parent() if get_parent() is ObjectPool else get_parent()
	var registry: Dictionary = scope.get_meta(POOL_REGISTRY, {})
	var pool: ObjectPool = registry.get(puddle_scene) as ObjectPool
	if pool == null or not is_instance_valid(pool):
		pool = ObjectPool.new()
		pool.name = &"IcePuddlePool"
		pool.scene = puddle_scene
		pool.initial_size = puddle_prewarm
		registry[puddle_scene] = pool
		scope.set_meta(POOL_REGISTRY, registry)
		# Thêm ngay (không deferred) để lấy vũng được trong cùng frame
		scope.add_child(pool)
	return pool
