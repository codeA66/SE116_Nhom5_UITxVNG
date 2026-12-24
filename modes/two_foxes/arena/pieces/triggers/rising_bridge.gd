class_name RisingBridge
extends AnimatableBody3D
## Cầu nằm dưới mây, nổi lên khi trigger của nó xong. Mỗi cầu nối đúng một trigger.

@export var trigger: CourseTrigger
@export var sunk_depth: float = 9.0
@export var rise_time: float = 1.1

var _raised_y: float = 0.0

@onready var _sound: AudioStreamPlayer = $Sound


func _ready() -> void:
	_raised_y = position.y
	position.y -= sunk_depth
	visible = false
	trigger.solved.connect(_rise, CONNECT_ONE_SHOT)


func _rise() -> void:
	visible = true
	_sound.play()
	ScreenShake.add_trauma(0.35)
	var tween := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_property(self, "position:y", _raised_y, rise_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
