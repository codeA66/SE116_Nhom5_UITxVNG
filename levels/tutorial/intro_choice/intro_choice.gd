class_name IntroChoice
extends CanvasLayer
## Màn chọn đầu khu tutorial: "Học cách chơi" (mặc định) hoặc "Bỏ qua" (tặng kiếm + cung rồi sang Hub).
## Hai nút lớn bấm được bằng chuột, chạm, bàn phím. Chỉ hiện lần đầu vào khu (chưa có cờ STARTED_FLAG).
## Đặt làm con trực tiếp của ZoneRoot.

signal chose_learn

## Cờ thường (không ghi file): đã chọn học thì vào lại khu trong cùng lần chơi không hỏi nữa
const STARTED_FLAG: StringName = &"tutorial.started"

@export var fade_duration: float = 0.25

var _paused_by_me: bool = false

@onready var _root: Control = $Root
@onready var _learn: Button = %LearnButton
@onready var _skip: Button = %SkipButton


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	set_process(false)
	_learn.pressed.connect(_on_learn)
	_skip.pressed.connect(_on_skip)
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


func _process(_delta: float) -> void:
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
	_learn.grab_focus()
	create_tween().tween_property(_root, ^"modulate:a", 1.0, fade_duration)


func _close() -> void:
	hide()
	if _paused_by_me:
		get_tree().paused = false
		_paused_by_me = false


func _on_learn() -> void:
	GameState.set_flag(STARTED_FLAG)
	_close()
	chose_learn.emit()


func _on_skip() -> void:
	_close()
	TutorialExit.finish(true)
