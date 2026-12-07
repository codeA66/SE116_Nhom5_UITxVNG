class_name FrostCaster
extends "res://entities/enemies/_base/enemy.gd"
## Pháp sư băng: kiểm tra đường ngắm bằng raycast tái sử dụng, bắn IceBolt từ ObjectPool
## và sinh mảng IceSurface tạm thời tại điểm va chạm rồi tự thu hồi về pool.

signal bolt_fired(bolt: Node)
signal ice_patch_spawned(patch: Area3D)

const CasterDataScript := preload("res://entities/enemies/ice/frost_caster/frost_caster_data.gd")
const SurfaceProbe := preload("res://objects/ice_hazards/_base/floor_surface_probe.gd")
const WINDUP_TIME := 0.5
const THROW_TIME := 0.42
const RELEASE_TIME := 0.13

@export_group("Visual")
@export var skin_material: Material
## Góc nghiêng tối đa khi trượt hết tốc độ (độ)
@export_range(0.0, 45.0, 0.5) var lean_angle: float = 12.0
## Độ nhanh nghiêng / thẳng lại
@export_range(0.1, 30.0, 0.1) var lean_speed: float = 8.0

var caster_data: Variant

var _los: bool = false
var _los_timer: float = 0.0
var _los_query: PhysicsRayQueryParameters3D

@onready var bolt_pool: ObjectPool = $BoltPool
@onready var patch_pool: ObjectPool = $PatchPool
@onready var _skin: Node3D = get_node_or_null(^"Model/Visual/Rig") as Node3D


func _ready() -> void:
	caster_data = data as CasterDataScript
	assert(caster_data != null, "%s: EnemyData phải là FrostCasterData" % name)
	assert(caster_data.get(&"bolt") != null, "%s: FrostCasterData thiếu bolt" % name)
	chase_state = &"FrostChase"
	attack_state = &"CastIceBolt"
	_apply_skin_material()
	_build_animations()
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
	_update_lean(delta)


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


func _apply_skin_material() -> void:
	if _skin == null or skin_material == null:
		return
	for node: Node in _skin.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := node as MeshInstance3D
		mesh_node.material_override = skin_material


func _build_animations() -> void:
	if _skin == null or _anim == null:
		return
	var body := _skin.find_child("Body", true, false) as Node3D
	var head := _skin.find_child("Head", true, false) as Node3D
	var arm := _skin.find_child("Arm_R", true, false) as Node3D
	var other_arm := _skin.find_child("Arm_L", true, false) as Node3D
	if body == null or head == null or arm == null or other_arm == null:
		return
	_anim.root_node = ^".."
	var library := AnimationLibrary.new()
	var idle := _clip(library, &"Idle", 1.6)
	idle.loop_mode = Animation.LOOP_LINEAR
	var walk := _clip(library, &"Walk", 1.0)
	walk.loop_mode = Animation.LOOP_LINEAR
	var run := _clip(library, &"Run", 0.7)
	run.loop_mode = Animation.LOOP_LINEAR
	var windup := _clip(library, &"Windup", WINDUP_TIME)
	var toss := _clip(library, &"Throw", THROW_TIME)
	var hurt := _clip(library, &"Hurt", 0.35)
	var death := _clip(library, &"Death", 0.8)
	var neutral := _clip(library, &"RESET", 0.05)

	for part: Node3D in [body, head, arm, other_arm]:
		_rotation(neutral, part, [0.0], [Vector3.ZERO])
		_rotation(idle, part, [0.0, 0.8, 1.6], [Vector3.ZERO, Vector3(0, 0, 0.035), Vector3.ZERO])
		_rotation(walk, part, [0.0, 0.5, 1.0], [Vector3.ZERO, Vector3(0, 0, 0.055), Vector3.ZERO])
		_rotation(run, part, [0.0, 0.35, 0.7], [Vector3.ZERO, Vector3(0, 0, 0.08), Vector3.ZERO])
		_rotation(hurt, part, [0.0, 0.08, 0.35], [Vector3.ZERO, Vector3(-0.17, 0, 0.1), Vector3.ZERO])
		var tilt := Vector3(0.12, 0, 1.3) if part == body else Vector3(0.2, 0.25, 0.2)
		_rotation(death, part, [0.0, 0.24, 0.8], [Vector3.ZERO, Vector3(-0.10, 0, 0), tilt])

	var raised := Vector3(-0.10, 1.12, -0.72)
	var released := Vector3(-0.08, -0.95, -0.24)
	_rotation(windup, arm, [0.0, WINDUP_TIME], [Vector3.ZERO, raised])
	_rotation(windup, body, [0.0, WINDUP_TIME], [Vector3.ZERO, Vector3(0.08, -0.18, 0)])
	_rotation(toss, arm, [0.0, RELEASE_TIME, THROW_TIME], [raised, released, Vector3.ZERO])
	_rotation(toss, body, [0.0, RELEASE_TIME, THROW_TIME], [Vector3(0.08, -0.18, 0), Vector3(-0.1, 0.14, 0), Vector3.ZERO])
	var body_path := NodePath("%s:position" % get_path_to(body))
	_track(death, body_path, [0.0, 0.8], [body.position, body.position - Vector3.UP * 0.44])
	_track(neutral, body_path, [0.0], [body.position])
	_anim.add_animation_library(&"", library)


func _clip(library: AnimationLibrary, clip_name: StringName, length: float) -> Animation:
	var clip := Animation.new()
	clip.length = length
	library.add_animation(clip_name, clip)
	return clip


func _rotation(clip: Animation, part: Node3D, times: Array[float], offsets: Array[Vector3]) -> void:
	var values: Array = []
	for offset in offsets:
		values.append(part.rotation + offset)
	_track(clip, NodePath("%s:rotation" % get_path_to(part)), times, values)


func _track(clip: Animation, path: NodePath, times: Array[float], values: Array) -> void:
	var track := clip.add_track(Animation.TYPE_VALUE)
	clip.track_set_path(track, path)
	for index in times.size():
		clip.track_insert_key(track, times[index], values[index])


func _update_lean(delta: float) -> void:
	if _skin == null:
		return
	var local := model.global_basis.inverse() * Vector3(velocity.x, 0.0, velocity.z)
	var limit := deg_to_rad(lean_angle)
	var speed := maxf(movement.max_speed, 0.01)
	var target_lean := Vector3(clampf(local.z / speed, -1.0, 1.0) * limit, 0.0, -clampf(local.x / speed, -1.0, 1.0) * limit)
	if is_dead():
		target_lean = Vector3.ZERO
	var weight := 1.0 - exp(-lean_speed * delta)
	_skin.rotation.x = lerpf(_skin.rotation.x, target_lean.x, weight)
	_skin.rotation.z = lerpf(_skin.rotation.z, target_lean.z, weight)
