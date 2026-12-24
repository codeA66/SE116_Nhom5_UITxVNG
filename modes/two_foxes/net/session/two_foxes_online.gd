class_name TwoFoxesOnline
extends Node
## Tạo phòng / nhập mã, chờ hai người sẵn sàng, rồi chơi với một cáo do máy này lái, một cáo do máy kia lái.

## OPEN: chủ phòng báo mở màn nào, từ phòng nào. NEXT: người vào phòng xin sang màn kế
enum RoomOp { OPEN, NEXT }

@export_file("*.tscn") var course_scenes: Array[String] = [
	"res://modes/two_foxes/arena/course/two_foxes_course.tscn",
	"res://modes/two_foxes/arena/part_2/two_foxes_course_2.tscn",
]
@export_file("*.tscn") var menu_scene: String = "res://ui/menus/main/main_menu.tscn"
@export var session: NetSession
@export var broadcaster: FoxBroadcaster
@export var driver: RemoteFoxDriver
@export var course_sync: CourseSync
@export var piece_sync: PieceSync
@export var fade_time: float = 0.35

## Lý do rời phòng, giữ qua lần nạp lại scene
static var _last_reason: String = ""
## Màn và phòng đang chơi dở, còn nhớ tới khi tắt game: rớt mạng thì tạo phòng lại là chơi tiếp
static var _resume_course: int = 0
static var _resume_section: int = 0

var _course: TwoFoxesCourse
var _my_input: MainFoxInput
var _is_playing: bool = false
## Tăng mỗi lần mở màn: lần mở trước còn đang nạp dở thì thôi
var _opening: int = 0
var _scenes: Dictionary[int, PackedScene] = {}
var _requested: Array[int] = []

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
	_preload_course(_resume_course)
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
	session.started.connect(_on_session_started)
	session.listen(NetSession.Kind.ROOM, _on_room_packet)
	session.peer_left.connect(_on_peer_left)
	session.failed.connect(_on_session_failed)
	_ready_room.started.connect(_on_everyone_ready)
	_ready_room.course_picked.connect(_host_open.bind(0))
	course_sync.restarted.connect(_on_restarted)
	_show_lobby(_last_reason)
	_last_reason = ""
	create_tween().tween_property(_fade, ^"color:a", 0.0, fade_time)


func _exit_tree() -> void:
	# Tắt game lúc còn đang nạp ngầm thì engine văng: chờ nạp nốt rồi mới thoát
	_drop_preloads()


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
	_opening += 1
	session.leave()
	_show_lobby("")


## Đủ hai người: chủ phòng quyết định mở màn nào, người vào phòng chờ lệnh
func _on_session_started() -> void:
	_waiting.visible = false
	_choose.visible = false
	_status.text = tr("Đang mở màn...")
	if session.is_host():
		_host_open(_resume_course, _resume_section)


func _on_room_packet(packet: PackedByteArray) -> void:
	if packet.size() < 2:
		return
	if packet[1] == RoomOp.OPEN and not session.is_host() and packet.size() >= 5:
		_open_course(packet[2], packet[3], packet[4])
	elif packet[1] == RoomOp.NEXT and session.is_host() and _course and _course.is_finished():
		_open_next()


func _host_open(index: int, section: int) -> void:
	var epoch := (course_sync.epoch + 1) & 0xff
	session.send(PackedByteArray([NetSession.Kind.ROOM, RoomOp.OPEN, index, section, epoch]))
	_open_course(index, section, epoch)


## Nút ở bảng tổng kết: ai bấm trước cũng được, chủ phòng ra lệnh
func _on_next_pressed() -> void:
	if session.is_host():
		_open_next()
	else:
		session.send(PackedByteArray([NetSession.Kind.ROOM, RoomOp.NEXT]))


func _open_next() -> void:
	# Lúc về đích đã ghi sẵn màn kế
	_host_open(_resume_course, 0)


func _open_course(index: int, section: int, epoch: int) -> void:
	index = clampi(index, 0, course_scenes.size() - 1)
	_opening += 1
	var ticket := _opening
	_is_playing = false
	_ready_room.close()
	_leave_panel.visible = false
	_preload_course(index)
	if _course:
		var tween := create_tween()
		tween.tween_property(_fade, ^"color:a", 1.0, fade_time)
		await tween.finished
	while index not in _scenes and _is_loading(index):
		await get_tree().process_frame
	# Trong lúc chờ có thể đã rời phòng, hoặc chủ phòng đổi ý sang màn khác
	if ticket != _opening or not is_inside_tree():
		return
	_drop_course()
	course_sync.epoch = epoch
	_resume_course = index
	_resume_section = section
	_start(_take_scene(index), section)
	_ready_room.open(_course, session, _get_my_index(), epoch, index, course_scenes.size())
	create_tween().tween_property(_fade, ^"color:a", 0.0, fade_time)


func _start(scene: PackedScene, section: int) -> void:
	_lobby.visible = false
	_ping.visible = true
	_ping_refresh.start()
	_course = scene.instantiate() as TwoFoxesCourse
	_course.decides_progress = session.is_host()
	# Chủ phòng là cáo đầu tiên của màn, người vào phòng là cáo thứ hai
	var mine := 0 if session.is_host() else 1
	for i in _course.foxes.size():
		_give_input(_course.foxes[i], i == mine)
	add_child(_course)
	if section > 0:
		_course.go_to_section(section)
	piece_sync.epoch = course_sync.epoch
	piece_sync.setup(_course, session)
	broadcaster.epoch = course_sync.epoch
	_assign_foxes(false)
	course_sync.setup(_course, session)
	_course.section_changed.connect(_on_section_changed)
	_course.controls_swapped.connect(_assign_foxes.bind(true))
	_course.finished.connect(_on_course_finished)
	# Góc phím của người kia chỉ gây rối: họ ngồi ở máy khác
	(_course.hud.get_node(^"%KeysB" if mine == 0 else ^"%KeysA") as CanvasItem).visible = false


## Ai đang giữ nguồn điều khiển của máy này thì máy này lái con đó, con còn lại theo gói của máy kia
func _assign_foxes(keeps_place: bool) -> void:
	var mine := _get_my_index()
	for i in _course.foxes.size():
		var fox := _course.foxes[i]
		fox.is_local = i == mine
		(fox.input as MainFoxInput).fox = fox
	broadcaster.setup(_course.foxes[mine], session, piece_sync)
	driver.setup(_course.foxes[1 - mine], session, piece_sync)
	driver.restart(broadcaster.epoch, keeps_place)


func _get_my_index() -> int:
	return 0 if _course.foxes[0].input == _my_input else 1


func _drop_course() -> void:
	if _course == null:
		return
	broadcaster.release()
	driver.release()
	course_sync.release()
	piece_sync.release()
	remove_child(_course)
	_course.queue_free()
	_course = null


## Thay trước khi màn vào cây: HUD ghi nhớ nguồn điều khiển ngay lúc mở màn
func _give_input(fox: TwoFox, is_mine: bool) -> void:
	var input := MainFoxInput.new()
	input.name = "OnlineInput"
	input.fox = fox
	fox.is_local = is_mine
	input.listens = false
	if is_mine:
		_my_input = input
	fox.input.queue_free()
	fox.add_child(input)
	fox.input = input


## Không dừng game: người kia vẫn đang chơi. Chỉ thôi nghe phím để bấm nút không ra đòn
func _show_leave_panel(open: bool) -> void:
	_leave_panel.visible = open
	_ready_room.visible = not open and _ready_room.is_processing()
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
	while _requested.any(_is_loading):
		await get_tree().process_frame
	get_tree().change_scene_to_file(menu_scene)


func _preload_course(index: int) -> void:
	if index in _scenes or index in _requested:
		return
	_requested.append(index)
	ResourceLoader.load_threaded_request(course_scenes[index], "PackedScene")


func _is_loading(index: int) -> bool:
	return ResourceLoader.load_threaded_get_status(course_scenes[index]) == ResourceLoader.THREAD_LOAD_IN_PROGRESS


func _take_scene(index: int) -> PackedScene:
	if index not in _scenes:
		_requested.erase(index)
		_scenes[index] = ResourceLoader.load_threaded_get(course_scenes[index]) as PackedScene
	return _scenes[index]


func _drop_preloads() -> void:
	for index: int in _requested:
		ResourceLoader.load_threaded_get(course_scenes[index])
	_requested.clear()


func _on_section_changed(section: CourseSection) -> void:
	_resume_section = _course.sections.find(section)


## Xong màn thì lần tạo phòng sau mở màn kế
func _on_course_finished() -> void:
	var next := (_resume_course + 1) % course_scenes.size()
	_course.hud.set_again(tr("Sang Màn %d") % (next + 1), _on_next_pressed)
	_resume_course = next
	_resume_section = 0
	_preload_course(next)


func _on_peer_left() -> void:
	_on_session_failed("Người kia đã rời phòng")


func _on_session_failed(reason: String) -> void:
	_stop(reason)


func _on_restarted(epoch: int) -> void:
	broadcaster.epoch = epoch
	driver.restart(epoch)
	piece_sync.restart(epoch)


func _stop(reason: String) -> void:
	if _course:
		# Các node đồng bộ còn giữ con cáo vừa mất: nạp lại cả màn hình cho sạch rồi mới báo lý do
		_last_reason = reason
		get_tree().reload_current_scene.call_deferred()
		return
	_opening += 1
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
