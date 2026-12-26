class_name CoopOnline
extends Node
## Tạo phòng / nhập mã, chờ mọi người sẵn sàng, rồi chơi với một cáo do máy này lái, các cáo khác do máy của bạn lái.
## Chế độ mới = kế thừa lớp này, khai báo stage_scenes và ghi đè các hàm ở cuối phần public.

## OPEN: chủ phòng báo mở màn nào, kiểu mở nào. NEXT: người vào phòng xin sang màn kế.
## BUSY: đang dở ván, người mới vào chờ ván sau
enum RoomOp { OPEN, NEXT, BUSY }

@export_file("*.tscn") var stage_scenes: Array[String] = []
@export_file("*.tscn") var menu_scene: String = "res://ui/menus/main/main_menu.tscn"
@export var session: NetSession
@export var broadcaster: FoxBroadcaster
## Cáo thứ ba trở đi dùng bản sao của node này
@export var driver: RemoteFoxDriver
## Nhiều hơn 2 thì một người thoát, những người còn lại vẫn chơi tiếp
@export_range(2, 4) var max_players: int = 2
## Có nút chơi một mình: màn phải chơi được với một con cáo
@export var allows_solo: bool = false
@export var fade_time: float = 0.35

## Lý do rời phòng, giữ qua lần nạp lại scene
static var _last_reason: String = ""

## Lần mở màn thứ mấy: gói của lần trước còn trên đường thì bỏ
var epoch: int = 0

var _stage: CoopStage
var _stage_index: int = 0
var _my_input: MainFoxInput
var _is_playing: bool = false
## Tăng mỗi lần mở màn: lần mở trước còn đang nạp dở thì thôi
var _opening: int = 0
## Lệnh mở màn gần nhất của chủ phòng, gửi lại cho người vào sau
var _open_packet: PackedByteArray = []
## Lần mở màn đang nạp hoặc đang chơi, -1 = chưa có
var _opened_epoch: int = -1
var _drivers: Array[RemoteFoxDriver] = []
var _scenes: Dictionary[int, PackedScene] = {}
var _requested: Array[int] = []

@onready var _lobby: Control = %Lobby
@onready var _choose: Control = %Choose
@onready var _waiting: Control = %Waiting
@onready var _create: Button = %Create
@onready var _join: Button = %Join
@onready var _code: LineEdit = %Code
@onready var _solo: Button = %Solo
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
	_drivers.append(driver)
	for i in range(2, max_players):
		_drivers.append(driver.duplicate() as RemoteFoxDriver)
		add_child(_drivers[-1])
	# Màn chơi nặng vài giây: nạp ngầm trong lúc tạo phòng, nhập mã
	_preload_stage(_get_first_stage())
	for button: Button in [_create, _join, _solo, _back, _copy, _cancel, _resume, _leave, _leave_early]:
		button.pressed.connect(_click.play)
	_create.pressed.connect(_on_create)
	_join.pressed.connect(_on_join)
	_solo.visible = allows_solo
	_solo.pressed.connect(play_solo)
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
	session.joined.connect(_on_joined)
	session.peer_joined.connect(_on_peer_joined)
	session.listen(NetSession.Kind.ROOM, _on_room_packet)
	session.peer_left.connect(_on_peer_left)
	session.failed.connect(_on_session_failed)
	_ready_room.started.connect(_on_everyone_ready)
	_ready_room.switch_pressed.connect(_on_switch_pressed)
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
	if _stage:
		_show_leave_panel(not _leave_panel.visible)
	elif _waiting.visible:
		_on_cancel()
	else:
		_go_to_menu()


func get_stage() -> CoopStage:
	return _stage


## Vào chơi ngay một mình, không tạo phòng trên máy chủ
func play_solo() -> void:
	_show_opening("Đang mở màn...")
	session.start_solo()
	_host_open(_get_first_stage(), _get_first_option())


# ---------- Lớp con ghi đè ----------

## Màn mở đầu tiên khi có người thứ hai
func _get_first_stage() -> int:
	return 0


func _get_first_option() -> int:
	return 0


func _get_place_text() -> String:
	return _stage.get_place_text()


## Chữ trên nút phụ của chủ phòng trong phòng chờ, trống = không có nút này
func _get_switch_text() -> String:
	return ""


func _on_switch_pressed() -> void:
	pass


## Mở kiểu này thì vào chơi ngay, không bắt bấm Sẵn sàng lại
func _skips_ready(_option: int) -> bool:
	return false


## Màn vừa vào cây: nối các phần đồng bộ riêng của chế độ
func _attach_stage(_option: int) -> void:
	pass


## Màn sắp đóng
func _detach_stage() -> void:
	pass


## Có món đồ biết chở cáo thì vị trí cáo gửi đi tính theo món đó
func _get_piece_sync() -> PieceSync:
	return null


## Chủ phòng: một trong hai người bấm nút ở bảng tổng kết
func _open_next() -> void:
	_host_open(_stage_index, 0)


# ---------- Nội bộ ----------

func _on_create() -> void:
	_set_busy("Đang tạo phòng...")
	session.create_room(max_players)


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
	_forget_room()
	_show_lobby("")


func _on_joined() -> void:
	_show_opening("Đang mở màn...")


## Chủ phòng quyết định mở màn nào; người khác chỉ thấy có thêm bạn
func _on_peer_joined(_slot: int) -> void:
	_refresh_players()
	if not session.is_host():
		return
	if _open_packet.is_empty():
		_show_opening("Đang mở màn...")
		_host_open(_get_first_stage(), _get_first_option())
	elif _is_playing:
		session.send(PackedByteArray([NetSession.Kind.ROOM, RoomOp.BUSY]))
	else:
		session.send(_open_packet)


func _show_opening(message: String) -> void:
	_waiting.visible = false
	_choose.visible = false
	_status.text = tr(message)


## Người vào, người rời lúc còn ở phòng chờ: cáo hiện ra và biến mất theo
func _refresh_players() -> void:
	if _stage == null or _is_playing:
		return
	for i in _stage.foxes.size():
		_stage.set_fox_present(i, i in session.slots)
	_ready_room.refresh_seats()


func _on_room_packet(packet: PackedByteArray) -> void:
	if packet.size() < 2:
		return
	if packet[1] == RoomOp.OPEN and session.sender == NetSession.HOST_SLOT and packet.size() >= 5:
		# Lệnh gửi lại cho người vào sau thì người cũ cũng nhận được
		if packet[4] != _opened_epoch:
			_open_stage(packet[2], packet[3], packet[4])
	elif packet[1] == RoomOp.BUSY and _opened_epoch < 0:
		_show_opening("Đang đánh dở, chờ ván sau...")
		# Chờ có thể lâu: cho thấy nút Huỷ
		_room_code.text = session.code
		_waiting.visible = true
	elif packet[1] == RoomOp.NEXT and session.is_host() and _stage and _stage.is_finished():
		_open_next()


## option: màn tự hiểu (từ phòng nào, có phải chơi lại không...)
func _host_open(index: int, option: int) -> void:
	var next_epoch := (epoch + 1) & 0xff
	_open_packet = PackedByteArray([NetSession.Kind.ROOM, RoomOp.OPEN, index, option, next_epoch])
	session.send(_open_packet)
	session.set_locked(false)
	_open_stage(index, option, next_epoch)


## Nút ở bảng tổng kết: ai bấm trước cũng được, chủ phòng ra lệnh
func _on_next_pressed() -> void:
	if session.is_host():
		_open_next()
	else:
		session.send(PackedByteArray([NetSession.Kind.ROOM, RoomOp.NEXT]))


func _open_stage(index: int, option: int, new_epoch: int) -> void:
	index = clampi(index, 0, stage_scenes.size() - 1)
	_opened_epoch = new_epoch
	_opening += 1
	var ticket := _opening
	_is_playing = false
	_ready_room.close()
	_leave_panel.visible = false
	_preload_stage(index)
	if _stage:
		var tween := create_tween()
		tween.tween_property(_fade, ^"color:a", 1.0, fade_time)
		await tween.finished
	while index not in _scenes and _is_loading(index):
		await get_tree().process_frame
	# Trong lúc chờ có thể đã rời phòng, hoặc chủ phòng đổi ý sang màn khác
	if ticket != _opening or not is_inside_tree():
		return
	_drop_stage()
	epoch = new_epoch
	_stage_index = index
	_start(_take_scene(index), option)
	_ready_room.open(_stage, session, epoch, _get_place_text(), _get_switch_text())
	if _skips_ready(option):
		_ready_room.accept()
	create_tween().tween_property(_fade, ^"color:a", 0.0, fade_time)


func _start(scene: PackedScene, option: int) -> void:
	_lobby.visible = false
	_ping.visible = not session.is_solo()
	_ping_refresh.start()
	_stage = scene.instantiate() as CoopStage
	_stage.decides_progress = session.is_host()
	_stage.finished.connect(_on_stage_finished)
	# Ngồi chỗ nào thì lái con cáo thứ đó của màn
	for i in _stage.foxes.size():
		_give_input(_stage.foxes[i], i == session.slot)
	add_child(_stage)
	for i in _stage.foxes.size():
		_stage.set_fox_present(i, i in session.slots)
	_attach_stage(option)
	broadcaster.epoch = epoch
	_assign_foxes(false)


## Ai đang giữ nguồn điều khiển của máy này thì máy này lái con đó, các con còn lại theo gói của máy khác
func _assign_foxes(keeps_place: bool) -> void:
	var mine := _get_my_index()
	broadcaster.setup(_stage.foxes[mine], mine, session, _get_piece_sync())
	for i in _stage.foxes.size():
		var fox := _stage.foxes[i]
		fox.is_local = i == mine
		(fox.input as MainFoxInput).fox = fox
		if i != mine:
			_drive_remote(i, keeps_place)


## Các node lái chia nhau những con cáo còn lại theo thứ tự
func _drive_remote(index: int, keeps_place: bool) -> void:
	var each := _drivers[index if index < _get_my_index() else index - 1]
	each.setup(_stage.foxes[index], index, session, _get_piece_sync())
	each.restart(broadcaster.epoch, keeps_place)


func _get_my_index() -> int:
	return _stage.foxes.find_custom(func(fox: TwoFox) -> bool: return fox.input == _my_input)


func _drop_stage() -> void:
	if _stage == null:
		return
	broadcaster.release()
	for each: RemoteFoxDriver in _drivers:
		each.release()
	_detach_stage()
	remove_child(_stage)
	_stage.queue_free()
	_stage = null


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
	if session.is_host():
		session.set_locked(true)


## Xong trận thì người mới lại vào được, chờ ván sau
func _on_stage_finished() -> void:
	if session.is_host():
		session.set_locked(false)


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


func _preload_stage(index: int) -> void:
	if index in _scenes or index in _requested:
		return
	_requested.append(index)
	ResourceLoader.load_threaded_request(stage_scenes[index], "PackedScene")


func _is_loading(index: int) -> bool:
	return ResourceLoader.load_threaded_get_status(stage_scenes[index]) == ResourceLoader.THREAD_LOAD_IN_PROGRESS


func _take_scene(index: int) -> PackedScene:
	if index not in _scenes:
		_requested.erase(index)
		_scenes[index] = ResourceLoader.load_threaded_get(stage_scenes[index]) as PackedScene
	return _scenes[index]


func _drop_preloads() -> void:
	for index: int in _requested:
		ResourceLoader.load_threaded_get(stage_scenes[index])
	_requested.clear()


func _on_peer_left(slot: int) -> void:
	if max_players <= 2:
		_on_session_failed("Người kia đã rời phòng")
	elif slot == NetSession.HOST_SLOT:
		_on_session_failed(NetSession.CLOSE_REASONS[4001])
	elif _stage:
		# Người khác có thể vào lại đúng chỗ này: quên đường đi của người cũ
		_drive_remote(slot, false)
		if _is_playing:
			_stage.set_fox_present(slot, false)
		else:
			_refresh_players()


func _on_session_failed(reason: String) -> void:
	_stop(reason)


func _stop(reason: String) -> void:
	if _stage:
		# Các node đồng bộ còn giữ con cáo vừa mất: nạp lại cả màn hình cho sạch rồi mới báo lý do
		_last_reason = reason
		get_tree().reload_current_scene.call_deferred()
		return
	_forget_room()
	_show_lobby(reason)


func _forget_room() -> void:
	_opening += 1
	_opened_epoch = -1
	_open_packet.clear()
	session.leave()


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
