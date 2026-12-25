extends Node3D
## Mặt trụ chỉ nhận va chạm lúc đã vào đúng ô.

@export_group("Trụ đá")
@export var depth: float = 8.0
@export var travel_time: float = 0.68
@export_enum("Thuận:1", "Ngược:-1") var motion_sign: int = 1

var home: Vector3
var is_open: bool = false
@onready var _shape: CollisionShape3D = $Body/Shape


func _ready() -> void:
	home = position
	position.y -= depth
	visible = false
	_shape.disabled = true


func sink() -> void:
	_shape.set_deferred("disabled", true)
	var motion: Tween = create_tween()
	motion.tween_property(self, "position:y", home.y - depth, travel_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	# Chỉ trả về làn gốc sau khi bệ khuất khỏi tầm nhìn.
	motion.tween_callback(settle.bind(home + Vector3.DOWN * depth, false))


func move_to(destination: Vector3, raised: bool, delay: float) -> void:
	var end: Vector3 = destination if raised else home + Vector3.DOWN * depth
	if position.is_equal_approx(end):
		return
	_shape.set_deferred("disabled", true)
	var motion: Tween = create_tween()
	motion.tween_interval(delay)
	if raised:
		motion.tween_callback(show)
	motion.tween_property(self, "position", end, travel_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	motion.tween_callback(settle.bind(end, raised))


func settle(destination: Vector3, raised: bool) -> void:
	position = destination
	visible = raised
	_shape.set_deferred("disabled", not raised)


func set_open(open: bool, animated: bool = true) -> void:
	is_open = open
	if animated:
		move_to(home, not open, 0.0)
	else:
		settle(home + Vector3.DOWN * depth if open else home, not open)
