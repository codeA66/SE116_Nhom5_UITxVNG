class_name NetChannel
extends Node
## Một đường truyền tới máy chủ trung gian. Phiên chơi chỉ biết lớp này: đổi sang WebRTC hay Steam = thêm lớp con.
## Gói chữ là nói với máy chủ, gói nhị phân là nói với các máy khác.

@warning_ignore("unused_signal")
signal opened
@warning_ignore("unused_signal")
signal closed(code: int)
@warning_ignore("unused_signal")
signal text_received(text: String)
@warning_ignore("unused_signal")
signal data_received(data: PackedByteArray)


func open(_url: String) -> Error:
	return ERR_UNAVAILABLE


func send(_data: PackedByteArray) -> void:
	pass


func send_text(_text: String) -> void:
	pass


func close() -> void:
	pass


func is_open() -> bool:
	return false
