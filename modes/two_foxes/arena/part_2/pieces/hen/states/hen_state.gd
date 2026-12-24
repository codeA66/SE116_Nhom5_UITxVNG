class_name HenState
extends State
## Lớp gốc cho state của gà mẹ.

var hen: MomHen


func _ready() -> void:
	hen = owner as MomHen
	assert(hen != null, "HenState phải nằm trong scene MomHen")
