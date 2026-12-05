class_name FrostCaster
extends "res://entities/enemies/_base/enemy.gd"
## Pháp sư băng: kiểm tra đường ngắm bằng raycast tái sử dụng, bắn IceBolt từ ObjectPool
## và sinh mảng IceSurface tạm thời tại điểm va chạm rồi tự thu hồi về pool.

signal bolt_fired(bolt: Node)
signal ice_patch_spawned(patch: Area3D)

const CasterDataScript := preload("res://entities/enemies/ice/frost_caster/frost_caster_data.gd")
const SurfaceProbe := preload("res://objects/ice_hazards/_base/floor_surface_probe.gd")

var caster_data: Variant

var _los: bool = false
var _los_timer: float = 0.0
var _los_query: PhysicsRayQueryParameters3D

@onready var bolt_pool: ObjectPool = $BoltPool
@onready var patch_pool: ObjectPool = $PatchPool


func _ready() -> void:
	caster_data = data as CasterDataScript
	assert(caster_data != null, "%s: EnemyData phải là FrostCasterData" % name)
	assert(caster_data.get(&"bolt") != null, "%s: FrostCasterData thiếu bolt" % name)
	chase_state = &"FrostChase"
	attack_state = &"CastIceBolt"
	super()
	_los_query = PhysicsRayQueryParameters3D.new()
	_los_query.collision_mask = int(caster_data.get(&"los_mask"))
	_los_query.exclude = [get_rid()]
	patch_pool.configure_instance = func(node: Node) -> void:
		if node is Node3D:
			(node as Node3D).top_level = true
	died.connect(_on_caster_died)


func _exit_tree() -> void:
	if is_instance_valid(patch_pool):
		patch_pool.release_all()
	if is_instance_valid(bolt_pool):
		bolt_pool.release_all()


func _pre_state_update(delta: float) -> void:
	super(delta)
	_los_timer = maxf(_los_timer - delta, 0.0)


func can_attack() -> bool:
	return caster_data != null and caster_data.get(&"bolt") != null and _attack_cooldown_left <= 0.0 and distance_to_target() <= data.attack_range


func has_line_of_sight() -> bool:
	if _los_timer > 0.0:
		return _los
	_los_timer = float(caster_data.get(&"los_check_interval"))
	if not has_target():
		_los = false
		return false
	_los_query.from = global_position + Vector3.UP * float(caster_data.get(&"muzzle_height"))
	_los_query.to = target.global_position + Vector3.UP * float(caster_data.get(&"target_height"))
	_los = get_world_3d().direct_space_state.intersect_ray(_los_query).is_empty()
	return _los


func invalidate_line_of_sight() -> void:
	_los_timer = 0.0


func fire_bolt(direction: Vector3) -> Area3D:
	var bolt: Area3D = bolt_pool.acquire() as Area3D
	if not bolt.is_connected(&"finished", bolt_pool.release):
		bolt.connect(&"finished", bolt_pool.release)
	if not bolt.is_connected(&"impacted", _on_bolt_impacted):
		bolt.connect(&"impacted", _on_bolt_impacted)
	var origin: Vector3 = global_position + Vector3.UP * float(caster_data.get(&"muzzle_height"))
	var bolt_res: Resource = caster_data.get(&"bolt") as Resource
	bolt.call(&"launch", bolt_res, origin, direction, self)
	bolt_fired.emit(bolt)
	return bolt


func _on_bolt_impacted(hit_pos: Vector3, bolt_res: Resource) -> void:
	if bolt_res == null or not is_inside_tree():
		return
	# Trì hoãn sinh vùng băng ra ngoài callback vật lý (tránh bị khóa set_monitorable/add_child lúc flush query)
	_spawn_ice_patch.call_deferred(hit_pos, bolt_res)


func _spawn_ice_patch(hit_pos: Vector3, bolt_res: Resource) -> void:
	if not is_instance_valid(self) or not is_inside_tree() or not is_instance_valid(patch_pool):
		return
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state if get_world_3d() != null else null
	var orig_size: Vector3 = bolt_res.get(&"patch_size") as Vector3
	var probe: Dictionary = SurfaceProbe.probe_surface(space, hit_pos, maxf(orig_size.x, orig_size.z) * 0.5)
	if not bool(probe.get("valid", false)):
		return
	var patch: Area3D = patch_pool.acquire() as Area3D
	patch.top_level = true
	patch.global_position = probe["position"] as Vector3
	patch.global_basis = probe["basis"] as Basis
	var max_span: float = float(probe["radius"]) * 2.0
	patch.set(&"zone_size", Vector3(minf(orig_size.x, max_span), orig_size.y, minf(orig_size.z, max_span)))
	ice_patch_spawned.emit(patch)
	var duration: float = maxf(float(bolt_res.get(&"patch_duration")), 0.05)
	get_tree().create_timer(duration).timeout.connect(func() -> void:
		if is_instance_valid(self) and is_instance_valid(patch_pool) and is_instance_valid(patch):
			patch_pool.release(patch)
	)


func _on_caster_died(_enemy: Enemy) -> void:
	for node: Node in bolt_pool.get_active():
		node.call(&"dissipate")
