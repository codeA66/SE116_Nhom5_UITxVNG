class_name NetSession
extends Node
## Một phiên chơi hai người: tạo phòng, vào phòng bằng mã, đo ping và chia gói tới đúng người nghe.
## Loại dữ liệu mới = thêm một Kind rồi gọi listen(), không sửa phần chuyển gói.

signal room_ready(code: String)
## Đủ hai người
signal started
signal peer_left
signal failed(message: String)

enum Role { NONE, HOST, GUEST }
enum Kind { PING, PONG, FOX, COURSE, READY, ROOM, PIECE, PIECE_EVENT }

## Tăng số này mỗi khi đổi định dạng gói: bản cũ và bản mới không vào nhầm phòng nhau
const PROTOCOL := 3
## Máy chủ bỏ tin dài hơn 1024 byte
const MAX_MESSAGE := 1000
const PHYSICS_RATE := 60.0
const PING_INTERVAL := 0.5
const PING_SMOOTHING := 0.25
const CODE_LENGTH := 5
const CLOSE_REASONS: Dictionary[int, String] = {
	4001: "Chủ phòng đã rời đi",
	4004: "Không có phòng này",
	4009: "Phòng đã đủ hai người",
	4010: "Hai máy đang dùng hai bản game khác nhau",
}

@export var channel: NetChannel
@export var relay_url: String = "ws://127.0.0.1:8787"
## Máy chủ không trả lời trong bấy lâu thì thôi, không để người chơi chờ mãi
@export var connect_timeout: float = 6.0

var role: Role = Role.NONE
var code: String = ""
## Đi và về, đã làm mượt
var ping_ms: float = 0.0

var _listeners: Dictionary[int, Callable] = {}
var _ping_left: float = 0.0
var _connect_left: float = 0.0
## Các gói của cùng một khung gộp thành một tin: máy chủ tính tiền theo số tin
var _outbox: PackedByteArray = []
## Đồng hồ của chủ phòng trừ đồng hồ máy này
var _host_offset: float = 0.0
var _best_trip: float = 0.0


func _ready() -> void:
	channel.text_received.connect(_on_text)
	channel.data_received.connect(_on_data)
	channel.closed.connect(_on_closed)
	listen(Kind.PING, _on_ping)
	listen(Kind.PONG, _on_pong)
	set_process(false)


func _process(delta: float) -> void:
	if _connect_left > 0.0:
		_connect_left -= delta
		if _connect_left <= 0.0:
			channel.close()
			_fail("Máy chủ không trả lời")
		return
	_ping_left -= delta
	if _ping_left > 0.0:
		return
	_ping_left = PING_INTERVAL
	var stamp := PackedByteArray()
	stamp.resize(5)
	stamp[0] = Kind.PING
	stamp.encode_u32(1, Time.get_ticks_msec())
	send(stamp)


func _exit_tree() -> void:
	channel.close()


func create_room() -> void:
	_connect_as(Role.HOST, "/new")


func join_room(room_code: String) -> void:
	_connect_as(Role.GUEST, "/join/%s" % room_code.strip_edges().to_upper())


func leave() -> void:
	channel.close()
	_reset()


func is_host() -> bool:
	return role == Role.HOST


## receiver nhận nguyên gói, byte đầu là Kind
func listen(kind: Kind, receiver: Callable) -> void:
	_listeners[kind] = receiver


func send(packet: PackedByteArray) -> void:
	if _outbox.size() + packet.size() + 2 > MAX_MESSAGE:
		_flush()
	if _outbox.is_empty():
		_flush.call_deferred()
	var head := _outbox.size()
	_outbox.resize(head + 2)
	_outbox.encode_u16(head, packet.size())
	_outbox.append_array(packet)


## Đồng hồ chung của cả phòng (ms): hai máy hỏi cùng lúc thì ra cùng một số
func host_time() -> float:
	return Time.get_ticks_msec() + _host_offset


## Đúng nhịp gửi rate lần mỗi giây. Mọi thứ hỏi chung ở đây để rơi vào cùng một khung mà gộp tin
func is_send_tick(rate: float) -> bool:
	return Engine.get_physics_frames() % maxi(roundi(PHYSICS_RATE / rate), 1) == 0


func _flush() -> void:
	if _outbox.is_empty():
		return
	channel.send(_outbox)
	_outbox = PackedByteArray()


func _connect_as(new_role: Role, path: String) -> void:
	_reset()
	role = new_role
	_connect_left = connect_timeout
	set_process(true)
	if channel.open("%s%s?v=%d" % [relay_url, path, PROTOCOL]) != OK:
		_fail("Không mở được đường truyền")


func _on_text(text: String) -> void:
	var message := JSON.parse_string(text) as Dictionary
	if message == null:
		return
	_connect_left = 0.0
	match String(message.get("type", "")):
		"room":
			set_process(false)
			code = message.code
			room_ready.emit(code)
		"joined", "peer_joined":
			_ping_left = 0.0
			set_process(true)
			started.emit()
		"peer_left":
			set_process(false)
			peer_left.emit()


func _on_data(message: PackedByteArray) -> void:
	var head := 0
	while head + 2 <= message.size():
		var length := message.decode_u16(head)
		head += 2
		if head + length > message.size():
			return
		_deliver(message.slice(head, head + length))
		head += length


func _deliver(packet: PackedByteArray) -> void:
	if packet.is_empty():
		return
	var receiver: Callable = _listeners.get(packet[0], Callable())
	if receiver.is_valid():
		receiver.call(packet)


func _on_ping(packet: PackedByteArray) -> void:
	packet[0] = Kind.PONG
	packet.resize(9)
	packet.encode_u32(5, Time.get_ticks_msec())
	send(packet)


func _on_pong(packet: PackedByteArray) -> void:
	var sample := float(Time.get_ticks_msec() - packet.decode_u32(1))
	ping_ms = sample if ping_ms <= 0.0 else lerpf(ping_ms, sample, PING_SMOOTHING)
	if role == Role.GUEST:
		_tune_clock(packet.decode_u32(5) + sample * 0.5 - Time.get_ticks_msec(), sample)


## Gói đi về càng nhanh thì chia đôi quãng đường càng đúng: chỉ tin những lần nhanh gần bằng kỷ lục
func _tune_clock(offset: float, trip: float) -> void:
	var is_first := _best_trip <= 0.0
	# Kỷ lục cũ dần, để mạng đổi đường thì vẫn chỉnh lại được
	_best_trip = trip if is_first else minf(_best_trip * 1.02, trip)
	if is_first:
		_host_offset = offset
	elif trip <= _best_trip * 1.25:
		_host_offset = lerpf(_host_offset, offset, PING_SMOOTHING)


func _on_closed(close_code: int) -> void:
	_fail(CLOSE_REASONS.get(close_code, "Mất kết nối tới máy chủ"))


func _fail(message: String) -> void:
	_reset()
	failed.emit(message)


func _reset() -> void:
	role = Role.NONE
	code = ""
	ping_ms = 0.0
	_connect_left = 0.0
	_host_offset = 0.0
	_best_trip = 0.0
	_outbox = PackedByteArray()
	set_process(false)
