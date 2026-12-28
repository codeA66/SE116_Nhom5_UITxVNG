class_name WorkSpot
extends Marker3D
## Chỗ của một linh hồn trong sảnh: đứng ở đâu, ghé những đâu lúc làm việc và món quà hiện ra khi người đó tới.

@export var gift: HallGift
## Các điểm ghé hoặc nhìn về, ý nghĩa tuỳ nghề (rổ, chậu hoa, trống...)
@export var stops: Array[Node3D] = []


func get_stop(index: int) -> Vector3:
	return stops[index].global_position
