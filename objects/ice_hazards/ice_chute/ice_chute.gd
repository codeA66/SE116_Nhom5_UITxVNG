class_name IceChute
extends Area3D
## Luồng băng trượt 1 chiều: đẩy trượt nhanh Player theo slide_direction, giảm ma sát hãm và làm chậm roll ngược dốc.
## Tắt _physics_process khi không có Player bên trong.

const PLAYER_COLLISION_MASK: int = 2
const MovementStackScript := preload("res://objects/ice_puzzle/_base/surface_movement_stack.gd")
const SurfaceZoneScript := preload("res://objects/ice_puzzle/_base/player_surface_zone.gd")

@export_group("Chute")
@export var zone_size: Vector3 = Vector3(6.0, 2.0, 3.0):
	set(value):
		zone_size = value
		if is_node_ready():
			_sync_geometry()
@export var show_visual: bool = true:
	set(value):
		show_visual = value
		if is_node_ready():
			_sync_visual_visibility()
@export var slide_direction: Vector3 = Vector3(1.0, 0.0, 0.0):
	set(value):
		slide_direction = value
		_update_dir()
@export_range(1.0, 20.0, 0.5) var push_speed: float = 6.5
@export_range(25.0, 400.0, 5.0) var push_accel: float = 160.0
@export_range(0.05, 1.0, 0.01) var decel_scale: float = 0.15
@export_range(0.05, 1.0, 0.02) var uphill_dash_scale: float = 0.22
@export_range(0.0, 1.0, 0.05) var uphill_dot_threshold: float = 0.15

var _dir: Vector3 = Vector3.RIGHT
var _player: Player

@onready var _collision: CollisionShape3D = $CollisionShape3D
@onready var _visual: MeshInstance3D = $MeshInstance3D


func _ready() -> void:
	collision_layer = 0
	collision_mask = PLAYER_COLLISION_MASK
	set_deferred(&"monitorable", false)
	set_physics_process(false)
	_update_dir()
	_sync_geometry()
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _exit_tree() -> void:
	_clear_player()


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_player):
		_clear_player()
		return
	var intended: Vector3 = _player.get_move_direction()
	if intended.is_zero_approx():
		intended = Vector3(_player.velocity.x, 0.0, _player.velocity.z)
		if intended.is_zero_approx():
			intended = _player.get_facing_direction()
	var going_uphill: bool = not intended.is_zero_approx() and intended.normalized().dot(_dir) < -uphill_dot_threshold
	_player.set_terrain_speed(self, uphill_dash_scale if going_uphill else 1.0)
	if _player.state_machine != null and _player.state_machine.current_state != null and _player.state_machine.current_state.name == &"Dash":
		var horiz := Vector3(_player.velocity.x, 0.0, _player.velocity.z)
		var along: float = horiz.dot(_dir)
		if along < 0.0:
			var clamped_along: float = along * uphill_dash_scale
			var lateral := horiz - _dir * along
			_player.velocity.x = lateral.x + _dir.x * clamped_along
			_player.velocity.z = lateral.z + _dir.z * clamped_along
	if _player.wind_receiver != null:
		_player.wind_receiver.steer_push(_dir * push_speed, push_accel, delta)


func _sync_geometry() -> void:
	SurfaceZoneScript.sync_box_geometry(_collision, _visual, zone_size, 0.04)
	_sync_visual_visibility()


func _sync_visual_visibility() -> void:
	if _visual != null:
		_visual.visible = show_visual


func _update_dir() -> void:
	var flat := Vector3(slide_direction.x, 0.0, slide_direction.z)
	_dir = flat.normalized() if flat.length_squared() > 0.0001 else Vector3.RIGHT


func _on_body_entered(body: Node3D) -> void:
	if not (body is Player):
		return
	_player = body as Player
	MovementStackScript.for_player(_player).set_modifier(
		get_instance_id(),
		1.15,
		0.4,
		decel_scale,
		0.4,
		0.85
	)
	set_physics_process(true)


func _on_body_exited(body: Node3D) -> void:
	if body != _player:
		return
	_clear_player()


func _clear_player() -> void:
	set_physics_process(false)
	if is_instance_valid(_player):
		_player.set_terrain_speed(self, 1.0)
		MovementStackScript.for_player(_player).remove_modifier(get_instance_id())
	_player = null
