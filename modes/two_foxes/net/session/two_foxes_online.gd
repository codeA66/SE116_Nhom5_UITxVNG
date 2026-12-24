class_name TwoFoxesOnline
extends Node
## Tạo phòng / nhập mã, chờ hai người sẵn sàng, rồi chơi với một cáo do máy này lái, một cáo do máy kia lái.

const DONE_REASON := "Xong phòng 1! Các phòng sau đang làm"

@export_file("*.tscn") var course_scene: String = "res://modes/two_foxes/arena/course/two_foxes_course.tscn"
@export_file("*.tscn") var menu_scene: String = "res://ui/menus/main/main_menu.tscn"
@export var session: NetSession
@export var broadcaster: FoxBroadcaster
@export var driver: RemoteFoxDriver
@export var course_sync: CourseSync
## Số phòng đầu đã chạy đúng ở cả hai máy; bước sang phòng kế là hết bản chơi thử
@export var playable_sections: int = 1
## Từ lúc xong phòng cuối tới lúc về màn tạo phòng
@export var finish_delay: float = 2.0
@export var fade_time: float = 0.35

## Lý do rời phòng, giữ qua lần nạp lại scene
static var _last_reason: String = ""

var _course: TwoFoxesCourse
var _my_input: MainFoxInput
var _is_playing: bool = false
var _is_done: bool = false

@onready var _lobby: Control = %Lobby
@onready var _choose: Control = %Choose
@onready var _waiting: Control = %Waiting
@onready var _create: Button = %Create
@onready var _join: Button = %Join
@onready var _code: LineEdit = %Code
@onready var _back: Button = %Back
@onready var _room_code: Label = %RoomCode
@onready var _copy: Button = %Copy
@onready var _cancel: Button = %Cancel
@onready var _status: Label = %Status
@onready var _ready_room: ReadyRoom = %ReadyRoom
@onready var _leave_panel: Control = %LeavePanel
@onready var _resume: Button = %Resume
@onready var _leave: Button = %Leave
@onready var _leave_early: Button = %LeaveEarly
@onready var _ping: Label = %Ping
@onready var _ping_refresh: Timer = %PingRefresh
@onready var _fade: ColorRect = %Fade
@onready var _click: AudioStreamPlayer = %Click


func _ready() -> void:
	# Màn chơi nặng vài giây: nạp ngầm trong lúc tạo phòng, nhập mã
	ResourceLoader.load_threaded_request(course_scene, "PackedScene")
	for button: Button in [_create, _join, _back, _copy, _cancel, _resume, _leave, _leave_early]:
		button.pressed.connect(_click.play)
	_create.pressed.connect(_on_create)
	_join.pressed.connect(_on_join)
	_code.text_submitted.connect(_on_join.unbind(1))
	_code.text_changed.connect(_on_code_changed)
	_back.pressed.connect(_go_to_menu)
	_copy.pressed.connect(_on_copy)
	_cancel.pressed.connect(_on_cancel)
	_resume.pressed.connect(_show_leave_panel.bind(false))
	_leave.pressed.connect(_go_to_menu)
	_leave_early.pressed.connect(_go_to_menu)
	_ping_refresh.timeout.connect(_refresh_ping)
	session.room_ready.connect(_on_room_ready)
	session.started.connect(_start)
	session.peer_left.connect(_on_peer_left)
	session.failed.connect(_on_session_failed)
	_ready_room.started.connect(_on_everyone_ready)
	course_sync.restarted.connect(_on_restarted)
	_show_lobby(_last_reason)
	_last_reason = ""
	create_tween().tween_property(_fade, ^"color:a", 0.0, fade_time)


func _exit_tree() -> void:
	# Tắt game lúc còn đang nạp ngầm thì engine văng: chờ nạp nốt rồi mới thoát
	_drop_preload()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	if _course:
		_show_leave_panel(not _leave_panel.visible)
	elif _waiting.visible:
		_on_cancel()
	else:
		_go_to_menu()


func _on_create() -> void:
	_set_busy("Đang tạo phòng...")
	session.create_room()


func _on_join() -> void:
	if _code.text.length() != NetSession.CODE_LENGTH:
		_status.text = tr("Mã phòng có %d chữ cái") % NetSession.CODE_LENGTH
		_code.grab_focus()
		return
	_set_busy("Đang vào phòng...")
	session.join_room(_code.text)


func _on_code_changed(text: String) -> void:
	var caret := _code.caret_column
	_code.text = text.to_upper()
	_code.caret_column = caret


func _on_room_ready(code: String) -> void:
	_choose.visible = false
	_waiting.visible = true
	_room_code.text = code
	_copy.grab_focus()
	_status.text = tr("Đang chờ người kia vào...")


func _on_copy() -> void:
	DisplayServer.clipboard_set(session.code)
	_status.text = tr("Đã chép mã, đang chờ người kia vào...")


func _on_cancel() -> void:
	session.leave()
	_show_lobby("")


func _start() -> void:
	_lobby.visible = false
	_ping.visible = true
	_ping_refresh.start()
	_course = (ResourceLoader.load_threaded_get(course_scene) as PackedScene).instantiate() as TwoFoxesCourse
	_course.decides_progress = session.is_host()
	# Chủ phòng là cáo đầu tiên của màn, người vào phòng là cáo thứ hai
	var mine := 0 if session.is_host() else 1
	for i in _course.foxes.size():
		_give_input(_course.foxes[i], i == mine)
	add_child(_course)
	broadcaster.epoch = 0
	broadcaster.setup(_course.foxes[mine], session)
	driver.restart(0)
	driver.setup(_course.foxes[1 - mine], session)
	course_sync.setup(_course, session)
	_course.section_changed.connect(_on_section_changed)
	# Góc phím của người kia chỉ gây rối: họ ngồi ở máy khác
	(_course.hud.get_node(^"%KeysB" if mine == 0 else ^"%KeysA") as CanvasItem).visible = false
	_ready_room.open(_course, session, mine)


## Thay trước khi màn vào cây: HUD ghi nhớ nguồn điều khiển ngay lúc mở màn
func _give_input(fox: TwoFox, is_mine: bool) -> void:
	var input := MainFoxInput.new()
	input.name = "OnlineInput"
	input.fox = fox
	input.listens = false
	if is_mine:
		_my_input = input
	fox.input.queue_free()
	fox.add_child(input)
	fox.input = input


## Không dừng game: người kia vẫn đang chơi. Chỉ thôi nghe phím để bấm nút không ra đòn
func _show_leave_panel(open: bool) -> void:
	_leave_panel.visible = open
	_ready_room.visible = not open and not _is_playing
	_update_listening()
	if open:
		_resume.grab_focus()


func _on_everyone_ready() -> void:
	_is_playing = true
	_update_listening()


func _update_listening() -> void:
	_my_input.listens = _is_playing and not _leave_panel.visible


func _go_to_menu() -> void:
	session.leave()
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	set_process_unhandled_input(false)
	var tween := create_tween()
	tween.tween_property(_fade, ^"color:a", 1.0, fade_time)
	await tween.finished
	# Chờ nạp ngầm xong trong lúc màn đen, không để máy đứng hình
	while ResourceLoader.load_threaded_get_status(course_scene) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
	get_tree().change_scene_to_file(menu_scene)


func _drop_preload() -> void:
	if ResourceLoader.load_threaded_get_status(course_scene) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		ResourceLoader.load_threaded_get(course_scene)


func _on_section_changed(section: CourseSection) -> void:
	if _is_done or _course.sections.find(section) < playable_sections:
		return
	_is_done = true
	get_tree().create_timer(finish_delay).timeout.connect(_stop.bind(DONE_REASON))


## Máy kia hết giờ chờ trước mình một chút thì vẫn là chơi xong, không phải bỏ về
func _on_peer_left() -> void:
	_on_session_failed("Người kia đã rời phòng")


func _on_session_failed(reason: String) -> void:
	_stop(DONE_REASON if _is_done else reason)


func _on_restarted(epoch: int) -> void:
	broadcaster.epoch = epoch
	driver.restart(epoch)


func _stop(reason: String) -> void:
	if _course:
		# Các node đồng bộ còn giữ con cáo vừa mất: nạp lại cả màn hình cho sạch rồi mới báo lý do
		_last_reason = reason
		get_tree().reload_current_scene.call_deferred()
		return
	session.leave()
	_show_lobby(reason)


func _show_lobby(reason: String) -> void:
	_lobby.visible = true
	_choose.visible = true
	_waiting.visible = false
	_leave_panel.visible = false
	_ping.visible = false
	_ping_refresh.stop()
	_create.disabled = false
	_join.disabled = false
	_create.grab_focus()
	_status.text = tr(reason)


func _set_busy(message: String) -> void:
	_create.disabled = true
	_join.disabled = true
	_status.text = tr(message)


func _refresh_ping() -> void:
	_ping.text = "%d ms" % roundi(session.ping_ms)
