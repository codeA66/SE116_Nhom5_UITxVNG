class_name MemoryStage
extends Node3D
## Gốc của một cảnh ký ức. MemoryPortal dựng cảnh này, đưa cáo tới entry rồi gọi begin(); cảnh diễn xong thì phát finished.
## Ký ức mới = scene mới có script kế thừa lớp này, không sửa MemoryPortal.
## Cảnh xưa dựng từ chính phòng của hiện tại rồi gỡ thứ chỉ có ở hiện tại (cỏ dại, gạch vỡ, vật phẩm, điểm xuất hiện):
## sửa phòng hiện tại thì quá khứ đổi theo, hai thời điểm luôn khớp nhau.

@warning_ignore("unused_signal")
signal finished

## Chỗ cáo đứng khi bước vào và khi làm lại từ đầu; quay mặt theo hướng -Z của node
@export var entry: Marker3D
## Bầu trời, ánh sáng môi trường của thời xưa
@export var environment: Environment

@export_group("Phòng của hiện tại")
## Phòng gốc; để trống nếu cảnh tự dựng
@export var room: Node3D
## Đường dẫn (tính từ phòng gốc) tới thứ phải gỡ
@export var present_only: Array[NodePath] = []


## Gỡ trước khi vào cây: vật phẩm và điểm xuất hiện của phòng thật không kịp đăng ký bản thứ hai
func _notification(what: int) -> void:
	if what != NOTIFICATION_SCENE_INSTANTIATED or room == null:
		return
	for path: NodePath in present_only:
		var node: Node = room.get_node_or_null(path)
		if node == null:
			push_warning("%s: phòng gốc không còn '%s'" % [name, path])
			continue
		node.free()


## Cáo đã đứng ở entry, mực sắp rách ra. Lớp con ghi đè để bắt đầu diễn
func begin(_player: Player) -> void:
	pass
