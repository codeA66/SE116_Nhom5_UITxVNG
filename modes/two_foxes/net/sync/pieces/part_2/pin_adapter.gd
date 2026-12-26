extends PieceAdapter
## Người tuyết: cáo máy nào tông thì máy đó báo, máy kia cho vỡ theo.

var _pin: SnowPin


func fits(candidate: Node3D) -> bool:
	return candidate is SnowPin


func _on_attached() -> void:
	_pin = node as SnowPin
	_pin.burst_by.connect(_on_burst.unbind(1))


func receive(_data: PackedByteArray) -> void:
	_pin.burst()


func _on_burst() -> void:
	event_raised.emit(PackedByteArray())
