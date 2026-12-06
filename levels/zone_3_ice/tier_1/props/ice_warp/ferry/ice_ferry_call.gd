extends Node3D
## Cột gọi phà chỉ dùng một lần. Các chuyến sau đi thẳng từ bến.

@export var boat: IceWarpBoat
@export var bell: ItemData
@export var approach_distance: float = 7.0
@export var approach_time: float = 1.2

@onready var call_area: InteractableComponent = $InteractableComponent
@onready var boarding: InteractableComponent = boat.get_node("InteractableComponent")
var _docked_position: Vector3

func _ready() -> void:
	_docked_position = boat.position
	# Save trước khi thêm chuông: giữ tuyến đã mở nếu người chơi đã vượt đảo 7 hoặc lấy chìa.
	var unlocked := GameState.has_flag(boat.required_flag)
	if not unlocked and (GameState.has_flag(&"zone_3_ice.t1.room_07") or GameState.has_flag(&"zone_3_ice.t1.key_crystal")):
		GameState.set_flag(boat.required_flag)
		unlocked = true
	boat.visible = unlocked
	boarding.enabled = unlocked
	call_area.enabled = not unlocked
	call_area.availability_check = _has_bell
	call_area.interacted.connect(_call_ferry)


func _has_bell(_interactor: Node3D) -> bool:
	return GameState.has_flag(bell.owned_flag)


func _call_ferry(_interactor: Node3D) -> void:
	call_area.enabled = false
	GameState.set_flag(boat.required_flag)
	boat.position = _docked_position + boat.transform.basis.z * approach_distance
	boat.show()
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(boat, "position", _docked_position, approach_time)
	tween.tween_callback(func() -> void: boarding.enabled = true)
