class_name PieceSync
extends Node
## Đồng bộ mọi món đồ của màn qua các PieceAdapter. Không biết món nào làm gì, chỉ chia gói tới đúng món.

const ADAPTERS: Array[GDScript] = [
	preload("res://modes/two_foxes/net/sync/pieces/part_1/ball_adapter.gd"),
	preload("res://modes/two_foxes/net/sync/pieces/part_1/trooper_adapter.gd"),
	preload("res://modes/two_foxes/net/sync/pieces/part_1/crumble_adapter.gd"),
	preload("res://modes/two_foxes/net/sync/pieces/part_1/collapse_adapter.gd"),
	preload("res://modes/two_foxes/net/sync/pieces/part_2/throw_adapter.gd"),
	preload("res://modes/two_foxes/net/sync/pieces/part_2/raft_adapter.gd"),
	preload("res://modes/two_foxes/net/sync/pieces/part_2/cake_adapter.gd"),
	preload("res://modes/two_foxes/net/sync/pieces/part_2/swap_adapter.gd"),
	preload("res://modes/two_foxes/net/sync/pieces/part_2/pin_adapter.gd"),
	preload("res://modes/two_foxes/net/sync/pieces/part_2/hen_adapter.gd"),
]
## Loại gói, epoch, đồng hồ chung (u32)
const STATE_HEAD := 6
## Loại gói, epoch, số thứ tự món đồ
const EVENT_HEAD := 3

@export_range(5.0, 60.0) var rate: float = 20.0
## Mọi món đang nằm yên thì gửi thưa đi, đỡ tốn lượt của máy chủ
@export_range(1.0, 20.0) var idle_rate: float = 5.0
## Đồng hồ của màn được nắn về đồng hồ chung nhanh chừng này (1/giây)
@export var clock_pull: float = 3.0

var epoch: int = 0

var _course: TwoFoxesCourse
var _session: NetSession
## Hai máy mở cùng một scene nên thứ tự giống nhau, gửi số thứ tự là đủ
var _adapters: Array[PieceAdapter] = []
## Chỉ những món của phòng đang chơi mới tốn đường truyền
var _active: Array[int] = []
var _buffer: StreamPeerBuffer = StreamPeerBuffer.new()
var _last_state: PackedByteArray = []


func _ready() -> void:
	set_physics_process(false)


func setup(course: TwoFoxesCourse, session: NetSession) -> void:
	_course = course
	_session = session
	_adapters.clear()
	var samples: Array[PieceAdapter] = []
	for script: GDScript in ADAPTERS:
		samples.append(script.new())
	for node: Node in course.find_children("*", "Node3D", true, false):
		for i in samples.size():
			if samples[i].fits(node as Node3D):
				_add(ADAPTERS[i].new(), node as Node3D)
				break
	# Chủ phòng gửi sau khi mọi thứ đã di chuyển; máy kia đặt đồ vào chỗ trước khi dây tính
	process_physics_priority = 50 if session.is_host() else -15
	session.listen(NetSession.Kind.PIECE, _on_state)
	session.listen(NetSession.Kind.PIECE_EVENT, _on_event)
	course.section_changed.connect(_on_section_changed)
	_on_section_changed(course.get_section())
	set_physics_process(true)


## Cả màn làm lại: quên đường đi cũ của các món
func restart(new_epoch: int) -> void:
	epoch = new_epoch
	for adapter: PieceAdapter in _adapters:
		adapter.restart()


## Màn sắp đóng
func release() -> void:
	set_physics_process(false)
	_adapters.clear()
	_active.clear()


## Món đang chở con cáo này (0 = không có)
func find_carrier(fox: TwoFox) -> int:
	for index: int in _active:
		if _adapters[index].carries(fox):
			return index + 1
	return 0


func to_carrier(carrier: int, point: Vector3) -> Vector3:
	return point if carrier == 0 else _adapters[carrier - 1].get_carrier_pose().affine_inverse() * point


func from_carrier(carrier: int, point: Vector3) -> Vector3:
	return point if carrier == 0 or carrier > _adapters.size() else _adapters[carrier - 1].get_carrier_pose() * point


func _physics_process(delta: float) -> void:
	_tune_course_clock(delta)
	if not _session.is_host():
		for index: int in _active:
			_adapters[index].follow(delta)
	elif not _active.is_empty() and _session.is_send_tick(rate):
		_send_state()


func _add(adapter: PieceAdapter, node: Node3D) -> void:
	adapter.event_raised.connect(_send_event.bind(_adapters.size()))
	adapter.attach(node, _course, _session)
	_adapters.append(adapter)


func _send_state() -> void:
	_buffer.clear()
	_buffer.put_u8(NetSession.Kind.PIECE)
	_buffer.put_u8(epoch)
	_buffer.put_u32(int(_session.host_time()))
	for index: int in _active:
		if _adapters[index].has_state():
			_buffer.put_u8(index)
			_adapters[index].write_state(_buffer)
	if _buffer.get_size() <= STATE_HEAD:
		return
	var packet := _buffer.data_array
	var state := packet.slice(STATE_HEAD)
	if state == _last_state and not _session.is_send_tick(idle_rate):
		return
	_last_state = state
	_session.send(packet)


## Búa đập theo đồng hồ của màn: hai máy phải thấy cùng một nhịp
func _tune_course_clock(delta: float) -> void:
	var gap := _session.host_time() * 0.001 - _course.clock
	_course.clock += gap if absf(gap) > 1.0 else gap * minf(clock_pull * delta, 1.0)


func _send_event(data: PackedByteArray, index: int) -> void:
	var packet := PackedByteArray([NetSession.Kind.PIECE_EVENT, epoch, index])
	packet.append_array(data)
	_session.send(packet)


func _on_state(packet: PackedByteArray) -> void:
	if packet.size() <= STATE_HEAD or packet[1] != epoch or _session.is_host():
		return
	_buffer.data_array = packet
	_buffer.seek(2)
	var time := float(_buffer.get_u32())
	while _buffer.get_available_bytes() > 0:
		var index := _buffer.get_u8()
		if index >= _adapters.size():
			return
		_adapters[index].read_state(_buffer, time)


func _on_event(packet: PackedByteArray) -> void:
	if packet.size() >= EVENT_HEAD and packet[1] == epoch and packet[2] < _adapters.size():
		_adapters[packet[2]].receive(packet.slice(EVENT_HEAD))


func _on_section_changed(section: CourseSection) -> void:
	_active.clear()
	for i in _adapters.size():
		if section == _adapters[i].node or section.is_ancestor_of(_adapters[i].node):
			_active.append(i)
