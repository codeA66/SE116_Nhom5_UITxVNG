class_name NetChannel
extends Node
## Một đường truyền tới máy chủ trung gian. Phiên chơi chỉ biết lớp này: đổi sang WebRTC hay Steam = thêm lớp con.
## Gói chữ là lời của máy chủ, gói nhị phân là lời của máy bên kia.

signal opened
signal closed(code: int)
signal text_received(text: String)
signal data_received(data: PackedByteArray)


func open(_url: String) -> Error:
	return ERR_UNAVAILABLE


func send(_data: PackedByteArray) -> void:
	pass


func close() -> void:
	pass


func is_open() -> bool:
	return false
