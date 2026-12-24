extends PieceAdapter
## Cổng đổi cáo: chủ phòng thấy qua cổng thì cả hai máy cùng đổi.

var _swap: ControlSwap


func fits(candidate: Node3D) -> bool:
	return candidate is ControlSwap


func _on_attached() -> void:
	_swap = node as ControlSwap
	_swap.is_follower = not session.is_host()
	if session.is_host():
		_swap.gate_crossed.connect(_on_gate_crossed)


func receive(data: PackedByteArray) -> void:
	if not data.is_empty():
		_swap.cross_gate(data[0])


func _on_gate_crossed(index: int) -> void:
	event_raised.emit(PackedByteArray([index]))
