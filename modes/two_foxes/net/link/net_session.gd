class_name NetSession
extends Node
## Một phiên chơi từ hai người: tạo phòng, vào phòng bằng mã, đo ping và chia gói tới đúng người nghe.
## Mỗi người giữ một chỗ (slot), chủ phòng là chỗ 0. Gói gửi đi thì mọi máy còn lại đều nhận.
## Loại dữ liệu mới = thêm một Kind rồi gọi listen(), không sửa phần chuyển gói.

signal room_ready(code: String)
## Mình vừa vào được phòng của người khác
signal joined
signal peer_joined(slot: int)
signal peer_left(slot: int)
signal failed(message: String)

enum Role { NONE, HOST, GUEST }
enum Kind { PING, PONG, FOX, COURSE, READY, ROOM, PIECE, PIECE_EVENT, ARENA, ENEMY, ENEMY_EVENT, UPGRADE }

## Tăng số này mỗi khi đổi định dạng gói: bản cũ và bản mới không vào nhầm phòng nhau
const PROTOCOL := 6
## Máy chủ bỏ tin dài hơn 1024 byte
const MAX_MESSAGE := 1000
const PHYSICS_RATE := 60.0
const PING_INTERVAL := 0.5
const PING_SMOOTHING := 0.25
const CODE_LENGTH := 5
const HOST_SLOT := 0
const CLOSE_REASONS: Dictionary[int, String] = {
	4001: "Chủ phòng đã rời đi",
	4004: "Không có phòng này",
	4009: "Phòng đã đủ người",
	4010: "Hai máy đang dùng hai bản game khác nhau",
	4011: "Phòng đang đánh dở, chờ xong trận rồi vào nhé",
}

@export var channel: NetChannel
@export var relay_url: String = "ws://127.0.0.1:8787"
## Máy chủ không trả lời trong bấy lâu thì thôi, không để người chơi chờ mãi
@export var connect_timeout: float = 6.0

var role: Role = Role.NONE
var code: String = ""
## Chỗ của máy này
var slot: int = HOST_SLOT
## Chỗ của mọi người đang trong phòng, kể cả máy này
var slots: Array[int] = []
## Người gửi gói đang được xử lý
var sender: int = HOST_SLOT
## Đi và về giữa máy này và chủ phòng, đã làm mượt. Ở máy chủ phòng là số của người mạng chậm nhất
var ping_ms: float = 0.0

## Chơi một mình: có phòng nhưng không nối máy chủ, không gửi gì
var _is_solo: bool = false
var _listeners: Dictionary[int, Array] = {}
var _peer_pings: Dictionary[int, float] = {}
var _has_clock: bool = false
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
	if _ping_left > 0.0 or is_host():
		return
	_ping_left = PING_INTERVAL
	var stamp := PackedByteArray()
	stamp.resize(7)
	stamp[0] = Kind.PING
	stamp.encode_u32(1, Time.get_ticks_msec())
	# Báo luôn cho chủ phòng biết mạng của mình, chủ phòng khỏi phải tự đo từng người
	stamp.encode_u16(5, clampi(roundi(ping_ms), 0, 0xffff))
	send(stamp)


func _exit_tree() -> void:
	channel.close()


func create_room(max_players: int = 2) -> void:
	_connect_as(Role.HOST, "/new", "&max=%d" % max_players)


func join_room(room_code: String) -> void:
	room_code = room_code.strip_edges().to_upper()
	_connect_as(Role.GUEST, "/join/%s" % room_code)
	code = room_code


## Vào phòng riêng của máy này ngay, không cần mạng
func start_solo() -> void:
	leave()
	role = Role.HOST
	slots = [HOST_SLOT]
	_is_solo = true


func is_solo() -> bool:
	return _is_solo


func leave() -> void:
	channel.close()
	_reset()


func is_host() -> bool:
	return role == Role.HOST


## Đang đánh thì máy chủ không cho ai vào thêm. Chỉ chủ phòng gọi
func set_locked(on: bool) -> void:
	if _is_solo:
		return
	channel.send_text(JSON.stringify({"type": "lock", "on": on}))


## receiver nhận nguyên gói, byte đầu là Kind; ai gửi thì xem sender. Gọi lại với cùng receiver không sao
func listen(kind: Kind, receiver: Callable) -> void:
	var receivers: Array = _listeners.get_or_add(kind, [])
	if receiver not in receivers:
		receivers.append(receiver)


func send(packet: PackedByteArray) -> void:
	if _is_solo:
		return
	if _outbox.size() + packet.size() + 2 > MAX_MESSAGE:
		_flush()
	if _outbox.is_empty():
		_flush.call_deferred()
		# Máy chủ ghi lại byte này nên không giả làm người khác được
		_outbox.append(slot)
	var head := _outbox.size()
	_outbox.resize(head + 2)
	_outbox.encode_u16(head, packet.size())
	_outbox.append_array(packet)


## Chưa đo được đồng hồ chủ phòng thì host_time() chưa dùng được
func has_clock() -> bool:
	return is_host() or _has_clock


## Đồng hồ chung của cả phòng (ms): các máy hỏi cùng lúc thì ra cùng một số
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


func _connect_as(new_role: Role, path: String, extra: String = "") -> void:
	_reset()
	role = new_role
	_connect_left = connect_timeout
	set_process(true)
	if channel.open("%s%s?v=%d%s" % [relay_url, path, PROTOCOL, extra]) != OK:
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
			slot = HOST_SLOT
			slots = [slot]
			room_ready.emit(code)
		"joined":
			slot = int(message.get("slot", 1))
			slots = [slot]
			for peer: Variant in message.get("peers", [HOST_SLOT]):
				slots.append(int(peer))
			_ping_left = 0.0
			set_process(true)
			joined.emit()
		"peer_joined":
			var newcomer := int(message.get("slot", 1))
			slots.append(newcomer)
			peer_joined.emit(newcomer)
		"peer_left":
			var leaver := int(message.get("slot", 1 - slot))
			slots.erase(leaver)
			_forget_ping(leaver)
			peer_left.emit(leaver)


func _on_data(message: PackedByteArray) -> void:
	if message.is_empty():
		return
	sender = message[0]
	var head := 1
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
	for receiver: Callable in _listeners.get(packet[0], []):
		if receiver.is_valid():
			receiver.call(packet)


## Chỉ chủ phòng trả lời: đồng hồ của chủ phòng là đồng hồ chung
func _on_ping(packet: PackedByteArray) -> void:
	if not is_host() or packet.size() != 7:
		return
	_peer_pings[sender] = float(packet.decode_u16(5))
	ping_ms = _peer_pings.values().max()
	var answer := packet.slice(0, 5)
	answer[0] = Kind.PONG
	answer.resize(10)
	answer.encode_u32(5, Time.get_ticks_msec())
	answer[9] = sender
	send(answer)


func _forget_ping(peer: int) -> void:
	if is_host():
		_peer_pings.erase(peer)
		ping_ms = 0.0 if _peer_pings.is_empty() else _peer_pings.values().max()


func _on_pong(packet: PackedByteArray) -> void:
	if packet.size() != 10 or packet[9] != slot:
		return
	var sample := float(Time.get_ticks_msec() - packet.decode_u32(1))
	ping_ms = sample if ping_ms <= 0.0 else lerpf(ping_ms, sample, PING_SMOOTHING)
	_tune_clock(packet.decode_u32(5) + sample * 0.5 - Time.get_ticks_msec(), sample)


## Gói đi về càng nhanh thì chia đôi quãng đường càng đúng: chỉ tin những lần nhanh gần bằng kỷ lục
func _tune_clock(offset: float, trip: float) -> void:
	var is_first := _best_trip <= 0.0
	# Kỷ lục cũ dần, để mạng đổi đường thì vẫn chỉnh lại được
	_best_trip = trip if is_first else minf(_best_trip * 1.02, trip)
	if is_first:
		_host_offset = offset
		_has_clock = true
	elif trip <= _best_trip * 1.25:
		_host_offset = lerpf(_host_offset, offset, PING_SMOOTHING)


func _on_closed(close_code: int) -> void:
	_fail(CLOSE_REASONS.get(close_code, "Mất kết nối tới máy chủ"))


func _fail(message: String) -> void:
	_reset()
	failed.emit(message)


func _reset() -> void:
	role = Role.NONE
	_is_solo = false
	code = ""
	slot = HOST_SLOT
	slots.clear()
	ping_ms = 0.0
	_peer_pings.clear()
	_has_clock = false
	_connect_left = 0.0
	_host_offset = 0.0
	_best_trip = 0.0
	_outbox = PackedByteArray()
	set_process(false)
