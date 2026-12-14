class_name HudExplainer
extends CanvasLayer
## Màn giải thích HUD: dừng game, tối màn hình trừ phần HUD cần giải thích (khung vàng nhấp nháy + mũi tên),
## cạnh đó là ô chữ (tiêu đề + summary của TutorialData) và nút "Đã hiểu". Chạy lần lượt các bài trong steps.
## Phần HUD lấy theo TutorialData.hud_focus và focus_targets (đường dẫn tính từ Player). Bài được ghi vào sổ
## hướng dẫn, không bật popup nhỏ.

signal step_shown(tutorial: TutorialData)
signal finished

@export var steps: Array[TutorialData] = []
## hud_focus -> đường dẫn phần HUD tính từ Player. Thêm phần mới: thêm khoá ở đây
@export var focus_targets: Dictionary[StringName, NodePath] = {
	&"health": ^"HUD/GameHud/HealthPanel",
	&"energy": ^"HUD/EnergyBar",
}
@export var frame_padding: float = 12.0
## Khoảng cách từ khung tới ô chữ
@export var box_gap: float = 70.0
@export var screen_margin: float = 16.0
@export var pulse_time: float = 0.45
@export var fade_time: float = 0.15

var _player: Player
var _index: int = -1
var _focus_rect: Rect2
var _paused_by_me: bool = false
var _pulse: Tween

@onready var _root: Control = $Root
@onready var _dims: Array[ColorRect] = [$Root/DimTop, $Root/DimBottom, $Root/DimLeft, $Root/DimRight]
@onready var _frame: Panel = $Root/Frame
@onready var _arrow: Label = $Root/Arrow
@onready var _box: PanelContainer = $Root/Box
@onready var _title: Label = %Title
@onready var _body: Label = %Body
@onready var _ok: Button = %OkButton


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	_ok.pressed.connect(confirm)
	var zone := _find_zone()
	if zone:
		zone.player_spawned.connect(func(player: Player) -> void: _player = player)


func _exit_tree() -> void:
	if _paused_by_me:
		get_tree().paused = false
		_paused_by_me = false


func _unhandled_input(event: InputEvent) -> void:
	# Phím F (tương tác) cũng đóng được như bảng hướng dẫn chung; Enter / Space do nút đang chọn lo
	if visible and event.is_action_pressed(&"interact") and not event.is_echo():
		get_viewport().set_input_as_handled()
		confirm()


func start() -> void:
	if is_open() or steps.is_empty() or not is_instance_valid(_player):
		return
	if not get_tree().paused:
		get_tree().paused = true
		_paused_by_me = true
	_root.modulate.a = 0.0
	show()
	create_tween().tween_property(_root, ^"modulate:a", 1.0, fade_time)
	_index = -1
	_next()


func is_open() -> bool:
	return visible


func get_current() -> TutorialData:
	return steps[_index] if is_open() and _index >= 0 and _index < steps.size() else null


func get_focus_rect() -> Rect2:
	return _focus_rect


func get_ok_button() -> Button:
	return _ok


## Bấm "Đã hiểu": sang bài sau, hết bài thì đóng
func confirm() -> void:
	if is_open():
		_next()


func _next() -> void:
	_index += 1
	if _index >= steps.size():
		_close()
		return
	var tutorial := steps[_index]
	GameState.unlock_tutorial(tutorial, false)
	_title.text = tutorial.title
	_body.text = tutorial.summary
	var target := _find_target(tutorial)
	_layout(target.get_global_rect() if target else Rect2())
	_ok.grab_focus()
	step_shown.emit(tutorial)


func _close() -> void:
	if _pulse:
		_pulse.kill()
	hide()
	_index = -1
	if _paused_by_me:
		get_tree().paused = false
		_paused_by_me = false
	finished.emit()


func _find_target(tutorial: TutorialData) -> Control:
	if not is_instance_valid(_player) or not focus_targets.has(tutorial.hud_focus):
		return null
	return _player.get_node_or_null(focus_targets[tutorial.hud_focus]) as Control


func _layout(target_rect: Rect2) -> void:
	var view := _root.get_viewport_rect().size
	_focus_rect = target_rect.grow(frame_padding) if target_rect.has_area() else Rect2(view * 0.5, Vector2.ZERO)
	var r := _focus_rect
	_set_rect(_dims[0], Rect2(0.0, 0.0, view.x, r.position.y))
	_set_rect(_dims[1], Rect2(0.0, r.end.y, view.x, view.y - r.end.y))
	_set_rect(_dims[2], Rect2(0.0, r.position.y, r.position.x, r.size.y))
	_set_rect(_dims[3], Rect2(r.end.x, r.position.y, view.x - r.end.x, r.size.y))
	_frame.visible = target_rect.has_area()
	_arrow.visible = _frame.visible
	_set_rect(_frame, r)
	_box.reset_size()
	var box_size := _box.get_combined_minimum_size()
	var box_pos := Vector2(r.end.x + box_gap, r.position.y)
	box_pos.x = clampf(box_pos.x, screen_margin, view.x - box_size.x - screen_margin)
	box_pos.y = clampf(box_pos.y, screen_margin, view.y - box_size.y - screen_margin)
	_box.position = box_pos
	_arrow.reset_size()
	_arrow.position = Vector2(r.end.x + (box_gap - _arrow.size.x) * 0.5, r.get_center().y - _arrow.size.y * 0.5)
	if _pulse:
		_pulse.kill()
	if _frame.visible:
		_pulse = create_tween().set_loops()
		_pulse.tween_property(_frame, ^"modulate:a", 0.35, pulse_time).set_trans(Tween.TRANS_SINE)
		_pulse.tween_property(_frame, ^"modulate:a", 1.0, pulse_time).set_trans(Tween.TRANS_SINE)


func _set_rect(control: Control, rect: Rect2) -> void:
	control.position = rect.position
	control.size = Vector2(maxf(rect.size.x, 0.0), maxf(rect.size.y, 0.0))


func _find_zone() -> ZoneRoot:
	var node := get_parent()
	while node != null and not node is ZoneRoot:
		node = node.get_parent()
	return node as ZoneRoot
