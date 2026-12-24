class_name EggSocket
extends CourseTrigger
## Ổ nhận quả chuông gió. Lăn vào là hút xuống và mở đường.

@export var egg: WindEgg

@onready var _area: Area3D = $Area
@onready var _sound: AudioStreamPlayer = $Sound


func _ready() -> void:
	_area.body_entered.connect(_on_body_entered)


func on_section_reset() -> void:
	if not is_solved:
		egg.reset_home()


func _on_body_entered(body: Node3D) -> void:
	if body != egg or is_solved:
		return
	egg.settle(global_position + Vector3.UP * (egg.radius * 0.55))
	_sound.play()
	ScreenShake.add_trauma(0.3)
	solve()
