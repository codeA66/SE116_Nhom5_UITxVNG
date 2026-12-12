class_name JustInTimeHints
extends Node
## Gợi ý đúng lúc trong khu tutorial: giải thích máu khi bị đánh lần đầu, năng lượng khi bắn mà hết năng lượng,
## nhắc lướt né khi quái sắp đánh. Đứng yên lâu lúc đang có bài chờ thao tác thì nhắc lại bài đó.
## Đặt làm con của TutorialCourse (cha là ZoneRoot).

const TUT_DODGE: TutorialData = preload("res://resources/tutorials/data/tut_dodge.tres")
const TUT_HEALTH: TutorialData = preload("res://resources/tutorials/data/tut_health.tres")
const TUT_ENERGY: TutorialData = preload("res://resources/tutorials/data/tut_energy.tres")

## Đứng yên quá chừng này giây khi bài đang chờ thao tác thì nhắc lại
@export var idle_nudge_time: float = 5.0
## Bài mở khi người chơi chọn "Học cách chơi" (nối IntroChoice.chose_learn -> show_intro)
@export var intro_tutorial: TutorialData

var _player: Player
var _popup: TutorialPopup
var _idle_timer: Timer


func _ready() -> void:
	_idle_timer = Timer.new()
	_idle_timer.one_shot = true
	_idle_timer.timeout.connect(_on_idle_timeout)
	add_child(_idle_timer)
	var zone := get_parent().get_parent() as ZoneRoot
	if zone:
		zone.player_spawned.connect(_on_player_spawned)


func show_intro() -> void:
	if intro_tutorial:
		GameState.unlock_tutorial(intro_tutorial)


func show_dodge_hint() -> void:
	if not GameState.unlock_tutorial(TUT_DODGE) and _popup:
		_popup.show_tutorial(TUT_DODGE)


func _on_player_spawned(player: Player) -> void:
	_player = player
	_popup = player.get_node_or_null(^"HUD/TutorialPopup") as TutorialPopup
	player.health.damaged.connect(_on_damaged)
	player.energy.insufficient.connect(_on_energy_insufficient)
	player.state_machine.state_changed.connect(_on_state_changed)
	if _popup:
		_popup.popup_opened.connect(func(_t: TutorialData) -> void: _restart_idle())


func _on_damaged(_amount: int) -> void:
	GameState.unlock_tutorial(TUT_HEALTH)


func _on_energy_insufficient(_cost: int) -> void:
	GameState.unlock_tutorial(TUT_ENERGY)


func _on_state_changed(_from: StringName, _to: StringName) -> void:
	_restart_idle()


func _restart_idle() -> void:
	# Đếm lại từ đầu mỗi lần đổi state; chỉ đếm khi đang đứng yên
	if _player and _player.state_machine.current_state.name == PlayerState.IDLE:
		_idle_timer.start(idle_nudge_time)
	else:
		_idle_timer.stop()


func _on_idle_timeout() -> void:
	if _popup == null:
		return
	var current := _popup.get_current()
	if current != null and current.wait_for_action:
		_popup.nudge()
		_idle_timer.start(idle_nudge_time)
