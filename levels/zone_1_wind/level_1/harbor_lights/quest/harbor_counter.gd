class_name HarborCounter
extends CanvasLayer
## Ô đếm "Đèn bến 0/3" ở giữa mép trên màn hình. Chỉ hiện khi đang có việc và người chơi đứng trong sân bến.
## Nằm trong group gameplay_overlay nên tự ẩn lúc nói chuyện. Chỉ nghe signal, không có _process.

const SKILL_ACTION: StringName = &"skill"

@export var style: HudStyle = preload("res://resources/ui/hud_style.tres")
## Sân bến; ra khỏi vùng này thì ẩn
@export var court: Area3D
@export_range(0.05, 3.0, 0.05, "suffix:s") var fade_time: float = 0.3
## Đủ đèn rồi thì để số cuối lại bấy lâu cho người chơi kịp thấy
@export_range(0.0, 5.0, 0.05, "suffix:s") var linger_time: float = 1.2
## Ô số nảy lên khi thêm một đèn
@export_range(1.0, 2.0, 0.01) var pop_scale: float = 1.14

var _count: int = 0
var _total: int = 0
var _active: bool = false
var _shown: bool = false
var _fade: Tween
var _pop: Tween

@onready var _panel: PanelContainer = $Top/Panel
@onready var _label: Label = $Top/Panel/Rows/Count
@onready var _hint: Label = $Top/Panel/Rows/Hint


func _ready() -> void:
	_panel.theme = style.theme
	_panel.modulate.a = 0.0
	_panel.hide()
	var box := StyleBoxFlat.new()
	box.bg_color = style.ink
	box.border_color = style.gold
	box.border_width_bottom = 2
	box.content_margin_left = 22.0
	box.content_margin_right = 22.0
	box.content_margin_top = 8.0
	box.content_margin_bottom = 9.0
	_panel.add_theme_stylebox_override(&"panel", box)
	_label.add_theme_color_override(&"font_color", style.ivory)
	_hint.add_theme_color_override(&"font_color", style.gold)
	court.body_entered.connect(_on_court_changed.unbind(1))
	court.body_exited.connect(_on_court_changed.unbind(1))
	Settings.bindings_changed.connect(_refresh_text)
	TouchControls.mode_changed.connect(_refresh_text.unbind(1))
	_refresh_text()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_refresh_text()


func set_count(count: int, total: int) -> void:
	var grew: bool = count > _count and _panel.visible
	_count = count
	_total = total
	_refresh_text()
	if grew:
		_play_pop()


func open() -> void:
	_active = true
	_on_court_changed()


## Xong việc: để số cuối lại một lát rồi mờ đi
func close() -> void:
	_active = false
	if _shown:
		_show(false, linger_time)


## Còn thấy trên màn hình, kể cả lúc đang mờ đi
func is_shown() -> bool:
	return _panel.visible


func get_text() -> String:
	return _label.text


func _on_court_changed() -> void:
	if not _active:
		return
	# Vùng chỉ nhận lớp người chơi: có ai trong đó tức là người chơi đang ở sân
	_show(court.has_overlapping_bodies(), 0.0)


func _show(shown: bool, delay: float) -> void:
	if _shown == shown:
		return
	_shown = shown
	if _fade != null:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_interval(delay)
	if shown:
		_panel.show()
	_fade.tween_property(_panel, ^"modulate:a", 1.0 if shown else 0.0, fade_time)
	if not shown:
		_fade.tween_callback(_panel.hide)


func _play_pop() -> void:
	if _pop != null:
		_pop.kill()
	_label.pivot_offset = _label.size * 0.5
	_label.scale = Vector2.ONE * pop_scale
	_pop = create_tween()
	_pop.tween_property(_label, ^"scale", Vector2.ONE, fade_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _refresh_text() -> void:
	_label.text = tr("Đèn bến  %d/%d") % [_count, _total]
	# Đã thắp được một cối là hiểu cách rồi, khỏi nhắc phím
	_hint.visible = _count == 0
	var action: String = tr("Thổi gió vào cánh quạt")
	_hint.text = action if TouchControls.is_touch_mode() else "[%s]  %s" % [TutorialData.get_action_key_name(SKILL_ACTION), action]
