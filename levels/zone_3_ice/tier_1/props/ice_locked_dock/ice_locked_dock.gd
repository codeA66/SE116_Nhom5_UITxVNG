class_name IceLockedDock
extends StaticBody3D
## Chắn băng khoá lối vào bến (dấu Seal phát sáng). Có cờ mở khoá thì chìm xuống và tắt va chạm.
## Nghe GameState.progress_changed thay vì kiểm tra mỗi frame; nạp lại map khi cờ đã có thì mở sẵn.

## Cờ GameState mở bến (đảo lấy chìa bật cờ này)
@export var unlock_flag: StringName
## Chìm bao sâu dưới mặt cầu tàu (cao hơn hình chắn để không ló lên)
@export var sink_depth: float = 3.0
@export_range(0.1, 3.0, 0.05) var sink_time: float = 0.8
## Rung màn hình khi mở
@export_range(0.0, 1.0, 0.01) var open_trauma: float = 0.2

var _open := false

@onready var _shape: CollisionShape3D = $CollisionShape3D
@onready var _model: Node3D = $Model


func _ready() -> void:
	if unlock_flag.is_empty():
		push_error("%s chưa đặt unlock_flag, bến khoá mãi" % get_path())
		return
	if GameState.has_flag(unlock_flag):
		_set_open()
		return
	GameState.progress_changed.connect(_on_progress_changed)


func is_open() -> bool:
	return _open


func _on_progress_changed() -> void:
	if not GameState.has_flag(unlock_flag):
		return
	GameState.progress_changed.disconnect(_on_progress_changed)
	_open = true
	_shape.set_deferred(&"disabled", true)
	ScreenShake.add_trauma(open_trauma)
	var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_property(_model, "position:y", _model.position.y - sink_depth, sink_time)
	tw.finished.connect(func() -> void: _model.visible = false)


func _set_open() -> void:
	_open = true
	_shape.disabled = true
	_model.visible = false
