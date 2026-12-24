class_name WebSocketChannel
extends NetChannel
## Đường truyền WebSocket: chạy được cả bản web lẫn bản Windows nên hai bản chơi chung được.

var _peer: WebSocketPeer
var _was_open: bool = false


func _ready() -> void:
	# Nhận gói trước mọi thứ khác trong khung để dùng được ngay
	process_priority = -100
	set_process(false)


func _process(_delta: float) -> void:
	_peer.poll()
	var state := _peer.get_ready_state()
	if state == WebSocketPeer.STATE_OPEN and not _was_open:
		_was_open = true
		if not OS.has_feature("web"):
			_peer.set_no_delay(true)
		opened.emit()
	# Người nghe có thể đóng kênh ngay khi đang phát gói
	while _peer and _peer.get_available_packet_count() > 0:
		var packet := _peer.get_packet()
		if _peer.was_string_packet():
			text_received.emit(packet.get_string_from_utf8())
		else:
			data_received.emit(packet)
	if _peer and state == WebSocketPeer.STATE_CLOSED:
		var code := _peer.get_close_code()
		_drop()
		closed.emit(code)


func open(url: String) -> Error:
	_drop()
	_peer = WebSocketPeer.new()
	var error := _peer.connect_to_url(url)
	if error != OK:
		_drop()
		return error
	set_process(true)
	return OK


func send(data: PackedByteArray) -> void:
	if is_open():
		_peer.send(data)


func send_text(text: String) -> void:
	if is_open():
		_peer.send_text(text)


## Tự mình đóng thì không phát closed: người gọi đã biết rồi
func close() -> void:
	if _peer:
		_peer.close()
	_drop()


func is_open() -> bool:
	return _peer != null and _peer.get_ready_state() == WebSocketPeer.STATE_OPEN


func _drop() -> void:
	_peer = null
	_was_open = false
	set_process(false)
