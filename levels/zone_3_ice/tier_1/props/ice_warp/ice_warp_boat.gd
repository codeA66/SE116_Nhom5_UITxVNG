class_name IceWarpBoat
extends IceWarpPoint
## Thuyền đậu ở đầu bến, nhấp nhô nhẹ trên mặt nước. Bấm lên phà thì chạy cảnh đi phà (FerryRide) sang đảo khác
## thay cho tối màn dịch chuyển của IceWarpPoint.

## Mọi thuyền vào group này: phà đang chở tìm thuyền đậu sẵn ở bến đích để ẩn đi lúc cập bến
const GROUP := &"ice_warp_boat"

@export_group("Nhấp nhô")
@export var bob_height: float = 0.08
@export_range(0.5, 10.0, 0.1) var bob_period: float = 3.0

@onready var _model: Node3D = $Model
@onready var _ride: FerryRide = $FerryRide


func _ready() -> void:
	super._ready()
	add_to_group(GROUP)
	# nhấp nhô bằng tween lặp: không cần _process mỗi frame
	var base := _model.position.y
	var tw := create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	tw.tween_property(_model, "position:y", base + bob_height, bob_period * 0.5)
	tw.tween_property(_model, "position:y", base - bob_height, bob_period * 0.5)


func _travel(player: Player, target: Node3D) -> void:
	# Khoá bấm lại trong lúc đang chở: cáo đứng ngay trên vùng bấm của chính thuyền này
	_interactable.enabled = false
	await _ride.play(player, target)
	_interactable.enabled = true
