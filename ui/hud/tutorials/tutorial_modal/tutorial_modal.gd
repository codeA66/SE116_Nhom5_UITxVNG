class_name TutorialModal
extends CanvasLayer
## Màn hướng dẫn giữa màn hình cho bài có pause_game: dừng game tới khi người chơi bấm OK (chuột, Enter / Space, F).
## Nghe GameState.tutorial_unlocked như TutorialPopup; bài mới chỉ cần tạo .tres bật pause_game, không sửa code.
## Giấy mực tối: mở thì giấy bung dọc từ giữa, nét bút dưới tiêu đề kẻ dần; font Signika nhúng (web giống bản máy).

signal modal_opened(tutorial: TutorialData)
signal modal_closed(tutorial: TutorialData)

## Các action đóng màn (ngoài nút OK)
@export var confirm_actions: Array[StringName] = [&"ui_accept", &"interact"]
@export_range(0.0, 1.0, 0.01) var fade_duration: float = 0.18
@export var skin: UiSkin = preload("res://resources/ui/skins/ink_night.tres")
@export_group("Âm thanh")
@export var sound_open: AudioStream = preload("res://assets/audio/sfx/system/ui_overlay/ui_inventory_open.ogg")
@export var sound_hover: AudioStream = preload("res://assets/audio/sfx/system/ui_core/ui_hover.ogg")
@export var sound_confirm: AudioStream = preload("res://assets/audio/sfx/system/ui_core/ui_click_confirm.ogg")

var _queue: Array[TutorialData] = []
var _current: TutorialData
var _paused_by_me: bool = false
var _closing: bool = false
var _mouse_mode: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
var _tween: Tween
var _sfx: AudioStreamPlayer

@onready var _root: Control = $Root
@onready var _title: Label = %Title
@onready var _body: Label = %Body
@onready var _ok: Button = %Ok
@onready var _panel: Control = %Panel
@onready var _rule: InkStroke = %Rule


func _ready() -> void:
	# Phải chạy khi cây đang dừng để nhận phím và tween mờ dần
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	set_process_unhandled_input(false)
	_sfx = AudioStreamPlayer.new()
	_sfx.name = "UiSfx"
	_sfx.bus = &"SFX"
	_sfx.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_sfx)
	_ok.pressed.connect(close)
	_ok.mouse_entered.connect(func() -> void:
		if visible and not _closing:
			_play_sfx(sound_hover))
	_root.theme = skin.panel_theme(true)
	_title.add_theme_color_override(&"font_color", skin.light)
	_body.add_theme_color_override(&"font_color", skin.light)
	_panel.resized.connect(func() -> void: _panel.pivot_offset = _panel.size * 0.5)
	GameState.tutorial_unlocked.connect(show_tutorial)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	for action: StringName in confirm_actions:
		if event.is_action_pressed(action):
			get_viewport().set_input_as_handled()
			close()
			return


func is_open() -> bool:
	return _current != null


func show_tutorial(tutorial: TutorialData) -> void:
	if tutorial == null or not tutorial.pause_game or tutorial == _current or _queue.has(tutorial):
		return
	_queue.append(tutorial)
	if _current == null:
		_show_next()


func close() -> void:
	if _current == null or _closing:
		return
	_closing = true
	_play_sfx(sound_confirm)
	var finished := _current
	set_process_unhandled_input(false)
	_ok.release_focus()
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_root, ^"modulate:a", 0.0, fade_duration)
	await _tween.finished
	hide()
	_current = null
	_closing = false
	modal_closed.emit(finished)
	if not _queue.is_empty():
		_show_next()
		return
	# Chờ một frame rồi mới chạy lại game: phím vừa bấm để đóng (F / Space) không lọt sang player thành tương tác / nhảy
	await get_tree().process_frame
	_resume()


func _show_next() -> void:
	_current = _queue.pop_front()
	_title.text = _current.title
	_body.text = _current.get_summary(TouchControls.is_touch_mode())
	if not _paused_by_me and not get_tree().paused:
		get_tree().paused = true
		_paused_by_me = true
		_mouse_mode = Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_root.modulate.a = 0.0
	show()
	_ok.grab_focus()
	_play_sfx(sound_open)
	set_process_unhandled_input(true)
	if _tween:
		_tween.kill()
	_panel.scale = Vector2(1.0, skin.press_scale.y)
	_rule.head = 0.0
	_tween = create_tween().set_parallel()
	_tween.tween_property(_root, ^"modulate:a", 1.0, fade_duration)
	# Giấy bung dọc như mở cuộn giấy, nét bút kẻ sau khi giấy đã mở phần lớn
	_tween.tween_property(_panel, ^"scale:y", 1.0, fade_duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_rule, ^"head", 1.0, skin.swipe_time * skin.stroke_time_ratio).set_delay(fade_duration * 0.5) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	modal_opened.emit(_current)


func _resume() -> void:
	# Chỉ bỏ dừng khi chính màn này dừng game (menu khác đang dừng thì để nguyên)
	if not _paused_by_me:
		return
	_paused_by_me = false
	Input.mouse_mode = _mouse_mode
	get_tree().paused = false


func _play_sfx(stream: AudioStream) -> void:
	if _sfx == null or stream == null:
		return
	_sfx.stream = stream
	_sfx.play()
