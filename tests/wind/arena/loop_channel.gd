class_name LoopChannel
extends NetChannel
## Đường truyền tới LoopRelay, có trễ một chiều và giữ đúng thứ tự gói như WebSocket.

var relay: LoopRelay
var delay_ms: float = 0.0
var jitter_ms: float = 0.0
var slot: int = -1

var _queue: Array[Variant] = []
var _due: PackedFloat64Array = []
var _is_open: bool = false


func _ready() -> void:
	process_priority = -100


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec() * 0.001
	while not _queue.is_empty() and _due[0] <= now:
		var item: Variant = _queue.pop_front()
		_due.remove_at(0)
		if item is String:
			text_received.emit(item)
		else:
			data_received.emit(item)


func open(_url: String) -> Error:
	_is_open = true
	relay.enter(self)
	return OK


func send(data: PackedByteArray) -> void:
	if _is_open:
		relay.pass_on(self, data)


func close() -> void:
	if _is_open:
		_is_open = false
		_queue.clear()
		_due.clear()
		relay.leave(self)


func is_open() -> bool:
	return _is_open


func hear(message: Dictionary) -> void:
	_push(JSON.stringify(message))


func receive(data: PackedByteArray) -> void:
	_push(data)


func _push(item: Variant) -> void:
	var due := Time.get_ticks_usec() * 0.001 + delay_ms + randf() * jitter_ms
	if not _due.is_empty():
		due = maxf(due, _due[-1])
	_queue.append(item)
	_due.append(due)
