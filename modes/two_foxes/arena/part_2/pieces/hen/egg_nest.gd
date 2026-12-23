class_name EggNest
extends CourseTrigger
## Ổ ở cuối đường: ôm trứng tới là xong màn.

@export var radius: float = 2.2

@onready var _sound: AudioStreamPlayer = $Sound


func is_near(point: Vector3) -> bool:
	return Vector2(point.x - global_position.x, point.z - global_position.z).length() < radius


func place() -> void:
	_sound.play()
	solve()
