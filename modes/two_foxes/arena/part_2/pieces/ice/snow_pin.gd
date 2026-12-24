class_name SnowPin
extends CoursePiece
## Người tuyết: tông vào thì vỡ tung và hãm bớt đà. Đứng ở chỗ cua nên cũng là cái phanh cứu mạng.

@export_range(0.0, 1.0) var speed_kept: float = 0.25
@export var burst_time: float = 0.35

var _tween: Tween

@onready var _area: Area3D = $Area
@onready var _visual: Node3D = $Visual
@onready var _sound: AudioStreamPlayer3D = $Sound


func _on_setup() -> void:
	_area.body_entered.connect(_on_hit)


func on_section_reset() -> void:
	if _tween:
		_tween.kill()
	_visual.scale = Vector3.ONE
	_visual.position = Vector3.ZERO
	_visual.visible = true
	_area.set_deferred(&"monitoring", true)


func _on_hit(body: Node3D) -> void:
	var fox := body as TwoFox
	if fox == null:
		return
	fox.velocity.x *= speed_kept
	fox.velocity.z *= speed_kept
	_area.set_deferred(&"monitoring", false)
	_sound.play()
	ScreenShake.add_trauma(0.2)
	course.stats.tally(tr("Phá người tuyết"), fox)
	_tween = create_tween().set_parallel()
	_tween.tween_property(_visual, "scale", Vector3(2.2, 0.1, 2.2), burst_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_visual, "position:y", -0.2, burst_time)
	_tween.chain().tween_callback(_visual.hide)
