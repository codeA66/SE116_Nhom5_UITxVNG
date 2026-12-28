class_name HallGift
extends Node3D
## Món đồ một linh hồn mang về cho sảnh: ẩn cho tới khi người đó tới, rồi ở lại luôn.
## Va chạm chỉ bật khi cáo đã đứng tránh ra, để đồ mọc lên không kẹp cáo.

## instant = đã có từ lần chơi trước, hiện ra là như đã ở đó từ lâu
signal appeared(instant: bool)

@export var solids: Array[CollisionShape3D] = []
@export_range(0.05, 3.0, 0.05, "suffix:s") var grow_time: float = 0.45
@export_range(0.0, 10.0, 0.1, "suffix:m") var clear_distance: float = 2.2
@export_range(0.05, 2.0, 0.05, "suffix:s") var check_interval: float = 0.3

var _grown: Vector3 = Vector3.ONE
var _shown: bool = false


func _ready() -> void:
	_grown = scale
	for solid: CollisionShape3D in solids:
		solid.disabled = true
	hide()


## instant = đã có từ lần chơi trước
func appear(instant: bool = false) -> void:
	if _shown:
		return
	_shown = true
	show()
	appeared.emit(instant)
	if instant:
		_make_solid()
		return
	scale = _grown * 0.01
	var tween: Tween = create_tween()
	tween.tween_property(self, ^"scale", _grown, grow_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_callback(_make_solid)


func _make_solid() -> void:
	var player: Player = HallGathering.find_fox(get_tree())
	if player != null:
		for solid: CollisionShape3D in solids:
			if solid.global_position.distance_to(player.global_position) < clear_distance:
				create_tween().tween_callback(_make_solid).set_delay(check_interval)
				return
	for solid: CollisionShape3D in solids:
		solid.set_deferred(&"disabled", false)
