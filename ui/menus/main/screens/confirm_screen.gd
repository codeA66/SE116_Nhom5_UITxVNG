class_name ConfirmScreen
extends MenuScreen
## Hộp xác nhận xóa hồ sơ trên giấy mực. Mặc định chọn "Không": bấm nhầm Enter không mất hành trình.
## Mở: giấy rơi xuống, nảy nhẹ, nét bút kẻ dần. Bấm "Xóa": hồ sơ xóa ngay, con dấu son đập xuống góc giấy, giấy rung,
## rồi hộp mới tan. Chỉ chạy tween khi đang diễn, không có _process.

signal confirmed
signal cancelled

## %d = số ô
@export var question_format: String = "Xóa hồ sơ %d?"
@export var warning_text: String = "Hành trình này sẽ mất vĩnh viễn."

@export_group("Giấy")
## Giấy rơi từ trên xuống bấy nhiêu px khi mở
@export var paper_drop: float = 26.0
## Độ nảy khi giấy chạm chỗ (0 = không nảy)
@export_range(0.0, 3.0, 0.05) var paper_bounce: float = 1.0

@export_group("Con dấu")
## Cỡ con dấu khi đã nằm trên giấy (so với cỡ vẽ của skin)
@export var seal_scale: float = 1.7
## Con dấu bắt đầu to gấp bấy nhiêu lần rồi đập xuống
@export var seal_lift: float = 1.8
@export var seal_time: float = 0.14
## Dấu nằm yên bấy nhiêu giây trước khi hộp tan
@export var seal_hold: float = 0.18
@export var shake_strength: float = 5.0
@export var shake_time: float = 0.2
## Số lần rung qua lại
@export var shake_cycles: float = 3.0

var _slot: int = 0
var _stamp_tween: Tween
var _drop: float = 0.0
var _shake: float = 0.0
## Vị trí gốc (từ scene) của giấy và khối chữ: rơi / rung lệch khỏi đây
var _paper_rest: Rect2
var _box_rest: Rect2

@onready var _paper: InkPanel = $Paper
@onready var _seal: InkPanel = $Paper/Seal
@onready var _rule: InkPanel = $Box/Divider
@onready var _question: Label = $Box/Question
@onready var _warning: Label = $Box/Warning
@onready var _no: MenuItem = $Box/Buttons/No
@onready var _yes: MenuItem = $Box/Buttons/Yes


func _ready() -> void:
	super._ready()
	var skin: UiSkin = _paper.skin
	var dark: bool = _paper.modal and skin.use_dark_modal
	theme = skin.panel_theme(dark)
	_dim.color = Color(skin.night, skin.overlay_dim)
	_warning.add_theme_color_override(&"font_color", skin.light if dark else skin.vermilion)
	_paper_rest = _rect_of(_paper)
	_box_rest = _rect_of(_box)
	_seal.pivot_offset = _seal.size * 0.5
	_seal.modulate.a = 0.0
	_no.pressed.connect(cancelled.emit)
	_yes.pressed.connect(_on_yes)
	default_focus = _no
	# Khóa vòng chọn trong hộp: mũi tên không chạy ra các nút phía sau
	for button: Control in [_no, _yes]:
		button.focus_neighbor_top = button.get_path()
		button.focus_neighbor_bottom = button.get_path()
	_no.focus_neighbor_left = _yes.get_path()
	_yes.focus_neighbor_right = _no.get_path()


func setup(slot: int, _data: MainMenuData) -> void:
	_slot = slot
	_refresh_question()
	_warning.text = warning_text
	_reset_seal()


## Đang đóng dấu thì chờ dấu nằm yên rồi mới tan; nút đã khóa ngay để không bấm lại được
func hide_screen(data: MainMenuData) -> void:
	if _stamp_tween and _stamp_tween.is_running():
		focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
		mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
		# Tween bị hủy (mở lại hộp) thì không phát finished: hộp mới mở không bị ẩn nhầm
		await _stamp_tween.finished
	super.hide_screen(data)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready() and _slot > 0:
		_refresh_question()


func _present_content(amount: float, _travel: float) -> void:
	_paper.modulate.a = smoothstep(0.0, 0.43, amount)
	_rule.reveal = smoothstep(0.12, 0.81, amount)
	_drop = paper_drop * (1.0 - _ease_back(clampf(amount, 0.0, 1.0)))
	_place()


func _refresh_question() -> void:
	_question.text = tr(question_format) % _slot


func _on_yes() -> void:
	_stamp()
	confirmed.emit()


## Dấu son đập xuống: to + mờ -> lún dưới cỡ thật -> bật về; giấy rung theo cú đập
func _stamp() -> void:
	_reset_seal()
	var hit: float = maxf(seal_time, 0.01)
	_seal.scale = Vector2.ONE * seal_scale * seal_lift
	_stamp_tween = create_tween()
	_stamp_tween.tween_property(_seal, ^"modulate:a", 1.0, hit * 0.5)
	_stamp_tween.parallel().tween_property(_seal, ^"scale", Vector2.ONE * seal_scale * 0.94, hit) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_stamp_tween.tween_property(_seal, ^"scale", Vector2.ONE * seal_scale, hit * 0.6) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_stamp_tween.parallel().tween_method(_set_shake, 0.0, 1.0, maxf(shake_time, 0.01))
	_stamp_tween.tween_interval(seal_hold)


func _reset_seal() -> void:
	if _stamp_tween:
		_stamp_tween.kill()
	_seal.modulate.a = 0.0
	_seal.scale = Vector2.ONE * seal_scale
	_set_shake(1.0)


func _set_shake(progress: float) -> void:
	_shake = sin(progress * shake_cycles * TAU) * shake_strength * (1.0 - progress)
	_place()


func _place() -> void:
	var shift: Vector2 = Vector2(_shake, -_drop)
	for pair: Array in [[_paper, _paper_rest], [_box, _box_rest]]:
		var node: Control = pair[0]
		var rest: Rect2 = pair[1]
		node.offset_left = rest.position.x + shift.x
		node.offset_top = rest.position.y + shift.y
		node.offset_right = rest.end.x + shift.x
		node.offset_bottom = rest.end.y + shift.y


## Đi tới đích, vượt nhẹ rồi về (paper_bounce = độ vượt)
func _ease_back(t: float) -> float:
	var over: float = paper_bounce
	var u: float = t - 1.0
	return 1.0 + (over + 1.0) * u * u * u + over * u * u


func _rect_of(node: Control) -> Rect2:
	return Rect2(node.offset_left, node.offset_top, node.offset_right - node.offset_left, node.offset_bottom - node.offset_top)
