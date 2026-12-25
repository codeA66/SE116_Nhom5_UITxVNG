class_name IntroChoice
extends CanvasLayer
## Màn chọn đầu khu tutorial: "Học cách chơi" (mặc định) hoặc "Bỏ qua" (tặng kiếm + cung rồi sang Hub).
## Hai nút lớn bấm được bằng chuột, chạm, bàn phím. "Bỏ qua" phải GIỮ skip_hold_time giây (không gỡ lại được,
## tránh chạm nhầm); vệt bút đỏ dưới nút kéo dài theo thời gian giữ. Chỉ hiện lần đầu vào khu (chưa có cờ STARTED_FLAG).
## Giấy mực tối như bảng hướng dẫn: giấy bung dọc, nét kẻ dưới tiêu đề kẻ dần; font Signika nhúng (web giống bản máy).
## Đặt làm con trực tiếp của ZoneRoot.

signal chose_learn

## Cờ thường: đã chọn học thì vào lại khu không hỏi nữa (được ghi file cùng lần lưu lặng ở chặng 2 / 5)
const STARTED_FLAG: StringName = &"tutorial.started"

@export var fade_duration: float = 0.25
## Giây phải giữ nút "Bỏ qua"
@export var skip_hold_time: float = 1.0
@export var skin: UiSkin = preload("res://resources/ui/skins/ink_night.tres")
@export_group("Âm thanh")
@export var sound_open: AudioStream = preload("res://assets/audio/sfx/system/ui_overlay/ui_inventory_open.ogg")
@export var sound_hover: AudioStream = preload("res://assets/audio/sfx/system/ui_core/ui_hover.ogg")
@export var sound_confirm: AudioStream = preload("res://assets/audio/sfx/system/ui_core/ui_click_confirm.ogg")
@export var sound_hold_start: AudioStream = preload("res://assets/audio/sfx/system/ui_settings/ui_choose_option.ogg")

var _paused_by_me: bool = false
var _skip_held: float = -1.0
var _sfx: AudioStreamPlayer
var _suppress_focus_sfx: bool = false

@onready var _root: Control = $Root
@onready var _learn: Button = %LearnButton
@onready var _skip: Button = %SkipButton
@onready var _skip_progress: InkStroke = %SkipProgress
@onready var _panel: Control = %Panel
@onready var _rule: InkStroke = %Rule


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	set_process(false)
	_sfx = AudioStreamPlayer.new()
	_sfx.name = "UiSfx"
	_sfx.bus = &"SFX"
	_sfx.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_sfx)
	_learn.pressed.connect(_on_learn)
	_learn.mouse_entered.connect(_on_button_hover)
	_learn.focus_entered.connect(_on_button_hover)
	_skip.button_down.connect(_on_skip_down)
	_skip.button_up.connect(_on_skip_up)
	_skip.mouse_entered.connect(_on_button_hover)
	_skip.focus_entered.connect(_on_button_hover)
	_skip_progress.head = 0.0
	_root.theme = skin.panel_theme(true)
	(%Title as Label).add_theme_color_override(&"font_color", skin.light)
	(%Body as Label).add_theme_color_override(&"font_color", skin.light)
	_panel.resized.connect(func() -> void: _panel.pivot_offset = _panel.size * 0.5)
	if GameState.has_flag(STARTED_FLAG):
		return
	var zone := get_parent() as ZoneRoot
	if zone == null:
		return
	if zone.is_combat_ready():
		set_process(true)
	else:
		zone.combat_ready.connect(set_process.bind(true), CONNECT_ONE_SHOT)


func _exit_tree() -> void:
	# Rời khu khi màn còn mở (vd. hồi sinh / đổi khu từ chỗ khác): không để game kẹt ở trạng thái dừng
	if _paused_by_me:
		get_tree().paused = false
		_paused_by_me = false


func get_learn_button() -> Button:
	return _learn


func get_skip_button() -> Button:
	return _skip


func _process(delta: float) -> void:
	if _skip_held >= 0.0:
		_skip_held += delta
		_skip_progress.head = clampf(_skip_held / maxf(skip_hold_time, 0.001), 0.0, 1.0)
		if _skip_held >= skip_hold_time:
			_skip_held = -1.0
			set_process(false)
			_on_skip()
		return
	# Chờ màn chuyển khu sáng hẳn rồi mới hỏi, tránh dừng game giữa lúc SceneManager đang chuyển
	if SceneManager.is_busy():
		return
	set_process(false)
	_open()


func _open() -> void:
	if not get_tree().paused:
		get_tree().paused = true
		_paused_by_me = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_root.modulate.a = 0.0
	show()
	_suppress_focus_sfx = true
	_learn.grab_focus()
	_suppress_focus_sfx = false
	_play_sfx(sound_open)
	_panel.scale = Vector2(1.0, skin.press_scale.y)
	_rule.head = 0.0
	var tween := create_tween().set_parallel()
	tween.tween_property(_root, ^"modulate:a", 1.0, fade_duration)
	# Giấy bung dọc như mở cuộn giấy, nét bút kẻ sau khi giấy đã mở phần lớn
	tween.tween_property(_panel, ^"scale:y", 1.0, fade_duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_rule, ^"head", 1.0, skin.swipe_time * skin.stroke_time_ratio).set_delay(fade_duration * 0.5) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _close() -> void:
	hide()
	if _paused_by_me:
		get_tree().paused = false
		_paused_by_me = false


func _on_learn() -> void:
	_play_sfx(sound_confirm)
	GameState.set_flag(STARTED_FLAG)
	_close()
	chose_learn.emit()


func _on_skip_down() -> void:
	_play_sfx(sound_hold_start)
	_skip_held = 0.0
	set_process(true)


func _on_skip_up() -> void:
	_skip_held = -1.0
	_skip_progress.head = 0.0
	set_process(false)


func _on_skip() -> void:
	_play_sfx(sound_confirm)
	_close()
	TutorialExit.finish(true)


func _on_button_hover() -> void:
	if visible and not _suppress_focus_sfx:
		_play_sfx(sound_hover)


func _play_sfx(stream: AudioStream) -> void:
	if _sfx == null or stream == null:
		return
	_sfx.stream = stream
	_sfx.play()
