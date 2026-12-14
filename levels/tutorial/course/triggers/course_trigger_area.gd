class_name CourseTriggerArea
extends Area3D
## Vùng chạm trong khu tutorial: player bước vào thì phát player_entered (mặc định một lần).
## Dùng làm nguồn cho CourseStep (progress_signal = &"player_entered").

signal player_entered

## Tắt: phát mỗi lần player bước vào
@export var one_shot: bool = true

var _done: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if _done or not body is Player:
		return
	_done = one_shot
	if one_shot:
		set_deferred(&"monitoring", false)
	player_entered.emit()
	_on_player_entered(body as Player)


## Lớp con ghi đè để làm việc riêng khi player vào
func _on_player_entered(_player: Player) -> void:
	pass
