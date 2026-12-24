class_name RopeLedge
extends RefCounted
## Chỗ mép mà cáo đang treo: điểm trên mép (y = mặt sàn) và hướng ra ngoài vực.

var point: Vector3
var normal: Vector3


func _init(p_point: Vector3, p_normal: Vector3) -> void:
	point = p_point
	normal = p_normal
