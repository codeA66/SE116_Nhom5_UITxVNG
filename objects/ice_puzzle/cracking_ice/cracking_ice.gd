class_name CrackingIce
extends Area3D
## Sàn băng nứt: INTACT -> CRACKING (sau crack_delay) -> BROKEN_WATER -> tự đóng băng lại INTACT (sau refreeze_delay).
## Không bao giờ tạo hố rơi: nước lạnh nông chỉ làm chậm và rút máu tới tối thiểu min_health.

signal state_changed(state: int)
signal cold_tick(health_left: int)

enum TileState { INTACT, CRACKING, BROKEN_WATER }

const PLAYER_COLLISION_MASK: int = 2
const MovementStackScript := preload("res://objects/ice_puzzle/_base/surface_movement_stack.gd")
const SurfaceZoneScript := preload("res://objects/ice_puzzle/_base/player_surface_zone.gd")
const COLOR_INTACT: Color = Color(0.36, 0.56, 0.68, 1.0)
const COLOR_CRACKING: Color = Color(0.45, 0.85, 0.95, 1.0)
const COLOR_WATER: Color = Color(0.14, 0.28, 0.42, 1.0)

@export_group("Tile")
@export var zone_size: Vector3 = Vector3(4.0, 2.0, 4.0):
	set(value):
		zone_size = value
		if is_node_ready():
			_sync_geometry()
@export_range(0.05, 10.0, 0.05) var crack_delay: float = 1.2
@export_range(0.05, 30.0, 0.1) var refreeze_delay: float = 6.0

@export_group("Cold Water")
@export_range(0.1, 1.0, 0.01) var water_speed_scale: float = 0.5
@export_range(0.05, 60.0, 0.05) var damage_interval: float = 2.0
@export_range(1, 10) var min_health: int = 1

var _state: TileState = TileState.INTACT
var _player: Player
var _cold_timer: float = 0.0
var _material: StandardMaterial3D

@onready var _collision: CollisionShape3D = $CollisionShape3D
@onready var _visual: MeshInstance3D = $MeshInstance3D
@onready var _state_timer: Timer = $StateTimer


func _ready() -> void:
	collision_layer = 0
	collision_mask = PLAYER_COLLISION_MASK
	monitorable = false
	set_physics_process(false)
	_sync_geometry()
	_prepare_material()
	_apply_visuals()
	_state_timer.one_shot = true
	_state_timer.timeout.connect(_on_state_timeout)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _exit_tree() -> void:
	if is_instance_valid(_player):
		MovementStackScript.for_player(_player).remove_modifier(get_instance_id())
		_player = null


func _physics_process(delta: float) -> void:
	if _state != TileState.BROKEN_WATER or not is_instance_valid(_player):
		set_physics_process(false)
		return
	if damage_interval <= 0.0:
		return
	_cold_timer += delta
	while _cold_timer >= damage_interval:
		_cold_timer -= damage_interval
		var health: HealthComponent = _player.health
		if health.current_health > min_health:
			health.take_damage(1)
			cold_tick.emit(health.current_health)


func get_state() -> TileState:
	return _state


func trigger_crack() -> void:
	if _state != TileState.INTACT:
		return
	_set_state(TileState.CRACKING)
	_state_timer.start(maxf(crack_delay, 0.01))


func refreeze() -> void:
	if _state == TileState.INTACT:
		return
	_state_timer.stop()
	_cold_timer = 0.0
	set_physics_process(false)
	_set_state(TileState.INTACT)
	if is_instance_valid(_player):
		MovementStackScript.for_player(_player).remove_modifier(get_instance_id())
		# Player còn đứng trên ô lúc đóng băng lại thì bắt đầu chu kỳ nứt tiếp thay vì đứng yên vô hạn
		trigger_crack()


func _sync_geometry() -> void:
	SurfaceZoneScript.sync_box_geometry(_collision, _visual, zone_size, 0.05)
	if _collision != null:
		_collision.position.y = zone_size.y * 0.5


func _prepare_material() -> void:
	if _visual == null:
		return
	var mat: StandardMaterial3D = _visual.get_active_material(0) as StandardMaterial3D
	if mat != null:
		_material = mat.duplicate() as StandardMaterial3D
		_visual.material_override = _material


func _apply_visuals() -> void:
	if _material == null:
		return
	match _state:
		TileState.INTACT:
			_material.albedo_color = COLOR_INTACT
			_material.emission_enabled = false
		TileState.CRACKING:
			_material.albedo_color = COLOR_CRACKING
			_material.emission_enabled = true
			_material.emission = COLOR_CRACKING
			_material.emission_energy_multiplier = 0.45
		TileState.BROKEN_WATER:
			_material.albedo_color = COLOR_WATER
			_material.emission_enabled = false


func _set_state(new_state: TileState) -> void:
	if _state == new_state:
		return
	_state = new_state
	_apply_visuals()
	state_changed.emit(_state)


func _on_state_timeout() -> void:
	if _state == TileState.CRACKING:
		_cold_timer = 0.0
		_set_state(TileState.BROKEN_WATER)
		_state_timer.start(maxf(refreeze_delay, 0.01))
		if is_instance_valid(_player):
			_apply_water_slow(_player)
			set_physics_process(true)
	elif _state == TileState.BROKEN_WATER:
		refreeze()


func _apply_water_slow(player: Player) -> void:
	MovementStackScript.for_player(player).set_modifier(
		get_instance_id(),
		water_speed_scale,
		1.0,
		1.0
	)


func _on_body_entered(body: Node3D) -> void:
	if not (body is Player):
		return
	_player = body as Player
	if _state == TileState.INTACT:
		trigger_crack()
	elif _state == TileState.BROKEN_WATER:
		_apply_water_slow(_player)
		set_physics_process(true)


func _on_body_exited(body: Node3D) -> void:
	if body != _player:
		return
	var exited_player: Player = _player
	_player = null
	_cold_timer = 0.0
	set_physics_process(false)
	if is_instance_valid(exited_player):
		MovementStackScript.for_player(exited_player).remove_modifier(get_instance_id())
