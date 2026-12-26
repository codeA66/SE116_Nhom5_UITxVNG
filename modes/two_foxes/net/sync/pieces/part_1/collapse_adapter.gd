extends PieceAdapter
## Đoạn đất sụp dần: báo giờ bắt đầu theo đồng hồ chung, hai máy tự sụp đúng cùng nhịp.

var _section: CollapseSection
var _is_applying: bool = false


func fits(candidate: Node3D) -> bool:
	return candidate is CollapseSection


func _on_attached() -> void:
	_section = node as CollapseSection
	_section.started.connect(_on_started)


func receive(data: PackedByteArray) -> void:
	if data.size() < 4:
		return
	_is_applying = true
	_section.start(maxf(session.host_time() - data.decode_u32(0), 0.0) * 0.001)
	_is_applying = false


func _on_started() -> void:
	if _is_applying:
		return
	var data := PackedByteArray()
	data.resize(4)
	data.encode_u32(0, int(session.host_time()))
	event_raised.emit(data)
