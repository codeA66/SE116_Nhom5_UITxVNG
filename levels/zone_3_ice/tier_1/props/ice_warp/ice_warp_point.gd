class_name IceWarpPoint
extends Node3D
## Điểm bấm dịch chuyển: bấm tương tác thì tối màn và đưa người chơi tới điểm đến (Marker3D trong group warp_target),
## không có cảnh di chuyển. Dùng cho thuyền giữa các đảo và cửa hang. Có required_flag thì khoá tới khi có cờ.

const TARGET_GROUP := &"warp_target"

## Tên node điểm đến (có thể ở scene phòng khác): vị trí đặt người chơi, -Z là hướng nhìn
@export var target_name: StringName
## Cờ cần có trước khi dùng được; để trống = luôn dùng được
@export var required_flag: StringName
## Chữ gợi ý; để trống thì giữ chữ đặt sẵn trong InteractableComponent của scene
@export var prompt: String = ""

@onready var _interactable: InteractableComponent = $InteractableComponent


func _ready() -> void:
	if target_name.is_empty():
		push_error("%s chưa đặt target_name" % get_path())
		_interactable.enabled = false
		return
	if not prompt.is_empty():
		_interactable.prompt_text = prompt
	_interactable.availability_check = _can_use
	_interactable.interacted.connect(_on_interacted)


func _can_use(_interactor: Node3D) -> bool:
	return required_flag.is_empty() or GameState.has_flag(required_flag)


func _on_interacted(interactor: Node3D) -> void:
	var player := interactor as Player
	if player == null or SceneManager.is_busy():
		return
	var target := _find_target()
	if target == null:
		push_error("%s: không thấy điểm đến %s" % [get_path(), target_name])
		return
	_travel(player, target)


## Lớp con ghi đè để đổi cách đi (thuyền chạy cảnh đi phà); mặc định tối màn rồi dịch chuyển
func _travel(player: Player, target: Node3D) -> void:
	SceneManager.warp_player(player, target.global_position, -target.global_basis.z)


## Chỉ tìm lúc bấm (một lần), không quét mỗi frame
func _find_target() -> Node3D:
	return find_target(get_tree(), target_name)


## Điểm đến tên target_name trong group warp_target (dùng chung cho cổng bấm và cổng đi vào)
@warning_ignore("shadowed_variable")
static func find_target(tree: SceneTree, target_name: StringName) -> Node3D:
	for n in tree.get_nodes_in_group(TARGET_GROUP):
		if n.name == target_name:
			return n as Node3D
	return null
