class_name BlizzardZone
extends Area3D
## Bão tuyết chu kỳ: IDLE -> WARNING -> ACTIVE -> IDLE.
## Khi ACTIVE, kiểm tra che chắn bằng một tia ngược hướng gió (dùng lại query, không cấp phát mỗi khung hình);
## nếu Player không nấp sau tường/IcePillar thì bị đẩy theo gió qua WindReceiverComponent, làm chậm và tích lạnh.

signal phase_changed(phase: int)
signal player_shelter_changed(sheltered: bool)
signal cold_tick(health_left: int)

enum Phase { IDLE, WARNING, ACTIVE }

const PLAYER_COLLISION_MASK: int = 2
const MovementStackScript := preload("res://objects/ice_puzzle/_base/surface_movement_stack.gd")
const SurfaceZoneScript := preload("res://objects/ice_puzzle/_base/player_surface_zone.gd")

@export_group("Cycle")
@export_range(0.05, 60.0, 0.05) var rest_duration: float = 5.0
@export_range(0.05, 60.0, 0.05) var warn_duration: float = 2.0
@export_range(0.05, 60.0, 0.05) var active_duration: float = 4.0
@export var start_phase: Phase = Phase.IDLE

@export_group("Wind")
@export var zone_size: Vector3 = Vector3(10.0, 4.0, 10.0):
	set(value):
		zone_size = value
		if is_node_ready():
			_sync_geometry()
@export var wind_direction: Vector3 = Vector3(1.0, 0.0, 0.0):
	set(value):
		wind_direction = value
		_update_wind_dir()
@export_range(0.0, 20.0, 0.1) var push_speed: float = 4.5
## Gia tốc giữ tốc độ đẩy liên tục qua WindReceiverComponent.steer_push (cần lớn hơn push_decay=20)
@export_range(25.0, 400.0, 5.0) var push_accel: float = 160.0
@export_range(0.5, 30.0, 0.5) var shelter_check_distance: float = 8.0
@export_range(0.2, 1.8, 0.1) var shelter_ray_height: float = 0.9
@export_flags_3d_physics var shelter_mask: int = 1

@export_group("Cold")
@export_range(0.1, 1.0, 0.01) var slow_scale: float = 0.75
@export_range(0.1, 60.0, 0.1) var damage_interval: float = 3.0
@export_range(1, 10) var min_health: int = 1

var _phase: Phase = Phase.IDLE
var _wind_dir: Vector3 = Vector3.RIGHT
var _player: Player
var _sheltered: bool = false
var _cold_timer: float = 0.0
var _ray_query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()

@onready var _collision: CollisionShape3D = $CollisionShape3D
@onready var _phase_timer: Timer = $PhaseTimer


func _ready() -> void:
	collision_layer = 0
	collision_mask = PLAYER_COLLISION_MASK
	monitorable = false
	_update_wind_dir()
	_ray_query.collide_with_areas = false
	_ray_query.collide_with_bodies = true
	_ray_query.collision_mask = shelter_mask
	_sync_geometry()
	_phase_timer.one_shot = true
	_phase_timer.timeout.connect(_advance_phase)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_set_phase_internal(start_phase, false)


func _exit_tree() -> void:
	_clear_player_effects(_player)
	_player = null


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_player) or _phase != Phase.ACTIVE:
		set_physics_process(false)
		return
	_evaluate_shelter()
	if _sheltered:
		_clear_player_effects(_player)
		return
	if _player.wind_receiver != null and push_speed > 0.0:
		_player.wind_receiver.steer_push(_wind_dir * push_speed, push_accel, delta)
	if _is_warm(_player):
		_clear_player_effects(_player)
		return
	_apply_slow_modifier()
	if damage_interval <= 0.0:
		return
	_cold_timer += delta
	while _cold_timer >= damage_interval:
		_cold_timer -= damage_interval
		var health: HealthComponent = _player.health
		if health.current_health > min_health:
			health.take_damage(1)
			cold_tick.emit(health.current_health)


func get_phase() -> Phase:
	return _phase


func is_player_sheltered() -> bool:
	return _sheltered


func set_phase(new_phase: Phase) -> void:
	_set_phase_internal(new_phase, true)


func _sync_geometry() -> void:
	SurfaceZoneScript.sync_box_geometry(_collision, null, zone_size)
	if _collision != null:
		_collision.position.y = zone_size.y * 0.5


func _update_wind_dir() -> void:
	var flat := Vector3(wind_direction.x, 0.0, wind_direction.z)
	_wind_dir = flat.normalized() if flat.length_squared() > 0.0001 else Vector3.RIGHT


func _advance_phase() -> void:
	var next_phase: Phase
	match _phase:
		Phase.IDLE:
			next_phase = Phase.WARNING
		Phase.WARNING:
			next_phase = Phase.ACTIVE
		_:
			next_phase = Phase.IDLE
	_set_phase_internal(next_phase, true)


func _set_phase_internal(new_phase: Phase, emit_change: bool) -> void:
	_phase = new_phase
	_cold_timer = 0.0
	_phase_timer.start(maxf(_duration_for(new_phase), 0.01))
	if new_phase != Phase.ACTIVE:
		_clear_player_effects(_player)
		_set_sheltered(false)
	_update_processing()
	if emit_change:
		phase_changed.emit(_phase)


func _duration_for(phase: Phase) -> float:
	match phase:
		Phase.IDLE:
			return rest_duration
		Phase.WARNING:
			return warn_duration
		_:
			return active_duration


func _update_processing() -> void:
	var should_run: bool = _phase == Phase.ACTIVE and is_instance_valid(_player)
	set_physics_process(should_run)
	if should_run:
		_evaluate_shelter()
		if not _sheltered and not _is_warm(_player):
			_apply_slow_modifier()


func _evaluate_shelter() -> void:
	var origin: Vector3 = _player.global_position + Vector3(0.0, shelter_ray_height, 0.0)
	_ray_query.from = origin
	_ray_query.to = origin - _wind_dir * shelter_check_distance
	_ray_query.collision_mask = shelter_mask
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(_ray_query)
	_set_sheltered(not hit.is_empty())


func _set_sheltered(sheltered: bool) -> void:
	if sheltered == _sheltered:
		return
	_sheltered = sheltered
	player_shelter_changed.emit(_sheltered)


func _is_warm(player: Player) -> bool:
	var torch: HandTorch = HandTorch.find_on(player)
	if torch != null and torch.is_lit:
		return true
	var sword_element: ElementData = GameState.get_fused_element(WeaponData.Slot.SWORD)
	return sword_element != null and sword_element.id == &"fire"


func _apply_slow_modifier() -> void:
	MovementStackScript.for_player(_player).set_modifier(
		get_instance_id(),
		slow_scale,
		1.0,
		1.0
	)


func _clear_player_effects(player: Player) -> void:
	_cold_timer = 0.0
	if is_instance_valid(player):
		MovementStackScript.for_player(player).remove_modifier(get_instance_id())


func _on_body_entered(body: Node3D) -> void:
	if not (body is Player):
		return
	_player = body as Player
	_cold_timer = 0.0
	_update_processing()


func _on_body_exited(body: Node3D) -> void:
	if body != _player:
		return
	var exited_player: Player = _player
	_player = null
	_clear_player_effects(exited_player)
	_set_sheltered(false)
	set_physics_process(false)
