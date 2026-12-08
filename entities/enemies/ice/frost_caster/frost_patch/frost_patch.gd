class_name FrostPatch
extends "res://objects/ice_puzzle/ice_surface/ice_surface.gd"
## Mảng băng tạm của FrostCaster: dùng PlaneMesh loang mềm hòa vào nền thay cho khối hộp cứng,
## giữ nguyên toàn bộ cơ chế trượt IceSurface và ObjectPool.

@export_range(0.005, 0.08, 0.005) var surface_offset_y: float = 0.02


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
