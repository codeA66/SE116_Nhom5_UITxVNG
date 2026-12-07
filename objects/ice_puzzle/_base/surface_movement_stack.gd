class_name SurfaceMovementStack
extends Node
## Quản lý cộng dồn hệ số MovementStats trên Player khi chồng nhiều vùng bề mặt (băng, tuyết, bão, nước lạnh).
## Giữ nguyên tham chiếu MovementStats gốc và trả lại đúng bản gốc khi rời hết mọi vùng, không sửa player.gd.

const NODE_NAME: StringName = &"SurfaceMovementStack"
const SELF_PATH: String = "res://objects/ice_puzzle/_base/surface_movement_stack.gd"


class Modifier extends RefCounted:
	var max_speed_scale: float = 1.0
	var accel_scale: float = 1.0
	var decel_scale: float = 1.0
	var turn_accel_scale: float = 1.0
	var rotation_scale: float = 1.0


var _player: Player
var _base_stats: MovementStats
var _combined_stats: MovementStats
var _modifiers: Dictionary = {}


func _ready() -> void:
	set_process(false)
	set_physics_process(false)


## Lấy hoặc gắn node quản lý stack lên Player
static func for_player(player: Player) -> Node:
	var existing: Node = player.get_node_or_null(NodePath(String(NODE_NAME)))
	if existing != null:
		return existing
	var stack_script: GDScript = load(SELF_PATH) as GDScript
	var stack: Node = stack_script.new()
	stack.name = NODE_NAME
	stack.call(&"_bind", player)
	player.add_child(stack)
	return stack


## Đăng ký hoặc cập nhật hệ số từ một nguồn (dùng get_instance_id() của vùng)
func set_modifier(
	source_id: int,
	max_speed_scale: float,
	accel_scale: float,
	decel_scale: float,
	turn_accel_scale: float = 1.0,
	rotation_scale: float = 1.0
) -> void:
	var entry: Modifier = _modifiers.get(source_id) as Modifier
	if entry == null:
		entry = Modifier.new()
		_modifiers[source_id] = entry
	entry.max_speed_scale = max_speed_scale
	entry.accel_scale = accel_scale
	entry.decel_scale = decel_scale
	entry.turn_accel_scale = turn_accel_scale
	entry.rotation_scale = rotation_scale
	_recompute()


## Gỡ hệ số của một nguồn khi player rời vùng; hết nguồn thì trả MovementStats gốc
func remove_modifier(source_id: int) -> void:
	if not _modifiers.erase(source_id):
		return
	_recompute()


func has_modifier(source_id: int) -> bool:
	return _modifiers.has(source_id)


func get_base_stats() -> MovementStats:
	return _base_stats


func _bind(player: Player) -> void:
	_player = player
	_base_stats = player.movement
	_combined_stats = _base_stats.duplicate() as MovementStats


func _recompute() -> void:
	if not is_instance_valid(_player) or _base_stats == null:
		return
	if _modifiers.is_empty():
		_player.movement = _base_stats
		return
	var speed_mult: float = 1.0
	var accel_mult: float = 1.0
	var decel_mult: float = 1.0
	var turn_mult: float = 1.0
	var rot_mult: float = 1.0
	for mod: Modifier in _modifiers.values():
		speed_mult *= mod.max_speed_scale
		accel_mult *= mod.accel_scale
		decel_mult *= mod.decel_scale
		turn_mult *= mod.turn_accel_scale
		rot_mult *= mod.rotation_scale
	_combined_stats.max_speed = _base_stats.max_speed * speed_mult
	_combined_stats.ground_accel = _base_stats.ground_accel * accel_mult
	_combined_stats.ground_decel = _base_stats.ground_decel * decel_mult
	_combined_stats.turn_accel = _base_stats.turn_accel * turn_mult
	_combined_stats.rotation_speed = _base_stats.rotation_speed * rot_mult
	_player.movement = _combined_stats
