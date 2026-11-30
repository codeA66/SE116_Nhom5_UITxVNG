class_name PlanarMirrorRoomGate
extends Area3D
## Vùng phòng chứa gương phẳng: người chơi ở ngoài thì mọi PlanarMirrorComponent dưới mirrors_root dừng vẽ
## SubViewport (giữ hình cuối), vào phòng thì vẽ lại. Mỗi gương vẽ lại cả cảnh một lần nữa nên ở phòng khác
## mà vẫn thấy gương trên màn hình thì tốn nhiều ms vô ích.
## Đặt collision_mask = layer player trong scene; vùng theo dõi bằng signal vào/ra, không quét mỗi frame.

## Node gốc chứa các gương cần quản lý (quét một lần lúc _ready)
@export var mirrors_root: Node

var _mirrors: Array[PlanarMirrorComponent] = []
var _player_inside: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	if mirrors_root == null:
		push_warning("%s: chưa gán mirrors_root, không quản lý gương nào" % get_path())
		return
	# Lọc theo class_name sau khi lấy Node3D: không phụ thuộc find_children có nhận tên class script hay không
	for node in mirrors_root.find_children("*", "Node3D", true, false):
		if node is PlanarMirrorComponent:
			_mirrors.append(node as PlanarMirrorComponent)
	# Mặc định coi như ở ngoài; nếu người chơi xuất hiện trong phòng, body_entered bắn ngay bước vật lý đầu tiên
	_apply()


func is_player_inside() -> bool:
	return _player_inside


func _on_body_entered(body: Node3D) -> void:
	if body is Player:
		_player_inside = true
		_apply()


func _on_body_exited(body: Node3D) -> void:
	if body is Player:
		_player_inside = false
		_apply()


func _apply() -> void:
	for mirror in _mirrors:
		if is_instance_valid(mirror):
			mirror.set_room_allowed(_player_inside)
