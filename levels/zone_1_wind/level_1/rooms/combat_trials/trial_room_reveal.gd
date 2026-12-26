extends Node
## Đứng ngoài phòng để vẫn nhận cờ khi cả phòng đang ngừng xử lý.

@export_group("Mở tuyến")
@export var room: Node3D
@export var edge: StaticBody3D
@export var prerequisite: StringName
@export var completed: StringName

@export_group("Chuyển động")
@export_range(1.0, 40.0) var depth: float = 12.0
@export_range(0.1, 3.0) var duration: float = 0.9

var _floor: float


func _ready() -> void:
	if _unlocked():
		if edge:
			edge.hide()
			edge.process_mode = Node.PROCESS_MODE_DISABLED
			edge.queue_free()
		return
	_floor = room.position.y
	_hide_floor(room)
	GameState.progress_changed.connect(_on_progress)


func _unlocked() -> bool:
	return GameState.has_flag(prerequisite) or (not completed.is_empty() and GameState.has_flag(completed))


func _hide_floor(floor_node: Node3D) -> void:
	floor_node.hide()
	floor_node.process_mode = Node.PROCESS_MODE_DISABLED
	floor_node.position.y -= depth


func _on_progress() -> void:
	if not _unlocked():
		return
	GameState.progress_changed.disconnect(_on_progress)
	var rise: Tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	room.show()
	rise.tween_property(room, "position:y", _floor, duration)
	rise.finished.connect(_land)


func _land() -> void:
	room.process_mode = Node.PROCESS_MODE_INHERIT
	room.reset_physics_interpolation()
	if edge:
		# Chỉ hạ cổng khi sàn đã nhận va chạm.
		var lower: Tween = create_tween().set_trans(Tween.TRANS_SINE)
		lower.tween_property(edge, "position:y", edge.position.y - depth, duration)
		lower.tween_callback(edge.queue_free)
