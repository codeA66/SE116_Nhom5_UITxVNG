class_name CourseStep
extends Node
## Một chặng của khu tutorial: đếm tiến độ tới required rồi bật. Là nguồn của StoneGate (signal activated +
## is_active()), nên cổng của chặng tự chìm khi chặng xong.

signal activated
signal progressed(count: int, required: int)

@export var required: int = 1

var count: int = 0


func is_active() -> bool:
	return count >= required


func add_progress(amount: int = 1) -> void:
	if is_active() or amount <= 0:
		return
	count = mini(count + amount, required)
	progressed.emit(count, required)
	if is_active():
		activated.emit()


func complete() -> void:
	add_progress(required - count)
