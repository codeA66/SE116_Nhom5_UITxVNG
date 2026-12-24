class_name ReadyRoom
extends Control
## Phòng chờ: hai cáo đứng sẵn trong màn, mỗi người bấm Sẵn sàng, đủ hai người thì cùng bắt đầu.
## Chủ phòng ra lệnh bắt đầu để hai máy không bao giờ lệch nhau khi có người đổi ý vào phút chót.

signal started
## Chủ phòng chọn màn khác
signal course_picked(index: int)

## HELLO: vừa mở xong phòng chờ, hỏi người kia đã bấm Sẵn sàng chưa (máy kia có thể nạp màn xong trước)
enum Op { WAITING, READY, START, HELLO }

const PACKET_SIZE := 3

@export var ready_color: Color = Color(0.92549, 0.901961, 0.839216)
@export var waiting_color: Color = Color(0.75, 0.73, 0.68)
@export var head_offset: Vector3 = Vector3(0.0, 2.6, 0.0)
## Nhìn gần hai cáo trong lúc chờ, bắt đầu thì lùi ra như thường
@export_range(0.2, 1.0, 0.01) var wait_zoom: float = 0.55
@export var zoom_out_time: float = 0.9

var _course: TwoFoxesCourse
var _session: NetSession
var _camera: Camera3D
var _mine: int = 0
var _is_ready: Array[bool] = [false, false]
var _play_fov: float = 0.0
## Lần mở màn thứ mấy: lời Sẵn sàng của màn trước không tính cho màn này
var _round: int = 0
var _next_course: int = 0

@onready var _seats: Array[Control] = [%SeatA, %SeatB]
@onready var _ready_button: Button = %Ready
@onready var _unready_button: Button = %Unready
@onready var _pick_button: Button = %PickCourse
@onready var _place: Label = %Place


func _ready() -> void:
	set_process(false)
	_ready_button.pressed.connect(_choose.bind(true))
	_unready_button.pressed.connect(_choose.bind(false))
	_pick_button.pressed.connect(func() -> void: course_picked.emit(_next_course))


func _process(_delta: float) -> void:
	for i in _seats.size():
		var head := _course.foxes[i].get_global_transform_interpolated().origin + head_offset
		_seats[i].position = _camera.unproject_position(head) - Vector2(_seats[i].size.x * 0.5, _seats[i].size.y)


func open(course: TwoFoxesCourse, session: NetSession, mine: int, new_round: int, index: int, total: int) -> void:
	_course = course
	_session = session
	_mine = mine
	_round = new_round
	_is_ready = [false, false]
	_next_course = (index + 1) % total
	_place.text = "%s   %s" % [tr("Màn %d") % (index + 1), course.get_place_text()]
	_pick_button.text = tr("Đổi sang Màn %d") % (_next_course + 1)
	# Nút giấy mực chỉ đọc lại chữ khi đổi ngôn ngữ hoặc đổi cỡ
	_pick_button.notification(NOTIFICATION_TRANSLATION_CHANGED)
	_pick_button.visible = session.is_host()
	_session.listen(NetSession.Kind.READY, _on_packet)
	# Đồng hồ và giao diện chơi chưa chạy cho tới khi cả hai sẵn sàng
	_course.set_process(false)
	_course.hud.visible = false
	_camera = get_viewport().get_camera_3d()
	_play_fov = _camera.fov
	_camera.fov = _play_fov * wait_zoom
	for i in _seats.size():
		var owner_label := _seats[i].get_node(^"Owner") as Label
		owner_label.text = _course.foxes[i].display_name
		owner_label.add_theme_color_override(&"font_color", _course.foxes[i].accent)
		_show_seat(i, false)
	visible = true
	_show_buttons()
	_process(0.0)
	set_process(true)
	_send(Op.HELLO)


## Sắp đổi màn
func close() -> void:
	visible = false
	set_process(false)


func _choose(value: bool) -> void:
	_is_ready[_mine] = value
	_show_seat(_mine, value)
	_show_buttons()
	_send(Op.READY if value else Op.WAITING)
	_start_if_all_ready()


func _on_packet(packet: PackedByteArray) -> void:
	if packet.size() != PACKET_SIZE or packet[2] != _round or not is_processing():
		return
	if packet[1] == Op.HELLO:
		_send(Op.READY if _is_ready[_mine] else Op.WAITING)
		return
	if packet[1] == Op.START:
		if not _session.is_host():
			_start()
		return
	var other := 1 - _mine
	_is_ready[other] = packet[1] == Op.READY
	_show_seat(other, _is_ready[other])
	_start_if_all_ready()


func _start_if_all_ready() -> void:
	if _session.is_host() and not _is_ready.has(false):
		_send(Op.START)
		_start()


func _start() -> void:
	visible = false
	set_process(false)
	_course.set_process(true)
	_course.hud.visible = true
	_camera.create_tween().tween_property(_camera, ^"fov", _play_fov, zoom_out_time) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	started.emit()


func _show_seat(index: int, value: bool) -> void:
	var state := _seats[index].get_node(^"State") as Label
	state.text = "Sẵn sàng" if value else "Đang chờ..."
	state.add_theme_color_override(&"font_color", ready_color if value else waiting_color)
	(state.get_node(^"Swipe") as CanvasItem).visible = value


func _show_buttons() -> void:
	_ready_button.visible = not _is_ready[_mine]
	_unready_button.visible = _is_ready[_mine]
	(_unready_button if _is_ready[_mine] else _ready_button).grab_focus()


func _send(op: Op) -> void:
	_session.send(PackedByteArray([NetSession.Kind.READY, op, _round]))
