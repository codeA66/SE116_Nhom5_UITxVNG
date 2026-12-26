class_name HudExplainer
extends CanvasLayer
## Màn giải thích HUD: dừng game, tối màn hình trừ phần HUD cần giải thích (khung sáng nhấp nháy + vệt bút đỏ chỉ vào),
## cạnh đó là ô chữ (tiêu đề + summary của TutorialData) và nút "Đã hiểu". Chạy lần lượt các bài trong steps.
## Phần HUD lấy theo TutorialData.hud_focus và focus_targets (đường dẫn tính từ Player). Bài được ghi vào sổ
## hướng dẫn, không bật popup nhỏ. Ô chữ là giấy mực tối, font Signika nhúng (web giống bản máy).
## Vệt chỉ là nét bút, không dùng chữ "◀": font nhúng có thể thiếu ký tự này, bản web không mượn được font máy.

signal step_shown(tutorial: TutorialData)
signal finished

@export var steps: Array[TutorialData] = []
## hud_focus -> đường dẫn phần HUD tính từ Player. Thêm phần mới: thêm khoá ở đây
@export var focus_targets: Dictionary[StringName, NodePath] = {
	&"health": ^"HUD/GameHud/HealthPanel",
	&"energy": ^"HUD/EnergyBar",
	&"soul_jade": ^"HUD/CurrencyCounter",
}
@export var frame_padding: float = 12.0
## Khoảng cách từ khung tới ô chữ
@export var box_gap: float = 70.0
@export var screen_margin: float = 16.0
@export var pulse_time: float = 0.45
@export var fade_time: float = 0.15
## Vừa mở thì chưa nhận phím trong chừng này giây: người chơi còn đang bấm đánh / nhảy sẽ tắt mất mà không kịp thấy
@export_range(0.0, 3.0, 0.05) var input_guard_time: float = 0.6
## Khung sáng thu từ cỡ này về đúng phần HUD, kéo mắt người chơi tới đó
@export_range(1.0, 10.0, 0.1) var frame_zoom_from: float = 5.0
@export_range(0.05, 2.0, 0.01) var frame_zoom_time: float = 0.45
@export_group("Giấy mực")
@export var skin: UiSkin = preload("res://resources/ui/skins/ink_night.tres")
## Cỡ vệt bút chỉ từ ô chữ sang khung (px)
@export var pointer_size: Vector2 = Vector2(56.0, 18.0)
## Giây vệt chỉ và nét kẻ dưới tiêu đề quét hết mỗi bài
@export_range(0.05, 2.0, 0.01) var stroke_time: float = 0.28
@export_group("Âm thanh")
@export var sound_open: AudioStream = preload("res://assets/audio/sfx/system/ui_overlay/ui_inventory_open.ogg")
@export var sound_hover: AudioStream = preload("res://assets/audio/sfx/system/ui_core/ui_hover.ogg")
@export var sound_step: AudioStream = preload("res://assets/audio/sfx/system/ui_core/ui_tab_switch.ogg")
@export var sound_confirm: AudioStream = preload("res://assets/audio/sfx/system/ui_core/ui_click_confirm.ogg")

var _player: Player
var _index: int = -1
var _focus_rect: Rect2
var _paused_by_me: bool = false
var _pulse: Tween
var _strokes: Tween
var _zoom: Tween
var _opened_at: int = 0
var _sfx: AudioStreamPlayer

@onready var _root: Control = $Root
@onready var _dims: Array[ColorRect] = [$Root/DimTop, $Root/DimBottom, $Root/DimLeft, $Root/DimRight]
@onready var _frame: Panel = $Root/Frame
@onready var _arrow: InkStroke = $Root/Arrow
@onready var _rule: InkStroke = %Rule
@onready var _box: PanelContainer = $Root/Box
@onready var _title: Label = %Title
@onready var _body: Label = %Body
@onready var _ok: Button = %OkButton


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	_sfx = AudioStreamPlayer.new()
	_sfx.name = "UiSfx"
	_sfx.bus = &"SFX"
	_sfx.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_sfx)
	_root.theme = skin.panel_theme(true)
	_title.add_theme_color_override(&"font_color", skin.light)
	_body.add_theme_color_override(&"font_color", skin.light)
	_ok.pressed.connect(_confirm_from_input)
	_ok.mouse_entered.connect(func() -> void:
		if visible:
			_play_sfx(sound_hover))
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
		_confirm_from_input()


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
	_opened_at = Time.get_ticks_msec()
	_play_sfx(sound_open)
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
		_play_sfx(sound_step if _index + 1 < steps.size() else sound_confirm)
		_next()


func _confirm_from_input() -> void:
	if Time.get_ticks_msec() - _opened_at >= roundi(input_guard_time * 1000.0):
		confirm()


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
	if _strokes:
		_strokes.kill()
	if _zoom:
		_zoom.kill()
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
	_arrow.size = pointer_size
	_arrow.position = Vector2(r.end.x + (box_gap - pointer_size.x) * 0.5, r.get_center().y - pointer_size.y * 0.5)
	_play_strokes()
	if _pulse:
		_pulse.kill()
	if _zoom:
		_zoom.kill()
	if _frame.visible:
		_frame.pivot_offset = _frame.size * 0.5
		_frame.scale = Vector2.ONE * frame_zoom_from
		_zoom = create_tween()
		_zoom.tween_property(_frame, ^"scale", Vector2.ONE, frame_zoom_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_pulse = create_tween().set_loops()
		_pulse.tween_property(_frame, ^"modulate:a", 0.35, pulse_time).set_trans(Tween.TRANS_SINE)
		_pulse.tween_property(_frame, ^"modulate:a", 1.0, pulse_time).set_trans(Tween.TRANS_SINE)


## Mỗi bài: vệt chỉ quét từ ô chữ về phía khung, nét kẻ dưới tiêu đề kẻ dần
func _play_strokes() -> void:
	if _strokes:
		_strokes.kill()
	_arrow.head = 0.0
	_rule.head = 0.0
	_strokes = create_tween().set_parallel()
	_strokes.tween_property(_arrow, ^"head", 1.0, stroke_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_strokes.tween_property(_rule, ^"head", 1.0, stroke_time).set_delay(stroke_time * 0.5) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _set_rect(control: Control, rect: Rect2) -> void:
	control.position = rect.position
	control.size = Vector2(maxf(rect.size.x, 0.0), maxf(rect.size.y, 0.0))


func _find_zone() -> ZoneRoot:
	var node := get_parent()
	while node != null and not node is ZoneRoot:
		node = node.get_parent()
	return node as ZoneRoot


func _play_sfx(stream: AudioStream) -> void:
	if _sfx == null or stream == null:
		return
	_sfx.stream = stream
	_sfx.play()
