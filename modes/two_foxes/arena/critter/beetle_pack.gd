class_name BeetlePack
extends CourseTrigger
## Bầy bọ đứng sẵn trong sân. Hạ hết thì mở đường; bọ đã hạ không sống lại khi hai cáo hồi sinh.

var _left: int = 0


func setup(foxes: Array[TwoFox]) -> void:
	for child: Node in get_children():
		var beetle := child as ShellBeetle
		if beetle:
			_left += 1
			beetle.foxes = foxes
			beetle.defeated.connect(_on_defeated.unbind(1))


func get_left() -> int:
	return _left


func _on_defeated() -> void:
	_left -= 1
	if _left <= 0:
		solve()
