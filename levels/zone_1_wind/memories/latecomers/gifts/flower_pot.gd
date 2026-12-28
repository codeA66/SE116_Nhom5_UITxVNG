class_name FlowerPot
extends Node3D
## Chậu hoa: lúc đầu chỉ là mầm, được tưới thì nở một lần.

@export var flower: Node3D
@export_range(0.01, 1.0, 0.01) var bud_size: float = 0.22
@export_range(0.05, 5.0, 0.05, "suffix:s") var bloom_time: float = 0.9

var _bloomed: bool = false
var _full: Vector3 = Vector3.ONE


func _ready() -> void:
	_full = flower.scale
	flower.scale = _full * bud_size
	var gift := get_parent() as HallGift
	if gift != null:
		gift.appeared.connect(_on_gift_appeared)


func bloom() -> void:
	if _bloomed:
		return
	_bloomed = true
	create_tween().tween_property(flower, ^"scale", _full, bloom_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Có từ lần chơi trước thì hoa đã nở sẵn, không đợi tưới lại
func _on_gift_appeared(instant: bool) -> void:
	if instant:
		_bloomed = true
		flower.scale = _full
