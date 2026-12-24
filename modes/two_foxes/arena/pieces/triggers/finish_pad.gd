class_name FinishPad
extends CourseTrigger
## Đích: cả hai cùng đứng vào mới tính.

@export var needed: int = 2

@onready var _area: Area3D = $Area


func _ready() -> void:
	_area.body_entered.connect(_on_entered.unbind(1))


func _on_entered() -> void:
	if _area.get_overlapping_bodies().size() >= needed:
		solve()
