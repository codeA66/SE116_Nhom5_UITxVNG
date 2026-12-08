class_name IceTremorBus
extends RefCounted
## Kênh sự kiện rung chấn toàn map Băng (không cần autoload hay quét cây mỗi frame).
## Nguồn rung chấn (IcePillar vỡ, IceCharger đâm tường/cột, boss...) chỉ cần gọi emit_tremor().

static var _listeners: Array[Callable] = []


static func subscribe(listener: Callable) -> void:
	if not listener.is_valid() or _listeners.has(listener):
		return
	_listeners.append(listener)


static func unsubscribe(listener: Callable) -> void:
	_listeners.erase(listener)


static func emit_tremor(world_pos: Vector3, radius: float = 22.0, intensity: float = 1.0, source: Node = null) -> void:
	var active: Array[Callable] = []
	for i: int in range(_listeners.size() - 1, -1, -1):
		var cb: Callable = _listeners[i]
		if not cb.is_valid():
			_listeners.remove_at(i)
			continue
		active.append(cb)
	for cb: Callable in active:
		cb.call(world_pos, radius, intensity, source)
