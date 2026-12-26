class_name IcicleTremorController
extends Node3D
## Bộ điều phối chông băng toàn map: tích điểm rung chấn từ IceTremorBus, đạt mốc mới thả đợt chông và tự giảm khi yên tĩnh.
## Chỉ bật _process khi điểm tremor > 0 để tối ưu hiệu năng.

signal wave_triggered(origin: Vector3, count: int)
signal tremor_changed(current: float, threshold: float)

const WORLD_FLOOR_MASK: int = 1
const GOLDEN_ANGLE: float = 2.39996323
const MIN_FLOOR_NORMAL_Y: float = 0.7
const TremorBus := preload("res://objects/ice_hazards/_base/ice_tremor_bus.gd")
const FallingIcicleScript := preload("res://objects/ice_hazards/falling_icicle/falling_icicle.gd")
const SurfaceProbe := preload("res://objects/ice_hazards/_base/floor_surface_probe.gd")

@export_group("Tremor Wave")
@export var icicle_scene: PackedScene = preload("res://objects/ice_hazards/falling_icicle/falling_icicle.tscn")
@export_range(1, 12) var drop_count: int = 4
@export_range(2.0, 25.0, 0.5) var spawn_radius: float = 10.0
@export_range(1.0, 8.0, 0.1) var min_spacing: float = 3.2
@export_range(4.0, 50.0, 0.5) var activation_radius: float = 22.0
@export_range(0.1, 20.0, 0.1) var cooldown: float = 2.0
@export_range(0.05, 5.0, 0.05) var warn_duration: float = 1.0
@export_range(0.5, 6.0, 0.1) var impact_radius: float = 2.2
@export_range(1, 1000) var impact_damage: int = 200
@export_range(0.0, 20.0, 0.5) var impact_knockback: float = 5.0
@export var target_player_first: bool = true
@export_range(1, 16) var pool_initial_size: int = 6

@export_group("Tremor Meter")
## Điểm rung chấn tích lũy cần đạt để thả 1 đợt chông băng (sau khi thả sẽ trừ mốc này)
@export_range(1.0, 100.0, 0.5) var tremor_threshold: float = 10.0
## Thời gian yên tĩnh (s) trước khi điểm bắt đầu tụt dần về 0
@export_range(0.0, 30.0, 0.1) var decay_delay: float = 4.0
## Tốc độ giảm điểm mỗi giây sau khi hết decay_delay
@export_range(0.0, 40.0, 0.5) var decay_rate: float = 2.0
## Điểm tremor nhỏ cộng thêm khi mỗi chông băng của đợt vừa thả rơi chạm đất
@export_range(0.0, 10.0, 0.5) var icicle_impact_tremor_points: float = 1.5

var _tremor_points: float = 0.0
var _last_tremor_msec: int = 0
var _cooldown_end_msec: int = 0
var _subscribed: bool = false
var _player: Node3D
var _rng := RandomNumberGenerator.new()

@onready var _pool: ObjectPool = $IciclePool


func _ready() -> void:
	set_process(false)
	set_physics_process(false)
	_rng.randomize()
	_pool.scene = icicle_scene
	_pool.configure_instance = func(node: Node) -> void:
		if node is FallingIcicleScript:
			node.set(&"trigger_mode", FallingIcicleScript.TriggerMode.ONE_SHOT)
	_pool.reserve(pool_initial_size)
	_cache_player()
	_subscribe()


func _enter_tree() -> void:
	if is_node_ready():
		_subscribe()


func _exit_tree() -> void:
	_unsubscribe()


func _process(delta: float) -> void:
	if _tremor_points <= 0.0:
		_tremor_points = 0.0
		set_process(false)
		return
	if decay_rate <= 0.0:
		return
	if Time.get_ticks_msec() - _last_tremor_msec < int(decay_delay * 1000.0):
		return
	_tremor_points = maxf(0.0, _tremor_points - decay_rate * delta)
	tremor_changed.emit(_tremor_points, tremor_threshold)
	if _tremor_points <= 0.0:
		set_process(false)


func get_tremor_points() -> float:
	return _tremor_points


func reset_tremor() -> void:
	_tremor_points = 0.0
	_cooldown_end_msec = 0
	set_process(false)
	tremor_changed.emit(0.0, tremor_threshold)


func _subscribe() -> void:
	if not _subscribed and is_inside_tree():
		TremorBus.subscribe(_on_tremor)
		_subscribed = true


func _unsubscribe() -> void:
	if _subscribed:
		TremorBus.unsubscribe(_on_tremor)
		_subscribed = false


func _cache_player() -> void:
	var parent_node: Node = get_parent()
	if parent_node != null:
		_player = parent_node.get_node_or_null(^"Player") as Node3D
		if parent_node is ZoneRoot:
			var zr: ZoneRoot = parent_node as ZoneRoot
			if not zr.player_spawned.is_connected(_on_player_spawned):
				zr.player_spawned.connect(_on_player_spawned)


func _on_player_spawned(p: Player) -> void:
	_player = p


func _resolve_player() -> Node3D:
	if is_instance_valid(_player):
		return _player
	var parent_node: Node = get_parent()
	if parent_node != null:
		_player = parent_node.get_node_or_null(^"Player") as Node3D
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player") as Node3D
	return _player


func _on_tremor(world_pos: Vector3, radius: float, intensity: float, _source: Node) -> void:
	if intensity <= 0.0:
		return
	_tremor_points += intensity
	_last_tremor_msec = Time.get_ticks_msec()
	set_process(true)
	tremor_changed.emit(_tremor_points, tremor_threshold)

	if _tremor_points < tremor_threshold:
		return
	if Time.get_ticks_msec() < _cooldown_end_msec:
		return

	_tremor_points = maxf(0.0, _tremor_points - tremor_threshold)
	_cooldown_end_msec = Time.get_ticks_msec() + int(cooldown * 1000.0)
	tremor_changed.emit(_tremor_points, tremor_threshold)

	var effective_radius: float = activation_radius if radius <= 0.0 else minf(activation_radius, radius)
	var points: Array[Dictionary] = _pick_drop_points(world_pos, effective_radius)
	if points.is_empty():
		return

	var spawned: int = 0
	for pt: Dictionary in points:
		var node: Node = _pool.acquire()
		if not (node is FallingIcicleScript):
			_pool.release(node)
			continue
		var icicle: Node3D = node as Node3D
		icicle.set(&"warn_duration", warn_duration)
		icicle.set(&"impact_radius", impact_radius)
		icicle.set(&"impact_damage", impact_damage)
		icicle.set(&"impact_knockback", impact_knockback)
		icicle.set(&"impact_tremor_points", icicle_impact_tremor_points)
		icicle.set(&"impact_tremor_radius", activation_radius)
		icicle.global_position = pt["position"] as Vector3
		if not icicle.is_connected(&"finished", _on_icicle_finished):
			icicle.connect(&"finished", _on_icicle_finished, CONNECT_ONE_SHOT)
		icicle.call(&"trigger_now")
		icicle.call(&"align_to_surface", pt["normal"] as Vector3)
		spawned += 1

	if spawned > 0:
		wave_triggered.emit(world_pos, spawned)


func _pick_drop_points(origin: Vector3, effective_radius: float) -> Array[Dictionary]:
	var chosen: Array[Dictionary] = []
	var positions: Array[Vector3] = []
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state if get_world_3d() != null else null
	if space == null:
		return chosen

	var origin_probe: Dictionary = SurfaceProbe.probe_surface(space, origin, 0.5)
	var origin_floor: Vector3 = origin_probe["position"] as Vector3 if bool(origin_probe.get("valid", false)) else origin

	if target_player_first:
		var p: Node3D = _resolve_player()
		if is_instance_valid(p):
			var dx: float = p.global_position.x - origin_floor.x
			var dz: float = p.global_position.z - origin_floor.z
			if dx * dx + dz * dz <= effective_radius * effective_radius and SurfaceProbe.is_same_room(space, origin_floor, p.global_position):
				var p_probe: Dictionary = SurfaceProbe.probe_surface(space, p.global_position, impact_radius)
				if bool(p_probe.get("valid", false)) and SurfaceProbe.is_same_room(space, origin_floor, p_probe["position"] as Vector3):
					chosen.append(p_probe)
					positions.append(p_probe["position"] as Vector3)

	var max_r: float = minf(spawn_radius, maxf(effective_radius * 0.65, 3.5))
	var base_angle: float = _rng.randf_range(0.0, TAU)
	var attempts: int = drop_count * 4
	var min_sq: float = min_spacing * min_spacing

	for i: int in attempts:
		if chosen.size() >= drop_count:
			break
		var angle: float = base_angle + float(i) * GOLDEN_ANGLE
		var t: float = float((i % drop_count) + 1) / float(maxi(drop_count, 1))
		var dist: float = lerpf(2.2, max_r, t)
		var candidate := Vector3(origin_floor.x + cos(angle) * dist, origin_floor.y, origin_floor.z + sin(angle) * dist)
		var probe: Dictionary = SurfaceProbe.probe_surface(space, candidate, impact_radius)
		if not bool(probe.get("valid", false)):
			continue
		@warning_ignore("shadowed_global_identifier")
		var snapped: Vector3 = probe["position"] as Vector3
		if not SurfaceProbe.is_same_room(space, origin_floor, snapped):
			continue
		if _is_spaced(snapped, positions, min_sq):
			chosen.append(probe)
			positions.append(snapped)

	if chosen.is_empty():
		var fallback: Dictionary = SurfaceProbe.probe_surface(space, origin_floor, impact_radius)
		if bool(fallback.get("valid", false)):
			chosen.append(fallback)
	return chosen


func _snap_to_floor(space: PhysicsDirectSpaceState3D, pos: Vector3) -> Vector3:
	if space == null:
		return pos
	var query := PhysicsRayQueryParameters3D.create(pos + Vector3(0.0, 3.0, 0.0), pos + Vector3(0.0, -5.0, 0.0), WORLD_FLOOR_MASK)
	var hit: Dictionary = space.intersect_ray(query)
	if not hit.is_empty():
		var normal: Vector3 = hit["normal"] as Vector3
		if normal.y >= MIN_FLOOR_NORMAL_Y:
			return hit["position"] as Vector3
	return pos


func _is_spaced(pt: Vector3, existing: Array[Vector3], min_sq: float) -> bool:
	for other: Vector3 in existing:
		var dx: float = pt.x - other.x
		var dz: float = pt.z - other.z
		if dx * dx + dz * dz < min_sq:
			return false
	return true


func _on_icicle_finished(icicle: Node3D) -> void:
	_pool.release(icicle)
