class_name PlayerSurfaceZone
extends Area3D
## Cơ sở dùng chung cho vùng bề mặt chỉ tác động lên Player (Băng Trơn, Tuyết Sâu).
## Dùng signal vào/ra và tắt _physics_process để không tốn CPU mỗi khung hình.

## Layer vật lý 2 của Player theo project.godot
const PLAYER_COLLISION_MASK: int = 2
const MovementStackScript := preload("res://objects/ice_puzzle/_base/surface_movement_stack.gd")

@export_group("Surface")
@export var zone_size: Vector3 = Vector3(6.0, 2.0, 6.0):
	set(value):
		zone_size = value
		if is_node_ready():
			_sync_geometry()
@export var show_visual: bool = true:
	set(value):
		show_visual = value
		if is_node_ready():
			_sync_visual_visibility()
@export_range(0.05, 3.0, 0.01) var max_speed_scale: float = 1.0
@export_range(0.01, 3.0, 0.01) var accel_scale: float = 1.0
@export_range(0.01, 3.0, 0.01) var decel_scale: float = 1.0
@export_range(0.01, 3.0, 0.01) var turn_accel_scale: float = 1.0
@export_range(0.05, 3.0, 0.01) var rotation_scale: float = 1.0

var _player: Player

@onready var _collision: CollisionShape3D = $CollisionShape3D
@onready var _visual: MeshInstance3D = get_node_or_null(^"MeshInstance3D") as MeshInstance3D


func _ready() -> void:
	collision_layer = 0
	collision_mask = PLAYER_COLLISION_MASK
	set_deferred(&"monitorable", false)
	set_physics_process(false)
	_sync_geometry()
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _exit_tree() -> void:
	_clear_active_player()


## Dùng cho ObjectPool khi kích hoạt lại mảng băng tạm
func pool_acquired() -> void:
	set_deferred(&"monitoring", true)


## Dùng cho ObjectPool khi thu hồi mảng băng tạm: tháo ngay modifier trên Player đang đứng bên trong
func pool_released() -> void:
	set_deferred(&"monitoring", false)
	_clear_active_player()


func _clear_active_player() -> void:
	if not is_instance_valid(_player):
		_player = null
		return
	var exited_player: Player = _player
	_player = null
	MovementStackScript.for_player(exited_player).remove_modifier(get_instance_id())
	_on_player_exited(exited_player)


## Đồng bộ kích thước hộp va chạm và tấm lưới hiển thị dùng chung cho mọi vùng hộp Map Băng.
## mesh_thickness > 0: giữ tấm lưới mỏng trên sàn để không che lấp nhân vật.
static func sync_box_geometry(
	shape_node: CollisionShape3D,
	mesh_node: MeshInstance3D,
	box_size: Vector3,
	mesh_thickness: float = -1.0
) -> void:
	if shape_node != null:
		var box: BoxShape3D = shape_node.shape as BoxShape3D
		if box == null:
			box = BoxShape3D.new()
		else:
			# Nhân bản để chỉnh kích thước một vùng không làm hỏng các vùng dùng chung khác
			box = box.duplicate() as BoxShape3D
		box.size = box_size
		shape_node.shape = box
		if mesh_thickness > 0.0:
			shape_node.position.y = box_size.y * 0.5
	if mesh_node != null:
		var box_mesh: BoxMesh = mesh_node.mesh as BoxMesh
		if box_mesh == null:
			box_mesh = BoxMesh.new()
		else:
			box_mesh = box_mesh.duplicate() as BoxMesh
		if mesh_thickness > 0.0:
			# Đặt đáy tấm bề mặt thấp hơn mặt sàn y=0 bốn cm để không trùng mặt đáy với vật đặt trên sàn
			box_mesh.size = Vector3(box_size.x, mesh_thickness + 0.04, box_size.z)
			mesh_node.mesh = box_mesh
			mesh_node.position.y = (mesh_thickness - 0.04) * 0.5
		else:
			box_mesh.size = Vector3(box_size.x, box_size.y, box_size.z)
			mesh_node.mesh = box_mesh


func _sync_geometry() -> void:
	sync_box_geometry(_collision, _visual, zone_size, _get_visual_thickness())
	_sync_visual_visibility()


func _sync_visual_visibility() -> void:
	if _visual != null:
		_visual.visible = show_visual


func _get_visual_thickness() -> float:
	return 0.04


func _on_player_entered(_player_node: Player) -> void:
	pass


func _on_player_exited(_player_node: Player) -> void:
	pass


func _on_body_entered(body: Node3D) -> void:
	if not (body is Player):
		return
	_player = body as Player
	MovementStackScript.for_player(_player).set_modifier(
		get_instance_id(),
		max_speed_scale,
		accel_scale,
		decel_scale,
		turn_accel_scale,
		rotation_scale
	)
	_on_player_entered(_player)


func _on_body_exited(body: Node3D) -> void:
	if body != _player:
		return
	var exited_player: Player = _player
	_player = null
	if is_instance_valid(exited_player):
		MovementStackScript.for_player(exited_player).remove_modifier(get_instance_id())
		_on_player_exited(exited_player)
