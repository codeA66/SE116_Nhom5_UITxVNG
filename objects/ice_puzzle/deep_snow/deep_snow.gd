class_name DeepSnow
extends "res://objects/ice_puzzle/_base/player_surface_zone.gd"
## Bề mặt tuyết sâu (chỉ ảnh hưởng Player): làm chậm tốc độ tối đa và gia tốc, đối lập với băng trơn.

signal player_snow_changed(in_snow: bool)

## Layer 11 (bit 1024) riêng cho SnowStalker dò vùng tuyết qua signal, không đụng các layer gameplay khác
const SNOW_DETECTOR_LAYER: int = 1024

@export_group("Roll")
## Hệ số tốc độ & quãng roll/dash khi đi trong tuyết sâu (giảm khả năng né/lăn qua Player.set_terrain_speed)
@export_range(0.1, 1.0, 0.01) var roll_speed_scale: float = 0.65

@export_group("Visual")
## Độ nâng trên mặt sàn (>= 0.03 m để tránh trùng mặt phẳng gây loang)
@export_range(0.02, 0.08, 0.005) var surface_offset_y: float = 0.03


func _ready() -> void:
	super()
	collision_layer = SNOW_DETECTOR_LAYER
	set_deferred(&"monitorable", true)


func _sync_geometry() -> void:
	if _collision != null:
		var box: BoxShape3D = _collision.shape as BoxShape3D
		if box == null:
			box = BoxShape3D.new()
		else:
			box = box.duplicate() as BoxShape3D
		box.size = zone_size
		_collision.shape = box
		_collision.position.y = zone_size.y * 0.5
	if _visual != null:
		var plane: PlaneMesh = _visual.mesh as PlaneMesh
		if plane == null:
			plane = PlaneMesh.new()
		else:
			plane = plane.duplicate() as PlaneMesh
		plane.size = Vector2(zone_size.x, zone_size.z)
		_visual.mesh = plane
		_visual.position.y = surface_offset_y
	_sync_visual_visibility()


func _on_player_entered(player_node: Player) -> void:
	player_node.set_terrain_speed(self, roll_speed_scale)
	player_snow_changed.emit(true)


func _on_player_exited(player_node: Player) -> void:
	player_node.set_terrain_speed(self, 1.0)
	player_snow_changed.emit(false)
