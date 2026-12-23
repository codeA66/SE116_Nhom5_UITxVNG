class_name CakeTable
extends CourseTrigger
## Bàn đặt bánh: mang bánh lại gần là xong phòng.

@export var radius: float = 1.5
@export var top_height: float = 0.95

@onready var _sound: AudioStreamPlayer = $Sound


func is_near(point: Vector3) -> bool:
	return Vector2(point.x - global_position.x, point.z - global_position.z).length() < radius


func serve() -> void:
	_sound.play()
	ScreenShake.add_trauma(0.25)
	solve()
