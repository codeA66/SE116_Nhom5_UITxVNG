extends PieceAdapter
## Sân quăng: người ghì thả tay ở máy nào thì máy đó báo vận tốc, hai cáo bay cùng một hướng.

var _ring: ThrowRing


func fits(candidate: Node3D) -> bool:
	return candidate is ThrowRing


func _on_attached() -> void:
	_ring = node as ThrowRing
	_ring.thrown.connect(_on_thrown)


func receive(data: PackedByteArray) -> void:
	if data.size() >= 12:
		_ring.throw_local(Vector3(data.decode_float(0), data.decode_float(4), data.decode_float(8)))


func _on_thrown(velocity: Vector3) -> void:
	var data := PackedByteArray()
	data.resize(12)
	for axis in 3:
		data.encode_float(axis * 4, velocity[axis])
	event_raised.emit(data)
