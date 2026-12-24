class_name LaggyChannel
extends NetChannel
## Bọc một đường truyền khác và giữ gói lại một lúc trước khi gửi: thử mạng xa ngay trên một máy.
## Để delay_ms = 0 thì gói đi thẳng, không tốn gì.

@export var inner: NetChannel
## Trễ một chiều. Đặt cùng số ở hai máy thì đi về = gấp đôi
@export_range(0.0, 500.0, 1.0, "suffix:ms") var delay_ms: float = 0.0
## Mạng thật lúc nhanh lúc chậm: cộng thêm ngẫu nhiên tới bấy nhiêu
@export_range(0.0, 200.0, 1.0, "suffix:ms") var jitter_ms: float = 0.0

var _packets: Array[PackedByteArray] = []
var _due: PackedFloat64Array = []


func _ready() -> void:
	inner.opened.connect(opened.emit)
	inner.closed.connect(closed.emit)
	inner.text_received.connect(text_received.emit)
	inner.data_received.connect(data_received.emit)
	set_process(false)


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec() * 0.001
	while not _packets.is_empty() and _due[0] <= now:
		inner.send(_packets.pop_front())
		_due.remove_at(0)
	set_process(not _packets.is_empty())


func open(url: String) -> Error:
	_packets.clear()
	_due.clear()
	return inner.open(url)


func send(data: PackedByteArray) -> void:
	if delay_ms <= 0.0 and jitter_ms <= 0.0:
		inner.send(data)
		return
	var due := Time.get_ticks_usec() * 0.001 + delay_ms + randf() * jitter_ms
	# WebSocket giữ đúng thứ tự: gói sau không bao giờ tới trước gói trước
	if not _due.is_empty():
		due = maxf(due, _due[-1])
	_packets.append(data)
	_due.append(due)
	set_process(true)


func send_text(text: String) -> void:
	inner.send_text(text)


func close() -> void:
	inner.close()


func is_open() -> bool:
	return inner.is_open()
