class_name IceLightDoor
extends Node3D
## Tấm băng lấp khe cửa hầm (đặt cùng vị trí, góc xoay với cave_doorway_4m). Chặn người chơi và tia sáng.
## Có unlock_flag thì dấu ấn tắt, tấm băng chìm xuống, tắt va chạm rồi báo nguồn sáng dò lại tia.
## Nghe GameState.progress_changed, không kiểm tra mỗi frame. Nạp lại map khi cờ đã có thì mở sẵn.
## Thêm InteractableComponent con (đặt lệch về một phía cửa) thì người chơi phá được từ phía đó: bấm là đặt cờ.

signal opened

@export var unlock_flag: StringName
@export var sink_depth: float = 3.6
@export_range(0.1, 3.0, 0.05) var sink_time: float = 1.0
@export_range(0.0, 1.0, 0.01) var open_trauma: float = 0.25

var _open: bool = false

@onready var _body: StaticBody3D = $Body
@onready var _slab: Node3D = $Model.find_child("Slab", true, false) as Node3D
@onready var _seal: Node3D = $Model.find_child("Seal", true, false) as Node3D
@onready var _button: InteractableComponent = get_node_or_null(^"InteractableComponent") as InteractableComponent


func _ready() -> void:
	if unlock_flag.is_empty():
		push_error("%s chưa đặt unlock_flag, cửa khoá mãi" % get_path())
		return
	if _button:
		_button.interacted.connect(_on_button_interacted)
	if GameState.has_flag(unlock_flag):
		_open = true
		if _button:
			_button.enabled = false
		_set_shapes_disabled(true, false)
		if _slab:
			_slab.visible = false
		if _seal:
			_seal.visible = false
		return
	GameState.progress_changed.connect(_on_progress_changed)


func is_open() -> bool:
	return _open


func _on_progress_changed() -> void:
	if not GameState.has_flag(unlock_flag):
		return
	GameState.progress_changed.disconnect(_on_progress_changed)
	_open = true
	if _button:
		_button.enabled = false
	_set_shapes_disabled(true, true)
	# va chạm tắt ở cuối khung (set_deferred): báo dò tia sau đó
	get_tree().call_group.call_deferred(LightSource.GROUP, &"request_retrace")
	ScreenShake.add_trauma(open_trauma)
	if _seal:
		_seal.visible = false
	opened.emit()
	if _slab:
		var tw := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(_slab, "position:y", _slab.position.y - sink_depth, sink_time)
		tw.finished.connect(func() -> void: _slab.visible = false)


func _on_button_interacted(_interactor: Node3D) -> void:
	if not _open:
		GameState.set_flag(unlock_flag)


func _set_shapes_disabled(disabled: bool, deferred: bool) -> void:
	for c in _body.get_children():
		var shape := c as CollisionShape3D
		if shape == null:
			continue
		if deferred:
			shape.set_deferred(&"disabled", disabled)
		else:
			shape.disabled = disabled
