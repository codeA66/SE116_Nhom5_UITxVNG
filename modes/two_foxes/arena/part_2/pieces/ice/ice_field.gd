class_name IceField
extends CoursePiece
## Mặt băng: cáo trong vùng dùng bộ di chuyển trơn, ghì thì trượt tiếp chứ không dừng ngay.

@export var slick_movement: MovementStats

var _normal: Dictionary[TwoFox, MovementStats] = {}
var _speeds: Dictionary[TwoFox, Vector3] = {}

@onready var _zone: Area3D = $Zone


func _ready() -> void:
	# Trước khi cáo chạy: còn kịp nhớ đà trước lúc state Ghì xoá đi
	process_physics_priority = -5


func _on_setup() -> void:
	_zone.body_entered.connect(_on_entered)
	_zone.body_exited.connect(_on_exited)


func _physics_process(_delta: float) -> void:
	for fox: TwoFox in _normal:
		if not fox.is_local:
			continue
		if fox.state().name == &"Brace":
			fox.knockback = _speeds.get(fox, Vector3.ZERO)
			fox.state_machine.transition_to(&"Skid")
		else:
			_speeds[fox] = fox.velocity


func _on_entered(body: Node3D) -> void:
	var fox := body as TwoFox
	if fox == null or _normal.has(fox):
		return
	_normal[fox] = fox.movement
	fox.movement = slick_movement


func _on_exited(body: Node3D) -> void:
	var fox := body as TwoFox
	if fox == null or not _normal.has(fox):
		return
	fox.movement = _normal[fox]
	_normal.erase(fox)
	_speeds.erase(fox)
