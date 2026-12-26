class_name BeaconWindReceiver
extends WindReactiveReceiver
## Bộ nhận gió của cối đèn. Cú thổi trong game quét xuyên tường; bật needs_clear_path thì tường chắn được gió,
## để cối nằm sau tường phải đi vòng tìm góc thổi.

const WORLD_MASK := 1

@export var needs_clear_path: bool = false
## Độ cao của luồng gió so với chân cối (m), thấp hơn đỉnh tường chắn
@export_range(0.1, 3.0, 0.05, "suffix:m") var flow_height: float = 0.9


func push_from_blast(impulse: Vector3, origin: Vector3, half_width: float) -> void:
	if needs_clear_path and _is_blocked(origin):
		return
	super(impulse, origin, half_width)


func _is_blocked(origin: Vector3) -> bool:
	var target: Vector3 = global_position + Vector3.UP * flow_height
	var from := Vector3(origin.x, target.y, origin.z)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(from, target, WORLD_MASK))
	# Trúng thân cối của chính nó nghĩa là gió đã tới nơi
	return not hit.is_empty() and not get_parent().is_ancestor_of(hit.collider as Node)
