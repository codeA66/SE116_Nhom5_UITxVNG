class_name TrooperPack
extends CourseTrigger
## Toán lính khiên đứng sẵn trong sân. Hạ hết thì mở đường; lính đã hạ không sống lại khi hai cáo hồi sinh.

var _left: int = 0


func setup(foxes: Array[TwoFox]) -> void:
	for child: Node in get_children():
		var trooper := child as ShieldTrooper
		if trooper:
			_left += 1
			trooper.foxes = foxes
			trooper.defeated.connect(_on_defeated.unbind(1))


func get_left() -> int:
	return _left


func _on_defeated() -> void:
	_left -= 1
	if _left <= 0:
		solve()
