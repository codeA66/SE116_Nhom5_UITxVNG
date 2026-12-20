class_name EnergyFeedback
extends CanvasLayer
## Năng lượng tụt (bắn) hoặc hồi (chém trúng) thì thanh năng lượng sáng lên và chữ nổi "-1 năng lượng" /
## "+1 năng lượng" bay lên cạnh thanh, mỗi loại hiện tối đa drain_repeat / gain_repeat lần. Lần hồi đầu tiên mở
## thêm popup gain_tutorial (người chơi biết chém trúng là nạp). Chỉ bật sau khi arm_source phát arm_signal
## (vd. chỗ nhặt cung bị xoá = đã nhặt); arm_source đã mất từ trước (vào lại khu) thì bật ngay.

signal shown(kind: StringName, amount: int)
## Lần hồi năng lượng đầu tiên sau khi bật (nguồn cho dòng mục tiêu "chém trúng để nạp")
signal gained

const DRAIN: StringName = &"drain"
const GAIN: StringName = &"gain"

## Để trống = bật ngay
@export var arm_source: Node
@export var arm_signal: StringName = &"tree_exited"
## Thanh năng lượng, tính từ Player
@export var energy_bar_path: NodePath = ^"HUD/EnergyBar"
## Ô popup hướng dẫn, tính từ Player
@export var popup_path: NodePath = ^"HUD/TutorialPopup"
@export var drain_text: String = "-{amount} năng lượng"
@export var gain_text: String = "+{amount} năng lượng"
@export var drain_color: Color = Color(1.0, 0.55, 0.45)
@export var gain_color: Color = Color(0.55, 0.95, 1.0)
## Số lần hiện chữ nổi cho mỗi loại (chặng kiếm chém nhiều lần: lặp vài lần để người chơi chắc chắn thấy)
@export_range(1, 50) var drain_repeat: int = 1
@export_range(1, 50) var gain_repeat: int = 1
## Popup ngắn (không dừng game) mở ở lần hồi đầu tiên. Trống = không có
@export var gain_tutorial: TutorialData
## Giây giữ thanh sáng + chữ nổi
@export var hold_time: float = 1.8
## Chữ bay lên bao nhiêu px trong hold_time (bắt đầu ngay dưới thanh)
@export var rise: float = 28.0
@export var text_gap: float = 16.0

var _player: Player
var _bar: Control
var _armed: bool = false
var _last: int = 0
var _shown: Dictionary[StringName, int] = {}
var _tween: Tween

@onready var _label: Label = $Label


func _ready() -> void:
	_label.visible = false
	var zone := _find_zone()
	if zone:
		zone.player_spawned.connect(_on_player_spawned)
	if arm_source != null and arm_source.has_signal(arm_signal):
		arm_source.connect(arm_signal, _arm, CONNECT_ONE_SHOT)


func is_armed() -> bool:
	return _armed


func get_label() -> Label:
	return _label


func _on_player_spawned(player: Player) -> void:
	_player = player
	_bar = player.get_node_or_null(energy_bar_path) as Control
	_last = player.energy.current
	player.energy.energy_changed.connect(_on_energy_changed)
	if arm_source == null or not is_instance_valid(arm_source) or arm_source.is_queued_for_deletion():
		_arm()


func _arm() -> void:
	_armed = true
	if is_instance_valid(_player):
		_last = _player.energy.current


func _on_energy_changed(current: int, _max_value: int) -> void:
	var delta := current - _last
	_last = current
	if not _armed or delta == 0:
		return
	var kind := DRAIN if delta < 0 else GAIN
	var count: int = _shown.get(kind, 0)
	if count >= _limit(kind):
		return
	_shown[kind] = count + 1
	_show(kind, absi(delta))
	if kind == GAIN and count == 0:
		_show_gain_tutorial()
		gained.emit()
	if _shown.get(DRAIN, 0) >= drain_repeat and _shown.get(GAIN, 0) >= gain_repeat:
		_player.energy.energy_changed.disconnect(_on_energy_changed)


func _limit(kind: StringName) -> int:
	return drain_repeat if kind == DRAIN else gain_repeat


func _show_gain_tutorial() -> void:
	if gain_tutorial == null or not is_instance_valid(_player):
		return
	var popup := _player.get_node_or_null(popup_path) as TutorialPopup
	if popup:
		popup.show_tutorial(gain_tutorial)


func _show(kind: StringName, amount: int) -> void:
	var text := drain_text if kind == DRAIN else gain_text
	# Dịch câu gốc trước rồi mới điền số (msgid giữ nguyên {amount})
	_label.text = tr(text).format({"amount": amount})
	_label.modulate = drain_color if kind == DRAIN else gain_color
	_label.reset_size()
	var start := Vector2.ZERO
	if is_instance_valid(_bar):
		var rect := _bar.get_global_rect()
		# Dưới thanh: bên phải thanh là dòng máu + tiền, đặt cạnh sẽ đè chữ
		start = Vector2(rect.position.x, rect.end.y + text_gap)
		if _bar.has_method(&"set_tutorial_attention"):
			_bar.call(&"set_tutorial_attention", true)
	_label.position = start
	_label.visible = true
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_label, ^"position:y", start.y - rise, hold_time)
	_tween.parallel().tween_property(_label, ^"modulate:a", 0.0, hold_time * 0.35).set_delay(hold_time * 0.65)
	_tween.tween_callback(_end_show)
	shown.emit(kind, amount)


func _end_show() -> void:
	_label.visible = false
	if is_instance_valid(_bar) and _bar.has_method(&"set_tutorial_attention"):
		_bar.call(&"set_tutorial_attention", false)


func _find_zone() -> ZoneRoot:
	var node := get_parent()
	while node != null and not node is ZoneRoot:
		node = node.get_parent()
	return node as ZoneRoot
