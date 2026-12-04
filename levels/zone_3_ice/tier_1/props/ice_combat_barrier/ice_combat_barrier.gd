class_name IceCombatBarrier
extends StaticBody3D
## Rào gai băng chắn lối ra phòng đấu: trận bắt đầu thì dâng lên (có va chạm), thắng thì hạ xuống và mở lối.
## Nạp lại map khi trận đã thắng thì nằm sẵn dưới sàn. Nghe signal của Encounter, không kiểm tra mỗi frame.
## Khác EncounterBarrier (dựng lên rồi đóng mãi, ra bằng ArenaWarp): dùng cho đảo đi tiếp bằng bến sau khi thắng.

## Trận điều khiển rào này
@export var encounter: Encounter
## Rào chìm bao nhiêu mét dưới sàn khi hạ (cao hơn chiều cao hình rào để không ló lên)
@export var sink_depth: float = 2.4
@export_range(0.05, 3.0, 0.05) var rise_time: float = 0.35
@export_range(0.05, 3.0, 0.05) var sink_time: float = 0.6
## Rung màn hình khi rào dâng
@export_range(0.0, 1.0, 0.01) var rise_trauma: float = 0.15

var _top_y: float
var _tween: Tween

@onready var _shape: CollisionShape3D = $CollisionShape3D
@onready var _model: Node3D = $Model


func _ready() -> void:
	_top_y = _model.position.y
	_set_down()
	if encounter == null:
		push_error("%s chưa gán encounter, rào luôn hạ" % get_path())
		return
	var won := not encounter.persistent_id.is_empty() and GameState.has_flag(encounter.persistent_id)
	if not won:
		encounter.started.connect(_rise, CONNECT_ONE_SHOT)
		encounter.cleared.connect(_sink, CONNECT_ONE_SHOT)


func is_raised() -> bool:
	return not _shape.disabled


func _set_down() -> void:
	_model.position.y = _top_y - sink_depth
	_model.visible = false
	_shape.set_deferred(&"disabled", true)


func _rise() -> void:
	_shape.set_deferred(&"disabled", false)
	_model.visible = true
	ScreenShake.add_trauma(rise_trauma)
	_animate(_top_y, rise_time, Tween.EASE_OUT)


func _sink() -> void:
	_shape.set_deferred(&"disabled", true)
	_animate(_top_y - sink_depth, sink_time, Tween.EASE_IN).finished.connect(func() -> void: _model.visible = false)


func _animate(to_y: float, time: float, ease_type: Tween.EaseType) -> Tween:
	if _tween:
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(ease_type)
	_tween.tween_property(_model, "position:y", to_y, time)
	return _tween
