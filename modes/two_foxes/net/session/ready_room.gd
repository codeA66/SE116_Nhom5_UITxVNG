class_name ReadyRoom
extends Control
## Phòng chờ: các cáo đứng sẵn trong màn, mỗi người bấm Sẵn sàng, mọi người đang có mặt sẵn sàng hết thì cùng bắt đầu.
## Chủ phòng ra lệnh bắt đầu để hai máy không bao giờ lệch nhau khi có người đổi ý vào phút chót.

signal started
## Nút phụ của chủ phòng (đổi màn, chép mã phòng...)
signal switch_pressed

## HELLO: vừa mở xong phòng chờ, hỏi người kia đã bấm Sẵn sàng chưa (máy kia có thể nạp màn xong trước).
## START kèm danh sách chỗ được vào trận (mỗi bit một chỗ)
enum Op { WAITING, READY, START, HELLO }

const PACKET_SIZE := 4
const MIN_PLAYERS := 2

@export var ready_color: Color = Color(0.92549, 0.901961, 0.839216)
@export var waiting_color: Color = Color(0.75, 0.73, 0.68)
@export var head_offset: Vector3 = Vector3(0.0, 2.6, 0.0)
## Nhìn gần các cáo trong lúc chờ, bắt đầu thì lùi ra như thường
@export_range(0.2, 1.0, 0.01) var wait_zoom: float = 0.55
@export var zoom_out_time: float = 0.9

var _stage: CoopStage
var _session: NetSession
var _camera: Camera3D
## Ngồi chỗ nào thì giữ con cáo thứ đó của màn. Đây là chỗ của những người đã bấm Sẵn sàng
var _ready_slots: Array[int] = []
var _play_fov: float = 0.0
## Lần mở màn thứ mấy: lời Sẵn sàng của màn trước không tính cho màn này
var _round: int = 0

@onready var _seats: Array[Control] = [%SeatA, %SeatB]
@onready var _ready_button: Button = %Ready
@onready var _unready_button: Button = %Unready
@onready var _pick_button: Button = %PickCourse
@onready var _place: Label = %Place


func _ready() -> void:
	set_process(false)
	_ready_button.pressed.connect(_choose.bind(true))
	_unready_button.pressed.connect(_choose.bind(false))
	_pick_button.pressed.connect(switch_pressed.emit)


func _process(_delta: float) -> void:
	for i in _stage.foxes.size():
		if not _seats[i].visible:
			continue
		var head := _stage.foxes[i].get_global_transform_interpolated().origin + head_offset
		_seats[i].position = _camera.unproject_position(head) - Vector2(_seats[i].size.x * 0.5, _seats[i].size.y)


## switch_text: chữ trên nút phụ của chủ phòng, trống = không có nút này
func open(stage: CoopStage, session: NetSession, new_round: int, place: String, switch_text: String) -> void:
	_stage = stage
	_session = session
	_round = new_round
	_ready_slots.clear()
	_place.text = place
	_place.visible = not place.is_empty()
	set_switch_text(switch_text)
	_pick_button.visible = session.is_host() and not switch_text.is_empty()
	_session.listen(NetSession.Kind.READY, _on_packet)
	_stage.set_running(false)
	_camera = get_viewport().get_camera_3d()
	_play_fov = _camera.fov
	_camera.fov = _play_fov * wait_zoom
	while _seats.size() < _stage.foxes.size():
		var seat := _seats[0].duplicate() as Control
		add_child(seat)
		_seats.append(seat)
	for i in _stage.foxes.size():
		var owner_label := _seats[i].get_node(^"Owner") as Label
		owner_label.text = _stage.foxes[i].display_name
		owner_label.add_theme_color_override(&"font_color", _stage.foxes[i].accent)
	refresh_seats()
	visible = true
	_show_buttons()
	_process(0.0)
	set_process(true)
	_send(Op.HELLO)


func set_switch_text(text: String) -> void:
	_pick_button.text = text
	# Nút giấy mực chỉ đọc lại chữ khi đổi ngôn ngữ hoặc đổi cỡ
	_pick_button.notification(NOTIFICATION_TRANSLATION_CHANGED)


## Có người vừa vào hoặc vừa rời
func refresh_seats() -> void:
	_ready_slots.assign(_ready_slots.filter(func(slot: int) -> bool: return slot in _session.slots))
	for i in _stage.foxes.size():
		_seats[i].visible = i in _session.slots
		_show_seat(i, i in _ready_slots)
	if is_processing():
		_start_if_all_ready()


## Bấm sẵn sàng thay người chơi: vừa bấm chơi lại thì không bắt bấm thêm lần nữa
func accept() -> void:
	_choose(true)


## Sắp đổi màn
func close() -> void:
	visible = false
	set_process(false)


func _choose(value: bool) -> void:
	_mark(_session.slot, value)
	_show_buttons()
	_send(Op.READY if value else Op.WAITING)
	_start_if_all_ready()


func _on_packet(packet: PackedByteArray) -> void:
	if packet.size() != PACKET_SIZE or packet[2] != _round or not is_processing():
		return
	if packet[1] == Op.HELLO:
		_send(Op.READY if _session.slot in _ready_slots else Op.WAITING)
		return
	if packet[1] == Op.START:
		if _session.sender == NetSession.HOST_SLOT:
			_start(packet[3])
		return
	_mark(_session.sender, packet[1] == Op.READY)
	_start_if_all_ready()


func _mark(slot: int, value: bool) -> void:
	_ready_slots.erase(slot)
	if value:
		_ready_slots.append(slot)
	_show_seat(slot, value)


func _start_if_all_ready() -> void:
	if not _session.is_host() or (_session.slots.size() < MIN_PLAYERS and not _session.is_solo()) or _ready_slots.size() < _session.slots.size():
		return
	var players := 0
	for slot: int in _session.slots:
		players |= 1 << slot
	_send(Op.START, players)
	_start(players)


func _start(players: int) -> void:
	visible = false
	set_process(false)
	for i in _stage.foxes.size():
		_stage.set_fox_present(i, i in _session.slots and players & (1 << i) != 0)
	_stage.set_running(true)
	_camera.create_tween().tween_property(_camera, ^"fov", _play_fov, zoom_out_time) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	started.emit()


func _show_seat(index: int, value: bool) -> void:
	var state := _seats[index].get_node(^"State") as Label
	state.text = "Sẵn sàng" if value else "Đang chờ..."
	state.add_theme_color_override(&"font_color", ready_color if value else waiting_color)
	(state.get_node(^"Swipe") as CanvasItem).visible = value


func _show_buttons() -> void:
	var is_ready := _session.slot in _ready_slots
	_ready_button.visible = not is_ready
	_unready_button.visible = is_ready
	(_unready_button if is_ready else _ready_button).grab_focus()


func _send(op: Op, players: int = 0) -> void:
	_session.send(PackedByteArray([NetSession.Kind.READY, op, _round, players]))
