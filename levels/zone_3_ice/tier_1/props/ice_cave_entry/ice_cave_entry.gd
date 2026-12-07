class_name IceCaveEntry
extends Node3D
## Cửa hang đi vào là chuyển: player bước vào vùng thì tối màn và tới điểm đến (Marker3D trong group warp_target),
## không cần bấm. Điểm đến phía bên kia phải nằm ngoài vùng của cổng bên đó, không thì vừa tới đã bị hút về.
## Gốc ở mặt sàn giữa miệng hang, +Z hướng ra ngoài; vùng nằm lùi vào trong miệng hang (phía -Z).

## Tên node điểm đến (có thể ở scene phòng khác): vị trí đặt người chơi, -Z là hướng nhìn
@export var target_name: StringName
## Cờ cần có trước khi đi qua được; để trống = luôn đi được
@export var required_flag: StringName
## Kích thước vùng kích hoạt (rộng, cao, sâu), mét
@export var trigger_size: Vector3 = Vector3(3.0, 3.0, 1.2):
	set(value):
		trigger_size = value
		_apply_trigger_size()

@onready var _trigger: Area3D = $Trigger
@onready var _shape: CollisionShape3D = $Trigger/CollisionShape3D


func _ready() -> void:
	_apply_trigger_size()
	if target_name.is_empty():
		push_error("%s chưa đặt target_name" % get_path())
		_trigger.monitoring = false
		return
	_trigger.body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	var player := body as Player
	if player == null or SceneManager.is_busy():
		return
	if not required_flag.is_empty() and not GameState.has_flag(required_flag):
		return
	var target := IceWarpPoint.find_target(get_tree(), target_name)
	if target == null:
		push_error("%s: không thấy điểm đến %s" % [get_path(), target_name])
		return
	SceneManager.warp_player(player, target.global_position, -target.global_basis.z)


## Hộp vùng: đáy chạm sàn, mặt trước ngang miệng hang, lùi vào trong theo -Z
func _apply_trigger_size() -> void:
	if _shape == null:
		return
	var box := _shape.shape as BoxShape3D
	if box == null:
		return
	box.size = trigger_size
	_shape.position = Vector3(0.0, trigger_size.y * 0.5, -trigger_size.z * 0.5)
