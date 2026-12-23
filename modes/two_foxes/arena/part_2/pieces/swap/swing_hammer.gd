class_name SwingHammer
extends CoursePiece
## Búa đung đưa ngang cầu, trúng ai là văng người đó.

@export_range(0.0, 90.0) var swing_angle: float = 58.0
@export var period: float = 2.6
## Lệch nhịp so với búa khác (0..1 chu kỳ)
@export_range(0.0, 1.0) var phase: float = 0.0
@export var push: float = 10.0

var _time: float = 0.0

@onready var _arm: Node3D = $Arm
@onready var _head: Area3D = $Arm/Head


func _on_setup() -> void:
	_head.body_entered.connect(_on_hit)
	_pose()


func _physics_process(delta: float) -> void:
	_time += delta
	_pose()


func _pose() -> void:
	_arm.rotation.z = deg_to_rad(swing_angle) * sin((_time / period + phase) * TAU)


func _on_hit(body: Node3D) -> void:
	var fox := body as TwoFox
	if fox == null:
		return
	var side := signf(cos((_time / period + phase) * TAU))
	if fox.stun(global_basis.x.normalized() * side * push):
		course.stats.tally(tr("Hôn búa"), fox)
		ScreenShake.add_trauma(0.35)
